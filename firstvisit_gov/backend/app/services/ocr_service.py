"""OCR Document Checker Service.

Supports image files (PNG, JPG, JPEG, WEBP, BMP, TIFF) and PDF documents.
Extracts text via PyMuPDF (PDF text layer + high-DPI rasterization), Tesseract OCR (pytesseract),
or EasyOCR when available, plus image legibility/contrast diagnostics and checklist comparison.
Clearly states that OCR is preliminary and does NOT verify official authenticity or legal validity.
"""
import io
import logging
import os
import re
import shutil
from pathlib import Path
from typing import Any, Dict, List, Optional, Tuple

import pymupdf as fitz  # PyMuPDF
import numpy as np
from PIL import Image, ImageOps, ImageStat
from sqlalchemy.orm import Session

from app.core.config import get_settings
from app.models.models import Document, OCRResult, ServiceRequirement

logger = logging.getLogger(__name__)
settings = get_settings()

OCR_DISCLAIMER = (
    "Preliminary OCR readiness check only. CivicEase OCR does NOT verify official authenticity, "
    "government stamps, legal validity, or final acceptance of this document."
)

# Common Sri Lankan document patterns for field extraction checks
NIC_OLD_PATTERN = re.compile(r"\b\d{9}[vVxX]\b")
NIC_NEW_PATTERN = re.compile(r"\b(?:19|20)\d{10}\b")
DATE_PATTERN = re.compile(
    r"\b(?:\d{4}[-/.]\d{1,2}[-/.]\d{1,2}|\d{1,2}[-/.]\d{1,2}[-/.]\d{2,4}|"
    r"\d{1,2}\s+(?:jan|feb|mar|apr|may|jun|jul|aug|sep|oct|nov|dec)[a-z]*\s+\d{4})\b",
    re.IGNORECASE,
)


def _find_tesseract_binary() -> Optional[str]:
    if settings.TESSERACT_CMD and Path(settings.TESSERACT_CMD).exists():
        return settings.TESSERACT_CMD
    found = shutil.which("tesseract")
    if found:
        return found
    for candidate in [
        r"C:\Program Files\Tesseract-OCR\tesseract.exe",
        r"C:\Program Files (x86)\Tesseract-OCR\tesseract.exe",
        "/usr/bin/tesseract",
        "/usr/local/bin/tesseract",
    ]:
        if os.path.exists(candidate):
            return candidate
    return None


def _assess_image_quality(img: Image.Image) -> Tuple[bool, float, List[str]]:
    """Inspect resolution, contrast, and sharpness variance to detect unreadable/blurry scans."""
    issues: List[str] = []
    width, height = img.size
    if width < 220 or height < 150:
        issues.append("Low image resolution (may hinder text readability)")

    gray = ImageOps.grayscale(img)
    stat = ImageStat.Stat(gray)
    mean_brightness = stat.mean[0]
    stddev = stat.stddev[0]

    if stddev < 14.0:
        issues.append("Very low contrast or blank/washed-out document scan")
    if mean_brightness < 35.0:
        issues.append("Image appears too dark")
    elif mean_brightness > 248.0:
        issues.append("Image appears blank or overly bright")

    # Simple Laplacian-like sharpness estimate using numpy gradients
    arr = np.asarray(gray.resize((min(width, 600), min(height, 600))), dtype=np.float32)
    gx = np.diff(arr, axis=1)
    gy = np.diff(arr, axis=0)
    edge_energy = float(np.mean(np.abs(gx)) + np.mean(np.abs(gy)))
    if edge_energy < 2.0:
        issues.append("Very faint text or blurry capture detected")

    quality_score = min(1.0, max(0.15, (stddev / 60.0) * 0.6 + min(edge_energy / 18.0, 1.0) * 0.4))
    is_clear = len(issues) == 0
    return is_clear, round(quality_score, 3), issues


