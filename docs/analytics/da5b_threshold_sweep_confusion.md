# DA-5B: evaluation gate, threshold calibration and confusion pairs

**Project:** CleanOps - waste reporting and cleaning operations  
**Task:** DA-5B (Package 09, Sprint 4) - automated v1 vs v2 promotion gate, threshold sweep, KPI dictionary sync  
**Measured:** 2026-12-23T22:28:26+00:00 (test) and 2026-12-23T22:11:47+00:00 (valid), CPU, ultralytics 8.4.254, torch 2.14.1+cu130

---

## 1. Two splits, two different jobs

| Split | Images / boxes | What it is used for |
|---|---|---|
| test (audited, leakage-free) | 601 / 1621 | the fixed promotion measurement only; threshold selection stays off it |
| valid | 602 / 1761 | the operating-point calibration, because that is the population the thresholds are set for |

Threshold selection on the test split would tune the cut-off to the exam that the promotion gate then reports on. The test numbers below are therefore reported once and not used to choose a threshold.

## 2. Split identity evidence

| Check | Result |
|---|---|
| manifest | `dataset_v2_manifest.json`, dataset fingerprint `04778364116b1d49...` matches the trusted DA-5A value |
| manifest bytes | `439d947c22ba93cd...` matches the pinned file hash |
| per-file image hashes | 601 matched, 0 mismatched |
| label identity | verified against a pinned digest |
| rebuild anchor | `build_dataset_v2.py --seed 42` reproduced dataset fingerprint `04778364...` (6,314 files, 5,111 / 602 / 601) |
| label digest computed from the on-disk bytes | `59c1e166610af88696d8feb371e2b7c4c3688943aec1346a36121eefbb9b103a` |

Image identity is proven file by file against the manifest. Label identity rests on a digest over the label bytes themselves, pinned only after an independent anchor: `build_dataset_v2.py --seed 42` was run over the export and reproduced the committed dataset fingerprint `04778364...` exactly (6,314 files, train 5,111 / valid 602 / test 601), and the label digest of that build's test split is the pinned value `59c1e166610af88696d8feb371e2b7c4c3688943aec1346a36121eefbb9b103a`. A same-count label edit changes that digest, so the gate would refuse it. Without the pinned digest the gate reports NOT VERIFIED and the verdict is HOLD rather than PASS.

## 3. v1 reproduction on the audited test split

| Metric | This run | DA-4 recorded | Delta |
|---|---:|---:|---:|
| mAP@50 | 0.5759 | 0.5759 | 0.0 |
| mAP@50-95 | 0.4374 | 0.4374 | 0.0 |
| Precision | 0.89 | 0.89 | 0.0 |
| Recall | 0.4961 | 0.4961 | 0.0 |

| Class | Instances | Precision | Recall | AP@50 | AP@50-95 |
|---|---:|---:|---:|---:|---:|
| Plastic | 882 | 0.8648 | 0.725 | 0.8132 | 0.647 |
| Paper/Cardboard | 180 | 0.8888 | 0.7889 | 0.8712 | 0.6969 |
| Glass | 15 | 1.0 | 0.0 | 0.0 | 0.0 |
| Metal | 185 | 0.8817 | 0.6378 | 0.7203 | 0.5475 |
| Organic/Trash | 359 | 0.8147 | 0.3287 | 0.4746 | 0.2956 |

Every value lands on the DA-4 record to four decimals, on ultralytics 8.4.254 rather than the 8.4.244 the audit used.

## 4. Threshold calibration on the valid split

Box-level (micro) numbers count every box; macro averages the five classes and is dragged down by Glass, which v1 never detects.

