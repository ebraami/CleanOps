# CleanOps Training Dataset Analysis Report

**Purpose:** Graduation defense dossier - empirical analysis of the YOLOv8 training dataset<br>
**Dataset analyzed:** `TACO_clean` YOLO export; 3-way train/validation/test split<br>
**Audit date:** 2026-12-13 (Africa/Cairo)<br>
**Analysis implementation:** `scripts/analytics/analyze_training_dataset.py`<br>
**Report builder:** `scripts/analytics/build_dataset_analysis_report.py`

## Executive Summary

This audit parsed **6,004 images** and **18,434 valid ground-truth boxes** from the three dataset splits. The split contains 4,817 training images (80.2%), 580 validation images (9.7%), and 607 held-out test images (10.1%).

The labels were read in their original **18-class YOLO taxonomy** and mapped using the checked-in `ai/class_mapping.json` to the five canonical CleanOps classes. A separate crosswalk documents the 60 fine-grained categories in TACO's COCO taxonomy; these are not 60 labels present in the training export.

The largest class accounts for **51.2%** of boxes; the smallest accounts for **3.0%**. The largest-to-smallest box-count ratio is **17.16:1**. This imbalance should be addressed with training-only sampling/augmentation experiments and validation-set monitoring.

Cross-split duplicate screening found **0 SHA-256 exact-file groups**, but also **96 exact 64-bit pHash pair matches** across split comparisons and 230 pHash pairs within the 4-bit threshold. A filename-prefix audit found 229 source-stem groups spanning multiple splits (5,446 images, 90.7%). A visual review of 36 sampled pairs found same-scene or near-identical photos in all three split comparisons. The current export therefore does **not** support a zero-near-duplicate-leakage claim.

Severity results in this report are a **ground-truth projection** through the repository's current rule-based scoring formula. They are not model-predicted severity and do not represent human severity annotations.

## 1. Scope, Data Lineage, and Method

The analysis uses `TACO_clean/data.yaml` and the YOLO label files under `train/`, `valid/`, and `test/`. The images and labels are read-only; the script does not alter source files. Class IDs are transformed in memory using `ai/class_mapping.json`.

The repository also contains `TACO/data/annotations.json`, the original TACO COCO taxonomy with 60 category names. The TACO source paper describes 1,500 images and 4,784 annotations [1]; those counts describe the COCO source view and are not interchangeable with the 6,004-image YOLO export audited here. The 60-to-5 table in Section 7 is a documented taxonomy crosswalk; empirical box counts in this report come only from the actual 18-class YOLO labels.

| Split | Images | Ground-truth boxes | Images with at least one box |
|---|---:|---:|---:|
| Train | 4,817 | 14,684 | 4,817 |
| Validation | 580 | 1,929 | 580 |
| Test | 607 | 1,821 | 607 |
| **Total** | **6,004** | **18,434** | **6,004** |

The detailed split audit found: missing_label_files = 0; orphan_label_files = 0; empty_label_files = 0; malformed_label_rows = 0; class_ids_out_of_range = 0; invalid_box_geometry = 0; coordinates_out_of_normalized_range = 0. A zero-valued issue count means that check passed for the local files read.

## 2. Train / Validation / Test Split and Class Balance

Counts below are ground-truth boxes after applying the canonical class mapping. Percentages in each split column use that split's total boxes; the final column uses all boxes.

| CleanOps class | Train boxes (%) | Validation boxes (%) | Test boxes (%) | All boxes (%) |
|---|---|---|---|---|
| Plastic | 7,496 (51.0%) | 1,001 (51.9%) | 943 (51.8%) | 9,440 (51.2%) |
| Paper/Cardboard | 1,207 (8.2%) | 152 (7.9%) | 153 (8.4%) | 1,512 (8.2%) |
| Glass | 452 (3.1%) | 54 (2.8%) | 44 (2.4%) | 550 (3.0%) |
| Metal | 1,251 (8.5%) | 162 (8.4%) | 156 (8.6%) | 1,569 (8.5%) |
| Organic/Trash | 4,278 (29.1%) | 560 (29.0%) | 525 (28.8%) | 5,363 (29.1%) |

![Grouped class distribution across train, validation, and test](figures/split_class_distribution.png)

The grouped chart compares within-split class percentages. It is more informative than comparing raw box totals because the three split sizes differ. Class percentages do not, by themselves, prove random stratification; the source-image grouping and near-duplicate audit are reported separately below.

## 3. Cross-Split Leakage and Perceptual Near-Duplicate Audit

