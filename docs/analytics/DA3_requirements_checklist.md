# DA-3 requirements checklist

Task: DA-3 Leakage-Free Split Builder & Dataset-vs-Model Error Synthesis (Package 07)
Checked against the brief as pasted by Marco on 15 December 2026.
Every "met" line below points at the file, section or number that proves it.

## A. Reproducible leakage-free group split builder

| # | Requirement | Status | Evidence |
|---|---|---|---|
| A1 | `scripts/analytics/build_leakage_free_split.py` clusters all TACO_clean images into connected components linking the same `.rf.` source stem OR a cross-image pHash Hamming distance <= 4 (0-64) | met | `split_report.json` -> `linking`: 6,004 images, 333 source stems, 5,671 stem links, 2 pHash links, 331 components, largest component 55 images, 0 single-image components. pHash cutoff is `--hash-threshold`, default 4, validated 0-64 |
| A2 | Whole components assigned atomically to train / valid / test at roughly 80/10/10 | met | 4,801 / 602 / 601 images (79.96% / 10.03% / 10.01%); `split_summary.splits.*.components` = 266 / 33 / 32; no component appears in two splits (`leakage_verification.cross_split_source_stem_groups` = 0) |
| A3 | Stratified by rare classes such as Glass and Paper/Cardboard | met | `rare_class_repairs`: 2 Glass components moved between valid and test. Glass share of boxes: train 3.01%, valid 4.66%, test 0.93%. Paper/Cardboard: 7.93% / 7.89% / 11.10% |
| A4 | Deterministic `--seed` flag | met | `--seed 42` recorded in `split_report.json`; unit test `test_seed_is_deterministic` proves two runs with the same seed produce an identical assignment |
| A5 | Non-destructive `--output-dir` writing `data.yaml` + `train/`, `valid/`, `test/` | met | Build written to a separate tree (`leakage_free/`) containing `data.yaml`, `split_manifest.json`, `split_report.json`, `train|valid|test/{images,labels}`; source tree untouched (unit test `test_output_is_non_destructive`); 6,004 images and 18,434 boxes preserved |

## B. Empirical leakage proof with the repository's own audit

| # | Requirement | Status | Evidence |
|---|---|---|---|
| B1 | Run `scripts/analytics/analyze_training_dataset.py` against the newly built clean split | met | `docs/analytics/split_verification.json`: the verifier copies both trees into a sandbox and re-runs the repository audit on each, so the audited metrics JSON is never overwritten |
| B2 | `cross_split_groups` (.rf. source stems) = 0 | met | 229 -> **0**; cross-split images 5,446 -> **0** (`checks[0]`, `checks[1]`) |
| B3 | pHash candidate pairs (<= 4 bits) across train/valid, train/test, valid/test = 0, or residual hits documented | met | train-valid 88 -> **0**, train-test 127 -> **0**, valid-test 15 -> **0**; exact 0-bit matches 41 / 45 / 10 -> **0 / 0 / 0**. No residual hits, so nothing to inspect |
| B4 | Before-vs-after split image/box counts and class balance table (Train, Valid, Test %) | met | `split_verification.json` -> `before`, `after`, `class_balance_before`, `class_balance_after`; rendered in the PDF section 5 and section 6.1 |

## C. Unit test

| # | Requirement | Status | Evidence |
|---|---|---|---|
| C1 | Lightweight unit test with synthetic dummy files proving connected-component grouping keeps linked stems/hashes inside one split | met | `tests/test_build_leakage_free_split.py`: linked stems, linked hashes and unlinked files; asserts linked items share a split, components stay whole, ratios hold, seed is deterministic, output is non-destructive |
| C2 | `pytest -q` passes | met | 10 passed in 0.77 s |

## D. Dataset-vs-model error synthesis

