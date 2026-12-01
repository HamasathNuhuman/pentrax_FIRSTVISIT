-- CivicEase MySQL Database Schema
-- Independent Citizen Service Preparation and Smart Appointment Assistance Platform (Sri Lanka)
-- All government services, service centres, appointment slots, and queues are illustrative and simulated.

CREATE DATABASE IF NOT EXISTS civicease
  CHARACTER SET utf8mb4
  COLLATE utf8mb4_unicode_ci;

USE civicease;

-- 1. Citizen Users (Citizen accounts only - no admin or staff roles)
CREATE TABLE IF NOT EXISTS users (
  id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  full_name VARCHAR(150) NOT NULL,
  email VARCHAR(255) NOT NULL UNIQUE,
  password_hash VARCHAR(255) NOT NULL,
  phone VARCHAR(30) NULL,
  district VARCHAR(80) NULL,
  preferred_language VARCHAR(8) NOT NULL DEFAULT 'en',
  email_verified BOOLEAN NOT NULL DEFAULT FALSE,
  verification_token VARCHAR(128) NULL,
  verification_expires_at DATETIME NULL,
  reset_token VARCHAR(128) NULL,
  reset_expires_at DATETIME NULL,
  browser_notifications_enabled BOOLEAN NOT NULL DEFAULT TRUE,
  deletion_requested BOOLEAN NOT NULL DEFAULT FALSE,
  deletion_requested_at DATETIME NULL,
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  INDEX idx_users_email (email),
  INDEX idx_users_verification_token (verification_token),
  INDEX idx_users_reset_token (reset_token)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 2. Illustrative Government Services Directory
CREATE TABLE IF NOT EXISTS services (
  id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  slug VARCHAR(100) NOT NULL UNIQUE,
  code VARCHAR(20) NOT NULL UNIQUE,
  name_en VARCHAR(200) NOT NULL,
  name_si VARCHAR(200) NOT NULL,
  name_ta VARCHAR(200) NOT NULL,
  category VARCHAR(80) NOT NULL,
  description_en TEXT NOT NULL,
  description_si TEXT NOT NULL,
  description_ta TEXT NOT NULL,
  preparation_steps_json JSON NOT NULL,
  estimated_duration_mins INT NOT NULL DEFAULT 15,
  official_source_hint VARCHAR(255) NOT NULL,
  readiness_threshold_pct INT NOT NULL DEFAULT 70,
  icon_name VARCHAR(60) NOT NULL DEFAULT 'description',
  is_active BOOLEAN NOT NULL DEFAULT TRUE,
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  INDEX idx_services_category (category)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 3. Internally Maintained Service Requirements (Source of Truth for AI & OCR)
CREATE TABLE IF NOT EXISTS service_requirements (
  id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  service_id BIGINT UNSIGNED NOT NULL,
  code VARCHAR(64) NOT NULL,
  title_en VARCHAR(200) NOT NULL,
  title_si VARCHAR(200) NOT NULL,
  title_ta VARCHAR(200) NOT NULL,
  description_en TEXT NOT NULL,
  description_si TEXT NOT NULL,
  description_ta TEXT NOT NULL,
  is_mandatory BOOLEAN NOT NULL DEFAULT TRUE,
  condition_key VARCHAR(80) NULL,
  condition_value VARCHAR(120) NULL,
  expected_keywords_json JSON NOT NULL,
  required_fields_json JSON NOT NULL,
  sort_order INT NOT NULL DEFAULT 1,
  CONSTRAINT fk_req_service FOREIGN KEY (service_id) REFERENCES services(id) ON DELETE CASCADE,
  UNIQUE KEY uq_service_req_code (service_id, code),
  INDEX idx_req_service (service_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 4. Dynamic Assistant Questions per Service
CREATE TABLE IF NOT EXISTS service_questions (
  id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  service_id BIGINT UNSIGNED NOT NULL,
  question_key VARCHAR(80) NOT NULL,
  question_en TEXT NOT NULL,
  question_si TEXT NOT NULL,
  question_ta TEXT NOT NULL,
  input_type VARCHAR(30) NOT NULL DEFAULT 'single_choice',
  options_json JSON NOT NULL,
  help_text_en VARCHAR(255) NULL,
  sort_order INT NOT NULL DEFAULT 1,
  CONSTRAINT fk_q_service FOREIGN KEY (service_id) REFERENCES services(id) ON DELETE CASCADE,
  UNIQUE KEY uq_service_question_key (service_id, question_key),
  INDEX idx_q_service (service_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 5. Citizen Service Preparations
CREATE TABLE IF NOT EXISTS preparations (
  id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  user_id BIGINT UNSIGNED NOT NULL,
  service_id BIGINT UNSIGNED NOT NULL,
  language VARCHAR(8) NOT NULL DEFAULT 'en',
  status VARCHAR(32) NOT NULL DEFAULT 'in_progress',
  ai_summary TEXT NULL,
  ai_next_steps_json JSON NULL,
  ai_provider_used VARCHAR(60) NULL,
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  CONSTRAINT fk_prep_user FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE,
  CONSTRAINT fk_prep_service FOREIGN KEY (service_id) REFERENCES services(id) ON DELETE CASCADE,
  INDEX idx_prep_user (user_id),
  INDEX idx_prep_service (service_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 6. Citizen Responses to Dynamic Questions
CREATE TABLE IF NOT EXISTS preparation_responses (
  id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  preparation_id BIGINT UNSIGNED NOT NULL,
  question_id BIGINT UNSIGNED NOT NULL,
  question_key VARCHAR(80) NOT NULL,
  answer_text TEXT NOT NULL,
  parsed_intent_json JSON NULL,
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT fk_resp_prep FOREIGN KEY (preparation_id) REFERENCES preparations(id) ON DELETE CASCADE,
  CONSTRAINT fk_resp_question FOREIGN KEY (question_id) REFERENCES service_questions(id) ON DELETE CASCADE,
  INDEX idx_resp_prep (preparation_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 7. Private Citizen Documents
CREATE TABLE IF NOT EXISTS documents (
  id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  user_id BIGINT UNSIGNED NOT NULL,
  preparation_id BIGINT UNSIGNED NULL,
  requirement_id BIGINT UNSIGNED NULL,
  original_filename VARCHAR(255) NOT NULL,
  stored_filename VARCHAR(255) NOT NULL UNIQUE,
  file_path VARCHAR(500) NOT NULL,
  mime_type VARCHAR(100) NOT NULL,
  file_size_bytes BIGINT NOT NULL,
  sha256_hash VARCHAR(64) NOT NULL,
  version INT NOT NULL DEFAULT 1,
  is_deleted BOOLEAN NOT NULL DEFAULT FALSE,
  uploaded_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  CONSTRAINT fk_doc_user FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE,
  CONSTRAINT fk_doc_prep FOREIGN KEY (preparation_id) REFERENCES preparations(id) ON DELETE SET NULL,
  CONSTRAINT fk_doc_req FOREIGN KEY (requirement_id) REFERENCES service_requirements(id) ON DELETE SET NULL,
  INDEX idx_doc_user (user_id),
  INDEX idx_doc_prep (preparation_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 8. Personalized Checklist Items per Preparation
CREATE TABLE IF NOT EXISTS preparation_checklist_items (
  id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  preparation_id BIGINT UNSIGNED NOT NULL,
  requirement_id BIGINT UNSIGNED NOT NULL,
  is_required BOOLEAN NOT NULL DEFAULT TRUE,
  status VARCHAR(32) NOT NULL DEFAULT 'pending',
  notes TEXT NULL,
  document_id BIGINT UNSIGNED NULL,
  updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  CONSTRAINT fk_chk_prep FOREIGN KEY (preparation_id) REFERENCES preparations(id) ON DELETE CASCADE,
  CONSTRAINT fk_chk_req FOREIGN KEY (requirement_id) REFERENCES service_requirements(id) ON DELETE CASCADE,
  CONSTRAINT fk_chk_doc FOREIGN KEY (document_id) REFERENCES documents(id) ON DELETE SET NULL,
  UNIQUE KEY uq_prep_req (preparation_id, requirement_id),
  INDEX idx_chk_prep (preparation_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 9. OCR Extraction & Preliminary Document Verification Results
CREATE TABLE IF NOT EXISTS ocr_results (
  id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  document_id BIGINT UNSIGNED NOT NULL,
  user_id BIGINT UNSIGNED NOT NULL,
  engine_used VARCHAR(80) NOT NULL,
  extracted_text LONGTEXT NULL,
  confidence_score FLOAT NOT NULL DEFAULT 0.0,
  is_readable BOOLEAN NOT NULL DEFAULT FALSE,
  matched_keywords_json JSON NOT NULL,
  missing_fields_json JSON NOT NULL,
  preliminary_status VARCHAR(40) NOT NULL DEFAULT 'Needs Review',
  summary_notes TEXT NOT NULL,
  disclaimer_text VARCHAR(500) NOT NULL,
  processed_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT fk_ocr_doc FOREIGN KEY (document_id) REFERENCES documents(id) ON DELETE CASCADE,
  CONSTRAINT fk_ocr_user FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE,
  INDEX idx_ocr_doc (document_id),
  INDEX idx_ocr_user (user_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 10. Smart Visit Readiness Snapshots
CREATE TABLE IF NOT EXISTS readiness_records (
  id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  user_id BIGINT UNSIGNED NOT NULL,
  preparation_id BIGINT UNSIGNED NOT NULL,
  readiness_percentage FLOAT NOT NULL DEFAULT 0.0,
  total_required INT NOT NULL DEFAULT 0,
  completed_required INT NOT NULL DEFAULT 0,
  missing_items_json JSON NOT NULL,
  completed_items_json JSON NOT NULL,
  recommendations_json JSON NOT NULL,
  booking_eligible BOOLEAN NOT NULL DEFAULT FALSE,
  calculated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT fk_readiness_user FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE,
  CONSTRAINT fk_readiness_prep FOREIGN KEY (preparation_id) REFERENCES preparations(id) ON DELETE CASCADE,
  INDEX idx_readiness_user (user_id),
  INDEX idx_readiness_prep (preparation_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 11. Sample Simulated Service Centres (Sri Lanka)
CREATE TABLE IF NOT EXISTS service_centres (
  id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  code VARCHAR(32) NOT NULL UNIQUE,
  name VARCHAR(200) NOT NULL,
  district VARCHAR(80) NOT NULL,
  province VARCHAR(80) NOT NULL,
  address VARCHAR(255) NOT NULL,
  phone_simulated VARCHAR(40) NOT NULL,
  operating_hours VARCHAR(100) NOT NULL,
  active_counters INT NOT NULL DEFAULT 4,
  supported_service_slugs_json JSON NOT NULL,
  is_simulated BOOLEAN NOT NULL DEFAULT TRUE,
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  INDEX idx_centre_district (district)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 12. Simulated Appointment Time Slots
CREATE TABLE IF NOT EXISTS appointment_slots (
  id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  centre_id BIGINT UNSIGNED NOT NULL,
  service_id BIGINT UNSIGNED NOT NULL,
  slot_date DATE NOT NULL,
  start_time TIME NOT NULL,
  end_time TIME NOT NULL,
  capacity INT NOT NULL DEFAULT 5,
  booked_count INT NOT NULL DEFAULT 0,
  is_available BOOLEAN NOT NULL DEFAULT TRUE,
  CONSTRAINT fk_slot_centre FOREIGN KEY (centre_id) REFERENCES service_centres(id) ON DELETE CASCADE,
  CONSTRAINT fk_slot_service FOREIGN KEY (service_id) REFERENCES services(id) ON DELETE CASCADE,
  UNIQUE KEY uq_centre_service_slot (centre_id, service_id, slot_date, start_time),
  INDEX idx_slot_lookup (centre_id, service_id, slot_date)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 13. Citizen Simulated Appointments
CREATE TABLE IF NOT EXISTS appointments (
  id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  reference_number VARCHAR(40) NOT NULL UNIQUE,
  user_id BIGINT UNSIGNED NOT NULL,
  preparation_id BIGINT UNSIGNED NULL,
  service_id BIGINT UNSIGNED NOT NULL,
  centre_id BIGINT UNSIGNED NOT NULL,
  slot_id BIGINT UNSIGNED NOT NULL,
  scheduled_date DATE NOT NULL,
  scheduled_start_time TIME NOT NULL,
  scheduled_end_time TIME NOT NULL,
  status VARCHAR(32) NOT NULL DEFAULT 'booked',
  readiness_pct_at_booking FLOAT NOT NULL DEFAULT 0.0,
  notes TEXT NULL,
  cancelled_at DATETIME NULL,
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  CONSTRAINT fk_appt_user FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE,
  CONSTRAINT fk_appt_prep FOREIGN KEY (preparation_id) REFERENCES preparations(id) ON DELETE SET NULL,
  CONSTRAINT fk_appt_service FOREIGN KEY (service_id) REFERENCES services(id) ON DELETE CASCADE,
  CONSTRAINT fk_appt_centre FOREIGN KEY (centre_id) REFERENCES service_centres(id) ON DELETE CASCADE,
  CONSTRAINT fk_appt_slot FOREIGN KEY (slot_id) REFERENCES appointment_slots(id) ON DELETE RESTRICT,
  INDEX idx_appt_user (user_id),
  INDEX idx_appt_date (scheduled_date),
  INDEX idx_appt_status (status)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 14. Digital Queue Tokens (Simulated Queue Tracking)
CREATE TABLE IF NOT EXISTS queue_tokens (
  id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  token_number VARCHAR(32) NOT NULL,
  user_id BIGINT UNSIGNED NOT NULL,
  appointment_id BIGINT UNSIGNED NOT NULL,
  service_id BIGINT UNSIGNED NOT NULL,
  centre_id BIGINT UNSIGNED NOT NULL,
  queue_position_initial INT NOT NULL,
  current_serving_number INT NOT NULL,
  token_sequence_number INT NOT NULL,
  people_ahead INT NOT NULL,
  active_counters INT NOT NULL DEFAULT 3,
  simulated_avg_service_mins FLOAT NOT NULL DEFAULT 12.0,
  simulated_wait_mins FLOAT NOT NULL DEFAULT 0.0,
  ml_predicted_wait_mins FLOAT NOT NULL DEFAULT 0.0,
  status VARCHAR(32) NOT NULL DEFAULT 'waiting',
  checked_in_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  last_updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  served_at DATETIME NULL,
  CONSTRAINT fk_queue_user FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE,
  CONSTRAINT fk_queue_appt FOREIGN KEY (appointment_id) REFERENCES appointments(id) ON DELETE CASCADE,
  CONSTRAINT fk_queue_service FOREIGN KEY (service_id) REFERENCES services(id) ON DELETE CASCADE,
  CONSTRAINT fk_queue_centre FOREIGN KEY (centre_id) REFERENCES service_centres(id) ON DELETE CASCADE,
  INDEX idx_queue_user (user_id),
  INDEX idx_queue_status (status)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 15. Automatic Smart Notifications
CREATE TABLE IF NOT EXISTS notifications (
  id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  user_id BIGINT UNSIGNED NOT NULL,
  appointment_id BIGINT UNSIGNED NULL,
  queue_token_id BIGINT UNSIGNED NULL,
  preparation_id BIGINT UNSIGNED NULL,
  category VARCHAR(50) NOT NULL,
  title VARCHAR(200) NOT NULL,
  message TEXT NOT NULL,
  dedupe_key VARCHAR(160) NULL UNIQUE,
  scheduled_for DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  delivered_at DATETIME NULL,
  is_read BOOLEAN NOT NULL DEFAULT FALSE,
  is_cancelled BOOLEAN NOT NULL DEFAULT FALSE,
  browser_pushed BOOLEAN NOT NULL DEFAULT FALSE,
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT fk_notif_user FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE,
  CONSTRAINT fk_notif_appt FOREIGN KEY (appointment_id) REFERENCES appointments(id) ON DELETE CASCADE,
  CONSTRAINT fk_notif_queue FOREIGN KEY (queue_token_id) REFERENCES queue_tokens(id) ON DELETE CASCADE,
  CONSTRAINT fk_notif_prep FOREIGN KEY (preparation_id) REFERENCES preparations(id) ON DELETE CASCADE,
  INDEX idx_notif_user (user_id),
  INDEX idx_notif_due (is_cancelled, scheduled_for)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 16. Machine Learning Waiting-Time Prediction Records
CREATE TABLE IF NOT EXISTS ml_prediction_records (
  id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  user_id BIGINT UNSIGNED NULL,
  queue_token_id BIGINT UNSIGNED NULL,
  service_category VARCHAR(80) NOT NULL,
  time_of_day_hour INT NOT NULL,
  day_of_week INT NOT NULL,
  people_waiting INT NOT NULL,
  active_counters INT NOT NULL,
  avg_service_duration_mins FLOAT NOT NULL,
  predicted_wait_mins FLOAT NOT NULL,
  model_version VARCHAR(40) NOT NULL,
  model_mae FLOAT NOT NULL,
  model_rmse FLOAT NOT NULL,
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT fk_ml_user FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE SET NULL,
  CONSTRAINT fk_ml_queue FOREIGN KEY (queue_token_id) REFERENCES queue_tokens(id) ON DELETE SET NULL,
  INDEX idx_ml_user (user_id),
  INDEX idx_ml_category (service_category)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
