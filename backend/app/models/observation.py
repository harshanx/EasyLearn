from sqlalchemy import Boolean, Column, DateTime, Float, ForeignKey, Integer, JSON, String, Text
from sqlalchemy.orm import relationship
from sqlalchemy.sql import func
from app.database import Base


class GuardianConsent(Base):
    __tablename__ = 'guardian_consents'

    id = Column(Integer, primary_key=True)
    student_id = Column(Integer, ForeignKey('students.id'), nullable=False, index=True)
    guardian_user_id = Column(Integer, ForeignKey('users.id'), nullable=True)
    guardian_name = Column(String, nullable=True)
    consent_type = Column(String, nullable=False, default='screening_observation')
    consent_status = Column(String, nullable=False, default='granted')
    language_of_consent = Column(String, nullable=False, default='English')
    recorded_by_user_id = Column(Integer, ForeignKey('users.id'), nullable=False)
    signed_at = Column(DateTime(timezone=True), server_default=func.now())
    notes = Column(Text, nullable=True)
    created_at = Column(DateTime(timezone=True), server_default=func.now())


class ClinicianCredential(Base):
    __tablename__ = 'clinician_credentials'

    id = Column(Integer, primary_key=True)
    user_id = Column(Integer, ForeignKey('users.id'), unique=True, nullable=False, index=True)
    qualification = Column(String, nullable=False)
    rci_crr_number = Column(String, nullable=True)
    verification_status = Column(String, nullable=False, default='pending')
    verified_by_admin_id = Column(Integer, ForeignKey('users.id'), nullable=True)
    verified_at = Column(DateTime(timezone=True), nullable=True)
    created_at = Column(DateTime(timezone=True), server_default=func.now())


class ScreeningInstrument(Base):
    __tablename__ = 'screening_instruments'

    id = Column(Integer, primary_key=True)
    code = Column(String, unique=True, nullable=False, index=True)
    version = Column(String, nullable=False, default='1.0')
    title = Column(String, nullable=False)
    category = Column(String, nullable=False)
    min_grade = Column(Integer, nullable=True)
    max_grade = Column(Integer, nullable=True)
    min_age = Column(Integer, nullable=True)
    supported_languages = Column(JSON, nullable=False, default=list)
    is_clinical_diagnostic = Column(Boolean, nullable=False, default=False)
    requires_consent = Column(Boolean, nullable=False, default=False)
    approval_status = Column(String, nullable=False, default='draft_template')
    definition_json = Column(JSON, nullable=False, default=dict)
    created_at = Column(DateTime(timezone=True), server_default=func.now())


class ObservationSession(Base):
    __tablename__ = 'observation_sessions'

    id = Column(Integer, primary_key=True)
    student_id = Column(Integer, ForeignKey('students.id'), nullable=False, index=True)
    author_id = Column(Integer, ForeignKey('users.id'), nullable=False)
    instrument = Column(String, nullable=False)
    version = Column(String, nullable=False)
    status = Column(String, nullable=False, default='draft')
    answers = Column(JSON, nullable=False, default=dict)
    consent_id = Column(Integer, ForeignKey('guardian_consents.id'), nullable=True)
    score_summary = Column(JSON, nullable=True)
    referral_status = Column(String, nullable=False, default='none')
    reviewer_id = Column(Integer, ForeignKey('users.id'), nullable=True)
    review_note = Column(String, nullable=True)
    created_at = Column(DateTime(timezone=True), server_default=func.now())
    updated_at = Column(DateTime(timezone=True), server_default=func.now(), onupdate=func.now())

    context = relationship('ObservationContext', uselist=False, cascade='all, delete-orphan')
    subtests = relationship('SubtestScore', back_populates='session', cascade='all, delete-orphan')


class ObservationContext(Base):
    __tablename__ = 'observation_contexts'

    session_id = Column(Integer, ForeignKey('observation_sessions.id'), primary_key=True)
    language = Column(String, nullable=False)
    grade = Column(String, nullable=True)


class SubtestScore(Base):
    __tablename__ = 'subtest_scores'

    id = Column(Integer, primary_key=True)
    session_id = Column(Integer, ForeignKey('observation_sessions.id'), nullable=False, index=True)
    domain = Column(String, nullable=False)
    subtest_name = Column(String, nullable=False)
    language_tested = Column(String, nullable=False, default='English')
    raw_score = Column(Float, nullable=True)
    error_count = Column(Integer, nullable=True)
    time_taken_seconds = Column(Integer, nullable=True)
    words_per_minute = Column(Float, nullable=True)
    equivalent_grade_level = Column(Integer, nullable=True)
    error_tags_json = Column(JSON, nullable=False, default=list)
    flag_status = Column(String, nullable=False, default='unscored')
    created_at = Column(DateTime(timezone=True), server_default=func.now())

    session = relationship('ObservationSession', back_populates='subtests')
