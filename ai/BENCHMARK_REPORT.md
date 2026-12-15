# AI-1B: Real-Weight Docker Inference Test, 1 GB RAM Benchmark & Dataset Handoff

- **Date:** 15 Dec 2026
- **Author:** Menna (compiled & verified with Team Lead review from `docker.zip` + `PR #25` evidence)
- **Model:** `ai/models/yolov8n_cleanops_best.pt` (YOLOv8n, 5 classes from `ai/cleanops_data.yaml`: `0: Plastic`, `1: Paper/Cardboard`, `2: Glass`, `3: Metal`, `4: Organic/Trash`)
- **Validation metrics (`ai/models/metrics.json`):** `mAP50 = 0.3916`, `mAP50-95 = 0.2748`, `precision = 0.5049`, `recall = 0.3935`

---

## 1. Summary

| Check | Result | Evidence |
|---|---|---|
| `ai/Dockerfile` builds & runs with 1 GiB cap (`cleanops-ai:bench`) | **PASS** (Up 12 min, port `8001->8000`) | [`docker_running.png`](./benchmark_assets/docker_running.png) |
| Cold start until `GET /health` == 200 | **6.87 s** | [`cold_start.png`](./benchmark_assets/cold_start.png) |
| `GET /health` model & class verification | **200 OK** (`model_loaded: true`, `yolov8n_cleanops_best.pt`, all 5 classes) | [`health_check.png`](./benchmark_assets/health_check.png) |
| Container RAM under inference (vs `1024m` EC2 cap) | **348.2 MiB / 1 GiB (34.00%)** — ~675.8 MiB headroom | [`docker_ram_after_inference.png`](./benchmark_assets/docker_ram_after_inference.png) |
| Real-weights pytest inside Python 3.12 container | **1 passed in 5.69 s** | [`docker_real_weights_test.png`](./benchmark_assets/docker_real_weights_test.png) |
| Full AI `pytest` suite | **146 passed in 11.89 s** | [`ai_tests.png`](./benchmark_assets/ai_tests.png) |
| Real TACO image `POST /api/v1/detect` in container | **200 OK** in `161.8 ms` total (`148.2 ms` inference, 2 `Plastic` detections, severity `2.03 LOW`) | [`real_inference.png`](./benchmark_assets/real_inference.png) |
| HTTPS `POST /api/v1/detect-url` (25-image 5-class benchmark) | **25 / 25 returned HTTP 200** (see Section 4 — local CPU run at `a791285`) | [`docs/qa/ai_real_street_benchmark.md`](../docs/qa/ai_real_street_benchmark.md) |
| Dataset hand-off for Data Analysis | Audited in `DA-1` & `DA-3` (`docs/analytics/`); shared Drive URL pending direct link insertion if still needed | Section 6 |

---

## 2. Docker Execution Results (`cleanops-ai:bench`, 1 GiB Limit)

Measured from Menna's local Docker Desktop container (`cleanops-ai:bench`, mapped `8001->8000` with 1 GiB limit matching `deploy/docker-compose.aws.yml` `mem_limit: 1024m`):

- **Cold start (`docker run` to healthy):** **6.87 seconds**
- **Health endpoint response (`GET http://localhost:8001/health`):**
  ```json
  {
    "status": "ok",
    "model_loaded": true,
    "model_file": "yolov8n_cleanops_best.pt",
    "classes": ["Plastic", "Paper/Cardboard", "Glass", "Metal", "Organic/Trash"],
    "api_version": "1.0.0",
    "detail": null
  }
  ```
- **Memory footprint (`docker stats` after inference):** **`348.2 MiB / 1 GiB` (`34.00%`)**, 32 PIDs — well inside EC2 `t3.small` memory headroom alongside Spring Boot (`768m`) and Caddy (`128m`).
- **Real TACO sample inference (`POST /api/v1/detect`):**
  - HTTP `200`, total client round-trip `0.161761 s` (`161.8 ms`), model `inference_ms: 148.2`
  - Detections (`2`): `Plastic` (`0.7652`) and `Plastic` (`0.6178`), severity `score: 2.03` (`LOW`).

---

## 3. Pytest Verification Inside & Outside Container

- **Inside Python 3.12 Docker container:** `1 passed, 1 warning in 5.69s` ([`docker_real_weights_test.png`](./benchmark_assets/docker_real_weights_test.png))
- **Full suite:** `146 passed, 1 warning in 11.89s` ([`ai_tests.png`](./benchmark_assets/ai_tests.png))

---

## 4. HTTPS `/api/v1/detect-url` Multi-Class Latency Reference

From the verified 25-image outdoor litter HTTPS benchmark on `yolov8n_cleanops_best.pt` ([`docs/qa/ai_real_street_benchmark.md`](../docs/qa/ai_real_street_benchmark.md), local CPU service at revision `a791285`, 5 images per CleanOps class from TACO/OpenLitterMap):

- **HTTP 200 completion:** `25 / 25` (`0` failures, `25 / 25` under 15 s)
- **Model `inference_ms`:** mean **`157.8 ms`** (consistent with the Docker container's `148.2 ms` measurement)
- **End-to-end round trip (includes remote HTTPS image download):**
  - Mean: **`3272.6 ms`**
  - p95: **`6455.7 ms`**
  - Max: **`13639.0 ms`**

*Note: Menna's Docker screenshots tested `POST /api/v1/detect` directly on local TACO test imagery rather than re-running the remote HTTPS URLs inside `cleanops-ai:bench`. Running `python ai/benchmark_docker.py --no-docker --base-url http://127.0.0.1:8000 --urls <urls.txt>` inside EC2 or Docker is optional if per-container `OOMKilled` telemetry is needed later.*

---

## 5. Spring Boot HTTP Timeouts (`ai-integration`)

Configured in `docs/LLD/15_Security_Implementation_and_Config/application-security-spec.yml`:
- `connectTimeout`: **`2000 ms`** (3000 ms max over internal Docker bridge `http://ai:8000`)
- `readTimeout`: **`12000 ms`** (covers `1.8x` the `6455.7 ms` p95 HTTPS fetch + inference; bump to `15000 ms` only if Firebase Storage region is cross-continent)

---

## 6. Dataset Hand-Off Summary (`TACO_clean`)

- **Class order (`ai/cleanops_data.yaml`):** `0: Plastic`, `1: Paper/Cardboard`, `2: Glass`, `3: Metal`, `4: Organic/Trash` *(verified matching `GET /health`)*
- **Training notebook baseline (`ai/training/cleanops_yolov8_training.ipynb`):** `train: 4,817`, `valid: 580`, `test: 607` (`6,004` images / `18,434` boxes)
- **DA-1 & DA-3 Data Analysis audit (`docs/analytics/`):** Completed and approved on `main` — leakage-free grouped rebuild holds `4,801 / 602 / 601` images (`docs/analytics/split_verification.json`).
- **Shared Drive Link:** *Not attached in `PR #25` / `docker.zip`; Data Analysis (`DA-1`–`DA-3`) already completed its full audit directly against the shared `TACO_clean` Drive folder.*
