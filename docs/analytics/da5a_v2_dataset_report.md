# CleanOps YOLOv8 v2 Training Dataset: Build Report and Handoff

**Project:** CleanOps, an AI-powered application for waste reporting and smart cleaning management
**Task:** DA-5A (Package 09, Sprint 4) — build a clean, balanced, enhanced YOLOv8 v2 training dataset
**Deadline:** 23 Dec 2026, 23:59 Africa/Cairo
**Status:** dataset built and verified. 6,314 images, 24,237 boxes, 0 cross-split leaks, and the audited test split is untouched at 601 images and 1,621 instances so the DA-4 numbers stay comparable.

---

## 1. What this establishes, and what it does not

Established here, measured on the team's own `TACO_clean` export:

- the audited DA-3 split is reproduced exactly (4,801 / 602 / 601 images, 1,621 test boxes, 15 Glass boxes in 7 test images; the valid and test file lists are identical, name for name, to a fresh DA-3 rebuild), so v2 is a change to *training data only*;
- a v2 dataset with the same valid and test splits, a rebalanced and de-duplicated train split, 150 street hard negatives, and labels rewritten to the five canonical CleanOps ids;
- a verification script that re-derives the leakage proof from the emitted pixels and fails the build if the manifest and the files disagree;
- a reproducible augmentation and training configuration for the tiny-object problem the DA-4 audit diagnosed.

Not established here, and not claimed:

- **no new Glass photographs.** The export contains 55 Glass images in total, all augmented variants of a handful of source photos. The Glass gain in v2 is oversampling and variant retention of those 55 images, nothing else. No image from outside the TACO export enters this dataset;
- **no new training result.** v2 is a dataset. Whether it lifts mAP is a training task (section 9), and the comparison must be made on the untouched 601-image test split;
- **no repair of ambiguous labels in the held-out split.** 25 boxes cover 70% or more of their image and every one was opened (section 7): 19 are genuine large objects and were kept, 6 are full-frame Paper/Cardboard boxes that label the background as paper. The six are named in the manifest and deliberately left in the test split, because repairing a test label would change the denominator the v1 baseline was measured on; the repair path exists and is committed for the next export.
- **no crushed or wet cardboard street samples.** The export contains none, and no external source cleared the bar: Open Images, Wikimedia Commons, Hugging Face, Kaggle and Roboflow were each checked and each failed on licence, annotation quality, class separability or reachability. Section 10 records what each one failed on.

---

## 2. The source export, measured

`TACO_clean` (public Drive folder), downloaded in full: 6,004 images and 6,004 label files, 266 MB. `data.yaml` declares the 18 original TACO classes; the labels carry those 18 ids and are mapped to the five CleanOps ids through `ai/class_mapping.json`.

| Fact | Value |
|---|---|
| Images / boxes | 6,004 / 18,434 |
| Distinct source photos (`.rf.` stems) | 333 |
| Variants per source photo | ~18 on average (max 42 per source photo, 55 in one merged component) |
| Source stems spanning more than one split | 229 (5,446 images, 90.7% of the export) |
| Median box area | 0.32% of the image |
| Boxes at or below 1% of the image | 12,530 (68.0%) |

Per class, whole export (5-class mapping):

| Class | Boxes | Images with the class |
|---|---:|---:|
| Plastic | 9,440 | 4,808 |
| Organic/Trash | 5,363 | 2,040 |
| Metal | 1,569 | 848 |
| Paper/Cardboard | 1,512 | 1,090 |
| Glass | 550 | 55 |

The rebuilt DA-3 split, reproduced from this copy with `--seed 42`: train 4,801 / valid 602 / test 601 images, 1,621 test boxes, 15 Glass boxes in 7 test images, 0 cross-split pHash pairs. That is the split the DA-4 audit is defined on, and v2 keeps it.

---

## 3. References the brief names, and how this build uses them

