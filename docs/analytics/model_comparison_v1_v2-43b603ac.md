# YOLOv8 v1 vs v2, Leakage-Free Test Split: Evaluation Audit

**Project:** CleanOps, an AI-powered application for waste reporting and smart cleaning management
**Task:** DA-4, Part B (Package 07, AI-2A audit)
**Split under audit:** the rebuilt leakage-free test split, 601 images, manifest SHA-256 `8462bab73ce84ecfebb8eb213b348d6e922a9a13648852659df03f37b09040b0`
**Status:** both sides are measured on the same 601 images with the same harness. The retrained v2 checkpoint scores **mAP@50 0.0318** against v1's 0.5759, and its own committed metrics claim 0.8070 on the same split, which the checkpoint does not reproduce. Verdict: **NO-GO** (section 8).

---

## 1. What this document establishes, and what it does not

Established here:

- the v1 baseline on the leakage-free 601-image test split, with per-class Precision, Recall, AP@50 and AP@50-95 and the instance count behind each number, reproduced on 2026-12-17 from the team's `TACO_clean` export and matching the recorded 2026-12-15 run to four decimals;
- the same measurement for both v2 checkpoints AI-2A supplied: the 3-epoch smoke run of 2026-12-17 (mAP@50 0.0709) and the 50-epoch retrain of 2026-12-18 (mAP@50 0.0318), each on the same 601 images, same five-class mapping, same harness and same split manifest;
- that the retrained checkpoint does not reproduce the metrics committed alongside it: `ai/models/metrics.json` claims test mAP@50 0.8070 with Glass AP@50 0.8390, while the same checkpoint on the audited split scores 0.0318 with Glass 0.0000 and Metal 0.0000;
- the split identity that makes the comparison valid: rebuild from the export with `--seed 42` reproduces 4,801 / 602 / 601 images and 1,621 test instances, the rebuilt test split holds 15 Glass boxes in 7 images, and the rebuilt `split_manifest.json` hashes to the manifest named in the header;
- the evaluation protocol as a script (`scripts/analytics/evaluate_model_on_split.py`), the pass/fail gates fixed before any v2 number was seen, and the gates applied to the v2 runs.

Not established here, and not claimed:

- that the v2 approach has failed. The shipped checkpoints are one smoke run and one 50-epoch run whose reported scores cannot be reproduced from the file it ships. Neither is a settled measurement of what the approach can do, and the second one looks more like a broken run than a weak model;
- that either v2 checkpoint trained on a split that was never regenerated. Their training arguments point at a v2 data yaml declaring train 4,801 / valid 602 / test 601, which matches the audited build, but no `split_manifest.json` hash or training log was supplied.

The brief for this task quotes v1 Glass at 0.00 and v1 Organic/Trash at 0.14. Glass 0.00 is confirmed below. Organic/Trash 0.14 matches no recorded measurement: the measured values are 0.1724 on the original 607-image split and 0.4746 on the 601-image split. The gates use 0.4746, because that is the split this audit is defined on. A v2 that beats 0.14 would still be behind v1.

## 2. Provenance of every number used here

