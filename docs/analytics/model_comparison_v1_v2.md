# YOLOv8 v1 vs v2, Leakage-Free Test Split: Evaluation Audit

**Project:** CleanOps, an AI-powered application for waste reporting and smart cleaning management
**Task:** DA-4, Part B (Package 07, AI-2A audit)
**Split under audit:** the rebuilt leakage-free test split, 601 images, manifest SHA-256 `8462bab73ce84ecfebb8eb213b348d6e922a9a13648852659df03f37b09040b0`
**Status:** the v1 side is measured in full and reproduced on 2026-12-17. v2 does not exist anywhere yet, so the comparison stays **HOLD** and no go/no-go is issued.

---

## 1. What this document establishes, and what it does not

Established here:

- the v1 baseline on the leakage-free 601-image test split, with per-class Precision, Recall, AP@50 and AP@50-95 and the instance count behind each number;
- an independent reproduction of that baseline on 2026-12-17 from the team's `TACO_clean` export, which matches the recorded 2026-12-15 run to four decimals on every overall metric and on every per-class AP;
- the split identity that makes the comparison valid: rebuild from the export with `--seed 42` reproduces 4,801 / 602 / 601 images and 1,621 test instances, and the rebuilt test split holds 15 Glass boxes in 7 images;
- the evaluation protocol, written as a script (`scripts/analytics/evaluate_model_on_split.py`), and the pass/fail gates fixed before any v2 number is seen.

Not established here, and not claimed:

- any v2 number. There is no v2 checkpoint in the repository or in the team's Drive folder, and `ai/models/metrics.json` is the v1-era **validation-split** file (2 Nov, mAP@50 0.3916), not a test-split result for either version;
- a go/no-go verdict. The rules are written and the v2 inputs are missing, so the decision is `HOLD: awaiting v2` and will be applied mechanically once the v2 run exists.

The brief for this task quotes v1 Glass at 0.00 and v1 Organic/Trash at 0.14. Glass 0.00 is confirmed below. Organic/Trash 0.14 matches no recorded measurement: the measured values are 0.1724 on the original 607-image split and 0.4746 on the 601-image split. The gates use 0.4746, because that is the split this audit is defined on. A v2 that beats 0.14 would still be behind v1.

## 2. Provenance of every number used here

| Number | Value | Source | Run time | Harness |
|---|---|---|---|---|
| v1, original 607 split, published | mAP@50 0.4214, mAP@50-95 0.3175, P 0.5369, R 0.4257 | `docs/analytics/model_evaluation_report.md` sections 4.1 and 5.1 | not recorded in the report | Ultralytics evaluation on the 607-image test split |
| v1, original 607 split, reproduced | mAP@50 0.4224, mAP@50-95 0.3191, P 0.5369, R 0.4257 | `docs/analytics/split_verification.json`, `evaluation.before` | 2026-12-15T01:47+02:00 | ultralytics 8.4.239, torch 2.14.1+cpu, imgsz 640, batch 8, CPU, conf 0.001, NMS IoU 0.7 |
| v1, rebuilt 601 split, recorded | mAP@50 0.5759, mAP@50-95 0.4374, P 0.8900, R 0.4961, per-class AP@50 only | `docs/analytics/split_verification.json`, `evaluation.after` | 2026-12-15T01:47+02:00 | same run, same weights, same harness |
| v1, rebuilt 601 split, reproduced here | mAP@50 0.5759, mAP@50-95 0.4374, P 0.8900, R 0.4961, plus per-class P, R, AP@50, AP@50-95 | `docs/analytics/model_evaluation_v1_601_split.json` | 2026-12-17T12:24+00:00 | ultralytics 8.4.244, torch 2.14.1+cpu, imgsz 640, batch 8, CPU, conf 0.001, NMS IoU 0.7 |
| v1, validation split | mAP@50 0.3916, mAP@50-95 0.2748, P 0.5049, R 0.3935 | `ai/models/metrics.json`, described as validation metrics in `ai/BENCHMARK_REPORT.md` line 6 | 2026-11-02 | not recorded |
| Split composition | 4,801 / 602 / 601 images; rebuilt test split holds 7 Glass images and 15 Glass boxes, 1,621 instances | `split_report.json` of the rebuild, `docs/analytics/split_verification.json`, `docs/analytics/dataset_model_synthesis.md` section 6.1 | 2026-12-17T12:23+00:00 (rebuild) | `scripts/analytics/build_leakage_free_split.py --seed 42` |

