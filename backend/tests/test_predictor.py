import unittest
import os
import sys

# Ensure backend directory is in sys.path
sys.path.insert(0, os.path.abspath(os.path.join(os.path.dirname(__file__), '..')))

from ml.predictor import get_predictor


class TestScreeningPredictor(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.predictor = get_predictor()

    def test_predictor_loaded(self):
        self.assertIsNotNone(self.predictor.model)
        self.assertIsNotNone(self.predictor.scaler)
        self.assertGreater(len(self.predictor.feature_columns), 0)

    def test_predict_returns_valid_output(self):
        sample_features = {
            'reading_difficulty': 2.0,
            'writing_difficulty': 3.0,
            'math_difficulty': 1.0,
            'attention_difficulty': 2.0,
            'memory_difficulty': 3.0,
            'social_difficulty': 2.0,
            'age': 8.0,
            'grade': 3.0,
        }
        risk_level, probability, shap_dict = self.predictor.predict(sample_features)
        self.assertIn(risk_level, ['None', 'Mild', 'Moderate', 'Elevated'])
        self.assertGreaterEqual(probability, 0.0)
        self.assertLessEqual(probability, 1.0)
        self.assertEqual(len(shap_dict), len(self.predictor.feature_columns))

    def test_class_probabilities(self):
        sample_features = {'reading_difficulty': 4.0, 'math_difficulty': 4.0}
        probs = self.predictor.get_class_probabilities(sample_features)
        self.assertEqual(len(probs), 4)
        self.assertAlmostEqual(sum(probs.values()), 1.0, places=4)

    def test_top_features(self):
        sample_features = {
            'reading_difficulty': 4.5,
            'writing_difficulty': 4.0,
            'math_difficulty': 1.0,
            'attention_difficulty': 1.0,
            'memory_difficulty': 1.0,
            'social_difficulty': 1.0,
        }
        _, _, shap_dict = self.predictor.predict(sample_features)
        top_feats = self.predictor.get_top_features(shap_dict, top_n=3)
        self.assertEqual(len(top_feats), 3)
        self.assertTrue(all(f.endswith('_difficulty') for f in top_feats))

    def test_low_vs_high_difficulty_risk_ordering(self):
        low_features = {
            'reading_difficulty': 1.0,
            'writing_difficulty': 1.0,
            'math_difficulty': 1.0,
            'attention_difficulty': 1.0,
            'memory_difficulty': 1.0,
            'social_difficulty': 1.0,
            'age': 9.0,
            'grade': 4.0,
        }
        high_features = {
            'reading_difficulty': 4.5,
            'writing_difficulty': 4.5,
            'math_difficulty': 4.2,
            'attention_difficulty': 4.5,
            'memory_difficulty': 4.2,
            'social_difficulty': 3.5,
            'age': 9.0,
            'grade': 4.0,
        }
        low_risk, _, _ = self.predictor.predict(low_features)
        high_risk, _, _ = self.predictor.predict(high_features)
        order = {'None': 0, 'Mild': 1, 'Moderate': 2, 'Elevated': 3}
        self.assertGreater(order[high_risk], order[low_risk])

    def test_lime_explanation_returns_feature_weights(self):
        sample_features = {
            'reading_difficulty': 4.4,
            'writing_difficulty': 4.0,
            'math_difficulty': 1.5,
            'attention_difficulty': 2.0,
            'memory_difficulty': 2.0,
            'social_difficulty': 1.2,
            'age': 9.0,
            'grade': 4.0,
        }
        lime_weights = self.predictor.get_lime_explanation(sample_features)
        self.assertEqual(set(lime_weights.keys()), set(self.predictor.feature_columns))
        self.assertTrue(any(abs(v) > 0.0 for v in lime_weights.values()))

    def test_model_info_contains_benchmarks(self):
        info = self.predictor.get_model_info()
        self.assertIn('benchmark_results', info)
        self.assertIn('RandomForestClassifier', info['benchmark_results'])
        self.assertIn('XGBoostClassifier', info['benchmark_results'])
        self.assertIn('dataset_limitations', info)
        self.assertTrue(bool(info['dataset_limitations']))


if __name__ == '__main__':
    unittest.main()
