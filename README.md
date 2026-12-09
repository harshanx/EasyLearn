# EasyLearn — AI-Based Learning Difficulty Screening & Explainable Intervention Platform

EasyLearn is an academic final-year platform designed to screen student learning difficulties across six cognitive domains using an XGBoost multi-class classifier, explain predictions with SHAP (SHapley Additive exPlanations), and recommend targeted learning interventions for parents, teachers, students, and administrators.

---

## Documentation Index

| Document | Description |
| :--- | :--- |
| [ARCHITECTURE.md](ARCHITECTURE.md) | End-to-end system architecture, component relationships, and Mermaid workflows |
| [docs/PROJECT_STRUCTURE.md](docs/PROJECT_STRUCTURE.md) | Complete directory/file guide and Stitch-to-Flutter mapping |
| [docs/FRONTEND.md](docs/FRONTEND.md) | Flutter app architecture, Riverpod providers, screens, localization, and API services |
| [docs/BACKEND.md](docs/BACKEND.md) | FastAPI application, routers, auth, recommendation logic, and known gaps |
| [docs/ML_PIPELINE.md](docs/ML_PIPELINE.md) | WALS feature engineering, StandardScaler, XGBoost classifier, SHAP TreeExplainer, and fallback behavior |
| [docs/API_REFERENCE.md](docs/API_REFERENCE.md) | REST endpoints, HTTP methods, auth status, and request/response payloads |
| [docs/DATABASE.md](docs/DATABASE.md) | SQLAlchemy ORM models, SQLite schema, and entity-relationship diagram |
| [docs/SETUP.md](docs/SETUP.md) | Ubuntu development environment setup for Flutter, FastAPI, ML, and SQLite |
| [docs/DEVELOPMENT_WORKFLOW.md](docs/DEVELOPMENT_WORKFLOW.md) | Running, testing, debugging, and extending EasyLearn |
| [docs/ROADMAP.md](docs/ROADMAP.md) | Reality-checked implementation status, discovered issues, and upcoming milestones |
| [docs/beginner_guide.md](docs/beginner_guide.md) | Conceptual primer for Flutter, FastAPI, ML classification, and SHAP |
| [PROGRESS.md](PROGRESS.md) | Team progress tracker and task assignments |

---

## Key Features

- **Role-Based Flutter Client (`flutter_app/`):** Dedicated views for **Teacher**, **Parent**, **Student**, and **Admin**, plus a developer role-switcher bypass (`harshanpv3@gmail.com`) in [login_screen.dart](flutter_app/lib/features/auth/screens/login_screen.dart).
- **Trilingual & Accessible UI:** English (`en`), Malayalam (`ml`), and Hindi (`hi`) via `.arb` localization files, plus persistent light/dark theme, text scale (`100%`–`140%`), high-contrast borders, and reduced-motion preferences in [settings_provider.dart](flutter_app/lib/providers/settings_provider.dart).
- **Quiet Monochrome Design System:** Implemented in [app_theme.dart](flutter_app/lib/core/theme/app_theme.dart) using `Manrope` and `Hanken Grotesk` typography, hairline card borders, and monochrome risk badges, aligned with `stitch_monochrome_hig_design_system`.
- **FastAPI REST Backend (`backend/`):** Modular routers for authentication, users, students, screenings, and interventions backed by SQLAlchemy + SQLite (`learning_difficulty.db`).
- **XGBoost + SHAP Explainable Screening (`backend/ml/`):** Predicts four risk levels (`None`, `Mild`, `Moderate`, `Elevated`), outputs class probability distributions, extracts per-feature SHAP attributions, and matches top contributing domains to age/grade-appropriate interventions.

---

## System Architecture Overview

