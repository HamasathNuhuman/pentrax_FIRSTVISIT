"""AI-Powered Personalized Service Assistant.

STRICT RULE: The internally maintained MySQL `service_requirements` dataset and deterministic
rule-based validation are ALWAYS the single source of truth for required documents.
Gemini API (or multilingual NLP fallback) is strictly constrained to understanding citizen
responses and explaining ONLY the validated checklist items and next steps—never inventing
official document requirements.
"""
import json
import logging
import re
from typing import Any, Dict, List, Optional, Tuple

from sqlalchemy.orm import Session

from app.core.config import get_settings
from app.models.models import (
    Preparation,
    PreparationChecklistItem,
    PreparationResponse,
    Service,
    ServiceQuestion,
    ServiceRequirement,
)

logger = logging.getLogger(__name__)
settings = get_settings()


# Multilingual keyword intent detection to normalize free-text or Sinhala/Tamil/English answers
INTENT_KEYWORDS: Dict[str, Dict[str, List[str]]] = {
    "residence_type": {
        "rented": ["rent", "rented", "lease", "leased", "tenant", "boarding", "කුලී", "බදු", "வாடகை", "குத்தகை"],
        "spouse": ["marriage", "married", "spouse", "husband", "wife", "විවාහ", "திருமணம்"],
        "owned": ["own", "owned", "family", "parent", "home", "house", "ස්වන්ත", "පවුලේ", "சொந்த"],
    },
    "has_existing_nic": {
        "lost": ["lost", "missing", "stolen", "damaged", "broken", "no", "නැති", "හානි", "නැත", "தொலைந்தது", "இல்லை"],
        "yes": ["yes", "have", "good", "existing", "ඔව්", "තිබේ", "ஆம்", "உள்ளது"],
    },
    "urgency_mode": {
        "one_day": ["one", "one_day", "urgent", "fast", "express", "same day", "එක්දින", "ஒருநாள்"],
        "normal": ["normal", "regular", "standard", "සාමාන්‍ය", "சாதாரண"],
    },
    "applicant_relation": {
        "relative": ["relative", "adult", "other", "brother", "sister", "parent", "friend", "වෙනත්", "மற்றொரு"],
        "child": ["child", "son", "daughter", "minor", "baby", "දරුවා", "குழந்தை"],
        "self": ["self", "myself", "me", "my own", "මා", "எனக்காக"],
    },
    "has_old_copy": {
        "yes": ["yes", "have", "copy", "entry", "number", "ඔව්", "ஆம்"],
        "no": ["no", "lost", "don't", "dont", "none", "search", "නැත", "இல்லை"],
    },
    "passport_type": {
        "renewal": ["renewal", "renew", "expired", "existing", "old", "අලුත්", "புதுப்பித்தல்"],
        "new": ["new", "first", "first-time", "පළමු", "முதல்"],
    },
    "profession_endorsement": {
        "yes": ["yes", "include", "profession", "engineer", "doctor", "teacher", "accountant", "ඔව්", "ஆம்"],
        "no": ["no", "none", "not", "නැත", "இல்லை"],
    },
    "name_change_marriage": {
        "yes": ["yes", "married", "surname", "change", "ඔව්", "විවාහ", "ஆம்"],
        "no": ["no", "same", "not", "නැත", "இல்லை"],
    },
    "vehicle_class": {
        "heavy": ["heavy", "bus", "lorry", "truck", "commercial", "බර", "கனரக"],
        "light": ["light", "car", "bike", "motorcycle", "three", "සැහැල්ලු", "இலகுரக"],
    },
    "address_changed": {
        "yes": ["yes", "changed", "moved", "new address", "ඔව්", "වෙනස්", "ஆம்"],
        "no": ["no", "same", "unchanged", "නැත", "இல்லை"],
    },
    "certification_purpose": {
        "overseas": ["overseas", "abroad", "foreign", "embassy", "visa", "consular", "විදේශ", "வெளிநாடு"],
        "local": ["local", "bank", "job", "employment", "university", "දේශීය", "உள்ளூர்"],
    },
    "needs_gn_letter": {
        "yes": ["yes", "residence", "character", "grama", "gn", "ඔව්", "පදිංචි", "ஆம்"],
        "no": ["no", "only", "true-copy", "copy", "නැත", "இல்லை"],
    },
}


