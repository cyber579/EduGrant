import json
import sys
import unittest
from pathlib import Path

import joblib
import pandas as pd
from pydantic import ValidationError

ML_DIR = Path(__file__).resolve().parents[1]
if str(ML_DIR) not in sys.path:
    sys.path.insert(0, str(ML_DIR))

import app as ml_app  # noqa: E402
from train_model import CATEGORICAL_FEATURES, NUMERIC_FEATURES, TARGET_COL  # noqa: E402


class TestEduGrantMlService(unittest.TestCase):
    def test_dataset_schema_and_cleanliness(self):
        csv_path = ML_DIR / "data" / "edugrant_synthetic_eligibility.csv"
        self.assertTrue(csv_path.exists())
        df = pd.read_csv(csv_path)
        self.assertEqual(len(df), 1200)
        expected_cols = NUMERIC_FEATURES + CATEGORICAL_FEATURES + [TARGET_COL]
        for col in expected_cols:
            self.assertIn(col, df.columns)
        self.assertEqual(int(df.isna().sum().sum()), 0)

    def test_model_artifact_and_evaluation_report_load(self):
        model_path = ML_DIR / "artifacts" / "edugrant_eligibility_model.joblib"
        report_path = ML_DIR / "artifacts" / "evaluation_report.json"
        self.assertTrue(model_path.exists())
        self.assertTrue(report_path.exists())

        loaded = joblib.load(model_path)
        self.assertTrue(hasattr(loaded, "predict_proba"))

        report = json.loads(report_path.read_text(encoding="utf-8"))
        self.assertIn("selected_model", report)
        self.assertIn("models_comparison", report)
        for algo in ("Logistic Regression", "Decision Tree", "Random Forest"):
            self.assertIn(algo, report["models_comparison"])

    def test_health_and_model_info_endpoints(self):
        health_res = ml_app.health()
        self.assertEqual(health_res["status"], "ok")
        self.assertTrue(health_res["model_loaded"])
        self.assertEqual(health_res["selected_model"], "Random Forest")

        info_res = ml_app.model_info()
        self.assertEqual(info_res["total_samples"], 1200)
        self.assertIn("top_features", info_res)

    def test_predict_eligible_and_ineligible_profiles(self):
        strong_req = ml_app.PredictionRequest(
            gpa=3.82,
            semester=5,
            parent_income_million=2.2,
            dependents_count=3,
            has_achievements=1,
            has_organization=1,
            doc_completeness_ratio=1.0,
            program_category="Akademik",
            min_gpa_required=3.50,
        )
        strong_res = ml_app.predict(strong_req)
        self.assertTrue(strong_res["is_eligible"])
        self.assertGreaterEqual(strong_res["eligibility_probability"], 0.70)
        factors_joined = " | ".join(strong_res["key_factors"])
        self.assertIn("Semester aktif: 5", factors_joined)
        self.assertIn("Ekonomi:", factors_joined)
        self.assertIn("Kelengkapan berkas 100%", factors_joined)
        self.assertIn("prestasi", factors_joined)
        self.assertIn("organisasi", factors_joined)

        weak_req = ml_app.PredictionRequest(
            gpa=2.50,
            semester=5,
            parent_income_million=6.0,
            dependents_count=1,
            has_achievements=0,
            has_organization=0,
            doc_completeness_ratio=0.5,
            program_category="Akademik",
            min_gpa_required=3.50,
        )
        weak_res = ml_app.predict(weak_req)
        self.assertFalse(weak_res["is_eligible"])
        self.assertLess(weak_res["eligibility_probability"], 0.50)

    def test_predict_handles_unseen_program_category_gracefully(self):
        unseen_req = ml_app.PredictionRequest(
            gpa=3.60,
            semester=4,
            parent_income_million=2.8,
            dependents_count=3,
            has_achievements=1,
            has_organization=0,
            doc_completeness_ratio=1.0,
            program_category="Beasiswa Riset Khusus",
            min_gpa_required=3.25,
        )
        res = ml_app.predict(unseen_req)
        self.assertIn("eligibility_probability", res)
        self.assertGreaterEqual(res["eligibility_probability"], 0.0)
        self.assertLessEqual(res["eligibility_probability"], 1.0)

    def test_invalid_inputs_rejected_by_schema(self):
        with self.assertRaises(ValidationError):
            ml_app.PredictionRequest(
                gpa=4.5,
                semester=5,
                parent_income_million=2.0,
                dependents_count=2,
                has_achievements=1,
                has_organization=1,
                doc_completeness_ratio=1.0,
                program_category="Akademik",
                min_gpa_required=3.0,
            )

        with self.assertRaises(ValidationError):
            ml_app.PredictionRequest(
                gpa=3.5,
                semester=0,
                parent_income_million=2.0,
                dependents_count=2,
                has_achievements=1,
                has_organization=1,
                doc_completeness_ratio=1.5,
                program_category="",
                min_gpa_required=3.0,
            )

    def test_cors_allows_production_and_localhost_domains(self):
        origins = ml_app._get_allowed_origins()
        self.assertIn("https://edugrant.allyspace.my.id", origins)
        self.assertIn("https://edugrant-dusky.vercel.app", origins)


if __name__ == "__main__":
    unittest.main()
