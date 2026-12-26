# AI-4C: YOLOv8n v3 Real-Street Training, Gate 1 & Live Docker Gate 2 Report# AI-4C: YOLOv8n v3 Real-Street Training, Gate 1 & Live Docker Gate 2 Report

**Branch:** `feat/ai-4c-v3-street-docker-gate`  
**Date:** 2026-12-26  
**Promotion Decision:** **NO-GO (Safety Hold)** — Retain production `v1` (`ai/models/yolov8n_cleanops_best.pt`, SHA-256 `29a91d937e24da67b7950a4e81ea1cc264b616408a4e24695b97fb19d5685885`, `6,508,458` B).

## 1. DA-6A `TACO_street_v3` Dataset Parity

Built with `scripts/analytics/build_dataset_v3.py --status real` and verified with `scripts/analytics/verify_dataset_v3.py` (exact parity with DA-6A PR #87):

- **Manifest fingerprint:** `9947605a332e166d6237bd2607606924c4c5f38bd8efbb804350a12c699806bf`
- **Verifier checks:** `13/13 PASS` (`pinned_test_isolated: true`, `class_balance_within_2x: true`)
- **Images:** `1,126` (`940 train` = `881 pos / 59 neg`; `186 valid` = `176 pos / 10 neg`)
- **Boxes:** `3,042` (`2,494 train`: Plastic `1,397`, Paper/Cardboard `122`, Glass `202`, Metal `314`, Organic/Trash `459`; `548 valid`)
- **Clean-street negatives:** `69` (`6.13%` ratio; deliberate deviation from 12–15% card target documented in DA-6A)
- **Pinned DA-5B guard:** `190` images excluded via `['sha256', 'source_id', 'phash']`

*Note:* `data/TACO_street_raw/allowlist.json` must be written as a flat JSON list of the `1,353` `batch_N/NNNNNN` keys from `docs/analytics/da6a_v3/street_allowlist.json['photos']` (not symlinked directly to the metadata dict).

## 2. Training Runs (`YOLOv8n @640`, Colab T4)

| Run | SHA-256 | Bytes | Time | Epochs | `v3/valid` mAP@50 | `v3/valid` mAP@50-95 | Notes |
|---|---|---:|---:|---:|---:|---:|---|
| `ai4c_v3_street_n640_ctrl` | `bbf38ade7c354bfda5189a334d3b72a4ad3a778d27b7250ca741dfd71f127378` | `6,501,802` | `1299.5s` | 100 | `0.1848` (peak `0.1903` @ ep 47) | `0.1182` | SGD + `cos_lr`, `cls=0.75`, saved ep 70 |
| `ai4c_v3_street_n640_tuned` | `255ee9d354ec55ee5fe844d40ea28a23b3c69aafc8d79d69b2156804ea22b685` | `6,493,866` | `589.6s` | 38 | `0.1423` | `0.0953` | EarlyStopping halted at ep 38 & saved warmup ep 3 |

## 3. Gate 1 — Audited `test_leakage_free_601` (1,621 instances)

Run with `scripts/analytics/evaluate_model_on_split.py` and `--expect-label-digest 59c1e166610af88696d8feb371e2b7c4c3688943aec1346a36121eefbb9b103a`.  
- **Per-file image hashes:** `601 matched, 0 mismatched`.  
- **Pinned label digest:** Verified (`59c1e166...`).  
- **Note on Gate A/B:** `evaluate_model_on_split.py` compares `--expected-manifest-sha256` against the legacy DA-3 `split_manifest.json` hash (`8462bab7...`) and restricts `--train-fingerprint` to DA-5A (`04778364116b...`). Training provenance for v3 is established via `verify_dataset_v3.py` (`pinned_test_isolated: true`), fingerprint `9947605a...`, checkpoint SHA-256, and `args.yaml`.

| Model | Dataset | mAP@50 | mAP@50-95 | P | R | Plastic | Paper | Glass | Metal | Organic |
|---|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| `v1_repo_640` (prod, leaky) | TACO_clean | **0.5759** | 0.4374 | 0.8900 | 0.4961 | 0.8132 | 0.8712 | 0.0000 | 0.7203 | 0.4746 |
| `v2_run_a_640` (AI-3A) | DA-5A v2 (5,111) | 0.1309 | — | 0.2052 | 0.1952 | 0.3524 | 0.0908 | 0.0005 | 0.1831 | 0.0280 |
| `v2_run_b_960` (@640, AI-3A) | DA-5A v2 (5,111) | 0.1650 | 0.0956 | 0.2176 | 0.2322 | 0.4111 | 0.1434 | 0.0005 | 0.2271 | 0.0428 |
| `v2_run_c_dedup_640` (AI-3A) | DA-5A v2 | 0.1624 | — | 0.2368 | 0.2201 | 0.3780 | 0.2063 | 0.0002 | 0.1741 | 0.0534 |
| `v3_run_a_yolov8n_640` (AI-4B) | DA-5A v2 + HN | 0.1479 | 0.0825 | **0.4590** | 0.1995 | 0.3647 | 0.1445 | 0.0000 | 0.1794 | 0.0512 |
| `v3_run_b_yolov8s_640` (AI-4B) | DA-5A v2 + HN | 0.1613 | 0.0939 | 0.2350 | 0.2138 | 0.3750 | 0.1314 | 0.0007 | 0.2656 | 0.0340 |
| `ai4c_v3_street_n640_ctrl` | DA-6A v3 (940) | **0.0855** | 0.0495 | 0.2057 | 0.1318 | 0.2535 | 0.0357 | 0.0000 | 0.1158 | 0.0227 |
| `ai4c_v3_street_n640_tuned` | DA-6A v3 (940) | **0.0771** | 0.0384 | 0.3415 | 0.1421 | 0.2360 | 0.0681 | 0.0000 | 0.0736 | 0.0078 |

**Confidence sweep on `test_leakage_free_601` (`ctrl`):** `conf=0.20` (F1 `0.2356`, FP/img `0.98`), `conf=0.25` (F1 `0.2328`, FP/img `0.84`), **`conf=0.40` (P `0.4218`, R `0.1530`, F1 `0.2245`, FP/img `0.57`)**, `conf=0.50` (P `0.4622`, FP/img `0.43`). Keep `TAU_DET = 0.40`.

**Why `ctrl` dropped on `test_leakage_free_601` despite `0.1848` (`0.1903` peak) on `v3/valid`:**
1. **5.4× smaller training set:** `940` images / `2,494` boxes vs DA-5A's `5,111` images / `24,237` boxes (only `122` Paper/Cardboard train boxes vs `2,374`).
2. **Class-mapping shift:** `TACO_street_v3` maps `Glass bottle/cup/jar` → `Glass`, whereas Roboflow `test_leakage_free_601` maps only `Broken glass` (15 boxes) → `Glass` and glass bottles → `Plastic`.

## 4. Gate 2 — Live Docker Benchmark (`ai/Dockerfile`, `--memory=1024m`, `imgsz=640`)

Executed live on GitHub Actions (`ubuntu-latest`, run #1, commit `43508cd`) with `ai/benchmark_docker.py --imgsz 640 --memory 1024m --urls ai/urls_benchmark.txt` (`CONF_THRESHOLD=0.25`, `CONFIDENT_THRESHOLD=0.50`).

| Metric | `v1` (`29a91d93...`) | `ai4c_v3_street_n640_ctrl` (`bbf38ade...`) | Gate Target |
|---|---:|---:|---|
| `OOMKilled` | `false` | `false` | `false` |
| Cold start | `8.3 s` | `2.2 s` | — |
| Idle / Peak RAM | `240.6 / 395.3 MiB` | `239.4 / 397.9 MiB` | `<= 1024 MiB` |
| `/detect-url` wall p50 / p95 | `154 / 192 ms` | `146 / 196 ms` | `p95 <= 12000 ms` |
| `/detect` wall p50 / p95 | `63 / 71 ms` | `63 / 69 ms` | — |
| First req / Gate p95 wall | `223 ms` | `210 ms` | `<= 12000 ms` |
| Burst / HTTP 200 / Schema fails | `5/5`, `25/25`, `0` | `5/5`, `25/25`, `0` | all ok |
| Plastic hit | `2/3` (`66.7%`) | `2/3` (`66.7%`) | — |
| Paper/Cardboard hit | `1/1` (`100%`) | `0/1` (`0%`) | — |
| **Glass hit** | **`0/4` (`0%`)** | **`1/4` (`25.0%`)** | first live Glass hit |
| **Metal hit** | `3/6` (`50.0%`) | **`4/6` (`66.7%`)** | +16.7 pp |
| Organic/Trash hit | `0/6` (`0%`) | `0/6` (`0%`) | — |
| **Clean images with 0 boxes** | **`0/5` (`0.0%`)** | **`4/5` (`80.0%`)** | **`>= 80.0%` PASS** |

*(Both benchmark steps & artifact upload passed cleanly; the optional `Print summary outputs` shell step returned exit code 1 because no `.md` files existed in `bench_v1/` or `bench_v3_ctrl/`.)*

## 5. Verification & Decision

- `python scripts/analytics/evaluate_model_on_split.py --help` → exit `0`
- `pytest -q ai/tests --tb=short` → **`171 passed in 7.18s`**
- `ai/models/yolov8n_cleanops_best.pt` SHA-256 unchanged: `29a91d937e24da67b7950a4e81ea1cc264b616408a4e24695b97fb19d5685885`
- `ai/inference/`, `backend/`, and `frontend/` untouched.
- `ai/training/cleanops_yolov8_v3_training.ipynb` verified free of Windows `C:\` paths (`0 hits`).

**Final Verdict: `NO-GO` — Safety Hold.** Real-street training with DA-6A negatives delivered a major real-world false-positive breakthrough (`80.0%` clean zero-box vs `0.0%` for `v1`) and the first live Docker `Glass` detection (`1/4` vs `0/4`). However, Gate 1 (`mAP@50 = 0.0855` vs `> 0.58`, `Glass AP@50 = 0.0000`, `Organic/Trash recall = 0.0167`) failed, so `v1` stays in production. **Recommended next step:** combine DA-6A real-street negatives and unified Glass mapping with a larger, balanced multi-source corpus (especially Paper/Cardboard & Organic/Trash), and disable early warmup-epoch stopping.

**Branch:** `feat/ai-4c-v3-street-docker-gate`  
**Date:** 2026-12-26  
**Promotion Decision:** **NO-GO (Safety Hold)** — Retain production `v1` (`ai/models/yolov8n_cleanops_best.pt`, SHA-256 `29a91d937e24da67b7950a4e81ea1cc264b616408a4e24695b97fb19d5685885`, `6,508,458` B).

## 1. DA-6A `TACO_street_v3` Dataset Parity

Built with `scripts/analytics/build_dataset_v3.py --status real` and verified with `scripts/analytics/verify_dataset_v3.py` (exact parity with DA-6A PR #87):

- **Manifest fingerprint:** `9947605a332e166d6237bd2607606924c4c5f38bd8efbb804350a12c699806bf`
- **Verifier checks:** `13/13 PASS` (`pinned_test_isolated: true`, `class_balance_within_2x: true`)
- **Images:** `1,126` (`940 train` = `881 pos / 59 neg`; `186 valid` = `176 pos / 10 neg`)
- **Boxes:** `3,042` (`2,494 train`: Plastic `1,397`, Paper/Cardboard `122`, Glass `202`, Metal `314`, Organic/Trash `459`; `548 valid`)
- **Clean-street negatives:** `69` (`6.13%` ratio; deliberate deviation from 12–15% card target documented in DA-6A)
- **Pinned DA-5B guard:** `190` images excluded via `['sha256', 'source_id', 'phash']`

*Note:* `data/TACO_street_raw/allowlist.json` must be written as a flat JSON list of the `1,353` `batch_N/NNNNNN` keys from `docs/analytics/da6a_v3/street_allowlist.json['photos']` (not symlinked directly to the metadata dict).

## 2. Training Runs (`YOLOv8n @640`, Colab T4)

| Run | SHA-256 | Bytes | Time | Epochs | `v3/valid` mAP@50 | `v3/valid` mAP@50-95 | Notes |
|---|---|---:|---:|---:|---:|---:|---|
| `ai4c_v3_street_n640_ctrl` | `bbf38ade7c354bfda5189a334d3b72a4ad3a778d27b7250ca741dfd71f127378` | `6,501,802` | `1299.5s` | 100 | `0.1848` (peak `0.1903` @ ep 47) | `0.1182` | SGD + `cos_lr`, `cls=0.75`, saved ep 70 |
| `ai4c_v3_street_n640_tuned` | `255ee9d354ec55ee5fe844d40ea28a23b3c69aafc8d79d69b2156804ea22b685` | `6,493,866` | `589.6s` | 38 | `0.1423` | `0.0953` | EarlyStopping halted at ep 38 & saved warmup ep 3 |

## 3. Gate 1 — Audited `test_leakage_free_601` (1,621 instances)

Run with `scripts/analytics/evaluate_model_on_split.py` and `--expect-label-digest 59c1e166610af88696d8feb371e2b7c4c3688943aec1346a36121eefbb9b103a`.  
- **Per-file image hashes:** `601 matched, 0 mismatched`.  
- **Pinned label digest:** Verified (`59c1e166...`).  
- **Note on Gate A/B:** `evaluate_model_on_split.py` compares `--expected-manifest-sha256` against the legacy DA-3 `split_manifest.json` hash (`8462bab7...`) and restricts `--train-fingerprint` to DA-5A (`04778364116b...`). Training provenance for v3 is established via `verify_dataset_v3.py` (`pinned_test_isolated: true`), fingerprint `9947605a...`, checkpoint SHA-256, and `args.yaml`.

| Model | Dataset | mAP@50 | mAP@50-95 | P | R | Plastic | Paper | Glass | Metal | Organic |
|---|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| `v1_repo_640` (prod, leaky) | TACO_clean | **0.5759** | 0.4374 | 0.8900 | 0.4961 | 0.8132 | 0.8712 | 0.0000 | 0.7203 | 0.4746 |
| `v2_run_a_640` (AI-3A) | DA-5A v2 (5,111) | 0.1309 | — | 0.2052 | 0.1952 | 0.3524 | 0.0908 | 0.0005 | 0.1831 | 0.0280 |
| `v2_run_b_960` (@640, AI-3A) | DA-5A v2 (5,111) | 0.1650 | 0.0956 | 0.2176 | 0.2322 | 0.4111 | 0.1434 | 0.0005 | 0.2271 | 0.0428 |
| `v2_run_c_dedup_640` (AI-3A) | DA-5A v2 | 0.1624 | — | 0.2368 | 0.2201 | 0.3780 | 0.2063 | 0.0002 | 0.1741 | 0.0534 |
| `v3_run_a_yolov8n_640` (AI-4B) | DA-5A v2 + HN | 0.1479 | 0.0825 | **0.4590** | 0.1995 | 0.3647 | 0.1445 | 0.0000 | 0.1794 | 0.0512 |
| `v3_run_b_yolov8s_640` (AI-4B) | DA-5A v2 + HN | 0.1613 | 0.0939 | 0.2350 | 0.2138 | 0.3750 | 0.1314 | 0.0007 | 0.2656 | 0.0340 |
| `ai4c_v3_street_n640_ctrl` | DA-6A v3 (940) | **0.0855** | 0.0495 | 0.2057 | 0.1318 | 0.2535 | 0.0357 | 0.0000 | 0.1158 | 0.0227 |
| `ai4c_v3_street_n640_tuned` | DA-6A v3 (940) | **0.0771** | 0.0384 | 0.3415 | 0.1421 | 0.2360 | 0.0681 | 0.0000 | 0.0736 | 0.0078 |

**Confidence sweep on `test_leakage_free_601` (`ctrl`):** `conf=0.20` (F1 `0.2356`, FP/img `0.98`), `conf=0.25` (F1 `0.2328`, FP/img `0.84`), **`conf=0.40` (P `0.4218`, R `0.1530`, F1 `0.2245`, FP/img `0.57`)**, `conf=0.50` (P `0.4622`, FP/img `0.43`). Keep `TAU_DET = 0.40`.

**Why `ctrl` dropped on `test_leakage_free_601` despite `0.1848` (`0.1903` peak) on `v3/valid`:**
1. **5.4× smaller training set:** `940` images / `2,494` boxes vs DA-5A's `5,111` images / `24,237` boxes (only `122` Paper/Cardboard train boxes vs `2,374`).
2. **Class-mapping shift:** `TACO_street_v3` maps `Glass bottle/cup/jar` → `Glass`, whereas Roboflow `test_leakage_free_601` maps only `Broken glass` (15 boxes) → `Glass` and glass bottles → `Plastic`.

## 4. Gate 2 — Live Docker Benchmark (`ai/Dockerfile`, `--memory=1024m`, `imgsz=640`)

Executed live on GitHub Actions (`ubuntu-latest`, run #1, commit `43508cd`) with `ai/benchmark_docker.py --imgsz 640 --memory 1024m --urls ai/urls_benchmark.txt` (`CONF_THRESHOLD=0.25`, `CONFIDENT_THRESHOLD=0.50`).

| Metric | `v1` (`29a91d93...`) | `ai4c_v3_street_n640_ctrl` (`bbf38ade...`) | Gate Target |
|---|---:|---:|---|
| `OOMKilled` | `false` | `false` | `false` |
| Cold start | `8.3 s` | `2.2 s` | — |
| Idle / Peak RAM | `240.6 / 395.3 MiB` | `239.4 / 397.9 MiB` | `<= 1024 MiB` |
| `/detect-url` wall p50 / p95 | `154 / 192 ms` | `146 / 196 ms` | `p95 <= 12000 ms` |
| `/detect` wall p50 / p95 | `63 / 71 ms` | `63 / 69 ms` | — |
| First req / Gate p95 wall | `223 ms` | `210 ms` | `<= 12000 ms` |
| Burst / HTTP 200 / Schema fails | `5/5`, `25/25`, `0` | `5/5`, `25/25`, `0` | all ok |
| Plastic hit | `2/3` (`66.7%`) | `2/3` (`66.7%`) | — |
| Paper/Cardboard hit | `1/1` (`100%`) | `0/1` (`0%`) | — |
| **Glass hit** | **`0/4` (`0%`)** | **`1/4` (`25.0%`)** | first live Glass hit |
| **Metal hit** | `3/6` (`50.0%`) | **`4/6` (`66.7%`)** | +16.7 pp |
| Organic/Trash hit | `0/6` (`0%`) | `0/6` (`0%`) | — |
| **Clean images with 0 boxes** | **`0/5` (`0.0%`)** | **`4/5` (`80.0%`)** | **`>= 80.0%` PASS** |

*(Both benchmark steps & artifact upload passed cleanly; the optional `Print summary outputs` shell step returned exit code 1 because no `.md` files existed in `bench_v1/` or `bench_v3_ctrl/`.)*

## 5. Verification & Decision

- `python scripts/analytics/evaluate_model_on_split.py --help` → exit `0`
- `pytest -q ai/tests --tb=short` → **`171 passed in 7.18s`**
- `ai/models/yolov8n_cleanops_best.pt` SHA-256 unchanged: `29a91d937e24da67b7950a4e81ea1cc264b616408a4e24695b97fb19d5685885`
- `ai/inference/`, `backend/`, and `frontend/` untouched.
- `ai/training/cleanops_yolov8_v3_training.ipynb` verified free of Windows `C:\` paths (`0 hits`).

**Final Verdict: `NO-GO` — Safety Hold.** Real-street training with DA-6A negatives delivered a major real-world false-positive breakthrough (`80.0%` clean zero-box vs `0.0%` for `v1`) and the first live Docker `Glass` detection (`1/4` vs `0/4`). However, Gate 1 (`mAP@50 = 0.0855` vs `> 0.58`, `Glass AP@50 = 0.0000`, `Organic/Trash recall = 0.0167`) failed, so `v1` stays in production. **Recommended next step:** combine DA-6A real-street negatives and unified Glass mapping with a larger, balanced multi-source corpus (especially Paper/Cardboard & Organic/Trash), and disable early warmup-epoch stopping.
