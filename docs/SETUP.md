# Ubuntu Development Environment Setup

This guide covers setting up **EasyLearn** from scratch on Ubuntu Linux for both backend (`FastAPI` + `XGBoost`/`SHAP`) and frontend (`Flutter`).

---

## 1. Prerequisites

- **Python 3.11+** with `venv` (`sudo apt install python3-venv`)
- **Git** (`sudo apt install git`)
- **Flutter SDK `3.38.9`** (matches `sdk: ^3.10.8` in [flutter_app/pubspec.yaml](file:///home/vishnu-prakash-p-k/Ubuntu_Restored_Backup/EasyLearn/flutter_app/pubspec.yaml))
- **Target runtime tools:**
  - **Web (quickest):** Google Chrome (`google-chrome`)
  - **Linux Desktop (optional):** `sudo apt install clang cmake ninja-build pkg-config libgtk-3-dev`
  - **Android (optional):** OpenJDK 17 (`openjdk-17-jdk`), Android Studio / Android SDK, and `adb`

---

## 2. Backend Setup (`backend/`)

1. **Create and activate a virtual environment:**
   ```bash
   cd backend
   python3 -m venv venv
   source venv/bin/activate
   ```

2. **Install Python dependencies:**
   ```bash
   pip install -r requirements.txt
   ```
   *(If `pytest` is used instead of `unittest`, install it with `pip install pytest`.)*

3. **Review environment configuration template:**
   ```bash
   cp .env.example .env
   ```
   > Note: Current code in `app/auth.py`, `app/database.py`, `app/main.py`, and `ml/train_model.py` uses module-level constants rather than loading `.env`. `.env.example` documents the parameters to externalize before production deployment.

4. **Initialize and seed the SQLite database:**
   ```bash
   python init_db.py
   python seed_interventions.py
   ```
   This creates `backend/learning_difficulty.db` with the 4 tables and 13 sample interventions.

5. **Run the FastAPI server:**
   ```bash
   uvicorn app.main:app --reload --host 127.0.0.1 --port 8000
   ```
   Verify at `http://127.0.0.1:8000/health` and `http://127.0.0.1:8000/docs`.

---

## 3. Optional: Train the XGBoost ML Model

Trained `.joblib` artifacts are not committed to git. Without them, `POST /api/v1/screenings/predict` uses a random mock fallback.

To train the model locally:
1. Obtain the WALS dataset (`wals_neurodivergent_learner_dataset-selected-columns.csv`).
2. Update `DATASET_PATH` in [backend/ml/train_model.py](file:///home/vishnu-prakash-p-k/Ubuntu_Restored_Backup/EasyLearn/backend/ml/train_model.py#L16) to point to your local CSV path (do not commit the CSV).
3. Run from `backend/`:
   ```bash
   python ml/train_model.py
   ```
   This writes `screening_model.joblib`, `scaler.joblib`, `feature_columns.joblib`, and `model_metadata.joblib` under `backend/ml/models/`.

---

## 4. Flutter Setup (`flutter_app/`)

1. **Install Flutter SDK (if not already on `PATH`):**
   Extract the Flutter Linux tarball outside the repository (for example, `~/development/flutter`) and add `~/development/flutter/bin` to `PATH`:
   ```bash
   export PATH="$HOME/development/flutter/bin:$PATH"
   flutter doctor
   ```

2. **Generate localization files and fetch packages:**
   ```bash
   cd flutter_app
   flutter gen-l10n
   flutter pub get
   ```

3. **Configure API Base URL for local testing:**
   Open [flutter_app/lib/services/api_config.dart](file:///home/vishnu-prakash-p-k/Ubuntu_Restored_Backup/EasyLearn/flutter_app/lib/services/api_config.dart) and set `baseUrl`:
   - **Chrome / Linux Desktop:** `http://127.0.0.1:8000`
   - **Android Emulator:** `http://10.0.2.2:8000` (current default)
   - **Physical Android Device:** `http://<your-lan-ip>:8000` (and run uvicorn with `--host 0.0.0.0`)

4. **Launch the app:**
   ```bash
   flutter run -d chrome
   ```