The card lists four exact references under Prerequisites. Each one is used here, and none is cited as background reading:

| Reference | What it contributed to this build |
|---|---|
| `ai/make_taco_clean.py` | The pipeline that produced the export v2 starts from: raw TACO -> `clean_taco.py` -> 18-class labels -> the five-class mapping. Its `REFERENCE` table (train 4,817 / 14,684, valid 580 / 1,929, test 607 / 1,821) is the independent check that the copy I downloaded is the export the team published: my measured counts match it exactly, split by split. It also documents why the export's own labels are 18-class, which is why v2 rewrites them to the five canonical ids. |
| `ai/cleanops_data.yaml` | The v1 training config: dataset layout (`train/images`, `valid/images`, `test/images`), `nc: 5` and the five class names. v2 mirrors that layout exactly in `ai/cleanops_data_v2.yaml`, so the notebook change is one `data=` argument and nothing else about the training setup moves. |
| `docs/analytics/model_comparison_v1_v2.md` | The DA-4 audit. It fixes the split identity this build has to preserve (601 test images, 1,621 instances, 15 Glass boxes in 7 images), gives the v1 baseline that makes the comparison meaningful (mAP@50 0.5759), and names the per-class failures that set the priorities here: Glass AP@50 0.0000 and Organic/Trash 0.4746 against Plastic 0.8132. Its finding that the failures are localisation failures on tiny objects, not class confusions, is why the build adds hard negatives and why the augmentation config raises the input size instead of only repeating images. |
| `docs/analytics/dataset_analysis_metrics.json` | The dataset audit that quantified the leakage this build removes and the composition it rebalances: 333 source stems, 229 of them across more than one split (5,446 images, 90.7%), 230 cross-split pHash pairs within 4 of 64 bits with 96 at distance 0, 18,434 boxes, and a clean bill on malformed geometry. I re-measured every one of those numbers on the downloaded export before building, and they match; the "before" tables in section 5 are those measurements, not a copy of the file. |

## 4. What v2 changes

Only the train split changes. valid and test are emitted exactly as the audited split has them, image for image and box for box, so a v2 score is comparable with the v1 baseline of mAP@50 0.5759 on those 601 images.

1. **Grouping (leakage).** Images are linked when they share a source stem or when their 64-bit pHash differs by at most 4 bits; connected components are the atomic unit of assignment. This is the merged DA-3 code, imported rather than copied, so the v2 split is provably the same partition.
2. **Labels rewritten to the canonical ids.** Every label row is re-parsed, coordinates clipped to [0, 1], and the 18 TACO ids rewritten as the five CleanOps ids (0 Plastic, 1 Paper/Cardboard, 2 Glass, 3 Metal, 4 Organic/Trash) that match `ai/class_mapping.json` and the backend `categories` table. A row that is malformed, non-numeric, out of range or degenerate is dropped and counted; this export had none.
3. **Redundant variants thinned (train only).** A train component that carries no Glass keeps at most 6 variants, chosen greedily for pHash diversity; components carrying Glass keep every variant. 159 components were thinned and 3,188 redundant variant files dropped, leaving 1,613 unique training images. This is the "downsample redundant near-duplicates" the brief asks for, and it is why Plastic stops dominating.
4. **Class-balanced repeats (train only).** The build searches every integer repeat vector in `{1..5}^5`, scores each by the resulting per-class box shares, and keeps the vector with the smallest L1 distance to the target shares, ties broken by the smaller dataset. Result: Plastic ×1, Paper/Cardboard ×5, Glass ×1, Metal ×4, Organic/Trash ×5 — 3,348 repeat copies. Glass needs no multiplier of its own because every Glass source image keeps all of its variants (step 3) and the images that carry Glass are repeated with the classes they co-occur with. Repeats are copies inside one split, so they cannot leak, and every copy is a named file in the manifest.

