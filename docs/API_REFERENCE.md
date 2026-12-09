# API Reference

Base URL (local development): `http://127.0.0.1:8000`  
Interactive Docs: `http://127.0.0.1:8000/docs` (Swagger UI) and `http://127.0.0.1:8000/redoc`

> **Authentication Note:** As currently implemented, **`/api/v1/auth/me`**, **`/api/v1/students/*`**, and **`/api/v1/interventions/*`** enforce `Authorization: Bearer <token>` via `get_current_active_user`. **`/api/v1/users/*`** and **`/api/v1/screenings/*`** do **not** currently enforce authentication dependencies.

---

## System Endpoints

| Method | Path | Auth | Description |
| :--- | :--- | :---: | :--- |
| `GET` | `/` | No | Returns `{"message": "Learning Difficulty Screening API", "version": "1.0.0"}` |
| `GET` | `/health` | No | Returns `{"status": "healthy"}` |

---

## Authentication (`/api/v1/auth`)

### `POST /api/v1/auth/login`
- **Auth:** No
- **Content-Type:** `application/x-www-form-urlencoded` (`OAuth2PasswordRequestForm`)
- **Fields:** `username`, `password`
- **Response (`200 OK`):**
  ```json
  {
    "access_token": "<jwt>",
    "token_type": "bearer",
    "user": {
      "id": 1,
      "username": "teacher1",
      "email": "teacher1@example.com",
      "full_name": "Teacher One",
      "role": "teacher",
      "created_at": "2026-10-10T10:00:00Z",
      "updated_at": null
    }
  }
  ```
- **Errors:** `401 Unauthorized` on invalid credentials.

### `GET /api/v1/auth/me`
- **Auth:** Bearer JWT
- **Response (`200 OK`):** `UserResponse` object for the authenticated token subject (`sub` = `username`).

---

## Users (`/api/v1/users`)

| Method | Path | Auth | Request / Params | Response |
| :--- | :--- | :---: | :--- | :--- |
| `POST` | `/api/v1/users/` | No | `UserCreate` (`username`, `email`, `password`, optional `full_name`, `role`) | `201 Created` `UserResponse` |
| `GET` | `/api/v1/users/` | No | Query: `skip=0`, `limit=100` | `200 OK` `List[UserResponse]` |
| `GET` | `/api/v1/users/{user_id}` | No | Path: `user_id: int` | `200 OK` `UserResponse` / `404` |
| `PUT` | `/api/v1/users/{user_id}` | No | `UserUpdate` (`email`, `full_name`, `password`) | `200 OK` `UserResponse` / `404` |
| `DELETE` | `/api/v1/users/{user_id}` | No | Path: `user_id: int` | `204 No Content` / `404` |

---

## Students (`/api/v1/students`)

All `/students` routes require `Authorization: Bearer <token>`.

| Method | Path | Auth | Request / Params | Response |
| :--- | :--- | :---: | :--- | :--- |
| `POST` | `/api/v1/students/` | Yes | `StudentCreate` (`student_id`, `full_name`, `parent_id`, optional `age`, `grade`) | `201 Created` `StudentResponse` |
| `GET` | `/api/v1/students/` | Yes | Query: `skip=0`, `limit=100` | `200 OK` `List[StudentResponse]` |
| `GET` | `/api/v1/students/{student_id}` | Yes | Path: internal `id: int` | `200 OK` `StudentResponse` / `404` |
| `GET` | `/api/v1/students/by-student-id/{student_external_id}` | Yes | Path: external `student_id: str` (e.g., `STU001`) | `200 OK` `StudentResponse` / `404` |
| `PUT` | `/api/v1/students/{student_id}` | Yes | `StudentUpdate` (`full_name`, `age`, `grade`) | `200 OK` `StudentResponse` / `404` |
| `DELETE` | `/api/v1/students/{student_id}` | Yes | Path: internal `id: int` | `204 No Content` / `404` |

---

## Screenings (`/api/v1/screenings`)

