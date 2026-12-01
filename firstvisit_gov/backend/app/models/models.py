from datetime import datetime, date, time
from typing import Any, List, Optional

from sqlalchemy import (
    BigInteger,
    Boolean,
    Date,
    DateTime,
    Float,
    ForeignKey,
    Integer,
    JSON,
    String,
    Text,
    Time,
    UniqueConstraint,
    func,
)
from sqlalchemy.dialects.mysql import BIGINT, LONGTEXT
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.core.database import Base

UnsignedBigInt = BIGINT(unsigned=True)


class User(Base):
    __tablename__ = "users"

    id: Mapped[int] = mapped_column(UnsignedBigInt, primary_key=True, autoincrement=True)
    full_name: Mapped[str] = mapped_column(String(150), nullable=False)
    email: Mapped[str] = mapped_column(String(255), nullable=False, unique=True, index=True)
    password_hash: Mapped[str] = mapped_column(String(255), nullable=False)
    phone: Mapped[Optional[str]] = mapped_column(String(30), nullable=True)
    district: Mapped[Optional[str]] = mapped_column(String(80), nullable=True)
    preferred_language: Mapped[str] = mapped_column(String(8), nullable=False, default="en")
    email_verified: Mapped[bool] = mapped_column(Boolean, nullable=False, default=False)
    verification_token: Mapped[Optional[str]] = mapped_column(String(128), nullable=True, index=True)
    verification_expires_at: Mapped[Optional[datetime]] = mapped_column(DateTime, nullable=True)
    reset_token: Mapped[Optional[str]] = mapped_column(String(128), nullable=True, index=True)
    reset_expires_at: Mapped[Optional[datetime]] = mapped_column(DateTime, nullable=True)
    browser_notifications_enabled: Mapped[bool] = mapped_column(Boolean, nullable=False, default=True)
    deletion_requested: Mapped[bool] = mapped_column(Boolean, nullable=False, default=False)
    deletion_requested_at: Mapped[Optional[datetime]] = mapped_column(DateTime, nullable=True)
    created_at: Mapped[datetime] = mapped_column(DateTime, nullable=False, server_default=func.now())
    updated_at: Mapped[datetime] = mapped_column(
        DateTime, nullable=False, server_default=func.now(), onupdate=func.now()
    )

    preparations: Mapped[List["Preparation"]] = relationship(back_populates="user", cascade="all, delete-orphan")
    documents: Mapped[List["Document"]] = relationship(back_populates="user", cascade="all, delete-orphan")
    appointments: Mapped[List["Appointment"]] = relationship(back_populates="user", cascade="all, delete-orphan")
    queue_tokens: Mapped[List["QueueToken"]] = relationship(back_populates="user", cascade="all, delete-orphan")
    notifications: Mapped[List["Notification"]] = relationship(back_populates="user", cascade="all, delete-orphan")


class Service(Base):
    __tablename__ = "services"

    id: Mapped[int] = mapped_column(UnsignedBigInt, primary_key=True, autoincrement=True)
    slug: Mapped[str] = mapped_column(String(100), nullable=False, unique=True)
    code: Mapped[str] = mapped_column(String(20), nullable=False, unique=True)
    name_en: Mapped[str] = mapped_column(String(200), nullable=False)
    name_si: Mapped[str] = mapped_column(String(200), nullable=False)
    name_ta: Mapped[str] = mapped_column(String(200), nullable=False)
    category: Mapped[str] = mapped_column(String(80), nullable=False, index=True)
    description_en: Mapped[str] = mapped_column(Text, nullable=False)
    description_si: Mapped[str] = mapped_column(Text, nullable=False)
    description_ta: Mapped[str] = mapped_column(Text, nullable=False)
    preparation_steps_json: Mapped[Any] = mapped_column(JSON, nullable=False)
    estimated_duration_mins: Mapped[int] = mapped_column(Integer, nullable=False, default=15)
    official_source_hint: Mapped[str] = mapped_column(String(255), nullable=False)
    readiness_threshold_pct: Mapped[int] = mapped_column(Integer, nullable=False, default=70)
    icon_name: Mapped[str] = mapped_column(String(60), nullable=False, default="description")
    is_active: Mapped[bool] = mapped_column(Boolean, nullable=False, default=True)
    created_at: Mapped[datetime] = mapped_column(DateTime, nullable=False, server_default=func.now())

    requirements: Mapped[List["ServiceRequirement"]] = relationship(
        back_populates="service", cascade="all, delete-orphan", order_by="ServiceRequirement.sort_order"
    )
    questions: Mapped[List["ServiceQuestion"]] = relationship(
        back_populates="service", cascade="all, delete-orphan", order_by="ServiceQuestion.sort_order"
    )