5. **Street hard negatives (train only).** From each train component with a bounding-box-free region, one 40% crop is cut from that region with a 5% margin around every box, written with an empty label: 150 images. They inherit their source component's split. This is the "street background" signal the audit asked for, and it is generated, not collected.

Augmentation is configured separately in `docs/analytics/da5a_v2_augmentation.yaml`: mosaic 1.0 with `close_mosaic` 10, hsv 0.015/0.7/0.4, scale 0.5, degrees 10, fliplr 0.5, flipud 0, mixup 0.1, erasing 0.4. That config also raises the input size to 960, because 68% of the boxes are 1% of their image or smaller. It is **experiment B**, not the comparison run: the comparison run must keep v1's 640 input size so that the only variable is the data (section 9).

---

## 5. Composition, before and after

Boxes and images-with-class per split:

| Split | Images | Boxes | Plastic | Paper/Cardboard | Glass | Metal | Organic/Trash |
|---|---:|---:|---:|---:|---:|---:|---:|
| **v2 train** | 5,111 | 20,855 | 7,751 / 3,514 | 2,055 / 1,430 | 2,249 / 189 | 2,140 / 1,071 | 6,660 / 2,700 |
| **v2 valid** | 602 | 1,761 | 774 / 493 | 139 / 115 | 82 / 7 | 66 / 58 | 700 / 182 |
| **v2 test** | 601 | 1,621 | 882 / 459 | 180 / 124 | 15 / 7 | 185 / 97 | 359 / 197 |
| v2 total | 6,314 | 24,237 | 9,407 / 4,466 | 2,374 / 1,669 | 2,346 / 203 | 2,391 / 1,226 | 7,719 / 3,079 |

Each cell is `boxes / images with the class`. The v2 test row is identical to the audited DA-3 test split.

Train class shares, which is what the model actually sees:

| Class | Before (export train) | After (v2 train) | Target |
|---|---:|---:|---:|
| Plastic | 51.1% | 37.2% | 35% |
| Organic/Trash | 29.1% | 31.9% | 35% |
| Metal | 8.5% | 10.3% | 10% |
| Paper/Cardboard | 8.2% | 9.9% | 10% |
| Glass | 3.1% | 10.8% | 10% |

Organic/Trash, the class the brief calls out: **5,363 boxes overall before, 7,719 after (+44%); 4,278 boxes in train before, 6,660 after (+56%); 2,040 images before, 3,079 after.** Its share moved from 29.1% to 31.9%, not to 35%, and that is arithmetic rather than effort: Organic/Trash and Plastic appear in the same photographs, so every extra Organic copy carries Plastic boxes with it. In the images that carry Organic/Trash the ratio of Organic boxes to Plastic boxes is fixed at about 0.86, which caps Organic's share near 32% while the other three classes hold 10% each. Reaching 35% would mean deleting Plastic images, which the brief asks us not to do ("keep clean variety"); `--train-variant-cap` is the knob for anyone who wants to trade Plastic away for it.

Glass in train: 453 boxes in 31 images → **2,249 boxes in 189 images**, achieved by keeping every variant of the 55 Glass source images and repeating them with the classes they co-occur with. The target vector is not fully reachable at a repeat cap of 5; the achieved vector and the search that produced it are recorded in the manifest.

Train image count, itemised: 1,613 unique images + 3,348 repeat copies + 150 hard negatives = 5,111.

---

## 6. Leakage verification

`scripts/analytics/verify_dataset_v2.py` walks the emitted tree, recomputes both hashes from the pixels and checks the manifest against what it measured. Result on the shipped dataset:

| Check | Result |
|---|---|
| Source stem in more than one split | 0 |
| Same image (base name) in more than one split | 0 |
| SHA-256 in more than one split | 0 |
| pHash pair within 4/64 bits across splits | 0 |
| dHash pair within 4/64 bits across splits | 0 |
| Invalid label rows (fields, class id, geometry) | 0 |
| Hard negatives carrying a box | 0 |
| Counts disagreeing with the manifest | 0 |
| **Verdict** | **passed** |

