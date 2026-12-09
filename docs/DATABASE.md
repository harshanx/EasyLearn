# Database Schema (`SQLite` + `SQLAlchemy`)

EasyLearn persists relational data in a local SQLite database configured in [backend/app/database.py](file:///home/vishnu-prakash-p-k/Ubuntu_Restored_Backup/EasyLearn/backend/app/database.py) (`SQLALCHEMY_DATABASE_URL = "sqlite:///./learning_difficulty.db"`).

---

## Entity Relationship Diagram

```mermaid
erDiagram
    USERS ||--o{ STUDENTS : "parent_id -> users.id"
    STUDENTS ||--o{ SCREENINGS : "student_id -> students.id"

    USERS {
        int id PK
        string username UK "NOT NULL, indexed"
        string email UK "NOT NULL, indexed"
        string hashed_password "NOT NULL (bcrypt)"
        enum role "parent|teacher|student|admin"
        string full_name "nullable"
        datetime created_at
        datetime updated_at
    }

    STUDENTS {
        int id PK
        string student_id UK "NOT NULL, indexed (e.g. STU001)"
        string full_name "NOT NULL"
        int age "nullable"
        string grade "nullable"
        int parent_id FK "-> users.id"
        datetime created_at
        datetime updated_at
    }

    SCREENINGS {
        int id PK
        int student_id FK "-> students.id, NOT NULL"
        datetime screening_date
        string risk_level "None|Mild|Moderate|Elevated (or Lower in fallback)"
        float model_probability
        text features_data "JSON string"
        text shap_explanation "JSON string"
        datetime created_at
    }

    INTERVENTIONS {
        int id PK
        string title "NOT NULL"
        text description "NOT NULL"
        enum category "reading|writing|memory|attention|math|social|general"
        enum difficulty_level "beginner|intermediate|advanced"
        int age_range_min "default 5"
        int age_range_max "default 18"
        string grade_levels "Comma-separated e.g. 1,2,3"
        int duration_minutes "default 15"
        text instructions
        text materials_needed
        text learning_objectives
        datetime created_at
        datetime updated_at
    }
```

---

## Table Details

### 1. `users` ([app/models/user.py](file:///home/vishnu-prakash-p-k/Ubuntu_Restored_Backup/EasyLearn/backend/app/models/user.py))
- Stores account credentials and roles (`UserRole`: `parent`, `teacher`, `student`, `admin`; defaults to `parent`).
- Relationships: `students` (`one-to-many` with `Student`).

### 2. `students` ([app/models/student.py](file:///home/vishnu-prakash-p-k/Ubuntu_Restored_Backup/EasyLearn/backend/app/models/student.py))
- Maintains both an internal integer primary key (`id`) and a unique external identifier (`student_id`, e.g., `STU001`) used by `POST /api/v1/screenings/predict` and `GET /api/v1/students/by-student-id/{student_external_id}`.
- Relationships: `parent` (`User`), `screenings` (`one-to-many` with `Screening`).

### 3. `screenings` ([app/models/screening.py](file:///home/vishnu-prakash-p-k/Ubuntu_Restored_Backup/EasyLearn/backend/app/models/screening.py))
- Links to `students.id` via `student_id`.
- `features_data` and `shap_explanation` are stored as JSON-serialized `Text` strings and automatically parsed back to `dict` by [app/schemas/screening.py](file:///home/vishnu-prakash-p-k/Ubuntu_Restored_Backup/EasyLearn/backend/app/schemas/screening.py) (`ScreeningBase.parse_json_string`).
- Note: `top_features` and `class_probabilities` returned by `/predict` are **transient** and not persisted as database columns.

### 4. `interventions` ([app/models/intervention.py](file:///home/vishnu-prakash-p-k/Ubuntu_Restored_Backup/EasyLearn/backend/app/models/intervention.py))
- Standalone catalog of learning activities across 7 `InterventionCategory` values (`reading`, `writing`, `memory`, `attention`, `math`, `social`, `general`) and 3 `InterventionDifficulty` tiers (`beginner`, `intermediate`, `advanced`).
- `backend/seed_interventions.py` inserts 13 starter records covering ages 5–12 and grades 1–6 across `reading`, `writing`, `memory`, `attention`, `math`, and `social`.

---

## Initialization & Seeding

Run from `backend/`:

```bash
python init_db.py
python seed_interventions.py
```

Note that `learning_difficulty.db` is git-ignored (`*.db` in `.gitignore`) so each developer initializes a fresh local database.
