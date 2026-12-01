"""Automatic Smart Notifications Centre Routes."""
from datetime import datetime, timezone
from typing import List

from fastapi import APIRouter, Depends, HTTPException, Query, status
from sqlalchemy.orm import Session

from app.api.deps import get_current_citizen
from app.core.database import get_db
from app.models.models import Notification, User
from app.schemas.schemas import NotificationOut
from app.services.notification_service import (
    realtime_manager,
    run_scheduled_notification_sweep,
    serialize_notification,
)

router = APIRouter(prefix="/notifications", tags=["Automatic Smart Notifications"])


@router.get("", response_model=List[NotificationOut])
def list_my_notifications(
    include_scheduled: bool = Query(default=False),
    current_user: User = Depends(get_current_citizen),
    db: Session = Depends(get_db),
):
    now = datetime.now(timezone.utc).replace(tzinfo=None)
    query = db.query(Notification).filter(
        Notification.user_id == current_user.id,
        Notification.is_cancelled == False,  # noqa: E712
    )
    if not include_scheduled:
        query = query.filter(
            (Notification.delivered_at.is_not(None)) | (Notification.scheduled_for <= now)
        )
    notifs = query.order_by(Notification.scheduled_for.desc(), Notification.id.desc()).limit(60).all()
    return [NotificationOut.model_validate(n) for n in notifs]


@router.patch("/{notification_id}/read", response_model=NotificationOut)
def mark_notification_read(
    notification_id: int,
    current_user: User = Depends(get_current_citizen),
    db: Session = Depends(get_db),
):
    notif = (
        db.query(Notification)
        .filter(Notification.id == notification_id, Notification.user_id == current_user.id)
        .first()
    )
    if not notif:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Notification not found.")
    notif.is_read = True
    db.commit()
    db.refresh(notif)
    return NotificationOut.model_validate(notif)


@router.post("/mark-all-read")
def mark_all_notifications_read(
    current_user: User = Depends(get_current_citizen),
    db: Session = Depends(get_db),
):
    db.query(Notification).filter(
        Notification.user_id == current_user.id,
        Notification.is_read == False,  # noqa: E712
    ).update({"is_read": True}, synchronize_session=False)
    db.commit()
    return {"message": "All notifications marked as read."}


@router.patch("/{notification_id}/browser-pushed")
def mark_browser_pushed(
    notification_id: int,
    current_user: User = Depends(get_current_citizen),
    db: Session = Depends(get_db),
):
    notif = (
        db.query(Notification)
        .filter(Notification.id == notification_id, Notification.user_id == current_user.id)
        .first()
    )
    if not notif:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Notification not found.")
    notif.browser_pushed = True
    db.commit()
    return {"id": notif.id, "browser_pushed": True}


@router.post("/run-sweep")
async def trigger_notification_sweep(
    current_user: User = Depends(get_current_citizen),
    db: Session = Depends(get_db),
):
    """Manually run the due-reminder & missing-document sweep (helpful for testing)."""
    delivered = run_scheduled_notification_sweep(db)
    user_delivered = [n for n in delivered if n.user_id == current_user.id]
    for n in user_delivered:
        await realtime_manager.push_notification(current_user.id, serialize_notification(n))
    return {
        "delivered_for_you": len(user_delivered),
        "notifications": [NotificationOut.model_validate(n) for n in user_delivered],
    }