Two notes a reviewer should have:

- **The audited split is reproduced, not approximated.** The emitted valid and test image lists are identical, name for name, to a fresh rebuild of the merged DA-3 script (`build_leakage_free_split.py --seed 42`): 602 and 601 images, and the same 15 Glass boxes in 7 test images the DA-4 audit scored v1 on. The box audit in section 7 changed no label in the held-out split, by design.
- **Nothing is verified by the manifest alone.** The manifest's own check and the independent script are separate implementations; the script fails if they disagree. dHash is checked too and reports 0. dHash is a minimum over eight rotations and reflections, so it is a looser test than pHash and is not used for grouping by default (`--link-hash both` is available); it would merge visually similar but unrelated photos and rebuild the split for no gain.

---

## 7. Label audit

**Parsing.** 18,434 rows parsed. Malformed, non-numeric, out-of-range and degenerate rows: **0**. Coordinates outside [0, 1]: **0**.

**The 25 large boxes, all of them.** Boxes covering 70% or more of their image are the ones the DA synthesis figures flagged, so every one was opened rather than sampled: 25 boxes on five source photos, each rendered with its box drawn and judged on the pixels. The per-box verdict is recorded in the manifest under `large_box_review.entries` — image, split, box index, class, area fraction, verdict and the reason.

| Source photo | Boxes | Area | Verdict |
|---|---:|---|---|
| `000008_jpg` (cardboard close-up) | 6 | 0.940-0.945 | **dropped**: the box covers 94-95% of the frame and labels the background as Paper/Cardboard. It is unlearnable and harmful in train. The two inner boxes on the same images (the white corrugated piece and the right edge strip) are kept, so no image loses all of its labels. |
| `000012_jpg` (plastic film on wood chips) | 5 | 0.768-0.769 | kept: loose, but the film genuinely runs across the frame and the box follows its extent. |
| `000019_jpg` (water bottle filling the frame) | 5 | 0.712 | kept: the box bounds the bottle with a small margin. |
| `000034_jpg` (mossy plastic jerry can) | 6 | 0.725 | kept: the box hugs the object. |
| `000091_jpg` (plastic container lid on gravel) | 3 | 0.717-0.718 | kept: the box bounds the lid. |

So: 25 reviewed, 6 marked as garbage by the review, 19 kept with their reasons, and the prose count matches the manifest count (`reviewed` 25, `dropped_in_review` 6, `applied_drops` 0).

**What the audit actually changed.** Nothing in the emitted dataset, and that is the honest outcome rather than an omission. The six garbage boxes sit on six variants of one source photo, and that component was assigned to the held-out split. In the manifest each entry carries `source_split` (the split the file sat in inside the export, where five of the six were) and `v2_split` (the split the image actually landed in after grouping: test for all six), so the two are never confused; `emitted` says whether the file survives the train thinning. The build applies a "dropped" verdict only to images that land in train, so the held-out split keeps the audited labels and the six boxes stay where they are. `applied_drops` in the manifest is 0 and `kept_by_review_in_heldout` is 6.

**Why they were left.** The only thing that makes this dataset worth anything is that a v2 model can be scored against v1's mAP@50 0.5759 on the same held-out images. Repairing a test label changes the denominator the baseline was measured on, and the effect would run in one direction only: those six boxes are unlearnable, so removing them could only raise a model's measured Paper recall. A comparison that moves in the model's favour because the test labels changed is exactly the kind of number a reviewer is right to distrust. The six boxes are therefore recorded as a known defect of the held-out set, deliberately not repaired, with the per-box detail in `da5a_v2_large_box_review.json`.

**So what did the audit buy?** Three things: the 19 kept boxes now have a documented verdict instead of an assumption; the six bad labels are named, with file, box index and area, so anyone reading a Paper/Cardboard score on this split knows they are in there; and the repair path exists and is committed (`--box-review`, a documented input), so the next export can apply it where it does not touch a frozen evaluation set.

