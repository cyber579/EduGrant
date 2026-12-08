"""
EduGrant Machine Learning — Training & Evaluation Pipeline
Membandingkan Logistic Regression, Decision Tree, dan Random Forest pada dataset EduGrant.
Menggunakan pemisahan Train (70%), Validation (15%), dan Test (15%) secara terstratifikasi
serta 5-Fold Cross-Validation untuk memilih model tanpa data leakage.
"""

import json
from pathlib import Path
import joblib
import pandas as pd
import sklearn
from sklearn.compose import ColumnTransformer
from sklearn.ensemble import RandomForestClassifier
from sklearn.linear_model import LogisticRegression
from sklearn.metrics import (
    accuracy_score,
    confusion_matrix,
    f1_score,
    precision_score,
    recall_score,
    roc_auc_score,
)
from sklearn.model_selection import StratifiedKFold, cross_val_score, train_test_split
from sklearn.pipeline import Pipeline
from sklearn.preprocessing import OneHotEncoder, StandardScaler
from sklearn.tree import DecisionTreeClassifier

NUMERIC_FEATURES = [
    "gpa",
    "semester",
    "parent_income_million",
    "dependents_count",
    "has_achievements",
    "has_organization",
    "doc_completeness_ratio",
    "min_gpa_required",
]
CATEGORICAL_FEATURES = ["program_category"]
TARGET_COL = "eligible_label"


def _compute_metrics(pipe: Pipeline, X_split: pd.DataFrame, y_split: pd.Series) -> dict:
    y_pred = pipe.predict(X_split)
    y_prob = pipe.predict_proba(X_split)[:, 1]
    return {
        "accuracy": round(float(accuracy_score(y_split, y_pred)), 4),
        "precision": round(float(precision_score(y_split, y_pred, zero_division=0)), 4),
        "recall": round(float(recall_score(y_split, y_pred, zero_division=0)), 4),
        "f1": round(float(f1_score(y_split, y_pred, zero_division=0)), 4),
        "roc_auc": round(float(roc_auc_score(y_split, y_prob)), 4),
        "confusion_matrix": confusion_matrix(y_split, y_pred).tolist(),
    }


def _extract_top_features(pipe: Pipeline, top_k: int = 8) -> list[dict]:
    preprocessor: ColumnTransformer = pipe.named_steps["preprocessor"]
    clf = pipe.named_steps["classifier"]
    feature_names = list(preprocessor.get_feature_names_out())

    if hasattr(clf, "feature_importances_"):
        raw_scores = clf.feature_importances_
    elif hasattr(clf, "coef_"):
        raw_scores = abs(clf.coef_[0])
        total = float(raw_scores.sum()) or 1.0
        raw_scores = raw_scores / total
    else:
        return []

    pairs = [
        {"feature": name.replace("num__", "").replace("cat__", ""), "importance": round(float(score), 4)}
        for name, score in zip(feature_names, raw_scores)
    ]
    pairs.sort(key=lambda item: item["importance"], reverse=True)
    return pairs[:top_k]


