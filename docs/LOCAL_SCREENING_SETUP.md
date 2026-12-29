# Run the screening workflow locally

## Backend

From the project root, use a Python environment with the backend dependencies installed.

    cd backend
    python -m pip install -r requirements.txt
    $env:DATABASE_URL="sqlite:///./screening_demo.db"
    python init_db.py
    python seed_data.py
    python -m uvicorn app.main:app --host 127.0.0.1 --port 8000

The application creates the new observation table on startup. Existing tables are preserved. Use a dedicated test database for seeded data. Review the seed script before running it against an existing database.

## Flutter

In a second terminal:

    cd flutter_app
    flutter pub get
    flutter run --dart-define=API_BASE_URL=http://127.0.0.1:8000

The URL above works for a desktop or browser on the same machine. For an Android emulator use http://10.0.2.2:8000. Physical devices need a reachable host address and a backend bound to the appropriate interface.

Sign in with a teacher assigned to a test student. Open Start Screen on the teacher dashboard to select a student, enter observations, save a draft or submit it. An admin can open Review screening observations to record a review.

## Scope

The three original demonstration prompts exercise the workflow only. They are not DALI or NIMHANS items and produce no clinical score. Before real use, obtain authorized forms and manuals, add versioned instrument definitions and expert-approved scoring, implement consent and audit controls, and establish a qualified clinical reviewer role. The current admin review is an operational demonstration.

## Checks

From backend, run `python -m unittest discover -s tests -p test_observations.py -v` to test the isolated workflow and access controls. Run `flutter analyze` from flutter_app for static checks.
