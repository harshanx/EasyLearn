# System Architecture

This document describes the **actual implemented architecture** of EasyLearn across the Flutter client, FastAPI backend, SQLite database, and XGBoost/SHAP ML engine, including current integration boundaries.

---

## 1. Overall System Architecture

EasyLearn follows a three-tier client–server architecture with an embedded ML/XAI inference module inside the FastAPI process.

```mermaid
flowchart TB
    subgraph ClientTier["Client Tier (flutter_app)"]
        App["MyApp (main.dart)"]
        Theme["AppTheme (Quiet Monochrome)"]
        L10n["AppLocalizations (en / ml / hi)"]
        Providers["Riverpod Providers\nsettingsProvider, apiModeProvider"]
        Screens["Feature Screens\nLogin, Teacher, Parent, Student, Admin,\nScreeningQuestionnaire, ScreeningResult, Settings"]
        Svc["Service Layer\nApiService, AuthService, UserService,\nStudentService, ScreeningService, InterventionService"]

        App --> Theme
        App --> L10n
        App --> Providers
        App --> Screens
        Screens --> Svc
        Screens --> Providers
    end

    subgraph ApiTier["Backend API Tier (backend/app)"]
        FastAPI["FastAPI App (main.py)\nCORS: allow_origins=['*']"]
        AuthMod["auth.py\nJWT HS256 + bcrypt + OAuth2PasswordBearer"]
        RAuth["/api/v1/auth"]
        RUsers["/api/v1/users"]
        RStudents["/api/v1/students"]
        RScreenings["/api/v1/screenings"]
        RInterventions["/api/v1/interventions"]
        DBLayer["database.py\nSessionLocal + get_db()"]

        FastAPI --> RAuth
        FastAPI --> RUsers
        FastAPI --> RStudents
        FastAPI --> RScreenings
        FastAPI --> RInterventions
        RAuth --> AuthMod
        RStudents --> AuthMod
        RInterventions --> AuthMod
        RAuth --> DBLayer
        RUsers --> DBLayer
        RStudents --> DBLayer
        RScreenings --> DBLayer
        RInterventions --> DBLayer
    end

    subgraph MLTier["ML & Explainability Tier (backend/ml)"]
        Predictor["ScreeningPredictor (predictor.py)\nLazy singleton get_predictor()"]
        Scaler["StandardScaler (scaler.joblib)"]
        Model["XGBClassifier (screening_model.joblib)"]
        Explainer["shap.TreeExplainer"]
        Fallback["Mock Random Predictor\n(if .joblib files missing)"]
        Trainer["Offline Trainer (train_model.py)\nWALS CSV -> .joblib artifacts"]

        Predictor --> Scaler --> Model --> Explainer
        Trainer -. "produces" .-> Scaler
        Trainer -. "produces" .-> Model
    end

    SQLite[("SQLite Database\nlearning_difficulty.db\nusers, students, screenings, interventions")]

    Svc -- "HTTP JSON\nApiConfig.baseUrl" --> FastAPI
    RScreenings -- "try get_predictor()" --> Predictor
    RScreenings -- "except -> fallback" --> Fallback
    DBLayer --> SQLite
```

---

## 2. Flutter Frontend Architecture

The Flutter application is organized by feature under `flutter_app/lib/`, with shared theme tokens, Riverpod providers, localization delegates, and HTTP service classes.

```mermaid
flowchart TD
    Main["main.dart\nProviderScope + SharedPreferences override"] --> MyApp["MyApp (ConsumerWidget)"]
    MyApp -->|"loggedInRole == null"| Login["LoginScreen"]
    MyApp -->|"loggedInRole == 'teacher'"| Teacher["TeacherDashboard"]
    MyApp -->|"loggedInRole == 'parent'"| Parent["ParentDashboard"]
    MyApp -->|"loggedInRole == 'student'"| Student["StudentDashboard"]
    MyApp -->|"loggedInRole == 'admin'"| Admin["AdminDashboard"]

    Login -->|"Developer bypass or standard tap"| Teacher
    Login --> Parent
    Login --> Student
    Login --> Admin
    Login --> Settings["SettingsScreen"]

    Teacher -->|"Tap student or Start Screen"| Quest["ScreeningQuestionnaireScreen"]
    Parent -->|"Tap New Screening"| Quest
    Quest -->|"ScreeningService.predictScreening()"| Result["ScreeningResultScreen"]
    Result -->|"InterventionService.getRecommendations()"| Result

    Teacher --> Settings
    Parent --> Settings
    Student --> Settings
    Admin --> Settings

    Settings -->|"updates"| SettingsProv["settingsProvider (SettingsNotifier)"]
    SettingsProv -->|"persists to"| SP[("SharedPreferences")]
```

---

## 3. FastAPI Backend Architecture

The backend is a modular FastAPI application (`backend/app/main.py`) that isolates HTTP routing (`api/`), validation (`schemas/`), ORM persistence (`models/`), database connectivity (`database.py`), security (`auth.py`), and ML inference (`ml/`).