class ServiceRequirement(Base):
    __tablename__ = "service_requirements"
    __table_args__ = (UniqueConstraint("service_id", "code", name="uq_service_req_code"),)

    id: Mapped[int] = mapped_column(UnsignedBigInt, primary_key=True, autoincrement=True)
    service_id: Mapped[int] = mapped_column(UnsignedBigInt, ForeignKey("services.id", ondelete="CASCADE"), nullable=False, index=True)
    code: Mapped[str] = mapped_column(String(64), nullable=False)
    title_en: Mapped[str] = mapped_column(String(200), nullable=False)
    title_si: Mapped[str] = mapped_column(String(200), nullable=False)
    title_ta: Mapped[str] = mapped_column(String(200), nullable=False)
    description_en: Mapped[str] = mapped_column(Text, nullable=False)
    description_si: Mapped[str] = mapped_column(Text, nullable=False)
    description_ta: Mapped[str] = mapped_column(Text, nullable=False)
    is_mandatory: Mapped[bool] = mapped_column(Boolean, nullable=False, default=True)
    condition_key: Mapped[Optional[str]] = mapped_column(String(80), nullable=True)
    condition_value: Mapped[Optional[str]] = mapped_column(String(120), nullable=True)
    expected_keywords_json: Mapped[Any] = mapped_column(JSON, nullable=False)
    required_fields_json: Mapped[Any] = mapped_column(JSON, nullable=False)
    sort_order: Mapped[int] = mapped_column(Integer, nullable=False, default=1)

    service: Mapped["Service"] = relationship(back_populates="requirements")


class ServiceQuestion(Base):
    __tablename__ = "service_questions"
    __table_args__ = (UniqueConstraint("service_id", "question_key", name="uq_service_question_key"),)

    id: Mapped[int] = mapped_column(UnsignedBigInt, primary_key=True, autoincrement=True)
    service_id: Mapped[int] = mapped_column(UnsignedBigInt, ForeignKey("services.id", ondelete="CASCADE"), nullable=False, index=True)
    question_key: Mapped[str] = mapped_column(String(80), nullable=False)
    question_en: Mapped[str] = mapped_column(Text, nullable=False)
    question_si: Mapped[str] = mapped_column(Text, nullable=False)
    question_ta: Mapped[str] = mapped_column(Text, nullable=False)
    input_type: Mapped[str] = mapped_column(String(30), nullable=False, default="single_choice")
    options_json: Mapped[Any] = mapped_column(JSON, nullable=False)
    help_text_en: Mapped[Optional[str]] = mapped_column(String(255), nullable=True)
    sort_order: Mapped[int] = mapped_column(Integer, nullable=False, default=1)

    service: Mapped["Service"] = relationship(back_populates="questions")


class Preparation(Base):
    __tablename__ = "preparations"

    id: Mapped[int] = mapped_column(UnsignedBigInt, primary_key=True, autoincrement=True)
    user_id: Mapped[int] = mapped_column(UnsignedBigInt, ForeignKey("users.id", ondelete="CASCADE"), nullable=False, index=True)
    service_id: Mapped[int] = mapped_column(UnsignedBigInt, ForeignKey("services.id", ondelete="CASCADE"), nullable=False, index=True)
    language: Mapped[str] = mapped_column(String(8), nullable=False, default="en")
    status: Mapped[str] = mapped_column(String(32), nullable=False, default="in_progress")
    ai_summary: Mapped[Optional[str]] = mapped_column(Text, nullable=True)
    ai_next_steps_json: Mapped[Optional[Any]] = mapped_column(JSON, nullable=True)
    ai_provider_used: Mapped[Optional[str]] = mapped_column(String(60), nullable=True)
    created_at: Mapped[datetime] = mapped_column(DateTime, nullable=False, server_default=func.now())
    updated_at: Mapped[datetime] = mapped_column(
        DateTime, nullable=False, server_default=func.now(), onupdate=func.now()
    )

    user: Mapped["User"] = relationship(back_populates="preparations")
    service: Mapped["Service"] = relationship()
    responses: Mapped[List["PreparationResponse"]] = relationship(back_populates="preparation", cascade="all, delete-orphan")
    checklist_items: Mapped[List["PreparationChecklistItem"]] = relationship(
        back_populates="preparation", cascade="all, delete-orphan"
    )
    readiness_records: Mapped[List["ReadinessRecord"]] = relationship(
        back_populates="preparation", cascade="all, delete-orphan"
    )


