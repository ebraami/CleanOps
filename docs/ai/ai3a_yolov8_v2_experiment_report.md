# AI-3A — YOLOv8 v2 Leakage-Free Experiments (DA-5A) Report

## Decision
**Production Safety Hold:** Current production weights `ai/models/yolov8n_cleanops_best.pt`
(`29a91d937e24da67b7950a4e81ea1cc264b616408a4e24695b97fb19d5685885`, `6,508,458` bytes)
are **retained unchanged** to prevent production regression (consistent with PR #44 criteria).

## Dataset Verification
- Rebuilt `TACO_clean_v2` (DA-5A) from the 18-class TACO export (`4817/580/607` via `clean_taco.py` -> `5111 train (150 bg) / 602 valid / 601 test`).
- `scripts/analytics/verify_dataset_v2.py`: **`passed: true`**, manifest SHA-256: `5a02c3991a8f745b9ed06e884309d7a62f6cfa7600b57eb94b126e446e2328c6`.

## Results on Identical Untouched `test_leakage_free_601` (1,621 instances)
| Model | VAL 602 mAP@50 | TEST 601 mAP@50 | TEST mAP@50-95 | P | R | Plastic | Paper/Cardboard | Glass* | Metal | Organic/Trash |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| `v1_repo_640` (retained; leaky train split) | 0.5620 | **0.5759** | 0.4374 | 0.8900 | 0.4961 | 0.8132 | 0.8712 | 0.0000 | 0.7203 | 0.4746 |
| `run_a_640` (DA-5A control) | **0.1718** | 0.1309 | 0.0877 | 0.2052 | 0.1952 | 0.3524 | 0.0908 | 0.0005 | 0.1831 | 0.0280 |
| `run_b_960_eval960` | 0.1340 | 0.1407 | 0.0762 | 0.2012 | 0.2197 | 0.3657 | 0.1011 | **0.0013** | 0.2092 | 0.0263 |
| `run_b_960_eval640` | 0.1308 | **0.1650** | **0.0956** | 0.2176 | **0.2322** | **0.4111** | 0.1434 | 0.0005 | **0.2271** | 0.0428 |
| `run_c_dedup_640` | 0.1673 | 0.1624 | 0.0928 | **0.2368** | 0.2201 | 0.3780 | **0.2063** | 0.0002 | 0.1741 | **0.0534** |

*Caveats: `test_leakage_free_601` holds only 15 Glass boxes in 7 images (97.6% <=1% image area) and 6 un-repaired full-frame Paper/Cardboard boxes deliberately kept for v1 comparability. `v1` was trained on the original leaky split (90.7% source-stem overlap across splits).*

## Exact SHA-256 Checksums
- `v1_repo_640` (retained): `29a91d937e24da67b7950a4e81ea1cc264b616408a4e24695b97fb19d5685885` (`6,508,458 bytes`)
- `run_a_640`: `1044e95b5476016f591fe7c12bdeb7de93de7f18a95180c1d0e70016b212b620` (`6,508,650 bytes`)
- `run_b_960`: `254bb2ee34a05a037be530650f100dd32224612d7033102e456bf4d706d9532f` (`6,569,450 bytes`)
- `run_c_dedup_640`: `465b70089a64273e0e7fd6fdd033e5ce1345f12bbbc3dff5ab21bb987ada778b` (`6,510,378 bytes`)
- Legacy Drive `v2_50ep` (audited & rejected): `89a19a71cc3d723ed68af8bf01b98e917ea729fb2b2d6ac8f56872a793965c88` (`0.0318` mAP@50 on canonical 5-class split)

## Verification
- `ai/inference/app.py` and `pipeline.py` verified compatible (canonical 5 classes, default `imgsz=640`, ~6.5 MB weights under 1024m RAM).
- `pytest -q ai/tests/`: **`160 passed in 5.54s`**
