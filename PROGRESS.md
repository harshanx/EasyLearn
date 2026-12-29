# Project Progress Tracker
## AI-Based Learning Difficulty Screening & Explainable Intervention Support Platform (EasyLearn)

> Last updated: 2026-12-29. Reflects implemented code, deployed Firebase configuration, live smoke tests, and remaining clinical/production steps.

## Overall Status

| Area | Status | Verified State |
|---|---|---|
| **Flutter App & UI** | Complete | Monochrome Material 3 / Cupertino mobile app restricted to `ParentDashboard` and `StudentDashboard` (admin/staff routed via separate web portal), EN/ML/HI `AppLocalizations`, SHAP | LIME | Compare explainability view, offline PDF report export (`Print / Save PDF`, `Share PDF`), shared `clinical_widgets.dart`. |
| **Authentication & Roles** | Complete (Hybrid) | Firebase Auth (Email/Password, Google Sign-In, Password Reset) configured on `easy-learn-d0d2a`; Flutter mobile login allows `student` and `parent` roles only (blocking `admin`/`teacher`); FastAPI `POST /api/v1/auth/firebase` & `/login` remain intact for both mobile and separate web portal. |
| **Cloud Firestore & Rules** | Deployed | Firestore `(default)` database provisioned on `easy-learn-d0d2a`; `firestore.rules` (audited via rules tests) and `firestore.indexes.json` deployed. |
| **FastAPI & SQL Database** | Complete | SQLite default (`backend/learning_difficulty.db`) with PostgreSQL support via `DATABASE_URL`; additive schema bootstrap via `ensure_runtime_schema()`; SQLAlchemy 2.0 & Pydantic v2 compliant. |
| **Multi-Instrument Questionnaires** | Complete | PRASHAST Part 1 (63 NCERT items + Table 1 decoder), PRASHAST Part 2 Neuro (starred escalation + guardian consent guard), DALI JST/MST preparation forms, NIMHANS SLD referral intake & subtest 3-grade lag calculator (`POST /sessions/{id}/subtests`), clinician credential verification, and read-only parent access to submitted sessions. |
| **ML Engine & XAI (SHAP + LIME)** | Complete (`v20261229_153950`) | Leak-free 5-fold CV benchmarking across XGBoost, Random Forest, and Logistic Regression (`benchmark_report.json`); TreeSHAP + LIME tabular explanations (`lime_background.joblib`), fail-closed HTTP 503 on inference failure, and explicit synthetic-profile caveats (`GET /api/v1/screenings/model-info`). |
| **QA & Verification** | Verified | Backend compile (`0` exit), `24/24` Python tests, live Uvicorn HTTP E2E smoke test, `flutter analyze` (`No issues found!`), `6/6` Flutter tests, and Android debug APK build (`app-debug.apk`) all passed. |

## Remaining External / Production Items

1. **Live Device Verification**: Exercise real Google Sign-In and backend calls on a physical Android device or emulator against a running FastAPI server and live Firestore role records.
2. **Production Infrastructure**: Provision production PostgreSQL (`DATABASE_URL`), HTTPS ingress, explicit `CORS_ORIGINS` & `SECRET_KEY` (`APP_ENV=production`), secure token storage (`flutter_secure_storage`), and login rate limiting.
3. **Clinical & Institutional Governance**: Obtain written software integration permissions from NBRC (DALI) and NIMHANS, and conduct prospective clinical validation before any diagnostic or clinical deployment.
4. **Requirements Doc Reconciliation**: Align legacy sections in `SDD_EasyLearn.md` / `SRS_EasyLearn.md` where needed with the hybrid Firebase + FastAPI architecture.