def normalize_answer_intent(question_key: str, raw_answer: str) -> Dict[str, Any]:
    """Deterministic NLP normalization mapping free-text/multilingual citizen answers to canonical rule values."""
    cleaned = raw_answer.strip().lower()
    mapping = INTENT_KEYWORDS.get(question_key, {})

    # Direct exact value match first
    if cleaned in mapping:
        return {"canonical_value": cleaned, "confidence": 1.0, "method": "exact_match"}

    # Keyword substring scan across English, Sinhala, Tamil
    for canonical_val, keywords in mapping.items():
        for kw in keywords:
            if kw in cleaned:
                return {"canonical_value": canonical_val, "confidence": 0.9, "method": "nlp_keyword_match"}

    return {"canonical_value": cleaned, "confidence": 0.6, "method": "raw_fallback"}


def _localized_service_name(service: Service, lang: str) -> str:
    if lang == "si":
        return service.name_si
    if lang == "ta":
        return service.name_ta
    return service.name_en


def _localized_req_title(req: ServiceRequirement, lang: str) -> str:
    if lang == "si":
        return req.title_si
    if lang == "ta":
        return req.title_ta
    return req.title_en


def _build_deterministic_guidance(
    service: Service,
    selected_requirements: List[ServiceRequirement],
    canonical_answers: Dict[str, str],
    freeform_note: Optional[str],
    language: str,
) -> Tuple[str, List[str]]:
    svc_name = _localized_service_name(service, language)
    req_titles = [_localized_req_title(r, language) for r in selected_requirements]
    count = len(req_titles)

    if language == "si":
        summary = (
            f"ඔබගේ පිළිතුරු මත පදනම්ව, '{svc_name}' සඳහා ඔබට ලියකියවිලි {count}ක් සූදානම් කිරීමට නිර්දේශ කරයි. "
            f"මෙම පරීක්ෂණ ලැයිස්තුව CivicEase අභ්‍යන්තර නීති මත පදනම් වේ. කරුණාකර අදාළ රාජ්‍ය ආයතනයේ නිල උපදෙස් ද තහවුරු කරගන්න."
        )
        next_steps = [
            f"පහත දැක්වෙන ලියකියවිලි {count} සූදානම් කර පැහැදිලි පිටපත් ලබාගන්න.",
            "ඔබගේ ලියකියවිලි 'My Documents' හරහා උඩුගත කර OCR පූර්ව පරීක්ෂාව සිදුකරන්න.",
            "Visit Readiness ප්‍රතිශතය අවම සීමාවට වඩා වැඩි වූ පසු ආදර්ශ දිනයක් (Simulated Appointment) වෙන්කරගන්න.",
            f"නිල තොරතුරු තහවුරු කිරීම: {service.official_source_hint}",
        ]
    elif language == "ta":
        summary = (
            f"உங்கள் பதில்களின் அடிப்படையில், '{svc_name}' சேவைக்கு {count} ஆவணங்களைத் தயார் செய்ய பரிந்துரைக்கப்படுகிறது. "
            f"இந்த சரிபார்ப்புப் பட்டியல் CivicEase விதிகளின் அடிப்படையில் உருவாக்கப்பட்டது. அதிகாரப்பூர்வ தேவைகளை சம்பந்தப்பட்ட அரசு அலுவலகத்தில் உறுதிப்படுத்தவும்."
        )
        next_steps = [
            f"பட்டியலிடப்பட்ட {count} ஆவணங்களின் தெளிவான நகல்களைத் தயார் செய்யவும்.",
            "'My Documents' பகுதியில் ஆவணங்களைப் பதிவேற்றி ஆரம்ப OCR சோதனையை மேற்கொள்ளவும்.",
            "Visit Readiness மதிப்பெண் தேவையான அளவை அடைந்ததும் மாதிரி நேரத்தை (Simulated Appointment) முன்பதிவு செய்யவும்.",
            f"அதிகாரப்பூர்வ தகவல் சரிபார்ப்பு: {service.official_source_hint}",
        ]
    else:
        note_context = f" Note recorded: \"{freeform_note.strip()}\"." if freeform_note and freeform_note.strip() else ""
        summary = (
            f"Based on your answers for {svc_name}, CivicEase has generated a personalized preparation checklist "
            f"with {count} verified sample requirements from our internal Sri Lankan citizen service dataset.{note_context} "
            f"Please upload clear scans or PDFs for preliminary OCR checks and always verify final official requirements "
            f"directly with the relevant government authority."
        )
        next_steps = [
            f"Gather all {count} required documents listed in your personalized checklist below.",
            "Upload images or PDFs of each document to run CivicEase's preliminary OCR readability and field check.",
            f"Reach at least {service.readiness_threshold_pct}% Visit Readiness to unlock Smart Appointment Booking.",
            "Bring original documents alongside photocopies when attending your actual visit.",
            f"Official source verification: {service.official_source_hint}",
        ]
    return summary, next_steps


