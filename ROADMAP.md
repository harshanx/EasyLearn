# Roadmap

Updated 2026-12-29. Reflects completed Steps 1–4 and remaining production / clinical governance milestones.

## Completed Phases

- [x] **P0 — Verification & Test Isolation**: Isolated SQLite in-memory backend API/observation tests (`24/24`), Flutter analyzer (`No issues found!`), Flutter widget/PDF/l10n tests (`6/6`), and live Uvicorn HTTP E2E smoke test.
- [x] **P1 — Auth, Hybrid Firestore & Record-Level RBAC**: Firebase Auth + Firestore `/users/{uid}` rules deployed on `easy-learn-d0d2a`; shared `can_access_student` ownership enforced across students, screenings, and observations.
- [x] **P2 — Multi-Instrument Screening Workflows**: Integrated PRASHAST, DALI JST/MST preparation forms, NIMHANS SLD referral intake & 3-grade lag scoring, guardian consent records, and clinician review tracking.
- [x] **P3 — ML Benchmarking, LIME, PDF & Multilingual UI**: Leak-free 5-fold CV benchmarking, SHAP + LIME comparison, dataset limitations disclosure, offline A4 PDF export, and English/Malayalam/Hindi screen wiring.

## Next Milestones (Production & Clinical Readiness)

- [ ] **Clinical & IP Governance**: Obtain NBRC DALI and NIMHANS licensing permissions and run prospective clinical validation on independent pediatric cohorts.
- [ ] **Production Operations**: Provision managed PostgreSQL, HTTPS reverse proxy, `SECRET_KEY` + strict `CORS_ORIGINS`, login rate limiting, audit logging, and `flutter_secure_storage`.
- [ ] **Device & Release Packaging**: Test release-signed APK (`google-services.json` + release SHA-1/SHA-256) on target Android hardware and reconcile `SDD_EasyLearn.md` / `SRS_EasyLearn.md` with confirmed hybrid architecture.
