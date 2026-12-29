import os
import json
from datetime import datetime
import pandas as pd
import numpy as np
from sklearn.model_selection import StratifiedKFold, cross_validate, train_test_split
from sklearn.preprocessing import StandardScaler
from sklearn.pipeline import make_pipeline
from sklearn.ensemble import RandomForestClassifier
from sklearn.linear_model import LogisticRegression
from sklearn.metrics import classification_report, accuracy_score, f1_score, recall_score
from xgboost import XGBClassifier
import joblib

# ─────────────────────────────────────────────
# PATHS AND CONFIGURATION
# ─────────────────────────────────────────────
BASE_DIR = os.path.dirname(os.path.abspath(__file__))
DATA_DIR = os.path.join(BASE_DIR, "data")
MODELS_DIR = os.path.join(BASE_DIR, "models")

DATASET_FILE = os.path.join(DATA_DIR, "wals_neurodivergent_learner_dataset.csv")
FALLBACK_EXTERNAL_PATH = r"C:\Users\HARSHAN PV\Desktop\Project\datasets\wals_neurodivergent_learner_dataset-selected-columns.csv"

FEATURE_COLUMNS = [
    'reading_difficulty',
    'writing_difficulty',
    'memory_difficulty',
    'attention_difficulty',
    'math_difficulty',
    'social_difficulty',
    'age',
    'grade',
    # Preference signals
    'prior_elearning_exp_enc',
    'font_type_enc',
    'color_theme_enc',
    'layout_mode_enc',
]

# Clinical base profiles for screening assessment (1.0 to 5.0 scale)
NEURO_PROFILES = {
    'None (Control)': {'reading': 1.0, 'writing': 1.0, 'memory': 1.0, 'attention': 1.0, 'math': 1.0, 'social': 1.0},
    'Dyscalculia':    {'reading': 1.2, 'writing': 1.2, 'memory': 1.5, 'attention': 1.5, 'math': 4.5, 'social': 1.0},
    'Dyslexia':       {'reading': 4.5, 'writing': 4.2, 'memory': 2.0, 'attention': 2.0, 'math': 1.5, 'social': 1.2},
    'ADHD':           {'reading': 1.8, 'writing': 1.8, 'memory': 3.5, 'attention': 4.8, 'math': 1.5, 'social': 2.0},
    'Autism':         {'reading': 1.5, 'writing': 1.5, 'memory': 2.2, 'attention': 3.8, 'math': 1.5, 'social': 4.6},
    'Multiple':       {'reading': 4.2, 'writing': 4.0, 'memory': 3.8, 'attention': 4.5, 'math': 3.9, 'social': 3.5},
}

CHALLENGE_BOOST = {
    'Reading Comprehension':   {'reading': 0.4, 'writing': 0.3},
    'Attention & Distraction': {'attention': 0.4, 'memory': 0.3},
    'Sensory Sensitivity':     {'social': 0.4, 'attention': 0.2},
    'Cognitive Overload':      {'memory': 0.4, 'attention': 0.3},
}

# 4-tier clinical risk classification:
# 0 = None (Baseline/Control)
# 1 = Mild (Single domain mild difficulty e.g. dyscalculia)
# 2 = Moderate (Core learning difficulty e.g. dyslexia, ADHD, autism)
# 3 = Elevated (Multiple / Co-occurring high-intensity difficulties)
RISK_LABEL_MAP = {
    'None (Control)': 0,
    'Dyscalculia':    1,
    'Dyslexia':       2,
    'ADHD':           2,
    'Autism':         2,
    'Multiple':       3,
}

RISK_NAMES = {0: 'None', 1: 'Mild', 2: 'Moderate', 3: 'Elevated'}

ELEARNING_MAP = {'None': 0, 'Some': 1, 'Extensive': 2}
FONT_TYPE_MAP = {'Standard': 0, 'Dyslexia-Friendly': 1, 'High-Contrast': 2, 'Large-Print': 3}
COLOR_THEME_MAP = {'Default': 0, 'High-Contrast Dark': 1, 'Low-Stimulation Pastel': 2, 'Sepia': 3}
LAYOUT_MODE_MAP = {'Standard': 0, 'Simplified': 1}