```mermaid
flowchart LR
    Main["app/main.py"] --> Routers

    subgraph Routers["API Routers (app/api)"]
        AuthR["auth.py\n/login, /me"]
        UsersR["users.py\nCRUD /users"]
        StudentsR["students.py\nCRUD /students\n(JWT protected)"]
        ScreeningsR["screenings.py\nCRUD + /predict"]
        InterventionsR["interventions.py\nCRUD + /recommend\n(JWT protected)"]
    end

    subgraph Schemas["Pydantic Schemas (app/schemas)"]
        UserS["user.py"]
        StudentS["student.py"]
        ScreeningS["screening.py\nJSON Text validator"]
        InterventionS["intervention.py"]
    end

    subgraph Models["SQLAlchemy ORM (app/models)"]
        UserM["User (users)"]
        StudentM["Student (students)"]
        ScreeningM["Screening (screenings)"]
        InterventionM["Intervention (interventions)"]
    end

    Routers --> Schemas
    Routers --> Models
    AuthR --> AuthUtil["app/auth.py\nHS256 JWT + bcrypt"]
    StudentsR --> AuthUtil
    InterventionsR --> AuthUtil
    ScreeningsR --> MLPred["ml/predictor.py"]
```

---

## 4. Authentication Workflow

The codebase currently has **two distinct authentication paths**: a backend OAuth2/JWT implementation (ready for API clients) and a client-side `LoginScreen` flow that currently navigates locally without calling `/api/v1/auth/login`.

```mermaid
sequenceDiagram
    actor User
    participant LoginUI as "LoginScreen (Flutter)"
    participant Settings as "SettingsNotifier"
    participant UserSvc as "UserService (Flutter)"
    participant AuthAPI as "POST /api/v1/auth/login"
    participant DB as "SQLite (users)"

    Note over User,Settings: Current Active UI Path in login_screen.dart
    User->>LoginUI: Select role + enter identifier & password
    alt identifier == "harshanpv3@gmail.com"
        LoginUI->>Settings: setLoggedInRole(role.name)
        LoginUI->>User: Navigate to Role Portal (isSuperAdmin = true)
    else any non-empty input
        LoginUI->>Settings: setLoggedInRole(role.name)
        LoginUI->>User: Navigate to Role Dashboard (isSuperAdmin = false)
    end

    Note over UserSvc,DB: Implemented Backend JWT Flow (not yet wired to LoginScreen)
    UserSvc->>AuthAPI: OAuth2PasswordRequestForm (username, password)
    AuthAPI->>DB: Query User by username
    DB-->>AuthAPI: User row (hashed_password)
    AuthAPI->>AuthAPI: verify_password() via passlib bcrypt
    alt valid credentials
        AuthAPI-->>UserSvc: 200 OK {access_token, token_type: "bearer", user}
    else invalid credentials
        AuthAPI-->>UserSvc: 401 Unauthorized
    end
```

---

## 5. Student Screening Workflow

A live screening starts from `TeacherDashboard` or `ParentDashboard`, collects 6 domain Likert scores (`1`–`5`), invokes `/api/v1/screenings/predict`, and displays SHAP explanations and intervention recommendations on `ScreeningResultScreen`.

```mermaid
sequenceDiagram
    actor Educator as "Teacher / Parent"
    participant Dash as "TeacherDashboard / ParentDashboard"
    participant Quest as "ScreeningQuestionnaireScreen"
    participant ScreenSvc as "ScreeningService"
    participant ScreenAPI as "POST /api/v1/screenings/predict"
    participant IntSvc as "InterventionService"
    participant IntAPI as "POST /api/v1/interventions/recommend"
    participant Result as "ScreeningResultScreen"

    Educator->>Dash: Select student & start screening
    Dash->>Quest: Navigate with studentId, studentName, grade
    Educator->>Quest: Rate 6 difficulty domains (1-5) & optional clinical tags
    Educator->>Quest: Tap "Run Explainable AI Assessment"
    Quest->>ScreenSvc: predictScreening(studentId, _scores)
    ScreenSvc->>ScreenAPI: POST {"student_id", "features"}
    ScreenAPI-->>ScreenSvc: 200 ScreeningResponse (risk_level, probability, shap_explanation, top_features, class_probabilities)
    Quest->>Result: Navigator.pushReplacement(result, scores)
    Result->>IntSvc: getRecommendations(age=9, grade='4', topFeatures, riskLevel)
    IntSvc->>IntAPI: POST RecommendationRequest (with Bearer token if stored)
    IntAPI-->>IntSvc: {"recommendations": [...]} (up to 3)
    Result-->>Educator: Render risk badge, probability bar, diverging SHAP bars, & interventions
```

---

## 6. ML Prediction & SHAP Explanation Workflow

