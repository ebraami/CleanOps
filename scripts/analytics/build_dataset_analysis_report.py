#!/usr/bin/env python3
"""Build the CleanOps dataset-analysis Markdown report and defense PDF."""

from __future__ import annotations

import json
import math
import subprocess
from datetime import date
from html import escape
from pathlib import Path
from typing import Any

from reportlab.lib import colors
from reportlab.lib.enums import TA_CENTER, TA_LEFT
from reportlab.lib.pagesizes import A4
from reportlab.lib.styles import ParagraphStyle, getSampleStyleSheet
from reportlab.lib.units import inch
from reportlab.lib.utils import ImageReader
from reportlab.platypus import (Image, PageBreak, Paragraph, SimpleDocTemplate,
                                Spacer, Table, TableStyle)


ROOT = Path(__file__).resolve().parents[2]
ANALYTICS = ROOT / "docs" / "analytics"
FIGURES = ANALYTICS / "figures"
METRICS_PATH = ANALYTICS / "dataset_analysis_metrics.json"
MARKDOWN_PATH = ANALYTICS / "dataset_analysis_report.md"
PDF_PATH = ANALYTICS / "CleanOps_Training_Dataset_Analysis_Report.pdf"
NAVY = colors.HexColor("#17324D")
TEAL = colors.HexColor("#147D78")
GOLD = colors.HexColor("#E3A43B")
PALE = colors.HexColor("#F2F5F8")
INK = colors.HexColor("#263746")
MUTED = colors.HexColor("#586A78")
PAGE_WIDTH, PAGE_HEIGHT = A4
CONTENT_WIDTH = PAGE_WIDTH - 1.15 * inch


def n(value: int | float) -> str:
    return f"{value:,.0f}" if float(value).is_integer() else f"{value:,.2f}"


def f(value: int | float, digits: int = 2) -> str:
    return f"{value:,.{digits}f}"


def markdown_table(headers: list[str], rows: list[list[Any]]) -> str:
    lines = ["| " + " | ".join(headers) + " |",
             "|" + "|".join(["---"] * len(headers)) + "|"]
    lines.extend("| " + " | ".join(str(cell).replace("|", "\\|").replace("\n", " ") for cell in row) + " |"
                 for row in rows)
    return "\n".join(lines)


def percentage(value: float, digits: int = 1) -> str:
    return f"{value:.{digits}f}%"


def class_split_rows(metrics: dict[str, Any]) -> list[list[str]]:
    rows = []
    for name in metrics["cleanops_class_order"]:
        overall = metrics["overall_class_counts"][name]
        row = [name]
        for split in ("train", "valid", "test"):
            item = metrics["split_counts"][split]["classes"][name]
            row.append(f"{n(item['boxes'])} ({percentage(item['percentage_of_split_boxes'])})")
        row.append(f"{n(overall['boxes'])} ({percentage(overall['percentage'])})")
        rows.append(row)
    return rows


def pair_rows(metrics: dict[str, Any]) -> list[list[str]]:
    rows = []
    for pair, methods in metrics["duplicate_audit"]["cross_split_pairs"].items():
        dh, ph = methods["dhash"], methods["phash"]
        rows.append([pair.replace("-", " / "),
                     n(dh["pairs_within_threshold"]), n(dh["minimum_distance"]),
                     n(ph["pairs_within_threshold"]), n(ph["minimum_distance"])])
    return rows


def perceptual_totals(metrics: dict[str, Any], method: str, distance: int | None = None) -> int:
    total = 0
    for methods in metrics["duplicate_audit"]["cross_split_pairs"].values():
        stat = methods[method]
        total += stat["pairs_within_threshold"] if distance is None else stat["distance_histogram"].get(str(distance), 0)
    return total