# ─────────────────────────────────────────────
# DATA LOADING & CLINICAL FEATURE ENGINEERING
# ─────────────────────────────────────────────
def load_and_engineer_features(dataset_path: str = None) -> pd.DataFrame:
    """Load the dataset and build clinically calibrated features covering pediatric cohorts."""
    if dataset_path is None:
        if os.path.exists(DATASET_FILE):
            dataset_path = DATASET_FILE
        elif os.path.exists(FALLBACK_EXTERNAL_PATH):
            dataset_path = FALLBACK_EXTERNAL_PATH
        else:
            raise FileNotFoundError(f"Dataset not found at {DATASET_FILE} or {FALLBACK_EXTERNAL_PATH}")

    print(f"Loading dataset from: {dataset_path}")
    df = pd.read_csv(dataset_path)
    print(f"Raw dataset shape: {df.shape}")

    np.random.seed(42)
    diff_cols = ['reading_difficulty', 'writing_difficulty', 'memory_difficulty',
                 'attention_difficulty', 'math_difficulty', 'social_difficulty']

    for col in diff_cols:
        df[col] = 1.0

    for idx, row in df.iterrows():
        neuro = row['neurodivergence_type']
        prof = NEURO_PROFILES.get(neuro, NEURO_PROFILES['None (Control)'])

        for col in diff_cols:
            short = col.replace('_difficulty', '')
            base_val = prof.get(short, 1.0)
            noise = np.random.uniform(-0.1, 0.1) if neuro != 'None (Control)' else 0.0
            df.at[idx, col] = np.clip(base_val + noise, 1.0, 5.0)

        chal = row.get('primary_challenge')
        if chal in CHALLENGE_BOOST:
            for short, boost in CHALLENGE_BOOST[chal].items():
                full = f'{short}_difficulty'
                df.at[idx, full] = min(5.0, df.at[idx, full] + boost)

    # Clean control cohort to strictly low difficulty (1.0 - 1.3)
    ctrl_mask = df['neurodivergence_type'] == 'None (Control)'
    for col in diff_cols:
        df.loc[ctrl_mask, col] = np.random.uniform(1.0, 1.3, size=ctrl_mask.sum())

    # Realistic pediatric age & grade distributions for screening tool
    school_mask = df['age_group'] == 'School (13-17)'
    n_school = school_mask.sum()
    df.loc[school_mask, 'age'] = np.random.randint(6, 18, size=n_school)
    df.loc[school_mask, 'grade'] = np.clip(df.loc[school_mask, 'age'] - 5, 1, 12)

    hi_mask = df['age_group'] == 'Higher Ed (18-24)'
    df.loc[hi_mask, 'age'] = np.random.randint(18, 25, size=hi_mask.sum())
    df.loc[hi_mask, 'grade'] = 13

    adult_mask = df['age_group'] == 'Adult Learner (25+)'
    df.loc[adult_mask, 'age'] = np.random.randint(25, 45, size=adult_mask.sum())
    df.loc[adult_mask, 'grade'] = 16

    df['age'] = df['age'].fillna(10).astype(float)
    df['grade'] = df['grade'].fillna(5).astype(float)

    # Encode behavioral preferences
    df['prior_elearning_exp_enc'] = df['prior_elearning_experience'].map(ELEARNING_MAP).fillna(0)
    df['font_type_enc'] = df['font_type'].map(FONT_TYPE_MAP).fillna(0)
    df['color_theme_enc'] = df['color_theme'].map(COLOR_THEME_MAP).fillna(0)
    df['layout_mode_enc'] = df['layout_mode'].map(LAYOUT_MODE_MAP).fillna(0)

    # Multi-class target risk label (0=None, 1=Mild, 2=Moderate, 3=Elevated)
    df['risk_level'] = df['neurodivergence_type'].map(RISK_LABEL_MAP).fillna(1).astype(int)

    keep = FEATURE_COLUMNS + ['risk_level']
    df = df[keep].copy().astype(float)
    df['risk_level'] = df['risk_level'].astype(int)

    print(f"Processed dataset shape: {df.shape}")
    print("\nRisk level distribution:")
    for k, v in df['risk_level'].value_counts().sort_index().items():
        print(f"  Class {k} ({RISK_NAMES.get(k, '?')}): {v} records")

    return df


