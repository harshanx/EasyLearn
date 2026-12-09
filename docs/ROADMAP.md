# Roadmap & Implementation Status

This roadmap synthesizes [PROGRESS.md](file:///home/vishnu-prakash-p-k/Ubuntu_Restored_Backup/EasyLearn/PROGRESS.md) with findings from inspecting the actual source code.

---

## 1. Implemented & Working Foundation

- **Flutter Monochrome Theme & Accessibility:** `AppTheme` (`Manrope` + `Hanken Grotesk`, light/dark modes, high-contrast outlines, monochrome risk badges) and `SettingsNotifier` persistence via `SharedPreferences`.
- **Trilingual Localization:** English (`en`), Malayalam (`ml`), and Hindi (`hi`) `.arb` dictionaries and generated `AppLocalizations`.
- **FastAPI Core & ORM:** `User`, `Student`, `Screening`, and `Intervention` models, Pydantic schemas, SQLite initializer (`init_db.py`), and 13-activity seed script (`seed_interventions.py`).
- **JWT & Password Security Primitives:** `bcrypt` hashing (`passlib`) and HS256 JWT token generation/verification (`python-jose`) in `backend/app/auth.py` and `/api/v1/auth/login`.
- **XGBoost + SHAP Pipeline Code:** Complete training (`ml/train_model.py`) and inference/SHAP (`ml/predictor.py`) implementation ready for trained `.joblib` artifacts.
- **Screening UI Flow:** `TeacherDashboard` -> `ScreeningQuestionnaireScreen` -> `ScreeningResultScreen` with diverging SHAP bar visualization.

---

## 2. Incomplete Implementations & Discovered Issues

| Area | Issue Found in Code | Impact |
| :--- | :--- | :--- |
| **Frontend API Base URL** | `ApiConfig.baseUrl` hardcodes `http://10.0.2.2:8000` | Times out on Web, Linux, and Windows |
| **Login Wiring** | `LoginScreen._handleLogin()` never calls `UserService.login()`; `apiModeProvider` is unused | No JWT token is stored during UI login; `/interventions/recommend` gets `401` |
| **Login Content-Type** | `UserService.login()` sends JSON, while `/api/v1/auth/login` requires `OAuth2PasswordRequestForm` (`x-www-form-urlencoded`) | API login call would fail with `422` if invoked as written |
| **List Response Parsing** | `ApiService._handleResponse` casts JSON to `Map<String, dynamic>`, while `getStudents`, `getScreenings`, `getInterventions`, `getUsers` expect `List` | Runtime type cast failure on list endpoints |
| **Backend Auth Gaps** | `users.py` and `screenings.py` lack `get_current_active_user` dependencies | User CRUD and screening routes are unauthenticated |
| **ML Artifacts & Dataset** | `ml/models/*.joblib` and WALS CSV are absent (`DATASET_PATH` points to `C:\Users\HARSHAN PV\...`) | `POST /screenings/predict` silently uses random mock fallback |
| **ML Target Leakage** | Difficulty features and `risk_level` labels are both derived from `neurodivergence_type` in `train_model.py` | 100% CV accuracy reflects synthetic mapping rather than clinical generalization |
| **Feature Key Mismatch** | `test_api.py` and `test_predictor.py` pass `reading_score` instead of `reading_difficulty` | Unrecognized keys default to `0` in `ScreeningPredictor._prepare_input()` |
| **Static Prototype Screens** | `ParentDashboard`, `StudentDashboard`, `AdminDashboard`, and clinical tags in `ScreeningQuestionnaireScreen` use mock data; `AdminDashboard` displays `"RF-1.2"` | Dashboards are not yet backed by live database records |
| **Outdated Widget Test** | `flutter_app/test/widget_test.dart` checks removed `LoginScreen` widgets (`Icons.psychology`, `'DEMO ROLE BYPASS'`, `TextFormField`) | Widget test fails against refactored monochrome `LoginScreen` |

---

## 3. Planned Next Milestones

1. **Fix Frontend–Backend Connectivity & Auth Wiring**
   - Make `ApiConfig.baseUrl` platform-adaptive (`127.0.0.1:8000` on Web/Desktop, `10.0.2.2:8000` on Android emulator).
   - Update `UserService.login()` to send `application/x-www-form-urlencoded` and wire `LoginScreen` to `/api/v1/auth/login` when API mode is active.
   - Add list-response support (`getList`) in `ApiService` for array endpoints.
2. **Harden Backend Security & Config**
   - Enforce `get_current_active_user` (and role checks) on `/api/v1/users` and `/api/v1/screenings`.
   - Load `SECRET_KEY`, `SQLALCHEMY_DATABASE_URL`, `CORS_ORIGINS`, and `WALS_DATASET_PATH` from environment variables (`.env`) instead of hardcoded values.
   - Parse numeric grades safely before passing `Student.grade` to `ScreeningPredictor`.
3. **Complete ML Validation & Tests**
   - Train and validate the XGBoost model with a non-leaking dataset/evaluation split.
   - Align `test_api.py` and `test_predictor.py` feature keys (`*_difficulty`) and use an isolated test SQLite database.
   - Update `flutter_app/test/widget_test.dart` to match the monochrome `LoginScreen`.
4. **Port Remaining Stitch Screens & Production Packaging**
   - Port `parent_progress_dashboard`, `interactive_child_screening_task`, and `activity_guide_phonics_flash_sequences` from `stitch_monochrome_hig_design_system`.
   - Containerize with Docker/PostgreSQL and build release Android APK (`flutter build apk --release`).
