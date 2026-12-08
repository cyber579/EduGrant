"""
EduGrant Machine Learning — Synthetic Educational Dataset Generator

PENTING (Transparansi Akademik):
Dataset ini adalah dataset sintetis edukatif yang dibuat untuk pelatihan dan evaluasi
model Machine Learning karena proyek EduGrant belum memiliki data historis seleksi
mahasiswa produksi dalam jumlah memadai. Data ini TIDAK diklaim sebagai data riil mahasiswa.
"""

from pathlib import Path
import numpy as np
import pandas as pd


def generate_synthetic_dataset(n_samples: int = 1200, seed: int = 42) -> pd.DataFrame:
    rng = np.random.default_rng(seed)

    categories = ["Akademik", "Bantuan Finansial", "Talenta & Inovasi"]
    cat_choices = rng.choice(categories, size=n_samples, p=[0.4, 0.35, 0.25])

    min_gpa_map = {
        "Akademik": 3.50,
        "Bantuan Finansial": 2.75,
        "Talenta & Inovasi": 3.00,
    }

    rows = []
    for cat in cat_choices:
        min_gpa = min_gpa_map[cat]
        gpa = np.round(np.clip(rng.normal(3.35, 0.42), 2.00, 4.00), 2)
        semester = int(rng.integers(1, 9))
        parent_income_million = np.round(np.clip(rng.lognormal(mean=1.35, sigma=0.65), 0.7, 16.0), 2)
        dependents_count = int(rng.integers(1, 7))
        has_achievements = int(rng.random() < (0.65 if cat == "Talenta & Inovasi" else 0.45))
        has_organization = int(rng.random() < 0.55)
        doc_completeness_ratio = float(rng.choice([0.50, 0.75, 1.00], p=[0.12, 0.23, 0.65]))

        # Hitung skor komposit berbasis kriteria program + noise realistis
        gpa_margin = gpa - min_gpa
        if cat == "Akademik":
            latent = (
                2.6 * gpa_margin
                + 0.45 * has_achievements
                + 0.25 * has_organization
                + 1.6 * (doc_completeness_ratio - 0.85)
                - (0.45 if semester < 3 or semester > 7 else 0.0)
            )
        elif cat == "Bantuan Finansial":
            income_per_cap = parent_income_million / dependents_count
            latent = (
                1.4 * gpa_margin
                + 0.8 * (1.2 - income_per_cap)
                + 0.2 * has_organization
                + 1.6 * (doc_completeness_ratio - 0.85)
            )
        else:  # Talenta & Inovasi
            latent = (
                1.3 * gpa_margin
                + 1.15 * has_achievements
                + 0.4 * has_organization
                + 1.5 * (doc_completeness_ratio - 0.85)
                - (0.35 if semester > 6 else 0.0)
            )

        # Tambahkan noise kecil agar batas keputusan tidak deterministik 100%
        latent += rng.normal(0, 0.35)
        prob = 1.0 / (1.0 + np.exp(-3.2 * latent))
        eligible_label = int(rng.random() < prob)

        # Aturan keras dokumen tidak lengkap atau IPK jauh di bawah batas
        if doc_completeness_ratio < 0.75 or gpa < (min_gpa - 0.35):
            eligible_label = 0

        rows.append(
            {
                "gpa": gpa,
                "semester": semester,
                "parent_income_million": parent_income_million,
                "dependents_count": dependents_count,
                "has_achievements": has_achievements,
                "has_organization": has_organization,
                "doc_completeness_ratio": doc_completeness_ratio,
                "program_category": cat,
                "min_gpa_required": min_gpa,
                "eligible_label": eligible_label,
            }
        )

    return pd.DataFrame(rows)


if __name__ == "__main__":
    out_dir = Path(__file__).resolve().parent / "data"
    out_dir.mkdir(parents=True, exist_ok=True)
    out_path = out_dir / "edugrant_synthetic_eligibility.csv"

    df = generate_synthetic_dataset()
    df.to_csv(out_path, index=False)
    print(f"Dataset sintetis tersimpan di {out_path} ({len(df)} baris).")
    print("Distribusi label (eligible_label):")
    print(df["eligible_label"].value_counts().to_dict())