Weights for every v1 row: `ai/models/yolov8n_cleanops_best.pt`, SHA-256 `29a91d937e24da67b7950a4e81ea1cc264b616408a4e24695b97fb19d5685885`. The copy in the team's Drive folder has the same hash, so it is the v1 checkpoint and not a v2 one.

## 3. v1 baseline on the split this audit uses

Overall:

| Metric | Original 607 split | Leakage-free 601 split | Change |
|---|---:|---:|---:|
| mAP@50 | 0.4224 | 0.5759 | +0.1535 |
| mAP@50-95 | 0.3191 | 0.4374 | +0.1183 |
| Precision | 0.5369 | 0.8900 | +0.3531 |
| Recall | 0.4257 | 0.4961 | +0.0704 |
| Test images | 607 | 601 | |
| Ground-truth instances | 1,821 | 1,621 | |

Per class, on the leakage-free 601-image split (measured 2026-12-17, every value with the population behind it):

| Class | Instances | Images with the class | Precision | Recall | AP@50 | AP@50-95 |
|---|---:|---:|---:|---:|---:|---:|
| Plastic | 882 | 459 | 0.8648 | 0.7250 | 0.8132 | 0.6470 |
| Paper/Cardboard | 180 | 124 | 0.8888 | 0.7889 | 0.8712 | 0.6969 |
| Glass | 15 | 7 | 1.0000 | **0.0000** | **0.0000** | 0.0000 |
| Metal | 185 | 97 | 0.8817 | 0.6378 | 0.7203 | 0.5475 |
| Organic/Trash | 359 | 197 | 0.8147 | 0.3287 | **0.4746** | 0.2956 |

For reference, the same classes on the original 607-image split, per-class AP@50 from the recorded runs: Plastic 0.6498, Paper/Cardboard 0.5422, Glass 0.1109, Metal 0.6326, Organic/Trash 0.1764. The full per-class P, R, F1 and AP table for that split is in `model_evaluation_report.md` section 5.1.

The direction matters for the audit: on the clean split the same weights score **higher**, not lower. The old test split was not held out, but it was not optimistic either, so a v2 that beats 0.5759 overall has not beaten a leaky baseline, and a v2 that merely matches it has not "fixed the leakage effect". What the leakage destroyed is the meaning of the old number as a held-out estimate. The delta between the two columns is a property of two different test sets, since no retraining happened.

## 4. What "the same 601-image leakage-free split" means operationally

The audit only holds if v2 is scored on the exact images v1 was scored on. Those images are a build artefact of the export, and the export is not in the repository (`TACO/` holds `annotations.json` only; the repository contains no images).

The split is defined by, and reproducible from:

- `scripts/analytics/build_leakage_free_split.py --source-root TACO_clean --output-dir TACO_clean_grouped --seed 42`, which writes `split_manifest.json` and `split_report.json` into the output directory;
- the audit `scripts/analytics/verify_leakage_free_split.py --after-dataset-root TACO_clean_grouped --annotations-json TACO/data/annotations.json`, which must report 0 cross-split source-stem groups and 0 cross-split pHash pairs at 4/64 bits.

Run on 2026-12-17 against the team's `TACO_clean` export, the rebuild produced 4,801 / 602 / 601 images with 331 components from 6,004 images and 333 source stems, and the test split holds 1,621 instances with 15 Glass boxes in 7 images. Those figures are identical to the recorded build, so the reproduction is the same split, and its manifest hash is the one in the header.

Two rules follow, and they are the whole of the comparability gate:

