from pydantic import BaseModel, ConfigDict
from datetime import datetime
from typing import Optional


class StudentBase(BaseModel):
    student_id: str
    full_name: str
    age: Optional[int] = None
    grade: Optional[str] = None
    school: Optional[str] = None


class StudentCreate(StudentBase):
    parent_id: Optional[int] = None
    teacher_id: Optional[int] = None


class StudentUpdate(BaseModel):
    full_name: Optional[str] = None
    age: Optional[int] = None
    grade: Optional[str] = None
    school: Optional[str] = None
    parent_id: Optional[int] = None
    teacher_id: Optional[int] = None


class StudentResponse(StudentBase):
    id: int
    parent_id: Optional[int] = None
    teacher_id: Optional[int] = None
    created_at: datetime
    updated_at: Optional[datetime] = None

    model_config = ConfigDict(from_attributes=True)