def _ocr_pil_image(img: Image.Image) -> Tuple[str, float, str]:
    """Run OCR on a PIL Image using Tesseract OCR or EasyOCR if installed."""
    # Preprocess slightly for cleaner OCR (grayscale + autocontrast)
    prepared = ImageOps.autocontrast(ImageOps.grayscale(img))

    # 1. Try Tesseract OCR (pytesseract)
    tesseract_bin = _find_tesseract_binary()
    if tesseract_bin:
        try:
            import pytesseract

            pytesseract.pytesseract.tesseract_cmd = tesseract_bin
            data = pytesseract.image_to_data(
                prepared, output_type=pytesseract.Output.DICT
            )
            words = []
            confs = []
            for txt, conf in zip(data.get("text", []), data.get("conf", [])):
                t = (txt or "").strip()
                if t:
                    words.append(t)
                    try:
                        c = float(conf)
                        if c >= 0:
                            confs.append(c / 100.0)
                    except ValueError:
                        pass
            extracted = pytesseract.image_to_string(prepared).strip()
            avg_conf = round(float(np.mean(confs)), 3) if confs else (0.72 if extracted else 0.0)
            return extracted, avg_conf, "Tesseract OCR"
        except Exception as exc:
            logger.warning("Tesseract OCR execution failed: %s", exc)

    # 2. Try EasyOCR if installed
    try:
        import easyocr  # type: ignore

        reader = easyocr.Reader(["en"], gpu=False, verbose=False)
        results = reader.readtext(np.array(prepared))
        texts = [r[1] for r in results if r[1].strip()]
        confs = [float(r[2]) for r in results]
        extracted = "\n".join(texts).strip()
        avg_conf = round(float(np.mean(confs)), 3) if confs else 0.0
        return extracted, avg_conf, "EasyOCR"
    except ImportError:
        pass
    except Exception as exc:
        logger.warning("EasyOCR execution failed: %s", exc)

    # 3. Embedded image metadata fallback (e.g., PNG text chunks / EXIF description if present)
    meta_texts = []
    if hasattr(img, "info") and isinstance(img.info, dict):
        for k, v in img.info.items():
            if isinstance(v, str) and len(v.strip()) > 3 and k.lower() in {
                "description",
                "comment",
                "title",
                "ocr_text",
                "text",
                "subject",
            }:
                meta_texts.append(v.strip())
    if meta_texts:
        return "\n".join(meta_texts), 0.78, "Image-Metadata-Fallback (Install Tesseract/EasyOCR for raster OCR)"

    return "", 0.0, "OCR-Engine-Unavailable (Install Tesseract OCR or EasyOCR for image text extraction)"


def extract_document_text(file_path: Path, mime_type: str) -> Dict[str, Any]:
    """Extract text and readability signals from PDF or image files."""
    ext = file_path.suffix.lower()
    is_pdf = mime_type == "application/pdf" or ext == ".pdf"

    if is_pdf:
        doc = fitz.open(str(file_path))
        try:
            page_texts: List[str] = []
            for page in doc:
                txt = (page.get_text("text") or "").strip()
                if txt:
                    page_texts.append(txt)

            combined_text = "\n\n".join(page_texts).strip()
            if len(combined_text) >= 15:
                return {
                    "extracted_text": combined_text,
                    "confidence_score": 0.94,
                    "is_readable": True,
                    "engine_used": "PyMuPDF PDF Text Extractor",
                    "quality_issues": [],
                }

            # Scanned PDF without text layer -> rasterize first up to 3 pages and run OCR
            ocr_texts = []
            confs = []
            engine_used = "PyMuPDF + OCR"
            quality_issues: List[str] = []

            for page_index in range(min(3, len(doc))):
                pix = doc[page_index].get_pixmap(dpi=220)
                img = Image.open(io.BytesIO(pix.tobytes("png")))
                _, _, q_issues = _assess_image_quality(img)
                quality_issues.extend(q_issues)
                txt, conf, eng = _ocr_pil_image(img)
                engine_used = f"PyMuPDF + {eng}"
                if txt:
                    ocr_texts.append(txt)
                    confs.append(conf)

            final_text = "\n\n".join(ocr_texts).strip()
            avg_conf = round(float(np.mean(confs)), 3) if confs else 0.0
            return {
                "extracted_text": final_text,
                "confidence_score": avg_conf,
                "is_readable": len(final_text) >= 15 and avg_conf >= 0.4,
                "engine_used": engine_used,
                "quality_issues": sorted(set(quality_issues)),
            }
        finally:
            doc.close()

    # Image file
    with Image.open(file_path) as img:
        img_clear, quality_score, quality_issues = _assess_image_quality(img)
        extracted, conf, engine_used = _ocr_pil_image(img)
        is_readable = len(extracted.strip()) >= 12 and (conf >= 0.35 or img_clear)
        if not extracted.strip() and img_clear and "Unavailable" in engine_used:
            quality_issues.append(
                "Tesseract OCR binary is not installed on this server; upload a text-searchable PDF or install Tesseract OCR for image scanning."
            )
        return {
            "extracted_text": extracted,
            "confidence_score": conf if conf > 0 else round(quality_score * 0.3, 3),
            "is_readable": is_readable,
            "engine_used": engine_used,
            "quality_issues": quality_issues,
        }