1. **Same manifest.** v2 must be evaluated on the `test/` tree of the same build, and the audit must record the SHA-256 of `split_manifest.json` next to the metrics.
2. **The evaluation block must survive.** `verify_leakage_free_split.py` rewrites `docs/analytics/split_verification.json`, and the `evaluation` block holding the v1 numbers is not produced by that script. Re-running the verifier alone silently drops the baseline. Preserve the block, or re-run the evaluation.

## 5. Protocol v2 must be measured with

Encoded in `scripts/analytics/evaluate_model_on_split.py`, which produced the v1 numbers in section 3:

```bash
python scripts/analytics/evaluate_model_on_split.py \
    --weights <v2 checkpoint> \
    --grouped-root /path/to/TACO_clean_grouped \
    --out docs/analytics/model_evaluation_v2_601_split.json
```

| Setting | Value |
|---|---|
| Weights | the v2 checkpoint; its SHA-256 is written into the output |
| Dataset root | the `TACO_clean_grouped` build identified by its `split_manifest.json` SHA-256 |
| Split | `test` |
| Class mapping | `ai/class_mapping.json`, `taco_class_id_to_cleanops_id`, five CleanOps classes |
| Framework | ultralytics (8.4.244 used for the reproduction), torch 2.14.1+cpu |
| Image size / batch / device | 640 / 8 / CPU |
| Confidence and NMS | conf 0.001, NMS IoU 0.7 |
| Reported | per class P, R, AP@50, AP@50-95 with instance counts; overall mAP@50, mAP@50-95, P, R |

The reproduction ran with ultralytics 8.4.244 where the recorded run used 8.4.239. Every overall metric and every per-class AP@50 landed on the recorded value to four decimals (0.5759 / 0.4374 / 0.8900 / 0.4961, and 0.8132, 0.8712, 0.0000, 0.7203, 0.4746 per class), so the patch difference does not move the numbers.

From the v2 checklist in `docs/analytics/dataset_model_synthesis.md` section 6, two additions: every per-class number carries its instance count and a 95% interval, and the per-class operating point is reported rather than assumed.

## 6. Audit findings that change how v2 is read

1. **`ai/models/metrics.json` is not a v1 test-split baseline.** It holds mAP@50 0.3916 with the note "Validation metrics" in `ai/BENCHMARK_REPORT.md`, was last written 2026-11-02, and disagrees with the published test-split figure of 0.4214 (reproduced as 0.4224). If a v2 handover replaces this file in place, it stops being a validation record, so v2 metrics belong in their own file with the split and harness recorded.
2. **v1 does not detect Glass at all on the clean split.** 15 boxes in 7 images, recall 0.0000 and AP@50 0.0000, with precision 1.0000 because there is no Glass prediction to be wrong about. On the 44-instance original split the same weights reach 0.1109, so the 0.0000 is a floor set by the split as much as by the model. Any v2 Glass score on this split is a direction, not a measurement.
3. **Organic/Trash has a real baseline of 0.4746, not 0.14.** Its recall is 0.3287 over 359 instances, which is the weakest recall of the four classes that are detected at all.
4. **The v1 delta is not leakage inflation.** Same weights score higher on the clean split (+15.35 mAP@50 overall). Precision moves from 0.5369 to 0.8900 while recall moves only +7 points. That pattern is consistent with a test set holding fewer near-duplicate hard negatives, though the recorded run does not isolate the cause; either way, no model changed.
5. **The comparison is only meaningful if v2 trained on the rebuilt train split.** v1 was trained on the old 4,817-image split, so a v2 trained on the rebuilt 4,801-image train set has an advantage that is not a model improvement. Gate B exists for that reason.

## 7. Pre-registered pass/fail rules for v2

Fixed before any v2 number exists, so the decision is arithmetic rather than judgement.

| Gate | Rule | Outcome if failed |
|---|---|---|
| A. Comparability | split manifest SHA-256 equals `8462bab7...09040b0`; test tree holds 601 images and 1,621 instances; five-class mapping unchanged; harness as in section 5 | audit invalid, no verdict |
| B. Leakage | v2 trained on the rebuilt train split (4,801 images), never on the old 4,817-image split, and the split was not regenerated between versions | audit invalid, no verdict |
| C. Glass | v2 Glass AP@50 > 0.0000 and v2 Glass recall > 0.0000 | Glass: no evidence of improvement |
| D. Organic/Trash | v2 Organic/Trash AP@50 >= 0.4746 | Organic/Trash: regression against v1 |
| E. No collateral damage | no class loses more than 0.02 AP@50 against its v1 value in section 3, and overall mAP@50 >= 0.5759 | overall: regression against v1 |