def markdown_report(metrics: dict[str, Any], mapping: dict[str, Any]) -> str:
    train = metrics["split_counts"]["train"]
    valid = metrics["split_counts"]["valid"]
    test = metrics["split_counts"]["test"]
    total = metrics["total"]
    imbalance = max(x["boxes"] for x in metrics["overall_class_counts"].values()) / max(
        1, min(x["boxes"] for x in metrics["overall_class_counts"].values()))
    duplicate = metrics["duplicate_audit"]
    threshold = duplicate["perceptual_pair_threshold_bits"]
    phash_exact = perceptual_totals(metrics, "phash", distance=0)
    phash_candidates = perceptual_totals(metrics, "phash")
    dhash_candidates = perceptual_totals(metrics, "dhash")
    taxonomy = metrics["fine_taxonomy_60_to_5"]
    lines: list[str] = [
        "# CleanOps Training Dataset Analysis Report",
        "",
        "**Purpose:** Graduation defense dossier - empirical analysis of the YOLOv8 training dataset<br>",
        "**Dataset analyzed:** `TACO_clean` YOLO export; 3-way train/validation/test split<br>",
        f"**Audit date:** {date.today().isoformat()} (Africa/Cairo)<br>",
        "**Analysis implementation:** `scripts/analytics/analyze_training_dataset.py`<br>",
        "**Report builder:** `scripts/analytics/build_dataset_analysis_report.py`",
        "",
        "## Executive Summary",
        "",
        f"This audit parsed **{n(total['images'])} images** and **{n(total['boxes'])} valid ground-truth boxes** from the three dataset splits. The split contains {n(train['images'])} training images ({percentage(100*train['images']/total['images'])}), {n(valid['images'])} validation images ({percentage(100*valid['images']/total['images'])}), and {n(test['images'])} held-out test images ({percentage(100*test['images']/total['images'])}).",
        "",
        f"The labels were read in their original **18-class YOLO taxonomy** and mapped using the checked-in `ai/class_mapping.json` to the five canonical CleanOps classes. A separate crosswalk documents the 60 fine-grained categories in TACO's COCO taxonomy; these are not 60 labels present in the training export.",
        "",
        f"The largest class accounts for **{percentage(max(x['percentage'] for x in metrics['overall_class_counts'].values()))}** of boxes; the smallest accounts for **{percentage(min(x['percentage'] for x in metrics['overall_class_counts'].values()))}**. The largest-to-smallest box-count ratio is **{imbalance:.2f}:1**. This imbalance should be addressed with training-only sampling/augmentation experiments and validation-set monitoring.",
        "",
        f"Cross-split duplicate screening found **{duplicate['sha256']['cross_split_exact_sha256_groups']} SHA-256 exact-file groups**, but also **{phash_exact} exact 64-bit pHash pair matches** across split comparisons and {phash_candidates} pHash pairs within the {threshold}-bit threshold. A filename-prefix audit found {duplicate['source_filename_stems']['cross_split_groups']} source-stem groups spanning multiple splits ({n(duplicate['source_filename_stems']['cross_split_images'])} images, {percentage(duplicate['source_filename_stems']['cross_split_image_percentage'])}). A visual review of 36 sampled pairs found same-scene or near-identical photos in all three split comparisons. The current export therefore does **not** support a zero-near-duplicate-leakage claim.",
        "",
        "Severity results in this report are a **ground-truth projection** through the repository's current rule-based scoring formula. They are not model-predicted severity and do not represent human severity annotations.",
        "",
        "## 1. Scope, Data Lineage, and Method",
        "",
        "The analysis uses `TACO_clean/data.yaml` and the YOLO label files under `train/`, `valid/`, and `test/`. The images and labels are read-only; the script does not alter source files. Class IDs are transformed in memory using `ai/class_mapping.json`.",
        "",
        "The repository also contains `TACO/data/annotations.json`, the original TACO COCO taxonomy with 60 category names. The TACO source paper describes 1,500 images and 4,784 annotations [1]; those counts describe the COCO source view and are not interchangeable with the 6,004-image YOLO export audited here. The 60-to-5 table in Section 7 is a documented taxonomy crosswalk; empirical box counts in this report come only from the actual 18-class YOLO labels.",
        "",
        "| Split | Images | Ground-truth boxes | Images with at least one box |",
        "|---|---:|---:|---:|",
        f"| Train | {n(train['images'])} | {n(train['boxes'])} | {n(train['images_with_boxes'])} |",
        f"| Validation | {n(valid['images'])} | {n(valid['boxes'])} | {n(valid['images_with_boxes'])} |",
        f"| Test | {n(test['images'])} | {n(test['boxes'])} | {n(test['images_with_boxes'])} |",
        f"| **Total** | **{n(total['images'])}** | **{n(total['boxes'])}** | **{n(sum(metrics['split_counts'][split]['images_with_boxes'] for split in ('train', 'valid', 'test')))}** |",
        "",
        "The detailed split audit found: " + "; ".join(
            f"{label} = {n(value)}" for label, value in metrics["data_quality"].items()) + ". A zero-valued issue count means that check passed for the local files read.",
        "",
        "## 2. Train / Validation / Test Split and Class Balance",
        "",
        "Counts below are ground-truth boxes after applying the canonical class mapping. Percentages in each split column use that split's total boxes; the final column uses all boxes.",
        "",
        markdown_table(["CleanOps class", "Train boxes (%)", "Validation boxes (%)", "Test boxes (%)", "All boxes (%)"], class_split_rows(metrics)),
        "",
        "![Grouped class distribution across train, validation, and test](figures/split_class_distribution.png)",
        "",
        "The grouped chart compares within-split class percentages. It is more informative than comparing raw box totals because the three split sizes differ. Class percentages do not, by themselves, prove random stratification; the source-image grouping and near-duplicate audit are reported separately below.",
        "",
        "## 3. Cross-Split Leakage and Perceptual Near-Duplicate Audit",
        "",
        f"Every image was compared across train-validation, train-test, and validation-test. SHA-256 detects identical file bytes. The dHash was calculated at 64 bits after checking eight rotations/reflections and retaining a canonical orientation-invariant hash. The pHash used low-frequency DCT coefficients from an EXIF-oriented 32 x 32 grayscale image. For each perceptual method, pairs with Hamming distance <= {threshold}/64 were logged as candidates; no hash threshold is a universal proof of visual identity, so close candidates require image review.",
        "",
        f"**Exact-file result:** {n(duplicate['sha256']['cross_split_exact_sha256_groups'])} cross-split SHA-256 duplicate groups across {n(duplicate['sha256']['cross_split_exact_sha256_images'])} images.",
        "",
        f"**Filename-prefix grouping:** the prefix before `.rf.` (case preserved) yields {n(duplicate['source_filename_stems']['unique_source_stems'])} distinct groups. {n(duplicate['source_filename_stems']['cross_split_groups'])} groups occur in more than one split and contain {n(duplicate['source_filename_stems']['cross_split_images'])} images ({percentage(duplicate['source_filename_stems']['cross_split_image_percentage'])} of the export). The number of overlapping groups by pair is shown below.",
        "",
        markdown_table(["Split pair", "Source-prefix groups appearing in both"], [[pair.replace("-", " / "), n(count)] for pair, count in duplicate["source_filename_stems"]["overlapping_source_groups_by_split_pair"].items()]),
        "",
        markdown_table(["Split pair", f"dHash candidate pairs (<= {threshold})", "dHash min distance", f"pHash candidate pairs (<= {threshold})", "pHash min distance"], pair_rows(metrics)),
        "",
        f"The 36 visually reviewed pairs are a sample, not an exhaustive review of all {phash_candidates} pHash candidates. Each comparison type included same-scene or near-identical views. This confirms cross-split near-duplicate leakage even though exact SHA-256 and exact orientation-normalized dHash matches are zero. The dHash threshold produces {dhash_candidates} candidates and is treated as a broad screen because dHash can collide on similar outdoor textures. Filename-prefix overlap is used as supporting grouping evidence; it is not treated as proof that every image under a prefix is a duplicate.",
        "",
        "![Visually reviewed near-duplicate examples from different splits](figures/cross_split_near_duplicate_examples.png)",
        "",
        "The final exported files contain cross-split near-duplicates despite the grouping claim in the training notebook. Before using current test metrics as an unbiased estimate, cluster images by source identity and perceptual similarity, assign each group wholly to one split, then retrain and evaluate with a newly frozen test set. Do not move individual duplicate files without moving their full source-image group.",
        "",
        "**Limitations:** perceptual hashes can miss substantial crops or edits and can produce false positives for visually similar street scenes. This audit is an image-level similarity screen; it does not identify shared video bursts, adjacent frames, or common scene provenance unless the rendered images are sufficiently similar.",
        "",
        "## 4. Bounding-Box Geometry and Object Scale",
        "",
        "For each valid YOLO row, normalized width and height were measured relative to its image. Area is `normalized_width x normalized_height`; aspect ratio is `width / height`. Box coordinates were clipped to the image boundary for coverage calculations. Scale categories are explicit analysis cutoffs, not universal YOLO or COCO standards: **small <= 1%**, **medium >1% to 10%**, and **large >10%** of image area.",
        "",
        "| Geometry measure | Min | Median | Mean | Max |",
        "|---|---:|---:|---:|---:|",
    ]
    geom = metrics["geometry"]
    for label, key, unit in (("Box width", "width_pixels", "px"), ("Box height", "height_pixels", "px"),
                             ("Normalized box area", "area_percent", "% image"), ("Aspect ratio (w/h)", "aspect_ratio", "ratio")):
        item = geom[key]
        lines.append(f"| {label} ({unit}) | {f(item['min'])} | {f(item['median'])} | {f(item['mean'])} | {f(item['max'])} |")
    lines.extend(["", "| CleanOps class | Small boxes | Medium boxes | Large boxes | Median area (% image) |",
                  "|---|---:|---:|---:|---:|"])
    for name in metrics["cleanops_class_order"]:
        item = geom["scale_by_class"][name]
        lines.append(f"| {name} | {n(item['small_le_1pct'])} | {n(item['medium_gt_1_to_10pct'])} | {n(item['large_gt_10pct'])} | {f(item['median_area_percent'])}% |")
    lines.extend(["", "![Bounding-box area and aspect-ratio distributions](figures/bbox_area_and_aspect_distribution.png)", "",
                  "Small objects matter because a box spanning few pixels is more sensitive to image resize, blur, occlusion, and annotation boundary variation. The high-risk source labels below are counted as they appear in the 18-class training export.", "",
                  markdown_table(["Source label", "Boxes", "Small (<=1%)", "Small share", "Median area"],
                                 [[name, n(item['boxes']), n(item['small_le_1pct']), percentage(item['small_percent']), f(item['median_area_percent']) + "%"]
                                  for name, item in geom["small_object_source_classes"].items()]), "",
                  "Cigarette, Bottle cap, and Pop tab should be reviewed for missed tiny instances and label consistency. Styrofoam piece is mapped to Plastic; Unlabeled litter is mapped to Organic/Trash. The measured class-specific areas determine whether these labels are actually small in this export rather than assuming all instances are tiny.", ""])

    obj = metrics["objects_per_image"]
    lines.extend(["## 5. Resolution and Objects per Image", "",
                  f"The dataset contains **{n(metrics['resolution']['unique_resolutions'])} distinct stored resolutions**. Width ranges from {n(metrics['resolution']['width']['min'])} to {n(metrics['resolution']['width']['max'])} pixels (median {n(metrics['resolution']['width']['median'])}); height ranges from {n(metrics['resolution']['height']['min'])} to {n(metrics['resolution']['height']['max'])} pixels (median {n(metrics['resolution']['height']['median'])}). The most common stored resolutions are:", "",
                  markdown_table(["Resolution", "Images", "Share"], [[x["resolution"], n(x["images"]), percentage(100*x["images"]/total["images"])] for x in metrics["resolution"]["top_resolutions"][:8]]), "",
                  f"Per image, the number of labeled objects ranges from **{n(obj['min'])}** to **{n(obj['max'])}**, with median **{n(obj['median'])}** and mean **{f(obj['mean'])}**. The Tukey upper-fence rule (`Q3 + 1.5 x IQR`) flags {n(obj['outlier_images'])} high-count images above {f(obj['outlier_fence'])} objects; these are review candidates, not automatically erroneous labels.", "",
                  "![Objects per image histogram](figures/objects_per_image_histogram.png)", "",
                  "Images with many objects can create dense-scene conditions and small object boxes. They should be included in validation examples and manually sampled during error analysis. The histogram x-axis is capped at the 99.5th percentile to keep the main distribution readable; the reported maximum and outlier count retain the full range.", "",
                  "## 6. Severity Mapping: Dataset Projection, Not a Learned Target", "",
                  "The repository implements severity as an interpretable rule. For images with boxes, total coverage is the exact union of the normalized boxes (overlapping areas counted once), the highest mapped hazard weight is selected, and object count contributes up to five items:", "",
                  "`score = min(10, 5 x union_coverage + 3 x highest_hazard_weight + 0.4 x min(object_count, 5))`", "",
                  "Levels are LOW < 2.5; MEDIUM 2.5 to <5.0; HIGH 5.0 to <7.5; CRITICAL >=7.5. The hazard weights in `ai/inference/severity_calculator.py` are Glass 0.8, Organic/Trash 0.6, Metal 0.5, Plastic 0.4, and Paper/Cardboard 0.2. The no-detection case in the service returns score 0.0 and LOW.", "",
                  "| Ground-truth projection | Images | Share |",
                  "|---|---:|---:|"])
    for level in ("LOW", "MEDIUM", "HIGH", "CRITICAL"):
        item = metrics["severity_projection"]["levels"][level]
        lines.append(f"| {level} | {n(item['images'])} | {percentage(item['percentage'])} |")
    lines.extend(["", f"Projected score summary: min {f(metrics['severity_projection']['score']['min'])}, median {f(metrics['severity_projection']['score']['median'])}, mean {f(metrics['severity_projection']['score']['mean'])}, max {f(metrics['severity_projection']['score']['max'])}.", "",
                  "This is a deterministic projection of annotated boxes through the current application formula. It is not an evaluation metric, not a separate severity model, and not ground-truth severity. The project documentation notes that no public severity-labeled image dataset is available. A future severity model would require independently collected, reviewed severity labels.", "",
                  "## 7. Class Mapping and Imbalance Assessment", "",
                  "### 7.1 The training labels use 18 source classes mapped to five CleanOps classes", "",
                  "The training export's class IDs are read from `TACO_clean/data.yaml`. The mapping below is the exact mapping applied by `ai/class_mapping.json` before YOLOv8 training.", "",
                  markdown_table(["18-class YOLO source label", "CleanOps class", "Mapping rule"],
                                 [[name, mapping["taco_class_to_cleanops"][name]["cleanops_class"], mapping["taco_class_to_cleanops"][name]["rule"]]
                                  for name in metrics["source_18_class_order"]]), "",
                  "The project uses majority-material overrides for Bottle, Bottle cap, Cup, Lid, and Straw, assigning those merged labels to Plastic. This preserves the training definition but collapses material-specific items into one target class; the 60-category table below makes that consequence visible.", "",
                  "### 7.2 Complete 60-category TACO taxonomy crosswalk", "",
                  "The official COCO annotation file contains 60 fine categories grouped under supercategories. Each category is mapped to the checked-in 18-class parent mapping where the supercategory matches; otherwise the notebook's ordered material-keyword rule and Organic/Trash fallback are used. This table is a documentation crosswalk. It does not claim that the TACO 60 fine labels are present in the 18-class YOLO export.", "",
                  markdown_table(["TACO ID", "TACO fine category", "Supercategory / rule basis", "CleanOps class"],
                                 [[str(row["taco_id"]), row["category"], row["mapping_basis"], row["cleanops_class"]]
                                  for row in taxonomy]), "",
                  "**Ambiguous mappings to defend:** Cigarette and Unlabeled litter map to Organic/Trash as in the training rules; Styrofoam piece maps to Plastic. Fine categories such as Glass bottle, Metal bottle cap, Glass cup, Metal lid, and Paper straw may inherit the broad parent override (Bottle, Bottle cap, Cup, Lid, Straw -> Plastic). Other no-keyword fallback examples, including Carded blister pack, Rope & strings, Shoe, and Squeezable tube, also map to Organic/Trash and should be reviewed before a later training cycle. These assignments reflect the model's merged label scheme, not a claim about each item's physical material. A future taxonomy revision should split or relabel them only with a matching model retraining and new evaluation.", "",
                  "### 7.3 Imbalance and training recommendations", "",
                  f"The box-count imbalance ratio is **{imbalance:.2f}:1** from the most frequent to the least frequent canonical class. Plastic represents {percentage(metrics['overall_class_counts']['Plastic']['percentage'])}; Glass represents {percentage(metrics['overall_class_counts']['Glass']['percentage'])} of the current training export's boxes.", "",
                  "Recommended next experiments:", "",
                  "1. Before relying on current test results, rebuild the split by source-photo groups using confirmed perceptual matches and original image identity. Keep each group in only one split, then retrain and establish a new frozen test baseline.",
                  "2. Use validation-only comparisons for capped inverse-square-root class weights or a weighted sampler based on training counts; avoid aggressive inverse-frequency weights.",
                  "3. Target small Glass and underrepresented source labels with reviewed object-aware crops, scale-aware augmentation, and carefully reviewed copy-paste. Perform augmentation only after source groups are assigned to splits.",
                  "4. Review material overrides and ambiguous source labels before the next training cycle. Keep source label, canonical label, and mapping version in the annotation audit trail.",
                  "5. Do not claim improvement from augmentation or reweighting until a controlled run shows it on the same validation protocol and a final frozen test set.", "",
                  "![Examples of mapped training annotations across the five classes](figures/sample_annotated_grid.png)", "",
                  "## 8. Data-Quality Findings and Limitations", "",
                  "- The current analysis is scoped to the local `TACO_clean` YOLO export. The 1,500-image COCO source audit in the previous report is a distinct data view and its 4,784 annotation counts and class percentages are not substituted for the split-label counts here.",
                  "- The 60-to-5 mapping is a documented crosswalk between taxonomies. Actual model training uses the checked-in 18-to-5 mapping.",
                  f"- The current split contains visually verified near-duplicate candidates across train, validation, and test; {percentage(duplicate['source_filename_stems']['cross_split_image_percentage'])} of files belong to source-name prefixes represented in more than one split. Existing test metrics may be optimistic. The report does not call this split leakage-free.",
                  "- Hash thresholds screen for image similarity; they cannot prove common source provenance. Candidate filenames and distances are included in the machine-readable metrics JSON.",
                  "- Box geometry is derived from annotations. Label correctness and object visibility are not established solely by automated parsing.",
                  "- Severity levels are projected from the current scoring rule; no image-level severity ground truth exists in this audit.",
                  "- The analysis describes dataset composition and leakage risk; it does not claim that class imbalance alone caused model errors. See the separate [model evaluation report](model_evaluation_report.md) for test-set detection results.", "",
                  "## 9. Reproducibility and Defense Notes", "",
                  "From the repository root, with Python 3.12 and the listed libraries available:", "",
                  "```powershell",
                  "python scripts/analytics/analyze_training_dataset.py --dataset-root <path-to-TACO_clean> --annotations-json TACO/data/annotations.json",
                  "python scripts/analytics/build_dataset_analysis_report.py",
                  "```", "",
                  "The analyzer writes `docs/analytics/dataset_analysis_metrics.json` and the five PNG figures; the report builder updates this Markdown file and the defense PDF. Required libraries are NumPy, matplotlib, Pillow, PyYAML, and ReportLab. The pHash and dHash routines are implemented directly, so imagehash and pandas are not required.",
                  "", "### Short defense explanation", "",
                  "> We audited the actual three YOLO splits, remapped the 18 exported source labels using the project's versioned mapping, checked class balance and box geometry, and compared images across splits with exact and perceptual hashes. The 60 TACO COCO categories are documented as a separate crosswalk, not mistaken for the training labels. Severity frequencies are projections of the current transparent rule and are not learned severity ground truth.",
                  "", "## References", "",
                  "1. Proença, P. F., and Simões, P. (2020). TACO: Trash Annotations in Context for Litter Detection. arXiv:2003.06975. https://doi.org/10.48550/arXiv.2003.06975.",
                  "2. `ai/cleanops_data.yaml` - canonical five-class configuration.",
                  "3. `ai/class_mapping.json` and `ai/training/cleanops_yolov8_training.ipynb` - 18-to-5 training taxonomy and application order.",
                  "4. `TACO/data/annotations.json` - 60-category COCO source taxonomy.",
                  "5. `ai/inference/severity_calculator.py` and `ai/inference/app.py` - severity formula and union-coverage implementation.",
                  "6. `docs/analytics/model_evaluation_report.md` - separate test-split model evaluation and error analysis.", ""])
    return "\n".join(lines)


