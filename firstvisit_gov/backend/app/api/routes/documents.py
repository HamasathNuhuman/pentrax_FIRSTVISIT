"""Private Citizen Document Storage & OCR Checker Routes."""
import hashlib
from pathlib import Path
from typing import List, Optional
import uuid

from fastapi import APIRouter, Depends, File, Form, HTTPException, Query, UploadFile, status
from fastapi.responses import FileResponse
from sqlalchemy.orm import Session, joinedload

from app.api.deps import get_current_citizen
from app.core.config import get_settings
from app.core.database import get_db
from app.models.models import (
    Document,
    Preparation,
    PreparationChecklistItem,
    ServiceRequirement,
    User,
)
from app.schemas.schemas import DocumentOut, OCRResultOut
from app.services.ocr_service import run_ocr_for_document
from app.services.readiness_service import calculate_readiness

router = APIRouter(prefix="/documents", tags=["My Documents & OCR Checker"])
settings = get_settings()

ALLOWED_EXTENSIONS = {".pdf", ".png", ".jpg", ".jpeg", ".webp", ".bmp", ".tiff", ".tif"}
ALLOWED_MIME_PREFIXES = ("image/", "application/pdf")


def _serialize_document(doc: Document) -> DocumentOut:
    latest_ocr = doc.ocr_results[0] if doc.ocr_results else None
    return DocumentOut(
        id=doc.id,
        preparation_id=doc.preparation_id,
        requirement_id=doc.requirement_id,
        requirement_title=doc.requirement.title_en if doc.requirement else None,
        original_filename=doc.original_filename,
        mime_type=doc.mime_type,
        file_size_bytes=doc.file_size_bytes,
        version=doc.version,
        uploaded_at=doc.uploaded_at,
        updated_at=doc.updated_at,
        latest_ocr=OCRResultOut.model_validate(latest_ocr) if latest_ocr else None,
    )


def _validate_and_save_file(user_id: int, upload: UploadFile) -> dict:
    filename = upload.filename or "document.bin"
    ext = Path(filename).suffix.lower()
    if ext not in ALLOWED_EXTENSIONS:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=f"Unsupported file type '{ext}'. Allowed formats: PDF, PNG, JPG, JPEG, WEBP, BMP, TIFF.",
        )

    content = upload.file.read()
    max_bytes = settings.MAX_UPLOAD_SIZE_MB * 1024 * 1024
    if len(content) == 0:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Uploaded file is empty.")
    if len(content) > max_bytes:
        raise HTTPException(
            status_code=status.HTTP_413_REQUEST_ENTITY_TOO_LARGE,
            detail=f"File exceeds maximum allowed size of {settings.MAX_UPLOAD_SIZE_MB} MB.",
        )

    mime_type = upload.content_type or ("application/pdf" if ext == ".pdf" else "image/png")
    if not any(mime_type.startswith(p) for p in ALLOWED_MIME_PREFIXES):
        mime_type = "application/pdf" if ext == ".pdf" else "image/png"

    user_dir = settings.upload_path / f"user_{user_id}"
    user_dir.mkdir(parents=True, exist_ok=True)
    stored_filename = f"{uuid.uuid4().hex}{ext}"
    file_path = user_dir / stored_filename
    file_path.write_bytes(content)

    sha256_hash = hashlib.sha256(content).hexdigest()
    return {
        "original_filename": filename[:255],
        "stored_filename": stored_filename,
        "file_path": str(file_path),
        "mime_type": mime_type,
        "file_size_bytes": len(content),
        "sha256_hash": sha256_hash,
    }


def _sync_checklist_after_ocr(
    db: Session,
    user_id: int,
    doc: Document,
    ocr_status: str,
) -> None:
    if not doc.preparation_id or not doc.requirement_id:
        return
    prep = (
        db.query(Preparation)
        .filter(Preparation.id == doc.preparation_id, Preparation.user_id == user_id)
        .first()
    )
    if not prep:
        return

    chk = (
        db.query(PreparationChecklistItem)
        .filter(
            PreparationChecklistItem.preparation_id == prep.id,
            PreparationChecklistItem.requirement_id == doc.requirement_id,
        )
        .first()
    )
    if chk:
        chk.document_id = doc.id
        if ocr_status == "Passed":
            chk.status = "completed"
        elif ocr_status in ("Needs Review", "Missing Information"):
            chk.status = "needs_review"
        else:
            chk.status = "in_progress"
        db.flush()
    calculate_readiness(db, prep, persist_record=True)


@router.get("", response_model=List[DocumentOut])
def list_my_documents(
    preparation_id: Optional[int] = Query(default=None),
    current_user: User = Depends(get_current_citizen),
    db: Session = Depends(get_db),
):
    query = (
        db.query(Document)
        .options(joinedload(Document.ocr_results), joinedload(Document.requirement))
        .filter(Document.user_id == current_user.id, Document.is_deleted == False)  # noqa: E712
        .order_by(Document.uploaded_at.desc())
    )
    if preparation_id is not None:
        query = query.filter(Document.preparation_id == preparation_id)
    docs = query.all()
    return [_serialize_document(d) for d in docs]


