from app.database import Base, engine
import app.models  # noqa: F401 - register all SQLAlchemy models

print("Creating database tables...")
Base.metadata.create_all(bind=engine)
print("Database initialized successfully!")