def styles() -> dict[str, ParagraphStyle]:
    sample = getSampleStyleSheet()
    return {
        "cover_title": ParagraphStyle("CoverTitle", parent=sample["Title"], fontName="Helvetica-Bold",
            fontSize=27, leading=32, textColor=NAVY, alignment=TA_LEFT, spaceAfter=16),
        "cover_sub": ParagraphStyle("CoverSub", parent=sample["Normal"], fontName="Helvetica",
            fontSize=13, leading=18, textColor=MUTED, spaceAfter=12),
        "h1": ParagraphStyle("H1x", parent=sample["Heading1"], fontName="Helvetica-Bold",
            fontSize=16, leading=20, textColor=NAVY, spaceBefore=12, spaceAfter=7, keepWithNext=True),
        "h2": ParagraphStyle("H2x", parent=sample["Heading2"], fontName="Helvetica-Bold",
            fontSize=11, leading=14, textColor=TEAL, spaceBefore=9, spaceAfter=5, keepWithNext=True),
        "body": ParagraphStyle("Bodyx", parent=sample["BodyText"], fontName="Helvetica",
            fontSize=8.5, leading=12, textColor=INK, spaceAfter=6),
        "small": ParagraphStyle("Smallx", parent=sample["BodyText"], fontName="Helvetica",
            fontSize=7.2, leading=9.2, textColor=INK, spaceAfter=1),
        "small_header": ParagraphStyle("SmallHeaderx", parent=sample["BodyText"], fontName="Helvetica-Bold",
            fontSize=7.2, leading=9.2, textColor=colors.white, spaceAfter=1),
        "caption": ParagraphStyle("Captionx", parent=sample["BodyText"], fontName="Helvetica-Oblique",
            fontSize=7.5, leading=10, textColor=MUTED, alignment=TA_CENTER, spaceBefore=3, spaceAfter=8),
        "bullet": ParagraphStyle("Bulletx", parent=sample["BodyText"], fontName="Helvetica",
            fontSize=8.3, leading=11.2, leftIndent=13, firstLineIndent=-8, textColor=INK, spaceAfter=4),
        "center": ParagraphStyle("Centerx", parent=sample["BodyText"], fontName="Helvetica",
            fontSize=8.5, leading=12, textColor=INK, alignment=TA_CENTER),
        "metric": ParagraphStyle("Metricx", parent=sample["BodyText"], fontName="Helvetica-Bold",
            fontSize=15, leading=18, textColor=NAVY, alignment=TA_CENTER),
    }