@router.post("/upload", response_model=DocumentOut, status_code=status.HTTP_201_CREATED)
def upload_document(
    file: UploadFile = File(...),
    preparation_id: Optional[int] = Form(default=None),
    requirement_id: Optional[int] = Form(default=None),
    run_ocr: bool = Form(default=True),
    current_user: User = Depends(get_current_citizen),
    db: Session = Depends(get_db),
):
    prep: Optional[Preparation] = None
    if preparation_id is not None:
        prep = (
            db.query(Preparation)
            .filter(Preparation.id == preparation_id, Preparation.user_id == current_user.id)
            .first()
        )
        if not prep:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="Referenced preparation was not found in your account.",
            )

    req: Optional[ServiceRequirement] = None
    if requirement_id is not None:
        req = db.query(ServiceRequirement).filter(ServiceRequirement.id == requirement_id).first()
        if not req:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="Referenced requirement was not found.",
            )

    saved = _validate_and_save_file(current_user.id, file)

    doc = Document(
        user_id=current_user.id,
        preparation_id=prep.id if prep else None,
        requirement_id=req.id if req else None,
        original_filename=saved["original_filename"],
        stored_filename=saved["stored_filename"],
        file_path=saved["file_path"],
        mime_type=saved["mime_type"],
        file_size_bytes=saved["file_size_bytes"],
        sha256_hash=saved["sha256_hash"],
        version=1,
        is_deleted=False,
    )
    db.add(doc)
    db.flush()

    if run_ocr:
        ocr = run_ocr_for_document(db, doc, requirement=req)
        _sync_checklist_after_ocr(db, current_user.id, doc, ocr.preliminary_status)

    db.commit()
    loaded = (
        db.query(Document)
        .options(joinedload(Document.ocr_results), joinedload(Document.requirement))
        .filter(Document.id == doc.id)
        .first()
    )
    return _serialize_document(loaded)


@router.put("/{document_id}/replace", response_model=DocumentOut)
def replace_document(
    document_id: int,
    file: UploadFile = File(...),
    current_user: User = Depends(get_current_citizen),
    db: Session = Depends(get_db),
):
    doc = (
        db.query(Document)
        .options(joinedload(Document.requirement))
        .filter(
            Document.id == document_id,
            Document.user_id == current_user.id,
            Document.is_deleted == False,  # noqa: E712
        )
        .first()
    )
    if not doc:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Document not found.")

    old_path = Path(doc.file_path)
    saved = _validate_and_save_file(current_user.id, file)

    doc.original_filename = saved["original_filename"]
    doc.stored_filename = saved["stored_filename"]
    doc.file_path = saved["file_path"]
    doc.mime_type = saved["mime_type"]
    doc.file_size_bytes = saved["file_size_bytes"]
    doc.sha256_hash = saved["sha256_hash"]
    doc.version += 1
    db.flush()

    if old_path.exists():
        try:
            old_path.unlink()
        except OSError:
            pass

    ocr = run_ocr_for_document(db, doc, requirement=doc.requirement)
    _sync_checklist_after_ocr(db, current_user.id, doc, ocr.preliminary_status)

    db.commit()
    loaded = (
        db.query(Document)
        .options(joinedload(Document.ocr_results), joinedload(Document.requirement))
        .filter(Document.id == doc.id)
        .first()
    )
    return _serialize_document(loaded)


@router.post("/{document_id}/ocr", response_model=DocumentOut)
def rerun_document_ocr(
    document_id: int,
    current_user: User = Depends(get_current_citizen),
    db: Session = Depends(get_db),
):
    doc = (
        db.query(Document)
        .options(joinedload(Document.requirement))
        .filter(
            Document.id == document_id,
            Document.user_id == current_user.id,
            Document.is_deleted == False,  # noqa: E712
        )
        .first()
    )
    if not doc:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Document not found.")

    ocr = run_ocr_for_document(db, doc, requirement=doc.requirement)
    _sync_checklist_after_ocr(db, current_user.id, doc, ocr.preliminary_status)
    db.commit()

    loaded = (
        db.query(Document)
        .options(joinedload(Document.ocr_results), joinedload(Document.requirement))
        .filter(Document.id == doc.id)
        .first()
    )
    return _serialize_document(loaded)


@router.get("/{document_id}/download")
def download_private_document(
    document_id: int,
    current_user: User = Depends(get_current_citizen),
    db: Session = Depends(get_db),
):
    doc = (
        db.query(Document)
        .filter(
            Document.id == document_id,
            Document.user_id == current_user.id,
            Document.is_deleted == False,  # noqa: E712
        )
        .first()
    )
    if not doc:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Document not found.")

    path = Path(doc.file_path)
    if not path.exists():
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Stored file not found.")

    return FileResponse(
        path=str(path),
        media_type=doc.mime_type,
        filename=doc.original_filename,
    )


@router.delete("/{document_id}")
def delete_document(
    document_id: int,
    current_user: User = Depends(get_current_citizen),
    db: Session = Depends(get_db),
):
    doc = (
        db.query(Document)
        .filter(
            Document.id == document_id,
            Document.user_id == current_user.id,
            Document.is_deleted == False,  # noqa: E712
        )
        .first()
    )
    if not doc:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Document not found.")

    prep_id = doc.preparation_id
    req_id = doc.requirement_id
    path = Path(doc.file_path)

    # Unlink checklist item if referencing this document
    if prep_id and req_id:
        chk = (
            db.query(PreparationChecklistItem)
            .filter(
                PreparationChecklistItem.preparation_id == prep_id,
                PreparationChecklistItem.requirement_id == req_id,
                PreparationChecklistItem.document_id == doc.id,
            )
            .first()
        )
        if chk:
            chk.document_id = None
            chk.status = "pending"

    if path.exists():
        try:
            path.unlink()
        except OSError:
            pass

    db.delete(doc)
    db.flush()

    if prep_id:
        prep = (
            db.query(Preparation)
            .filter(Preparation.id == prep_id, Preparation.user_id == current_user.id)
            .first()
        )
        if prep:
            calculate_readiness(db, prep, persist_record=True)

    db.commit()
    return {"message": "Document permanently deleted from your private CivicEase storage."}