| Number | Value | Source | Run time | Harness |
|---|---|---|---|---|
| v1, original 607 split, published | mAP@50 0.4214, mAP@50-95 0.3175, P 0.5369, R 0.4257 | `docs/analytics/model_evaluation_report.md` sections 4.1 and 5.1 | not recorded in the report | Ultralytics evaluation on the 607-image test split |
| v1, original 607 split, reproduced | mAP@50 0.4224, mAP@50-95 0.3191, P 0.5369, R 0.4257 | `docs/analytics/split_verification.json`, `evaluation.before` | 2026-12-15T01:47+02:00 | ultralytics 8.4.239, torch 2.14.1+cpu, imgsz 640, batch 8, CPU, conf 0.001, NMS IoU 0.7 |
| v1, rebuilt 601 split, recorded | mAP@50 0.5759, mAP@50-95 0.4374, P 0.8900, R 0.4961, per-class AP@50 only | `docs/analytics/split_verification.json`, `evaluation.after` | 2026-12-15T01:47+02:00 | same run, same weights, same harness |
| v1, rebuilt 601 split, reproduced here | mAP@50 0.5759, mAP@50-95 0.4374, P 0.8900, R 0.4961, plus per-class P, R, AP@50, AP@50-95 | `docs/analytics/model_evaluation_v1_601_split.json` | 2026-12-17T17:46+00:00 | ultralytics 8.4.244, torch 2.14.1+cpu, imgsz 640, batch 8, CPU, conf 0.001, NMS IoU 0.7 |
| v1, validation split | mAP@50 0.3916, mAP@50-95 0.2748, P 0.5049, R 0.3935 | `ai/models/metrics.json` before 2026-12-17 19:37 | 2026-11-02 | not recorded |
| v2 smoke run, 601 split, audited | mAP@50 0.0709, mAP@50-95 0.0434, P 0.3067, R 0.1541 | `docs/analytics/model_evaluation_v2_601_split.json`, first run; weights sha256 `8fdc7723...ee23bb` | 2026-12-17T17:52+00:00 | ultralytics 8.4.244, torch 2.14.1+cpu, imgsz 640, batch 8, CPU, conf 0.001, NMS IoU 0.7 |
| **v2 retrain, 601 split, audited here** | **mAP@50 0.0318, mAP@50-95 0.0193, P 0.0652, R 0.1763**, per-class P/R/AP@50/AP@50-95 | `docs/analytics/model_evaluation_v2_601_split.json`, current run; weights `ai/models/yolov8n_cleanops_best (2).pt`, sha256 `89a19a71...965c88` | 2026-12-18T17:27+02:00 | ultralytics 8.4.244, torch 2.14.1+cpu, imgsz 640, batch 8, CPU, conf 0.001, NMS IoU 0.7 |
| v2 retrain, self-reported by AI-2A | test: mAP@50 0.8070, mAP@50-95 0.4694, P 0.8522, R 0.7052, AP@50 Plastic 1.0000, Paper 0.6306, Glass 0.8390, Metal 0.7585, no Organic/Trash row; val: mAP@50 0.4400, mAP@50-95 0.3189, P 0.7687, R 0.4323 | `ai/models/metrics.json` at commit `96d1c67` on branch `katrinfayez123-patch-2` | 2026-12-18, time not recorded | declared epochs 50, imgsz 640, fraction 1.0, seed 42; no per-class P/R, no per-class AP@50-95, no manifest hash |
| Split composition | 4,801 / 602 / 601 images; rebuilt test split holds 7 Glass images and 15 Glass boxes, 1,621 instances | `split_report.json` of the rebuild, `docs/analytics/split_verification.json`, `docs/analytics/dataset_model_synthesis.md` section 6.1 | 2026-12-17T17:43+00:00 (rebuild) | `scripts/analytics/build_leakage_free_split.py --seed 42` |

`docs/analytics/dataset_analysis_metrics.json` is a dataset audit, not a model report: it holds the split counts, the per-split class composition and the duplicate analysis, and no mAP, precision or recall for any checkpoint. The baseline numbers therefore come from `docs/analytics/model_evaluation_report.md` (published) and `docs/analytics/split_verification.json` (recorded), while `dataset_analysis_metrics.json` supplies the split composition in section 3 and the leakage measurement in section 4.

Weights: v1 is `ai/models/yolov8n_cleanops_best.pt`, SHA-256 `29a91d937e24da67b7950a4e81ea1cc264b616408a4e24695b97fb19d5685885`, on `main` and in the team's Drive folder. v2 is `ai/models/yolov8n_cleanops_best (2).pt` on branch `katrinfayez123-patch-2`, SHA-256 `89a19a71cc3d723ed68af8bf01b98e917ea729fb2b2d6ac8f56872a793965c88`, 6,508,650 bytes; see findings 1 and 2.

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

For reference, the same classes on the original 607-image split, per-class AP@50 from the recorded runs: Plastic 0.6498, Paper/Cardboard 0.5422, Glass 0.1109, Metal 0.6326, Organic/Trash 0.1764. The full per-class P, R, F1 and AP table for that split is in `model_evaluation_report.md` section 5.1, and that split's own composition is in `docs/analytics/dataset_analysis_metrics.json`: 607 test images and 1,821 boxes, of which Glass is 44 boxes in 12 images. The clean split's 15 Glass boxes in 7 images are what the 0.0000 below rests on.

The direction matters for the audit: on the clean split the same weights score **higher**, not lower. The old test split was not held out, but it was not optimistic either, so a v2 that beats 0.5759 overall has not beaten a leaky baseline, and a v2 that merely matches it has not "fixed the leakage effect". What the leakage destroyed is the meaning of the old number as a held-out estimate. The delta between the two columns is a property of two different test sets, since no retraining happened.