| # | Requirement | Status | Evidence |
|---|---|---|---|
| D1 | `docs/analytics/dataset_model_synthesis.md` + `docs/analytics/CleanOps_Dataset_Model_Synthesis.pdf` | met | Both regenerated from the repository metrics files; PDF is 10 pages |
| D2 | 2-3 publication-quality charts in `docs/analytics/figures/` | met | `dataset_model_link.png`, `class_composition_vs_performance.png`, `leakage_exposure.png` (three charts), each with a source note; `yolo_confusion_matrix.png` is referenced, not redrawn |
| D3 | Charts link per-class box share and `small_le_1pct` share to per-class Precision, Recall and mAP@50 | met | Figure 1 (box share vs mAP@50; sub-1% share vs recall, bubble = test instances), Figure 2 (size bands vs P/R/mAP@50); section 2 carries the numbers (Plastic 51.2% of boxes, Organic/Trash 29.1% with 89.9% of boxes at or below 1% of image area, Glass 3.0% and 97.6% tiny) |
| D4 | Explain the specific confusion traps from `ai/class_mapping.json`: Glass bottle, Metal bottle cap and Metal lid mapping to Plastic; Cigarette and Broken glass being tiny | met | Section 3: Bottle, Bottle cap, Cup, Lid, Straw are majority-material overrides into Plastic; the 18-class export has no glass-bottle, metal-cap or metal-lid class at all; the only Glass signal is Broken glass, 550 boxes, 97.6% at or below 1% of image area, in 31 training images |
| D5 | Quantify how optimistic the 42.14% mAP@50 baseline may be because of leaked `.rf.` pairs | met, with a finding that contradicts the brief's hypothesis | Section 4 quantifies the exposure from the audit; section 6.1 measures it: same weights score **42.24% mAP@50 on the original test split** (reproducing the published 42.14%, identical precision and recall) and **57.59% on the rebuilt split**, a change of **+15.35 points**. The baseline was not optimistic. It was not held out, so the number had no standing as a held-out estimate, but the leakage did not inflate it. Glass is the one class that falls (11.09% -> 0.00%, on 12 test images) |
| D6 | Concrete prioritized retraining plan (v2 clean-split checklist) for the AI team | met | Section 5: P0 reconcile `ai/models/metrics.json` (mAP50 0.3916) against `model_evaluation_report.md` (0.4214); then the clean-split training run, the Glass and Cigarette/Broken-glass handling, the class-mapping decision, and the evaluation protocol |

## E. Verification and submission

| # | Requirement | Status | Evidence |
|---|---|---|---|
| E1 | `py_compile` passes cleanly on `build_leakage_free_split.py` | met | Clean on all four files (`build_leakage_free_split.py`, `verify_leakage_free_split.py`, `build_dataset_model_synthesis.py`, the test) |
| E2 | `pytest -q` passes cleanly | met | 10 passed |
| E3 | Before/after split verification JSON summary | met | `docs/analytics/split_verification.json`, verdict `pass`, plus the `evaluation` block with the two mAP runs |
| E4 | Multi-page PDF with a TOC that matches its actual pages | met | 10 pages; 10 TOC entries (Executive summary through section 7) verified page by page: 0 mismatches (`pdf_toc_check.json`) |
| E5 | Open PR to main (after PR #15) and attach the PR URL and PDF link on the Portal | **not met, by instruction** | Marco handles the PR himself; this task was scoped to no git and no GitHub writes. The package is staged at its final repo paths so the PR is a straight copy-in |
| E6 | Deliver into a Drive subfolder named "Task 3" | met (Marco's addition, not in the brief) | Drive folder "Task 3" under the CleanOps DA-2 docs folder: https://drive.google.com/drive/folders/13akLGcB69ZJBE5edR225sqkHDcinWsXt |

## Gaps and caveats, stated plainly

1. **The leakage hypothesis did not hold in the direction expected.** The brief anticipated that leaked pairs made 42.14% optimistic. Measured with the current weights, the rebuilt split scores 15.35 points higher. No retraining happened, so this is a split effect: the two test sets are different sets of images (607 vs 601), and part of the delta is test-set composition rather than leakage. The claim the evidence supports is narrower than the brief's: the old number was not a held-out measurement, and the size of the effect had to be measured, not assumed.
2. **Glass on the rebuilt test split is noise.** 12 images, 15 boxes, mAP@50 0.00%. Any Glass conclusion needs more test instances, which the 80/10/10 split cannot supply from 550 boxes.
3. **The weights are 5-class, the dataset labels are 18-class.** The evaluation maps labels through `ai/class_mapping.json` (`taco_class_id_to_cleanops_id`). That mapping reproduces the published per-class numbers closely (Plastic 64.98% vs 65.1% reported, Organic/Trash 17.64% vs 17.2%, Glass 11.09% vs 10.7%), which is the check that the harness is the same one behind the report.
4. **PR and Portal upload are open.** They are Marco's steps; nothing in this package writes to GitHub.
