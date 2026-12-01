from datetime import date, datetime, time
from typing import Any, Dict, List, Optional
from pydantic import BaseModel, ConfigDict, EmailStr, Field


# ---------- Auth & Profile ----------
class RegisterRequest(BaseModel):
    full_name: str = Field(..., min_length=2, max_length=150)
    email: EmailStr
    password: str = Field(..., min_length=8, max_length=128)
    phone: Optional[str] = Field(default=None, max_length=30)
    district: Optional[str] = Field(default="Colombo", max_length=80)
    preferred_language: str = Field(default="en", pattern="^(en|si|ta)$")


class LoginRequest(BaseModel):
    email: EmailStr
    password: str


class VerifyEmailRequest(BaseModel):
    token: str = Field(..., min_length=6)


class ForgotPasswordRequest(BaseModel):
    email: EmailStr


class ResetPasswordRequest(BaseModel):
    token: str = Field(..., min_length=6)
    new_password: str = Field(..., min_length=8, max_length=128)


class ProfileUpdateRequest(BaseModel):
    full_name: Optional[str] = Field(default=None, min_length=2, max_length=150)
    phone: Optional[str] = Field(default=None, max_length=30)
    district: Optional[str] = Field(default=None, max_length=80)
    preferred_language: Optional[str] = Field(default=None, pattern="^(en|si|ta)$")
    browser_notifications_enabled: Optional[bool] = None


class ChangePasswordRequest(BaseModel):
    current_password: str
    new_password: str = Field(..., min_length=8, max_length=128)


class AccountDeletionRequest(BaseModel):
    confirm_email: EmailStr
    reason: Optional[str] = Field(default=None, max_length=300)
    delete_immediately: bool = False


