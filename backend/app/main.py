from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware
import os
from datetime import datetime, timezone
from app.api import users, students, screenings, auth, interventions
from app.api import observations
from app.database import engine, Base, ensure_runtime_schema
import app.models  # Ensures all SQLAlchemy models are registered

# Ensure database tables and additive columns exist
Base.metadata.create_all(bind=engine)
ensure_runtime_schema(engine)

app = FastAPI(
    title="EasyLearn - Learning Difficulty Screening API",
    description="Production-Ready Explainable AI Cognitive Screening and Intervention Platform",
    version="1.0.0"
)

# CORS configuration
allowed_origins = [
    origin.strip()
    for origin in os.getenv("CORS_ORIGINS", "*").split(",")
    if origin.strip()
]
if os.getenv("APP_ENV", "development").lower() == "production" and (
    not allowed_origins or "*" in allowed_origins
):
    raise RuntimeError("Set CORS_ORIGINS to explicit trusted origins in production")

app.add_middleware(
    CORSMiddleware,
    allow_origins=allowed_origins,
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

# Register routers
app.include_router(auth.router, prefix="/api/v1/auth", tags=["auth"])
app.include_router(users.router, prefix="/api/v1/users", tags=["users"])
app.include_router(students.router, prefix="/api/v1/students", tags=["students"])
app.include_router(screenings.router, prefix="/api/v1/screenings", tags=["screenings"])
app.include_router(interventions.router, prefix="/api/v1/interventions", tags=["interventions"])
app.include_router(observations.router, prefix="/api/v1/observations", tags=["observations"])


@app.get("/")
async def root():
    return {
        "message": "EasyLearn Cognitive Screening API",
        "version": "1.0.0",
        "status": "online"
    }


@app.get("/health")
async def health_check():
    """Operational health check verifying database and ML model readiness."""
    db_status = "connected"
    try:
        from app.database import SessionLocal
        db = SessionLocal()
        from sqlalchemy import text
        db.execute(text("SELECT 1"))
        db.close()
    except Exception:
        db_status = "error"

    ml_status = "operational"
    model_version = "unknown"
    try:
        from ml.predictor import get_predictor
        p = get_predictor()
        if p.model is None:
            ml_status = "unloaded"
        else:
            model_version = getattr(p, 'version', 'v20261111')
    except Exception:
        ml_status = "error"

    is_healthy = db_status == "connected" and ml_status == "operational"

    return {
        "status": "healthy" if is_healthy else "degraded",
        "database": db_status,
        "ml_model": ml_status,
        "model_version": model_version,
        "timestamp": datetime.now(timezone.utc).isoformat()
    }
