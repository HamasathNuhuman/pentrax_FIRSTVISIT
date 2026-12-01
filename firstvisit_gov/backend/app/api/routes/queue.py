"""Digital Queue Tracking Routes (Citizen-Only Simulated Queue Tracking)."""
from typing import List, Optional

from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy.orm import Session, joinedload

from app.api.deps import get_current_citizen
from app.core.database import get_db
from app.models.models import QueueToken, User
from app.schemas.schemas import CheckInRequest, QueueTokenOut
from app.services.notification_service import realtime_manager, serialize_notification
from app.services.queue_service import (
    advance_single_token,
    check_in_for_appointment,
    serialize_queue_token,
)

router = APIRouter(prefix="/queue", tags=["Digital Queue Tracking"])


def _load_token(db: Session, token_id: int, user_id: int) -> QueueToken:
    token = (
        db.query(QueueToken)
        .options(
            joinedload(QueueToken.appointment),
            joinedload(QueueToken.service),
            joinedload(QueueToken.centre),
        )
        .filter(QueueToken.id == token_id, QueueToken.user_id == user_id)
        .first()
    )
    if not token:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Queue token not found.")
    return token


@router.post("/check-in", response_model=QueueTokenOut, status_code=status.HTTP_201_CREATED)
async def simulated_check_in(
    payload: CheckInRequest,
    current_user: User = Depends(get_current_citizen),
    db: Session = Depends(get_db),
):
    token = check_in_for_appointment(
        db=db,
        user_id=current_user.id,
        appointment_id=payload.appointment_id,
    )
    loaded = _load_token(db, token.id, current_user.id)
    serialized = serialize_queue_token(loaded)
    await realtime_manager.push_queue_update(loaded.id, serialized)
    return QueueTokenOut(**serialized)


@router.get("/active", response_model=Optional[QueueTokenOut])
def get_active_queue_token(
    current_user: User = Depends(get_current_citizen),
    db: Session = Depends(get_db),
):
    token = (
        db.query(QueueToken)
        .options(
            joinedload(QueueToken.appointment),
            joinedload(QueueToken.service),
            joinedload(QueueToken.centre),
        )
        .filter(
            QueueToken.user_id == current_user.id,
            QueueToken.status.in_(["waiting", "approaching", "serving"]),
        )
        .order_by(QueueToken.checked_in_at.desc())
        .first()
    )
    if not token:
        return None
    return QueueTokenOut(**serialize_queue_token(token))


@router.get("", response_model=List[QueueTokenOut])
def list_my_queue_tokens(
    current_user: User = Depends(get_current_citizen),
    db: Session = Depends(get_db),
):
    tokens = (
        db.query(QueueToken)
        .options(
            joinedload(QueueToken.appointment),
            joinedload(QueueToken.service),
            joinedload(QueueToken.centre),
        )
        .filter(QueueToken.user_id == current_user.id)
        .order_by(QueueToken.checked_in_at.desc())
        .all()
    )
    return [QueueTokenOut(**serialize_queue_token(t)) for t in tokens]


@router.post("/{token_id}/simulate-step", response_model=QueueTokenOut)
async def advance_own_simulated_queue(
    token_id: int,
    current_user: User = Depends(get_current_citizen),
    db: Session = Depends(get_db),
):
    """Citizen-scoped demonstration helper to advance their own simulated queue by one step."""
    token = _load_token(db, token_id, current_user.id)
    updated, notif = advance_single_token(db, token, steps=1)
    db.commit()

    refreshed = _load_token(db, updated.id, current_user.id)
    serialized = serialize_queue_token(refreshed)
    await realtime_manager.push_queue_update(refreshed.id, serialized)
    if notif is not None:
        await realtime_manager.push_notification(
            current_user.id, serialize_notification(notif)
        )
    return QueueTokenOut(**serialized)
