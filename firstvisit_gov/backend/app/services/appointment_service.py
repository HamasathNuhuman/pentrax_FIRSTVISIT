"""Smart Appointment Booking Service (Simulated Centres & Slots)."""
from datetime import datetime, timezone
import secrets
from typing import Optional

from fastapi import HTTPException, status
from sqlalchemy.orm import Session

from app.models.models import (
    Appointment,
    AppointmentSlot,
    Preparation,
    Service,
    ServiceCentre,
)
from app.services.notification_service import (
    notify_appointment_cancelled,
    schedule_appointment_notifications,
)
from app.services.readiness_service import calculate_readiness


def _generate_reference_number(service_code: str) -> str:
    year = datetime.now(timezone.utc).year
    suffix = secrets.token_hex(3).upper()
    return f"CE-{year}-{service_code}-{suffix}"


def book_appointment(
    db: Session,
    user_id: int,
    service_id: int,
    centre_id: int,
    slot_id: int,
    preparation_id: Optional[int] = None,
    notes: Optional[str] = None,
) -> Appointment:
    service = db.query(Service).filter(Service.id == service_id, Service.is_active == True).first()  # noqa: E712
    if not service:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Service not found.")

    centre = db.query(ServiceCentre).filter(ServiceCentre.id == centre_id).first()
    if not centre:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Service centre not found.")

    if service.slug not in (centre.supported_service_slugs_json or []):
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Selected service centre does not offer this simulated service.",
        )

    # Check preparation readiness eligibility (configured readiness condition)
    readiness_pct = 0.0
    prep: Optional[Preparation] = None
    if preparation_id is not None:
        prep = (
            db.query(Preparation)
            .filter(
                Preparation.id == preparation_id,
                Preparation.user_id == user_id,
                Preparation.service_id == service_id,
            )
            .first()
        )
        if not prep:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="Linked service preparation not found for your account.",
            )
    else:
        # Automatically attach the citizen's latest preparation for this service if one exists
        prep = (
            db.query(Preparation)
            .filter(Preparation.user_id == user_id, Preparation.service_id == service_id)
            .order_by(Preparation.updated_at.desc())
            .first()
        )

    if prep is None:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=(
                f"Please start a preparation checklist for {service.name_en} and reach at least "
                f"{service.readiness_threshold_pct}% Visit Readiness before booking an appointment."
            ),
        )

    readiness = calculate_readiness(db, prep, persist_record=True)
    readiness_pct = readiness["readiness_percentage"]
    if not readiness["booking_eligible"]:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=(
                f"Your Visit Readiness is currently {readiness_pct}%. "
                f"At least {service.readiness_threshold_pct}% readiness is required to book a simulated appointment."
            ),
        )

    # Lock slot row to prevent concurrent overbooking
    slot = (
        db.query(AppointmentSlot)
        .filter(
            AppointmentSlot.id == slot_id,
            AppointmentSlot.centre_id == centre_id,
            AppointmentSlot.service_id == service_id,
        )
        .with_for_update()
        .first()
    )
    if not slot:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Selected appointment slot was not found for this centre and service.",
        )
    if not slot.is_available or slot.booked_count >= slot.capacity:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="This time slot is fully booked or unavailable. Please pick another slot.",
        )

    # Prevent duplicate active bookings for the same citizen + service on the same date or exact slot
    duplicate = (
        db.query(Appointment)
        .filter(
            Appointment.user_id == user_id,
            Appointment.service_id == service_id,
            Appointment.scheduled_date == slot.slot_date,
            Appointment.status.in_(["booked", "rescheduled", "checked_in"]),
        )
        .first()
    )
    if duplicate:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail=(
                f"You already have an active appointment ({duplicate.reference_number}) for {service.name_en} "
                f"on {slot.slot_date}. Reschedule or cancel it instead of creating a duplicate booking."
            ),
        )

    slot.booked_count += 1
    if slot.booked_count >= slot.capacity:
        slot.is_available = False

    ref = _generate_reference_number(service.code)
    appt = Appointment(
        reference_number=ref,
        user_id=user_id,
        preparation_id=prep.id,
        service_id=service.id,
        centre_id=centre.id,
        slot_id=slot.id,
        scheduled_date=slot.slot_date,
        scheduled_start_time=slot.start_time,
        scheduled_end_time=slot.end_time,
        status="booked",
        readiness_pct_at_booking=readiness_pct,
        notes=notes,
    )
    prep.status = "appointment_booked"
    db.add(appt)
    db.flush()

    # Reload relationships for notification messages
    db.refresh(appt)
    schedule_appointment_notifications(db, appt, is_reschedule=False)
    db.commit()
    db.refresh(appt)
    return appt


