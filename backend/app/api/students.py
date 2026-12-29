from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy import func, or_
from sqlalchemy.orm import Session
from typing import List, Optional
from app.database import get_db
from app.models.student import Student, StudentParent
from app.models.user import User, UserRole
from app.schemas.student import StudentCreate, StudentResponse, StudentUpdate
from app.auth import can_access_student, get_current_active_user, require_roles

router = APIRouter()


def check_student_access(student: Student, current_user: User) -> bool:
    """Validate whether current_user has permission to read this student."""
    return can_access_student(student, current_user)


@router.post("/", response_model=StudentResponse, status_code=status.HTTP_201_CREATED)
def create_student(
    student: StudentCreate, 
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_active_user)
):
    # Only Admin or Teacher can enroll students
    if current_user.role not in [UserRole.ADMIN, UserRole.TEACHER]:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Only teachers or admins can register students."
        )

    # Check if student_id already exists
    db_student = db.query(Student).filter(Student.student_id == student.student_id).first()
    if db_student:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Student ID already registered"
        )

    parent_id = student.parent_id
    teacher_id = student.teacher_id

    if current_user.role == UserRole.TEACHER and not teacher_id:
        teacher_id = current_user.id

    db_student = Student(
        student_id=student.student_id,
        full_name=student.full_name,
        age=student.age,
        grade=student.grade,
        division=student.division,
        school=student.school,
        parent_id=parent_id,
        teacher_id=teacher_id,
    )

    db.add(db_student)
    db.flush()

    for p in student.parents:
        p_email = p.parent_email.strip().lower()
        existing_parent = db.query(User).filter(func.lower(User.email) == p_email).first()
        linked_uid = existing_parent.id if existing_parent else None
        if db_student.parent_id is None and linked_uid is not None:
            db_student.parent_id = linked_uid
        db.add(
            StudentParent(
                student_id=db_student.id,
                parent_user_id=linked_uid,
                parent_name=p.parent_name.strip(),
                parent_email=p_email,
            )
        )

    db.commit()
    db.refresh(db_student)
    return db_student


@router.get("/", response_model=List[StudentResponse])
def get_students(
    skip: int = 0, 
    limit: int = 100, 
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_active_user)
):
    query = db.query(Student)

    if current_user.role == UserRole.ADMIN:
        pass
    elif current_user.role == UserRole.TEACHER:
        # Teachers see only students explicitly assigned to them
        query = query.filter(Student.teacher_id == current_user.id)
    elif current_user.role == UserRole.PARENT:
        # Parents see children linked by parent_id or matching parent email
        parent_email = (current_user.email or "").strip().lower()
        query = query.filter(
            or_(
                Student.parent_id == current_user.id,
                Student.parent_links.any(
                    or_(
                        StudentParent.parent_user_id == current_user.id,
                        func.lower(StudentParent.parent_email) == parent_email,
                    )
                ),
            )
        )
    elif current_user.role == UserRole.STUDENT:
        # Students see only their own record
        query = query.filter(Student.student_id == current_user.username)
    else:
        return []

    return query.offset(skip).limit(limit).all()


@router.get("/{student_id}", response_model=StudentResponse)
def get_student(
    student_id: int, 
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_active_user)
):
    student = db.query(Student).filter(Student.id == student_id).first()
    if student is None:
        raise HTTPException(status_code=404, detail="Student not found")

    if not check_student_access(student, current_user):
        raise HTTPException(status_code=403, detail="Access denied for this student record.")

    return student


@router.get("/by-student-id/{student_external_id}", response_model=StudentResponse)
def get_student_by_external_id(
    student_external_id: str, 
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_active_user)
):
    student = db.query(Student).filter(Student.student_id == student_external_id).first()
    if student is None:
        raise HTTPException(status_code=404, detail="Student not found")

    if not check_student_access(student, current_user):
        raise HTTPException(status_code=403, detail="Access denied for this student record.")

    return student


@router.put("/{student_id}", response_model=StudentResponse)
def update_student(
    student_id: int, 
    student_update: StudentUpdate, 
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_active_user)
):
    db_student = db.query(Student).filter(Student.id == student_id).first()
    if db_student is None:
        raise HTTPException(status_code=404, detail="Student not found")

    if current_user.role == UserRole.STUDENT or not check_student_access(db_student, current_user):
        raise HTTPException(status_code=403, detail="Access denied for this student record.")

    update_data = student_update.model_dump(exclude_unset=True)
    for field, value in update_data.items():
        setattr(db_student, field, value)

    db.commit()
    db.refresh(db_student)
    return db_student


@router.delete("/{student_id}", status_code=status.HTTP_204_NO_CONTENT)
def delete_student(
    student_id: int, 
    db: Session = Depends(get_db),
    current_user: User = Depends(require_roles(UserRole.ADMIN))
):
    db_student = db.query(Student).filter(Student.id == student_id).first()
    if db_student is None:
        raise HTTPException(status_code=404, detail="Student not found")

    db.delete(db_student)
    db.commit()
    return None
