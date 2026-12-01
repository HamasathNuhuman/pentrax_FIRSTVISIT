"""Citizen Authentication, Email Verification, Password Reset, and Profile Management Routes.

Citizen accounts ONLY. No admin or staff roles or modules exist in CivicEase.
"""
from datetime import datetime, timedelta, timezone
from pathlib import Path
import shutil

from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy.orm import Session

from app.api.deps import get_current_citizen
from app.core.config import get_settings
from app.core.database import get_db
from app.core.security import (
    create_access_token,
    generate_secure_token,
    hash_password,
    verify_password,
)
from app.models.models import User
from app.schemas.schemas import (
    AccountDeletionRequest,
    AuthResponse,
    ChangePasswordRequest,
    ForgotPasswordRequest,
    LoginRequest,
    ProfileUpdateRequest,
    RegisterRequest,
    ResetPasswordRequest,
    UserResponse,
    VerifyEmailRequest,
)
from app.services.notification_service import create_notification_idempotent

router = APIRouter(prefix="/auth", tags=["Authentication & Profile"])
settings = get_settings()


def _utcnow_naive() -> datetime:
    return datetime.now(timezone.utc).replace(tzinfo=None)


@router.post("/register", response_model=AuthResponse, status_code=status.HTTP_201_CREATED)
def register_citizen(payload: RegisterRequest, db: Session = Depends(get_db)):
    email_norm = payload.email.strip().lower()
    existing = db.query(User).filter(User.email == email_norm).first()
    if existing:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="An account with this email address already exists.",
        )

    ver_token = generate_secure_token(16)
    user = User(
        full_name=payload.full_name.strip(),
        email=email_norm,
        password_hash=hash_password(payload.password),
        phone=payload.phone.strip() if payload.phone else None,
        district=payload.district.strip() if payload.district else "Colombo",
        preferred_language=payload.preferred_language,
        email_verified=False,
        verification_token=ver_token,
        verification_expires_at=_utcnow_naive() + timedelta(hours=24),
    )
    db.add(user)
    db.flush()

    create_notification_idempotent(
        db,
        user_id=user.id,
        category="system",
        title="Welcome to CivicEase",
        message=(
            f"Ayubowan {user.full_name}! CivicEase helps you prepare Sri Lankan citizen service documents, "
            "run preliminary OCR checks, and book simulated appointments. Please verify your email address."
        ),
        dedupe_key=f"welcome:{user.id}",
        deliver_immediately=True,
    )
    db.commit()
    db.refresh(user)

    access_token = create_access_token(subject=str(user.id), extra_claims={"email": user.email})
    return AuthResponse(
        access_token=access_token,
        user=UserResponse.model_validate(user),
        dev_verification_token=ver_token if settings.APP_ENV != "production" else None,
        message=(
            "Registration successful! Please verify your email using the verification token "
            "(displayed in development mode when SMTP is not configured)."
        ),
    )


@router.post("/login", response_model=AuthResponse)
def login_citizen(payload: LoginRequest, db: Session = Depends(get_db)):
    email_norm = payload.email.strip().lower()
    user = db.query(User).filter(User.email == email_norm).first()
    if not user or not verify_password(payload.password, user.password_hash):
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid email address or password.",
        )

    access_token = create_access_token(subject=str(user.id), extra_claims={"email": user.email})
    return AuthResponse(
        access_token=access_token,
        user=UserResponse.model_validate(user),
        dev_verification_token=(
            user.verification_token
            if (not user.email_verified and settings.APP_ENV != "production")
            else None
        ),
        message="Login successful.",
    )


@router.post("/logout")
def logout_citizen(current_user: User = Depends(get_current_citizen)):
    # Stateless JWT logout acknowledgment; frontend discards stored token immediately.
    return {"message": f"Goodbye {current_user.full_name}. You have been logged out securely."}


@router.post("/verify-email")
def verify_email(payload: VerifyEmailRequest, db: Session = Depends(get_db)):
    user = (
        db.query(User)
        .filter(User.verification_token == payload.token.strip())
        .first()
    )
    if not user:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Invalid email verification token.",
        )
    if user.verification_expires_at and user.verification_expires_at < _utcnow_naive():
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Verification token has expired. Please request a new one.",
        )

    user.email_verified = True
    user.verification_token = None
    user.verification_expires_at = None
    db.commit()
    return {"message": "Email verified successfully!", "email_verified": True}