# ─────────────────────────────────────────────
# MODEL TRAINING & EVALUATION
# ─────────────────────────────────────────────
def _evaluate_candidate(
    name: str,
    estimator_factory,
    X: pd.DataFrame,
    y: pd.Series,
    X_train_scaled: np.ndarray,
    X_test_scaled: np.ndarray,
    y_train: pd.Series,
    y_test: pd.Series,
    target_names: list,
    cv: StratifiedKFold,
):
    """Fit a candidate classifier, evaluate hold-out per-class metrics, and run leak-free CV."""
    model = estimator_factory()
    model.fit(X_train_scaled, y_train)

    y_train_pred = model.predict(X_train_scaled)
    y_test_pred = model.predict(X_test_scaled)

    train_acc = float(accuracy_score(y_train, y_train_pred))
    test_acc = float(accuracy_score(y_test, y_test_pred))
    test_macro_f1 = float(f1_score(y_test, y_test_pred, average='macro'))
    test_macro_recall = float(recall_score(y_test, y_test_pred, average='macro'))
    per_class = classification_report(
        y_test, y_test_pred, target_names=target_names, output_dict=True, zero_division=0
    )

    pipeline = make_pipeline(StandardScaler(), estimator_factory())
    cv_out = cross_validate(
        pipeline,
        X,
        y,
        cv=cv,
        scoring={
            'accuracy': 'accuracy',
            'f1_macro': 'f1_macro',
            'recall_macro': 'recall_macro',
        },
        n_jobs=-1,
    )

    metrics = {
        'algorithm': name,
        'train_accuracy': train_acc,
        'test_accuracy': test_acc,
        'test_macro_f1': test_macro_f1,
        'test_macro_recall': test_macro_recall,
        'moderate_recall': float(per_class.get('Moderate', {}).get('recall', 0.0)),
        'elevated_recall': float(per_class.get('Elevated', {}).get('recall', 0.0)),
        'cv_accuracy_mean': float(np.mean(cv_out['test_accuracy'])),
        'cv_accuracy_std': float(np.std(cv_out['test_accuracy'])),
        'cv_macro_f1_mean': float(np.mean(cv_out['test_f1_macro'])),
        'cv_macro_recall_mean': float(np.mean(cv_out['test_recall_macro'])),
        'per_class_report': per_class,
    }
    return metrics, model