class PreparationResponse(Base):
    __tablename__ = "preparation_responses"

    id: Mapped[int] = mapped_column(UnsignedBigInt, primary_key=True, autoincrement=True)
    preparation_id: Mapped[int] = mapped_column(UnsignedBigInt, ForeignKey("preparations.id", ondelete="CASCADE"), nullable=False, index=True)
    question_id: Mapped[int] = mapped_column(UnsignedBigInt, ForeignKey("service_questions.id", ondelete="CASCADE"), nullable=False)
    question_key: Mapped[str] = mapped_column(String(80), nullable=False)
    answer_text: Mapped[str] = mapped_column(Text, nullable=False)
    parsed_intent_json: Mapped[Optional[Any]] = mapped_column(JSON, nullable=True)
    created_at: Mapped[datetime] = mapped_column(DateTime, nullable=False, server_default=func.now())

    preparation: Mapped["Preparation"] = relationship(back_populates="responses")
    question: Mapped["ServiceQuestion"] = relationship()


class Document(Base):
    __tablename__ = "documents"

    id: Mapped[int] = mapped_column(UnsignedBigInt, primary_key=True, autoincrement=True)
    user_id: Mapped[int] = mapped_column(UnsignedBigInt, ForeignKey("users.id", ondelete="CASCADE"), nullable=False, index=True)
    preparation_id: Mapped[Optional[int]] = mapped_column(
        UnsignedBigInt, ForeignKey("preparations.id", ondelete="SET NULL"), nullable=True, index=True
    )
    requirement_id: Mapped[Optional[int]] = mapped_column(
        UnsignedBigInt, ForeignKey("service_requirements.id", ondelete="SET NULL"), nullable=True
    )
    original_filename: Mapped[str] = mapped_column(String(255), nullable=False)
    stored_filename: Mapped[str] = mapped_column(String(255), nullable=False, unique=True)
    file_path: Mapped[str] = mapped_column(String(500), nullable=False)
    mime_type: Mapped[str] = mapped_column(String(100), nullable=False)
    file_size_bytes: Mapped[int] = mapped_column(BigInteger, nullable=False)
    sha256_hash: Mapped[str] = mapped_column(String(64), nullable=False)
    version: Mapped[int] = mapped_column(Integer, nullable=False, default=1)
    is_deleted: Mapped[bool] = mapped_column(Boolean, nullable=False, default=False)
    uploaded_at: Mapped[datetime] = mapped_column(DateTime, nullable=False, server_default=func.now())
    updated_at: Mapped[datetime] = mapped_column(
        DateTime, nullable=False, server_default=func.now(), onupdate=func.now()
    )

    user: Mapped["User"] = relationship(back_populates="documents")
    requirement: Mapped[Optional["ServiceRequirement"]] = relationship()
    ocr_results: Mapped[List["OCRResult"]] = relationship(
        back_populates="document", cascade="all, delete-orphan", order_by="OCRResult.processed_at.desc()"
    )


class PreparationChecklistItem(Base):
    __tablename__ = "preparation_checklist_items"
    __table_args__ = (UniqueConstraint("preparation_id", "requirement_id", name="uq_prep_req"),)

    id: Mapped[int] = mapped_column(UnsignedBigInt, primary_key=True, autoincrement=True)
    preparation_id: Mapped[int] = mapped_column(UnsignedBigInt, ForeignKey("preparations.id", ondelete="CASCADE"), nullable=False, index=True)
    requirement_id: Mapped[int] = mapped_column(UnsignedBigInt, ForeignKey("service_requirements.id", ondelete="CASCADE"), nullable=False)
    is_required: Mapped[bool] = mapped_column(Boolean, nullable=False, default=True)
    status: Mapped[str] = mapped_column(String(32), nullable=False, default="pending")
    notes: Mapped[Optional[str]] = mapped_column(Text, nullable=True)
    document_id: Mapped[Optional[int]] = mapped_column(
        UnsignedBigInt, ForeignKey("documents.id", ondelete="SET NULL"), nullable=True
    )
    updated_at: Mapped[datetime] = mapped_column(
        DateTime, nullable=False, server_default=func.now(), onupdate=func.now()
    )

    preparation: Mapped["Preparation"] = relationship(back_populates="checklist_items")
    requirement: Mapped["ServiceRequirement"] = relationship()
    document: Mapped[Optional["Document"]] = relationship()


