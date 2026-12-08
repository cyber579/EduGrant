"""
EduGrant Machine Learning Inference Service (FastAPI + scikit-learn)
Menyediakan endpoint prediksi kelayakan & kecocokan beasiswa untuk aplikasi Flutter & Web.
"""

import json
import os
from pathlib import Path
import joblib
import pandas as pd
from fastapi import FastAPI, HTTPException
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel, Field

BASE_DIR = Path(__file__).resolve().parent
MODEL_PATH = BASE_DIR / "artifacts" / "edugrant_eligibility_model.joblib"
REPORT_PATH = BASE_DIR / "artifacts" / "evaluation_report.json"

DEFAULT_ALLOWED_ORIGINS = [
    "https://edugrant.allyspace.my.id",
    "https://edugrant-dusky.vercel.app",
]


def _get_allowed_origins() -> list[str]:
    env_origins = os.getenv("ALLOWED_ORIGINS", "").strip()
    if not env_origins:
        return DEFAULT_ALLOWED_ORIGINS
    return [origin.strip() for origin in env_origins.split(",") if origin.strip()]


app = FastAPI(
    title="EduGrant ML Eligibility Service",
    description="API inferensi Machine Learning (scikit-learn) untuk prediksi kelayakan & rekomendasi beasiswa EduGrant.",
    version="1.1.0",
)

app.add_middleware(
    CORSMiddleware,
    allow_origins=_get_allowed_origins(),
    allow_origin_regex=r"^https?://(localhost|127\.0\.0\.1)(:\d+)?$",
    allow_credentials=False,
    allow_methods=["GET", "POST", "OPTIONS"],
    allow_headers=["*"],
)

model_pipeline = joblib.load(MODEL_PATH) if MODEL_PATH.exists() else None
evaluation_report = (
    json.loads(REPORT_PATH.read_text(encoding="utf-8")) if REPORT_PATH.exists() else {}
)


class PredictionRequest(BaseModel):
    gpa: float = Field(..., ge=0.0, le=4.0)
    semester: int = Field(..., ge=1, le=14)
    parent_income_million: float = Field(..., ge=0.0, le=100.0)
    dependents_count: int = Field(..., ge=1, le=20)
    has_achievements: int = Field(..., ge=0, le=1)
    has_organization: int = Field(..., ge=0, le=1)
    doc_completeness_ratio: float = Field(..., ge=0.0, le=1.0)
    program_category: str = Field(..., min_length=1, max_length=100)
    min_gpa_required: float = Field(default=3.0, ge=0.0, le=4.0)


def _build_key_factors(req: PredictionRequest) -> list[str]:
    factors: list[str] = []

    if req.gpa >= req.min_gpa_required:
        factors.append(f"IPK {req.gpa:.2f} >= batas {req.min_gpa_required:.2f}")
    else:
        factors.append(f"IPK {req.gpa:.2f} < batas {req.min_gpa_required:.2f}")

    factors.append(f"Semester aktif: {req.semester}")

    income_per_cap = req.parent_income_million / max(req.dependents_count, 1)
    factors.append(
        f"Ekonomi: penghasilan Rp {req.parent_income_million:.2f} jt/bln, "
        f"{req.dependents_count} tanggungan (Rp {income_per_cap:.2f} jt/orang)"
    )

    pct = req.doc_completeness_ratio * 100
    if req.doc_completeness_ratio >= 1.0:
        factors.append("Kelengkapan berkas 100%")
    elif req.doc_completeness_ratio >= 0.75:
        factors.append(f"Kelengkapan berkas {pct:.0f}% (cukup memadai)")
    else:
        factors.append(f"Kelengkapan berkas {pct:.0f}% (perlu dilengkapi)")

    factors.append(
        "Memiliki catatan prestasi" if req.has_achievements == 1 else "Belum ada catatan prestasi"
    )
    factors.append(
        "Aktif di organisasi" if req.has_organization == 1 else "Belum ada riwayat organisasi"
    )

    return factors


@app.get("/health")
def health():
    return {
        "status": "ok" if model_pipeline is not None else "degraded",
        "model_loaded": model_pipeline is not None,
        "selected_model": evaluation_report.get("selected_model", "Not trained"),
        "version": app.version,
    }


@app.get("/model-info")
def model_info():
    if not evaluation_report:
        raise HTTPException(status_code=404, detail="Evaluation report belum tersedia.")
    return evaluation_report


@app.post("/predict")
def predict(req: PredictionRequest):
    if model_pipeline is None:
        raise HTTPException(
            status_code=503,
            detail="Model ML belum dilatih. Jalankan train_model.py terlebih dahulu.",
        )

    input_df = pd.DataFrame(
        [
            {
                "gpa": req.gpa,
                "semester": req.semester,
                "parent_income_million": req.parent_income_million,
                "dependents_count": req.dependents_count,
                "has_achievements": req.has_achievements,
                "has_organization": req.has_organization,
                "doc_completeness_ratio": req.doc_completeness_ratio,
                "program_category": req.program_category.strip(),
                "min_gpa_required": req.min_gpa_required,
            }
        ]
    )

    pred = int(model_pipeline.predict(input_df)[0])
    prob = float(model_pipeline.predict_proba(input_df)[0][1])

    if prob >= 0.75:
        tier = "Sangat Direkomendasikan"
    elif prob >= 0.50:
        tier = "Berpeluang Layak"
    else:
        tier = "Risiko Tidak Memenuhi Syarat"

    return {
        "is_eligible": bool(pred == 1),
        "eligibility_probability": round(prob, 4),
        "recommendation_tier": tier,
        "algorithm": evaluation_report.get("selected_model", "Random Forest"),
        "dataset_note": (
            "Model dilatih pada dataset sintetis edukatif (1.200 sampel) sebagai sistem pendukung "
            "keputusan; bukan pengganti syarat wajib program maupun verifikasi resmi panitia."
        ),
        "key_factors": _build_key_factors(req),
    }
