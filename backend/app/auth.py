from datetime import datetime, timedelta, timezone
import os
import secrets
from typing import Any, Optional
import bcrypt
from jose import JWTError, jwt
from fastapi import Depends, HTTPException, status
from fastapi.security import OAuth2PasswordBearer
from google.auth.transport import requests as google_requests
from google.oauth2 import id_token as google_id_token
from sqlalchemy import func
from sqlalchemy.orm import Session
from app.database import get_db
from app.models.user import User, UserRole

# Configuration
SECRET_KEY = os.getenv("SECRET_KEY")
if not SECRET_KEY:
    if os.getenv("APP_ENV", "development").lower() == "production":
        raise RuntimeError("SECRET_KEY must be configured in production")
    SECRET_KEY = "development-only-change-me-easylearn-secret-key-2026"
ALGORITHM = "HS256"
ACCESS_TOKEN_EXPIRE_MINUTES = 60 * 24  # 24 hours token lifetime
FIREBASE_PROJECT_ID = os.getenv("FIREBASE_PROJECT_ID", "easy-learn-d0d2a")
ALLOW_LOCAL_JWT_FALLBACK = os.getenv(
    "ALLOW_LOCAL_JWT_FALLBACK",
    "false" if os.getenv("APP_ENV", "development").lower() == "production" else "true",
).lower() == "true"

_google_http_request = google_requests.Request()
_firebase_app = None
_firebase_init_attempted = False


def _get_firebase_admin_app():
    """Initialize firebase_admin only when explicit service-account credentials exist."""
    global _firebase_app, _firebase_init_attempted
    if _firebase_init_attempted:
        return _firebase_app
    _firebase_init_attempted = True

    cred_path = os.getenv("GOOGLE_APPLICATION_CREDENTIALS", "").strip()
    if not cred_path or not os.path.isfile(cred_path):
        return None

    try:
        import firebase_admin
        from firebase_admin import credentials

        if firebase_admin._apps:
            _firebase_app = firebase_admin.get_app()
        else:
            cred = credentials.Certificate(cred_path)
            _firebase_app = firebase_admin.initialize_app(
                cred,
                options={"projectId": FIREBASE_PROJECT_ID},
            )
    except Exception:
        _firebase_app = None
    return _firebase_app


def verify_firebase_id_token(token: str) -> Optional[dict]:
    """Verify a Firebase ID token via firebase_admin (if configured) or Google x509 certs."""
    if not token or token.count(".") != 2:
        return None

    app = _get_firebase_admin_app()
    if app is not None:
        try:
            from firebase_admin import auth as fb_auth

            return fb_auth.verify_id_token(token, app=app)
        except Exception:
            return None

    try:
        claims = google_id_token.verify_firebase_token(
            token,
            _google_http_request,
            audience=FIREBASE_PROJECT_ID,
        )
        expected_issuer = f"https://securetoken.google.com/{FIREBASE_PROJECT_ID}"
        if claims.get("iss") != expected_issuer:
            return None
        uid = claims.get("user_id") or claims.get("sub")
        if not uid:
            return None
        claims.setdefault("uid", uid)
        return claims
    except Exception:
        return None


def fetch_firestore_role(uid: str) -> Optional[UserRole]:
    """Fetch user role from Cloud Firestore `/users/{uid}` when Admin credentials are available."""
    app = _get_firebase_admin_app()
    if app is None or not uid:
        return None
    try:
        from firebase_admin import firestore

        db = firestore.client(app=app)
        snap = db.collection("users").document(uid).get()
        if not snap.exists:
            return None
        raw_role = (snap.to_dict() or {}).get("role")
        if isinstance(raw_role, str):
            return UserRole(raw_role.strip().lower())
    except Exception:
        return None
    return None


def _unique_username(db: Session, base: str) -> str:
    clean = "".join(ch for ch in base.lower() if ch.isalnum() or ch in ("_", "-", "."))
    clean = clean[:24] or "user"
    candidate = clean
    suffix = 1
    while db.query(User).filter(User.username == candidate).first() is not None:
        candidate = f"{clean[:18]}_{suffix}"
        suffix += 1
    return candidate


def link_parent_records_for_user(user: User, db: Session) -> None:
    """Auto-link any StudentParent rows matching this user's email upon login."""
    email = (user.email or "").strip().lower()
    if not email:
        return
    from app.models.student import StudentParent

    links = (
        db.query(StudentParent)
        .filter(
            func.lower(StudentParent.parent_email) == email,
            StudentParent.parent_user_id.is_(None),
        )
        .all()
    )
    if not links:
        return
    for link in links:
        link.parent_user_id = user.id
        if link.student is not None and link.student.parent_id is None:
            link.student.parent_id = user.id
    db.commit()