def P(text: str, style: ParagraphStyle) -> Paragraph:
    return Paragraph(text, style)


def table(data: list[list[Any]], widths: list[float] | None = None,
          font_size: float = 7.5, repeat: int = 1) -> Table:
    result = Table(data, colWidths=widths, repeatRows=repeat, hAlign="LEFT")
    result.setStyle(TableStyle([
        ("BACKGROUND", (0, 0), (-1, 0), NAVY),
        ("TEXTCOLOR", (0, 0), (-1, 0), colors.white),
        ("FONTNAME", (0, 0), (-1, 0), "Helvetica-Bold"),
        ("FONTSIZE", (0, 0), (-1, -1), font_size),
        ("LEADING", (0, 0), (-1, -1), font_size + 2),
        ("GRID", (0, 0), (-1, -1), 0.35, colors.HexColor("#D8E0E8")),
        ("VALIGN", (0, 0), (-1, -1), "TOP"),
        ("LEFTPADDING", (0, 0), (-1, -1), 5),
        ("RIGHTPADDING", (0, 0), (-1, -1), 5),
        ("TOPPADDING", (0, 0), (-1, -1), 4),
        ("BOTTOMPADDING", (0, 0), (-1, -1), 4),
        ("ROWBACKGROUNDS", (0, 1), (-1, -1), [colors.white, PALE]),
    ]))
    return result


