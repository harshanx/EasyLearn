# Task Tracker

Updated 2026-12-29.

## Completed Implementation Milestones (Steps 1–4 + Codebase Refinement)

- **Baseline & Tests**: Fixed `/health`, predictor feature naming, DB test isolation, and all Flutter lint warnings.
- **Firebase Auth & Cloud Firestore**: Configured `easy-learn-d0d2a` Android/Firebase Auth (Email/Password + Google Sign-In), created `(default)` Firestore database, deployed `firestore.rules` & `firestore.indexes.json`, implemented `POST /api/v1/auth/firebase`, enforced shared `can_access_student` RBAC, restricted Flutter mobile login/routing strictly to `student` and `parent` roles (removing `AdminDashboard` from mobile since admin uses a separate web app), and connected dashboards to live FastAPI endpoints.
- **Multi-Instrument Engine**: Added NCERT PRASHAST Part 1 & 2 (with consent enforcement and starred escalation), DALI JST/MST preparation workflows, NIMHANS SLD intake & subtest 3-grade lag scoring, and unified `ObservationScreen`.
- **ML Benchmarking, LIME, PDF & Localization**: Added leak-free 5-fold CV benchmarking (XGBoost vs. Random Forest vs. Logistic Regression) with `dataset_limitations` metadata, LIME tabular explanations + UI comparison, offline PDF export, and EN/ML/HI localization across auth, dashboards, questionnaire, and result screens.
- **Refinement & Android Fix**: Consolidated shared Flutter widgets (`clinical_widgets.dart`), shared persistent `http.Client`, removed deprecated SQLAlchemy/Pydantic patterns and unused legacy UI files, fixed `httpx` in `backend/requirements.txt`, and fixed `dev.flutter.flutter-gradle-plugin` in `flutter_app/android/app/build.gradle.kts`.

## Remaining Operational & Institutional Items

- Run live Android device smoke test against Firebase Auth / Firestore and local or hosted FastAPI.
- Configure production environment (`APP_ENV=production`, `SECRET_KEY`, `CORS_ORIGINS`, managed PostgreSQL, HTTPS, rate limiting, and secure token storage).
- Complete NBRC DALI / NIMHANS licensing outreach (`docs/LICENSING_OUTREACH_TEMPLATES.md`) and prospective clinical validation.
