"""Machine Learning Waiting-Time Prediction Routes (Scikit-learn Random Forest Regression)."""
from typing import List

from fastapi import APIRouter, Depends
from sqlalchemy.orm import Session

from app.api.deps import get_current_citizen
from app.core.database import get_db
from app.models.models import MLPredictionRecord, User
from app.schemas.schemas import MLModelMetricsOut, MLPredictRequest, MLPredictResponse
from app.services.ml_wait_time_service import ml_wait_time_service

router = APIRouter(prefix="/ml", tags=["ML Waiting-Time Prediction"])


@router.get("/metrics", response_model=MLModelMetricsOut)
def get_ml_model_metrics(_: User = Depends(get_current_citizen)):
    return MLModelMetricsOut(**ml_wait_time_service.get_metrics())


@router.post("/predict-wait-time", response_model=MLPredictResponse)
def predict_wait_time(
    payload: MLPredictRequest,
    current_user: User = Depends(get_current_citizen),
    db: Session = Depends(get_db),
):
    result = ml_wait_time_service.predict(
        service_category=payload.service_category,
        time_of_day_hour=payload.time_of_day_hour,
        day_of_week=payload.day_of_week,
        people_waiting=payload.people_waiting,
        active_counters=payload.active_counters,
        avg_service_duration_mins=payload.avg_service_duration_mins,
        db=db,
        user_id=current_user.id,
        queue_token_id=payload.queue_token_id,
    )
    db.commit()
    return MLPredictResponse(**result)


@router.get("/history")
def get_my_ml_predictions(
    current_user: User = Depends(get_current_citizen),
    db: Session = Depends(get_db),
):
    records = (
        db.query(MLPredictionRecord)
        .filter(MLPredictionRecord.user_id == current_user.id)
        .order_by(MLPredictionRecord.created_at.desc())
        .limit(25)
        .all()
    )
    return [
        {
            "id": r.id,
            "service_category": r.service_category,
            "time_of_day_hour": r.time_of_day_hour,
            "day_of_week": r.day_of_week,
            "people_waiting": r.people_waiting,
            "active_counters": r.active_counters,
            "avg_service_duration_mins": r.avg_service_duration_mins,
            "predicted_wait_mins": r.predicted_wait_mins,
            "model_version": r.model_version,
            "model_mae": r.model_mae,
            "model_rmse": r.model_rmse,
            "created_at": r.created_at.isoformat() if r.created_at else None,
        }
        for r in records
    ]