## 4. What "the same 601-image leakage-free split" means operationally

The audit only holds if v2 is scored on the exact images v1 was scored on. Those images are a build artefact of the export, and the export is not in the repository (`TACO/` holds `annotations.json` only; the repository contains no images).

The export's own audit, `docs/analytics/dataset_analysis_metrics.json`, is what makes the rebuild necessary: of 333 source filename stems, 229 appear in more than one split (5,446 images, 90.7% of the export), there are 230 perceptual-hash pairs within 4 of 64 bits across splits (96 of them at distance 0), and there are no exact sha256 duplicates across splits. A test split built that way is not held out, which is why every number in this document is measured on the rebuilt split instead.

The split is defined by, and reproducible from:

- `scripts/analytics/build_leakage_free_split.py --source-root TACO_clean --output-dir TACO_clean_grouped --seed 42`, which writes `split_manifest.json` and `split_report.json` into the output directory;
- the audit `scripts/analytics/verify_leakage_free_split.py --after-dataset-root TACO_clean_grouped --annotations-json TACO/data/annotations.json`, which must report 0 cross-split source-stem groups and 0 cross-split pHash pairs at 4/64 bits.

Run on 2026-12-17 against the team's `TACO_clean` export, the rebuild produced 4,801 / 602 / 601 images with 331 components from 6,004 images and 333 source stems, and the test split holds 1,621 instances with 15 Glass boxes in 7 images. Those figures are identical to the recorded build, and the rebuilt `split_manifest.json` hashes to the manifest named in the header, so the reproduction is the same split.

Two rules follow, and they are the whole of the comparability gate:

1. **Same manifest.** v2 must be evaluated on the `test/` tree of the same build, and the audit must record the SHA-256 of `split_manifest.json` next to the metrics.
2. **The evaluation block must survive.** `verify_leakage_free_split.py` rewrites `docs/analytics/split_verification.json`, and the `evaluation` block holding the v1 numbers is not produced by that script. Re-running the verifier alone silently drops the baseline. Preserve the block, or re-run the evaluation.

## 5. Protocol both sides were measured with

Encoded in `scripts/analytics/evaluate_model_on_split.py`:

```bash
python scripts/analytics/evaluate_model_on_split.py \
    --weights <checkpoint> \
    --grouped-root /path/to/TACO_clean_grouped \
    --label v1|v2 \
    --out docs/analytics/model_evaluation_<label>_601_split.json
```

| Setting | Value |
|---|---|
| Weights | the checkpoint; its SHA-256 is written into the output |
| Dataset root | the `TACO_clean_grouped` build identified by its `split_manifest.json` SHA-256 |
| Split | `test` |
| Class mapping | `ai/class_mapping.json`, `taco_class_id_to_cleanops_id`, five CleanOps classes |
| Framework | ultralytics 8.4.244, torch 2.14.1+cpu |
| Image size / batch / device | 640 / 8 / CPU |
| Confidence and NMS | conf 0.001, NMS IoU 0.7 |
| Reported | per class P, R, AP@50, AP@50-95 with instance counts; overall mAP@50, mAP@50-95, P, R |

The script refuses to write a number when the evaluation set is not 601 images and 1,621 instances, so a silent split drift cannot pass as a result.

The recorded v1 run used ultralytics 8.4.239; the reproduction here used 8.4.244. Every overall metric and every per-class AP@50 landed on the recorded value to four decimals (0.5759 / 0.4374 / 0.8900 / 0.4961, and 0.8132, 0.8712, 0.0000, 0.7203, 0.4746 per class), so the patch difference does not move the numbers, and every checkpoint in section 10 was scored by the same script on the same images.

From the v2 checklist in `docs/analytics/dataset_model_synthesis.md` section 6, two additions: every per-class number carries its instance count and a 95% interval, and the per-class operating point is reported rather than assumed.

## 6. The two v2 checkpoints, and what their own files claim

**First checkpoint, 2026-12-17 19:50+02:00.** Branch `katrinfayez123-patch-2`, commit `a88cf8d`, `ai/models/yolov8n_cleanops_best.pt`, sha256 `8fdc7723...ee23bb`. Its train_args: `yolov8n.pt`, epochs 3, imgsz 320, batch 32, `fraction: 0.25`, name `cleanops_yolov8n_v2_fast`, exported 2026-12-17T17:13Z. A smoke run over a quarter of the training images; it scored mAP@50 0.0709 on the audited split.