```mermaid
flowchart LR
    subgraph Client["Flutter App (flutter_app)"]
        UI["Screens & Role Dashboards"]
        State["Riverpod Providers (Settings / API Mode)"]
        Services["HTTP Services (Screening, Intervention, User, Student)"]
        Prefs["SharedPreferences (Theme, Locale, JWT)"]
        UI --> State
        UI --> Services
        State --> Prefs
        Services --> Prefs
    end

    subgraph Backend["FastAPI Server (backend/app)"]
        API["REST Routers (/api/v1/*)"]
        Auth["JWT HS256 & bcrypt (auth.py)"]
        Rec["Rule-Based Recommendation Engine"]
        ORM["SQLAlchemy ORM"]
        API --> Auth
        API --> Rec
        API --> ORM
    end

    subgraph ML["ML & XAI Engine (backend/ml)"]
        Scaler["StandardScaler"]
        XGB["XGBClassifier (4 classes)"]
        SHAP["shap.TreeExplainer"]
        Fallback["Mock Fallback (when .joblib absent)"]
        Scaler --> XGB --> SHAP
    end

    DB[("SQLite DB\nlearning_difficulty.db")]

    Services -- "HTTP JSON (port 8000)" --> API
    API -- "predict()" --> ML
    ORM --> DB
```

---

## Tech Stack

| Layer | Technologies | Source |
| :--- | :--- | :--- |
| **Mobile / Web / Desktop UI** | Flutter (`SDK ^3.10.8`), Dart, Material 3, Cupertino Icons, Google Fonts | [flutter_app/pubspec.yaml](flutter_app/pubspec.yaml) |
| **State & Persistence** | `flutter_riverpod`, `shared_preferences`, `http`, `flutter_localizations` | [flutter_app/pubspec.yaml](flutter_app/pubspec.yaml) |
| **Backend API** | Python 3.14, FastAPI, Uvicorn, Pydantic v2, SQLAlchemy | [backend/requirements.txt](backend/requirements.txt) |
| **Authentication** | `python-jose[cryptography]` (HS256 JWT), `passlib[bcrypt]`, OAuth2 Bearer | [backend/app/auth.py](backend/app/auth.py) |
| **ML & XAI** | `xgboost`, `scikit-learn`, `shap`, `pandas`, `numpy`, `joblib` | [backend/ml/train_model.py](backend/ml/train_model.py), [backend/ml/predictor.py](backend/ml/predictor.py) |
| **Database** | SQLite (`sqlite:///./learning_difficulty.db`) | [backend/app/database.py](backend/app/database.py) |

---

## Quick Start

> For full Ubuntu setup, environment variables, and troubleshooting, see [docs/SETUP.md](docs/SETUP.md).

### 1. Start the FastAPI Backend

```bash
cd backend
python3 -m venv venv
source venv/bin/activate
pip install -r requirements.txt
python init_db.py
python seed_interventions.py
uvicorn app.main:app --reload --host 127.0.0.1 --port 8000
```

Interactive API docs are then served at `http://127.0.0.1:8000/docs` and `http://127.0.0.1:8000/redoc`.

### 2. Run the Flutter Frontend

> **Note:** [api_config.dart](flutter_app/lib/services/api_config.dart) defaults `baseUrl` to `http://10.0.2.2:8000` (Android emulator loopback). Change it to `http://127.0.0.1:8000` when running on Chrome or Linux desktop.

```bash
cd flutter_app
flutter gen-l10n
flutter pub get
flutter run -d chrome
```

---

## Important Caveats (Reality Check)

Inspecting the codebase directly reveals several important gaps to keep in mind when studying or extending the project (detailed in [docs/ROADMAP.md](docs/ROADMAP.md)):

1. **Trained ML artifacts (`.joblib`) & WALS CSV dataset are not in git:** Without `backend/ml/models/*.joblib`, `POST /api/v1/screenings/predict` falls back to simulated random scores ([screenings.py](backend/app/api/screenings.py#L70-L81)).
2. **Login screen currently uses client-side navigation:** `LoginScreen._handleLogin()` does not yet call `UserService.login()`, and `UserService.login()` sends JSON instead of `OAuth2PasswordRequestForm` form-urlencoded data.
3. **Auth coverage varies by router:** `students` and `interventions` require JWT bearer tokens, while `users` and `screenings` endpoints currently do not.
4. **`ApiService` expects JSON objects:** List-returning endpoints (`GET /students`, `GET /screenings`, `GET /interventions`, `GET /users`) return JSON arrays, which conflicts with `ApiService._handleResponse` casting to `Map<String, dynamic>`.
