# ML & Explainable AI (XAI) Pipeline

EasyLearn's screening intelligence lives in [backend/ml/train_model.py](file:///home/vishnu-prakash-p-k/Ubuntu_Restored_Backup/EasyLearn/backend/ml/train_model.py) (offline training) and [backend/ml/predictor.py](file:///home/vishnu-prakash-p-k/Ubuntu_Restored_Backup/EasyLearn/backend/ml/predictor.py) (runtime inference + SHAP attribution).

---

## 1. End-to-End ML & XAI Workflow

```mermaid
flowchart TB
    subgraph Offline["Offline Training (ml/train_model.py)"]
        CSV["WALS Neurodivergent Learner CSV\n(not included in repo)"] --> FE["load_and_engineer_features()\nMap neurodivergence_type & primary_challenge\n+ demographics + UI preferences -> 12 features"]
        FE --> Split["Stratified 80/20 Train/Test Split"]
        Split --> ScaleFit["StandardScaler.fit_transform(X_train)"]
        ScaleFit --> TrainXGB["XGBClassifier\n(300 trees, max_depth=6, lr=0.05,\nmulti:softprob, 4 classes)"]
        TrainXGB --> CV["5-Fold Stratified Cross-Validation"]
        TrainXGB --> Dump["Save versioned + latest .joblib\nscreening_model.joblib, scaler.joblib,\nfeature_columns.joblib, model_metadata.joblib"]
    end

    subgraph Online["Runtime Inference (ml/predictor.py)"]
        Req["API Features Dict\n(6 difficulty scores + age + grade)"] --> Prep["_prepare_input()\nFill missing UI features from FEATURE_DEFAULTS"]
        Prep --> ScaleTrans["scaler.transform()"]
        ScaleTrans --> Predict["model.predict_proba()"]
        ScaleTrans --> Shap["shap.TreeExplainer(model).shap_values()"]
        Predict --> Out["risk_level, probability, class_probabilities"]
        Shap --> Slice["Slice predicted_class SHAP vector\nget_top_features(top_n=4)"]
    end

    Dump -. "loaded once by get_predictor()" .-> Prep
```

---

## 2. Dataset & Feature Engineering (`train_model.py`)

`train_model.py` reads `DATASET_PATH` (currently hardcoded to a Windows path: `C:\Users\HARSHAN PV\Desktop\Project\datasets\wals_neurodivergent_learner_dataset-selected-columns.csv`) and constructs **12 numeric features** (`FEATURE_COLUMNS`):

1. **Six cognitive difficulty scores (`1`–`5` clamped):**
   - `reading_difficulty`, `writing_difficulty`, `memory_difficulty`, `attention_difficulty`, `math_difficulty`, `social_difficulty`
   - Derived from `1` baseline + `NEURODIVERGENCE_MAP[neurodivergence_type]` + `CHALLENGE_MAP[primary_challenge]`, capped via `min(5, ...)`.
2. **Two demographic features:**
   - `age`: `AGE_MAP` (`School (13-17)` -> `15`, `Higher Ed (18-24)` -> `21`, `Adult Learner (25+)` -> `30`; fallback `18`).
   - `grade`: `EDUCATION_MAP` (`Secondary` -> `10`, `Undergraduate` -> `12`, `Postgraduate` -> `16`; fallback `10`).
3. **Four ordinal UI/behavioural preference signals:**
   - `prior_elearning_exp_enc`: `None=0`, `Some=1`, `Extensive=2`
   - `font_type_enc`: `Standard=0`, `Dyslexia-Friendly=1`, `High-Contrast=2`, `Large-Print=3`
   - `color_theme_enc`: `Default=0`, `High-Contrast Dark=1`, `Low-Stimulation Pastel=2`, `Sepia=3`
   - `layout_mode_enc`: `Standard=0`, `Simplified=1`

### Target Classes (`RISK_LABEL_MAP`)

| Integer Label | Risk Label | Mapped `neurodivergence_type` Values |
| :---: | :--- | :--- |
| `0` | `None` | `None (Control)` |
| `1` | `Mild` | `Dyscalculia` |
| `2` | `Moderate` | `Dyslexia`, `ADHD`, `Autism` |
| `3` | `Elevated` | `Multiple` |

