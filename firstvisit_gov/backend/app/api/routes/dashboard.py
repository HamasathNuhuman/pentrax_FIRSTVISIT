"""Citizen Dashboard Summary Route."""
from datetime import date, datetime, timezone

from fastapi import APIRouter, Depends
from sqlalchemy.orm import Session, joinedload

from app.api.deps import get_current_citizen
from app.api.routes.appointments import serialize_appointment
from app.api.routes.assistant import serialize_preparation
from app.core.database import get_db
from app.models.models import (
    Appointment,
    Document,
    Notification,
    Preparation,
    PreparationChecklistItem,
    QueueToken,
    Service,
    User,
)
from app.schemas.schemas import DashboardOut, NotificationOut, QueueTokenOut, UserResponse
from app.services.queue_service import serialize_queue_token

router = APIRouter(prefix="/dashboard", tags=["Citizen Dashboard"])

PLATFORM_DISCLAIMER = (
    "CivicEase is an independent citizen service preparation platform for Sri Lanka. "
    "All listed services, service centres, appointments, and digital queues are illustrative and simulated. "
    "Always verify official requirements with the relevant government authority."
)


@router.get("", response_model=DashboardOut)
def get_citizen_dashboard(
    current_user: User = Depends(get_current_citizen),
    db: Session = Depends(get_db),
):
    total_services = db.query(Service).filter(Service.is_active == True).count()  # noqa: E712

    preps = (
        db.query(Preparation)
        .options(
            joinedload(Preparation.service),
            joinedload(Preparation.responses),
            joinedload(Preparation.checklist_items).joinedload(PreparationChecklistItem.requirement),
            joinedload(Preparation.checklist_items).joinedload(PreparationChecklistItem.document),
        )
        .filter(Preparation.user_id == current_user.id)
        .order_by(Preparation.updated_at.desc())
        .all()
    )
    serialized_preps = [serialize_preparation(db, p, persist_readiness=False) for p in preps]
    ongoing_preps = [p for p in serialized_preps if p.status != "completed"]

    avg_readiness = (
        round(
            sum((p.readiness.readiness_percentage if p.readiness else 0.0) for p in ongoing_preps)
            / len(ongoing_preps),
            1,
        )
        if ongoing_preps
        else 0.0
    )

    docs_count = (
        db.query(Document)
        .filter(Document.user_id == current_user.id, Document.is_deleted == False)  # noqa: E712
        .count()
    )

    today = date.today()
    appts = (
        db.query(Appointment)
        .options(
            joinedload(Appointment.service),
            joinedload(Appointment.centre),
            joinedload(Appointment.queue_tokens),
        )
        .filter(
            Appointment.user_id == current_user.id,
            Appointment.status.in_(["booked", "rescheduled", "checked_in"]),
            Appointment.scheduled_date >= today,
        )
        .order_by(Appointment.scheduled_date.asc(), Appointment.scheduled_start_time.asc())
        .limit(5)
        .all()
    )

    active_token = (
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

    now = datetime.now(timezone.utc).replace(tzinfo=None)
    recent_notifs = (
        db.query(Notification)
        .filter(
            Notification.user_id == current_user.id,
            Notification.is_cancelled == False,  # noqa: E712
            (Notification.delivered_at.is_not(None)) | (Notification.scheduled_for <= now),
        )
        .order_by(Notification.scheduled_for.desc(), Notification.id.desc())
        .limit(8)
        .all()
    )

    unread_count = (
        db.query(Notification)
        .filter(
            Notification.user_id == current_user.id,
            Notification.is_cancelled == False,  # noqa: E712
            Notification.is_read == False,  # noqa: E712
            (Notification.delivered_at.is_not(None)) | (Notification.scheduled_for <= now),
        )
        .count()
    )

    return DashboardOut(
        user=UserResponse.model_validate(current_user),
        total_services_available=total_services,
        ongoing_preparations_count=len(ongoing_preps),
        average_readiness_pct=avg_readiness,
        uploaded_documents_count=docs_count,
        upcoming_appointments=[serialize_appointment(a) for a in appts],
        ongoing_preparations=ongoing_preps[:5],
        active_queue_token=(
            QueueTokenOut(**serialize_queue_token(active_token)) if active_token else None
        ),
        recent_notifications=[NotificationOut.model_validate(n) for n in recent_notifs],
        unread_notifications_count=unread_count,
        platform_disclaimer=PLATFORM_DISCLAIMER,
    )