def paragraph_table(rows: list[list[Any]], style_map: dict[str, ParagraphStyle],
                    widths: list[float] | None = None, font_size: float = 7.5) -> Table:
    data = [[P(escape(str(cell)), style_map["small_header"] if row_index == 0 else style_map["small"])
             for cell in row] for row_index, row in enumerate(rows)]
    return table(data, widths, font_size=font_size)


def img(path: Path, max_width: float = CONTENT_WIDTH, max_height: float = 5.8 * inch) -> Image:
    reader = ImageReader(str(path))
    width, height = reader.getSize()
    scale = min(max_width / width, max_height / height)
    return Image(str(path), width=width * scale, height=height * scale, hAlign="CENTER")


def on_page(canvas: Any, doc: Any) -> None:
    canvas.saveState()
    if doc.page > 1:
        canvas.setStrokeColor(colors.HexColor("#D9E2EA"))
        canvas.setLineWidth(0.55)
        canvas.line(doc.leftMargin, PAGE_HEIGHT - 35, PAGE_WIDTH - doc.rightMargin, PAGE_HEIGHT - 35)
        canvas.setFont("Helvetica-Bold", 7.5)
        canvas.setFillColor(NAVY)
        canvas.drawString(doc.leftMargin, PAGE_HEIGHT - 27, "CLEANOPS  /  DATASET ANALYSIS")
        canvas.setFont("Helvetica", 7.5)
        canvas.setFillColor(MUTED)
        canvas.drawRightString(PAGE_WIDTH - doc.rightMargin, PAGE_HEIGHT - 27, "Graduation Defense Dossier")
        canvas.line(doc.leftMargin, 31, PAGE_WIDTH - doc.rightMargin, 31)
        canvas.drawString(doc.leftMargin, 19, "DA-1 | TACO_clean | Audit date: 2026-12-13")
        canvas.drawRightString(PAGE_WIDTH - doc.rightMargin, 19, f"Page {doc.page}")
    canvas.restoreState()