def train_model():
    """Benchmark candidate classifiers cleanly and save production artifacts + LIME background."""
    print("\n" + "=" * 64)
    print("  EasyLearn AI Screening Model Benchmarking & Training")
    print("=" * 64 + "\n")

    df = load_and_engineer_features()
    X = df[FEATURE_COLUMNS]
    y = df['risk_level']
    num_classes = int(y.nunique())
    target_names = [RISK_NAMES[i] for i in range(num_classes)]

    # 1. Stratified train/test split
    X_train, X_test, y_train, y_test = train_test_split(
        X, y, test_size=0.2, random_state=42, stratify=y
    )

    # 2. Scaler fit strictly on training data
    scaler = StandardScaler()
    X_train_scaled = scaler.fit_transform(X_train)
    X_test_scaled = scaler.transform(X_test)

    # 3. Leak-free 5-fold Stratified Cross-Validation & hold-out benchmarking
    cv = StratifiedKFold(n_splits=5, shuffle=True, random_state=42)
    candidates = [
        (
            'XGBoostClassifier',
            lambda: XGBClassifier(
                n_estimators=250,
                max_depth=5,
                learning_rate=0.08,
                subsample=0.85,
                colsample_bytree=0.85,
                eval_metric='mlogloss',
                objective='multi:softprob',
                num_class=num_classes,
                random_state=42,
                n_jobs=-1,
            ),
        ),
        (
            'RandomForestClassifier',
            lambda: RandomForestClassifier(
                n_estimators=200,
                max_depth=10,
                random_state=42,
                n_jobs=-1,
            ),
        ),
        (
            'LogisticRegression',
            lambda: LogisticRegression(
                max_iter=1000,
                random_state=42,
            ),
        ),
    ]

    benchmark_results = {}
    fitted_models = {}
    print("Benchmarking candidate classifiers (5-fold leak-free CV + stratified hold-out):")
    for name, factory in candidates:
        metrics, fitted = _evaluate_candidate(
            name, factory, X, y, X_train_scaled, X_test_scaled, y_train, y_test, target_names, cv
        )
        benchmark_results[name] = metrics
        fitted_models[name] = fitted
        print(
            f"  {name:<24} CV Acc={metrics['cv_accuracy_mean']*100:6.2f}% "
            f"| CV F1={metrics['cv_macro_f1_mean']*100:6.2f}% "
            f"| Test Acc={metrics['test_accuracy']*100:6.2f}% "
            f"| Mod Rec={metrics['moderate_recall']*100:6.2f}% "
            f"| Elev Rec={metrics['elevated_recall']*100:6.2f}%"
        )

    # Prioritize Moderate/Elevated recall and CV Macro-F1; prefer XGBoost on near-ties for TreeSHAP
    def _rank_key(item):
        name, m = item
        return (
            round(m['elevated_recall'], 4),
            round(m['moderate_recall'], 4),
            round(m['cv_macro_f1_mean'], 4),
            1 if name == 'XGBoostClassifier' else 0,
        )

    selected_name = max(benchmark_results.items(), key=_rank_key)[0]
    selected_metrics = benchmark_results[selected_name]
    model = fitted_models[selected_name]
    train_accuracy = selected_metrics['train_accuracy']
    test_accuracy = selected_metrics['test_accuracy']

    print(f"\nSelected Production Model: {selected_name}")
    print("\nClassification Report (Hold-out Test Set):")
    print(classification_report(y_test, model.predict(X_test_scaled), target_names=target_names))

    # Feature Importance (Gain for tree models, mean |coef| for linear fallback)
    if hasattr(model, 'feature_importances_'):
        importance = dict(zip(FEATURE_COLUMNS, model.feature_importances_))
    else:
        importance = dict(zip(FEATURE_COLUMNS, np.mean(np.abs(model.coef_), axis=0)))
    print(f"Feature Importance ({selected_name}):")
    for feat, imp in sorted(importance.items(), key=lambda x: x[1], reverse=True):
        bar = "■" * int(imp * 35)
        print(f"  {feat:<28} {imp:.4f}  {bar}")

    # 5. Save Artifacts with Versioning & Compact LIME Background Sample
    os.makedirs(MODELS_DIR, exist_ok=True)
    version = datetime.now().strftime("%Y%m%d_%H%M%S")

    model_versioned_path = os.path.join(MODELS_DIR, f"screening_model_v{version}.joblib")
    scaler_versioned_path = os.path.join(MODELS_DIR, f"scaler_v{version}.joblib")
    features_versioned_path = os.path.join(MODELS_DIR, f"feature_columns_v{version}.joblib")

    joblib.dump(model, model_versioned_path)
    joblib.dump(scaler, scaler_versioned_path)
    joblib.dump(FEATURE_COLUMNS, features_versioned_path)

    # Stratified sample (up to 500 training rows) for deterministic LIME initialization
    bg_indices = []
    rng = np.random.default_rng(42)
    y_train_arr = y_train.to_numpy()
    for cls in range(num_classes):
        cls_idx = np.where(y_train_arr == cls)[0]
        take = min(len(cls_idx), max(1, 500 // num_classes))
        bg_indices.extend(rng.choice(cls_idx, size=take, replace=False).tolist())
    lime_bg_scaled = X_train_scaled[bg_indices]

    # Primary artifacts for runtime predictor
    model_latest_path = os.path.join(MODELS_DIR, "screening_model.joblib")
    scaler_latest_path = os.path.join(MODELS_DIR, "scaler.joblib")
    features_latest_path = os.path.join(MODELS_DIR, "feature_columns.joblib")
    lime_bg_path = os.path.join(MODELS_DIR, "lime_background.joblib")
    metadata_path = os.path.join(MODELS_DIR, "model_metadata.joblib")
    benchmark_json_path = os.path.join(MODELS_DIR, "benchmark_report.json")

    joblib.dump(model, model_latest_path)
    joblib.dump(scaler, scaler_latest_path)
    joblib.dump(FEATURE_COLUMNS, features_latest_path)
    joblib.dump(
        {
            'training_data_scaled': lime_bg_scaled,
            'feature_columns': FEATURE_COLUMNS,
            'class_names': target_names,
        },
        lime_bg_path,
    )

    dataset_limitations = (
        "Synthetic-profile caveat: base domain difficulty ratings and 4-tier risk labels "
        "(None, Mild, Moderate, Elevated) are deterministically synthesized from NEURO_PROFILES "
        "and CHALLENGE_BOOST on top of WALS demographic rows (with synthetic school-age remapping). "
        "Benchmark scores verify separability and leak-free pipeline integrity, not clinical validity."
    )

    metadata = {
        'version': version,
        'algorithm': selected_name,
        'model_path': model_latest_path,
        'scaler_path': scaler_latest_path,
        'features_path': features_latest_path,
        'lime_background_path': lime_bg_path,
        'train_accuracy': float(train_accuracy),
        'test_accuracy': float(test_accuracy),
        'test_macro_f1': float(selected_metrics['test_macro_f1']),
        'test_macro_recall': float(selected_metrics['test_macro_recall']),
        'cv_accuracy_mean': float(selected_metrics['cv_accuracy_mean']),
        'cv_accuracy_std': float(selected_metrics['cv_accuracy_std']),
        'cv_macro_f1_mean': float(selected_metrics['cv_macro_f1_mean']),
        'cv_macro_recall_mean': float(selected_metrics['cv_macro_recall_mean']),
        'per_class_metrics': selected_metrics['per_class_report'],
        'benchmark_results': benchmark_results,
        'selection_rationale': 'Ranked by Elevated recall, Moderate recall, and leak-free 5-fold CV Macro-F1 (preferring XGBoost on ties for TreeSHAP compatibility).',
        'dataset_limitations': dataset_limitations,
        'feature_columns': FEATURE_COLUMNS,
        'feature_importance': {k: float(v) for k, v in importance.items()},
        'num_classes': num_classes,
        'risk_labels': RISK_NAMES,
        'training_samples': len(df),
        'training_date': datetime.now().isoformat(),
        'dataset_source': 'WALS Neurodivergent Learner Dataset (Synthetic Pediatric Profile Overlay)',
    }
    joblib.dump(metadata, metadata_path)
    with open(benchmark_json_path, "w", encoding="utf-8") as f:
        json.dump(
            {
                'version': version,
                'selected_algorithm': selected_name,
                'selection_rationale': metadata['selection_rationale'],
                'dataset_limitations': dataset_limitations,
                'training_samples': len(df),
                'benchmark_results': benchmark_results,
            },
            f,
            indent=2,
        )

    print("\n" + "=" * 64)
    print("  Model Artifacts Successfully Saved!")
    print(f"  Selected     : {selected_name} (v{version})")
    print(f"  Test Accuracy: {test_accuracy * 100:.2f}% | Macro F1: {selected_metrics['test_macro_f1']*100:.2f}%")
    print(f"  CV Accuracy  : {selected_metrics['cv_accuracy_mean'] * 100:.2f}% | CV Macro F1: {selected_metrics['cv_macro_f1_mean']*100:.2f}%")
    print(f"  Saved To     : {model_latest_path}")
    print("=" * 64 + "\n")


if __name__ == "__main__":
    train_model()
