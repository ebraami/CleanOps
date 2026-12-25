# Model evaluation on the test split: v1-baseline

**Task:** DA-5B (Package 09, Sprint 4) - reproducible v1 vs v2 evaluation gate
**Run at:** 2026-12-23T22:28:26+00:00  
**Weights:** `ai/models/yolov8n_cleanops_best.pt`  
**Weights SHA-256:** `29a91d937e24da67b7950a4e81ea1cc264b616408a4e24695b97fb19d5685885`  
**Verdict:** **PASS** (reproduction run)

## 1. What this run measured

One checkpoint scored on the `test` split of `<DATASET_ROOT>`: 601 images, 1621 ground-truth boxes, 15 of them Glass in 7 images. The harness is ultralytics 8.4.254 / torch 2.14.1+cu130, imgsz 640, batch 8, device cpu, conf 0.001, NMS IoU 0.7.

## 2. Overall and per-class result

| Metric | This run | v1 baseline | Delta |
|---|---:|---:|---:|
| mAP@50 | 0.5759 | 0.5759 | 0.0 |
| mAP@50-95 | 0.4374 | 0.4374 | 0.0 |
| Precision | 0.89 | 0.89 | 0.0 |
| Recall | 0.4961 | 0.4961 | 0.0 |

| Class | Instances | Precision | Recall | AP@50 | AP@50-95 | v1 AP@50 | Delta |
|---|---:|---:|---:|---:|---:|---:|---:|
| Plastic | 882 | 0.8648 | 0.725 | 0.8132 | 0.647 | 0.8132 | 0.0 |
| Paper/Cardboard | 180 | 0.8888 | 0.7889 | 0.8712 | 0.6969 | 0.8712 | 0.0 |
| Glass | 15 | 1.0 | 0.0 | 0.0 | 0.0 | 0.0 | 0.0 |
| Metal | 185 | 0.8817 | 0.6378 | 0.7203 | 0.5475 | 0.7203 | 0.0 |
| Organic/Trash | 359 | 0.8147 | 0.3287 | 0.4746 | 0.2956 | 0.4746 | 0.0 |

## 3. Confusion summary

Rows are ground truth, columns are predictions, at confidence 0.25.

| GT \ Pred | Plastic | Paper/Cardboard | Glass | Metal | Organic/Trash | background |
|---|---:|---:|---:|---:|---:|---:|
| Plastic | 653 | 2 | 0 | 2 | 19 | 206 |
| Paper/Cardboard | 15 | 133 | 0 | 2 | 0 | 30 |
| Glass | 0 | 0 | 0 | 0 | 0 | 15 |
| Metal | 7 | 3 | 0 | 117 | 0 | 58 |
| Organic/Trash | 18 | 1 | 0 | 0 | 135 | 205 |
| background | 152 | 30 | 0 | 27 | 72 | 0 |

Largest off-diagonal pairs:

| Ground truth | Predicted as | Count |
|---|---|---:|
| Plastic | background | 206 |
| Organic/Trash | background | 205 |
| background | Plastic | 152 |
| background | Organic/Trash | 72 |
| Metal | background | 58 |
| Paper/Cardboard | background | 30 |
| background | Paper/Cardboard | 30 |
| background | Metal | 27 |
| Plastic | Organic/Trash | 19 |
| Organic/Trash | Plastic | 18 |

## 4. Confidence sweep

| Conf | Micro P | Micro R | Micro F1 | Macro P | Macro R | TP | FP | FN | FP / image |
|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| 0.20 | 0.7199 | 0.6724 | 0.6954 | 0.5694 | 0.5299 | 1090 | 424 | 531 | 0.7055 |
| 0.25 | 0.7666 | 0.6564 | 0.7072 | 0.612 | 0.5157 | 1064 | 324 | 557 | 0.5391 |
| 0.30 | 0.8106 | 0.6416 | 0.7163 | 0.6513 | 0.5048 | 1040 | 243 | 581 | 0.4043 |
| 0.35 | 0.8489 | 0.6274 | 0.7215 | 0.684 | 0.4931 | 1017 | 181 | 604 | 0.3012 |
| 0.40 | 0.8788 | 0.6126 | 0.7219 | 0.7039 | 0.4805 | 993 | 137 | 628 | 0.228 |
| 0.45 | 0.9053 | 0.5953 | 0.7183 | 0.7265 | 0.4642 | 965 | 101 | 656 | 0.1681 |
| 0.50 | 0.9284 | 0.5842 | 0.7172 | 0.7451 | 0.455 | 947 | 73 | 674 | 0.1215 |

### Background false positives

150 background images (the 150 official DA-5A hard negatives, reproduced and byte-verified against the committed manifest SHA-256).

| Conf | Detections | Per image | Images with a detection | Share |
|---:|---:|---:|---:|---:|
| 0.20 | 23 | 0.1533 | 22 | 0.1467 |
| 0.25 | 16 | 0.1067 | 16 | 0.1067 |
| 0.30 | 12 | 0.08 | 12 | 0.08 |
| 0.35 | 10 | 0.0667 | 10 | 0.0667 |
| 0.40 | 7 | 0.0467 | 7 | 0.0467 |
| 0.45 | 5 | 0.0333 | 5 | 0.0333 |
| 0.50 | 5 | 0.0333 | 5 | 0.0333 |

## 5. Gates

| Gate | Verdict | Basis |
|---|---|---|
| A_comparability | **PASS** | 601 images / 1621 instances; manifest dataset_v2_manifest.json identity 04778364116b... matches the trusted value; per-file image hashes 601 matched, 0 mismatched; labels covered (pinned label digest) |
| B_leakage | **NOT APPLICABLE** | reproduction of the v1 baseline |
| C_glass | **NOT APPLICABLE** | reproduction run |
| D_organic | **NOT APPLICABLE** | reproduction run |
| E_collateral | **NOT APPLICABLE** | reproduction run |
| reproduction | **PASS** |  |

## 6. Reproducing this run

```bash
python scripts/analytics/evaluate_model_on_split.py --weights <WEIGHTS> --data <DATASET_ROOT> --split test --imgsz 640 --batch 8 --load-predictions <PATH>/v1_preds_601.json --expect-label-digest 59c1e166610af88696d8feb371e2b7c4c3688943aec1346a36121eefbb9b103a --background-root <PATH>/images --background-note the 150 official DA-5A hard negatives, reproduced and byte-verified against the committed manifest SHA-256 --out-json docs/analytics/model_evaluation_v1_601_split.json --out-md docs/analytics/model_evaluation_v1_601_split.md --label v1-baseline
```

The JSON record next to this file carries the same numbers plus the harness versions, the per-file split identity and the raw confusion counts.