Decision rule:

- **GO** to deployment review if A and B pass, E passes, and at least one of C or D passes without the other regressing.
- **NO-GO** if A or B fails (the numbers cannot be trusted), or if E fails.
- **HOLD** while any input in section 8 is missing. That is the current state.

C is deliberately weak and D is strict: 15 boxes cannot support a stronger Glass rule, while 359 Organic/Trash instances on this split can support a strict rule.

## 8. Missing inputs for v2 (blockers)

| # | Needed | Why it cannot be substituted | Who can supply it |
|---|---|---|---|
| 1 | v2 checkpoint (`.pt`), or its location and SHA-256 | no second checkpoint exists in the repository or in the `TACO_clean` Drive folder; both copies are the v1 weights (same SHA-256) | AI-2A (Katrin) |
| 2 | v2 metrics on the audited manifest, produced by the script in section 5, or the equivalent with per-class P, R, AP@50, AP@50-95 and instance counts | `ai/models/metrics.json` is v1 validation-split data; a number from any other split cannot be compared | AI-2A |
| 3 | which split v2 trained on (rebuilt train 4,801 images, or the old 4,817) | this decides gate B and cannot be inferred from metrics | AI-2A |

The dataset blocker is closed: the export is reachable and the split rebuilds to the audited manifest. Everything in sections 3 and 4 was produced from it on 2026-12-17.

## 9. v2 result table, to be filled from the v2 run

| Metric | v1 (601 split) | v2 (601 split) | Gate |
|---|---:|---:|---|
| mAP@50 | 0.5759 | pending | E |
| mAP@50-95 | 0.4374 | pending | E |
| Precision | 0.8900 | pending | E |
| Recall | 0.4961 | pending | E |
| Plastic P / R / AP@50 | 0.8648 / 0.7250 / 0.8132 | pending | E |
| Paper/Cardboard P / R / AP@50 | 0.8888 / 0.7889 / 0.8712 | pending | E |
| Glass P / R / AP@50 | 1.0000 / 0.0000 / 0.0000 | pending | C |
| Metal P / R / AP@50 | 0.8817 / 0.6378 / 0.7203 | pending | E |
| Organic/Trash P / R / AP@50 | 0.8147 / 0.3287 / 0.4746 | pending | D |
| Test images / instances | 601 / 1,621 | pending | A |
| `split_manifest.json` SHA-256 | `8462bab7...09040b0` | pending | A, B |
| Weights SHA-256 | `29a91d93...d5685885` | pending | A |

## 10. Reproducing this document

```bash
# 1. rebuild the audited split from the export (13 s on the team's export)
python scripts/analytics/build_leakage_free_split.py --source-root TACO_clean \
    --output-dir TACO_clean_grouped --seed 42
# expect 4,801 / 602 / 601 images and a test split with 1,621 instances and 15 Glass boxes

# 2. re-audit the split (rewrites split_verification.json: keep its evaluation block)
python scripts/analytics/verify_leakage_free_split.py --after-dataset-root TACO_clean_grouped \
    --annotations-json TACO/data/annotations.json

# 3. v1 baseline, and the identical command for v2 once its checkpoint exists
python scripts/analytics/evaluate_model_on_split.py \
    --weights ai/models/yolov8n_cleanops_best.pt \
    --grouped-root TACO_clean_grouped \
    --out docs/analytics/model_evaluation_v1_601_split.json
```

The recorded v1 figures are read from `docs/analytics/split_verification.json`; the reproduced per-class table and the hashes are in `docs/analytics/model_evaluation_v1_601_split.json`; the published baseline for the original split is in `docs/analytics/model_evaluation_report.md`.
