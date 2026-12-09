# Project Structure

This guide maps every major directory and file in the **EasyLearn** repository to its role in the system.

---

## Top-Level Directory Layout

```text
EasyLearn/
├── README.md                              # Project overview, quick start, and documentation index
├── ARCHITECTURE.md                        # System architecture and Mermaid workflows
├── PROGRESS.md                            # Reality-checked phase tracker and 4-member team assignments
├── .gitignore                             # Ignore rules for Python, Flutter, DBs, secrets, and SDK archives
├── .pyrefly.json                          # IDE type-checker config (currently has Windows C:/ paths)
├── backend/                               # FastAPI REST API, SQLAlchemy ORM, ML training/inference, tests
├── flutter_app/                           # Cross-platform Flutter client (Android, Web, Desktop, iOS/macOS)
├── docs/                                  # Technical documentation and beginner architectural guide
├── stitch_monochrome_hig_design_system/   # Google Stitch "Quiet Monochrome" HTML/PNG UI mockups & DESIGN.md
└── stitch_monochrome_hig_design_system.zip# Archive copy of Stitch design exports
```

---

## Backend (`backend/`)

| Path | Responsibility |
| :--- | :--- |
| [backend/requirements.txt](file:///home/vishnu-prakash-p-k/Ubuntu_Restored_Backup/EasyLearn/backend/requirements.txt) | Python package dependencies (FastAPI, Uvicorn, SQLAlchemy, Pydantic, XGBoost, SHAP, scikit-learn, passlib, python-jose) |
| [backend/.env.example](file:///home/vishnu-prakash-p-k/Ubuntu_Restored_Backup/EasyLearn/backend/.env.example) | Template documenting security, database, CORS, and ML dataset configuration variables |
| [backend/init_db.py](file:///home/vishnu-prakash-p-k/Ubuntu_Restored_Backup/EasyLearn/backend/init_db.py) | Script that creates SQLite tables (`users`, `students`, `screenings`, `interventions`) |
| [backend/seed_interventions.py](file:///home/vishnu-prakash-p-k/Ubuntu_Restored_Backup/EasyLearn/backend/seed_interventions.py) | Populates 13 starter intervention activities across 6 domains |
| [backend/app/main.py](file:///home/vishnu-prakash-p-k/Ubuntu_Restored_Backup/EasyLearn/backend/app/main.py) | FastAPI entrypoint, CORS middleware, `/`, `/health`, and `/api/v1/*` router registration |
| [backend/app/database.py](file:///home/vishnu-prakash-p-k/Ubuntu_Restored_Backup/EasyLearn/backend/app/database.py) | SQLAlchemy engine (`sqlite:///./learning_difficulty.db`), `SessionLocal`, `Base`, and `get_db()` |
| [backend/app/auth.py](file:///home/vishnu-prakash-p-k/Ubuntu_Restored_Backup/EasyLearn/backend/app/auth.py) | JWT HS256 creation/decoding, `CryptContext` (bcrypt), `OAuth2PasswordBearer`, `get_current_user` |
| [backend/app/api/auth.py](file:///home/vishnu-prakash-p-k/Ubuntu_Restored_Backup/EasyLearn/backend/app/api/auth.py) | `POST /api/v1/auth/login` and `GET /api/v1/auth/me` |
| [backend/app/api/users.py](file:///home/vishnu-prakash-p-k/Ubuntu_Restored_Backup/EasyLearn/backend/app/api/users.py) | User CRUD (`/api/v1/users`) with bcrypt password hashing |
| [backend/app/api/students.py](file:///home/vishnu-prakash-p-k/Ubuntu_Restored_Backup/EasyLearn/backend/app/api/students.py) | JWT-protected student CRUD + lookup by external `student_id` (`/api/v1/students`) |
| [backend/app/api/screenings.py](file:///home/vishnu-prakash-p-k/Ubuntu_Restored_Backup/EasyLearn/backend/app/api/screenings.py) | Screening persistence, history queries, and `POST /api/v1/screenings/predict` |
| [backend/app/api/interventions.py](file:///home/vishnu-prakash-p-k/Ubuntu_Restored_Backup/EasyLearn/backend/app/api/interventions.py) | JWT-protected intervention CRUD + SHAP-matched `POST /api/v1/interventions/recommend` |
| `backend/app/models/` | ORM table definitions: [user.py](file:///home/vishnu-prakash-p-k/Ubuntu_Restored_Backup/EasyLearn/backend/app/models/user.py), [student.py](file:///home/vishnu-prakash-p-k/Ubuntu_Restored_Backup/EasyLearn/backend/app/models/student.py), [screening.py](file:///home/vishnu-prakash-p-k/Ubuntu_Restored_Backup/EasyLearn/backend/app/models/screening.py), [intervention.py](file:///home/vishnu-prakash-p-k/Ubuntu_Restored_Backup/EasyLearn/backend/app/models/intervention.py) |
| `backend/app/schemas/` | Pydantic request/response schemas: [user.py](file:///home/vishnu-prakash-p-k/Ubuntu_Restored_Backup/EasyLearn/backend/app/schemas/user.py), [student.py](file:///home/vishnu-prakash-p-k/Ubuntu_Restored_Backup/EasyLearn/backend/app/schemas/student.py), [screening.py](file:///home/vishnu-prakash-p-k/Ubuntu_Restored_Backup/EasyLearn/backend/app/schemas/screening.py), [intervention.py](file:///home/vishnu-prakash-p-k/Ubuntu_Restored_Backup/EasyLearn/backend/app/schemas/intervention.py) |
| [backend/ml/train_model.py](file:///home/vishnu-prakash-p-k/Ubuntu_Restored_Backup/EasyLearn/backend/ml/train_model.py) | WALS CSV feature engineering, `StandardScaler`, `XGBClassifier` training, 5-fold CV, `.joblib` artifact export |
| [backend/ml/predictor.py](file:///home/vishnu-prakash-p-k/Ubuntu_Restored_Backup/EasyLearn/backend/ml/predictor.py) | `ScreeningPredictor` class, `shap.TreeExplainer`, `get_top_features`, `get_class_probabilities` |
| [backend/tests/test_api.py](file:///home/vishnu-prakash-p-k/Ubuntu_Restored_Backup/EasyLearn/backend/tests/test_api.py) | `unittest` API tests using FastAPI `TestClient` |
| [backend/tests/test_predictor.py](file:///home/vishnu-prakash-p-k/Ubuntu_Restored_Backup/EasyLearn/backend/tests/test_predictor.py) | `unittest` suite for `ScreeningPredictor` (requires trained `.joblib` artifacts) |

---

## Frontend (`flutter_app/`)

| Path | Responsibility |
| :--- | :--- |
| [flutter_app/pubspec.yaml](file:///home/vishnu-prakash-p-k/Ubuntu_Restored_Backup/EasyLearn/flutter_app/pubspec.yaml) | Dart SDK constraint (`^3.10.8`), Riverpod, `shared_preferences`, `http`, `google_fonts`, `flutter_localizations` |
| [flutter_app/l10n.yaml](file:///home/vishnu-prakash-p-k/Ubuntu_Restored_Backup/EasyLearn/flutter_app/l10n.yaml) | Configures Flutter codegen from `lib/localization/app_en.arb` into `AppLocalizations` |
| [flutter_app/lib/main.dart](file:///home/vishnu-prakash-p-k/Ubuntu_Restored_Backup/EasyLearn/flutter_app/lib/main.dart) | Initializes `SharedPreferences`, Riverpod `ProviderScope`, `MaterialApp` themes, locales, and named routes |
| [flutter_app/lib/core/theme/app_theme.dart](file:///home/vishnu-prakash-p-k/Ubuntu_Restored_Backup/EasyLearn/flutter_app/lib/core/theme/app_theme.dart) | "Quiet Monochrome" light/dark `ThemeData`, `Manrope` + `Hanken Grotesk` typography, `buildRiskBadge()` |
| [flutter_app/lib/core/config/app_theme.dart](file:///home/vishnu-prakash-p-k/Ubuntu_Restored_Backup/EasyLearn/flutter_app/lib/core/config/app_theme.dart) | Barrel re-export of `../theme/app_theme.dart` |
| [flutter_app/lib/providers/settings_provider.dart](file:///home/vishnu-prakash-p-k/Ubuntu_Restored_Backup/EasyLearn/flutter_app/lib/providers/settings_provider.dart) | `SettingsState` & `SettingsNotifier` persisted via `SharedPreferences` |
| [flutter_app/lib/providers/api_mode_provider.dart](file:///home/vishnu-prakash-p-k/Ubuntu_Restored_Backup/EasyLearn/flutter_app/lib/providers/api_mode_provider.dart) | `ApiModeNotifier` boolean toggle (`false` = Demo Mode, currently unwired in UI) |
| `flutter_app/lib/services/` | REST clients: `api_config.dart`, `api_service.dart`, `auth_service.dart`, `user_service.dart`, `student_service.dart`, `screening_service.dart`, `intervention_service.dart` |
| `flutter_app/lib/features/auth/screens/` | [login_screen.dart](file:///home/vishnu-prakash-p-k/Ubuntu_Restored_Backup/EasyLearn/flutter_app/lib/features/auth/screens/login_screen.dart) — Monochrome role selector, inputs, super-admin bypass (`harshanpv3@gmail.com`) |
| `flutter_app/lib/features/teacher/screens/` | [teacher_dashboard.dart](file:///home/vishnu-prakash-p-k/Ubuntu_Restored_Backup/EasyLearn/flutter_app/lib/features/teacher/screens/teacher_dashboard.dart) — Classroom 4-B roster, search/filter chips, launches `ScreeningQuestionnaireScreen` |
| `flutter_app/lib/features/parent/screens/` | [parent_dashboard.dart](file:///home/vishnu-prakash-p-k/Ubuntu_Restored_Backup/EasyLearn/flutter_app/lib/features/parent/screens/parent_dashboard.dart) — Mock children list & detail view, launches `ScreeningQuestionnaireScreen` |
| `flutter_app/lib/features/student/screens/` | [student_dashboard.dart](file:///home/vishnu-prakash-p-k/Ubuntu_Restored_Backup/EasyLearn/flutter_app/lib/features/student/screens/student_dashboard.dart) — Static daily activity & progress prototype |
| `flutter_app/lib/features/admin/screens/` | [admin_dashboard.dart](file:///home/vishnu-prakash-p-k/Ubuntu_Restored_Backup/EasyLearn/flutter_app/lib/features/admin/screens/admin_dashboard.dart) — Static system health & audit log prototype |
| `flutter_app/lib/features/screening/screens/` | [screening_questionnaire_screen.dart](file:///home/vishnu-prakash-p-k/Ubuntu_Restored_Backup/EasyLearn/flutter_app/lib/features/screening/screens/screening_questionnaire_screen.dart) & [screening_result_screen.dart](file:///home/vishnu-prakash-p-k/Ubuntu_Restored_Backup/EasyLearn/flutter_app/lib/features/screening/screens/screening_result_screen.dart) |
| `flutter_app/lib/features/settings/screens/` | [settings_screen.dart](file:///home/vishnu-prakash-p-k/Ubuntu_Restored_Backup/EasyLearn/flutter_app/lib/features/settings/screens/settings_screen.dart) — Live text scale preview, theme mode, contrast/motion toggles, language picker |
| `flutter_app/lib/shared/widgets/` | Reusable `AppButton`, `AppTextField`, and `RiskIndicator` widgets |
| `flutter_app/lib/localization/` | `.arb` dictionaries (`en`, `ml`, `hi`) and generated `AppLocalizations` Dart classes |
| `flutter_app/test/` | [settings_notifier_test.dart](file:///home/vishnu-prakash-p-k/Ubuntu_Restored_Backup/EasyLearn/flutter_app/test/settings_notifier_test.dart) & [widget_test.dart](file:///home/vishnu-prakash-p-k/Ubuntu_Restored_Backup/EasyLearn/flutter_app/test/widget_test.dart) |
| `flutter_app/{android,ios,linux,macos,web,windows}/` | Standard Flutter platform runner folders |

---

## Stitch Design System Mapping (`stitch_monochrome_hig_design_system/`)

The Stitch export contains `quiet_monochrome/DESIGN.md` plus static HTML/CSS (`code.html`) and screenshot (`screen.png`) references for the Apple-monochrome UI redesign:

| Stitch Mockup Folder | Current Flutter Equivalent / Porting Status |
| :--- | :--- |
| `quiet_monochrome/DESIGN.md` | **Ported** into [app_theme.dart](file:///home/vishnu-prakash-p-k/Ubuntu_Restored_Backup/EasyLearn/flutter_app/lib/core/theme/app_theme.dart) |
| `neuroloom_authentication_role_selection/` | **Ported** to [login_screen.dart](file:///home/vishnu-prakash-p-k/Ubuntu_Restored_Backup/EasyLearn/flutter_app/lib/features/auth/screens/login_screen.dart) |
| `teacher_classroom_dashboard/` | **Ported** to [teacher_dashboard.dart](file:///home/vishnu-prakash-p-k/Ubuntu_Restored_Backup/EasyLearn/flutter_app/lib/features/teacher/screens/teacher_dashboard.dart) (uses mock roster) |
| `student_assessment_questionnaire/` | **Ported** to [screening_questionnaire_screen.dart](file:///home/vishnu-prakash-p-k/Ubuntu_Restored_Backup/EasyLearn/flutter_app/lib/features/screening/screens/screening_questionnaire_screen.dart) |
| `assessment_report_explainable_ai_dashboard/` | **Ported** to [screening_result_screen.dart](file:///home/vishnu-prakash-p-k/Ubuntu_Restored_Backup/EasyLearn/flutter_app/lib/features/screening/screens/screening_result_screen.dart) |
| `accessibility_display_settings/` & `settings_accessibility/` | **Ported** to [settings_screen.dart](file:///home/vishnu-prakash-p-k/Ubuntu_Restored_Backup/EasyLearn/flutter_app/lib/features/settings/screens/settings_screen.dart) |
| `parent_progress_dashboard/` | **Not yet ported** (`parent_dashboard.dart` still uses Phase 1 gradient/colorful styling) |
| `interactive_child_screening_task/`, `neuroloom_cognitive_screening_learning/`, `activity_guide_phonics_flash_sequences/` | **Not yet ported** (static HTML/PNG mockups only) |