Every image was compared across train-validation, train-test, and validation-test. SHA-256 detects identical file bytes. The dHash was calculated at 64 bits after checking eight rotations/reflections and retaining a canonical orientation-invariant hash. The pHash used low-frequency DCT coefficients from an EXIF-oriented 32 x 32 grayscale image. For each perceptual method, pairs with Hamming distance <= 4/64 were logged as candidates; no hash threshold is a universal proof of visual identity, so close candidates require image review.

**Exact-file result:** 0 cross-split SHA-256 duplicate groups across 0 images.

**Filename-prefix grouping:** the prefix before `.rf.` (case preserved) yields 333 distinct groups. 229 groups occur in more than one split and contain 5,446 images (90.7% of the export). The number of overlapping groups by pair is shown below.

| Split pair | Source-prefix groups appearing in both |
|---|---|
| train / valid | 177 |
| train / test | 179 |
| valid / test | 127 |

| Split pair | dHash candidate pairs (<= 4) | dHash min distance | pHash candidate pairs (<= 4) | pHash min distance |
|---|---|---|---|---|
| train / valid | 771 | 1 | 88 | 0 |
| train / test | 875 | 1 | 127 | 0 |
| valid / test | 114 | 1 | 15 | 0 |

The 36 visually reviewed pairs are a sample, not an exhaustive review of all 230 pHash candidates. Each comparison type included same-scene or near-identical views. This confirms cross-split near-duplicate leakage even though exact SHA-256 and exact orientation-normalized dHash matches are zero. The dHash threshold produces 1760 candidates and is treated as a broad screen because dHash can collide on similar outdoor textures. Filename-prefix overlap is used as supporting grouping evidence; it is not treated as proof that every image under a prefix is a duplicate.

![Visually reviewed near-duplicate examples from different splits](figures/cross_split_near_duplicate_examples.png)

The final exported files contain cross-split near-duplicates despite the grouping claim in the training notebook. Before using current test metrics as an unbiased estimate, cluster images by source identity and perceptual similarity, assign each group wholly to one split, then retrain and evaluate with a newly frozen test set. Do not move individual duplicate files without moving their full source-image group.

**Limitations:** perceptual hashes can miss substantial crops or edits and can produce false positives for visually similar street scenes. This audit is an image-level similarity screen; it does not identify shared video bursts, adjacent frames, or common scene provenance unless the rendered images are sufficiently similar.

## 4. Bounding-Box Geometry and Object Scale

For each valid YOLO row, normalized width and height were measured relative to its image. Area is `normalized_width x normalized_height`; aspect ratio is `width / height`. Box coordinates were clipped to the image boundary for coverage calculations. Scale categories are explicit analysis cutoffs, not universal YOLO or COCO standards: **small <= 1%**, **medium >1% to 10%**, and **large >10%** of image area.

| Geometry measure | Min | Median | Mean | Max |
|---|---:|---:|---:|---:|
| Box width (px) | 1.00 | 23.00 | 45.26 | 415.50 |
| Box height (px) | 1.00 | 24.00 | 45.12 | 415.00 |
| Normalized box area (% image) | 0.00 | 0.32 | 2.73 | 94.50 |
| Aspect ratio (w/h) (ratio) | 0.04 | 1.00 | 1.27 | 26.00 |

| CleanOps class | Small boxes | Medium boxes | Large boxes | Median area (% image) |
|---|---:|---:|---:|---:|
| Plastic | 5,499 | 3,065 | 876 | 0.67% |
| Paper/Cardboard | 683 | 576 | 253 | 1.48% |
| Glass | 537 | 7 | 6 | 0.02% |
| Metal | 989 | 472 | 108 | 0.67% |
| Organic/Trash | 4,822 | 439 | 102 | 0.04% |

![Bounding-box area and aspect-ratio distributions](figures/bbox_area_and_aspect_distribution.png)

Small objects matter because a box spanning few pixels is more sensitive to image resize, blur, occlusion, and annotation boundary variation. The high-risk source labels below are counted as they appear in the 18-class training export.

| Source label | Boxes | Small (<=1%) | Small share | Median area |
|---|---|---|---|---|
| Cigarette | 2,801 | 2,764 | 98.7% | 0.02% |
| Bottle cap | 1,803 | 886 | 49.1% | 1.05% |
| Pop tab | 359 | 338 | 94.2% | 0.04% |
| Styrofoam piece | 423 | 219 | 51.8% | 0.92% |
| Unlabeled litter | 2,021 | 1,838 | 90.9% | 0.07% |

Cigarette, Bottle cap, and Pop tab should be reviewed for missed tiny instances and label consistency. Styrofoam piece is mapped to Plastic; Unlabeled litter is mapped to Organic/Trash. The measured class-specific areas determine whether these labels are actually small in this export rather than assuming all instances are tiny.