@router.post("/resend-verification")
def resend_verification(
    current_user: User = Depends(get_current_citizen),
    db: Session = Depends(get_db),
):
    if current_user.email_verified:
        return {"message": "Your email is already verified.", "email_verified": True}
    ver_token = generate_secure_token(16)
    current_user.verification_token = ver_token
    current_user.verification_expires_at = _utcnow_naive() + timedelta(hours=24)
    db.commit()
    return {
        "message": "A new verification token has been generated.",
        "dev_verification_token": ver_token if settings.APP_ENV != "production" else None,
    }


@router.post("/forgot-password")
def forgot_password(payload: ForgotPasswordRequest, db: Session = Depends(get_db)):
    email_norm = payload.email.strip().lower()
    user = db.query(User).filter(User.email == email_norm).first()
    dev_token = None
    if user:
        reset_token = generate_secure_token(16)
        user.reset_token = reset_token
        user.reset_expires_at = _utcnow_naive() + timedelta(hours=1)
        db.commit()
        if settings.APP_ENV != "production":
            dev_token = reset_token

    return {
        "message": (
            "If an account with that email exists, a password reset code has been generated. "
            "Use the reset token below to set a new password."
        ),
        "dev_reset_token": dev_token,
    }


@router.post("/reset-password")
def reset_password(payload: ResetPasswordRequest, db: Session = Depends(get_db)):
    user = db.query(User).filter(User.reset_token == payload.token.strip()).first()
    if not user:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Invalid password reset token.",
        )
    if user.reset_expires_at and user.reset_expires_at < _utcnow_naive():
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Password reset token has expired. Please request a new one.",
        )

    user.password_hash = hash_password(payload.new_password)
    user.reset_token = None
    user.reset_expires_at = None
    db.commit()
    return {"message": "Password reset successfully. You can now log in with your new password."}


@router.get("/me", response_model=UserResponse)
def get_profile(current_user: User = Depends(get_current_citizen)):
    return UserResponse.model_validate(current_user)


@router.put("/me", response_model=UserResponse)
def update_profile(
    payload: ProfileUpdateRequest,
    current_user: User = Depends(get_current_citizen),
    db: Session = Depends(get_db),
):
    if payload.full_name is not None:
        current_user.full_name = payload.full_name.strip()
    if payload.phone is not None:
        current_user.phone = payload.phone.strip() or None
    if payload.district is not None:
        current_user.district = payload.district.strip() or None
    if payload.preferred_language is not None:
        current_user.preferred_language = payload.preferred_language
    if payload.browser_notifications_enabled is not None:
        current_user.browser_notifications_enabled = payload.browser_notifications_enabled

    db.commit()
    db.refresh(current_user)
    return UserResponse.model_validate(current_user)


@router.post("/change-password")
def change_password(
    payload: ChangePasswordRequest,
    current_user: User = Depends(get_current_citizen),
    db: Session = Depends(get_db),
):
    if not verify_password(payload.current_password, current_user.password_hash):
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Current password is incorrect.",
        )
    current_user.password_hash = hash_password(payload.new_password)
    db.commit()
    return {"message": "Password updated successfully."}


@router.post("/request-deletion")
def request_account_deletion(
    payload: AccountDeletionRequest,
    current_user: User = Depends(get_current_citizen),
    db: Session = Depends(get_db),
):
    if payload.confirm_email.strip().lower() != current_user.email.lower():
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Confirmation email does not match your account email.",
        )

    if payload.delete_immediately:
        # Remove citizen's private uploaded documents from disk before cascading DB deletion
        user_dir = settings.upload_path / f"user_{current_user.id}"
        if user_dir.exists():
            shutil.rmtree(user_dir, ignore_errors=True)
        db.delete(current_user)
        db.commit()
        return {
            "deleted": True,
            "message": "Your CivicEase citizen account and all uploaded private documents have been permanently deleted.",
        }

    current_user.deletion_requested = True
    current_user.deletion_requested_at = _utcnow_naive()
    db.commit()
    return {
        "deleted": False,
        "deletion_requested": True,
        "message": (
            "Your account deletion request has been recorded. You may also choose immediate deletion "
            "from My Profile at any time to erase all data and documents right away."
        ),
    }