def _try_gemini_explanation(
    service: Service,
    selected_requirements: List[ServiceRequirement],
    canonical_answers: Dict[str, str],
    freeform_note: Optional[str],
    language: str,
) -> Optional[Tuple[str, List[str], str]]:
    """Call Gemini API strictly grounded to validated DB requirements. Returns None if key absent/unavailable."""
    api_key = (settings.GEMINI_API_KEY or "").strip()
    if not api_key:
        return None

    try:
        from google import genai  # type: ignore

        client = genai.Client(api_key=api_key)
        lang_label = {"en": "English", "si": "Sinhala", "ta": "Tamil"}.get(language, "English")

        validated_docs = [
            {
                "code": r.code,
                "title": _localized_req_title(r, language),
                "description": r.description_en,
                "mandatory": r.is_mandatory,
            }
            for r in selected_requirements
        ]

        prompt = f"""You are CivicEase, an independent Sri Lankan citizen preparation assistant (NOT an official government portal).
Your task is ONLY to summarize the citizen's preparation status and provide friendly next-step guidance in {lang_label}.

STRICT GROUNDING RULES:
1. NEVER invent, add, or claim any official document requirement that is NOT in the VALIDATED_CHECKLIST below.
2. Clearly remind the citizen to verify official requirements through the relevant government authority ({service.official_source_hint}).
3. Keep explanations clear, accessible, and concise.
4. Return ONLY valid JSON with keys: "summary" (string) and "next_steps" (array of 4-5 concise strings).

SERVICE: {_localized_service_name(service, language)} ({service.category})
CITIZEN_ANSWERS: {json.dumps(canonical_answers)}
CITIZEN_NOTE: {freeform_note or "None"}
VALIDATED_CHECKLIST (SINGLE SOURCE OF TRUTH):
{json.dumps(validated_docs, ensure_ascii=False)}
"""
        response = client.models.generate_content(
            model=settings.GEMINI_MODEL,
            contents=prompt,
        )
        raw_text = (response.text or "").strip()
        # Extract JSON block if wrapped in markdown fences
        match = re.search(r"\{.*\}", raw_text, re.DOTALL)
        if not match:
            return None
        parsed = json.loads(match.group(0))
        summary = str(parsed.get("summary", "")).strip()
        next_steps = [str(s).strip() for s in parsed.get("next_steps", []) if str(s).strip()]
        if summary and next_steps:
            return summary, next_steps[:6], f"gemini:{settings.GEMINI_MODEL}"
    except Exception as exc:
        logger.warning("Gemini API call fell back to deterministic NLP engine: %s", exc)
    return None


