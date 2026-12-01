"""Smart Appointment Booking Routes (Simulated Service Centres & Slots)."""
from datetime import date, timedelta
from typing import List, Optional

from fastapi import APIRouter, Depends, Query, status
from sqlalchemy.orm import Session, joinedload

from app.api.deps import get_current_citizen
from app.core.database import get_db
from app.models.models import Appointment, AppointmentSlot, QueueToken, User
from app.schemas.schemas import (
    AppointmentOut,
    AppointmentSlotOut,
    BookAppointmentRequest,
    RescheduleAppointmentRequest,
)
from app.services.appointment_service import (
    book_appointment,
    cancel_appointment,
    reschedule_appointment,
)

router = APIRouter(prefix="/appointments", tags=["Smart Appointment Booking"])


def serialize_appointment(appt: Appointment) -> AppointmentOut:
    active_token = next(
        (t for t in (appt.queue_tokens or []) if t.status in ("waiting", "approaching", "serving")),
        None,
    )
    return AppointmentOut(
        id=appt.id,
        reference_number=appt.reference_number,
        preparation_id=appt.preparation_id,
        service_id=appt.service_id,
        service_name=appt.service.name_en if appt.service else "",
        service_code=appt.service.code if appt.service else "",
        centre_id=appt.centre_id,
        centre_name=appt.centre.name if appt.centre else "",
        centre_district=appt.centre.district if appt.centre else "",
        slot_id=appt.slot_id,
        scheduled_date=appt.scheduled_date,
        scheduled_start_time=appt.scheduled_start_time.strftime("%H:%M"),
        scheduled_end_time=appt.scheduled_end_time.strftime("%H:%M"),
        status=appt.status,
        readiness_pct_at_booking=appt.readiness_pct_at_booking,
        notes=appt.notes,
        has_active_token=active_token is not None,
        active_token_id=active_token.id if active_token else None,
        created_at=appt.created_at,
    )


@router.get("/slots", response_model=List[AppointmentSlotOut])
def get_available_slots(
    service_id: int = Query(...),
    centre_id: int = Query(...),
    slot_date: Optional[date] = Query(default=None),
    _: User = Depends(get_current_citizen),
    db: Session = Depends(get_db),
):
    today = date.today()
    query = (
        db.query(AppointmentSlot)
        .filter(
            AppointmentSlot.service_id == service_id,
            AppointmentSlot.centre_id == centre_id,
            AppointmentSlot.slot_date >= today,
        )
        .order_by(AppointmentSlot.slot_date.asc(), AppointmentSlot.start_time.asc())
    )
    if slot_date is not None:
        query = query.filter(AppointmentSlot.slot_date == slot_date)
    else:
        query = query.filter(AppointmentSlot.slot_date <= today + timedelta(days=7))

    slots = query.all()
    return [
        AppointmentSlotOut(
            id=s.id,
            centre_id=s.centre_id,
            service_id=s.service_id,
            slot_date=s.slot_date,
            start_time=s.start_time.strftime("%H:%M"),
            end_time=s.end_time.strftime("%H:%M"),
            capacity=s.capacity,
            booked_count=s.booked_count,
            remaining_capacity=max(0, s.capacity - s.booked_count),
            is_available=bool(s.is_available and s.booked_count < s.capacity),
        )
        for s in slots
    ]


@router.get("", response_model=List[AppointmentOut])
def list_my_appointments(
    current_user: User = Depends(get_current_citizen),
    db: Session = Depends(get_db),
):
    appts = (
        db.query(Appointment)
        .options(
            joinedload(Appointment.service),
            joinedload(Appointment.centre),
            joinedload(Appointment.queue_tokens),
        )
        .filter(Appointment.user_id == current_user.id)
        .order_by(Appointment.scheduled_date.desc(), Appointment.scheduled_start_time.desc())
        .all()
    )
    return [serialize_appointment(a) for a in appts]


@router.post("", response_model=AppointmentOut, status_code=status.HTTP_201_CREATED)
def create_appointment(
    payload: BookAppointmentRequest,
    current_user: User = Depends(get_current_citizen),
    db: Session = Depends(get_db),
):
    appt = book_appointment(
        db=db,
        user_id=current_user.id,
        service_id=payload.service_id,
        centre_id=payload.centre_id,
        slot_id=payload.slot_id,
        preparation_id=payload.preparation_id,
        notes=payload.notes,
    )
    loaded = (
        db.query(Appointment)
        .options(
            joinedload(Appointment.service),
            joinedload(Appointment.centre),
            joinedload(Appointment.queue_tokens),
        )
        .filter(Appointment.id == appt.id)
        .first()
    )
    return serialize_appointment(loaded)


@router.put("/{appointment_id}/reschedule", response_model=AppointmentOut)
def reschedule_my_appointment(
    appointment_id: int,
    payload: RescheduleAppointmentRequest,
    current_user: User = Depends(get_current_citizen),
    db: Session = Depends(get_db),
):
    appt = reschedule_appointment(
        db=db,
        user_id=current_user.id,
        appointment_id=appointment_id,
        new_slot_id=payload.new_slot_id,
        new_centre_id=payload.new_centre_id,
        notes=payload.notes,
    )
    loaded = (
        db.query(Appointment)
        .options(
            joinedload(Appointment.service),
            joinedload(Appointment.centre),
            joinedload(Appointment.queue_tokens),
        )
        .filter(Appointment.id == appt.id)
        .first()
    )
    return serialize_appointment(loaded)


@router.post("/{appointment_id}/cancel", response_model=AppointmentOut)
def cancel_my_appointment(
    appointment_id: int,
    current_user: User = Depends(get_current_citizen),
    db: Session = Depends(get_db),
):
    appt = cancel_appointment(
        db=db,
        user_id=current_user.id,
        appointment_id=appointment_id,
    )
    loaded = (
        db.query(Appointment)
        .options(
            joinedload(Appointment.service),
            joinedload(Appointment.centre),
            joinedload(Appointment.queue_tokens),
        )
        .filter(Appointment.id == appt.id)
        .first()
    )
    return serialize_appointment(loaded)