def sync_firebase_user(
    claims: dict,
    db: Session,
    requested_role: Optional[str] = None,
) -> User:
    """Resolve or provision the SQL User record corresponding to a verified Firebase UID."""
    uid = claims.get("uid") or claims.get("user_id") or claims.get("sub")
    if not uid:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid Firebase token subject",
            headers={"WWW-Authenticate": "Bearer"},
        )

    email = (claims.get("email") or "").strip().lower()
    display_name = claims.get("name")
    firestore_role = fetch_firestore_role(uid)

    user = db.query(User).filter(User.firebase_uid == uid).first()
    if user is None and email:
        user = db.query(User).filter(func.lower(User.email) == email).first()
        if user is not None:
            user.firebase_uid = uid
            if display_name and not user.full_name:
                user.full_name = display_name
            db.commit()
            db.refresh(user)

    if user is not None:
        if firestore_role is not None and user.role != firestore_role:
            user.role = firestore_role
            db.commit()
            db.refresh(user)
        link_parent_records_for_user(user, db)
        return user

    safe_requested = (
        UserRole.TEACHER
        if (requested_role or "").strip().lower() == "teacher"
        else UserRole.PARENT
    )
    seed_base = email.split("@")[0] if email and "@" in email else f"fb_{uid[:8]}"
    username = _unique_username(db, seed_base)
    user = User(
        firebase_uid=uid,
        username=username,
        email=email or f"{uid}@firebase.local",
        hashed_password=get_password_hash(secrets.token_urlsafe(32)),
        full_name=display_name,
        role=firestore_role or safe_requested,
    )
    db.add(user)
    db.commit()
    db.refresh(user)
    link_parent_records_for_user(user, db)
    return user


def verify_password(plain_password: str, hashed_password: str) -> bool:
    """Verify a plain password against a bcrypt hashed password."""
    try:
        return bcrypt.checkpw(
            plain_password.encode("utf-8"),
            hashed_password.encode("utf-8"),
        )
    except Exception:
        return False


def get_password_hash(password: str) -> str:
    """Hash a password using bcrypt."""
    salt = bcrypt.gensalt()
    return bcrypt.hashpw(password.encode("utf-8"), salt).decode("utf-8")


# OAuth2 scheme
oauth2_scheme = OAuth2PasswordBearer(tokenUrl="api/v1/auth/login")


def create_access_token(data: dict, expires_delta: Optional[timedelta] = None) -> str:
    """Create a local JWT access token."""
    to_encode = data.copy()
    if expires_delta:
        expire = datetime.now(timezone.utc) + expires_delta
    else:
        expire = datetime.now(timezone.utc) + timedelta(minutes=ACCESS_TOKEN_EXPIRE_MINUTES)
    to_encode.update({"exp": expire})
    return jwt.encode(to_encode, SECRET_KEY, algorithm=ALGORITHM)


def decode_access_token(token: str) -> Optional[dict]:
    """Decode and verify a local JWT access token."""
    try:
        return jwt.decode(token, SECRET_KEY, algorithms=[ALGORITHM])
    except JWTError:
        return None


async def get_current_user(
    token: str = Depends(oauth2_scheme),
    db: Session = Depends(get_db),
) -> User:
    """Authenticate request via Firebase ID Token (primary) or local JWT fallback."""
    credentials_exception = HTTPException(
        status_code=status.HTTP_401_UNAUTHORIZED,
        detail="Could not validate credentials",
        headers={"WWW-Authenticate": "Bearer"},
    )

    firebase_claims = verify_firebase_id_token(token)
    if firebase_claims is not None:
        return sync_firebase_user(firebase_claims, db)

    if not ALLOW_LOCAL_JWT_FALLBACK:
        raise credentials_exception

    payload = decode_access_token(token)
    if payload is None:
        raise credentials_exception

    username: Optional[str] = payload.get("sub")
    if username is None:
        raise credentials_exception

    user = db.query(User).filter(User.username == username).first()
    if user is None:
        raise credentials_exception

    return user


async def get_current_active_user(
    current_user: User = Depends(get_current_user),
) -> User:
    """Return active user."""
    return current_user


def require_roles(*roles):
    """Dependency that restricts an endpoint to specific user roles."""
    async def role_guard(current_user: User = Depends(get_current_active_user)) -> User:
        if current_user.role not in roles:
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail="Insufficient permissions",
            )
        return current_user

    return role_guard


def can_access_student(
    student: Optional[Any],
    user: User,
    *,
    allow_parent: bool = True,
    allow_student: bool = True,
) -> bool:
    """Shared role-based access check for student profiles, screenings, and observations."""
    if student is None:
        return False
    if user.role == UserRole.ADMIN:
        return True
    if user.role == UserRole.TEACHER:
        return student.teacher_id == user.id
    if allow_parent and user.role == UserRole.PARENT:
        if student.parent_id == user.id:
            return True
        user_email = (user.email or "").strip().lower()
        for link in getattr(student, "parent_links", []) or []:
            if link.parent_user_id == user.id:
                return True
            if user_email and (link.parent_email or "").strip().lower() == user_email:
                return True
        return False
    if allow_student and user.role == UserRole.STUDENT:
        return student.student_id == user.username
    return False