def main():
    base_dir = Path(__file__).resolve().parent
    data_path = base_dir / "data" / "edugrant_synthetic_eligibility.csv"
    if not data_path.exists():
        raise FileNotFoundError(
            f"Dataset tidak ditemukan di {data_path}. Jalankan dataset_generator.py terlebih dahulu."
        )

    df = pd.read_csv(data_path)
    X = df[NUMERIC_FEATURES + CATEGORICAL_FEATURES]
    y = df[TARGET_COL]

    # Split 70% train, 15% validation (pemilihan model), 15% test (evaluasi akhir tidak bias)
    X_train, X_temp, y_train, y_temp = train_test_split(
        X, y, test_size=0.30, random_state=42, stratify=y
    )
    X_val, X_test, y_val, y_test = train_test_split(
        X_temp, y_temp, test_size=0.50, random_state=42, stratify=y_temp
    )

    preprocessor = ColumnTransformer(
        transformers=[
            ("num", StandardScaler(), NUMERIC_FEATURES),
            ("cat", OneHotEncoder(handle_unknown="ignore"), CATEGORICAL_FEATURES),
        ]
    )

    candidates = {
        "Logistic Regression": LogisticRegression(max_iter=1000, random_state=42),
        "Decision Tree": DecisionTreeClassifier(max_depth=6, min_samples_leaf=8, random_state=42),
        "Random Forest": RandomForestClassifier(
            n_estimators=150, max_depth=8, min_samples_leaf=4, random_state=42
        ),
    }

    cv = StratifiedKFold(n_splits=5, shuffle=True, random_state=42)
    results = {}
    best_name = None
    best_val_f1 = -1.0
    best_pipeline = None

    for name, clf in candidates.items():
        pipe = Pipeline(steps=[("preprocessor", preprocessor), ("classifier", clf)])
        cv_f1 = cross_val_score(pipe, X_train, y_train, cv=cv, scoring="f1")

        pipe.fit(X_train, y_train)
        train_metrics = _compute_metrics(pipe, X_train, y_train)
        val_metrics = _compute_metrics(pipe, X_val, y_val)
        test_metrics = _compute_metrics(pipe, X_test, y_test)

        metrics = {
            "cv_f1_mean": round(float(cv_f1.mean()), 4),
            "cv_f1_std": round(float(cv_f1.std()), 4),
            "train_f1": train_metrics["f1"],
            "val_accuracy": val_metrics["accuracy"],
            "val_f1": val_metrics["f1"],
            "test_accuracy": test_metrics["accuracy"],
            "test_precision": test_metrics["precision"],
            "test_recall": test_metrics["recall"],
            "test_f1": test_metrics["f1"],
            "test_roc_auc": test_metrics["roc_auc"],
            "confusion_matrix": test_metrics["confusion_matrix"],
        }
        results[name] = metrics

        # Pilih model terbaik berdasarkan validation F1 (bukan test F1) untuk mencegah kebocoran evaluasi
        if val_metrics["f1"] > best_val_f1:
            best_val_f1 = val_metrics["f1"]
            best_name = name
            best_pipeline = pipe

    artifacts_dir = base_dir / "artifacts"
    artifacts_dir.mkdir(parents=True, exist_ok=True)

    model_path = artifacts_dir / "edugrant_eligibility_model.joblib"
    joblib.dump(best_pipeline, model_path)

    report = {
        "problem": "Klasifikasi Kelayakan & Prediksi Kecocokan Pendaftar Beasiswa EduGrant",
        "dataset_type": "Synthetic Educational Dataset (1200 records, 70/15/15 stratified train/val/test split)",
        "dataset_limitation": (
            "Dataset dibuat secara sintetis untuk tujuan edukasi karena belum tersedia data historis "
            "produksi yang memadai. Performa model mencerminkan pola dataset sintetis dan bukan perilaku mahasiswa riil."
        ),
        "sklearn_version": sklearn.__version__,
        "total_samples": int(len(df)),
        "train_samples": int(len(X_train)),
        "validation_samples": int(len(X_val)),
        "test_samples": int(len(X_test)),
        "positive_rate": round(float(y.mean()), 4),
        "selected_model": best_name,
        "top_features": _extract_top_features(best_pipeline),
        "models_comparison": results,
    }

    report_path = artifacts_dir / "evaluation_report.json"
    with open(report_path, "w", encoding="utf-8") as f:
        json.dump(report, f, indent=2, ensure_ascii=False)

    print("=== Hasil Evaluasi Model ML EduGrant ===")
    print(json.dumps(report, indent=2, ensure_ascii=False))
    print(f"\nModel terbaik ({best_name}) disimpan ke: {model_path}")


if __name__ == "__main__":
    main()
