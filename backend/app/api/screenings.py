from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy import func, or_
from sqlalchemy.orm import Session
from typing import List
import json
from app.database import get_db
from app.models.screening import Screening
from app.models.student import Student, StudentParent
from app.models.user import User, UserRole
from app.schemas.screening import ScreeningCreate, ScreeningResponse, ScreeningRequest
from app.auth import can_access_student, get_current_active_user

router = APIRouter()


def check_screening_access(student: Student, current_user: User) -> bool:
    """Validate whether current_user has permission to view/create screenings for this student."""
    return can_access_student(student, current_user)


@router.get("/model-info")
def get_model_info(current_user: User = Depends(get_current_active_user)):
    """Return active screening model metadata, multi-model benchmark summary, and caveats."""
    try:
        from ml.predictor import get_predictor
        return get_predictor().get_model_info()
    except Exception as e:
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Screening model metadata is unavailable.",
        ) from e


@router.post("/", response_model=ScreeningResponse, status_code=status.HTTP_201_CREATED)
def create_screening(
    screening: ScreeningCreate, 
    db: Session = Depends(get_db), 
    current_user: User = Depends(get_current_active_user)
):
    student = db.query(Student).filter(Student.id == screening.student_id).first()
    if not student:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Student not found"
        )

    if not check_screening_access(student, current_user):
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Access denied for this student screening."
        )

    db_screening = Screening(
        student_id=screening.student_id,
        risk_level=screening.risk_level,
        model_probability=screening.model_probability,
        features_data=json.dumps(screening.features_data) if screening.features_data else None,
        shap_explanation=json.dumps(screening.shap_explanation) if screening.shap_explanation else None
    )

    db.add(db_screening)
    db.commit()
    db.refresh(db_screening)
    return db_screening


@router.post("/predict", response_model=ScreeningResponse)
def predict_screening(
    request: ScreeningRequest, 
    db: Session = Depends(get_db), 
    current_user: User = Depends(get_current_active_user)
):
    student = db.query(Student).filter(Student.student_id == request.student_id).first()
    if not student:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Student not found"
        )

    if not check_screening_access(student, current_user):
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Access denied for this student screening."
        )

    # ML prediction with TreeSHAP explainability
    class_probabilities = None
    try:
        from ml.predictor import get_predictor
        predictor = get_predictor()

        # Add age and grade to features if not present
        features = request.features.copy()
        if 'age' not in features:
            features['age'] = float(student.age) if student.age else 10.0
        if 'grade' not in features:
            try:
                features['grade'] = float(student.grade) if student.grade else 5.0
            except (ValueError, TypeError):
                features['grade'] = 5.0

        # Predict risk and local SHAP + LIME explanations
        risk_level, probability, shap_values = predictor.predict(features)
        top_features = predictor.get_top_features(shap_values, top_n=4)
        class_probabilities = predictor.get_class_probabilities(features)
        lime_values = predictor.get_lime_explanation(features)

    except Exception as e:
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Screening model is unavailable; no result was generated.",
        ) from e

    db_screening = Screening(
        student_id=student.id,
        risk_level=risk_level,
        model_probability=probability,
        features_data=json.dumps(request.features),
        shap_explanation=json.dumps(shap_values),
    )

    db.add(db_screening)
    db.commit()
    db.refresh(db_screening)

    # Attach transient in-memory fields
    db_screening.top_features = top_features
    db_screening.class_probabilities = class_probabilities
    db_screening.lime_explanation = lime_values
    db_screening.model_version = predictor.version
    db_screening.clinical_tags = request.clinical_tags

    return db_screening


@router.get("/", response_model=List[ScreeningResponse])
def get_screenings(
    skip: int = 0, 
    limit: int = 100, 
    db: Session = Depends(get_db), 
    current_user: User = Depends(get_current_active_user)
):
    query = db.query(Screening).join(Student, Screening.student_id == Student.id)

    if current_user.role == UserRole.ADMIN:
        pass
    elif current_user.role == UserRole.TEACHER:
        query = query.filter(Student.teacher_id == current_user.id)
    elif current_user.role == UserRole.PARENT:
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
        query = query.filter(Student.student_id == current_user.username)
    else:
        return []

    return query.offset(skip).limit(limit).all()


@router.get("/{screening_id}", response_model=ScreeningResponse)
def get_screening(
    screening_id: int, 
    db: Session = Depends(get_db), 
    current_user: User = Depends(get_current_active_user)
):
    screening = db.query(Screening).filter(Screening.id == screening_id).first()
    if screening is None:
        raise HTTPException(status_code=404, detail="Screening not found")

    student = db.query(Student).filter(Student.id == screening.student_id).first()
    if student and not check_screening_access(student, current_user):
        raise HTTPException(status_code=403, detail="Access denied for this screening record.")

    return screening


@router.get("/student/{student_id}", response_model=List[ScreeningResponse])
def get_student_screenings(
    student_id: int, 
    db: Session = Depends(get_db), 
    current_user: User = Depends(get_current_active_user)
):
    student = db.query(Student).filter(Student.id == student_id).first()
    if not student:
        raise HTTPException(status_code=404, detail="Student not found")

    if not check_screening_access(student, current_user):
        raise HTTPException(status_code=403, detail="Access denied for this student's screenings.")

    return db.query(Screening).filter(Screening.student_id == student_id).all()
