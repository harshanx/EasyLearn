# Backend Architecture (`backend`)

The EasyLearn backend is a Python **FastAPI** service backed by **SQLAlchemy** (SQLite) and an in-process **XGBoost + SHAP** inference module.

---

## 1. Application Structure & Request Lifecycle

```mermaid
flowchart LR
    Client["HTTP Client / Flutter"] --> CORS["CORSMiddleware\nallow_origins=['*']"]
    CORS --> App["FastAPI App (app/main.py)"]

    App --> R1["auth.router\n/api/v1/auth"]
    App --> R2["users.router\n/api/v1/users"]
    App --> R3["students.router\n/api/v1/students"]
    App --> R4["screenings.router\n/api/v1/screenings"]
    App --> R5["interventions.router\n/api/v1/interventions"]

    R1 & R3 & R5 --> DepAuth["Depends(get_current_active_user)"]
    R1 & R2 & R3 & R4 & R5 --> DepDB["Depends(get_db)\nSessionLocal -> SQLite"]
    R4 --> ML["ml.predictor.get_predictor()"]
```

---

## 2. Routers & Business Logic

### Authentication (`app/api/auth.py` & `app/auth.py`)
- **`POST /api/v1/auth/login`:** Accepts `OAuth2PasswordRequestForm` (`username`, `password`), fetches `User` by `username`, verifies password via `passlib.context.CryptContext(schemes=["bcrypt"])`, and signs an HS256 JWT (`exp = now + 30 min`) containing `{"sub": user.username}`. Returns `access_token`, `token_type: "bearer"`, and `user` (`UserResponse`).
- **`GET /api/v1/auth/me`:** Returns the authenticated `User` resolved by `get_current_active_user`.
- **Security configuration:** `SECRET_KEY` in [auth.py](file:///home/vishnu-prakash-p-k/Ubuntu_Restored_Backup/EasyLearn/backend/app/auth.py#L13) is currently a hardcoded placeholder (`"your-secret-key-change-this-in-production"`).

### Users (`app/api/users.py`)
- Provides `POST /`, `GET /`, `GET /{user_id}`, `PUT /{user_id}`, and `DELETE /{user_id}` under `/api/v1/users`.
- Checks duplicate `username` and `email` (`400 Bad Request`).
- Hashes passwords with `CryptContext(schemes=["bcrypt"])` on create and password update.
- **Note:** None of the `/api/v1/users` routes enforce `get_current_active_user`.

### Students (`app/api/students.py`)
- All routes require `Depends(get_current_active_user)`.
- Provides `POST /`, `GET /`, `GET /{student_id}` (internal integer PK), `GET /by-student-id/{student_external_id}` (external string `student_id`, e.g., `STU001`), `PUT /{student_id}`, and `DELETE /{student_id}`.

### Screenings (`app/api/screenings.py`)
- Provides `POST /`, `POST /predict`, `GET /`, `GET /{screening_id}`, and `GET /student/{student_id}`.
- **Note:** None of the `/api/v1/screenings` routes currently require `get_current_active_user`.
- **`predict_screening()` workflow:**
  1. Queries `Student` by external `Student.student_id == request.student_id` (`404` if missing).
  2. Copies `request.features` and injects `age` (default `10`) and `grade` (default `5`) from the `Student` row if absent.
  3. Calls `get_predictor()` (`ml/predictor.py`) inside a `try` block to compute `risk_level`, `probability`, `shap_values`, `top_features` (top 4 by `|SHAP|`), and `class_probabilities`.
  4. **Silent fallback:** On any exception (such as missing `.joblib` files), falls back to `random.uniform(0.3, 0.95)`, sets `risk_level` to `"Elevated"` (`> 0.6`) or `"Lower"`, and emits 4 hardcoded SHAP values.
  5. Persists a `Screening` record with `features_data` and `shap_explanation` serialized as JSON strings, then attaches transient `top_features` and `class_probabilities` attributes onto the returned ORM instance.

### Interventions (`app/api/interventions.py`)
- All routes require `Depends(get_current_active_user)`.
- Provides standard CRUD (`POST /`, `GET /` with optional `?category=`, `GET /{id}`, `PUT /{id}`, `DELETE /{id}`) plus `POST /recommend`.
- **Recommendation engine (`POST /recommend`):**
  1. Maps each entry in `request.top_features` (`reading_difficulty`, `writing_difficulty`, `memory_difficulty`, `attention_difficulty`, `math_difficulty`, `social_difficulty`) to an `InterventionCategory` (defaulting unknown features to `"general"`).
  2. Queries `Intervention` rows matching `category` and `age_range_min <= student_age <= age_range_max`.
  3. Checks comma-separated `grade_levels`; appends matching-grade interventions, or falls back to the first intervention in that category if no grade match was added yet.
  4. Returns `{"recommendations": recommendations[:3]}` with a reasoning string naming the contributing SHAP feature.

---

## 3. Pydantic Schemas (`app/schemas/`)

- [screening.py](file:///home/vishnu-prakash-p-k/Ubuntu_Restored_Backup/EasyLearn/backend/app/schemas/screening.py): `ScreeningBase` defines a `@field_validator('features_data', 'shap_explanation', mode='before')` that parses JSON strings stored in SQLite `Text` columns into `Dict`s when building responses from ORM objects.
- `ScreeningResponse` declares `top_features: Optional[List[str]] = None` and `class_probabilities: Optional[Dict[str, float]] = None` as transient response fields not stored in SQLite.

---

## 4. Known Backend Issues

1. **Inconsistent route protection:** `users.py` and `screenings.py` do not require JWT authentication.
2. **String `grade` passed to numeric scaler:** `Student.grade` is a `String` column (e.g., `"4"` or `"4th Std"`). If a non-numeric grade string is injected into `features['grade']`, `StandardScaler.transform` will raise a `ValueError`, triggering the mock fallback in `predict_screening()`.
3. **Cross-platform config:** `auth.py` uses `datetime.utcnow()` (deprecated in Python 3.12+) and hardcoded `SECRET_KEY`; `database.py` hardcodes SQLite `./learning_difficulty.db`.
4. **Recommendation deduplication:** `POST /recommend` does not deduplicate if multiple `top_features` resolve to the same intervention or if multiple interventions share a grade match; it simply truncates to `[:3]`.
