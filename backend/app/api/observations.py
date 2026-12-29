from datetime import datetime, timezone
import re
from typing import List, Optional
from fastapi import APIRouter, Depends, HTTPException
from pydantic import BaseModel, Field
from sqlalchemy.orm import Session

from app.auth import can_access_student, get_current_active_user
from app.database import get_db
from app.models.observation import (
    ClinicianCredential,
    GuardianConsent,
    ObservationContext,
    ObservationSession,
    SubtestScore,
)
from app.models.student import Student
from app.models.user import User, UserRole
from app.services.screening_instruments import (
    INSTRUMENTS,
    compute_score_summary,
    evaluate_subtest_lag,
)

router = APIRouter()

ALLOWED_LANGUAGES = ['English', 'Hindi', 'Kannada', 'Marathi', 'Malayalam', 'Other']


def _parse_grade_number(grade_value: Optional[str]) -> Optional[int]:
    match = re.fullmatch(
        r'\s*(\d+)(?:st|nd|rd|th)?(?:\s*(?:std|standard|class|grade))?\s*',
        grade_value or '',
        re.IGNORECASE,
    )
    return int(match.group(1)) if match else None


def check_grade(spec: dict, student: Student) -> None:
    if 'grades' not in spec:
        return
    grade_num = _parse_grade_number(student.grade)
    if grade_num is None or grade_num not in spec['grades']:
        raise HTTPException(422, 'Student class is outside this preparation form’s range')


class SessionInput(BaseModel):
    student_id: int
    instrument: str = 'demo_observation'
    answers: dict[str, str] = Field(default_factory=dict)
    submit: bool = False
    language: Optional[str] = None
    consent_id: Optional[int] = None


class UpdateInput(BaseModel):
    answers: dict[str, str]
    submit: bool = False
    consent_id: Optional[int] = None


class ReviewInput(BaseModel):
    note: str = Field(min_length=1, max_length=2000)


class ConsentInput(BaseModel):
    student_id: int
    guardian_name: Optional[str] = None
    consent_type: str = 'screening_observation'
    consent_status: str = 'granted'
    language_of_consent: str = 'English'
    notes: Optional[str] = None


class ClinicianInput(BaseModel):
    user_id: int
    qualification: str = Field(min_length=2, max_length=200)
    rci_crr_number: Optional[str] = Field(default=None, max_length=80)
    verification_status: str = 'verified'


class SubtestInput(BaseModel):
    domain: str
    subtest_name: str
    language_tested: str = 'English'
    raw_score: Optional[float] = None
    error_count: Optional[int] = None
    time_taken_seconds: Optional[int] = None
    word_count: Optional[int] = None
    equivalent_grade_level: Optional[int] = None
    error_tags: List[str] = Field(default_factory=list)


def allowed_student(student: Optional[Student], user: User) -> bool:
    return can_access_student(student, user, allow_parent=False, allow_student=False)


def can_view_student_records(student: Optional[Student], user: User) -> bool:
    return can_access_student(student, user, allow_parent=True, allow_student=False)


def is_verified_clinician(db: Session, user: User) -> bool:
    if user.role == UserRole.ADMIN:
        return True
    cred = db.query(ClinicianCredential).filter_by(user_id=user.id).first()
    return cred is not None and cred.verification_status == 'verified'


def definition(instrument: str, version: Optional[str] = None) -> dict:
    result = INSTRUMENTS.get(instrument)
    if not result:
        raise HTTPException(422, 'Unsupported instrument version')
    if version is not None and result['version'] != version:
        raise HTTPException(422, 'Unsupported instrument version')
    return result


def checked_answers(answers: dict[str, str], submit: bool, instrument: str) -> dict[str, str]:
    spec = definition(instrument)
    ids = {item['id'] for item in spec['items']}
    if set(answers) - ids or any(v not in spec['options'] for v in answers.values()):
        raise HTTPException(422, 'Invalid response')
    if submit and set(answers) != ids:
        raise HTTPException(422, 'Answer every question before submitting')
    return answers