| Conf | Micro P | Micro R | Micro F1 | Macro P | Macro R | TP | FP | FN | FP / image | Images with >=1 FP | Background FP / image |
|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| 0.20 | 0.3627 | 0.6087 | 0.4545 | 0.5669 | 0.6519 | 1072 | 1884 | 689 | 3.1296 | 242 / 602 | 0.1533 |
| 0.25 | 0.4001 | 0.59 | 0.4768 | 0.6141 | 0.6383 | 1039 | 1558 | 722 | 2.588 | 206 / 602 | 0.1067 |
| 0.30 | 0.4326 | 0.5707 | 0.4922 | 0.6513 | 0.6233 | 1005 | 1318 | 756 | 2.1894 | 168 / 602 | 0.08 |
| 0.35 | 0.4652 | 0.5588 | 0.5077 | 0.6771 | 0.6142 | 984 | 1131 | 777 | 1.8787 | 138 / 602 | 0.0667 |
| 0.40 | 0.4908 | 0.5434 | 0.5158 | 0.6985 | 0.6004 | 957 | 993 | 804 | 1.6495 | 113 / 602 | 0.0467 |
| 0.45 | 0.5135 | 0.5287 | 0.521 | 0.7202 | 0.5899 | 931 | 882 | 830 | 1.4651 | 94 / 602 | 0.0333 |
| 0.50 | 0.5348 | 0.5111 | 0.5226 | 0.7377 | 0.5779 | 900 | 783 | 861 | 1.3007 | 75 / 602 | 0.0333 |

The valid population is much harder than the test set on precision: at 0.25 the model emits 2.6 false boxes per image and 206 of 602 images carry at least one, against 0.54 per image on test. That is why the cut-offs cannot be taken from the test run, and why the earlier 0.40 / 0.45 numbers were withdrawn.


The background column is measured on the 150 official DA-5A hard negatives, reproduced from the committed manifest and checked against its per-file SHA-256 values (150 of 150 match). They are bbox-free crops of waste photographs, not photographs of empty streets, so they bound the false-positive floor on background rather than describing how the model behaves on a clean street.

## 5. Confusion pairs (valid, confidence 0.25)

| Ground truth | Predicted as | Boxes |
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

Misses dominate, not misclassification: objects that produced no box, then background boxes predicted as Plastic or Organic/Trash. Cross-material confusion between the five classes is small, consistent with the DA-4 finding that the failures are localisation failures on small objects.

## 6. What the cut-offs are, and are not

**Provisional shadow values, not production recommendations.** They are measured, they are reproducible, and they are explicitly separate from anything that should ship. The TAU_DET bar below is this harness's proposal, not a team requirement, so "unresolved" means no measured threshold met the proposed bar, not that a product requirement failed.

| Setting | Today | Provisional | Status |
|---|---:|---:|---|
| CONF_THRESHOLD (`ai/inference/app.py:440`) | 0.25 | 0.50 | provisional, top of the measured grid |
| TAU_DET (`ai/inference/pipeline.py:203`) | 0.40 | unresolved | no threshold in 0.20-0.50 met the declared precision-first rule |

