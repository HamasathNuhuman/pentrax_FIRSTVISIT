"""Automatic Smart Notifications Service & Real-Time WebSocket Broadcaster."""
from datetime import datetime, timedelta, timezone
import logging
from typing import Any, Dict, List, Optional, Set

from fastapi import WebSocket
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from app.models.models import (
    Appointment,
    Notification,
    Preparation,
    PreparationChecklistItem,
    QueueToken,
)

logger = logging.getLogger(__name__)


class RealtimeConnectionManager:
    """Manages per-citizen WebSocket connections for notifications and queue tracking."""

    def __init__(self) -> None:
        self.user_notification_sockets: Dict[int, Set[WebSocket]] = {}
        self.queue_token_sockets: Dict[int, Set[WebSocket]] = {}

    async def connect_notifications(self, user_id: int, ws: WebSocket) -> None:
        await ws.accept()
        self.user_notification_sockets.setdefault(user_id, set()).add(ws)

    def disconnect_notifications(self, user_id: int, ws: WebSocket) -> None:
        sockets = self.user_notification_sockets.get(user_id)
        if sockets:
            sockets.discard(ws)

    async def connect_queue(self, token_id: int, ws: WebSocket) -> None:
        await ws.accept()
        self.queue_token_sockets.setdefault(token_id, set()).add(ws)

    def disconnect_queue(self, token_id: int, ws: WebSocket) -> None:
        sockets = self.queue_token_sockets.get(token_id)
        if sockets:
            sockets.discard(ws)

    async def push_notification(self, user_id: int, payload: Dict[str, Any]) -> None:
        sockets = list(self.user_notification_sockets.get(user_id, set()))
        for ws in sockets:
            try:
                await ws.send_json({"event": "notification", "data": payload})
            except Exception:
                self.disconnect_notifications(user_id, ws)

    async def push_queue_update(self, token_id: int, payload: Dict[str, Any]) -> None:
        sockets = list(self.queue_token_sockets.get(token_id, set()))
        for ws in sockets:
            try:
                await ws.send_json({"event": "queue_update", "data": payload})
            except Exception:
                self.disconnect_queue(token_id, ws)


realtime_manager = RealtimeConnectionManager()


def _utcnow_naive() -> datetime:
    return datetime.now(timezone.utc).replace(tzinfo=None)


def create_notification_idempotent(
    db: Session,
    user_id: int,
    category: str,
    title: str,
    message: str,
    dedupe_key: Optional[str] = None,
    scheduled_for: Optional[datetime] = None,
    appointment_id: Optional[int] = None,
    queue_token_id: Optional[int] = None,
    preparation_id: Optional[int] = None,
    deliver_immediately: bool = True,
) -> Optional[Notification]:
    """Create a notification while preventing duplicates via `dedupe_key`."""
    if dedupe_key:
        existing = (
            db.query(Notification)
            .filter(Notification.dedupe_key == dedupe_key)
            .first()
        )
        if existing:
            return existing

    now = _utcnow_naive()
    sched = scheduled_for or now
    delivered = now if (deliver_immediately and sched <= now) else None

    notif = Notification(
        user_id=user_id,
        appointment_id=appointment_id,
        queue_token_id=queue_token_id,
        preparation_id=preparation_id,
        category=category,
        title=title,
        message=message,
        dedupe_key=dedupe_key,
        scheduled_for=sched,
        delivered_at=delivered,
        is_read=False,
        is_cancelled=False,
        browser_pushed=False,
    )
    try:
        db.add(notif)
        db.flush()
        return notif
    except IntegrityError:
        db.rollback()
        if dedupe_key:
            return (
                db.query(Notification)
                .filter(Notification.dedupe_key == dedupe_key)
                .first()
            )
        return None


def cancel_outdated_appointment_reminders(db: Session, appointment_id: int) -> int:
    """Cancel all pending/undelivered reminder notifications for a cancelled or rescheduled appointment."""
    reminder_categories = ["reminder_24h", "reminder_1h", "reminder_15m", "missing_documents"]
    updated = (
        db.query(Notification)
        .filter(
            Notification.appointment_id == appointment_id,
            Notification.category.in_(reminder_categories),
            Notification.is_cancelled == False,  # noqa: E712
        )
        .update({"is_cancelled": True}, synchronize_session=False)
    )
    db.flush()
    return updated