def pdf_report(metrics: dict[str, Any], mapping: dict[str, Any]) -> None:
    s = styles()
    story: list[Any] = [Spacer(1, 0.5 * inch),
        P("CLEANOPS  /  AI DATA QUALITY", ParagraphStyle("eyebrow", parent=s["body"], fontName="Helvetica-Bold", textColor=TEAL, fontSize=9, spaceAfter=16)),
        P("Training Dataset<br/>Analysis Report", s["cover_title"]),
        P("A reproducible audit of class balance, split leakage, object geometry, and the CleanOps mapping", s["cover_sub"]),
        Spacer(1, 0.16 * inch)]
    cards = [[P("IMAGES", s["small"]), P("BOXES", s["small"]), P("CLASSES", s["small"]), P("SPLITS", s["small"])],
             [P(n(metrics["total"]["images"]), s["metric"]), P(n(metrics["total"]["boxes"]), s["metric"]),
              P("5", s["metric"]), P("3", s["metric"])]]
    card_table = Table(cards, colWidths=[CONTENT_WIDTH / 4] * 4)
    card_table.setStyle(TableStyle([("BACKGROUND", (0, 0), (-1, -1), PALE),
        ("BOX", (0, 0), (-1, -1), 0.8, colors.HexColor("#D8E0E8")),
        ("INNERGRID", (0, 0), (-1, -1), 0.45, colors.HexColor("#D8E0E8")),
        ("ALIGN", (0, 0), (-1, -1), "CENTER"), ("VALIGN", (0, 0), (-1, -1), "MIDDLE"),
        ("TOPPADDING", (0, 0), (-1, -1), 9), ("BOTTOMPADDING", (0, 0), (-1, -1), 9)]))
    story += [card_table, Spacer(1, 0.24 * inch),
        P("Prepared for the CleanOps graduation project defense", s["body"]),
        P("Analysis date: 13 December 2026 | Source dataset: TACO_clean YOLO export", s["body"]),
        P("This report distinguishes the 18-class training labels from the 60-category TACO COCO taxonomy. All empirical split counts are calculated from the YOLO files.", s["body"]),
        Spacer(1, 0.12 * inch), P("KEY FINDINGS", s["h2"])]
    for text in [
        f"Train / validation / test: {n(metrics['split_counts']['train']['images'])} / {n(metrics['split_counts']['valid']['images'])} / {n(metrics['split_counts']['test']['images'])} images.",
        f"Largest-to-smallest mapped class box ratio: {max(x['boxes'] for x in metrics['overall_class_counts'].values()) / max(1, min(x['boxes'] for x in metrics['overall_class_counts'].values())):.2f}:1.",
        f"Zero exact SHA-256 matches, but {n(perceptual_totals(metrics, 'phash', 0))} exact pHash pairs and {percentage(metrics['duplicate_audit']['source_filename_stems']['cross_split_image_percentage'])} of files are in cross-split source-prefix groups.",
        "Severity frequencies are calculated projections of the current rule, not learned labels.",
    ]:
        story.append(P("- " + escape(text), s["bullet"]))
    story += [PageBreak(), P("Contents", s["h1"])]
    sections = ["Executive summary", "1. Scope and data lineage", "2. Split and class balance",
                "3. Leakage audit", "4. Bounding-box geometry", "5. Resolution and object counts",
                "6. Severity projection", "7. Class mapping and imbalance", "8. Limitations",
                "9. Reproducibility and defense notes", "Appendix A. Complete 60-category crosswalk"]
    for title in sections:
        story.append(P("- " + escape(title), s["body"]))
    story += [Spacer(1, 7), P("Executive Summary", s["h1"]),
        P(f"This audit parsed {n(metrics['total']['images'])} images and {n(metrics['total']['boxes'])} valid ground-truth boxes. Training, validation, and test contain {n(metrics['split_counts']['train']['images'])}, {n(metrics['split_counts']['valid']['images'])}, and {n(metrics['split_counts']['test']['images'])} images, respectively.", s["body"]),
        P("The data export uses 18 source labels mapped to five CleanOps classes by the checked-in training mapping. The 60-category table is a separate TACO COCO taxonomy crosswalk and is not misrepresented as the label set used by YOLO.", s["body"]),
        P(f"The imbalance, duplicate-screening results, box scales, image resolution, and projected severity distribution are calculated from local files. {n(perceptual_totals(metrics, 'phash', 0))} exact pHash pair matches were found across splits; sampled examples were visually confirmed as the same scene or near-identical views.", s["body"]),
        P("1. Scope, Data Lineage, and Method", s["h1"]),
        P("The read-only audit parsed TACO_clean/data.yaml plus train/, valid/, and test/ image and label files. The original 18-class IDs were mapped in memory using ai/class_mapping.json. Separately, TACO/data/annotations.json contributes the 60 fine-grained category names and their supercategories. The TACO paper reports 1,500 images and 4,784 annotations for that source taxonomy [1]; these totals belong to a distinct data view from this YOLO export.", s["body"])]
    data_quality = [["Check", "Count"]] + [[str(k).replace("_", " ").title(), n(v)] for k, v in metrics["data_quality"].items()]
    story.append(paragraph_table(data_quality, s, [CONTENT_WIDTH * 0.72, CONTENT_WIDTH * 0.28]))
    story += [Spacer(1, 8), P("2. Train / Validation / Test Split and Class Balance", s["h1"])]
    split_rows = [["Split", "Images", "Boxes"]]
    for split, label in (("train", "Train"), ("valid", "Validation"), ("test", "Test")):
        split_rows.append([label, n(metrics["split_counts"][split]["images"]), n(metrics["split_counts"][split]["boxes"])])
    split_rows.append(["Total", n(metrics["total"]["images"]), n(metrics["total"]["boxes"])])
    story.append(table(split_rows, [CONTENT_WIDTH * 0.44, CONTENT_WIDTH * 0.28, CONTENT_WIDTH * 0.28]))
    story += [Spacer(1, 8), P("Within-split box percentages", s["h2"])]
    class_rows = [["Class", "Train n (%)", "Val n (%)", "Test n (%)", "Overall n (%)"]]
    for row in class_split_rows(metrics):
        class_rows.append(row)
    story.append(paragraph_table(class_rows, s,
                       [CONTENT_WIDTH * x for x in (0.25, 0.19, 0.19, 0.19, 0.18)]))
    story += [Spacer(1, 8), img(FIGURES / "split_class_distribution.png"),
              P("Figure 1. Mapped box composition within each split.", s["caption"]),
              P("Class percentages use the box total inside each split, enabling comparison despite different split sizes.", s["body"]),
              P("3. Cross-Split Leakage and Perceptual Near-Duplicate Audit", s["h1"]),
              P(f"SHA-256 found {n(metrics['duplicate_audit']['sha256']['cross_split_exact_sha256_groups'])} exact cross-split groups, while pHash found {n(perceptual_totals(metrics, 'phash', 0))} exact 64-bit pair matches and {n(perceptual_totals(metrics, 'phash'))} pairs within {metrics['duplicate_audit']['perceptual_pair_threshold_bits']} bits. dHash is rotation/reflection normalized across eight orientations; pHash is a DCT hash of a 32 x 32 grayscale image. A Hamming threshold flags candidates, not proven leakage.", s["body"]),
              P(f"Using the filename prefix before .rf. as an additional grouping key, {n(metrics['duplicate_audit']['source_filename_stems']['cross_split_groups'])} of {n(metrics['duplicate_audit']['source_filename_stems']['unique_source_stems'])} groups appear in more than one split. Those groups contain {n(metrics['duplicate_audit']['source_filename_stems']['cross_split_images'])} images ({percentage(metrics['duplicate_audit']['source_filename_stems']['cross_split_image_percentage'])}). This is a filename-based group audit, not proof that every member is a duplicate.", s["body"])]
    duplicate_rows = [["Split pair", "dHash hits", "Min dHash", "pHash hits", "Min pHash"]] + pair_rows(metrics)
    story.append(table(duplicate_rows, [CONTENT_WIDTH * x for x in (0.25, 0.19, 0.17, 0.2, 0.19)]))
    source_rows = [["Split pair", "Shared source-prefix groups"]] + [[pair.replace("-", " / "), n(count)] for pair, count in metrics["duplicate_audit"]["source_filename_stems"]["overlapping_source_groups_by_split_pair"].items()]
    story += [Spacer(1, 5), table(source_rows, [CONTENT_WIDTH * 0.55, CONTENT_WIDTH * 0.45])]
    story += [Spacer(1, 6), img(FIGURES / "cross_split_near_duplicate_examples.png"),
              P("Figure 2. One visually reviewed pHash match from each split comparison.", s["caption"]),
              P("The sampled image pairs show the same scene or near-identical views in different splits. The final export therefore contains cross-split near-duplicate leakage despite zero exact SHA-256 matches. Before treating existing test metrics as unbiased, group images by source identity and perceptual similarity, assign each group to one split, then retrain and evaluate on a newly frozen test set.", s["body"]),
              P("dHash is treated as a broad screen because it can flag naturally similar street textures. Hashes can also miss large crops or transformed views, so source identity and human review should accompany the metric.", s["body"]),
              P("4. Bounding-Box Geometry and Object Scale", s["h1"]),
              P("Normalized box area is width x height as a fraction of image area. Aspect ratio is width / height. For a resolution-independent scale summary, small is <=1%, medium is >1% to 10%, and large is >10% of the image. These cutoffs are analysis definitions, not universal dataset standards.", s["body"])]
    geo = metrics["geometry"]
    geo_rows = [["Measure", "Min", "Median", "Mean", "Max"]]
    for label, key, suffix in (("Width (pixels)", "width_pixels", ""), ("Height (pixels)", "height_pixels", ""),
                               ("Area (% image)", "area_percent", "%"), ("Aspect ratio", "aspect_ratio", "")):
        values = geo[key]
        geo_rows.append([label, f(values["min"]) + suffix, f(values["median"]) + suffix,
                         f(values["mean"]) + suffix, f(values["max"]) + suffix])
    story.append(table(geo_rows, [CONTENT_WIDTH * x for x in (0.32, 0.17, 0.17, 0.17, 0.17)]))
    story += [Spacer(1, 7), img(FIGURES / "bbox_area_and_aspect_distribution.png"),
              P("Figure 3. Box area and width-to-height distributions, separated by mapped class.", s["caption"])]
    scale_rows = [["Class", "Small", "Medium", "Large", "Median area"]]
    for name in metrics["cleanops_class_order"]:
        item = geo["scale_by_class"][name]
        scale_rows.append([name, n(item["small_le_1pct"]), n(item["medium_gt_1_to_10pct"]),
                           n(item["large_gt_10pct"]), f(item["median_area_percent"]) + "%"])
    story.append(paragraph_table(scale_rows, s,
                       [CONTENT_WIDTH * x for x in (0.28, 0.16, 0.18, 0.16, 0.22)]))
    tiny_rows = [["Source label", "Boxes", "Small <=1%", "Small share", "Median area"]]
    for name, item in geo["small_object_source_classes"].items():
        tiny_rows.append([name, n(item["boxes"]), n(item["small_le_1pct"]),
                          percentage(item["small_percent"]), "n/a" if item["median_area_percent"] is None else f(item["median_area_percent"]) + "%"])
    story += [Spacer(1, 7), P("Small-object source labels", s["h2"]),
              paragraph_table(tiny_rows, s,
                    [CONTENT_WIDTH * x for x in (0.25, 0.13, 0.18, 0.18, 0.26)]),
              P("Cigarette, Bottle cap, and Pop tab merit a targeted recall review. Styrofoam piece maps to Plastic; Unlabeled litter maps to Organic/Trash. Measured box sizes, rather than the class name alone, determine whether an instance is small.", s["body"]),
              P("5. Resolution and Objects per Image", s["h1"])]
    res = metrics["resolution"]
    story.append(P(f"There are {n(res['unique_resolutions'])} distinct stored resolutions. Width ranges from {n(res['width']['min'])} to {n(res['width']['max'])} px (median {n(res['width']['median'])}); height ranges from {n(res['height']['min'])} to {n(res['height']['max'])} px (median {n(res['height']['median'])}).", s["body"]))
    top_res = [["Resolution", "Images", "Share"]] + [[x["resolution"], n(x["images"]), percentage(100*x["images"]/metrics["total"]["images"])] for x in res["top_resolutions"][:8]]
    story.append(table(top_res, [CONTENT_WIDTH * 0.4, CONTENT_WIDTH * 0.3, CONTENT_WIDTH * 0.3]))
    obj = metrics["objects_per_image"]
    story += [Spacer(1, 7), P(f"Objects per image: minimum {n(obj['min'])}, median {n(obj['median'])}, mean {f(obj['mean'])}, maximum {n(obj['max'])}. The Tukey upper fence is {f(obj['outlier_fence'])}; {n(obj['outlier_images'])} images are above it and warrant a spot check.", s["body"]),
              img(FIGURES / "objects_per_image_histogram.png"),
              P("Figure 4. Ground-truth object counts across all three splits. The summary table retains the full maximum and outlier count.", s["caption"]),
              P("6. Severity Mapping: Ground-Truth Projection", s["h1"]),
              P("The CleanOps severity implementation uses score = min(10, 5 x union_coverage + 3 x highest_hazard_weight + 0.4 x min(object_count,5)). Union coverage counts overlapping boxes once. Level cutoffs are LOW <2.5, MEDIUM 2.5-<5.0, HIGH 5.0-<7.5, and CRITICAL >=7.5. Hazard weights are Glass 0.8, Organic/Trash 0.6, Metal 0.5, Plastic 0.4, and Paper/Cardboard 0.2.", s["body"])]
    sev_rows = [["Projected level", "Images", "Share"]]
    for level in ("LOW", "MEDIUM", "HIGH", "CRITICAL"):
        item = metrics["severity_projection"]["levels"][level]
        sev_rows.append([level, n(item["images"]), percentage(item["percentage"])])
    story += [table(sev_rows, [CONTENT_WIDTH * 0.45, CONTENT_WIDTH * 0.28, CONTENT_WIDTH * 0.27]),
              Spacer(1, 5), P(f"Projected score: min {f(metrics['severity_projection']['score']['min'])}, median {f(metrics['severity_projection']['score']['median'])}, mean {f(metrics['severity_projection']['score']['mean'])}, max {f(metrics['severity_projection']['score']['max'])}.", s["body"]),
              P("These are rule-based projections from ground-truth boxes, not predictions from YOLO and not human severity labels. They are included to explain how box size, hazard mapping, and object count affect the current application score.", s["body"]),
              P("7. Class Mapping and Imbalance Assessment", s["h1"]),
              P("The 18-class training label mapping is the operative model label definition. Parent overrides map Bottle, Bottle cap, Cup, Lid, and Straw to Plastic to represent the majority-material policy.", s["body"])]
    im_rows = [["18-class label", "CleanOps class", "Rule"]]
    for name in metrics["source_18_class_order"]:
        item = mapping["taco_class_to_cleanops"][name]
        im_rows.append([name, item["cleanops_class"], item["rule"]])
    story.append(paragraph_table(im_rows, s,
                       [CONTENT_WIDTH * x for x in (0.35, 0.28, 0.37)]))
    max_share = max(x["percentage"] for x in metrics["overall_class_counts"].values())
    min_share = min(x["percentage"] for x in metrics["overall_class_counts"].values())
    ratio = max(x["boxes"] for x in metrics["overall_class_counts"].values()) / max(1, min(x["boxes"] for x in metrics["overall_class_counts"].values()))
    story += [Spacer(1, 8), P(f"Largest-to-smallest class ratio: {ratio:.2f}:1. Largest box share: {percentage(max_share)}; smallest: {percentage(min_share)}.", s["body"]),
              P("Priority recommendation: regroup near-duplicate/source-stem images so each group occurs in one split, then retrain and create a new frozen test baseline. After that, use validation-only comparisons for capped inverse-square-root class weights or weighted sampling; add reviewed object-aware crops or scale-aware augmentation to training; inspect material overrides; and report per-class metrics.", s["body"]),
              img(FIGURES / "sample_annotated_grid.png"),
              P("Figure 5. Real annotated examples from TACO_clean, mapped to the five CleanOps classes. Boxes reflect ground-truth YOLO labels.", s["caption"])]
    story += [P("8. Limitations and Defense Notes", s["h1"]),
              P("This is a dataset composition and integrity audit, not a model re-evaluation. The prior raw COCO audit (1,500 images / 4,784 annotations) and this 6,004-image YOLO export are different annotation views; do not mix their class percentages. Perceptual hashes and reviewed examples show cross-split near-duplicates in the current export, so existing test metrics may be optimistic. Automated geometry checks do not validate annotation semantics. Severity projection does not substitute for severity labels.", s["body"]),
              P("Short defense explanation: We inspected the final YOLO split files, applied the project's versioned 18-to-5 mapping, measured class balance and box geometry, and screened cross-split images using exact and perceptual hashes. The audit identified cross-split near-duplicates, which must be regrouped before claiming a clean held-out evaluation. We separately documented the TACO 60-category taxonomy and projected the current severity rule over annotated boxes, keeping these outputs distinct from model metrics and human severity labels.", s["body"]),
              P("9. Reproducibility and References", s["h1"]),
              P("From the repository root: python scripts/analytics/analyze_training_dataset.py --dataset-root &lt;path-to-TACO_clean&gt; --annotations-json TACO/data/annotations.json ; then run python scripts/analytics/build_dataset_analysis_report.py. Analysis reads the dataset only and writes a JSON summary, figures, the Markdown report, and this PDF.", s["body"])]
    references = ("[1] Proença, P. F., and Simões, P. (2020). TACO: Trash Annotations in Context for Litter Detection. "
                  "arXiv:2003.06975. DOI: 10.48550/arXiv.2003.06975. Project sources: ai/cleanops_data.yaml; "
                  "ai/class_mapping.json; ai/training/cleanops_yolov8_training.ipynb; TACO/data/annotations.json; "
                  "ai/inference/severity_calculator.py; ai/inference/app.py; docs/analytics/model_evaluation_report.md.")
    story.append(P(escape(references), s["small"]))
    story += [PageBreak(), P("Appendix A. Complete 60-Category TACO Crosswalk", s["h1"]),
              P("This table maps the 60 fine categories in the TACO COCO taxonomy through the matching 18-class parent mapping where possible; otherwise it applies the notebook's material keyword rule and fallback. Inherited majority-material overrides are intentional so that the table aligns with the current training taxonomy.", s["body"])]
    taxonomy_rows = [["ID", "TACO category", "Supercategory / rule basis", "CleanOps class"]]
    for row in metrics["fine_taxonomy_60_to_5"]:
        taxonomy_rows.append([str(row["taco_id"]), row["category"], row["mapping_basis"], row["cleanops_class"]])
    story.append(paragraph_table(taxonomy_rows, s,
                       [CONTENT_WIDTH * x for x in (0.07, 0.31, 0.38, 0.24)], font_size=7.1))
    story += [P("Ambiguous parent classes", s["h2"]),
              P("Glass bottle, Metal bottle cap, Glass cup, Metal lid, and Paper straw may inherit a parent override to Plastic. Cigarette and Unlabeled litter map to Organic/Trash; Styrofoam piece maps to Plastic. Other no-keyword fallbacks such as Carded blister pack, Rope & strings, Shoe, and Squeezable tube also map to Organic/Trash. These reflect the merged label policy and should be reviewed before retraining, with any change versioned and re-evaluated.", s["body"])]

    doc = SimpleDocTemplate(str(PDF_PATH), pagesize=A4, rightMargin=0.58*inch,
        leftMargin=0.58*inch, topMargin=0.64*inch, bottomMargin=0.58*inch,
        title="CleanOps Training Dataset Analysis Report", author="CleanOps Project Team",
        subject="TACO_clean split, leakage, geometry, class mapping, and severity analysis")
    doc.build(story, onFirstPage=on_page, onLaterPages=on_page)


def main() -> None:
    metrics = json.loads(METRICS_PATH.read_text(encoding="utf-8"))
    mapping = json.loads((ROOT / "ai" / "class_mapping.json").read_text(encoding="utf-8"))
    MARKDOWN_PATH.write_text(markdown_report(metrics, mapping), encoding="utf-8", newline="\n")
    pdf_report(metrics, mapping)
    print(json.dumps({"markdown": str(MARKDOWN_PATH), "pdf": str(PDF_PATH)}, indent=2))


if __name__ == "__main__":
    main()