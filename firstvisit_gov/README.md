# CivicEase – AI-Powered Citizen Service Preparation & Smart Appointment Assistance Platform

**CivicEase** is an independent, full-stack citizen preparation web platform designed exclusively for Sri Lankan citizens. It helps citizens prepare required documents, verify document readability via preliminary OCR checks, track Smart Visit Readiness, book simulated appointments, track digital queues in real time via WebSockets, and estimate waiting times using a Scikit-learn Random Forest Regression model.

> **Important Disclaimer:** CivicEase is an **independent citizen assistance platform**. It does **not** connect to any Sri Lankan government APIs, databases, official portals, or internal systems. All services, service centres, appointments, and digital queues are illustrative and simulated. Citizens must always verify actual official requirements through the relevant government authority.

---

## Architecture & Technology Stack

| Layer | Technology |
| :--- | :--- |
| **Frontend** | Flutter Web (Dart), Material 3, responsive Sidebar / Drawer / Cards, Provider state management |
| **Backend** | Python FastAPI, SQLAlchemy 2.0, Pydantic v2, APScheduler, WebSockets |
| **Database** | MySQL / MariaDB (`civicease` schema with 16 normalized relational tables) |
| **Authentication & Privacy** | JWT (`PyJWT`) + Argon2id (`argon2-cffi`), strict citizen-level data isolation, private file vault, citizen accounts only (no admin/staff modules) |
| **AI / NLP Assistant** | Gemini API (`google-genai`) + multilingual Sri Lankan NLP engine (English, සිංහල, தமிழ்) strictly grounded to the internal MySQL requirements dataset |
| **OCR Checker** | PyMuPDF (PDF text & high-DPI rendering) + Tesseract OCR (`pytesseract`) / EasyOCR support + image readability & checklist comparison |
| **Machine Learning** | Scikit-learn `RandomForestRegressor` with `ColumnTransformer` (`OneHotEncoder` + `StandardScaler`), MAE/RMSE/R² evaluation |
| **Real-Time & Notifications** | FastAPI WebSockets (`/ws/queue/{token_id}`, `/ws/notifications`), APScheduler automated reminders (24h, 1h, 15m, missing docs, queue turns) + Browser Push Notifications |

---

## Repository Structure

```text
firstvisit_gov/
├── .env.example                 # Root environment overview
├── README.md
├── database/
│   ├── schema.sql               # Complete 16-table MySQL schema
│   └── seed.sql                 # Illustrative Sri Lankan services, requirements, questions & centres
├── backend/
│   ├── .env.example             # Backend environment variables template
│   ├── requirements.txt         # Python dependencies
│   ├── app/
│   │   ├── main.py              # FastAPI entry point, lifespan seeding, ML init & APScheduler
│   │   ├── core/                # Config, SQLAlchemy engine, JWT + Argon2id security
│   │   ├── models/              # 16 SQLAlchemy ORM models
│   │   ├── schemas/             # Pydantic v2 request/response models
│   │   ├── services/            # AI Assistant, OCR, Readiness, Appointments, Queue, ML, Notifications, Seeder
│   │   ├── api/                 # Auth dependency & REST/WebSocket routes
│   │   └── ml_artifacts/        # Persisted Random Forest pipeline, training CSV & MAE/RMSE metrics
│   └── tests/
│       └── test_e2e_journey.py  # Complete citizen journey integration test
└── frontend/                    # Complete Flutter Web Material 3 application
    ├── pubspec.yaml
    ├── web/
    └── lib/
        ├── main.dart
        ├── core/                # Theme, API client, Constants, Browser Notification & Download interop
        ├── models/              # Typed Dart models
        ├── providers/           # AuthProvider & AppStateProvider (with WebSockets)
        ├── widgets/             # Responsive AppShell, DisclaimerBanner, Reusable cards & badges
        └── screens/             # Auth + all 9 citizen modules
```

---

## Prerequisites

1. **Python 3.11+** (tested on Python 3.13)
2. **Flutter SDK 3.24+** with Web enabled (tested on Flutter 3.47)
3. **MySQL 8.0+ or MariaDB 10.4+** (e.g., XAMPP MySQL on `127.0.0.1:3306`)
4. *(Optional)* **Tesseract OCR** binary for raster image OCR (PDF embedded text extraction works out-of-the-box via PyMuPDF)
5. *(Optional)* **Gemini API Key** (`GEMINI_API_KEY`) for Gemini-powered multilingual explanations (falls back cleanly to deterministic rule-grounded multilingual NLP if omitted)