def schedule_appointment_notifications(
    db: Session,
    appointment: Appointment,
    is_reschedule: bool = False,
) -> List[Notification]:
    """Generate confirmation/reschedule notification plus 24h, 1h, and 15m automated reminders."""
    created: List[Notification] = []
    appt_dt = datetime.combine(appointment.scheduled_date, appointment.scheduled_start_time)
    version_tag = f"v{int(datetime.now(timezone.utc).timestamp())}" if is_reschedule else "v1"
    svc_name = appointment.service.name_en if appointment.service else "Service"
    centre_name = appointment.centre.name if appointment.centre else "Service Centre"
    date_str = appointment.scheduled_date.strftime("%Y-%m-%d")
    time_str = appointment.scheduled_start_time.strftime("%H:%M")

    if is_reschedule:
        cancel_outdated_appointment_reminders(db, appointment.id)
        notif = create_notification_idempotent(
            db,
            user_id=appointment.user_id,
            appointment_id=appointment.id,
            category="appointment_rescheduled",
            title="Appointment Rescheduled",
            message=(
                f"Your simulated appointment ({appointment.reference_number}) for {svc_name} "
                f"has been rescheduled to {date_str} at {time_str} ({centre_name}). "
                f"Previous reminders have been cancelled and updated reminders scheduled."
            ),
            dedupe_key=f"appt:{appointment.id}:rescheduled:{version_tag}",
            deliver_immediately=True,
        )
        if notif:
            created.append(notif)
    else:
        notif = create_notification_idempotent(
            db,
            user_id=appointment.user_id,
            appointment_id=appointment.id,
            category="appointment_confirmation",
            title="Appointment Confirmed",
            message=(
                f"Simulated appointment confirmed! Reference: {appointment.reference_number} for {svc_name} "
                f"at {centre_name} on {date_str} at {time_str}. Automatic reminders (24h, 1h, 15m) have been scheduled."
            ),
            dedupe_key=f"appt:{appointment.id}:confirmed",
            deliver_immediately=True,
        )
        if notif:
            created.append(notif)

    # Schedule 24-hour, 1-hour, and 15-minute reminders
    now = _utcnow_naive()
    reminders = [
        (
            "reminder_24h",
            appt_dt - timedelta(hours=24),
            "24-Hour Appointment Reminder",
            f"Reminder: Your simulated {svc_name} appointment ({appointment.reference_number}) is in 24 hours "
            f"({date_str} at {time_str}, {centre_name}). Review your document checklist before your visit.",
        ),
        (
            "reminder_1h",
            appt_dt - timedelta(hours=1),
            "1-Hour Appointment Reminder",
            f"Your simulated {svc_name} appointment ({appointment.reference_number}) starts in 1 hour ({time_str}) "
            f"at {centre_name}. Keep your original documents ready.",
        ),
        (
            "reminder_15m",
            appt_dt - timedelta(minutes=15),
            "15-Minute Appointment Reminder",
            f"Starting soon! Your simulated {svc_name} appointment ({appointment.reference_number}) begins in 15 minutes. "
            f"Open Queue Tracking to perform simulated check-in.",
        ),
    ]

    for category, remind_at, title, message in reminders:
        # If appointment is in the future (or today), schedule reminder; if remind_at already passed slightly but appt is still upcoming,
        # schedule it for immediate delivery only for the closest applicable window so user sees reminders working cleanly.
        if remind_at > now:
            n = create_notification_idempotent(
                db,
                user_id=appointment.user_id,
                appointment_id=appointment.id,
                category=category,
                title=title,
                message=message,
                dedupe_key=f"appt:{appointment.id}:{category}:{date_str}:{time_str}",
                scheduled_for=remind_at,
                deliver_immediately=False,
            )
            if n:
                created.append(n)
        elif appt_dt > now:
            # Appointment is sooner than this reminder offset -> deliver once immediately as an upcoming alert
            n = create_notification_idempotent(
                db,
                user_id=appointment.user_id,
                appointment_id=appointment.id,
                category=category,
                title=title,
                message=message,
                dedupe_key=f"appt:{appointment.id}:{category}:{date_str}:{time_str}",
                scheduled_for=now,
                deliver_immediately=True,
            )
            if n:
                created.append(n)

    return created


def notify_appointment_cancelled(db: Session, appointment: Appointment) -> Optional[Notification]:
    cancel_outdated_appointment_reminders(db, appointment.id)
    svc_name = appointment.service.name_en if appointment.service else "Service"
    return create_notification_idempotent(
        db,
        user_id=appointment.user_id,
        appointment_id=appointment.id,
        category="appointment_cancelled",
        title="Appointment Cancelled",
        message=(
            f"Your simulated appointment ({appointment.reference_number}) for {svc_name} "
            f"on {appointment.scheduled_date} has been cancelled. All upcoming reminders have been cancelled."
        ),
        dedupe_key=f"appt:{appointment.id}:cancelled",
        deliver_immediately=True,
    )


