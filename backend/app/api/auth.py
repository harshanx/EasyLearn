from fastapi import APIRouter, Depends, HTTPException, status, Request
from fastapi.security import OAuth2PasswordRequestForm
from sqlalchemy.orm import Session
from datetime import datetime, timedelta
from typing import Dict, Optional, Tuple
from fastapi import Body
from app.database import get_db
from app.models.user import User, UserRole
from app.schemas.user import UserResponse
from app.auth import (
    verify_password,
    create_access_token,
    ACCESS_TOKEN_EXPIRE_MINUTES,
    get_current_active_user
)

router = APIRouter()

# In-memory login attempt tracker for brute-force rate limiting: ip_or_user -> (attempts, lockout_until)
_login_attempts: Dict[str, Tuple[int, datetime]] = {}
MAX_ATTEMPTS = 5
LOCKOUT_MINUTES = 5


def check_rate_limit(key: str):
    """Enforce rate limiting on login attempts."""
    now = datetime.utcnow()
    if key in _login_attempts:
        attempts, lockout = _login_attempts[key]
        if lockout and now < lockout:
            remaining = int((lockout - now).total_seconds())
            raise HTTPException(
                status_code=status.HTTP_429_TOO_MANY_REQUESTS,
                detail=f"Too many failed login attempts. Please wait {remaining} seconds before retrying.",
            )
        if lockout and now >= lockout:
            _login_attempts[key] = (0, None)


def record_failed_attempt(key: str):
    """Record a failed login and trigger lockout if max exceeded."""
    now = datetime.utcnow()
    attempts, _ = _login_attempts.get(key, (0, None))
    attempts += 1
    lockout = now + timedelta(minutes=LOCKOUT_MINUTES) if attempts >= MAX_ATTEMPTS else None
    _login_attempts[key] = (attempts, lockout)


def reset_attempts(key: str):
    """Clear attempts on successful login."""
    if key in _login_attempts:
        del _login_attempts[key]


@router.post("/login")
async def login(
    form_data: OAuth2PasswordRequestForm = Depends(),
    db: Session = Depends(get_db)
):
    """Authenticate user with username OR email and return JWT token."""
    login_key = form_data.username.lower().strip()
    check_rate_limit(login_key)

    # Allow login with either username or email
    user = db.query(User).filter(
        (User.username == login_key) | (User.email == login_key)
    ).first()

    if not user or not verify_password(form_data.password, user.hashed_password):
        record_failed_attempt(login_key)
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Incorrect username/email or password",
            headers={"WWW-Authenticate": "Bearer"},
        )

    # Reset failed attempts on success
    reset_attempts(login_key)

    access_token_expires = timedelta(minutes=ACCESS_TOKEN_EXPIRE_MINUTES)
    access_token = create_access_token(
        data={"sub": user.username, "role": user.role.value if hasattr(user.role, 'value') else str(user.role)},
        expires_delta=access_token_expires
    )

    return {
        "access_token": access_token,
        "token_type": "bearer",
        "user": UserResponse.model_validate(user)
    }


@router.post("/firebase")
async def firebase_session(
    payload: Optional[Dict[str, str]] = Body(default=None),
    current_user: User = Depends(get_current_active_user),
    db: Session = Depends(get_db),
):
    """Verify Firebase Bearer token, sync user record, and return profile + role."""
    req_role = (payload or {}).get("requested_role", "").strip().lower()
    if req_role == "teacher" and current_user.role == UserRole.PARENT:
        # Allow newly provisioned mobile teacher signup when Firestore role wasn't read server-side
        current_user.role = UserRole.TEACHER
        db.commit()
        db.refresh(current_user)
    return {
        "auth_provider": "firebase",
        "user": UserResponse.model_validate(current_user),
    }


@router.get("/me", response_model=UserResponse)
async def read_users_me(current_user: User = Depends(get_current_active_user)):
    """Get current authenticated user information."""
    return current_user