**Second checkpoint, 2026-12-18 17:25+02:00, the retrain the PR #44 reviewer required.** Same branch, commit `0b81e0b`, `ai/models/yolov8n_cleanops_best (2).pt`, sha256 `89a19a71cc3d723ed68af8bf01b98e917ea729fb2b2d6ac8f56872a793965c88`, 6,508,650 bytes, exported 2026-12-18T14:50Z by ultralytics 8.4.247. Its own train_args:

| Argument | Value |
|---|---|
| `model` | `yolov8n.pt` (COCO-pretrained) |
| `data` | `/content/CleanOps/ai/cleanops_data.yaml` |
| `epochs` | 50 |
| `imgsz` | 640 |
| `batch` | 16 |
| `device` | `0` (GPU) |
| `fraction` | **1.0** |
| `optimizer`, `lr0`, `seed` | AdamW, 0.001111, 0 |
| `workers`, `cache` | 8, False |
| `cls_pw`, `mixup`, `copy_paste`, `augment` | 0.0, 0.0, 0.0, False |

So the headline settings the reviewer asked for are present: GPU, full split at fraction 1.0, 640 px, 50 epochs. The class-balancing part is not: `cls_pw` is 0.0 and no balancing or extra augmentation argument was used, which matters for exactly the two classes the reviewer named.

**What it scores on the audited split: mAP@50 0.0318, mAP@50-95 0.0193, P 0.0652, R 0.1763.** Glass and Metal produce no true positives at all; Plastic reaches AP@50 0.1052, Paper 0.0468, Organic/Trash 0.0068. That is worse than the 3-epoch smoke run (0.0709) and far below v1 (0.5759).

**What the file committed with it claims.** `ai/models/metrics.json` at commit `96d1c67` is now valid JSON and reports, for the same run: val mAP@50 0.4400, mAP@50-95 0.3189, P 0.7687, R 0.4323; **test mAP@50 0.8070, mAP@50-95 0.4694, P 0.8522, R 0.7052**, with per-class AP@50 Plastic 1.0000, Paper/Cardboard 0.6306, **Glass 0.8390**, Metal 0.7585, and no Organic/Trash entry at all.

Two things in that block cannot both be true of the shipped checkpoint. A model that scores Glass AP@50 0.8390 on this split would have to detect Glass, and the shipped checkpoint returns no Glass true positives; and a test mAP@50 of 0.8070 cannot come from a checkpoint that measures 0.0318 on the same 601 images with the same class names. Either the committed file is not the model behind those numbers, or the evaluation that produced them used labels that do not follow `ai/class_mapping.json`. The committed notebook does not settle it either: its save cell copies `best.pt` to `ai/models/yolov8n_cleanops_best.pt`, while the committed checkpoint sits at `ai/models/yolov8n_cleanops_best (2).pt`, and the PR deletes the original path.

**What the branch does now.** On 2026-12-18 at 19:48, commit `c0998d7` on the same branch restored the v1 checkpoint at `ai/models/yolov8n_cleanops_best.pt` (sha256 `29a91d93...d5685885`), dropped the v2 weights from the pull request, and rewrote `ai/models/metrics.json` as `v1_baseline_audited`, recording the audited leakage-free 601 figures from this document (mAP@50 0.5759, mAP@50-95 0.4374, P 0.8900, R 0.4961, per-class 0.8132 / 0.8712 / 0.0000 / 0.7203 / 0.4746) alongside the original 607-split numbers, and set `ai/cleanops_data.yaml` back to the repo-relative `./TACO_clean`. So no v2 checkpoint ships today, the production weights are v1, and the metrics file now agrees with this audit. The two v2 runs above remain the record of what was supplied and why neither passed.

## 7. Audit findings that change how v2 is read