**Tiny boxes.** 12,530 boxes (68.0%; Glass 97.6%, Organic/Trash 89.9%) cover 1% of their image or less. These are the instances the DA-4 audit blames for the Glass and Organic/Trash failures, and they are kept: removing them would delete the classes under repair.

## 8. Reproducing the build

```
python scripts/analytics/build_dataset_v2.py \
    --source-root TACO_clean \
    --output-dir TACO_clean_v2 \
    --seed 42 --train-variant-cap 6 --keep-all-classes Glass \
    --box-review docs/analytics/da5a_v2_large_box_review.json --link-mode hardlink

python scripts/analytics/verify_dataset_v2.py \
    --dataset-root TACO_clean_v2 \
    --manifest TACO_clean_v2/dataset_v2_manifest.json \
    --out docs/analytics/dataset_v2_verification.json
```

Recorded identity of the shipped build:

| | |
|---|---|
| dataset fingerprint (sha256 over every emitted image hash and label hash) | `04778364116b1d496c50e634271cbdd0142184fc08d040cb19c480436682ae87` |
| manifest sha256 | `5a02c3991a8f745b9ed06e884309d7a62f6cfa7600b57eb94b126e446e2328c6` |
| build runtime | 45 s on CPU, one core, no GPU |
| manifest copy in the repo | `docs/analytics/dataset_v2_manifest.json` |

The manifest carries the parameters, the before and after counts, the label audit, the large-box review, the component table (every source photo and its members), the per-file SHA-256 table, and the repeat search that chose the repeat vector. The built dataset folder (`TACO_clean_v2`, ~235 MB across 12,630 files with hardlinks) is not committed to git and is rebuilt deterministically from `TACO_clean` in ~40 s with the command above.

---

## 9. Handoff for Katrin

**One line:** build (or mount) `ai/TACO_clean_v2` from `TACO_clean`, confirm it with the verify command, then run **two separate experiments in this order** — run A at v1's own settings (imgsz 640, no augmentation override) so the only thing that changed is the data, and run B afterwards at imgsz 960 with `docs/analytics/da5a_v2_augmentation.yaml` via `ai/cleanops_data_v2.yaml`. Do not re-split, and do not touch valid or test.

```bash
# 0. build ai/TACO_clean_v2 from TACO_clean (takes ~40s on CPU), then confirm it
python scripts/analytics/build_dataset_v2.py \
    --source-root ai/TACO_clean \
    --output-dir ai/TACO_clean_v2 \
    --seed 42 --train-variant-cap 6 --keep-all-classes Glass \
    --box-review docs/analytics/da5a_v2_large_box_review.json --link-mode hardlink
python scripts/analytics/verify_dataset_v2.py \
    --dataset-root ai/TACO_clean_v2 \
    --manifest ai/TACO_clean_v2/dataset_v2_manifest.json
# expect: "passed": true, and "manifest_sha256": "5a02c399..."

# 1. RUN A - the comparison run. v1 architecture and v1 training settings, v2 data.
#    This is the run that answers "did the dataset change help?", because nothing else changed.
yolo detect train model=yolov8n.pt data=ai/cleanops_data_v2.yaml \
    imgsz=640 epochs=50 seed=42
yolo detect val model=runs/detect/train/weights/best.pt data=ai/cleanops_data_v2.yaml split=test imgsz=640

# 2. RUN B - the resolution and augmentation experiment, only after run A is recorded.
yolo detect train model=yolov8n.pt data=ai/cleanops_data_v2.yaml \
    cfg=docs/analytics/da5a_v2_augmentation.yaml
yolo detect val model=runs/detect/train/weights/best.pt data=ai/cleanops_data_v2.yaml split=test imgsz=960
```

