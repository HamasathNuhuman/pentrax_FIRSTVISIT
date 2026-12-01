"""AI-Powered Personalized Service Assistant & Preparation Checklist Routes."""
from typing import List

from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy.orm import Session, joinedload

from app.api.deps import get_current_citizen
from app.core.database import get_db
from app.models.models import (
    Preparation,
    PreparationChecklistItem,
    Service,
    User,
)
from app.schemas.schemas import (
    ChecklistItemOut,
    ChecklistStatusUpdateRequest,
    PreparationOut,
    ReadinessOut,
    StartPreparationRequest,
    SubmitAssistantAnswersRequest,
)
from app.services.ai_assistant_service import evaluate_and_generate_checklist
from app.services.readiness_service import calculate_readiness

router = APIRouter(prefix="/preparations", tags=["AI Service Assistant & Preparations"])


def serialize_preparation(db: Session, prep: Preparation, persist_readiness: bool = False) -> PreparationOut:
    service = prep.service
    readiness_dict = calculate_readiness(db, prep, persist_record=persist_readiness)

    checklist_out: List[ChecklistItemOut] = []
    sorted_items = sorted(
        prep.checklist_items,
        key=lambda i: i.requirement.sort_order if i.requirement else 999,
    )
    for item in sorted_items:
        req = item.requirement
        doc = item.document if (item.document and not item.document.is_deleted) else None
        latest_ocr = doc.ocr_results[0] if (doc and doc.ocr_results) else None
        checklist_out.append(
            ChecklistItemOut(
                id=item.id,
                requirement_id=item.requirement_id,
                code=req.code if req else "",
                title_en=req.title_en if req else "",
                title_si=req.title_si if req else "",
                title_ta=req.title_ta if req else "",
                description_en=req.description_en if req else "",
                is_required=item.is_required,
                status=item.status,
                notes=item.notes,
                document_id=doc.id if doc else None,
                document_filename=doc.original_filename if doc else None,
                ocr_status=latest_ocr.preliminary_status if latest_ocr else None,
                updated_at=item.updated_at,
            )
        )

    responses_out = [
        {
            "question_id": r.question_id,
            "question_key": r.question_key,
            "answer_text": r.answer_text,
            "parsed_intent": r.parsed_intent_json,
        }
        for r in prep.responses
    ]

    return PreparationOut(
        id=prep.id,
        service_id=prep.service_id,
        service_name_en=service.name_en if service else "",
        service_name_si=service.name_si if service else "",
        service_name_ta=service.name_ta if service else "",
        service_slug=service.slug if service else "",
        language=prep.language,
        status=prep.status,
        ai_summary=prep.ai_summary,
        ai_next_steps=list(prep.ai_next_steps_json or []),
        ai_provider_used=prep.ai_provider_used,
        responses=responses_out,
        checklist_items=checklist_out,
        readiness=ReadinessOut(**readiness_dict),
        created_at=prep.created_at,
        updated_at=prep.updated_at,
    )


def _load_citizen_prep(db: Session, prep_id: int, user_id: int) -> Preparation:
    prep = (
        db.query(Preparation)
        .options(
            joinedload(Preparation.service).joinedload(Service.requirements),
            joinedload(Preparation.service).joinedload(Service.questions),
            joinedload(Preparation.responses),
            joinedload(Preparation.checklist_items).joinedload(PreparationChecklistItem.requirement),
            joinedload(Preparation.checklist_items).joinedload(PreparationChecklistItem.document),
        )
        .filter(Preparation.id == prep_id, Preparation.user_id == user_id)
        .first()
    )
    if not prep:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Service preparation not found for your account.",
        )
    return prep


@router.get("", response_model=List[PreparationOut])
def list_my_preparations(
    current_user: User = Depends(get_current_citizen),
    db: Session = Depends(get_db),
):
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
    return [serialize_preparation(db, p, persist_readiness=False) for p in preps]


@router.post("/start", response_model=PreparationOut, status_code=status.HTTP_201_CREATED)
def start_preparation(
    payload: StartPreparationRequest,
    current_user: User = Depends(get_current_citizen),
    db: Session = Depends(get_db),
):
    service = (
        db.query(Service)
        .options(joinedload(Service.requirements), joinedload(Service.questions))
        .filter(Service.id == payload.service_id, Service.is_active == True)  # noqa: E712
        .first()
    )
    if not service:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Service not found.")

    # Reuse an ongoing in-progress preparation for the same service if desired, or create fresh
    existing = (
        db.query(Preparation)
        .filter(
            Preparation.user_id == current_user.id,
            Preparation.service_id == service.id,
            Preparation.status.in_(["in_progress", "ready"]),
        )
        .order_by(Preparation.updated_at.desc())
        .first()
    )
    if existing:
        existing.language = payload.language
        db.commit()
        return serialize_preparation(db, _load_citizen_prep(db, existing.id, current_user.id))

    prep = Preparation(
        user_id=current_user.id,
        service_id=service.id,
        language=payload.language,
        status="in_progress",
    )
    db.add(prep)
    db.flush()

    # Pre-populate mandatory checklist items immediately so citizen sees baseline requirements
    for req in sorted(service.requirements, key=lambda r: r.sort_order):
        if req.is_mandatory and not req.condition_key:
            db.add(
                PreparationChecklistItem(
                    preparation_id=prep.id,
                    requirement_id=req.id,
                    is_required=True,
                    status="pending",
                )
            )
    db.commit()
    loaded = _load_citizen_prep(db, prep.id, current_user.id)
    return serialize_preparation(db, loaded, persist_readiness=True)


@router.get("/{preparation_id}", response_model=PreparationOut)
def get_preparation_detail(
    preparation_id: int,
    current_user: User = Depends(get_current_citizen),
    db: Session = Depends(get_db),
):
    prep = _load_citizen_prep(db, preparation_id, current_user.id)
    return serialize_preparation(db, prep)


@router.post("/{preparation_id}/assistant", response_model=PreparationOut)
def submit_assistant_answers(
    preparation_id: int,
    payload: SubmitAssistantAnswersRequest,
    current_user: User = Depends(get_current_citizen),
    db: Session = Depends(get_db),
):
    prep = _load_citizen_prep(db, preparation_id, current_user.id)
    evaluate_and_generate_checklist(
        db=db,
        preparation=prep,
        service=prep.service,
        answers_payload=[a.model_dump() for a in payload.answers],
        freeform_note=payload.freeform_note,
        language=payload.language,
    )
    calculate_readiness(db, prep, persist_record=True, emit_missing_reminder=True)
    db.commit()
    refreshed = _load_citizen_prep(db, prep.id, current_user.id)
    return serialize_preparation(db, refreshed)


@router.patch("/{preparation_id}/checklist/{item_id}", response_model=PreparationOut)
def update_checklist_item_status(
    preparation_id: int,
    item_id: int,
    payload: ChecklistStatusUpdateRequest,
    current_user: User = Depends(get_current_citizen),
    db: Session = Depends(get_db),
):
    prep = _load_citizen_prep(db, preparation_id, current_user.id)
    item = (
        db.query(PreparationChecklistItem)
        .filter(
            PreparationChecklistItem.id == item_id,
            PreparationChecklistItem.preparation_id == prep.id,
        )
        .first()
    )
    if not item:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Checklist item not found.",
        )

    item.status = payload.status
    if payload.notes is not None:
        item.notes = payload.notes
    db.flush()

    calculate_readiness(db, prep, persist_record=True)
    db.commit()
    refreshed = _load_citizen_prep(db, prep.id, current_user.id)
    return serialize_preparation(db, refreshed)
