"""Smart Visit Readiness Routes."""
from typing import List

from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy.orm import Session, joinedload

from app.api.deps import get_current_citizen
from app.core.database import get_db
from app.models.models import Preparation, PreparationChecklistItem, User
from app.schemas.schemas import ReadinessOut
from app.services.readiness_service import calculate_readiness

router = APIRouter(prefix="/readiness", tags=["Smart Visit Readiness"])


@router.get("", response_model=List[ReadinessOut])
def list_all_my_readiness(
    current_user: User = Depends(get_current_citizen),
    db: Session = Depends(get_db),
):
    preps = (
        db.query(Preparation)
        .options(
            joinedload(Preparation.service),
            joinedload(Preparation.checklist_items).joinedload(PreparationChecklistItem.requirement),
            joinedload(Preparation.checklist_items).joinedload(PreparationChecklistItem.document),
        )
        .filter(Preparation.user_id == current_user.id)
        .order_by(Preparation.updated_at.desc())
        .all()
    )
    results = []
    for p in preps:
        data = calculate_readiness(db, p, persist_record=False)
        results.append(ReadinessOut(**data))
    return results


@router.get("/{preparation_id}", response_model=ReadinessOut)
def get_preparation_readiness(
    preparation_id: int,
    current_user: User = Depends(get_current_citizen),
    db: Session = Depends(get_db),
):
    prep = (
        db.query(Preparation)
        .options(
            joinedload(Preparation.service),
            joinedload(Preparation.checklist_items).joinedload(PreparationChecklistItem.requirement),
            joinedload(Preparation.checklist_items).joinedload(PreparationChecklistItem.document),
        )
        .filter(Preparation.id == preparation_id, Preparation.user_id == current_user.id)
        .first()
    )
    if not prep:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Service preparation not found.",
        )

    data = calculate_readiness(db, prep, persist_record=True)
    db.commit()
    return ReadinessOut(**data)