1. **The shipped v2 checkpoint does not reproduce its own metrics.** Committed claim: test mAP@50 0.8070, Glass AP@50 0.8390. Measured on the audited 601 images: 0.0318 and 0.0000. Until that gap is explained, no number in `ai/models/metrics.json` can be used for a deployment decision.
2. **The PR deletes the v1 weights and adds v2 under a junk filename.** Against `main`, PR #44 deletes `ai/models/yolov8n_cleanops_best.pt` (the v1 checkpoint the baseline and the app both reference) and adds `ai/models/yolov8n_cleanops_best (2).pt`, a name with a space and a copy suffix. Merging it removes v1 from the repository and leaves the only v2 under a name no code will load.
3. **`ai/models/metrics.json` has now held four different contents in one day.** It was the v1 validation record (mAP@50 0.3916) until commit `f911692` replaced it with the smoke run's numbers, then `16544ff` restored the v1 numbers and dropped every v2 field, and `96d1c67` replaced it again with the retrain's numbers. A single mutable file cannot carry the provenance of four runs; each run needs its own record with the split, the harness and the checkpoint hash.
4. **`ai/cleanops_data.yaml` moved from one unusable path to another.** It went from `./TACO_clean` to `/content/TACO_clean_v2`, which the reviewer rejected, and now reads `path: ../data/TACO_clean_v2`, which is relative but points at a directory that is not in the repository. Neither form lets a reviewer reproduce the run from a clone.
5. **v1 does not detect Glass either.** 15 boxes in 7 images, recall 0.0000 and AP@50 0.0000, with precision 1.0000 because there is no Glass prediction to be wrong about. On the 44-instance original split the same weights reach 0.1109, so the 0.0000 is a floor set by the split as much as by the model. A v2 Glass score on this split is a direction, not a measurement, and the only v2 Glass claim on record (0.8390) is not reproducible.
6. **Organic/Trash has a real baseline of 0.4746, not 0.14.** Its v1 recall is 0.3287 over 359 instances, the weakest recall of the four classes detected at all. Both v2 runs are far below it (0.0332 for the smoke run, 0.0068 for the retrain), and the retrain's metrics file omits the class entirely.
7. **The v1 delta between splits is not leakage inflation.** Same weights score higher on the clean split (+15.35 mAP@50 overall). Precision moves from 0.5369 to 0.8900 while recall moves only +7 points. That pattern is consistent with a test set holding fewer near-duplicate hard negatives, though the recorded run does not isolate the cause; either way, no model changed.
8. **The comparison is only meaningful if v2 trained on the rebuilt train split.** v1 was trained on the old 4,817-image split, so a v2 trained on the rebuilt 4,801-image train set has an advantage that is not a model improvement. Gate B exists for that reason, and neither v2 run supplies the manifest hash that would settle it.

## 8. Pre-registered pass/fail rules, and the verdict

The rules were fixed before any v2 number existed, so the decision is arithmetic rather than judgement.

| Gate | Rule | Outcome if failed |
|---|---|---|
| A. Comparability | split manifest SHA-256 equals `8462bab7...09040b0`; test tree holds 601 images and 1,621 instances; five-class mapping unchanged; harness as in section 5 | audit invalid, no verdict |
| B. Leakage | v2 trained on the rebuilt train split (4,801 images), never on the old 4,817-image split, and the split was not regenerated between versions | audit invalid, no verdict |
| C. Glass | v2 Glass AP@50 > 0.0000 and v2 Glass recall > 0.0000 | Glass: no evidence of improvement |
| D. Organic/Trash | v2 Organic/Trash AP@50 >= 0.4746 | Organic/Trash: regression against v1 |
| E. No collateral damage | no class loses more than 0.02 AP@50 against its v1 value in section 3, and overall mAP@50 >= 0.5759 | overall: regression against v1 |

Applied to the audited retrain:

| Gate | Result | Basis |
|---|---|---|
| A. Comparability | **PASS** | same `split_manifest.json` (`8462bab7...09040b0`), 601 images, 1,621 instances, five-class mapping from `ai/class_mapping.json`, harness as in section 5, weights hash recorded |
| B. Leakage | **NOT VERIFIED** | the checkpoint's `data` argument points at the v2 data yaml declaring train 4,801 / valid 602 / test 601 and its `metrics.json` declares seed 42 and the same counts, but no `split_manifest.json` hash or training log was supplied; the committed yaml now points at a directory that is not in the repository, so the dataset cannot be checked from a clone |
| C. Glass | **FAIL** | Glass AP@50 0.0000 and Glass recall 0.0000 |
| D. Organic/Trash | **FAIL** | AP@50 0.0068 against a v1 baseline of 0.4746, a 0.4678 regression |
| E. No collateral damage | **FAIL** | overall mAP@50 0.0318 against 0.5759 (-0.5441), and every class loses more than 0.02 AP@50: Plastic -0.7080, Paper/Cardboard -0.8244, Metal -0.7203, Organic/Trash -0.4678 (Glass unchanged at 0.0000) |

