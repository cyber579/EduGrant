# EduGrant Machine Learning Service (`ml_service`)

Layanan Machine Learning terpisah (FastAPI + scikit-learn) untuk memprediksi kesesuaian dan kelayakan beasiswa EduGrant berdasarkan profil akademik, semester, kondisi ekonomi, prestasi, keaktifan organisasi, dan kelengkapan berkas aktual.

> **Transparansi Akademik:** Model dilatih pada dataset sintetis edukatif (1.200 sampel, split stratifikasi 70% train / 15% validation / 15% test) sebagai sistem pendukung keputusan. Prediksi ML bersifat informatif dan tidak pernah menggantikan syarat wajib program maupun keputusan resmi panitia.

---

## Menjalankan & Menguji Secara Lokal

```bash
cd ml_service
python -m pip install -r requirements.txt
python dataset_generator.py
python train_model.py
python -m unittest discover -s tests -v
python -m uvicorn app:app --host 127.0.0.1 --port 8000
```

---

## Endpoint API

- `GET /health` — Status layanan dan kesiapan model terlatih (`model_loaded`).
- `GET /model-info` — Laporan evaluasi lengkap perbandingan Logistic Regression, Decision Tree, dan Random Forest.
- `POST /predict` — Prediksi kesesuaian profil mahasiswa terhadap program beasiswa beserta `key_factors`.

---

## Deployment ke Render

Konfigurasi siap pakai tersedia pada `render.yaml` di root repository (`rootDir: ml_service`):

- **Root Directory:** `ml_service`
- **Runtime:** Python `3.12.10`
- **Build Command:** `pip install -r requirements.txt`
- **Start Command:** `uvicorn app:app --host 0.0.0.0 --port $PORT`
- **Health Check Path:** `/health`
- **Environment Variables:**
  - `PYTHON_VERSION`: `3.12.10`
  - `ALLOWED_ORIGINS`: `https://edugrant.allyspace.my.id,https://edugrant-dusky.vercel.app`

Setelah service Render aktif dan mendapatkan URL HTTPS, konfigurasi URL tersebut ke build Flutter Web/Android melalui `--dart-define=ML_API_URL=https://<service-name>.onrender.com` (atau variabel environment `ML_API_URL` di Vercel).