def _resolve_consent_id(
    db: Session,
    student_id: int,
    spec: dict,
    submit: bool,
    requested_consent_id: Optional[int],
    existing_consent_id: Optional[int] = None,
) -> Optional[int]:
    consent_id = requested_consent_id or existing_consent_id
    if consent_id is not None:
        consent = db.get(GuardianConsent, consent_id)
        if not consent or consent.student_id != student_id or consent.consent_status != 'granted':
            raise HTTPException(422, 'Valid granted guardian consent is required')
        return consent.id

    latest = (
        db.query(GuardianConsent)
        .filter_by(student_id=student_id, consent_status='granted')
        .order_by(GuardianConsent.id.desc())
        .first()
    )
    if latest is not None:
        return latest.id

    if submit and spec.get('requires_consent'):
        raise HTTPException(422, 'Guardian consent is required before submitting this screening')
    return None


def record(row: ObservationSession) -> dict:
    spec = definition(row.instrument, row.version)
    positive = {'observed', 'documented', 'sometimes', 'usually'}
    observed_domains: List[str] = []
    for item in spec['items']:
        if row.answers.get(item['id']) in positive and item['domain'] not in observed_domains:
            observed_domains.append(item['domain'])

    summary = row.score_summary or compute_score_summary(row.instrument, row.answers)
    return {
        'id': row.id,
        'student_id': row.student_id,
        'instrument': row.instrument,
        'version': row.version,
        'status': row.status,
        'answers': row.answers,
        'consent_id': row.consent_id,
        'review_note': row.review_note,
        'language': row.context.language if row.context else None,
        'grade': row.context.grade if row.context else None,
        'observed_domains': observed_domains,
        'score_summary': summary,
        'referral_status': row.referral_status or summary.get('referral_status', 'none'),
        'recommended_domains': summary.get('recommended_domains', []),
    }


def load_session(session_id: int, db: Session, user: User) -> ObservationSession:
    row = db.get(ObservationSession, session_id)
    if not row or not allowed_student(db.get(Student, row.student_id), user):
        raise HTTPException(404, 'Screening session unavailable')
    return row


@router.get('/instruments')
def instruments(
    student_id: Optional[int] = None,
    db: Session = Depends(get_db),
    user: User = Depends(get_current_active_user),
):
    student = None
    if student_id is not None:
        student = db.get(Student, student_id)
        if not can_view_student_records(student, user):
            raise HTTPException(403, 'Student access denied')

    grade_num = _parse_grade_number(student.grade) if student else None
    result = []
    for spec in INSTRUMENTS.values():
        entry = dict(spec)
        if student is not None:
            grades = spec.get('grades')
            eligible = grades is None or (grade_num is not None and grade_num in grades)
            entry['eligible'] = eligible
        result.append(entry)
    return result


@router.post('/consents', status_code=201)
def create_consent(
    body: ConsentInput,
    db: Session = Depends(get_db),
    user: User = Depends(get_current_active_user),
):
    student = db.get(Student, body.student_id)
    if not can_view_student_records(student, user):
        raise HTTPException(403, 'Student access denied')
    if body.consent_status not in ('granted', 'withdrawn', 'pending'):
        raise HTTPException(422, 'Invalid consent status')

    consent = GuardianConsent(
        student_id=body.student_id,
        guardian_user_id=user.id if user.role == UserRole.PARENT else student.parent_id,
        guardian_name=body.guardian_name or user.full_name,
        consent_type=body.consent_type,
        consent_status=body.consent_status,
        language_of_consent=body.language_of_consent,
        recorded_by_user_id=user.id,
        notes=body.notes,
    )
    db.add(consent)
    db.commit()
    db.refresh(consent)
    return {
        'id': consent.id,
        'student_id': consent.student_id,
        'guardian_name': consent.guardian_name,
        'consent_type': consent.consent_type,
        'consent_status': consent.consent_status,
        'language_of_consent': consent.language_of_consent,
        'signed_at': consent.signed_at.isoformat() if consent.signed_at else None,
    }


@router.get('/consents')
def list_consents(
    student_id: int,
    db: Session = Depends(get_db),
    user: User = Depends(get_current_active_user),
):
    student = db.get(Student, student_id)
    if not can_view_student_records(student, user):
        raise HTTPException(403, 'Student access denied')
    rows = (
        db.query(GuardianConsent)
        .filter_by(student_id=student_id)
        .order_by(GuardianConsent.id.desc())
        .all()
    )
    return [
        {
            'id': r.id,
            'student_id': r.student_id,
            'guardian_name': r.guardian_name,
            'consent_type': r.consent_type,
            'consent_status': r.consent_status,
            'language_of_consent': r.language_of_consent,
            'signed_at': r.signed_at.isoformat() if r.signed_at else None,
        }
        for r in rows
    ]


