"""Government Service Directory & Simulated Service Centres Routes."""
from typing import List, Optional

from fastapi import APIRouter, Depends, HTTPException, Query, status
from sqlalchemy.orm import Session, joinedload

from app.api.deps import get_current_citizen
from app.core.database import get_db
from app.models.models import Service, ServiceCentre, User
from app.schemas.schemas import ServiceCentreOut, ServiceOut

router = APIRouter(prefix="/services", tags=["Government Service Directory"])


@router.get("", response_model=List[ServiceOut])
def list_services(
    category: Optional[str] = Query(default=None),
    search: Optional[str] = Query(default=None),
    db: Session = Depends(get_db),
):
    query = (
        db.query(Service)
        .options(joinedload(Service.requirements), joinedload(Service.questions))
        .filter(Service.is_active == True)  # noqa: E712
        .order_by(Service.id.asc())
    )
    if category:
        query = query.filter(Service.category == category)

    services = query.all()
    if search:
        s = search.strip().lower()
        services = [
            svc
            for svc in services
            if s in svc.name_en.lower()
            or s in svc.description_en.lower()
            or s in svc.category.lower()
            or s in svc.name_si.lower()
            or s in svc.name_ta.lower()
        ]
    return services


@router.get("/centres", response_model=List[ServiceCentreOut])
def list_service_centres(
    service_slug: Optional[str] = Query(default=None),
    district: Optional[str] = Query(default=None),
    db: Session = Depends(get_db),
    _: User = Depends(get_current_citizen),
):
    query = db.query(ServiceCentre).order_by(ServiceCentre.district.asc())
    if district:
        query = query.filter(ServiceCentre.district == district)
    centres = query.all()
    if service_slug:
        centres = [
            c for c in centres if service_slug in (c.supported_service_slugs_json or [])
        ]
    return centres


@router.get("/{service_id}", response_model=ServiceOut)
def get_service_detail(service_id: int, db: Session = Depends(get_db)):
    svc = (
        db.query(Service)
        .options(joinedload(Service.requirements), joinedload(Service.questions))
        .filter(Service.id == service_id, Service.is_active == True)  # noqa: E712
        .first()
    )
    if not svc:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Service not found.")
    return svc