---

## Quick Start & Installation

### 1. Database Setup (MySQL)

Start MySQL (e.g., XAMPP MySQL) and create the schema:

```powershell
# Using XAMPP MySQL on Windows:
Get-Content database\schema.sql -Raw | & "C:\xampp\mysql\bin\mysql.exe" -u root
```

*(Note: FastAPI also idempotently seeds all 5 Sri Lankan services, requirements, questions, 6 sample centres, and upcoming simulated appointment slots automatically on startup. `database/seed.sql` is also provided for direct SQL import.)*

### 2. Backend Setup (FastAPI + ML + Scheduler)

```powershell
cd backend
python -m venv .venv
.\.venv\Scripts\Activate.ps1
pip install -r requirements.txt

# Configure environment variables
Copy-Item .env.example .env
# Edit backend\.env to set DB_PASSWORD, JWT_SECRET_KEY, GEMINI_API_KEY (optional), TESSERACT_CMD (optional)

# Start FastAPI server
uvicorn app.main:app --host 127.0.0.1 --port 8000 --reload
```

- API Interactive Docs (Swagger UI): `http://127.0.0.1:8000/docs`
- Health & ML Metrics Check: `http://127.0.0.1:8000/health`

### 3. Frontend Setup (Flutter Web)

In a new terminal:

```powershell
cd frontend
flutter pub get

# Development mode (opens in Chrome)
flutter run -d chrome --web-port 8080 --dart-define=API_BASE_URL=http://127.0.0.1:8000

# Or production web build
flutter build web --release --dart-define=API_BASE_URL=http://127.0.0.1:8000
```

---

## Testing the Complete Citizen Journey

### Automated End-to-End Backend Test (Pytest)

Tests **Register → Verify Email → Forgot/Reset Password → Login → Service Directory → AI Dynamic Questions & Personalized Checklist → Document Upload & OCR Check → Document Replace/Download/Delete → Visit Readiness → Smart Appointment Booking & Duplicate Prevention → Reschedule → Simulated Check-In → WebSocket Live Queue → Turn Notification → ML Random Forest Prediction → Strict Citizen Data Isolation → Account Deletion**:

```powershell
cd backend
.\.venv\Scripts\python.exe -m pytest -v tests\test_e2e_journey.py
```

### Flutter Analysis & Widget Tests

```powershell
cd frontend
flutter analyze
flutter test
```

---

## Key Features Implemented

- **Citizen-Only Auth & Privacy:** Registration, login, logout, Argon2id hashing, JWT bearer auth, email verification, forgot/reset password, profile management, strict `user_id` isolation, private authenticated document downloads, document deletion, and account deletion.
- **5 Illustrative Sri Lankan Services:** NIC Address Change, Birth Certificate Request, Passport Application, Driving Licence Renewal, and Certified Document Request (in English, සිංහල, and தமிழ்).
- **Rule-Grounded AI Assistant:** Internally maintained MySQL requirements + deterministic rule evaluation prevent AI hallucination of official requirements while Gemini API / multilingual NLP provides clear citizen explanations and next steps.
- **OCR Document Checker:** PDF & image uploads, extracted text preview, readability check, keyword/field matching, preliminary statuses (`Passed`, `Needs Review`, `Missing Information`), replacement, deletion, and explicit non-authenticity disclaimer.
- **Smart Visit Readiness:** Dynamic readiness percentage, missing vs completed items, actionable recommendations, interactive checklist updates, and readiness-gated appointment booking.
- **Smart Appointment Booking:** Simulated Sri Lankan service centres (Colombo, Kandy, Galle, Jaffna, Gampaha, Kurunegala), slot capacity locking, duplicate booking prevention, unique reference numbers (`CE-YYYY-CODE-XXXXXX`), cancel, and reschedule.
- **Live Digital Queue & ML Waiting-Time Prediction:** WebSocket live token tracking (`waiting` → `approaching` → `serving` → `completed`), clearly distinguishing Simulated Queue Estimates from Actual Scikit-learn Random Forest Regression predictions (with persisted MAE, RMSE, and R² metrics).
- **Automatic Smart Notifications:** APScheduler sweep + deduplicated reminders (confirmation, 24h, 1h, 15m, missing docs, approaching turn, your turn, cancellation, rescheduling) + in-app Notification Centre + Browser Push Notifications.