> **Academic Caveat (Target Leakage):** Both the 6 difficulty feature columns and the `risk_level` target are deterministically derived from `neurodivergence_type` in `load_and_engineer_features()`. As documented in [PROGRESS.md](file:///home/vishnu-prakash-p-k/Ubuntu_Restored_Backup/EasyLearn/PROGRESS.md#L75), this explains the `100%` training/test accuracy reported in `README.md`; real clinical questionnaire data would be required for external psychometric validation.

---

## 3. Model Configuration & Saved Artifacts

`XGBClassifier` hyperparameters in `train_model.py`:
- `n_estimators=300`, `max_depth=6`, `learning_rate=0.05`
- `subsample=0.8`, `colsample_bytree=0.8`
- `objective='multi:softprob'`, `eval_metric='mlogloss'`, `random_state=42`

Artifacts written to `backend/ml/models/` (relative to `backend/` working directory):
- `screening_model.joblib` (plus timestamped `screening_model_v<YYYYMMDD_HHMMSS>.joblib`)
- `scaler.joblib` (plus versioned copy)
- `feature_columns.joblib` (plus versioned copy)
- `model_metadata.joblib` (algorithm, accuracies, 5-fold CV stats, feature importances, risk labels, sample count, date)

> **Current Repository State:** `backend/ml/models/` and the `.csv` dataset are **not present in the repository** (and `.joblib` files are excluded by `.gitignore`).

---

## 4. Runtime Prediction & SHAP Explainability (`predictor.py`)

`ScreeningPredictor` is instantiated lazily via `get_predictor()` in [predictor.py](file:///home/vishnu-prakash-p-k/Ubuntu_Restored_Backup/EasyLearn/backend/ml/predictor.py#L133-L138):

1. **Input Alignment (`_prepare_input`):** Builds a 1-row `pandas.DataFrame` ordered by `self.feature_columns`. Missing UI preference columns fall back to `FEATURE_DEFAULTS` (`prior_elearning_exp_enc=1`, `font_type_enc=0`, `color_theme_enc=0`, `layout_mode_enc=0`), and any other missing column defaults to `0`.
2. **Scaling & Classification (`predict`):** Scales the DataFrame with `self.scaler.transform()`, runs `self.model.predict_proba(input_scaled)[0]`, and selects `predicted_class = int(np.argmax(proba))`.
3. **SHAP Attribution (`shap.TreeExplainer`):** Computes `self.explainer.shap_values(input_scaled)` and handles both SHAP return shapes (`list` of `(1, n_features)` arrays or 3D `ndarray` of shape `(1, n_features, n_classes)`), extracting the contribution vector for `predicted_class`.
4. **Top Features & Class Distribution:**
   - `get_top_features(shap_values, top_n=4)` sorts features by `abs(value)` descending.
   - `get_class_probabilities(features)` maps all 4 class probabilities (`None`, `Mild`, `Moderate`, `Elevated`).

### Known ML & Test Discrepancies

- **Mock fallback when models are missing:** Because `ml/models/*.joblib` does not exist in a fresh checkout, `POST /api/v1/screenings/predict` catches the `FileNotFoundError` and returns random scores (`"Elevated"` or `"Lower"`), while `backend/tests/test_predictor.py` fails immediately on `get_predictor()`.
- **Feature key mismatch in unit tests:** [test_api.py](file:///home/vishnu-prakash-p-k/Ubuntu_Restored_Backup/EasyLearn/backend/tests/test_api.py#L49-L59) and [test_predictor.py](file:///home/vishnu-prakash-p-k/Ubuntu_Restored_Backup/EasyLearn/backend/tests/test_predictor.py#L21-L31) pass `reading_score`, `writing_score`, etc., whereas `FEATURE_COLUMNS` in `train_model.py` (and `ScreeningQuestionnaireScreen` in Flutter) use `reading_difficulty`, `writing_difficulty`, etc. Unrecognized keys are silently ignored and replaced with `0` in `_prepare_input()`.