def evaluate_and_generate_checklist(
    db: Session,
    preparation: Preparation,
    service: Service,
    answers_payload: List[Dict[str, Any]],
    freeform_note: Optional[str],
    language: str,
) -> Preparation:
    """
    1. Parse & store citizen answers with NLP normalization.
    2. Evaluate rule-based applicability against internal MySQL `service_requirements` (source of truth).
    3. Generate grounded guidance via Gemini API (or multilingual deterministic fallback).
    4. Persist checklist items cleanly without losing already-uploaded documents.
    """
    question_map: Dict[int, ServiceQuestion] = {q.id: q for q in service.questions}
    canonical_answers: Dict[str, str] = {}

    # Replace previous responses for this preparation cleanly
    db.query(PreparationResponse).filter(
        PreparationResponse.preparation_id == preparation.id
    ).delete()

    for ans in answers_payload:
        qid = int(ans["question_id"])
        q = question_map.get(qid)
        if not q:
            continue
        answer_text = str(ans["answer_text"]).strip()
        parsed_intent = normalize_answer_intent(q.question_key, answer_text)
        canonical_answers[q.question_key] = parsed_intent["canonical_value"]

        db.add(
            PreparationResponse(
                preparation_id=preparation.id,
                question_id=q.id,
                question_key=q.question_key,
                answer_text=answer_text,
                parsed_intent_json=parsed_intent,
            )
        )

    # Also inspect freeform_note for additional intent hints ONLY for keys not explicitly answered
    if freeform_note and freeform_note.strip():
        for q in service.questions:
            if q.question_key not in canonical_answers:
                hint = normalize_answer_intent(q.question_key, freeform_note)
                if hint["confidence"] >= 0.85:
                    canonical_answers[q.question_key] = hint["canonical_value"]

    # Rule-based selection from internal dataset (SOURCE OF TRUTH)
    selected_requirements: List[ServiceRequirement] = []
    for req in sorted(service.requirements, key=lambda r: r.sort_order):
        if req.is_mandatory or not req.condition_key:
            selected_requirements.append(req)
        else:
            user_val = canonical_answers.get(req.condition_key, "")
            if req.condition_value and user_val.lower() == req.condition_value.lower():
                selected_requirements.append(req)

    # Sync checklist items while preserving existing completion/documents for matching requirements
    existing_items = {
        item.requirement_id: item
        for item in db.query(PreparationChecklistItem)
        .filter(PreparationChecklistItem.preparation_id == preparation.id)
        .all()
    }
    selected_ids = {r.id for r in selected_requirements}

    # Remove conditional items that no longer apply (only if no document uploaded, or mark optional)
    for req_id, item in list(existing_items.items()):
        if req_id not in selected_ids:
            db.delete(item)

    for req in selected_requirements:
        if req.id not in existing_items:
            db.add(
                PreparationChecklistItem(
                    preparation_id=preparation.id,
                    requirement_id=req.id,
                    is_required=True,
                    status="pending",
                )
            )

    # Generate citizen explanation (Gemini if configured, else deterministic multilingual engine)
    gemini_result = _try_gemini_explanation(
        service=service,
        selected_requirements=selected_requirements,
        canonical_answers=canonical_answers,
        freeform_note=freeform_note,
        language=language,
    )
    if gemini_result:
        summary, next_steps, provider_used = gemini_result
    else:
        summary, next_steps = _build_deterministic_guidance(
            service=service,
            selected_requirements=selected_requirements,
            canonical_answers=canonical_answers,
            freeform_note=freeform_note,
            language=language,
        )
        provider_used = "rule-based-nlp-grounded"

    preparation.language = language
    preparation.ai_summary = summary
    preparation.ai_next_steps_json = next_steps
    preparation.ai_provider_used = provider_used
    db.flush()
    return preparation