class OCRResult(Base):
    __tablename__ = "ocr_results"

    id: Mapped[int] = mapped_column(UnsignedBigInt, primary_key=True, autoincrement=True)
    document_id: Mapped[int] = mapped_column(UnsignedBigInt, ForeignKey("documents.id", ondelete="CASCADE"), nullable=False, index=True)
    user_id: Mapped[int] = mapped_column(UnsignedBigInt, ForeignKey("users.id", ondelete="CASCADE"), nullable=False, index=True)
    engine_used: Mapped[str] = mapped_column(String(80), nullable=False)
    extracted_text: Mapped[Optional[str]] = mapped_column(LONGTEXT, nullable=True)
    confidence_score: Mapped[float] = mapped_column(Float, nullable=False, default=0.0)
    is_readable: Mapped[bool] = mapped_column(Boolean, nullable=False, default=False)
    matched_keywords_json: Mapped[Any] = mapped_column(JSON, nullable=False)
    missing_fields_json: Mapped[Any] = mapped_column(JSON, nullable=False)
    preliminary_status: Mapped[str] = mapped_column(String(40), nullable=False, default="Needs Review")
    summary_notes: Mapped[str] = mapped_column(Text, nullable=False)
    disclaimer_text: Mapped[str] = mapped_column(String(500), nullable=False)
    processed_at: Mapped[datetime] = mapped_column(DateTime, nullable=False, server_default=func.now())

    document: Mapped["Document"] = relationship(back_populates="ocr_results")


class ReadinessRecord(Base):
    __tablename__ = "readiness_records"

    id: Mapped[int] = mapped_column(UnsignedBigInt, primary_key=True, autoincrement=True)
    user_id: Mapped[int] = mapped_column(UnsignedBigInt, ForeignKey("users.id", ondelete="CASCADE"), nullable=False, index=True)
    preparation_id: Mapped[int] = mapped_column(UnsignedBigInt, ForeignKey("preparations.id", ondelete="CASCADE"), nullable=False, index=True)
    readiness_percentage: Mapped[float] = mapped_column(Float, nullable=False, default=0.0)
    total_required: Mapped[int] = mapped_column(Integer, nullable=False, default=0)
    completed_required: Mapped[int] = mapped_column(Integer, nullable=False, default=0)
    missing_items_json: Mapped[Any] = mapped_column(JSON, nullable=False)
    completed_items_json: Mapped[Any] = mapped_column(JSON, nullable=False)
    recommendations_json: Mapped[Any] = mapped_column(JSON, nullable=False)
    booking_eligible: Mapped[bool] = mapped_column(Boolean, nullable=False, default=False)
    calculated_at: Mapped[datetime] = mapped_column(DateTime, nullable=False, server_default=func.now())

    preparation: Mapped["Preparation"] = relationship(back_populates="readiness_records")


class ServiceCentre(Base):
    __tablename__ = "service_centres"

    id: Mapped[int] = mapped_column(UnsignedBigInt, primary_key=True, autoincrement=True)
    code: Mapped[str] = mapped_column(String(32), nullable=False, unique=True)
    name: Mapped[str] = mapped_column(String(200), nullable=False)
    district: Mapped[str] = mapped_column(String(80), nullable=False, index=True)
    province: Mapped[str] = mapped_column(String(80), nullable=False)
    address: Mapped[str] = mapped_column(String(255), nullable=False)
    phone_simulated: Mapped[str] = mapped_column(String(40), nullable=False)
    operating_hours: Mapped[str] = mapped_column(String(100), nullable=False)
    active_counters: Mapped[int] = mapped_column(Integer, nullable=False, default=4)
    supported_service_slugs_json: Mapped[Any] = mapped_column(JSON, nullable=False)
    is_simulated: Mapped[bool] = mapped_column(Boolean, nullable=False, default=True)
    created_at: Mapped[datetime] = mapped_column(DateTime, nullable=False, server_default=func.now())