Class verdicts, stated explicitly:

- **Glass: FAIL.** v1 scores AP@50 0.0000 and recall 0.0000 on the 15 Glass boxes in 7 images; the retrain scores 0.0000 and 0.0000 on the same boxes. There is no improvement of any size, so gate C fails. The brief's v1 figure of 0.00 is correct, and the 0.8390 Glass figure in `metrics.json` is not reproducible from the shipped checkpoint.
- **Organic/Trash: FAIL.** v1 scores AP@50 0.4746 over 359 instances; the retrain scores 0.0068, a regression of 0.4678, so gate D fails. The brief's v1 figure of 0.14 matches no measurement on record: the values are 0.1724 on the original 607-image split and 0.4746 on this one, and the gate uses 0.4746 because this is the split the audit is defined on. A v2 that beat 0.14 would still be behind v1.
- **Without leakage.** Both verdicts come from the rebuilt split, which holds 0 cross-split source-stem groups and the same manifest for every run, so neither is a leakage artifact. Gate B, whether v2 trained on that rebuilt train set, is not verified; it could not turn either FAIL into a PASS, because the retrain has no Glass or Metal true positives at all and Organic/Trash reaches one seventh of v1's AP@50.

Decision rule as written:

- **GO** to deployment review if A and B pass, E passes, and at least one of C or D passes without the other regressing.
- **NO-GO** if A or B fails (the numbers cannot be trusted), or if E fails.
- **HOLD** while any input in section 9 is missing.

**Verdict: NO-GO.**

- A passes, so the numbers are comparable. E fails on the arithmetic: overall mAP@50 is 0.5441 below v1 and every class that v1 detects regresses by far more than the 0.02 tolerance. C and D fail as well. No rule reading produces a GO.
- The verdict is about the checkpoints that exist. The retrain meets the reviewer's training settings on paper and still scores below the 3-epoch smoke run, which is a sign the run itself went wrong rather than a settled result for the approach: no Glass or Metal true positives, a metrics file that claims 0.8070 for the same file, and a class omitted from its own per-class block. The same gates apply unchanged to the next checkpoint.
- Gate B is recorded as unverified rather than failed. The verdict does not depend on it, because E fails regardless.

C is deliberately weak and D is strict: 15 boxes cannot support a stronger Glass rule, while 359 Organic/Trash instances on this split can support a strict rule.

## 9. What would change the verdict

| # | Needed | Why it matters | Who can supply it |
|---|---|---|---|
| 1 | a v2 checkpoint that reproduces its own committed metrics on this split | the shipped file measures 0.0318 against a claimed 0.8070, so either the wrong file was committed or the evaluation used different labels | AI-2A (Katrin) |
| 2 | the `split_manifest.json` SHA-256 (or the training log) behind the run | turns gate B from a declaration into evidence | AI-2A |
| 3 | class balancing or extra augmentation for Glass and Organic/Trash, as the reviewer asked | `cls_pw` is 0.0 and no balancing argument was used, and those are the two classes the gate is strict about | AI-2A |
| 4 | v2 weights at a distinct, loadable path, with v1 left in place | the PR currently deletes `ai/models/yolov8n_cleanops_best.pt` and adds `yolov8n_cleanops_best (2).pt` | AI-2A |

Closed since the first draft of this document: the dataset (export reachable, split rebuilds to the audited manifest) and the existence of v2 checkpoints (two supplied, both measured here).

## 10. Result table

