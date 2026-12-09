# Development Workflow

This guide explains how to run, test, debug, and extend **EasyLearn**.

---

## 1. Running Backend + Frontend Locally

Open two terminals:

**Terminal 1 — FastAPI Server:**
```bash
cd backend
source venv/bin/activate
uvicorn app.main:app --reload --host 127.0.0.1 --port 8000
```

**Terminal 2 — Flutter App:**
```bash
cd flutter_app
flutter run -d chrome
```

To test `POST /api/v1/screenings/predict` against a real student record, ensure `STU001` exists in `students` (either created via `POST /api/v1/students/` or seeded by running `backend/tests/test_api.py`).

---

## 2. Running Tests & Static Checks

### Backend Checks
Run from `backend/` with the virtual environment activated:

```bash
# Syntax check across all Python modules
python -m py_compile app/main.py app/auth.py app/database.py app/api/*.py app/models/*.py app/schemas/*.py ml/*.py init_db.py seed_interventions.py

# Run API unit tests (uses real SessionLocal SQLite DB and overrides get_current_active_user)
python -m unittest tests/test_api.py

# Run ML predictor tests (requires trained ml/models/*.joblib artifacts)
python -m unittest tests/test_predictor.py
```

**Test Caveats:**
- `tests/test_api.py` connects directly to `./learning_difficulty.db` rather than an isolated test database, requires tables to exist (`init_db.py`) and `interventions` to be seeded (`seed_interventions.py` for `test_interventions_list`), and seeds `STU001` if absent.
- `tests/test_predictor.py` fails unless `ml/models/*.joblib` exists from running `ml/train_model.py`.
- Both test files pass `reading_score` / `writing_score` keys rather than the `reading_difficulty` / `writing_difficulty` keys defined in `FEATURE_COLUMNS`.

### Frontend Checks
Run from `flutter_app/`:

```bash
flutter analyze
flutter test
dart format --output=none --set-exit-if-changed lib test
```

**Test Caveats:**
- `test/settings_notifier_test.dart` covers `SettingsNotifier` persistence via mocked `SharedPreferences`.
- `test/widget_test.dart` is outdated: it checks for `Icons.psychology`, `'DEMO ROLE BYPASS'`, and `TextFormField`, which belong to the earlier `LoginScreen` before the monochrome refactor.

---

## 3. Extending EasyLearn

### Adding a New FastAPI Endpoint
1. Define or update the SQLAlchemy model in `backend/app/models/`.
2. Define Pydantic request/response models in `backend/app/schemas/`.
3. Add the route in `backend/app/api/`, injecting `db: Session = Depends(get_db)` and `current_user: User = Depends(get_current_active_user)` for protected endpoints.
4. Register any new router in `backend/app/main.py`.

### Adding a New Flutter Screen or Service
1. Place feature screens under `flutter_app/lib/features/<feature>/screens/` and reuse tokens from `AppTheme` (`lib/core/theme/app_theme.dart`).
2. Add user-facing strings to `lib/localization/app_en.arb`, `app_ml.arb`, and `app_hi.arb`, then run `flutter gen-l10n`.
3. For backend calls returning JSON arrays (`List`), add a list-aware helper method to `ApiService` instead of casting to `Map<String, dynamic>`.

### Debugging Common Issues
- **`SocketException` / timeout from Flutter:** Verify `ApiConfig.baseUrl` matches your run target (`127.0.0.1:8000` for Chrome/Desktop vs `10.0.2.2:8000` for Android emulator) and that `uvicorn` is running.
- **`401 Unauthorized` on `/interventions/recommend`:** `ScreeningResultScreen` calls `InterventionService.getRecommendations()`, which requires a stored JWT in `AuthService` (`SharedPreferences`). Until `LoginScreen` calls `/api/v1/auth/login` and saves the token, protected endpoints return `401` unless tested via Swagger/curl with a token.
- **Unexpected mock screening predictions:** Check whether `backend/ml/models/screening_model.joblib` exists; if missing, `predict_screening()` silently falls back to simulated scores.