class AppointmentSlot(Base):
    __tablename__ = "appointment_slots"
    __table_args__ = (UniqueConstraint("centre_id", "service_id", "slot_date", "start_time", name="uq_centre_service_slot"),)

    id: Mapped[int] = mapped_column(UnsignedBigInt, primary_key=True, autoincrement=True)
    centre_id: Mapped[int] = mapped_column(UnsignedBigInt, ForeignKey("service_centres.id", ondelete="CASCADE"), nullable=False)
    service_id: Mapped[int] = mapped_column(UnsignedBigInt, ForeignKey("services.id", ondelete="CASCADE"), nullable=False)
    slot_date: Mapped[date] = mapped_column(Date, nullable=False)
    start_time: Mapped[time] = mapped_column(Time, nullable=False)
    end_time: Mapped[time] = mapped_column(Time, nullable=False)
    capacity: Mapped[int] = mapped_column(Integer, nullable=False, default=5)
    booked_count: Mapped[int] = mapped_column(Integer, nullable=False, default=0)
    is_available: Mapped[bool] = mapped_column(Boolean, nullable=False, default=True)

    centre: Mapped["ServiceCentre"] = relationship()
    service: Mapped["Service"] = relationship()


class Appointment(Base):
    __tablename__ = "appointments"

    id: Mapped[int] = mapped_column(UnsignedBigInt, primary_key=True, autoincrement=True)
    reference_number: Mapped[str] = mapped_column(String(40), nullable=False, unique=True)
    user_id: Mapped[int] = mapped_column(UnsignedBigInt, ForeignKey("users.id", ondelete="CASCADE"), nullable=False, index=True)
    preparation_id: Mapped[Optional[int]] = mapped_column(
        UnsignedBigInt, ForeignKey("preparations.id", ondelete="SET NULL"), nullable=True
    )
    service_id: Mapped[int] = mapped_column(UnsignedBigInt, ForeignKey("services.id", ondelete="CASCADE"), nullable=False)
    centre_id: Mapped[int] = mapped_column(UnsignedBigInt, ForeignKey("service_centres.id", ondelete="CASCADE"), nullable=False)
    slot_id: Mapped[int] = mapped_column(UnsignedBigInt, ForeignKey("appointment_slots.id", ondelete="RESTRICT"), nullable=False)
    scheduled_date: Mapped[date] = mapped_column(Date, nullable=False, index=True)
    scheduled_start_time: Mapped[time] = mapped_column(Time, nullable=False)
    scheduled_end_time: Mapped[time] = mapped_column(Time, nullable=False)
    status: Mapped[str] = mapped_column(String(32), nullable=False, default="booked", index=True)
    readiness_pct_at_booking: Mapped[float] = mapped_column(Float, nullable=False, default=0.0)
    notes: Mapped[Optional[str]] = mapped_column(Text, nullable=True)
    cancelled_at: Mapped[Optional[datetime]] = mapped_column(DateTime, nullable=True)
    created_at: Mapped[datetime] = mapped_column(DateTime, nullable=False, server_default=func.now())
    updated_at: Mapped[datetime] = mapped_column(
        DateTime, nullable=False, server_default=func.now(), onupdate=func.now()
    )

    user: Mapped["User"] = relationship(back_populates="appointments")
    service: Mapped["Service"] = relationship()
    centre: Mapped["ServiceCentre"] = relationship()
    slot: Mapped["AppointmentSlot"] = relationship()
    queue_tokens: Mapped[List["QueueToken"]] = relationship(back_populates="appointment", cascade="all, delete-orphan")


class QueueToken(Base):
    __tablename__ = "queue_tokens"

    id: Mapped[int] = mapped_column(UnsignedBigInt, primary_key=True, autoincrement=True)
    token_number: Mapped[str] = mapped_column(String(32), nullable=False)
    user_id: Mapped[int] = mapped_column(UnsignedBigInt, ForeignKey("users.id", ondelete="CASCADE"), nullable=False, index=True)
    appointment_id: Mapped[int] = mapped_column(UnsignedBigInt, ForeignKey("appointments.id", ondelete="CASCADE"), nullable=False)
    service_id: Mapped[int] = mapped_column(UnsignedBigInt, ForeignKey("services.id", ondelete="CASCADE"), nullable=False)
    centre_id: Mapped[int] = mapped_column(UnsignedBigInt, ForeignKey("service_centres.id", ondelete="CASCADE"), nullable=False)
    queue_position_initial: Mapped[int] = mapped_column(Integer, nullable=False)
    current_serving_number: Mapped[int] = mapped_column(Integer, nullable=False)
    token_sequence_number: Mapped[int] = mapped_column(Integer, nullable=False)
    people_ahead: Mapped[int] = mapped_column(Integer, nullable=False)
    active_counters: Mapped[int] = mapped_column(Integer, nullable=False, default=3)
    simulated_avg_service_mins: Mapped[float] = mapped_column(Float, nullable=False, default=12.0)
    simulated_wait_mins: Mapped[float] = mapped_column(Float, nullable=False, default=0.0)
    ml_predicted_wait_mins: Mapped[float] = mapped_column(Float, nullable=False, default=0.0)
    status: Mapped[str] = mapped_column(String(32), nullable=False, default="waiting", index=True)
    checked_in_at: Mapped[datetime] = mapped_column(DateTime, nullable=False, server_default=func.now())
    last_updated_at: Mapped[datetime] = mapped_column(
        DateTime, nullable=False, server_default=func.now(), onupdate=func.now()
    )
    served_at: Mapped[Optional[datetime]] = mapped_column(DateTime, nullable=True)

    user: Mapped["User"] = relationship(back_populates="queue_tokens")
    appointment: Mapped["Appointment"] = relationship(back_populates="queue_tokens")
    service: Mapped["Service"] = relationship()
    centre: Mapped["ServiceCentre"] = relationship()


