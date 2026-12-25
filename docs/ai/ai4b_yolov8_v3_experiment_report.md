# AI-4B — YOLOv8 v3 Street Training & Dual Promotion Gates Report

## Decision
**Production Safety Hold — `v1` Retained Unchanged.**
Current production checkpoint `ai/models/yolov8n_cleanops_best.pt`
(`29a91d937e24da67b7950a4e81ea1cc264b616408a4e24695b97fb19d5685885`, `6,508,458` bytes)
is **NOT overwritten**, because neither v3 candidate passed the accuracy promotion gates on the
untouched `test_leakage_free_601` split (and `[DA-6A]` `ai/cleanops_data_v3.yaml` is not yet merged).

## Training Configuration & Data Ablation
- **Base data:** DA-5A `TACO_clean_v2` (manifest SHA-256 `5a02c3991a8f745b9ed06e884309d7a62f6cfa7600b57eb94b126e446e2328c6`, `passed: true`).
- **Hard-negative ablation (`train` only, zero leakage):** `1613` unique positive images + `251` empty box-free crops = **`1864` images (`13.47%` empty)**. `valid` (`602`) and `test` (`601`) are untouched.
- **Resolution & recipe:** `imgsz=640`, `SGD`, `lr0=0.01`, `lrf=0.01`, `cos_lr=True`, `warmup_epochs=3.0`, `cls=0.75`, `box=7.5`, `mixup=0.1`, `erasing=0.4`, `degrees=10`, `copy_paste=0.1` *(note: Ultralytics `copy_paste` requires segmentation masks and is a no-op on bbox-only `TACO_clean_v2` until `[DA-6A]` supplies masks)*.
- **Candidates trained from COCO-pretrained weights** (to avoid contaminating `test_leakage_free_601` with leaky `v1` weights):
  - **Run A (`v3_run_a_yolov8n_640`):** `yolov8n.pt` (`6,508,778` bytes, SHA-256 `8d350314ef708b3c356e778a4151792510df853854ccfd0876009bf6feb468f4`)
  - **Run B (`v3_run_b_yolov8s_640`):** `yolov8s.pt` (`22,523,306` bytes, SHA-256 `c49881bb558437b7c602e26b3aa3152c0aa6df43306bea3b2d4799250dab95f8`)

## Gate 1 — Accuracy & Leakage (`evaluate_model_on_split.py`, `test_leakage_free_601`)
| Model | mAP@50 (`>0.58`) | mAP@50-95 | P | R | Plastic | Paper/Cardboard | Glass AP@50 (`>=0.25`) | Metal | Organic AP@50 | Organic R (`>=0.45`) | Gate |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---|
| `v1_repo_640` (kept; leaky train) | 0.5759 | 0.4374 | 0.8900 | 0.4961 | 0.8132 | 0.8712 | 0.0000 | 0.7203 | 0.4746 | 0.3287 | BASELINE |
| `v2_run_a_640` (DA-5A control) | 0.1309 | 0.0877 | 0.2052 | 0.1952 | 0.3524 | 0.0908 | 0.0005 | 0.1831 | 0.0280 | — | HOLD |
| `v2_run_b_960` (eval@640) | 0.1650 | 0.0956 | 0.2176 | 0.2322 | 0.4111 | 0.1434 | 0.0005 | 0.2271 | 0.0428 | — | HOLD |
| `v2_run_c_dedup_640` | 0.1624 | 0.0928 | 0.2368 | 0.2201 | 0.3780 | 0.2063 | 0.0002 | 0.1741 | 0.0534 | — | HOLD |
| `v3_run_a_yolov8n_640` | 0.1479 | 0.0825 | **0.4590** | 0.1995 | 0.3647 | 0.1445 | 0.0000 | 0.1794 | 0.0512 | 0.1003 | FAIL |
| `v3_run_b_yolov8s_640` | 0.1613 | 0.0939 | 0.2350 | 0.2138 | 0.3750 | 0.1314 | 0.0007 | **0.2656** | 0.0340 | 0.1031 | FAIL |

## Gate 2 — EC2 Container Readiness (`benchmark_docker.py --imgsz 640`, `--memory=1024m`)
| Candidate | Size (MB) | Colab CPU p95 ms (`<=12000`) | Docker `OOMKilled` (`false`) | Docker `clean_zero_box_pct` (`>=80.0%`) | Status |
|---|---:|---:|---|---|---|
| `v3_run_a_yolov8n_640` | 6.51 | 152.0 | PENDING (Docker host required) | PENDING (Docker host required) | Run `ai/benchmark_docker.py --imgsz 640 --weights ai/models/candidates/v3_run_a_yolov8n_640.pt` |
| `v3_run_b_yolov8s_640` | 22.52 | 507.5 | PENDING (Docker host required) | PENDING (Docker host required) | Run `ai/benchmark_docker.py --imgsz 640 --weights ai/models/candidates/v3_run_b_yolov8s_640.pt` |

*Note: Google Colab does not provide a Docker daemon, so `OOMKilled` under `--memory=1024m` and `clean_zero_box_pct` against the team's 5 clean-street photos must be recorded on a Docker-capable host once candidates are pulled from Drive backup (`/MyDrive/cleanops/ai4b_v3/`).*

## Key Takeaways
1. **Hard negatives doubled precision on `YOLOv8n`:** Raising empty backgrounds from `2.9%` to `13.47%` lifted precision from `0.2368` (`v2_run_c_dedup_640`) to **`0.4590`** (`v3_run_a_yolov8n_640`) at `152 ms` CPU p95.
2. **Capacity scaling alone does not break the ceiling:** `YOLOv8s` (`22.52 MB`, `508 ms` CPU p95 — 3.3x slower than `YOLOv8n`) lifted `Metal` (`0.1794 -> 0.2656`) and `mAP@50` (`0.1479 -> 0.1613`), but lowered precision (`0.4590 -> 0.2350`) and still hit the `~0.16` ceiling of the ~265 unique TACO source photos.
3. **Next step:** Re-run the exact same notebook on Meray's `[DA-6A]` (`ai/cleanops_data_v3.yaml`) with genuinely new outdoor `Glass` / `Organic/Trash` photos, full-frame clean-street hard negatives, and polygon masks for `copy_paste`, then run `ai/benchmark_docker.py --imgsz 640`.

## Verification
- `python scripts/analytics/evaluate_model_on_split.py --help`: exit code `0`
- `pytest -q ai/tests --tb=short`: **`165 passed in 7.74s`**
- Runtime code untouched: `ai/inference/`, `backend/`, `frontend/` unmodified.
- Production weights untouched: `ai/models/yolov8n_cleanops_best.pt` retained as `v1`.
