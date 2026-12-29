import os
from sqlalchemy import create_engine, inspect, text
from sqlalchemy.orm import declarative_base, sessionmaker

SQLALCHEMY_DATABASE_URL = os.getenv("DATABASE_URL", "sqlite:///./learning_difficulty.db")
if SQLALCHEMY_DATABASE_URL.startswith(("postgres://", "postgresql://")):
    SQLALCHEMY_DATABASE_URL = SQLALCHEMY_DATABASE_URL.replace(
        "postgres://", "postgresql+psycopg://", 1
    ).replace("postgresql://", "postgresql+psycopg://", 1)
connect_args = {"check_same_thread": False} if SQLALCHEMY_DATABASE_URL.startswith("sqlite") else {}

engine = create_engine(
    SQLALCHEMY_DATABASE_URL, connect_args=connect_args
)
SessionLocal = sessionmaker(autocommit=False, autoflush=False, bind=engine)

Base = declarative_base()


def ensure_runtime_schema(target_engine=None) -> None:
    """Apply backward-compatible additive columns on existing SQLite/SQL databases."""
    active_engine = target_engine or engine
    inspector = inspect(active_engine)
    table_names = set(inspector.get_table_names())

    if "users" in table_names:
        user_cols = {col["name"] for col in inspector.get_columns("users")}
        if "firebase_uid" not in user_cols:
            with active_engine.begin() as conn:
                conn.execute(text("ALTER TABLE users ADD COLUMN firebase_uid VARCHAR"))
                conn.execute(
                    text("CREATE UNIQUE INDEX IF NOT EXISTS ix_users_firebase_uid ON users (firebase_uid)")
                )

    if "students" in table_names:
        stu_cols = {col["name"] for col in inspector.get_columns("students")}
        if "division" not in stu_cols:
            with active_engine.begin() as conn:
                conn.execute(text("ALTER TABLE students ADD COLUMN division VARCHAR"))

    if "observation_sessions" in table_names:
        obs_cols = {col["name"] for col in inspector.get_columns("observation_sessions")}
        with active_engine.begin() as conn:
            if "consent_id" not in obs_cols:
                conn.execute(text("ALTER TABLE observation_sessions ADD COLUMN consent_id INTEGER"))
            if "score_summary" not in obs_cols:
                conn.execute(text("ALTER TABLE observation_sessions ADD COLUMN score_summary JSON"))
            if "referral_status" not in obs_cols:
                conn.execute(
                    text(
                        "ALTER TABLE observation_sessions ADD COLUMN referral_status VARCHAR NOT NULL DEFAULT 'none'"
                    )
                )


def get_db():
    db = SessionLocal()
    try:
        yield db
    finally:
        db.close()
