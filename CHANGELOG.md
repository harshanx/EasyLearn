# Changelog

## 2026-12-29 — Firebase Auth/Firestore, Multi-Instrument Screenings, ML Benchmarks, LIME, PDF & Refinement

- **Mobile Student/Parent-Only Login**: Restricted Flutter mobile authentication and navigation in `login_screen.dart` and `main.dart` strictly to `student` and `parent` accounts (signing out and redirecting `admin`/`teacher` users to the separate web portal), and removed `admin_dashboard.dart` from the Flutter app while keeping backend admin APIs intact for web use.
- **Firebase Hybrid Architecture (`easy-learn-d0d2a`)**: Integrated Firebase Auth (Email/Password + Google Sign-In + Password Reset), provisioned Cloud Firestore `(default)`, deployed audited `firestore.rules` and `firestore.indexes.json`, implemented `POST /api/v1/auth/firebase`, and connected all role dashboards to live FastAPI endpoints.
- **Multi-Instrument Engine**: Implemented NCERT PRASHAST Part 1 (63 items + Table 1 decoder), PRASHAST Part 2 Neuro (starred escalation + guardian consent enforcement), DALI JST/MST preparation workflows, NIMHANS SLD intake & subtest 3-grade lag scoring (`POST /api/v1/observations/sessions/{id}/subtests`), clinician verification, and unified Flutter `ObservationScreen`.
- **ML Benchmarking, LIME, PDF & Localization**: Added leak-free 5-fold CV benchmarking across XGBoost, Random Forest, and Logistic Regression (`v20261229_153950`), LIME tabular explainability + SHAP/LIME/Compare UI, `GET /api/v1/screenings/model-info` with `dataset_limitations`, offline A4 PDF report export, and EN/ML/HI localization across core screens.
- **Codebase & Android Refinement**: Added shared `can_access_student` RBAC helper, SQLAlchemy 2.0 `declarative_base` and Pydantic v2 `ConfigDict` updates, fixed `httpx` in `backend/requirements.txt`, extracted `clinical_widgets.dart`, shared persistent HTTP client in `ApiService`, fixed Android Gradle plugin ID (`dev.flutter.flutter-gradle-plugin`), and removed unused legacy Flutter files.

## 2026-10-27 — Audit follow-up

- Screening inference now fails closed with HTTP 503 rather than fabricating a random risk result.
- Added production environment configuration for JWT secrets, CORS origins, and database URLs, including PostgreSQL psycopg support.
- Tightened authentication and role checks for screening, user, and intervention operations; public registration is parent-only.
- Corrected Flutter OAuth2 login form encoding and handling of list-valued API responses.
- Recommendations now resolve demographics from the selected student record; removed hard-coded clinical-result copy and example recommendations.
- Added `httpx2` for Starlette TestClient compatibility and added API regression cases.
- Updated README and progress claims and added audit, roadmap, task, and test-status documentation.
- Verification: backend syntax compilation passed; 4 predictor tests passed. API suite and Flutter analysis remain unverified in this environment.