| Metric | v1 (601 split, audited) | v2 retrain (601 split, audited) | v2 retrain (self-reported by AI-2A) | v2 smoke run (601 split, audited) | Gate |
|---|---:|---:|---:|---:|---|
| mAP@50 | 0.5759 | **0.0318** | 0.8070 | 0.0709 | E |
| mAP@50-95 | 0.4374 | 0.0193 | 0.4694 | 0.0434 | E |
| Precision | 0.8900 | 0.0652 | 0.8522 | 0.3067 | E |
| Recall | 0.4961 | 0.1763 | 0.7052 | 0.1541 | E |
| Plastic P / R / AP@50 | 0.8648 / 0.7250 / 0.8132 | 0.2633 / 0.2698 / 0.1052 | not reported / not reported / 1.0000 | 0.2258 / 0.4388 / 0.2448 | E |
| Paper/Cardboard P / R / AP@50 | 0.8888 / 0.7889 / 0.8712 | 0.0238 / 0.4833 / 0.0468 | not reported / not reported / 0.6306 | 0.0444 / 0.2389 / 0.0471 | E |
| Glass P / R / AP@50 | 1.0000 / 0.0000 / 0.0000 | 0.0000 / 0.0000 / 0.0000 | not reported / not reported / 0.8390 | 1.0000 / 0.0000 / 0.0000 | C |
| Metal P / R / AP@50 | 0.8817 / 0.6378 / 0.7203 | 0.0000 / 0.0000 / 0.0000 | not reported / not reported / 0.7585 | 0.0937 / 0.0595 / 0.0294 | E |
| Organic/Trash P / R / AP@50 | 0.8147 / 0.3287 / 0.4746 | 0.0390 / 0.1281 / 0.0068 | not reported (class omitted) | 0.1694 / 0.0334 / 0.0332 | D |
| Test images / instances | 601 / 1,621 | 601 / 1,621 | 601 declared / not reported | 601 / 1,621 | A |
| `split_manifest.json` SHA-256 | `8462bab7...09040b0` | `8462bab7...09040b0` | not recorded | `8462bab7...09040b0` | A, B |
| Weights SHA-256 | `29a91d93...d5685885` | `89a19a71...965c88` | same file as the audited run | `8fdc7723...ee23bb` | A |

Per class with AP@50-95 and instance counts, both sides, audited:

| Class | Instances | v1 P | v1 R | v1 AP@50 | v1 AP@50-95 | v2 P | v2 R | v2 AP@50 | v2 AP@50-95 | AP@50 change |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| Plastic | 882 | 0.8648 | 0.7250 | 0.8132 | 0.6470 | 0.2633 | 0.2698 | 0.1052 | 0.0639 | -0.7080 |
| Paper/Cardboard | 180 | 0.8888 | 0.7889 | 0.8712 | 0.6969 | 0.0238 | 0.4833 | 0.0468 | 0.0286 | -0.8244 |
| Glass | 15 | 1.0000 | 0.0000 | 0.0000 | 0.0000 | 0.0000 | 0.0000 | 0.0000 | 0.0000 | 0.0000 |
| Metal | 185 | 0.8817 | 0.6378 | 0.7203 | 0.5475 | 0.0000 | 0.0000 | 0.0000 | 0.0000 | -0.7203 |
| Organic/Trash | 359 | 0.8147 | 0.3287 | 0.4746 | 0.2956 | 0.0390 | 0.1281 | 0.0068 | 0.0040 | -0.4678 |
| all | 1,621 | 0.8900 | 0.4961 | 0.5759 | 0.4374 | 0.0652 | 0.1763 | 0.0318 | 0.0193 | -0.5441 |

## 11. Reproducing this document

```bash
# 1. rebuild the audited split from the export (17 s on the team's export)
python scripts/analytics/build_leakage_free_split.py --source-root TACO_clean \
    --output-dir TACO_clean_grouped --seed 42
# expect 4,801 / 602 / 601 images and a test split with 1,621 instances and 15 Glass boxes,
# and a split_manifest.json hashing to 8462bab7...09040b0

# 2. re-audit the split (rewrites split_verification.json: keep its evaluation block)
python scripts/analytics/verify_leakage_free_split.py --after-dataset-root TACO_clean_grouped \
    --annotations-json TACO/data/annotations.json

# 3. every side, same images, same harness
python scripts/analytics/evaluate_model_on_split.py \
    --weights ai/models/yolov8n_cleanops_best.pt --grouped-root TACO_clean_grouped \
    --label v1 --out docs/analytics/model_evaluation_v1_601_split.json
python scripts/analytics/evaluate_model_on_split.py \
    --weights "/path/to/yolov8n_cleanops_best (2).pt" --grouped-root TACO_clean_grouped \
    --label v2 --out docs/analytics/model_evaluation_v2_601_split.json
```

The recorded v1 figures are read from `docs/analytics/split_verification.json`; the reproduced tables and hashes are in `docs/analytics/model_evaluation_v1_601_split.json` and `docs/analytics/model_evaluation_v2_601_split.json`; the published baseline for the original split is in `docs/analytics/model_evaluation_report.md`; the self-reported v2 figures are in `ai/models/metrics.json` at commit `96d1c67` on branch `katrinfayez123-patch-2`.