class Notification(Base):
    __tablename__ = "notifications"

    id: Mapped[int] = mapped_column(UnsignedBigInt, primary_key=True, autoincrement=True)
    user_id: Mapped[int] = mapped_column(UnsignedBigInt, ForeignKey("users.id", ondelete="CASCADE"), nullable=False, index=True)
    appointment_id: Mapped[Optional[int]] = mapped_column(
        UnsignedBigInt, ForeignKey("appointments.id", ondelete="CASCADE"), nullable=True
    )
    queue_token_id: Mapped[Optional[int]] = mapped_column(
        UnsignedBigInt, ForeignKey("queue_tokens.id", ondelete="CASCADE"), nullable=True
    )
    preparation_id: Mapped[Optional[int]] = mapped_column(
        UnsignedBigInt, ForeignKey("preparations.id", ondelete="CASCADE"), nullable=True
    )
    category: Mapped[str] = mapped_column(String(50), nullable=False)
    title: Mapped[str] = mapped_column(String(200), nullable=False)
    message: Mapped[str] = mapped_column(Text, nullable=False)
    dedupe_key: Mapped[Optional[str]] = mapped_column(String(160), nullable=True, unique=True)
    scheduled_for: Mapped[datetime] = mapped_column(DateTime, nullable=False, server_default=func.now())
    delivered_at: Mapped[Optional[datetime]] = mapped_column(DateTime, nullable=True)
    is_read: Mapped[bool] = mapped_column(Boolean, nullable=False, default=False)
    is_cancelled: Mapped[bool] = mapped_column(Boolean, nullable=False, default=False)
    browser_pushed: Mapped[bool] = mapped_column(Boolean, nullable=False, default=False)
    created_at: Mapped[datetime] = mapped_column(DateTime, nullable=False, server_default=func.now())

    user: Mapped["User"] = relationship(back_populates="notifications")


class MLPredictionRecord(Base):
    __tablename__ = "ml_prediction_records"

    id: Mapped[int] = mapped_column(UnsignedBigInt, primary_key=True, autoincrement=True)
    user_id: Mapped[Optional[int]] = mapped_column(
        UnsignedBigInt, ForeignKey("users.id", ondelete="SET NULL"), nullable=True, index=True
    )
    queue_token_id: Mapped[Optional[int]] = mapped_column(
        UnsignedBigInt, ForeignKey("queue_tokens.id", ondelete="SET NULL"), nullable=True
    )
    service_category: Mapped[str] = mapped_column(String(80), nullable=False, index=True)
    time_of_day_hour: Mapped[int] = mapped_column(Integer, nullable=False)
    day_of_week: Mapped[int] = mapped_column(Integer, nullable=False)
    people_waiting: Mapped[int] = mapped_column(Integer, nullable=False)
    active_counters: Mapped[int] = mapped_column(Integer, nullable=False)
    avg_service_duration_mins: Mapped[float] = mapped_column(Float, nullable=False)
    predicted_wait_mins: Mapped[float] = mapped_column(Float, nullable=False)
    model_version: Mapped[str] = mapped_column(String(40), nullable=False)
    model_mae: Mapped[float] = mapped_column(Float, nullable=False)
    model_rmse: Mapped[float] = mapped_column(Float, nullable=False)
    created_at: Mapped[datetime] = mapped_column(DateTime, nullable=False, server_default=func.now())