## 5. Resolution and Objects per Image

The dataset contains **1 distinct stored resolutions**. Width ranges from 416 to 416 pixels (median 416); height ranges from 416 to 416 pixels (median 416). The most common stored resolutions are:

| Resolution | Images | Share |
|---|---|---|
| 416x416 | 6,004 | 100.0% |

Per image, the number of labeled objects ranges from **1** to **90**, with median **2** and mean **3.07**. The Tukey upper-fence rule (`Q3 + 1.5 x IQR`) flags 560 high-count images above 6.00 objects; these are review candidates, not automatically erroneous labels.

![Objects per image histogram](figures/objects_per_image_histogram.png)

Images with many objects can create dense-scene conditions and small object boxes. They should be included in validation examples and manually sampled during error analysis. The histogram x-axis is capped at the 99.5th percentile to keep the main distribution readable; the reported maximum and outlier count retain the full range.

## 6. Severity Mapping: Dataset Projection, Not a Learned Target

The repository implements severity as an interpretable rule. For images with boxes, total coverage is the exact union of the normalized boxes (overlapping areas counted once), the highest mapped hazard weight is selected, and object count contributes up to five items:

`score = min(10, 5 x union_coverage + 3 x highest_hazard_weight + 0.4 x min(object_count, 5))`

Levels are LOW < 2.5; MEDIUM 2.5 to <5.0; HIGH 5.0 to <7.5; CRITICAL >=7.5. The hazard weights in `ai/inference/severity_calculator.py` are Glass 0.8, Organic/Trash 0.6, Metal 0.5, Plastic 0.4, and Paper/Cardboard 0.2. The no-detection case in the service returns score 0.0 and LOW.

| Ground-truth projection | Images | Share |
|---|---:|---:|
| LOW | 2,880 | 48.0% |
| MEDIUM | 2,974 | 49.5% |
| HIGH | 147 | 2.4% |
| CRITICAL | 3 | 0.1% |

Projected score summary: min 1.00, median 2.58, mean 2.72, max 8.04.

This is a deterministic projection of annotated boxes through the current application formula. It is not an evaluation metric, not a separate severity model, and not ground-truth severity. The project documentation notes that no public severity-labeled image dataset is available. A future severity model would require independently collected, reviewed severity labels.

## 7. Class Mapping and Imbalance Assessment

### 7.1 The training labels use 18 source classes mapped to five CleanOps classes

The training export's class IDs are read from `TACO_clean/data.yaml`. The mapping below is the exact mapping applied by `ai/class_mapping.json` before YOLOv8 training.

| 18-class YOLO source label | CleanOps class | Mapping rule |
|---|---|---|
| Aluminium foil | Metal | Task-3 keyword rule |
| Bottle cap | Plastic | majority-material override (merged class) |
| Bottle | Plastic | majority-material override (merged class) |
| Broken glass | Glass | Task-3 keyword rule |
| Can | Metal | Task-3 keyword rule |
| Carton | Paper/Cardboard | Task-3 keyword rule |
| Cigarette | Organic/Trash | Task-3 keyword rule |
| Cup | Plastic | majority-material override (merged class) |
| Lid | Plastic | majority-material override (merged class) |
| Other litter | Organic/Trash | Task-3 keyword rule |
| Other plastic | Plastic | Task-3 keyword rule |
| Paper | Paper/Cardboard | Task-3 keyword rule |
| Plastic bag - wrapper | Plastic | Task-3 keyword rule |
| Plastic container | Plastic | Task-3 keyword rule |
| Pop tab | Metal | Task-3 keyword rule |
| Straw | Plastic | majority-material override (merged class) |
| Styrofoam piece | Plastic | Task-3 keyword rule |
| Unlabeled litter | Organic/Trash | Task-3 keyword rule |

The project uses majority-material overrides for Bottle, Bottle cap, Cup, Lid, and Straw, assigning those merged labels to Plastic. This preserves the training definition but collapses material-specific items into one target class; the 60-category table below makes that consequence visible.

### 7.2 Complete 60-category TACO taxonomy crosswalk

The official COCO annotation file contains 60 fine categories grouped under supercategories. Each category is mapped to the checked-in 18-class parent mapping where the supercategory matches; otherwise the notebook's ordered material-keyword rule and Organic/Trash fallback are used. This table is a documentation crosswalk. It does not claim that the TACO 60 fine labels are present in the 18-class YOLO export.