def reschedule_appointment(
    db: Session,
    user_id: int,
    appointment_id: int,
    new_slot_id: int,
    new_centre_id: Optional[int] = None,
    notes: Optional[str] = None,
) -> Appointment:
    appt = (
        db.query(Appointment)
        .filter(Appointment.id == appointment_id, Appointment.user_id == user_id)
        .first()
    )
    if not appt:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Appointment not found.")

    if appt.status not in ("booked", "rescheduled"):
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=f"Cannot reschedule an appointment with status '{appt.status}'.",
        )

    if new_slot_id == appt.slot_id:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Please choose a different time slot to reschedule.",
        )

    target_centre_id = new_centre_id or appt.centre_id

    new_slot = (
        db.query(AppointmentSlot)
        .filter(
            AppointmentSlot.id == new_slot_id,
            AppointmentSlot.centre_id == target_centre_id,
            AppointmentSlot.service_id == appt.service_id,
        )
        .with_for_update()
        .first()
    )
    if not new_slot or not new_slot.is_available or new_slot.booked_count >= new_slot.capacity:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="The requested new time slot is unavailable or fully booked.",
        )

    # Release old slot capacity
    old_slot = (
        db.query(AppointmentSlot)
        .filter(AppointmentSlot.id == appt.slot_id)
        .with_for_update()
        .first()
    )
    if old_slot:
        old_slot.booked_count = max(0, old_slot.booked_count - 1)
        old_slot.is_available = old_slot.booked_count < old_slot.capacity

    # Reserve new slot
    new_slot.booked_count += 1
    if new_slot.booked_count >= new_slot.capacity:
        new_slot.is_available = False

    appt.centre_id = target_centre_id
    appt.slot_id = new_slot.id
    appt.scheduled_date = new_slot.slot_date
    appt.scheduled_start_time = new_slot.start_time
    appt.scheduled_end_time = new_slot.end_time
    appt.status = "rescheduled"
    if notes is not None:
        appt.notes = notes

    db.flush()
    db.refresh(appt)
    schedule_appointment_notifications(db, appt, is_reschedule=True)
    db.commit()
    db.refresh(appt)
    return appt


def cancel_appointment(
    db: Session,
    user_id: int,
    appointment_id: int,
) -> Appointment:
    appt = (
        db.query(Appointment)
        .filter(Appointment.id == appointment_id, Appointment.user_id == user_id)
        .first()
    )
    if not appt:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Appointment not found.")

    if appt.status in ("cancelled", "completed"):
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=f"Appointment is already {appt.status}.",
        )

    slot = (
        db.query(AppointmentSlot)
        .filter(AppointmentSlot.id == appt.slot_id)
        .with_for_update()
        .first()
    )
    if slot:
        slot.booked_count = max(0, slot.booked_count - 1)
        slot.is_available = slot.booked_count < slot.capacity

    appt.status = "cancelled"
    appt.cancelled_at = datetime.now(timezone.utc).replace(tzinfo=None)
    db.flush()
    notify_appointment_cancelled(db, appt)
    db.commit()
    db.refresh(appt)
    return appt
