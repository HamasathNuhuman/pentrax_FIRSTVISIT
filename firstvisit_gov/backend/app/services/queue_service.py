"""Digital Queue Tracking & Controlled Queue Simulation Service.

Strict citizen-only scope: NO admin or staff queue-management interface.
Clearly distinguishes simulated queue progression from actual Scikit-learn Random Forest Regression wait-time predictions.
"""
from datetime import datetime, timezone
import random
from typing import Any, Dict, List, Optional, Tuple

from fastapi import HTTPException, status
from sqlalchemy.orm import Session

from app.models.models import Appointment, Notification, QueueToken
from app.services.ml_wait_time_service import ml_wait_time_service
from app.services.notification_service import notify_queue_status


def _compute_simulated_wait(people_ahead: int, avg_service_mins: float, active_counters: int) -> float:
    if people_ahead <= 0:
        return 0.0
    return round((people_ahead * avg_service_mins) / max(1, active_counters), 1)


def _predict_ml_wait(
    db: Session,
    token: QueueToken,
    record_prediction: bool = True,
) -> Dict[str, Any]:
    now = datetime.now()
    service_cat = token.service.category if token.service else "Identity & Civil Registration"
    return ml_wait_time_service.predict(
        service_category=service_cat,
        time_of_day_hour=now.hour if 8 <= now.hour <= 16 else 10,
        day_of_week=now.weekday(),
        people_waiting=token.people_ahead,
        active_counters=token.active_counters,
        avg_service_duration_mins=token.simulated_avg_service_mins,
        db=db if record_prediction else None,
        user_id=token.user_id,
        queue_token_id=token.id if token.id else None,
    )


def serialize_queue_token(token: QueueToken) -> Dict[str, Any]:
    metrics = ml_wait_time_service.get_metrics()
    initial = max(1, token.queue_position_initial)
    if token.status in ("serving", "completed"):
        progress_pct = 100.0
    else:
        moved = max(0, initial - token.people_ahead)
        progress_pct = round(min(99.0, (moved / initial) * 100.0), 1)

    return {
        "id": token.id,
        "token_number": token.token_number,
        "appointment_id": token.appointment_id,
        "appointment_reference": token.appointment.reference_number if token.appointment else "",
        "service_id": token.service_id,
        "service_name": token.service.name_en if token.service else "",
        "service_category": token.service.category if token.service else "",
        "centre_id": token.centre_id,
        "centre_name": token.centre.name if token.centre else "",
        "queue_position_initial": token.queue_position_initial,
        "current_serving_number": token.current_serving_number,
        "token_sequence_number": token.token_sequence_number,
        "people_ahead": token.people_ahead,
        "queue_progress_pct": progress_pct,
        "active_counters": token.active_counters,
        "simulated_avg_service_mins": token.simulated_avg_service_mins,
        "simulated_wait_mins": token.simulated_wait_mins,
        "ml_predicted_wait_mins": token.ml_predicted_wait_mins,
        "ml_model_version": metrics["model_version"],
        "ml_model_mae": metrics["mae"],
        "ml_model_rmse": metrics["rmse"],
        "status": token.status,
        "checked_in_at": token.checked_in_at.isoformat() if token.checked_in_at else None,
        "last_updated_at": token.last_updated_at.isoformat() if token.last_updated_at else None,
        "served_at": token.served_at.isoformat() if token.served_at else None,
        "simulation_note": (
            "Simulated Queue Estimate: derived directly from current simulated people ahead, "
            "counters, and average service duration for demonstration."
        ),
        "ml_prediction_note": (
            f"Actual ML Prediction (Random Forest Regression {metrics['model_version']}, "
            f"MAE={metrics['mae']}m, RMSE={metrics['rmse']}m): trained on historical service queue features."
        ),
    }