@router.post('/clinicians', status_code=201)
def register_clinician(
    body: ClinicianInput,
    db: Session = Depends(get_db),
    user: User = Depends(get_current_active_user),
):
    if user.role != UserRole.ADMIN:
        raise HTTPException(403, 'Admin access required to verify clinician credentials')
    target_user = db.get(User, body.user_id)
    if not target_user:
        raise HTTPException(404, 'User not found')
    if body.verification_status not in ('pending', 'verified', 'revoked'):
        raise HTTPException(422, 'Invalid verification status')

    existing = db.query(ClinicianCredential).filter_by(user_id=body.user_id).first()
    if existing:
        existing.qualification = body.qualification
        existing.rci_crr_number = body.rci_crr_number
        existing.verification_status = body.verification_status
        existing.verified_by_admin_id = user.id
        existing.verified_at = datetime.now(timezone.utc)
        row = existing
    else:
        row = ClinicianCredential(
            user_id=body.user_id,
            qualification=body.qualification,
            rci_crr_number=body.rci_crr_number,
            verification_status=body.verification_status,
            verified_by_admin_id=user.id,
            verified_at=datetime.now(timezone.utc),
        )
        db.add(row)
    db.commit()
    db.refresh(row)
    return {
        'id': row.id,
        'user_id': row.user_id,
        'qualification': row.qualification,
        'rci_crr_number': row.rci_crr_number,
        'verification_status': row.verification_status,
    }


@router.get('/clinicians/me')
def my_clinician_status(
    db: Session = Depends(get_db),
    user: User = Depends(get_current_active_user),
):
    row = db.query(ClinicianCredential).filter_by(user_id=user.id).first()
    if not row:
        return {'verified': user.role == UserRole.ADMIN, 'credential': None}
    return {
        'verified': row.verification_status == 'verified' or user.role == UserRole.ADMIN,
        'credential': {
            'qualification': row.qualification,
            'rci_crr_number': row.rci_crr_number,
            'verification_status': row.verification_status,
        },
    }


@router.post('/sessions', status_code=201)
def create_session(
    body: SessionInput,
    db: Session = Depends(get_db),
    user: User = Depends(get_current_active_user),
):
    student = db.get(Student, body.student_id)
    if not allowed_student(student, user):
        raise HTTPException(403, 'Student access denied')
    spec = definition(body.instrument)
    check_grade(spec, student)

    if body.language is not None and body.language not in ALLOWED_LANGUAGES:
        raise HTTPException(422, 'Unsupported language selection')
    if body.instrument.endswith('_preparation') or body.instrument == 'nimhans_referral_intake':
        if body.language is None:
            raise HTTPException(422, 'Select the language of instruction')

    consent_id = _resolve_consent_id(
        db,
        body.student_id,
        spec,
        body.submit,
        body.consent_id,
    )
    answers = checked_answers(body.answers, body.submit, spec['id'])
    summary = compute_score_summary(spec['id'], answers)

    row = ObservationSession(
        student_id=body.student_id,
        author_id=user.id,
        instrument=spec['id'],
        version=spec['version'],
        answers=answers,
        consent_id=consent_id,
        score_summary=summary,
        referral_status=summary.get('referral_status', 'none'),
        status='submitted' if body.submit else 'draft',
    )
    if body.language:
        row.context = ObservationContext(language=body.language, grade=student.grade)
    db.add(row)
    db.commit()
    db.refresh(row)
    return record(row)


@router.get('/sessions')
def list_sessions(
    student_id: int,
    db: Session = Depends(get_db),
    user: User = Depends(get_current_active_user),
):
    student = db.get(Student, student_id)
    if not can_view_student_records(student, user):
        raise HTTPException(403, 'Student access denied')

    query = db.query(ObservationSession).filter_by(student_id=student_id)
    if user.role == UserRole.PARENT:
        query = query.filter(ObservationSession.status.in_(['submitted', 'reviewed']))
    return [record(r) for r in query.order_by(ObservationSession.id.desc()).all()]


