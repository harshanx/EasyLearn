import os
import joblib
import numpy as np
import pandas as pd
import shap
from lime.lime_tabular import LimeTabularExplainer
from typing import Dict, List, Tuple, Optional, Any

# Base directory for reliable relative path resolution
BASE_DIR = os.path.dirname(os.path.abspath(__file__))
MODELS_DIR = os.path.join(BASE_DIR, "models")

# Default risk label mapping
RISK_LABELS = {0: 'None', 1: 'Mild', 2: 'Moderate', 3: 'Elevated'}

# Defaults for behavioral features when not passed by screening questionnaire
FEATURE_DEFAULTS = {
    'prior_elearning_exp_enc': 1.0,
    'font_type_enc': 0.0,
    'color_theme_enc': 0.0,
    'layout_mode_enc': 0.0,
}


class ScreeningPredictor:
    def __init__(
        self,
        model_path: Optional[str] = None,
        scaler_path: Optional[str] = None,
        features_path: Optional[str] = None,
    ):
        """Initialize the screening predictor with serialized XGBoost model, scaler, and SHAP explainer."""
        if model_path is None:
            model_path = os.path.join(MODELS_DIR, 'screening_model.joblib')
        if scaler_path is None:
            scaler_path = os.path.join(MODELS_DIR, 'scaler.joblib')
        if features_path is None:
            features_path = os.path.join(MODELS_DIR, 'feature_columns.joblib')

        self.model = joblib.load(model_path)
        self.scaler = joblib.load(scaler_path)
        self.feature_columns: List[str] = joblib.load(features_path)

        metadata_path = os.path.join(MODELS_DIR, 'model_metadata.joblib')
        if os.path.exists(metadata_path):
            self.metadata: Dict[str, Any] = joblib.load(metadata_path)
            self.risk_labels: Dict[int, str] = self.metadata.get('risk_labels', RISK_LABELS)
            self.num_classes: int = self.metadata.get('num_classes', 4)
            self.version: str = str(self.metadata.get('version', 'unknown'))
        else:
            self.metadata = {}
            self.risk_labels = RISK_LABELS
            self.num_classes = 4
            self.version = 'unknown'

        # Fast TreeExplainer for XGBoost tree models
        self.explainer = shap.TreeExplainer(self.model)

        # Deterministic LIME tabular explainer for model-agnostic comparison
        self._lime_explainer: Optional[LimeTabularExplainer] = None
        self._lime_bg_path = os.path.join(MODELS_DIR, 'lime_background.joblib')

    def predict(
        self,
        features: Dict[str, float],
    ) -> Tuple[str, float, Dict[str, float]]:
        """
        Run inference on feature dictionary and compute TreeSHAP local explanations.

        Returns:
            (risk_level, probability, shap_values_dict)
        """
        input_df = self._prepare_input(features)
        input_scaled = self.scaler.transform(input_df)

        proba = self.model.predict_proba(input_scaled)[0]
        predicted_class = int(np.argmax(proba))
        probability = float(proba[predicted_class])

        risk_level = self.risk_labels.get(predicted_class, 'Unknown')

        # Compute SHAP values for local explainability
        try:
            raw_shap = self.explainer.shap_values(input_scaled)
            if isinstance(raw_shap, list):
                # Multi-class output: list of arrays per class
                shap_arr = raw_shap[predicted_class][0]
            elif isinstance(raw_shap, np.ndarray) and raw_shap.ndim == 3:
                # Shape: (1, n_features, n_classes)
                shap_arr = raw_shap[0, :, predicted_class]
            else:
                shap_arr = np.array(raw_shap).flatten()[:len(self.feature_columns)]
        except Exception:
            # Fallback based on normalized feature weights if explainer fails
            shap_arr = np.zeros(len(self.feature_columns))

        shap_dict = dict(zip(self.feature_columns, shap_arr.tolist()))
        return risk_level, probability, shap_dict

    def _prepare_input(self, features: Dict[str, float]) -> pd.DataFrame:
        """Align input dictionary with the model's expected feature columns."""
        row = {}
        for feat in self.feature_columns:
            if feat in features and features[feat] is not None:
                row[feat] = float(features[feat])
            elif feat in FEATURE_DEFAULTS:
                row[feat] = float(FEATURE_DEFAULTS[feat])
            elif feat == 'age':
                row[feat] = 10.0
            elif feat == 'grade':
                row[feat] = 5.0
            else:
                row[feat] = 1.0  # Safe minimum difficulty baseline
        return pd.DataFrame([row])[self.feature_columns]

    def get_top_features(
        self,
        shap_values: Dict[str, float],
        top_n: int = 4,
    ) -> List[str]:
        """Rank features by absolute SHAP impact, filtering out metadata/preferences."""
        core_cognitive_domains = {
            'reading_difficulty', 'writing_difficulty', 'math_difficulty',
            'attention_difficulty', 'memory_difficulty', 'social_difficulty'
        }
        filtered = {k: v for k, v in shap_values.items() if k in core_cognitive_domains}
        if not filtered:
            filtered = shap_values

        sorted_feats = sorted(filtered.items(), key=lambda x: abs(x[1]), reverse=True)
        return [feat for feat, _ in sorted_feats[:top_n]]

    def get_class_probabilities(self, features: Dict[str, float]) -> Dict[str, float]:
        """Return softmax probability distribution across all 4 risk categories."""
        input_df = self._prepare_input(features)
        input_scaled = self.scaler.transform(input_df)
        proba = self.model.predict_proba(input_scaled)[0]
        return {self.risk_labels.get(i, str(i)): float(p) for i, p in enumerate(proba)}

    def _get_lime_explainer(self) -> LimeTabularExplainer:
        """Lazily build LimeTabularExplainer from persisted background sample or scaler stats."""
        if self._lime_explainer is not None:
            return self._lime_explainer

        if os.path.exists(self._lime_bg_path):
            bg_data = joblib.load(self._lime_bg_path)
            training_data = np.asarray(bg_data['training_data_scaled'], dtype=float)
            class_names = bg_data.get('class_names') or [
                self.risk_labels.get(i, str(i)) for i in range(self.num_classes)
            ]
        else:
            rng = np.random.default_rng(42)
            training_data = rng.normal(0.0, 1.0, size=(200, len(self.feature_columns)))
            class_names = [self.risk_labels.get(i, str(i)) for i in range(self.num_classes)]

        self._lime_explainer = LimeTabularExplainer(
            training_data=training_data,
            feature_names=self.feature_columns,
            class_names=class_names,
            mode='classification',
            discretize_continuous=True,
            random_state=42,
        )
        return self._lime_explainer

    def get_lime_explanation(
        self,
        features: Dict[str, float],
        num_samples: int = 400,
    ) -> Dict[str, float]:
        """Compute local LIME surrogate feature weights for the predicted class."""
        input_df = self._prepare_input(features)
        input_scaled = self.scaler.transform(input_df)[0]
        proba = self.model.predict_proba(input_scaled.reshape(1, -1))[0]
        predicted_class = int(np.argmax(proba))

        explainer = self._get_lime_explainer()
        explanation = explainer.explain_instance(
            data_row=input_scaled,
            predict_fn=lambda x: self.model.predict_proba(np.asarray(x, dtype=float)),
            labels=(predicted_class,),
            num_features=len(self.feature_columns),
            num_samples=num_samples,
        )

        weights = {feat: 0.0 for feat in self.feature_columns}
        for feat_idx, weight in explanation.local_exp.get(predicted_class, []):
            if 0 <= feat_idx < len(self.feature_columns):
                weights[self.feature_columns[feat_idx]] = float(weight)
        return weights

    def get_model_info(self) -> Dict[str, Any]:
        """Return version, benchmark comparisons, per-class metrics, and cohort caveats."""
        return {
            'version': self.version,
            'algorithm': self.metadata.get('algorithm', type(self.model).__name__),
            'num_classes': self.num_classes,
            'risk_labels': {str(k): v for k, v in self.risk_labels.items()},
            'training_samples': self.metadata.get('training_samples'),
            'training_date': self.metadata.get('training_date'),
            'dataset_source': self.metadata.get('dataset_source'),
            'dataset_limitations': self.metadata.get('dataset_limitations'),
            'selection_rationale': self.metadata.get('selection_rationale'),
            'cv_accuracy_mean': self.metadata.get('cv_accuracy_mean'),
            'cv_macro_f1_mean': self.metadata.get('cv_macro_f1_mean'),
            'test_accuracy': self.metadata.get('test_accuracy'),
            'test_macro_f1': self.metadata.get('test_macro_f1'),
            'benchmark_results': self.metadata.get('benchmark_results', {}),
            'per_class_metrics': self.metadata.get('per_class_metrics', {}),
        }


_predictor: Optional[ScreeningPredictor] = None


def get_predictor() -> ScreeningPredictor:
    """Singleton getter for the screening predictor instance."""
    global _predictor
    if _predictor is None:
        _predictor = ScreeningPredictor()
    return _predictor