| TACO ID | TACO fine category | Supercategory / rule basis | CleanOps class |
|---|---|---|---|
| 0 | Aluminium foil | Aluminium foil: keyword rule | Metal |
| 1 | Battery | Battery: material keyword | Metal |
| 2 | Aluminium blister pack | Blister pack: material keyword | Metal |
| 3 | Carded blister pack | Blister pack: Organic/Trash fallback | Organic/Trash |
| 4 | Other plastic bottle | Bottle: majority override | Plastic |
| 5 | Clear plastic bottle | Bottle: majority override | Plastic |
| 6 | Glass bottle | Bottle: majority override | Plastic |
| 7 | Plastic bottle cap | Bottle cap: majority override | Plastic |
| 8 | Metal bottle cap | Bottle cap: majority override | Plastic |
| 9 | Broken glass | Broken glass: keyword rule | Glass |
| 10 | Food Can | Can: keyword rule | Metal |
| 11 | Aerosol | Can: keyword rule | Metal |
| 12 | Drink can | Can: keyword rule | Metal |
| 13 | Toilet tube | Carton: keyword rule | Paper/Cardboard |
| 14 | Other carton | Carton: keyword rule | Paper/Cardboard |
| 15 | Egg carton | Carton: keyword rule | Paper/Cardboard |
| 16 | Drink carton | Carton: keyword rule | Paper/Cardboard |
| 17 | Corrugated carton | Carton: keyword rule | Paper/Cardboard |
| 18 | Meal carton | Carton: keyword rule | Paper/Cardboard |
| 19 | Pizza box | Carton: keyword rule | Paper/Cardboard |
| 20 | Paper cup | Cup: majority override | Plastic |
| 21 | Disposable plastic cup | Cup: majority override | Plastic |
| 22 | Foam cup | Cup: majority override | Plastic |
| 23 | Glass cup | Cup: majority override | Plastic |
| 24 | Other plastic cup | Cup: majority override | Plastic |
| 25 | Food waste | Food waste: Organic/Trash fallback | Organic/Trash |
| 26 | Glass jar | Glass jar: material keyword | Glass |
| 27 | Plastic lid | Lid: majority override | Plastic |
| 28 | Metal lid | Lid: majority override | Plastic |
| 29 | Other plastic | Other plastic: keyword rule | Plastic |
| 30 | Magazine paper | Paper: keyword rule | Paper/Cardboard |
| 31 | Tissues | Paper: keyword rule | Paper/Cardboard |
| 32 | Wrapping paper | Paper: keyword rule | Paper/Cardboard |
| 33 | Normal paper | Paper: keyword rule | Paper/Cardboard |
| 34 | Paper bag | Paper bag: material keyword | Paper/Cardboard |
| 35 | Plastified paper bag | Paper bag: material keyword | Paper/Cardboard |
| 36 | Plastic film | Plastic bag & wrapper: material keyword | Plastic |
| 37 | Six pack rings | Plastic bag & wrapper: material keyword | Plastic |
| 38 | Garbage bag | Plastic bag & wrapper: Organic/Trash fallback | Organic/Trash |
| 39 | Other plastic wrapper | Plastic bag & wrapper: material keyword | Plastic |
| 40 | Single-use carrier bag | Plastic bag & wrapper: Organic/Trash fallback | Organic/Trash |
| 41 | Polypropylene bag | Plastic bag & wrapper: material keyword | Plastic |
| 42 | Crisp packet | Plastic bag & wrapper: Organic/Trash fallback | Organic/Trash |
| 43 | Spread tub | Plastic container: keyword rule | Plastic |
| 44 | Tupperware | Plastic container: keyword rule | Plastic |
| 45 | Disposable food container | Plastic container: keyword rule | Plastic |
| 46 | Foam food container | Plastic container: keyword rule | Plastic |
| 47 | Other plastic container | Plastic container: keyword rule | Plastic |
| 48 | Plastic glooves | Plastic glooves: material keyword | Plastic |
| 49 | Plastic utensils | Plastic utensils: material keyword | Plastic |
| 50 | Pop tab | Pop tab: keyword rule | Metal |
| 51 | Rope & strings | Rope & strings: Organic/Trash fallback | Organic/Trash |
| 52 | Scrap metal | Scrap metal: material keyword | Metal |
| 53 | Shoe | Shoe: Organic/Trash fallback | Organic/Trash |
| 54 | Squeezable tube | Squeezable tube: Organic/Trash fallback | Organic/Trash |
| 55 | Plastic straw | Straw: majority override | Plastic |
| 56 | Paper straw | Straw: majority override | Plastic |
| 57 | Styrofoam piece | Styrofoam piece: keyword rule | Plastic |
| 58 | Unlabeled litter | Unlabeled litter: keyword rule | Organic/Trash |
| 59 | Cigarette | Cigarette: keyword rule | Organic/Trash |

