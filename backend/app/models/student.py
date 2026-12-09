"""SQLAlchemy ORM model for student profiles linked to parent/guardian accounts."""

from sqlalchemy import Column, Integer, String, DateTime, ForeignKey
from sqlalchemy.sql import func
from sqlalchemy.orm import relationship
from app.database import Base


class Student(Base):
    """Learner profile stored in the ``students`` table.

    Uses both an internal integer primary key (``id``) and a unique external
    identifier (``student_id``, e.g., ``STU001``) referenced by screening
    prediction requests.
    """

    __tablename__ = "students"

    id = Column(Integer, primary_key=True, index=True)
    student_id = Column(String, unique=True, index=True, nullable=False)
    full_name = Column(String, nullable=False)
    age = Column(Integer)
    grade = Column(String)
    parent_id = Column(Integer, ForeignKey("users.id"))
    created_at = Column(DateTime(timezone=True), server_default=func.now())
    updated_at = Column(DateTime(timezone=True), onupdate=func.now())

    parent = relationship("User", back_populates="students")
    screenings = relationship("Screening", back_populates="student")