class UserResponse(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    full_name: str
    email: str
    phone: Optional[str] = None
    district: Optional[str] = None
    preferred_language: str
    email_verified: bool
    browser_notifications_enabled: bool
    deletion_requested: bool
    deletion_requested_at: Optional[datetime] = None
    created_at: datetime


class AuthResponse(BaseModel):
    access_token: str
    token_type: str = "bearer"
    user: UserResponse
    dev_verification_token: Optional[str] = None
    message: str


# ---------- Services ----------
class ServiceRequirementOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    code: str
    title_en: str
    title_si: str
    title_ta: str
    description_en: str
    description_si: str
    description_ta: str
    is_mandatory: bool
    condition_key: Optional[str] = None
    condition_value: Optional[str] = None
    expected_keywords_json: List[str] = []
    required_fields_json: List[str] = []
    sort_order: int


class ServiceQuestionOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    question_key: str
    question_en: str
    question_si: str
    question_ta: str
    input_type: str
    options_json: List[Dict[str, Any]] = []
    help_text_en: Optional[str] = None
    sort_order: int


class ServiceOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    slug: str
    code: str
    name_en: str
    name_si: str
    name_ta: str
    category: str
    description_en: str
    description_si: str
    description_ta: str
    preparation_steps_json: List[str] = []
    estimated_duration_mins: int
    official_source_hint: str
    readiness_threshold_pct: int
    icon_name: str
    requirements: List[ServiceRequirementOut] = []
    questions: List[ServiceQuestionOut] = []


# ---------- AI Assistant & Preparations ----------
class StartPreparationRequest(BaseModel):
    service_id: int
    language: str = Field(default="en", pattern="^(en|si|ta)$")


class AssistantAnswerItem(BaseModel):
    question_id: int
    answer_text: str = Field(..., min_length=1, max_length=1000)


class SubmitAssistantAnswersRequest(BaseModel):
    answers: List[AssistantAnswerItem]
    freeform_note: Optional[str] = Field(default=None, max_length=1000)
    language: str = Field(default="en", pattern="^(en|si|ta)$")


class ChecklistStatusUpdateRequest(BaseModel):
    status: str = Field(..., pattern="^(pending|in_progress|completed|needs_review)$")
    notes: Optional[str] = Field(default=None, max_length=500)


class OCRResultOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    document_id: int
    engine_used: str
    extracted_text: Optional[str] = None
    confidence_score: float
    is_readable: bool
    matched_keywords_json: List[str] = []
    missing_fields_json: List[str] = []
    preliminary_status: str
    summary_notes: str
    disclaimer_text: str
    processed_at: datetime


class DocumentOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    preparation_id: Optional[int] = None
    requirement_id: Optional[int] = None
    requirement_title: Optional[str] = None
    original_filename: str
    mime_type: str
    file_size_bytes: int
    version: int
    uploaded_at: datetime
    updated_at: datetime
    latest_ocr: Optional[OCRResultOut] = None


class ChecklistItemOut(BaseModel):
    id: int
    requirement_id: int
    code: str
    title_en: str
    title_si: str
    title_ta: str
    description_en: str
    is_required: bool
    status: str
    notes: Optional[str] = None
    document_id: Optional[int] = None
    document_filename: Optional[str] = None
    ocr_status: Optional[str] = None
    updated_at: datetime


class ReadinessOut(BaseModel):
    preparation_id: int
    service_id: int
    service_name: str
    readiness_percentage: float
    threshold_percentage: int
    total_required: int
    completed_required: int
    booking_eligible: bool
    completed_items: List[Dict[str, Any]]
    missing_items: List[Dict[str, Any]]
    recommendations: List[str]
    calculated_at: datetime


class PreparationOut(BaseModel):
    id: int
    service_id: int
    service_name_en: str
    service_name_si: str
    service_name_ta: str
    service_slug: str
    language: str
    status: str
    ai_summary: Optional[str] = None
    ai_next_steps: List[str] = []
    ai_provider_used: Optional[str] = None
    responses: List[Dict[str, Any]] = []
    checklist_items: List[ChecklistItemOut] = []
    readiness: Optional[ReadinessOut] = None
    created_at: datetime
    updated_at: datetime


# ---------- Service Centres & Appointments ----------
class ServiceCentreOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    code: str
    name: str
    district: str
    province: str
    address: str
    phone_simulated: str
    operating_hours: str
    active_counters: int
    supported_service_slugs_json: List[str] = []
    is_simulated: bool


class AppointmentSlotOut(BaseModel):
    id: int
    centre_id: int
    service_id: int
    slot_date: date
    start_time: str
    end_time: str
    capacity: int
    booked_count: int
    remaining_capacity: int
    is_available: bool


class BookAppointmentRequest(BaseModel):
    service_id: int
    centre_id: int
    slot_id: int
    preparation_id: Optional[int] = None
    notes: Optional[str] = Field(default=None, max_length=500)


class RescheduleAppointmentRequest(BaseModel):
    new_slot_id: int
    new_centre_id: Optional[int] = None
    notes: Optional[str] = Field(default=None, max_length=500)


class AppointmentOut(BaseModel):
    id: int
    reference_number: str
    preparation_id: Optional[int] = None
    service_id: int
    service_name: str
    service_code: str
    centre_id: int
    centre_name: str
    centre_district: str
    slot_id: int
    scheduled_date: date
    scheduled_start_time: str
    scheduled_end_time: str
    status: str
    readiness_pct_at_booking: float
    notes: Optional[str] = None
    has_active_token: bool = False
    active_token_id: Optional[int] = None
    created_at: datetime


# ---------- Digital Queue & ML Prediction ----------
class CheckInRequest(BaseModel):
    appointment_id: int


class QueueTokenOut(BaseModel):
    id: int
    token_number: str
    appointment_id: int
    appointment_reference: str
    service_id: int
    service_name: str
    service_category: str
    centre_id: int
    centre_name: str
    queue_position_initial: int
    current_serving_number: int
    token_sequence_number: int
    people_ahead: int
    queue_progress_pct: float
    active_counters: int
    simulated_avg_service_mins: float
    simulated_wait_mins: float
    ml_predicted_wait_mins: float
    ml_model_version: str
    ml_model_mae: float
    ml_model_rmse: float
    status: str
    checked_in_at: datetime
    last_updated_at: datetime
    served_at: Optional[datetime] = None
    simulation_note: str
    ml_prediction_note: str


class MLPredictRequest(BaseModel):
    service_category: str = Field(..., min_length=2, max_length=80)
    time_of_day_hour: int = Field(..., ge=8, le=17)
    day_of_week: int = Field(..., ge=0, le=6)
    people_waiting: int = Field(..., ge=0, le=200)
    active_counters: int = Field(..., ge=1, le=15)
    avg_service_duration_mins: float = Field(..., ge=3.0, le=60.0)
    queue_token_id: Optional[int] = None


class MLPredictResponse(BaseModel):
    predicted_wait_mins: float
    model_version: str
    model_mae: float
    model_rmse: float
    training_samples: int
    features_used: Dict[str, Any]
    distinction_note: str


class MLModelMetricsOut(BaseModel):
    model_name: str
    model_version: str
    training_samples: int
    test_samples: int
    mae: float
    rmse: float
    r2_score: float
    feature_importances: Dict[str, float]
    trained_at: str
    supported_categories: List[str]


# ---------- Notifications ----------
class NotificationOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    appointment_id: Optional[int] = None
    queue_token_id: Optional[int] = None
    preparation_id: Optional[int] = None
    category: str
    title: str
    message: str
    scheduled_for: datetime
    delivered_at: Optional[datetime] = None
    is_read: bool
    is_cancelled: bool
    browser_pushed: bool
    created_at: datetime


# ---------- Dashboard ----------
class DashboardOut(BaseModel):
    user: UserResponse
    total_services_available: int
    ongoing_preparations_count: int
    average_readiness_pct: float
    uploaded_documents_count: int
    upcoming_appointments: List[AppointmentOut]
    ongoing_preparations: List[PreparationOut]
    active_queue_token: Optional[QueueTokenOut] = None
    recent_notifications: List[NotificationOut]
    unread_notifications_count: int
    platform_disclaimer: str