- CONF_THRESHOLD 0.50: highest box-level (micro) F1 in the grid: precision 0.5348, recall 0.5111, F1 0.5226, 1.3007 false positives per image. It is the top of the grid, so the measurement says "at least this", not "exactly this"; a wider grid may move it. Source split: `valid`, and the gate run on test emits no cutoffs at all.
- TAU_DET: UNRESOLVED against a proposed bar (box-level precision 0.90, recall >= 75% of the F1 point; this harness's proposal, not a project rule): no threshold in 0.20-0.50 met it, so no TAU_DET is recommended from this measurement. Either widen the grid, improve the model, or agree a different bar.

## 7. How the application actually uses these two numbers

| Setting | Where | What it does |
|---|---|---|
| `CONF_THRESHOLD` (0.25) | `ai/inference/app.py:440` | the confidence passed into model inference on the API path, so boxes below it never exist downstream |
| `CONFIDENT_THRESHOLD` (0.50) | `ai/inference/app.py:279` | only adds a `low_det_conf` flag to a detection; it never drops a box |
| `TAU_DET` (0.40) | `ai/inference/pipeline.py:203` | filters detections before severity aggregation, so a box below it still reaches the client but is ignored by the severity score |

These are two different entry points, not two gates in one call path. `ai/inference/app.py` is the HTTP service: it imports only `HAZARD_WEIGHTS` and `map_label_to_class` from the pipeline module and never applies `TAU_DET`, so on the API path a box above `CONF_THRESHOLD` reaches the client regardless of `TAU_DET`. `SeverityPipeline` in `ai/inference/pipeline.py` is where `TAU_DET` filters detections before severity aggregation, and today the in-repo callers of that class are the pipeline tests (`ai/tests/test_pipeline_e2e.py`). So the two numbers should be read as one cut-off for the API and one for the severity pipeline, not as a stricter gate layered on the same request, and a 0.50 API value with TAU_DET left at 0.40 is a pair across two surfaces rather than an inconsistency. Because TAU_DET multiplies area by confidence in the severity score, its rule is precision-first while the API cut-off is balanced.

## 8. Gates and exit codes

| Gate | Rule |
|---|---|
| A. Comparability | trusted manifest, pinned file hash, per-file image hashes, label identity, 601 / 1,621, five classes |
| B. Leakage | a hashed training record carrying both the evaluated checkpoint SHA-256 and the dataset fingerprint of the evaluated manifest |
| C. Glass | Glass AP@50 > 0 and Glass recall > 0 |
| D. Organic/Trash | AP@50 >= the v1 value 0.4746 |
| E. No collateral damage | overall mAP@50 >= 0.5759 and no class below its v1 AP@50 by more than 0.02 |
| Decision | GO needs A and B and E plus one of C/D passing while the other does not decline at all (rounding epsilon 5e-5); NO-GO when A, B or E fails; HOLD when an input is missing |

| Exit code | Meaning |
|---|---|
| 0 | GO, or a reproduction that matches the recorded baseline |
| 1 | NO-GO: the gates ran and the checkpoint failed them |
| 2 | bad arguments or a missing dependency (nothing measured) |
| 3 | unusable dataset |
| 4 | refused split: not the audited 601 / 1,621 split |
| 5 | HOLD: the gates ran but an input they need is missing |

## 9. Provenance

| Number | Source |
|---|---|
| test metrics | `docs/analytics/model_evaluation_v1_601_split.json`, weights SHA-256 `29a91d937e24...` |
| valid sweep and confusion | `docs/analytics/da5b_sweep_valid_602.json`, same weights, one prediction pass at conf 0.001, greedy IoU 0.5 matching |
| baseline | `ai/models/metrics.json` and `docs/analytics/model_comparison_v1_v2-43b603ac.md` section 3 |
| split identity | `docs/analytics/dataset_v2_manifest.json` (fingerprint 04778364...) |
| background floor | the 150 official DA-5A hard negatives, reproduced from the committed manifest and verified byte for byte (150 of 150 SHA-256 match); bbox-free crops, **not** street photographs |
| current defaults | `ai/inference/app.py` lines 279 and 440, `ai/inference/pipeline.py` line 203 |

## 10. Reproducing this

```bash
# gate evaluation on the audited test split (exit 0 GO/PASS, 1 NO-GO, 4 refused, 5 HOLD)
python scripts/analytics/evaluate_model_on_split.py \
    --weights ai/models/yolov8n_cleanops_best.pt --label v1-baseline \
    --data <DATASET_ROOT> --split test --imgsz 640 --batch 8 \
    --expect-label-digest <PINNED_DIGEST> \
    --out-json docs/analytics/model_evaluation_v1_601_split.json \
    --out-md docs/analytics/model_evaluation_v1_601_split.md

# threshold calibration on valid (never on test)
python scripts/analytics/evaluate_model_on_split.py \
    --weights ai/models/yolov8n_cleanops_best.pt --label v1-calibration \
    --data <DATASET_ROOT> --split valid --imgsz 640 --batch 8 \
    --allow-nonstandard-split --skip-gates \
    --background-root <BACKGROUND_DIR> \
    --out-json docs/analytics/da5b_sweep_valid_602.json
```
