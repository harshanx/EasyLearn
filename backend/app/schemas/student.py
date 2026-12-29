from pydantic import BaseModel, ConfigDict, EmailStr
from datetime import datetime
from typing import List, Optional


class ParentContactSchema(BaseModel):
    parent_name: str
    parent_email: EmailStr
    parent_user_id: Optional[int] = None

    model_config = ConfigDict(from_attributes=True)


class StudentBase(BaseModel):
    student_id: str
    full_name: str
    age: Optional[int] = None
    grade: Optional[str] = None
    division: Optional[str] = None
    school: Optional[str] = None


class StudentCreate(StudentBase):
    parent_id: Optional[int] = None
    teacher_id: Optional[int] = None
    parents: List[ParentContactSchema] = []


class StudentUpdate(BaseModel):
    full_name: Optional[str] = None
    age: Optional[int] = None
    grade: Optional[str] = None
    division: Optional[str] = None
    school: Optional[str] = None
    parent_id: Optional[int] = None
    teacher_id: Optional[int] = None


class StudentResponse(StudentBase):
    id: int
    parent_id: Optional[int] = None
    teacher_id: Optional[int] = None
    parents: List[ParentContactSchema] = []
    created_at: datetime
    updated_at: Optional[datetime] = None

    model_config = ConfigDict(from_attributes=True)