def check_in_for_appointment(
    db: Session,
    user_id: int,
    appointment_id: int,
) -> QueueToken:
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
            detail=f"Cannot check in for a {appt.status} appointment.",
        )

    existing_token = (
        db.query(QueueToken)
        .filter(
            QueueToken.appointment_id == appt.id,
            QueueToken.user_id == user_id,
            QueueToken.status.in_(["waiting", "approaching", "serving"]),
        )
        .first()
    )
    if existing_token:
        return existing_token

    service = appt.service
    centre = appt.centre
    svc_code = service.code if service else "CE"

    # Controlled realistic demonstration queue (4 to 6 people ahead so citizen sees live progression smoothly)
    current_serving = random.randint(10, 28)
    people_ahead = random.randint(4, 6)
    token_seq = current_serving + people_ahead
    token_number = f"{svc_code}-{token_seq:03d}"
    active_counters = centre.active_counters if centre else 3
    avg_dur = float(service.estimated_duration_mins if service else 14)

    sim_wait = _compute_simulated_wait(people_ahead, avg_dur, active_counters)

    token = QueueToken(
        token_number=token_number,
        user_id=user_id,
        appointment_id=appt.id,
        service_id=appt.service_id,
        centre_id=appt.centre_id,
        queue_position_initial=people_ahead,
        current_serving_number=current_serving,
        token_sequence_number=token_seq,
        people_ahead=people_ahead,
        active_counters=active_counters,
        simulated_avg_service_mins=avg_dur,
        simulated_wait_mins=sim_wait,
        ml_predicted_wait_mins=sim_wait,
        status="waiting",
    )
    appt.status = "checked_in"
    db.add(token)
    db.flush()
    db.refresh(token)

    ml_out = _predict_ml_wait(db, token, record_prediction=True)
    token.ml_predicted_wait_mins = ml_out["predicted_wait_mins"]

    notify_queue_status(db, token)
    db.commit()
    db.refresh(token)
    return token


def advance_single_token(
    db: Session,
    token: QueueToken,
    steps: int = 1,
) -> Tuple[QueueToken, Optional[Notification]]:
    """Advance a simulated queue token by `steps` positions and recompute both simulated and ML wait times."""
    if token.status in ("completed", "cancelled"):
        return token, None

    if token.status == "serving":
        token.status = "completed"
        token.served_at = datetime.now(timezone.utc).replace(tzinfo=None)
        if token.appointment:
            token.appointment.status = "completed"
            if token.appointment.preparation_id:
                from app.models.models import Preparation

                prep = db.query(Preparation).filter(Preparation.id == token.appointment.preparation_id).first()
                if prep:
                    prep.status = "completed"
        db.flush()
        return token, None

    new_ahead = max(0, token.people_ahead - max(1, steps))
    token.people_ahead = new_ahead
    token.current_serving_number = token.token_sequence_number - new_ahead

    if new_ahead == 0:
        token.status = "serving"
        token.simulated_wait_mins = 0.0
        token.ml_predicted_wait_mins = 0.0
    else:
        token.status = "approaching" if new_ahead <= 2 else "waiting"
        token.simulated_wait_mins = _compute_simulated_wait(
            new_ahead, token.simulated_avg_service_mins, token.active_counters
        )
        ml_out = _predict_ml_wait(db, token, record_prediction=True)
        token.ml_predicted_wait_mins = ml_out["predicted_wait_mins"]

    notif = notify_queue_status(db, token)
    db.flush()
    return token, notif


def advance_all_active_simulated_queues(db: Session) -> List[Tuple[QueueToken, Optional[Notification]]]:
    """Controlled background queue tick for live WebSocket demonstration."""
    active_tokens = (
        db.query(QueueToken)
        .filter(QueueToken.status.in_(["waiting", "approaching"]))
        .all()
    )
    results: List[Tuple[QueueToken, Optional[Notification]]] = []
    for token in active_tokens:
        updated_token, notif = advance_single_token(db, token, steps=1)
        results.append((updated_token, notif))
    if results:
        db.commit()
    return results
