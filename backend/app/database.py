"""SQLAlchemy database engine, session factory, and FastAPI dependency.

Configured for local SQLite (``./learning_difficulty.db``) with
``check_same_thread=False`` so FastAPI worker threads can share connections.
"""

from sqlalchemy import create_engine
from sqlalchemy.ext.declarative import declarative_base
from sqlalchemy.orm import sessionmaker

SQLALCHEMY_DATABASE_URL = "sqlite:///./learning_difficulty.db"

engine = create_engine(
    SQLALCHEMY_DATABASE_URL, connect_args={"check_same_thread": False}
)
SessionLocal = sessionmaker(autocommit=False, autoflush=False, bind=engine)

Base = declarative_base()


def get_db():
    """Yield a request-scoped SQLAlchemy session and close it on completion."""
    db = SessionLocal()
    try:
        yield db
    finally:
        db.close()
