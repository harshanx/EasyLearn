"""Initialize SQLite database tables from SQLAlchemy ORM models.

Run from ``backend/`` with ``python init_db.py`` to create the ``users``,
``students``, ``screenings``, and ``interventions`` tables.
"""

from app.database import engine
from app.models import user, student, screening, intervention

print("Creating database tables...")
user.Base.metadata.create_all(bind=engine)
student.Base.metadata.create_all(bind=engine)
screening.Base.metadata.create_all(bind=engine)
intervention.Base.metadata.create_all(bind=engine)
print("Database initialized successfully!")