Why two runs: v1's 0.5759 baseline was measured at 640. Training v2 at 960 in one step would confound the data change with a resolution change, and the first question in review would be which one moved the number. Run A isolates the data; run B then adds the resolution and augmentation that the tiny-object diagnosis calls for, and its delta is attributable to that change alone.

What she should report: per-class AP@50 for all five classes on the untouched test split, and the Glass row explicitly, because that split holds only 15 Glass boxes in 7 images. A Glass AP that moves on 7 images is a weak signal, and the write-up should say so rather than call it a fix.

## 10. Decisions and rejected options

| Decision | Why |
|---|---|
| No images from outside the TACO export | Decided by the project owner. The 55 Glass source images are all that exist for street glass in this project. |
| Copy-paste augmentation for Glass: rejected | Box-only pasting of glass fragments needs instance masks to cut the object out. With boxes alone the composite has hard seams and wrong scale/lighting, and on 1%-area fragments the model would learn the seam. Ultralytics' `copy_paste` needs segment labels, which this export does not have. `copy_paste: 0.0` is recorded in the config with that reason. |
| dHash not used for linking by default | It is a rotation-invariant minimum, so it links visually similar but unrelated photos and would rebuild the audited split for no gain. It is still checked on every verification run. |
| Test and valid untouched | The DA-4 audit's numbers are defined on those images. Rebalancing the test set would make v2 unmeasurable against v1. |
| Large boxes kept | They are real objects (section 7). |
| "Add crushed/wet cardboard outdoor street samples" | The export has no crushed or wet cardboard subset to select from, and no external source cleared the bar. Open Images exposes its class list but its box annotations and per-image licence metadata return AccessDenied from this environment; Wikimedia Commons gives per-file licences (43 CC-licensed candidates, about ten showing street cardboard, mostly occluded stacks) but holds no annotations; Hugging Face's permissively licensed waste sets are single-class "garbage" (Shynuaa/Street-garbage, MIT), studio product shots with full-frame boxes (dmedhi, CC BY 4.0), NC/ND or unlicensed; Roboflow Universe needs an API key. Kaggle's dataclusterlabs/cardboard-object-detection (CC0 on the listing, advertised as 1000+ crowd-sourced cardboard photos) was obtained through the project owner and inspected in full: the archive holds 60 images, not 1000+, with 66 Pascal VOC boxes in one class; all 60 were screened, 11 were street or outdoor cardboard, and opening those 11 at full size left 3 with a correct box (3 more had boxes that covered background, 4 were set in an ambiguous concrete area, 1 box sat off its object). The archive also carries no licence or attribution file, so a per-image licence cannot be recorded from it. Three usable images is token against a class that already holds 2,374 boxes, so nothing was added. Paper/Cardboard is therefore addressed by repeat sampling (x5, the highest multiplier in the build) and by augmentation only. |
| Organic/Trash raised by repeats, not by new scenes | It is under-detected because 89.9% of its boxes are tiny, so the lever is hard negatives plus input size as much as count. Counts were still raised +44% overall (+56% in train) to meet the brief; the share ceiling at ~32% is arithmetic, shown in section 5. |

---

## 11. Files added by this task

| Path | What it is |
|---|---|
| `scripts/analytics/build_dataset_v2.py` | Builds the v2 dataset and its manifest |
| `scripts/analytics/verify_dataset_v2.py` | Independently proves leakage, label validity and manifest agreement |
| `ai/cleanops_data_v2.yaml` | Dataset yaml for training on v2 |
| `docs/analytics/da5a_v2_augmentation.yaml` | Augmentation and training configuration |
| `docs/analytics/dataset_v2_manifest.json` | The verified manifest of the shipped build |
| `docs/analytics/dataset_v2_verification.json` | The verification run against that manifest |
| `docs/analytics/da5a_v2_large_box_review.json` | The 25 per-box verdicts, the input the build applies |
| `docs/analytics/da5a_v2_dataset_report.md` | This report |
