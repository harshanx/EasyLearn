import unittest
import os
import sys
from unittest.mock import patch

sys.path.insert(0, os.path.abspath(os.path.join(os.path.dirname(__file__), '..')))

from fastapi.testclient import TestClient
from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker
from sqlalchemy.pool import StaticPool

import app.database as app_db
from app.main import app
from app.auth import get_current_active_user
from app.database import Base, get_db
from app.models.intervention import Intervention, InterventionCategory, InterventionDifficulty
from app.models.student import Student
from app.models.user import User, UserRole


def mock_get_current_user():
    return User(
        id=1,
        email="test@example.com",
        username="testuser",
        full_name="Test User",
        role=UserRole.TEACHER,
    )


class TestAPIEndpoints(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.engine = create_engine(
            "sqlite://",
            connect_args={"check_same_thread": False},
            poolclass=StaticPool,
        )
        cls.TestingSessionLocal = sessionmaker(
            autocommit=False,
            autoflush=False,
            bind=cls.engine,
        )
        Base.metadata.create_all(bind=cls.engine)

        with cls.TestingSessionLocal() as db:
            db.add(
                User(
                    id=1,
                    username="testuser",
                    email="test@example.com",
                    hashed_password="x",
                    full_name="Test User",
                    role=UserRole.TEACHER,
                )
            )
            db.add(
                Student(
                    student_id="STU001",
                    full_name="Test Student",
                    age=9,
                    grade="4",
                    teacher_id=1,
                )
            )
            db.add(
                Intervention(
                    title="Phonics Flash Cards",
                    description="Practice letter-sound relationships",
                    category=InterventionCategory.READING,
                    difficulty_level=InterventionDifficulty.BEGINNER,
                    age_range_min=5,
                    age_range_max=12,
                    grade_levels="3,4,5",
                    duration_minutes=15,
                )
            )
            db.commit()

        def override_get_db():
            with cls.TestingSessionLocal() as db:
                yield db

        cls.session_patcher = patch.object(app_db, "SessionLocal", cls.TestingSessionLocal)
        cls.session_patcher.start()
        app.dependency_overrides[get_db] = override_get_db
        app.dependency_overrides[get_current_active_user] = mock_get_current_user
        cls.client = TestClient(app)

    @classmethod
    def tearDownClass(cls):
        cls.client.close()
        app.dependency_overrides.clear()
        cls.session_patcher.stop()
        cls.engine.dispose()

    def test_root(self):
        response = self.client.get("/")
        self.assertEqual(response.status_code, 200)
        self.assertIn("version", response.json())

    def test_health(self):
        response = self.client.get("/health")
        self.assertEqual(response.status_code, 200)
        data = response.json()
        self.assertEqual(data["status"], "healthy")
        self.assertEqual(data["database"], "connected")
        self.assertEqual(data["ml_model"], "operational")
        self.assertNotEqual(data["model_version"], "unknown")
        self.assertIn("timestamp", data)

    def test_predict_endpoint(self):
        payload = {
            "student_id": "STU001",
            "features": {
                "reading_difficulty": 4.0,
                "writing_difficulty": 3.0,
                "math_difficulty": 1.0,
                "attention_difficulty": 2.0,
                "memory_difficulty": 4.0,
                "social_difficulty": 2.0,
                "age": 9.0,
                "grade": 4.0,
            },
        }
        response = self.client.post("/api/v1/screenings/predict", json=payload)
        self.assertEqual(response.status_code, 200)
        data = response.json()
        self.assertIn(data["risk_level"], ["None", "Mild", "Moderate", "Elevated"])
        self.assertIn("shap_explanation", data)
        self.assertIn("class_probabilities", data)
        self.assertEqual(len(data["class_probabilities"]), 4)
        self.assertTrue(len(data["top_features"]) > 0)

    def test_interventions_list(self):
        response = self.client.get("/api/v1/interventions/")
        self.assertEqual(response.status_code, 200)
        data = response.json()
        self.assertIsInstance(data, list)
        self.assertGreater(len(data), 0)

    def test_interventions_recommend_uses_student_demographics(self):
        response = self.client.post(
            "/api/v1/interventions/recommend",
            json={
                "student_id": "STU001",
                "top_features": ["reading_difficulty"],
                "risk_level": "Moderate",
            },
        )
        self.assertEqual(response.status_code, 200)
        recs = response.json()["recommendations"]
        self.assertGreater(len(recs), 0)
        self.assertEqual(recs[0]["intervention"]["category"], "reading")

    def test_user_list_forbidden_to_non_admin(self):
        response = self.client.get("/api/v1/users/")
        self.assertEqual(response.status_code, 403)

    def test_public_registration_cannot_create_admin(self):
        response = self.client.post(
            "/api/v1/users/",
            json={
                "username": "blocked-admin",
                "email": "blocked-admin@example.com",
                "password": "not-a-real-account-password",
                "role": "admin",
            },
        )
        self.assertEqual(response.status_code, 403)

    @patch("app.auth.google_id_token.verify_firebase_token")
    def test_firebase_auth_provisions_parent_by_default(self, mock_verify):
        mock_verify.return_value = {
            "iss": "https://securetoken.google.com/easy-learn-d0d2a",
            "sub": "fb_uid_parent_123",
            "user_id": "fb_uid_parent_123",
            "email": "new.parent@example.com",
            "name": "New Parent",
        }
        app.dependency_overrides.pop(get_current_active_user, None)
        try:
            response = self.client.post(
                "/api/v1/auth/firebase",
                headers={"Authorization": "Bearer header.payload.signature"},
            )
            self.assertEqual(response.status_code, 200)
            data = response.json()
            self.assertEqual(data["auth_provider"], "firebase")
            self.assertEqual(data["user"]["role"], "parent")
            self.assertEqual(data["user"]["firebase_uid"], "fb_uid_parent_123")
        finally:
            app.dependency_overrides[get_current_active_user] = mock_get_current_user

    def test_non_admin_cannot_escalate_own_role(self):
        response = self.client.put(
            "/api/v1/users/1",
            json={"full_name": "Updated Teacher", "role": "admin"},
        )
        self.assertEqual(response.status_code, 200)
        self.assertEqual(response.json()["role"], "teacher")

    def test_teacher_cannot_access_unassigned_student(self):
        with self.TestingSessionLocal() as db:
            if not db.query(Student).filter(Student.student_id == "STU_UNASSIGNED").first():
                db.add(
                    Student(
                        student_id="STU_UNASSIGNED",
                        full_name="Unassigned Child",
                        age=8,
                        grade="3",
                        teacher_id=None,
                    )
                )
                db.commit()
        response = self.client.get("/api/v1/students/by-student-id/STU_UNASSIGNED")
        self.assertEqual(response.status_code, 403)

    @patch("ml.predictor.get_predictor", side_effect=RuntimeError("model unavailable"))
    def test_model_failure_returns_service_unavailable(self, _mock_predictor):
        response = self.client.post(
            "/api/v1/screenings/predict",
            json={
                "student_id": "STU001",
                "features": {"reading_difficulty": 4.0},
            },
        )
        self.assertEqual(response.status_code, 503)
        self.assertIn("no result was generated", response.json()["detail"])

    def test_predict_includes_lime_and_model_info_endpoint(self):
        predict_resp = self.client.post(
            "/api/v1/screenings/predict",
            json={
                "student_id": "STU001",
                "features": {
                    "reading_difficulty": 4.5,
                    "writing_difficulty": 4.1,
                    "math_difficulty": 1.4,
                    "attention_difficulty": 2.0,
                    "memory_difficulty": 2.0,
                    "social_difficulty": 1.2,
                },
                "clinical_tags": ["Phoneme Confusion"],
            },
        )
        self.assertEqual(predict_resp.status_code, 200)
        body = predict_resp.json()
        self.assertIsInstance(body.get("lime_explanation"), dict)
        self.assertIn("reading_difficulty", body["lime_explanation"])
        self.assertEqual(body.get("clinical_tags"), ["Phoneme Confusion"])

        info_resp = self.client.get("/api/v1/screenings/model-info")
        self.assertEqual(info_resp.status_code, 200)
        info = info_resp.json()
        self.assertIn("benchmark_results", info)
        self.assertIn("XGBoostClassifier", info["benchmark_results"])

    @patch("app.auth.google_id_token.verify_firebase_token")
    def test_teacher_adds_student_with_two_parents_and_both_parents_see_child(self, mock_verify):
        create_resp = self.client.post(
            "/api/v1/students/",
            json={
                "student_id": "STU_DIV_A1",
                "full_name": "Kiran Rao",
                "age": 9,
                "grade": "4",
                "division": "A",
                "school": "Sunrise Public School",
                "parents": [
                    {"parent_name": "Meera Rao", "parent_email": "meera.rao@example.com"},
                    {"parent_name": "Suresh Rao", "parent_email": "suresh.rao@example.com"},
                ],
            },
        )
        self.assertEqual(create_resp.status_code, 201, create_resp.text)
        created = create_resp.json()
        self.assertEqual(created["division"], "A")
        self.assertEqual(len(created["parents"]), 2)

        # Parent 2 logs in via Firebase with matching email -> auto-links and sees child
        mock_verify.return_value = {
            "iss": "https://securetoken.google.com/easy-learn-d0d2a",
            "sub": "fb_uid_dad_999",
            "user_id": "fb_uid_dad_999",
            "email": "suresh.rao@example.com",
            "name": "Suresh Rao",
        }
        app.dependency_overrides.pop(get_current_active_user, None)
        try:
            fb_resp = self.client.post(
                "/api/v1/auth/firebase",
                headers={"Authorization": "Bearer header.payload.signature"},
            )
            self.assertEqual(fb_resp.status_code, 200)
            parent_user_id = fb_resp.json()["user"]["id"]

            with self.TestingSessionLocal() as db:
                parent_user = db.get(User, parent_user_id)
                app.dependency_overrides[get_current_active_user] = lambda: parent_user

                # Parent sees linked child
                list_resp = self.client.get("/api/v1/students/")
                self.assertEqual(list_resp.status_code, 200)
                ids = [s["student_id"] for s in list_resp.json()]
                self.assertIn("STU_DIV_A1", ids)

                # Parent cannot create a new student (Teacher/Admin only)
                denied = self.client.post(
                    "/api/v1/students/",
                    json={"student_id": "STU_DENIED", "full_name": "Blocked"},
                )
                self.assertEqual(denied.status_code, 403)
        finally:
            app.dependency_overrides[get_current_active_user] = mock_get_current_user


if __name__ == '__main__':
    unittest.main()
