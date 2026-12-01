"""End-to-End Integration Test for the Complete CivicEase Citizen Journey."""
import io
import uuid

import pymupdf as fitz  # PyMuPDF
from fastapi.testclient import TestClient
from PIL import Image, ImageDraw
import pytest

from app.main import app


def _make_sample_pdf(text: str) -> bytes:
    doc = fitz.open()
    page = doc.new_page()
    page.insert_text((72, 72), text, fontsize=12)
    data = doc.tobytes()
    doc.close()
    return data


def _make_sample_png() -> bytes:
    img = Image.new("RGB", (600, 350), color=(255, 255, 255))
    draw = ImageDraw.Draw(img)
    draw.rectangle([(20, 20), (580, 330)], outline=(15, 61, 110), width=4)
    draw.text((50, 60), "SRI LANKA NATIONAL IDENTITY CARD", fill=(0, 0, 0))
    draw.text((50, 110), "Name: Kasun Perera", fill=(0, 0, 0))
    draw.text((50, 150), "NIC: 199512345678", fill=(0, 0, 0))
    buf = io.BytesIO()
    img.save(buf, format="PNG")
    return buf.getvalue()


def test_complete_citizen_journey():
    suffix = uuid.uuid4().hex[:8]
    email_a = f"kasun.{suffix}@example.lk"
    email_b = f"nimali.{suffix}@example.lk"
    password = "CivicEase#2026!"

    with TestClient(app) as client:
        # 1. Health & ML readiness check
        health = client.get("/health")
        assert health.status_code == 200
        assert health.json()["status"] == "ok"
        assert health.json()["ml_model"]["mae"] > 0

        # 2. Register Citizen A
        reg = client.post(
            "/api/v1/auth/register",
            json={
                "full_name": "Kasun Perera",
                "email": email_a,
                "password": password,
                "phone": "+94771234567",
                "district": "Colombo",
                "preferred_language": "en",
            },
        )
        assert reg.status_code == 201, reg.text
        reg_data = reg.json()
        token_a = reg_data["access_token"]
        headers_a = {"Authorization": f"Bearer {token_a}"}
        ver_token = reg_data["dev_verification_token"]
        assert ver_token

        # Verify Email
        ver = client.post("/api/v1/auth/verify-email", json={"token": ver_token})
        assert ver.status_code == 200
        assert ver.json()["email_verified"] is True

        # Forgot & Reset Password check
        forgot = client.post("/api/v1/auth/forgot-password", json={"email": email_a})
        assert forgot.status_code == 200
        reset_tok = forgot.json()["dev_reset_token"]
        assert reset_tok
        new_pass = "CivicEase#2027!"
        reset = client.post(
            "/api/v1/auth/reset-password",
            json={"token": reset_tok, "new_password": new_pass},
        )
        assert reset.status_code == 200

        # Login with new password
        login = client.post(
            "/api/v1/auth/login",
            json={"email": email_a, "password": new_pass},
        )
        assert login.status_code == 200
        token_a = login.json()["access_token"]
        headers_a = {"Authorization": f"Bearer {token_a}"}

        # 3. Government Service Directory (5 Sri Lankan sample services)
        svcs_res = client.get("/api/v1/services")
        assert svcs_res.status_code == 200
        svcs = svcs_res.json()
        assert len(svcs) >= 5
        nic_svc = next(s for s in svcs if s["slug"] == "nic-address-change")
        assert len(nic_svc["questions"]) >= 2
        assert len(nic_svc["requirements"]) >= 4

        # 4. Start Preparation & Answer Dynamic AI Questions (rented property -> adds Tenancy Agreement!)
        prep_res = client.post(
            "/api/v1/preparations/start",
            json={"service_id": nic_svc["id"], "language": "en"},
            headers=headers_a,
        )
        assert prep_res.status_code == 201
        prep = prep_res.json()
        prep_id = prep["id"]

        answers = []
        for q in nic_svc["questions"]:
            if q["question_key"] == "residence_type":
                answers.append({"question_id": q["id"], "answer_text": "rented"})
            elif q["question_key"] == "has_existing_nic":
                answers.append({"question_id": q["id"], "answer_text": "yes"})
            else:
                answers.append({"question_id": q["id"], "answer_text": "normal"})

        ai_res = client.post(
            f"/api/v1/preparations/{prep_id}/assistant",
            json={
                "answers": answers,
                "freeform_note": "I moved to a rented apartment in Colombo 05.",
                "language": "en",
            },
            headers=headers_a,
        )
        assert ai_res.status_code == 200, ai_res.text
        ai_prep = ai_res.json()
        assert ai_prep["ai_summary"]
        assert len(ai_prep["ai_next_steps"]) >= 3
        codes = [item["code"] for item in ai_prep["checklist_items"]]
        assert "NIC_CURRENT" in codes
        assert "NIC_RENT_AGREEMENT" in codes
        assert "NIC_POLICE_REPORT" not in codes  # Only added when NIC is lost

        # 5. Upload Documents & Run OCR Check (PDF text extraction -> Passed)
        checklist = ai_prep["checklist_items"]
        sample_texts = {
            "NIC_CURRENT": "Sri Lanka National Identity Card\nFull Name: Kasun Perera\nNIC Number: 199512345678\nDate of Birth: 1995-04-12\nAddress: Colombo",
            "NIC_GN_CERT": "Grama Niladhari Residence Certificate\nDivisional Secretariat Colombo\nApplicant Name: Kasun Perera\nNew Address: 24 Havelock Road, Colombo 05\nGN Division: 55B\nCertified and Signed by Grama Niladhari",
            "NIC_UTILITY_BILL": "Ceylon Electricity Board (CEB) Monthly Electricity Bill\nAccount: 10293847\nAddress: 24 Havelock Road, Colombo 05\nBilling Date: 2026-10-15",
            "NIC_BIRTH_CERT": "Birth Certificate issued by Registrar General\nFull Name: Kasun Perera\nDate of Birth: 1995-04-12\nDistrict: Colombo\nRegistration Number: BC-88291",
            "NIC_RENT_AGREEMENT": "Residential Lease and Tenancy Agreement\nTenant Name: Kasun Perera\nLandlord Consent Included\nProperty Address: 24 Havelock Road, Colombo 05\nDate: 2026-09-01",
        }

        uploaded_doc_ids = []
        for item in checklist:
            pdf_bytes = _make_sample_pdf(sample_texts.get(item["code"], "Document sample"))
            up = client.post(
                "/api/v1/documents/upload",
                files={"file": (f"{item['code'].lower()}.pdf", pdf_bytes, "application/pdf")},
                data={
                    "preparation_id": str(prep_id),
                    "requirement_id": str(item["requirement_id"]),
                    "run_ocr": "true",
                },
                headers=headers_a,
            )
            assert up.status_code == 201, up.text
            doc_json = up.json()
            uploaded_doc_ids.append(doc_json["id"])
            assert doc_json["latest_ocr"] is not None
            assert doc_json["latest_ocr"]["preliminary_status"] == "Passed"
            assert "does NOT verify official authenticity" in doc_json["latest_ocr"]["disclaimer_text"]

        # Test document replacement & private download
        first_doc_id = uploaded_doc_ids[0]
        rep = client.put(
            f"/api/v1/documents/{first_doc_id}/replace",
            files={"file": ("nic_v2.pdf", _make_sample_pdf(sample_texts["NIC_CURRENT"]), "application/pdf")},
            headers=headers_a,
        )
        assert rep.status_code == 200
        assert rep.json()["version"] == 2

        dl = client.get(f"/api/v1/documents/{first_doc_id}/download", headers=headers_a)
        assert dl.status_code == 200
        assert dl.content.startswith(b"%PDF")

        # Also test PNG image upload & deletion
        png_up = client.post(
            "/api/v1/documents/upload",
            files={"file": ("scan.png", _make_sample_png(), "image/png")},
            headers=headers_a,
        )
        assert png_up.status_code == 201
        png_id = png_up.json()["id"]
        del_png = client.delete(f"/api/v1/documents/{png_id}", headers=headers_a)
        assert del_png.status_code == 200

        # 6. Check Visit Readiness (should be 100% and booking_eligible=True)
        readiness_res = client.get(f"/api/v1/readiness/{prep_id}", headers=headers_a)
        assert readiness_res.status_code == 200
        readiness = readiness_res.json()
        assert readiness["readiness_percentage"] == 100.0
        assert readiness["booking_eligible"] is True

        # 7. Smart Appointment Booking + Duplicate Prevention + Reschedule
        centres = client.get(
            "/api/v1/services/centres",
            params={"service_slug": "nic-address-change"},
            headers=headers_a,
        ).json()
        assert len(centres) >= 1
        centre_id = centres[0]["id"]

        slots = client.get(
            "/api/v1/appointments/slots",
            params={"service_id": nic_svc["id"], "centre_id": centre_id},
            headers=headers_a,
        ).json()
        available_slots = [s for s in slots if s["is_available"]]
        assert len(available_slots) >= 2

        book_res = client.post(
            "/api/v1/appointments",
            json={
                "service_id": nic_svc["id"],
                "centre_id": centre_id,
                "slot_id": available_slots[0]["id"],
                "preparation_id": prep_id,
                "notes": "Bringing originals and photocopies",
            },
            headers=headers_a,
        )
        assert book_res.status_code == 201, book_res.text
        appt = book_res.json()
        assert appt["reference_number"].startswith("CE-")

        # Duplicate booking on same date must be rejected (409)
        dup_res = client.post(
            "/api/v1/appointments",
            json={
                "service_id": nic_svc["id"],
                "centre_id": centre_id,
                "slot_id": available_slots[0]["id"],
                "preparation_id": prep_id,
            },
            headers=headers_a,
        )
        assert dup_res.status_code == 409

        # Reschedule to slot 1
        resched = client.put(
            f"/api/v1/appointments/{appt['id']}/reschedule",
            json={"new_slot_id": available_slots[1]["id"]},
            headers=headers_a,
        )
        assert resched.status_code == 200
        assert resched.json()["status"] == "rescheduled"

        # 8. Simulated Check-In -> Digital Queue Token -> WebSocket + Advance until Turn Notification
        checkin = client.post(
            "/api/v1/queue/check-in",
            json={"appointment_id": appt["id"]},
            headers=headers_a,
        )
        assert checkin.status_code == 201, checkin.text
        q_token = checkin.json()
        assert q_token["token_number"].startswith("NIC-")
        assert q_token["ml_predicted_wait_mins"] >= 0
        assert q_token["ml_model_mae"] > 0

        # Verify WebSocket receives initial queue payload
        with client.websocket_connect(f"/ws/queue/{q_token['id']}?token={token_a}") as ws:
            msg = ws.receive_json()
            assert msg["event"] == "queue_update"
            assert msg["data"]["token_number"] == q_token["token_number"]

        # Step simulated queue until status == 'serving'
        steps = 0
        cur_token = q_token
        while cur_token["status"] != "serving" and steps < 12:
            step_res = client.post(
                f"/api/v1/queue/{q_token['id']}/simulate-step", headers=headers_a
            )
            assert step_res.status_code == 200
            cur_token = step_res.json()
            steps += 1
        assert cur_token["status"] == "serving"
        assert cur_token["people_ahead"] == 0

        # 9. Verify Notifications generated (confirmation, rescheduled, approaching, your_turn)
        notifs = client.get(
            "/api/v1/notifications",
            params={"include_scheduled": "true"},
            headers=headers_a,
        ).json()
        categories = {n["category"] for n in notifs}
        assert "appointment_confirmation" in categories
        assert "appointment_rescheduled" in categories
        assert "queue_approaching" in categories
        assert "your_turn" in categories

        # 10. ML Random Forest Prediction API & Metrics
        ml_metrics = client.get("/api/v1/ml/metrics", headers=headers_a)
        assert ml_metrics.status_code == 200
        assert ml_metrics.json()["rmse"] > 0

        ml_pred = client.post(
            "/api/v1/ml/predict-wait-time",
            json={
                "service_category": "Identity & Civil Registration",
                "time_of_day_hour": 10,
                "day_of_week": 0,
                "people_waiting": 12,
                "active_counters": 4,
                "avg_service_duration_mins": 14.0,
            },
            headers=headers_a,
        )
        assert ml_pred.status_code == 200
        assert ml_pred.json()["predicted_wait_mins"] > 0

        # 11. Citizen Dashboard check
        dash = client.get("/api/v1/dashboard", headers=headers_a)
        assert dash.status_code == 200
        assert dash.json()["active_queue_token"]["token_number"] == q_token["token_number"]

        # 12. Strict Citizen-Level Data Isolation (Citizen B cannot access Citizen A's data)
        reg_b = client.post(
            "/api/v1/auth/register",
            json={
                "full_name": "Nimali Silva",
                "email": email_b,
                "password": password,
                "district": "Kandy",
                "preferred_language": "si",
            },
        )
        assert reg_b.status_code == 201
        headers_b = {"Authorization": f"Bearer {reg_b.json()['access_token']}"}

        assert client.get(f"/api/v1/preparations/{prep_id}", headers=headers_b).status_code == 404
        assert client.get(f"/api/v1/documents/{first_doc_id}/download", headers=headers_b).status_code == 404
        assert client.post(f"/api/v1/appointments/{appt['id']}/cancel", headers=headers_b).status_code == 404
        assert client.post(f"/api/v1/queue/{q_token['id']}/simulate-step", headers=headers_b).status_code == 404

        # 13. Clean up both test citizen accounts via immediate account deletion endpoint
        del_a = client.post(
            "/api/v1/auth/request-deletion",
            json={"confirm_email": email_a, "delete_immediately": True},
            headers=headers_a,
        )
        assert del_a.status_code == 200 and del_a.json()["deleted"] is True

        del_b = client.post(
            "/api/v1/auth/request-deletion",
            json={"confirm_email": email_b, "delete_immediately": True},
            headers=headers_b,
        )
        assert del_b.status_code == 200 and del_b.json()["deleted"] is True
