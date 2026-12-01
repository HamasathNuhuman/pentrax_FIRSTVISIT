"""CivicEase FastAPI Application Entry Point."""
import asyncio
from contextlib import asynccontextmanager
import logging

from apscheduler.schedulers.asyncio import AsyncIOScheduler
from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware

from app.api.routes import (
    appointments,
    assistant,
    auth,
    dashboard,
    documents,
    ml,
    notifications,
    queue,
    readiness,
    services,
    websockets,
)
from app.core.config import get_settings
from app.core.database import Base, SessionLocal, engine
from app.services.ml_wait_time_service import ml_wait_time_service
from app.services.notification_service import (
    realtime_manager,
    run_scheduled_notification_sweep,
    serialize_notification,
)
from app.services.queue_service import (
    advance_all_active_simulated_queues,
    serialize_queue_token,
)
from app.services.seed_service import seed_database

logging.basicConfig(level=logging.INFO)
logger = logging.getLogger("civicease")
settings = get_settings()

scheduler = AsyncIOScheduler()


async def _notification_scheduler_job() -> None:
    db = SessionLocal()
    try:
        delivered = run_scheduled_notification_sweep(db)
        for notif in delivered:
            await realtime_manager.push_notification(
                notif.user_id, serialize_notification(notif)
            )
    except Exception as exc:
        logger.error("Notification scheduler job failed: %s", exc)
    finally:
        db.close()


async def _queue_simulation_job() -> None:
    db = SessionLocal()
    try:
        updates = advance_all_active_simulated_queues(db)
        for token, notif in updates:
            await realtime_manager.push_queue_update(
                token.id, serialize_queue_token(token)
            )
            if notif is not None:
                await realtime_manager.push_notification(
                    token.user_id, serialize_notification(notif)
                )
    except Exception as exc:
        logger.error("Queue simulation tick failed: %s", exc)
    finally:
        db.close()


@asynccontextmanager
async def lifespan(app: FastAPI):
    logger.info("Starting CivicEase API...")
    Base.metadata.create_all(bind=engine)

    db = SessionLocal()
    try:
        seed_database(db)
    finally:
        db.close()

    # Train or load Random Forest Regression model
    metrics = ml_wait_time_service.train(force_retrain=False)
    logger.info(
        "ML Waiting-Time Model ready (%s) | MAE=%.3f | RMSE=%.3f | R2=%.4f",
        metrics["model_version"],
        metrics["mae"],
        metrics["rmse"],
        metrics["r2_score"],
    )

    # Start background scheduler for automatic reminders & controlled queue simulation
    scheduler.add_job(
        _notification_scheduler_job,
        "interval",
        seconds=max(10, settings.NOTIFICATION_SCHEDULER_INTERVAL_SECONDS),
        id="civicease_notification_sweep",
        replace_existing=True,
    )
    scheduler.add_job(
        _queue_simulation_job,
        "interval",
        seconds=max(8, settings.QUEUE_SIMULATION_TICK_SECONDS),
        id="civicease_queue_simulation",
        replace_existing=True,
    )
    scheduler.start()
    logger.info("CivicEase APScheduler started.")

    yield

    if scheduler.running:
        scheduler.shutdown(wait=False)
    logger.info("CivicEase API stopped.")


app = FastAPI(
    title="CivicEase API",
    description=(
        "AI-Powered Citizen Service Preparation and Smart Appointment Assistance Platform "
        "for Sri Lankan citizens. Independent platform using illustrative and simulated data only."
    ),
    version="1.0.0",
    lifespan=lifespan,
)

app.add_middleware(
    CORSMiddleware,
    allow_origins=settings.cors_origin_list,
    allow_origin_regex=r"^http://(localhost|127\.0\.0\.1)(:\d+)?$",
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

API_V1_PREFIX = "/api/v1"
app.include_router(auth.router, prefix=API_V1_PREFIX)
app.include_router(dashboard.router, prefix=API_V1_PREFIX)
app.include_router(services.router, prefix=API_V1_PREFIX)
app.include_router(assistant.router, prefix=API_V1_PREFIX)
app.include_router(documents.router, prefix=API_V1_PREFIX)
app.include_router(readiness.router, prefix=API_V1_PREFIX)
app.include_router(appointments.router, prefix=API_V1_PREFIX)
app.include_router(queue.router, prefix=API_V1_PREFIX)
app.include_router(ml.router, prefix=API_V1_PREFIX)
app.include_router(notifications.router, prefix=API_V1_PREFIX)
app.include_router(websockets.router)


@app.get("/health", tags=["Health"])
def health_check():
    metrics = ml_wait_time_service.get_metrics()
    return {
        "status": "ok",
        "service": "CivicEase API",
        "independent_platform_notice": "Illustrative citizen assistance platform using simulated data only.",
        "ml_model": {
            "version": metrics["model_version"],
            "mae": metrics["mae"],
            "rmse": metrics["rmse"],
        },
    }
