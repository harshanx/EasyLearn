# Testing and Verification

Updated 2026-12-29. Results below reflect checks executed directly against the current workspace.

| Check | Result | Notes |
|---|---|---|
| Python bytecode compile | Passed (`0`) | `python -m compileall -q app ml tests init_db.py` in `backend/`. |
| Backend unit tests | Passed: **24/24** (`1.218s`) | `python -W default -m unittest discover -s tests -v` (`test_api.py`, `test_observations.py`, `test_predictor.py`); isolated in-memory SQLite DB with mocked auth/Firebase checks; zero SQLAlchemy/Pydantic warnings from app code. |
| Live FastAPI HTTP E2E smoke test | Passed (`0`) | Seeded temporary SQLite DB + live `uvicorn app.main:app` on `127.0.0.1:8011` verified `/health`, teacher/parent/admin login, `/students/`, `/screenings/predict` (SHAP + LIME), `/screenings/model-info`, `/interventions/recommend`, PRASHAST/NIMHANS `/observations/instruments`, consent, session submit, subtest `lag_3_grades` flagging, clinician review, and parent read. |
| ML benchmarking & LIME | Passed (`v20261229_153950`) | `python ml/train_model.py` ran leak-free 5-fold CV and hold-out benchmarking across XGBoost (`99.95%` test / `100.00%` CV), Random Forest (`100.00%`), and Logistic Regression (`100.00%`); saved `lime_background.joblib` and `benchmark_report.json` with synthetic-cohort caveats. |
| Flutter static analysis | Passed (`0` — `No issues found!`) | `flutter analyze` in `flutter_app/`. |
| Flutter widget & PDF tests | Passed: **7/7** (`0`) | `flutter test` covering Settings persistence, English & Malayalam localization switching, SHAP/LIME/Compare UI switching, offline `ScreeningResultScreen.buildPdfBytes` `%PDF-` output, and mobile role restriction (`student`/`parent` only; blocks `admin`/`teacher`). |
| Flutter Android Debug APK | Passed (`0`) | `flutter build apk --debug` built `flutter_app/build/app/outputs/flutter-apk/app-debug.apk` cleanly (`159.5s`) with Firebase Auth, Cloud Firestore, Google Sign-In, `printing`/`pdf`, and Kotlin `2.4.0`. |
| Cloud Firestore Rules & Indexes | Deployed (`0`) | Provisioned `(default)` Cloud Firestore database on `easy-learn-d0d2a`, compiled `firestore.rules`, and deployed `firestore.rules` + `firestore.indexes.json`. |

## Remaining Live Checks (Outside Automated Sandbox)

1. Interactive sign-in (Google Sign-In / Email-Password) and live FastAPI networking on a physical Android device or emulator (no Android emulator/device currently attached).
2. Live PostgreSQL deployment check when provisioning production hosting (`DATABASE_URL`).
3. Prospective clinical validation and institutional licensing review with NBRC (`dalinbrc@gmail.com`) and NIMHANS (`publicn@nimhans.ac.in` / `publication@nimhans.net`).
