"""Authenticated Citizen WebSockets for Live Queue Tracking & Real-Time Notifications."""
from fastapi import APIRouter, Query, WebSocket, WebSocketDisconnect
from sqlalchemy.orm import joinedload

from app.core.database import SessionLocal
from app.core.security import decode_access_token
from app.models.models import QueueToken
from app.services.notification_service import realtime_manager
from app.services.queue_service import serialize_queue_token

router = APIRouter(tags=["WebSockets"])


def _extract_citizen_id(jwt_token: str) -> int | None:
    payload = decode_access_token(jwt_token)
    if not payload or not payload.get("sub"):
        return None
    try:
        return int(payload["sub"])
    except (TypeError, ValueError):
        return None


@router.websocket("/ws/notifications")
async def notifications_ws(websocket: WebSocket, token: str = Query(...)):
    user_id = _extract_citizen_id(token)
    if not user_id:
        await websocket.close(code=4001, reason="Unauthorized")
        return

    await realtime_manager.connect_notifications(user_id, websocket)
    try:
        await websocket.send_json({"event": "connected", "channel": "notifications"})
        while True:
            msg = await websocket.receive_text()
            if msg == "ping":
                await websocket.send_json({"event": "pong"})
    except WebSocketDisconnect:
        realtime_manager.disconnect_notifications(user_id, websocket)
    except Exception:
        realtime_manager.disconnect_notifications(user_id, websocket)


@router.websocket("/ws/queue/{token_id}")
async def queue_tracking_ws(websocket: WebSocket, token_id: int, token: str = Query(...)):
    user_id = _extract_citizen_id(token)
    if not user_id:
        await websocket.close(code=4001, reason="Unauthorized")
        return

    db = SessionLocal()
    try:
        q_token = (
            db.query(QueueToken)
            .options(
                joinedload(QueueToken.appointment),
                joinedload(QueueToken.service),
                joinedload(QueueToken.centre),
            )
            .filter(QueueToken.id == token_id, QueueToken.user_id == user_id)
            .first()
        )
        if not q_token:
            await websocket.close(code=4004, reason="Queue token not found")
            return
        initial_payload = serialize_queue_token(q_token)
    finally:
        db.close()

    await realtime_manager.connect_queue(token_id, websocket)
    try:
        await websocket.send_json({"event": "queue_update", "data": initial_payload})
        while True:
            msg = await websocket.receive_text()
            if msg == "ping":
                await websocket.send_json({"event": "pong"})
    except WebSocketDisconnect:
        realtime_manager.disconnect_queue(token_id, websocket)
    except Exception:
        realtime_manager.disconnect_queue(token_id, websocket)
