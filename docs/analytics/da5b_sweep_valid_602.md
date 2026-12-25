# Model evaluation on the valid split: v1-calibration-valid

**Task:** DA-5B (Package 09, Sprint 4) - reproducible v1 vs v2 evaluation gate
**Run at:** 2026-12-23T22:11:47+00:00  
**Weights:** `ai/models/yolov8n_cleanops_best.pt`  
**Weights SHA-256:** `29a91d937e24da67b7950a4e81ea1cc264b616408a4e24695b97fb19d5685885`  
**Verdict:** **CALIBRATION** (reproduction run)

## 1. What this run measured

One checkpoint scored on the `valid` split of `<DATASET_ROOT>`: 602 images, 1761 ground-truth boxes, 82 of them Glass in 7 images. The harness is ultralytics 8.4.254 / torch 2.14.1+cu130, imgsz 640, batch 8, device cpu, conf 0.001, NMS IoU 0.7.

## 2. Overall and per-class result

| Metric | This run | v1 baseline | Delta |
|---|---:|---:|---:|
| mAP@50 | 0.562 | 0.5759 | -0.0139 |
| mAP@50-95 | 0.4402 | 0.4374 | 0.0028 |
| Precision | 0.6775 | 0.89 | -0.2125 |
| Recall | 0.626 | 0.4961 | 0.1299 |

| Class | Instances | Precision | Recall | AP@50 | AP@50-95 | v1 AP@50 | Delta |
|---|---:|---:|---:|---:|---:|---:|---:|
| Plastic | 774 | 0.8688 | 0.7881 | 0.8285 | 0.6494 | 0.8132 | 0.0153 |
| Paper/Cardboard | 139 | 0.8355 | 0.6944 | 0.7365 | 0.6498 | 0.8712 | -0.1347 |
| Glass | 82 | 0.0528 | 0.5854 | 0.0647 | 0.0259 | 0.0 | 0.0647 |
| Metal | 66 | 0.9064 | 0.7337 | 0.7681 | 0.6548 | 0.7203 | 0.0478 |
| Organic/Trash | 700 | 0.7241 | 0.3286 | 0.4123 | 0.2212 | 0.4746 | -0.0623 |

## 3. Confusion summary

Rows are ground truth, columns are predictions, at confidence 0.25.

| GT \ Pred | Plastic | Paper/Cardboard | Glass | Metal | Organic/Trash | background |
|---|---:|---:|---:|---:|---:|---:|
| Plastic | 601 | 2 | 0 | 3 | 10 | 158 |
| Paper/Cardboard | 4 | 91 | 0 | 0 | 4 | 40 |
| Glass | 0 | 0 | 54 | 0 | 0 | 28 |
| Metal | 5 | 0 | 0 | 48 | 0 | 13 |
| Organic/Trash | 9 | 7 | 0 | 0 | 227 | 457 |
| background | 143 | 27 | 1220 | 5 | 137 | 0 |

Largest off-diagonal pairs:

| Ground truth | Predicted as | Count |
|---|---|---:|
| background | Glass | 1220 |
| Organic/Trash | background | 457 |
| Plastic | background | 158 |
| background | Plastic | 143 |
| background | Organic/Trash | 137 |
| Paper/Cardboard | background | 40 |
| Glass | background | 28 |
| background | Paper/Cardboard | 27 |
| Metal | background | 13 |
| Plastic | Organic/Trash | 10 |

## 4. Confidence sweep

| Conf | Micro P | Micro R | Micro F1 | Macro P | Macro R | TP | FP | FN | FP / image |
|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| 0.20 | 0.3627 | 0.6087 | 0.4545 | 0.5669 | 0.6519 | 1072 | 1884 | 689 | 3.1296 |
| 0.25 | 0.4001 | 0.59 | 0.4768 | 0.6141 | 0.6383 | 1039 | 1558 | 722 | 2.588 |
| 0.30 | 0.4326 | 0.5707 | 0.4922 | 0.6513 | 0.6233 | 1005 | 1318 | 756 | 2.1894 |
| 0.35 | 0.4652 | 0.5588 | 0.5077 | 0.6771 | 0.6142 | 984 | 1131 | 777 | 1.8787 |
| 0.40 | 0.4908 | 0.5434 | 0.5158 | 0.6985 | 0.6004 | 957 | 993 | 804 | 1.6495 |
| 0.45 | 0.5135 | 0.5287 | 0.521 | 0.7202 | 0.5899 | 931 | 882 | 830 | 1.4651 |
| 0.50 | 0.5348 | 0.5111 | 0.5226 | 0.7377 | 0.5779 | 900 | 783 | 861 | 1.3007 |

### Recommended cutoffs

- **CONF_THRESHOLD = 0.50** - highest box-level (micro) F1 in the grid: precision 0.5348, recall 0.5111, F1 0.5226, 1.3007 false positives per image
- **TAU_DET: unresolved** - UNRESOLVED against a proposed bar (box-level precision 0.90, recall >= 75% of the F1 point; this harness's proposal, not a project rule): no threshold in 0.20-0.50 met it, so no TAU_DET is recommended from this measurement. Either widen the grid, improve the model, or agree a different bar.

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
| skipped | **NOT EVALUATED** | calibration run: --skip-gates |

## 6. Reproducing this run

```bash
python scripts/analytics/evaluate_model_on_split.py --weights <WEIGHTS> --data <DATASET_ROOT> --split valid --imgsz 640 --batch 8 --allow-nonstandard-split --skip-gates --load-predictions <PATH>/v1_preds_valid.json --background-root <PATH>/images --background-note the 150 official DA-5A hard negatives, reproduced and byte-verified against the committed manifest SHA-256 --out-json docs/analytics/da5b_sweep_valid_602.json --out-md docs/analytics/da5b_sweep_valid_602.md --label v1-calibration-valid
```

The JSON record next to this file carries the same numbers plus the harness versions, the per-file split identity and the raw confusion counts.