**Ambiguous mappings to defend:** Cigarette and Unlabeled litter map to Organic/Trash as in the training rules; Styrofoam piece maps to Plastic. Fine categories such as Glass bottle, Metal bottle cap, Glass cup, Metal lid, and Paper straw may inherit the broad parent override (Bottle, Bottle cap, Cup, Lid, Straw -> Plastic). Other no-keyword fallback examples, including Carded blister pack, Rope & strings, Shoe, and Squeezable tube, also map to Organic/Trash and should be reviewed before a later training cycle. These assignments reflect the model's merged label scheme, not a claim about each item's physical material. A future taxonomy revision should split or relabel them only with a matching model retraining and new evaluation.

### 7.3 Imbalance and training recommendations

The box-count imbalance ratio is **17.16:1** from the most frequent to the least frequent canonical class. Plastic represents 51.2%; Glass represents 3.0% of the current training export's boxes.

Recommended next experiments:

1. Before relying on current test results, rebuild the split by source-photo groups using confirmed perceptual matches and original image identity. Keep each group in only one split, then retrain and establish a new frozen test baseline.
2. Use validation-only comparisons for capped inverse-square-root class weights or a weighted sampler based on training counts; avoid aggressive inverse-frequency weights.
3. Target small Glass and underrepresented source labels with reviewed object-aware crops, scale-aware augmentation, and carefully reviewed copy-paste. Perform augmentation only after source groups are assigned to splits.
4. Review material overrides and ambiguous source labels before the next training cycle. Keep source label, canonical label, and mapping version in the annotation audit trail.
5. Do not claim improvement from augmentation or reweighting until a controlled run shows it on the same validation protocol and a final frozen test set.

![Examples of mapped training annotations across the five classes](figures/sample_annotated_grid.png)

## 8. Data-Quality Findings and Limitations

- The current analysis is scoped to the local `TACO_clean` YOLO export. The 1,500-image COCO source audit in the previous report is a distinct data view and its 4,784 annotation counts and class percentages are not substituted for the split-label counts here.
- The 60-to-5 mapping is a documented crosswalk between taxonomies. Actual model training uses the checked-in 18-to-5 mapping.
- The current split contains visually verified near-duplicate candidates across train, validation, and test; 90.7% of files belong to source-name prefixes represented in more than one split. Existing test metrics may be optimistic. The report does not call this split leakage-free.
- Hash thresholds screen for image similarity; they cannot prove common source provenance. Candidate filenames and distances are included in the machine-readable metrics JSON.
- Box geometry is derived from annotations. Label correctness and object visibility are not established solely by automated parsing.
- Severity levels are projected from the current scoring rule; no image-level severity ground truth exists in this audit.
- The analysis describes dataset composition and leakage risk; it does not claim that class imbalance alone caused model errors. See the separate [model evaluation report](model_evaluation_report.md) for test-set detection results.

## 9. Reproducibility and Defense Notes

From the repository root, with Python 3.12 and the listed libraries available:

```powershell
python scripts/analytics/analyze_training_dataset.py --dataset-root <path-to-TACO_clean> --annotations-json TACO/data/annotations.json
python scripts/analytics/build_dataset_analysis_report.py
```

The analyzer writes `docs/analytics/dataset_analysis_metrics.json` and the five PNG figures; the report builder updates this Markdown file and the defense PDF. Required libraries are NumPy, matplotlib, Pillow, PyYAML, and ReportLab. The pHash and dHash routines are implemented directly, so imagehash and pandas are not required.

### Short defense explanation

> We audited the actual three YOLO splits, remapped the 18 exported source labels using the project's versioned mapping, checked class balance and box geometry, and compared images across splits with exact and perceptual hashes. The 60 TACO COCO categories are documented as a separate crosswalk, not mistaken for the training labels. Severity frequencies are projections of the current transparent rule and are not learned severity ground truth.

## References

1. Proença, P. F., and Simões, P. (2020). TACO: Trash Annotations in Context for Litter Detection. arXiv:2003.06975. https://doi.org/10.48550/arXiv.2003.06975.
2. `ai/cleanops_data.yaml` - canonical five-class configuration.
3. `ai/class_mapping.json` and `ai/training/cleanops_yolov8_training.ipynb` - 18-to-5 training taxonomy and application order.
4. `TACO/data/annotations.json` - 60-category COCO source taxonomy.
5. `ai/inference/severity_calculator.py` and `ai/inference/app.py` - severity formula and union-coverage implementation.
6. `docs/analytics/model_evaluation_report.md` - separate test-split model evaluation and error analysis.
