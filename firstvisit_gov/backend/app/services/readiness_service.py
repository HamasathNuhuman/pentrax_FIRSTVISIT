"""Smart Visit Readiness Calculation Service."""
from datetime import datetime, timezone
from typing import Any, Dict, List

from sqlalchemy.orm import Session

from app.models.models import (
    Preparation,
    PreparationChecklistItem,
    ReadinessRecord,
)
from app.services.notification_service import notify_missing_documents_if_needed


def calculate_readiness(
    db: Session,
    preparation: Preparation,
    persist_record: bool = True,
    emit_missing_reminder: bool = False,
) -> Dict[str, Any]:
    """Calculate visit readiness %, completed/missing items, recommendations, and booking eligibility."""
    items: List[PreparationChecklistItem] = (
        db.query(PreparationChecklistItem)
        .filter(PreparationChecklistItem.preparation_id == preparation.id)
        .all()
    )
    required_items = [item for item in items if item.is_required]

    completed_items: List[Dict[str, Any]] = []
    missing_items: List[Dict[str, Any]] = []
    recommendations: List[str] = []

    for item in required_items:
        req = item.requirement
        latest_ocr = (
            item.document.ocr_results[0]
            if (item.document and not item.document.is_deleted and item.document.ocr_results)
            else None
        )
        entry = {
            "checklist_item_id": item.id,
            "requirement_id": item.requirement_id,
            "code": req.code if req else "",
            "title": req.title_en if req else "Requirement",
            "status": item.status,
            "document_uploaded": bool(item.document and not item.document.is_deleted),
            "ocr_status": latest_ocr.preliminary_status if latest_ocr else None,
        }

        if item.status == "completed":
            completed_items.append(entry)
        else:
            missing_items.append(entry)
            if not entry["document_uploaded"]:
                recommendations.append(
                    f"Upload a clear scan or PDF for '{entry['title']}' in My Documents to run an OCR check."
                )
            elif latest_ocr and latest_ocr.preliminary_status == "Missing Information":
                missing_fields = ", ".join(latest_ocr.missing_fields_json or [])
                recommendations.append(
                    f"Review '{entry['title']}': OCR flagged missing details ({missing_fields or 'key fields'}). Replace with a clearer document."
                )
            elif latest_ocr and latest_ocr.preliminary_status == "Needs Review":
                recommendations.append(
                    f"Verify extracted details for '{entry['title']}' and mark it Completed once confirmed."
                )
            else:
                recommendations.append(
                    f"Complete '{entry['title']}' on your checklist before booking."
                )

    total_required = len(required_items)
    completed_required = len(completed_items)
    readiness_pct = (
        round((completed_required / total_required) * 100.0, 1)
        if total_required > 0
        else 0.0
    )

    threshold = preparation.service.readiness_threshold_pct if preparation.service else 65
    booking_eligible = total_required > 0 and readiness_pct >= float(threshold)

    if booking_eligible and not recommendations:
        recommendations.append(
            "Great work! Your document preparation meets the readiness threshold. You can book a simulated appointment now."
        )
    elif booking_eligible:
        recommendations.insert(
            0,
            f"You meet the {threshold}% minimum threshold to book a simulated appointment, though completing the remaining item(s) is strongly advised.",
        )
    elif total_required == 0:
        recommendations.append(
            "Answer the AI Service Assistant questions first to generate your personalized document checklist."
        )
    else:
        recommendations.insert(
            0,
            f"Reach at least {threshold}% readiness (currently {readiness_pct}%) to unlock Smart Appointment Booking.",
        )

    # Update preparation status cleanly
    if preparation.status not in ("appointment_booked", "completed"):
        preparation.status = "ready" if booking_eligible else "in_progress"

    now = datetime.now(timezone.utc).replace(tzinfo=None)
    if persist_record:
        rec = ReadinessRecord(
            user_id=preparation.user_id,
            preparation_id=preparation.id,
            readiness_percentage=readiness_pct,
            total_required=total_required,
            completed_required=completed_required,
            missing_items_json=missing_items,
            completed_items_json=completed_items,
            recommendations_json=recommendations,
            booking_eligible=booking_eligible,
        )
        db.add(rec)
        db.flush()

    if emit_missing_reminder and missing_items:
        notify_missing_documents_if_needed(
            db,
            preparation=preparation,
            missing_titles=[m["title"] for m in missing_items],
        )

    return {
        "preparation_id": preparation.id,
        "service_id": preparation.service_id,
        "service_name": preparation.service.name_en if preparation.service else "",
        "readiness_percentage": readiness_pct,
        "threshold_percentage": threshold,
        "total_required": total_required,
        "completed_required": completed_required,
        "booking_eligible": booking_eligible,
        "completed_items": completed_items,
        "missing_items": missing_items,
        "recommendations": recommendations,
        "calculated_at": now,
    }