def notify_queue_status(db: Session, token: QueueToken) -> Optional[Notification]:
    svc_name = token.service.name_en if token.service else "Service"
    if token.status == "serving" or token.people_ahead == 0:
        return create_notification_idempotent(
            db,
            user_id=token.user_id,
            appointment_id=token.appointment_id,
            queue_token_id=token.id,
            category="your_turn",
            title=f"Your Turn Now! Token {token.token_number}",
            message=(
                f"Token {token.token_number} is now being called for {svc_name}! "
                f"Please proceed to the simulated counter with your prepared documents."
            ),
            dedupe_key=f"queue:{token.id}:your_turn",
            deliver_immediately=True,
        )
    if token.status == "approaching" or token.people_ahead <= 2:
        return create_notification_idempotent(
            db,
            user_id=token.user_id,
            appointment_id=token.appointment_id,
            queue_token_id=token.id,
            category="queue_approaching",
            title=f"Your Turn Is Approaching ({token.token_number})",
            message=(
                f"Only {token.people_ahead} person(s) ahead of token {token.token_number} for {svc_name}. "
                f"ML predicted wait: ~{token.ml_predicted_wait_mins:.0f} min. Please stay near the counter area."
            ),
            dedupe_key=f"queue:{token.id}:approaching",
            deliver_immediately=True,
        )
    return None


def notify_missing_documents_if_needed(
    db: Session,
    preparation: Preparation,
    missing_titles: List[str],
    appointment_id: Optional[int] = None,
) -> Optional[Notification]:
    if not missing_titles:
        return None
    svc_name = preparation.service.name_en if preparation.service else "your service"
    preview = ", ".join(missing_titles[:3])
    more = f" (+{len(missing_titles) - 3} more)" if len(missing_titles) > 3 else ""
    day_bucket = _utcnow_naive().strftime("%Y-%m-%d")
    return create_notification_idempotent(
        db,
        user_id=preparation.user_id,
        preparation_id=preparation.id,
        appointment_id=appointment_id,
        category="missing_documents",
        title="Missing Document Reminder",
        message=(
            f"You still have {len(missing_titles)} incomplete document(s) for {svc_name}: "
            f"{preview}{more}. Upload them in My Documents for preliminary OCR checks."
        ),
        dedupe_key=f"missing_docs:prep:{preparation.id}:{day_bucket}",
        deliver_immediately=True,
    )


def run_scheduled_notification_sweep(db: Session) -> List[Notification]:
    """
    Executed periodically by APScheduler:
    1. Marks due scheduled reminders as delivered.
    2. Checks upcoming appointments with incomplete checklists and emits missing-document reminders.
    Returns newly delivered notifications so they can be pushed over WebSockets.
    """
    now = _utcnow_naive()
    newly_delivered: List[Notification] = []

    due_notifs = (
        db.query(Notification)
        .filter(
            Notification.is_cancelled == False,  # noqa: E712
            Notification.delivered_at.is_(None),
            Notification.scheduled_for <= now,
        )
        .all()
    )
    for notif in due_notifs:
        notif.delivered_at = now
        newly_delivered.append(notif)

    # Check active booked appointments for missing documents on linked preparation
    upcoming_appts = (
        db.query(Appointment)
        .filter(
            Appointment.status.in_(["booked", "rescheduled"]),
            Appointment.preparation_id.is_not(None),
        )
        .all()
    )
    for appt in upcoming_appts:
        prep = db.query(Preparation).filter(Preparation.id == appt.preparation_id).first()
        if not prep:
            continue
        missing_items = (
            db.query(PreparationChecklistItem)
            .filter(
                PreparationChecklistItem.preparation_id == prep.id,
                PreparationChecklistItem.is_required == True,  # noqa: E712
                PreparationChecklistItem.status != "completed",
            )
            .all()
        )
        if missing_items:
            titles = [m.requirement.title_en for m in missing_items if m.requirement]
            n = notify_missing_documents_if_needed(db, prep, titles, appointment_id=appt.id)
            if n and n.delivered_at and (now - n.delivered_at).total_seconds() < 5:
                newly_delivered.append(n)

    db.commit()
    return newly_delivered


def serialize_notification(n: Notification) -> Dict[str, Any]:
    return {
        "id": n.id,
        "appointment_id": n.appointment_id,
        "queue_token_id": n.queue_token_id,
        "preparation_id": n.preparation_id,
        "category": n.category,
        "title": n.title,
        "message": n.message,
        "scheduled_for": n.scheduled_for.isoformat() if n.scheduled_for else None,
        "delivered_at": n.delivered_at.isoformat() if n.delivered_at else None,
        "is_read": n.is_read,
        "is_cancelled": n.is_cancelled,
        "browser_pushed": n.browser_pushed,
        "created_at": n.created_at.isoformat() if n.created_at else None,
    }