def analyze_extracted_text_against_requirement(
    extracted_text: str,
    is_readable: bool,
    confidence_score: float,
    quality_issues: List[str],
    requirement: Optional[ServiceRequirement],
) -> Dict[str, Any]:
    """Compare extracted OCR text with checklist requirement keywords & expected fields."""
    text_lower = (extracted_text or "").lower()
    expected_keywords: List[str] = (
        list(requirement.expected_keywords_json or []) if requirement else []
    )
    required_fields: List[str] = (
        list(requirement.required_fields_json or []) if requirement else []
    )

    matched_keywords = [kw for kw in expected_keywords if kw.lower() in text_lower]

    missing_fields: List[str] = []
    for field_name in required_fields:
        fl = field_name.lower()
        found = False
        if "nic" in fl:
            found = bool(
                NIC_OLD_PATTERN.search(extracted_text or "")
                or NIC_NEW_PATTERN.search(extracted_text or "")
                or "nic" in text_lower
                or "identity" in text_lower
            )
        elif "date" in fl or "expiry" in fl:
            found = bool(DATE_PATTERN.search(extracted_text or "") or "date" in text_lower or "dob" in text_lower)
        elif "address" in fl:
            found = any(w in text_lower for w in ["address", "road", "street", "lane", "colombo", "kandy", "galle", "jaffna", "gampaha", "no."])
        elif "name" in fl:
            found = any(w in text_lower for w in ["name", "mr.", "ms.", "mrs.", "applicant", "holder"]) or len(text_lower.split()) >= 8
        elif "signature" in fl or "stamp" in fl:
            found = any(w in text_lower for w in ["sign", "signed", "certified", "stamp", "seal", "officer", "registrar", "niladhari", "doctor"])
        elif "number" in fl or "reference" in fl or "entry" in fl:
            found = bool(re.search(r"\b[A-Z0-9/-]{5,}\b", extracted_text or ""))
        else:
            tokens = [t for t in re.split(r"[^a-z0-9]+", fl) if len(t) > 2]
            found = any(t in text_lower for t in tokens)

        if not found:
            missing_fields.append(field_name)

    # Determine preliminary status
    if not is_readable or len((extracted_text or "").strip()) < 12:
        preliminary_status = "Needs Review"
        notes_parts = [
            "Unable to extract sufficient readable text from this document.",
        ]
        if quality_issues:
            notes_parts.append("Quality diagnostics: " + "; ".join(quality_issues) + ".")
        notes_parts.append("Please re-upload a clearer high-contrast scan or searchable PDF.")
        summary_notes = " ".join(notes_parts)
        if not missing_fields and required_fields:
            missing_fields = list(required_fields)
    else:
        keyword_ratio = (len(matched_keywords) / len(expected_keywords)) if expected_keywords else 1.0
        missing_ratio = (len(missing_fields) / len(required_fields)) if required_fields else 0.0

        if keyword_ratio >= 0.35 and missing_ratio <= 0.25 and confidence_score >= 0.5:
            preliminary_status = "Passed"
            summary_notes = (
                f"Document text is legible ({int(confidence_score * 100)}% OCR confidence) and matches "
                f"{len(matched_keywords)}/{len(expected_keywords)} expected checklist indicators."
            )
            if missing_fields:
                summary_notes += f" Optional check: confirm {', '.join(missing_fields)} is clearly visible."
        elif missing_fields and (missing_ratio >= 0.5 or keyword_ratio < 0.2):
            preliminary_status = "Missing Information"
            summary_notes = (
                f"Document text was extracted, but key checklist details appear missing: "
                f"{', '.join(missing_fields)}. Please verify you uploaded the correct document or replace it."
            )
        else:
            preliminary_status = "Needs Review"
            summary_notes = (
                f"Partial match detected ({len(matched_keywords)}/{len(expected_keywords)} keywords). "
                + (
                    f"Potentially missing fields: {', '.join(missing_fields)}. "
                    if missing_fields
                    else ""
                )
                + "Please review the extracted text preview and replace if details are cut off."
            )

    return {
        "matched_keywords": matched_keywords,
        "missing_fields": missing_fields,
        "preliminary_status": preliminary_status,
        "summary_notes": summary_notes,
    }


def run_ocr_for_document(
    db: Session,
    document: Document,
    requirement: Optional[ServiceRequirement] = None,
) -> OCRResult:
    file_path = Path(document.file_path)
    extraction = extract_document_text(file_path, document.mime_type)
    analysis = analyze_extracted_text_against_requirement(
        extracted_text=extraction["extracted_text"],
        is_readable=extraction["is_readable"],
        confidence_score=extraction["confidence_score"],
        quality_issues=extraction["quality_issues"],
        requirement=requirement,
    )

    ocr_record = OCRResult(
        document_id=document.id,
        user_id=document.user_id,
        engine_used=extraction["engine_used"],
        extracted_text=extraction["extracted_text"],
        confidence_score=extraction["confidence_score"],
        is_readable=extraction["is_readable"],
        matched_keywords_json=analysis["matched_keywords"],
        missing_fields_json=analysis["missing_fields"],
        preliminary_status=analysis["preliminary_status"],
        summary_notes=analysis["summary_notes"],
        disclaimer_text=OCR_DISCLAIMER,
    )
    db.add(ocr_record)
    db.flush()
    return ocr_record