Inside `backend/app/api/screenings.py`, `predict_screening()` attempts to run `ScreeningPredictor` (`backend/ml/predictor.py`) and falls back to mock random values if trained `.joblib` artifacts do not exist.

```mermaid
flowchart TD
    Req["POST /api/v1/screenings/predict\n{student_id, features}"] --> Lookup["Query Student by external student_id"]
    Lookup -->|"Not found"| Err404["HTTP 404 Student not found"]
    Lookup -->|"Found"| Fill["Fill age & grade from Student if omitted"]
    Fill --> TryPred{"Load get_predictor()\nml/models/*.joblib"}

    TryPred -->|"Files missing / Exception"| Fallback["Mock Fallback\nrandom probability in [0.3, 0.95]\nrisk_level: Elevated or Lower\n4 static SHAP keys"]
    TryPred -->|"Loaded"| Prep["_prepare_input()\nAlign 12 FEATURE_COLUMNS\nApply FEATURE_DEFAULTS for UI prefs"]

    Prep --> Scale["scaler.transform(input_df)"]
    Scale --> Proba["XGBClassifier.predict_proba()\nargmax -> predicted_class, probability\nclass_probabilities dict"]
    Scale --> ShapCalc["shap.TreeExplainer.shap_values()\nSlice predicted_class attributions"]
    ShapCalc --> TopFeats["get_top_features(top_n=4)\nSort by abs(SHAP) descending"]

    Proba --> Persist
    TopFeats --> Persist
    Fallback --> Persist

    Persist["Save Screening row in SQLite\n(features_data & shap_explanation as JSON)"] --> Resp["Return ScreeningResponse\n(+ transient top_features & class_probabilities)"]
```

---

## 7. Database Entity Relationship Diagram

Four tables are defined in `backend/app/models/`: `users`, `students`, `screenings`, and `interventions`.

```mermaid
erDiagram
    USERS ||--o{ STUDENTS : "parent_id (1:N)"
    STUDENTS ||--o{ SCREENINGS : "student_id (1:N)"

    USERS {
        int id PK
        string username UK
        string email UK
        string hashed_password
        enum role "parent|teacher|student|admin"
        string full_name
        datetime created_at
        datetime updated_at
    }

    STUDENTS {
        int id PK
        string student_id UK "External ID e.g. STU001"
        string full_name
        int age
        string grade
        int parent_id FK
        datetime created_at
        datetime updated_at
    }

    SCREENINGS {
        int id PK
        int student_id FK
        datetime screening_date
        string risk_level "None|Mild|Moderate|Elevated"
        float model_probability
        text features_data "JSON string"
        text shap_explanation "JSON string"
        datetime created_at
    }

    INTERVENTIONS {
        int id PK
        string title
        text description
        enum category "reading|writing|memory|attention|math|social|general"
        enum difficulty_level "beginner|intermediate|advanced"
        int age_range_min
        int age_range_max
        string grade_levels "Comma-separated e.g. 1,2,3"
        int duration_minutes
        text instructions
        text materials_needed
        text learning_objectives
        datetime created_at
        datetime updated_at
    }
```

---

## 8. Frontend-to-Backend API Communication Flow

`ApiService` wraps `package:http` to send JSON requests to `ApiConfig.baseUrl` with optional JWT bearer authorization from `AuthService`.

```mermaid
sequenceDiagram
    participant Feature as "Flutter Screen / Domain Service"
    participant ApiSvc as "ApiService"
    participant AuthSvc as "AuthService (SharedPreferences)"
    participant Http as "http.Client"
    participant FastAPI as "FastAPI Backend (port 8000)"

    Feature->>ApiSvc: get / post / put / delete(endpoint, body, requireAuth)
    alt requireAuth == true
        ApiSvc->>AuthSvc: getToken()
        AuthSvc-->>ApiSvc: auth_token (if stored)
        ApiSvc->>ApiSvc: Add Authorization: Bearer <token>
    end
    ApiSvc->>Http: Request to ApiConfig.baseUrl + endpoint (30s timeout)
    Http->>FastAPI: HTTP JSON Request
    FastAPI-->>Http: HTTP Response
    alt 2xx & body non-empty
        ApiSvc-->>Feature: jsonDecode(body) as Map<String, dynamic>
    else 401
        ApiSvc-->>Feature: throw Exception('Unauthorized: Please login again')
    else other non-2xx
        ApiSvc-->>Feature: throw Exception('HTTP Error: statusCode - body')
    end
```

---

## Related Documentation

- [docs/PROJECT_STRUCTURE.md](docs/PROJECT_STRUCTURE.md)
- [docs/FRONTEND.md](docs/FRONTEND.md)
- [docs/BACKEND.md](docs/BACKEND.md)
- [docs/ML_PIPELINE.md](docs/ML_PIPELINE.md)
- [docs/DATABASE.md](docs/DATABASE.md)
- [docs/API_REFERENCE.md](docs/API_REFERENCE.md)