| Method | Path | Auth | Request / Params | Response |
| :--- | :--- | :---: | :--- | :--- |
| `POST` | `/api/v1/screenings/` | No | `ScreeningCreate` (`student_id: int`, optional `risk_level`, `model_probability`, `features_data`, `shap_explanation`) | `201 Created` `ScreeningResponse` |
| `POST` | `/api/v1/screenings/predict` | No | `ScreeningRequest` (`student_id: str`, `features: Dict[str, float]`) | `200 OK` `ScreeningResponse` |
| `GET` | `/api/v1/screenings/` | No | Query: `skip=0`, `limit=100` | `200 OK` `List[ScreeningResponse]` |
| `GET` | `/api/v1/screenings/{screening_id}` | No | Path: `screening_id: int` | `200 OK` `ScreeningResponse` / `404` |
| `GET` | `/api/v1/screenings/student/{student_id}` | No | Path: internal `student_id: int` | `200 OK` `List[ScreeningResponse]` |

### `POST /api/v1/screenings/predict` Example

**Request:**
```json
{
  "student_id": "STU001",
  "features": {
    "reading_difficulty": 4.0,
    "writing_difficulty": 3.0,
    "memory_difficulty": 2.0,
    "attention_difficulty": 4.0,
    "math_difficulty": 3.0,
    "social_difficulty": 2.0
  }
}
```

**Response (`200 OK`):**
```json
{
  "student_id": 1,
  "risk_level": "Moderate",
  "model_probability": 0.91,
  "features_data": {
    "reading_difficulty": 4.0,
    "writing_difficulty": 3.0,
    "memory_difficulty": 2.0,
    "attention_difficulty": 4.0,
    "math_difficulty": 3.0,
    "social_difficulty": 2.0
  },
  "shap_explanation": {
    "reading_difficulty": 0.42,
    "writing_difficulty": 0.18
  },
  "id": 1,
  "screening_date": "2026-12-09T15:00:00Z",
  "created_at": "2026-12-09T15:00:00Z",
  "top_features": [
    "reading_difficulty",
    "attention_difficulty",
    "writing_difficulty",
    "math_difficulty"
  ],
  "class_probabilities": {
    "None": 0.02,
    "Mild": 0.03,
    "Moderate": 0.91,
    "Elevated": 0.04
  }
}
```

> If `backend/ml/models/*.joblib` files are absent, `class_probabilities` is `null` and `risk_level` / `model_probability` / `shap_explanation` are generated by the mock fallback in `backend/app/api/screenings.py`.

---

## Interventions (`/api/v1/interventions`)

All `/interventions` routes require `Authorization: Bearer <token>`.

| Method | Path | Auth | Request / Params | Response |
| :--- | :--- | :---: | :--- | :--- |
| `POST` | `/api/v1/interventions/` | Yes | `InterventionCreate` | `201 Created` `InterventionResponse` |
| `GET` | `/api/v1/interventions/` | Yes | Query: `skip=0`, `limit=100`, optional `category` | `200 OK` `List[InterventionResponse]` |
| `GET` | `/api/v1/interventions/{intervention_id}` | Yes | Path: `intervention_id: int` | `200 OK` `InterventionResponse` / `404` |
| `PUT` | `/api/v1/interventions/{intervention_id}` | Yes | `InterventionUpdate` | `200 OK` `InterventionResponse` / `404` |
| `DELETE` | `/api/v1/interventions/{intervention_id}` | Yes | Path: `intervention_id: int` | `204 No Content` / `404` |
| `POST` | `/api/v1/interventions/recommend` | Yes | `RecommendationRequest` (`student_age`, `student_grade`, `top_features`, `risk_level`) | `200 OK` `{"recommendations": [...]}` (max 3) |

### `POST /api/v1/interventions/recommend` Example

**Request:**
```json
{
  "student_age": 8,
  "student_grade": "3",
  "top_features": ["reading_difficulty", "attention_difficulty"],
  "risk_level": "Elevated"
}
```