@router.put('/sessions/{session_id}')
def update_session(
    session_id: int,
    body: UpdateInput,
    db: Session = Depends(get_db),
    user: User = Depends(get_current_active_user),
):
    row = load_session(session_id, db, user)
    if row.status != 'draft' or row.author_id != user.id:
        raise HTTPException(403, 'Only the author can edit a draft')
    spec = definition(row.instrument, row.version)

    consent_id = _resolve_consent_id(
        db,
        row.student_id,
        spec,
        body.submit,
        body.consent_id,
        row.consent_id,
    )
    answers = checked_answers(body.answers, body.submit, row.instrument)
    summary = compute_score_summary(row.instrument, answers)

    row.answers = answers
    row.consent_id = consent_id
    row.score_summary = summary
    row.referral_status = summary.get('referral_status', 'none')
    if body.submit:
        row.status = 'submitted'
    db.commit()
    db.refresh(row)
    return record(row)


@router.post('/sessions/{session_id}/subtests', status_code=201)
def add_subtest_score(
    session_id: int,
    body: SubtestInput,
    db: Session = Depends(get_db),
    user: User = Depends(get_current_active_user),
):
    row = load_session(session_id, db, user)
    student = db.get(Student, row.student_id)
    enrolled_grade = _parse_grade_number(student.grade) if student else None
    eval_result = evaluate_subtest_lag(
        enrolled_grade=enrolled_grade,
        equivalent_grade_level=body.equivalent_grade_level,
        error_count=body.error_count,
        time_taken_seconds=body.time_taken_seconds,
        word_count=body.word_count,
    )

    sub = SubtestScore(
        session_id=row.id,
        domain=body.domain,
        subtest_name=body.subtest_name,
        language_tested=body.language_tested,
        raw_score=body.raw_score,
        error_count=body.error_count,
        time_taken_seconds=body.time_taken_seconds,
        words_per_minute=eval_result['words_per_minute'],
        equivalent_grade_level=body.equivalent_grade_level,
        error_tags_json=body.error_tags,
        flag_status=eval_result['flag_status'],
    )
    db.add(sub)
    db.commit()
    db.refresh(sub)
    return {
        'id': sub.id,
        'session_id': sub.session_id,
        'domain': sub.domain,
        'subtest_name': sub.subtest_name,
        'language_tested': sub.language_tested,
        'raw_score': sub.raw_score,
        'error_count': sub.error_count,
        'time_taken_seconds': sub.time_taken_seconds,
        'words_per_minute': sub.words_per_minute,
        'equivalent_grade_level': sub.equivalent_grade_level,
        'lag_grades': eval_result['lag_grades'],
        'error_tags': sub.error_tags_json,
        'flag_status': sub.flag_status,
    }


@router.get('/sessions/{session_id}/subtests')
def list_subtest_scores(
    session_id: int,
    db: Session = Depends(get_db),
    user: User = Depends(get_current_active_user),
):
    row = db.get(ObservationSession, session_id)
    if not row:
        raise HTTPException(404, 'Screening session unavailable')
    student = db.get(Student, row.student_id)
    if not can_view_student_records(student, user):
        raise HTTPException(403, 'Student access denied')

    enrolled_grade = _parse_grade_number(student.grade) if student else None
    subs = db.query(SubtestScore).filter_by(session_id=session_id).order_by(SubtestScore.id).all()
    return [
        {
            'id': s.id,
            'session_id': s.session_id,
            'domain': s.domain,
            'subtest_name': s.subtest_name,
            'language_tested': s.language_tested,
            'raw_score': s.raw_score,
            'error_count': s.error_count,
            'time_taken_seconds': s.time_taken_seconds,
            'words_per_minute': s.words_per_minute,
            'equivalent_grade_level': s.equivalent_grade_level,
            'lag_grades': (
                enrolled_grade - s.equivalent_grade_level
                if enrolled_grade is not None and s.equivalent_grade_level is not None
                else None
            ),
            'error_tags': s.error_tags_json,
            'flag_status': s.flag_status,
        }
        for s in subs
    ]


@router.post('/sessions/{session_id}/review')
def review_session(
    session_id: int,
    body: ReviewInput,
    db: Session = Depends(get_db),
    user: User = Depends(get_current_active_user),
):
    if not is_verified_clinician(db, user):
        raise HTTPException(403, 'Reviewer or verified clinician access required')
    row = db.get(ObservationSession, session_id)
    if not row or (user.role != UserRole.ADMIN and not allowed_student(db.get(Student, row.student_id), user)):
        raise HTTPException(404, 'Screening session unavailable')
    if row.status != 'submitted':
        raise HTTPException(409, 'Only submitted sessions can be reviewed')
    row.review_note = body.note
    row.reviewer_id = user.id
    row.status = 'reviewed'
    db.commit()
    db.refresh(row)
    return record(row)
