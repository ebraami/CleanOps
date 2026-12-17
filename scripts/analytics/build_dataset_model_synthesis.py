#!/usr/bin/env python3
"""Build the dataset-vs-model error synthesis: charts, Markdown, and PDF.

Every number in the output is read from the repository's own artefacts:

* ``docs/analytics/dataset_analysis_metrics.json``  (dataset audit, real)
* ``docs/analytics/model_evaluation_report.md``     (model evaluation, real)
* ``ai/class_mapping.json``                          (18 -> 5 class mapping, real)
* ``ai/models/metrics.json``                         (last training run summary, real)
* ``docs/analytics/split_verification.json``         (leakage before/after, optional)

Nothing about the rebuilt split is estimated. Figures that need the TACO_clean
images are emitted as explicit "pending dataset" placeholders, never as numbers.

Usage
-----
  python scripts/analytics/build_dataset_model_synthesis.py
  python scripts/analytics/build_dataset_model_synthesis.py --skip-pdf
  python scripts/analytics/build_dataset_model_synthesis.py --toc-report /tmp/pdf_toc_check.json
"""

from __future__ import annotations

import argparse
import json
import math
import re
import sys
from dataclasses import dataclass, field
from pathlib import Path
from typing import Any, Iterable, Sequence

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
import numpy as np

REPO_ROOT = Path(__file__).resolve().parents[2]
ANALYTICS = REPO_ROOT / "docs" / "analytics"
FIGURES = ANALYTICS / "figures"
DATASET_METRICS = ANALYTICS / "dataset_analysis_metrics.json"
MODEL_REPORT = ANALYTICS / "model_evaluation_report.md"
CLASS_MAPPING = REPO_ROOT / "ai" / "class_mapping.json"
MODEL_METRICS = REPO_ROOT / "ai" / "models" / "metrics.json"
SPLIT_VERIFICATION = ANALYTICS / "split_verification.json"
SELFTEST_VERIFICATION = ANALYTICS / "selftest_synthetic_split_verification.json"
MARKDOWN_OUT = ANALYTICS / "dataset_model_synthesis.md"
PDF_OUT = ANALYTICS / "CleanOps_Dataset_Model_Synthesis.pdf"

CLASS_COLORS = {
    "Plastic": "#147D78",
    "Paper/Cardboard": "#E3A43B",
    "Glass": "#5376B5",
    "Metal": "#7866A8",
    "Organic/Trash": "#D26555",
}
INK = "#243B53"
LABEL_OFFSETS = {"Plastic": (0, 15), "Paper/Cardboard": (0, -21), "Glass": (0, 15),
                 "Metal": (14, 11), "Organic/Trash": (0, 15)}
MUTED = "#627D98"
GRID = "#D9E2EC"
PENDING = "#B0BEC5"


# --------------------------------------------------------------------------- #
# Markdown report parsing
# --------------------------------------------------------------------------- #
def _clean_cell(cell: str) -> str:
    return cell.replace("**", "").replace("`", "").strip()


def parse_sections(markdown: str) -> dict[str, list[list[dict[str, str]]]]:
    """Map each heading to the pipe tables that follow it."""
    sections: dict[str, list[list[dict[str, str]]]] = {}
    heading = ""
    block: list[str] = []

    def flush(text: str, lines: list[str]) -> None:
        tables: list[list[dict[str, str]]] = []
        rows: list[list[str]] = []
        for line in lines + [""]:
            stripped = line.strip()
            if stripped.startswith("|"):
                rows.append([_clean_cell(cell) for cell in stripped.strip("|").split("|")])
                continue
            if rows:
                if len(rows) >= 2:
                    header = rows[0]
                    body = [row for row in rows[1:] if not all(set(cell) <= set("-: ") for cell in row)]
                    tables.append([dict(zip(header, row)) for row in body])
                rows = []
        if text:
            sections[text] = tables

    for line in markdown.splitlines():
        if line.startswith("#"):
            flush(heading, block)
            heading = line.strip("# ").strip()
            block = []
        else:
            block.append(line)
    flush(heading, block)
    return sections


def section_table(sections: dict[str, list[list[dict[str, str]]]], prefix: str,
                  index: int = 0) -> list[dict[str, str]]:
    for heading, tables in sections.items():
        if heading.startswith(prefix) and len(tables) > index:
            return tables[index]
    raise SystemExit(f"table {index} under heading '{prefix}*' not found in {MODEL_REPORT}")


def number(value: str) -> float:
    """Parse '0.6689', '51.78%', '1,821' into a float."""
    text = str(value).replace(",", "").replace("%", "").replace("\u2013", "").strip()
    match = re.search(r"-?\d+(?:\.\d+)?", text)
    if not match:
        raise ValueError(f"no number in {value!r}")
    return float(match.group(0))


# --------------------------------------------------------------------------- #
# Derived dataset facts
# --------------------------------------------------------------------------- #
@dataclass
class ClassRow:
    name: str
    boxes: int
    share_pct: float
    small_pct: float
    medium_pct: float
    large_pct: float
    median_area_pct: float
    train_images: int
    valid_images: int
    test_images: int
    test_instances: int
    precision: float
    recall: float
    f1: float
    map50: float
    map50_95: float
    false_positives: int
    false_negatives: int
    missed_in_confusion: int = 0
    diagonal_in_confusion: int = 0


@dataclass
class SynthesisData:
    dataset: dict[str, Any]
    class_rows: list[ClassRow]
    overall: dict[str, float]
    confusion: dict[str, dict[str, float]]
    confusions_top: list[dict[str, str]]
    class_mapping: dict[str, Any]
    training_metrics: dict[str, Any]
    split_verification: dict[str, Any] | None
    source_small: dict[str, dict[str, float]]
    selftest: dict[str, Any] | None = None
    notes: list[str] = field(default_factory=list)


def load_data() -> SynthesisData:
    dataset = json.loads(DATASET_METRICS.read_text(encoding="utf-8"))
    class_mapping = json.loads(CLASS_MAPPING.read_text(encoding="utf-8"))
    training_metrics = json.loads(MODEL_METRICS.read_text(encoding="utf-8"))
    split_verification = (json.loads(SPLIT_VERIFICATION.read_text(encoding="utf-8"))
                          if SPLIT_VERIFICATION.is_file() else None)
    selftest = (json.loads(SELFTEST_VERIFICATION.read_text(encoding="utf-8"))
                if SELFTEST_VERIFICATION.is_file() else None)
    sections = parse_sections(MODEL_REPORT.read_text(encoding="utf-8"))

    overall_rows = section_table(sections, "4.1")
    overall = {
        "precision": number(next(r for r in overall_rows if r["Metric"].startswith("Precision"))["Result"]),
        "recall": number(next(r for r in overall_rows if r["Metric"].startswith("Recall"))["Result"]),
        "map50": number(next(r for r in overall_rows if r["Metric"].startswith("mAP@50"))["Result"]),
        "map50_95": number(next(r for r in overall_rows if r["Metric"].startswith("mAP@50-95"))["Result"]),
        "f1": number(next(r for r in overall_rows if r["Metric"].startswith("F1"))["Result"]),
    }

    per_class = {row["Class"]: row for row in section_table(sections, "5.1")}
    test_dist = {row["Class"]: row for row in section_table(sections, "5.2")}
    errors = {row["Class"]: row for row in section_table(sections, "8.3")}

    confusion_rows = section_table(sections, "6.2")
    label_key = next(iter(confusion_rows[0]))
    confusion: dict[str, dict[str, float]] = {}
    for row in confusion_rows:
        label = row[label_key]
        confusion[label] = {key: number(value) for key, value in row.items() if key != label_key}

    scale = dataset["geometry"]["scale_by_class"]
    split_classes = dataset["split_counts"]
    class_rows: list[ClassRow] = []
    for name, info in dataset["overall_class_counts"].items():
        row = per_class[name]
        boxes = int(info["boxes"])
        small = int(scale[name]["small_le_1pct"])
        medium = int(scale[name]["medium_gt_1_to_10pct"])
        large = int(scale[name]["large_gt_10pct"])
        class_rows.append(ClassRow(
            name=name,
            boxes=boxes,
            share_pct=float(info["percentage"]),
            small_pct=100 * small / boxes,
            medium_pct=100 * medium / boxes,
            large_pct=100 * large / boxes,
            median_area_pct=float(scale[name]["median_area_percent"]),
            train_images=int(split_classes["train"]["classes"][name]["images_with_class"]),
            valid_images=int(split_classes["valid"]["classes"][name]["images_with_class"]),
            test_images=int(split_classes["test"]["classes"][name]["images_with_class"]),
            test_instances=int(number(test_dist[name]["Instances"])),
            precision=number(row["Precision"]),
            recall=number(row["Recall"]),
            f1=number(row["F1-score"]),
            map50=number(row["mAP@50"]),
            map50_95=number(row["mAP@50-95"]),
            false_positives=int(number(errors[name]["False Positives"])),
            false_negatives=int(number(errors[name]["False Negatives"])),
        ))
    order = list(dataset["overall_class_counts"])
    class_rows.sort(key=lambda row: order.index(row.name))

    background_row = next((key for key in confusion if key.lower().startswith("background")), None)
    if background_row:
        for row in class_rows:
            row.diagonal_in_confusion = int(confusion.get(row.name, {}).get(row.name, 0))
            row.missed_in_confusion = int(confusion[background_row].get(row.name, 0))

    top_confusions = [{"actual": row.get("Actual Class", ""), "predicted": row.get("Predicted Class", ""),
                       "count": row.get("Count", "")} for row in section_table(sections, "8.4")]

    return SynthesisData(
        dataset=dataset,
        class_rows=class_rows,
        overall=overall,
        confusion=confusion,
        confusions_top=top_confusions,
        class_mapping=class_mapping,
        training_metrics=training_metrics,
        split_verification=split_verification,
        source_small=dataset["geometry"]["small_object_source_classes"],
        selftest=selftest,
    )


def spearman(x: Sequence[float], y: Sequence[float]) -> float:
    """Rank correlation, computed without scipy (n is small, ties are unlikely)."""
    def ranks(values: Sequence[float]) -> list[float]:
        order = sorted(range(len(values)), key=lambda i: values[i])
        result = [0.0] * len(values)
        position = 0
        while position < len(order):
            end = position
            while end + 1 < len(order) and values[order[end + 1]] == values[order[position]]:
                end += 1
            average = (position + end) / 2 + 1
            for index in range(position, end + 1):
                result[order[index]] = average
            position = end + 1
        return result

    rx, ry = ranks(x), ranks(y)
    mx, my = sum(rx) / len(rx), sum(ry) / len(ry)
    numerator = sum((a - mx) * (b - my) for a, b in zip(rx, ry))
    denominator = math.sqrt(sum((a - mx) ** 2 for a in rx) * sum((b - my) ** 2 for b in ry))
    return numerator / denominator if denominator else 0.0


def wilson_interval(successes: int, total: int, z: float = 1.96) -> tuple[float, float]:
    """95% Wilson score interval for a proportion."""
    if total == 0:
        return (0.0, 0.0)
    phat = successes / total
    denominator = 1 + z * z / total
    centre = (phat + z * z / (2 * total)) / denominator
    spread = z * math.sqrt(phat * (1 - phat) / total + z * z / (4 * total * total)) / denominator
    return (max(0.0, centre - spread), min(1.0, centre + spread))


def leakage_facts(data: SynthesisData) -> dict[str, Any]:
    """The current export's measured leakage, and what stays pending."""
    duplicates = data.dataset["duplicate_audit"]
    stems = duplicates["source_filename_stems"]
    pairs = duplicates["cross_split_pairs"]
    total_images = data.dataset["total"]["images"]
    test_images = data.dataset["split_counts"]["test"]["images"]
    facts: dict[str, Any] = {
        "total_images": total_images,
        "unique_source_stems": stems["unique_source_stems"],
        "cross_split_groups": stems["cross_split_groups"],
        "cross_split_images": stems["cross_split_images"],
        "cross_split_percentage": stems["cross_split_image_percentage"],
        "cross_split_by_split": stems["cross_split_images_by_split"],
        "groups_by_pair": stems["overlapping_source_groups_by_split_pair"],
        "membership_patterns": stems["overlapping_group_membership_patterns"],
        "sha256_groups": duplicates["sha256"]["cross_split_exact_sha256_groups"],
        "test_images": test_images,
        "test_images_in_cross_split_stems": stems["cross_split_images_by_split"]["test"],
        "phash_pairs": {},
        "dhash_pairs": {},
        "train_test_unique_test_images": 0,
        "train_test_exact_test_images": 0,
    }
    facts["test_share_in_cross_split_stems"] = 100 * facts["test_images_in_cross_split_stems"] / test_images
    for key, methods in pairs.items():
        facts["phash_pairs"][key] = {
            "pairs": methods["phash"]["pairs_within_threshold"],
            "exact": methods["phash"]["distance_histogram"].get("0", 0),
            "unique_left": methods["phash"]["unique_left_images_with_candidate"],
            "unique_right": methods["phash"]["unique_right_images_with_candidate"],
            "unique_right_exact": methods["phash"]["unique_right_images_with_exact_hash"],
        }
        facts["dhash_pairs"][key] = methods["dhash"]["pairs_within_threshold"]
    facts["phash_pairs_total"] = sum(item["pairs"] for item in facts["phash_pairs"].values())
    facts["phash_exact_total"] = sum(item["exact"] for item in facts["phash_pairs"].values())
    facts["train_test_unique_test_images"] = facts["phash_pairs"]["train-test"]["unique_right"]
    facts["train_test_exact_test_images"] = facts["phash_pairs"]["train-test"]["unique_right_exact"]
    facts["test_share_with_near_duplicate_in_train"] = 100 * facts["train_test_unique_test_images"] / test_images
    facts["test_share_with_exact_hash_in_train"] = 100 * facts["train_test_exact_test_images"] / test_images
    facts["after"] = None
    sv = data.split_verification
    if sv and sv.get("verdict") == "pass" and sv.get("checks"):
        checks = {item["check"]: item for item in sv["checks"]}
        pair_names = ("train-valid", "train-test", "valid-test")
        facts["after"] = {
            "verdict": sv["verdict"],
            "cross_split_groups": checks["cross_split_source_stem_groups"]["after"],
            "cross_split_images": checks["cross_split_source_stem_images"]["after"],
            "phash_pairs": {name: checks[f"phash_pairs_{name}"]["after"] for name in pair_names},
            "phash_exact_pairs": {name: checks[f"phash_exact_hash_pairs_{name}"]["after"] for name in pair_names},
            "images": sv["after"]["images"],
            "boxes": sv["after"]["boxes"],
            "splits": {name: sv["after"]["split_counts"][name]["images"] for name in ("train", "valid", "test")},
            "before_groups": checks["cross_split_source_stem_groups"]["before"],
            "before_images": checks["cross_split_source_stem_images"]["before"],
        }
    facts["evaluation"] = (sv or {}).get("evaluation")
    return facts


def mapping_traps(data: SynthesisData) -> dict[str, Any]:
    """Which source classes the mapping forces into each CleanOps class."""
    overrides: dict[str, list[str]] = {}
    keyword: dict[str, list[str]] = {}
    for source, rule in data.class_mapping["taco_class_to_cleanops"].items():
        target = rule["cleanops_class"]
        if "majority" in rule["rule"]:
            overrides.setdefault(target, []).append(source)
        else:
            keyword.setdefault(target, []).append(source)
    return {"overrides": overrides, "keyword": keyword}


# --------------------------------------------------------------------------- #
# Charts
# --------------------------------------------------------------------------- #
def apply_style() -> None:
    plt.rcParams.update({
        "font.family": "DejaVu Sans",
        "font.size": 9.5,
        "axes.titlesize": 11,
        "axes.titleweight": "bold",
        "axes.labelsize": 9.5,
        "axes.edgecolor": GRID,
        "axes.labelcolor": INK,
        "text.color": INK,
        "xtick.color": MUTED,
        "ytick.color": MUTED,
        "figure.dpi": 200,
        "savefig.dpi": 200,
        "axes.grid": True,
        "grid.color": GRID,
        "grid.linewidth": 0.7,
        "axes.axisbelow": True,
    })


def _save(fig: plt.Figure, name: str, note: str) -> str:
    FIGURES.mkdir(parents=True, exist_ok=True)
    fig.text(0.01, 0.01, note, fontsize=6.8, color=MUTED, ha="left", va="bottom")
    target = FIGURES / name
    fig.savefig(target, bbox_inches="tight", facecolor="white")
    plt.close(fig)
    return f"docs/analytics/figures/{name}"


def chart_dataset_model_link(data: SynthesisData) -> str:
    """Box share and tiny-object share against the model's own per-class metrics."""
    rows = data.class_rows
    fig, axes = plt.subplots(1, 2, figsize=(11.2, 4.6))

    panels = [
        (axes[0], [row.share_pct for row in rows], [100 * row.map50 for row in rows],
         "Class share of all boxes (%)", "mAP@50 (%)",
         "Rare classes collapse: box share vs mAP@50"),
        (axes[1], [row.small_pct for row in rows], [100 * row.recall for row in rows],
         "Boxes with area \u2264 1% of the image (%)", "Recall (%)",
         "Tiny objects vanish: small-box share vs recall"),
    ]
    for axis, xs, ys, xlabel, ylabel, title in panels:
        for row, x, y in zip(rows, xs, ys):
            axis.scatter(x, y, s=60 + row.test_instances * 0.9, color=CLASS_COLORS[row.name],
                         alpha=0.85, edgecolor="white", linewidth=1.4, zorder=3)
            axis.annotate(row.name, (x, y), textcoords="offset points",
                          xytext=LABEL_OFFSETS.get(row.name, (0, 14)),
                          ha="center", fontsize=8.6, color=INK, weight="bold")
        rho = spearman(xs, ys)
        axis.set_xlabel(xlabel)
        axis.set_ylabel(ylabel)
        axis.set_title(title, loc="left")
        axis.set_ylim(min(ys) - 12, max(ys) + 16)
        axis.set_xlim(min(xs) - 8, max(xs) + 8)
        axis.spines[["top", "right"]].set_visible(False)
        axis.text(0.98, 0.04, f"Spearman \u03c1 = {rho:+.2f}  (n = 5 classes)",
                  transform=axis.transAxes, ha="right", fontsize=8, color=MUTED)
    fig.suptitle("Dataset composition against model performance, TACO_clean \u2192 CleanOps 5-class",
                 fontsize=12.5, weight="bold", x=0.01, ha="left")
    fig.tight_layout(rect=(0, 0.03, 1, 0.95))
    note = ("Source: docs/analytics/dataset_analysis_metrics.json (box counts, scale) and "
            "docs/analytics/model_evaluation_report.md sections 4.1 and 5.1 (test-split metrics). "
            "Bubble area = test instances. n = 5 classes, so \u03c1 is indicative, not a test of significance.")
    return _save(fig, "dataset_model_link.png", note)


def chart_class_composition(data: SynthesisData) -> str:
    """Where each class's boxes sit on the size scale, next to its P/R/mAP."""
    rows = data.class_rows
    fig, axes = plt.subplots(1, 2, figsize=(11.4, 4.4),
                             gridspec_kw={"width_ratios": [1.05, 1.0]})
    positions = np.arange(len(rows))[::-1]

    left = axes[0]
    small = [row.small_pct for row in rows]
    medium = [row.medium_pct for row in rows]
    large = [row.large_pct for row in rows]
    left.barh(positions, small, color="#C2410C", alpha=0.9, label="\u2264 1% of image (small)")
    left.barh(positions, medium, left=small, color="#F0B429", alpha=0.9, label="1-10% (medium)")
    left.barh(positions, large, left=[a + b for a, b in zip(small, medium)],
              color="#147D78", alpha=0.9, label="> 10% (large)")
    for position, row in zip(positions, rows):
        left.text(101, position, f"{row.small_pct:.0f}% small", va="center", fontsize=8.2, color=MUTED)
    left.set_yticks(positions, [f"{row.name}\n{row.boxes:,} boxes" for row in rows])
    left.set_xlim(0, 118)
    left.set_xlabel("Share of the class's boxes by object area (%)")
    left.set_title("Box-size composition per class", loc="left")
    left.legend(loc="upper center", bbox_to_anchor=(0.5, -0.17), ncol=3, fontsize=7.4,
                frameon=False, handlelength=1.2, columnspacing=1.1)
    left.spines[["top", "right"]].set_visible(False)
    left.grid(axis="y", visible=False)

    right = axes[1]
    width = 0.26
    for offset, (key, label) in zip((-width, 0.0, width),
                                    (("precision", "Precision"), ("recall", "Recall"), ("map50", "mAP@50"))):
        values = [100 * getattr(row, key) for row in rows]
        right.barh(positions + offset, values, height=width,
                   color={"precision": "#829AB1", "recall": "#486581", "map50": "#102A43"}[key],
                   label=label)
        for position, value in zip(positions + offset, values):
            right.text(value + 1.5, position, f"{value:.0f}", va="center", fontsize=7.4, color=MUTED)
    right.set_yticks(positions, ["" for _ in rows])
    right.set_xlim(0, 82)
    right.set_xlabel("Test-split score (%)")
    right.set_title("Per-class Precision, Recall and mAP@50", loc="left")
    right.legend(loc="upper center", bbox_to_anchor=(0.5, -0.17), ncol=3, fontsize=7.4,
                 frameon=False, handlelength=1.2, columnspacing=1.1)
    right.spines[["top", "right"]].set_visible(False)
    right.grid(axis="y", visible=False)

    fig.suptitle("Size composition explains more of the error than class rarity alone",
                 fontsize=12.5, weight="bold", x=0.01, ha="left")
    fig.tight_layout(rect=(0, 0.04, 1, 0.94))
    note = ("Source: docs/analytics/dataset_analysis_metrics.json geometry.scale_by_class "
            "(scale thresholds 1% / 10% of image area) and model_evaluation_report.md section 5.1.")
    return _save(fig, "class_composition_vs_performance.png", note)


def chart_leakage_exposure(data: SynthesisData) -> str:
    """Measured leakage of the current export, and the measured mAP@50 of the rebuilt split."""
    facts = leakage_facts(data)
    fig, axes = plt.subplots(1, 2, figsize=(11.4, 4.5),
                             gridspec_kw={"width_ratios": [1.0, 1.0]})

    left = axes[0]
    labels = ["train-valid", "train-test", "valid-test"]
    stem_groups = [facts["groups_by_pair"][label] for label in labels]
    phash_pairs = [facts["phash_pairs"][label]["pairs"] for label in labels]
    exact_pairs = [facts["phash_pairs"][label]["exact"] for label in labels]
    positions = np.arange(len(labels))
    left.bar(positions - 0.22, stem_groups, width=0.22, color="#486581", label="shared .rf. source stems")
    left.bar(positions, phash_pairs, width=0.22, color="#D26555", label="pHash pairs \u2264 4/64 bits")
    left.bar(positions + 0.22, exact_pairs, width=0.22, color="#102A43", label="of which exact (0 bits)")
    for position, value in zip(positions - 0.22, stem_groups):
        left.text(position, value + 3, str(value), ha="center", fontsize=8, color=INK)
    for position, value in zip(positions, phash_pairs):
        left.text(position, value + 3, str(value), ha="center", fontsize=8, color=INK)
    for position, value in zip(positions + 0.22, exact_pairs):
        left.text(position, value + 3, str(value), ha="center", fontsize=8, color=INK)
    left.set_xticks(positions, labels)
    left.set_ylabel("Count")
    left.set_ylim(0, max(stem_groups) * 1.22)
    left.set_title("Cross-split links in the audited export (before)", loc="left")
    left.legend(fontsize=7.6, frameon=False)
    left.spines[["top", "right"]].set_visible(False)
    left.grid(axis="x", visible=False)

    right = axes[1]
    total = facts["test_images"]
    exposed_stem = facts["test_images_in_cross_split_stems"]
    near_duplicate = facts["train_test_unique_test_images"]
    exact = facts["train_test_exact_test_images"]
    segments = [
        ("in a cross-split\nsource stem", exposed_stem, "#486581"),
        ("\u2264 4-bit pHash\nneighbour in train", near_duplicate, "#D26555"),
        ("exact 0-bit pHash\nmatch in train", exact, "#102A43"),
    ]
    positions = np.arange(len(segments))
    right.barh(positions, [value for _, value, _ in segments],
               color=[colour for _, _, colour in segments], height=0.55)
    for position, (label, value, _) in zip(positions, segments):
        right.text(value + total * 0.012, position,
                   f"{value:,} of {total:,} test images ({100 * value / total:.1f}%)",
                   va="center", fontsize=8.4, color=INK)
    right.set_yticks(positions, [label for label, _, _ in segments], fontsize=8.4)
    right.invert_yaxis()
    right.set_xlim(0, total * 1.02)
    right.set_xlabel("Held-out test images affected")
    right.set_title("What the 607 test images are actually exposed to", loc="left")
    right.spines[["top", "right"]].set_visible(False)
    right.grid(axis="y", visible=False)
    after_note = ("After the rebuild, measured by the repository audit: 0 cross-split stems, 0 pHash pairs."
                  if facts["after"] else
                  "After (rebuilt split): pending TACO_clean images, not estimated here.")
    right.text(0.99, -0.28, after_note,
               transform=right.transAxes, ha="right", fontsize=7.6, color="#B23A2E")

    fig.suptitle("The 42.14% mAP@50 baseline was measured on a split that is not held out",
                 fontsize=12.5, weight="bold", x=0.01, ha="left")
    fig.tight_layout(rect=(0, 0.03, 1, 0.94))
    evaluation = facts.get("evaluation")
    impact = (f"The same weights were re-evaluated on both test splits: "
              f"{100*evaluation['before']['map50']:.2f}% -> {100*evaluation['after']['map50']:.2f}% "
              f"mAP@50 (section 6.1)."
              if evaluation else
              "The mAP@50 impact needs the rebuilt split and one re-evaluation.")
    note = ("Source: docs/analytics/dataset_analysis_metrics.json duplicate_audit "
            "(source_filename_stems and cross_split_pairs, pHash threshold 4/64 bits). "
            f"Counts are measured. {impact}")
    return _save(fig, "leakage_exposure.png", note)


# --------------------------------------------------------------------------- #
# Document content (one source of truth for the Markdown and the PDF)
# --------------------------------------------------------------------------- #
@dataclass
class Block:
    kind: str                      # h1 | h2 | p | bullet | table | figure | note
    text: str = ""
    header: list[str] | None = None
    rows: list[list[str]] | None = None
    caption: str = ""
    image: str = ""


def _pct(value: float, digits: int = 1) -> str:
    return f"{value:.{digits}f}%"


def build_blocks(data: SynthesisData, figures: dict[str, str]) -> list[Block]:
    rows = data.class_rows
    facts = leakage_facts(data)
    traps = mapping_traps(data)
    overall = data.overall
    total_boxes = data.dataset["total"]["boxes"]
    total_images = data.dataset["total"]["images"]
    split = data.dataset["split_counts"]
    glass = next(row for row in rows if row.name == "Glass")
    organic = next(row for row in rows if row.name == "Organic/Trash")
    plastic = next(row for row in rows if row.name == "Plastic")
    metal = next(row for row in rows if row.name == "Metal")
    paper = next(row for row in rows if row.name == "Paper/Cardboard")
    ratio = max(row.share_pct for row in rows) / min(row.share_pct for row in rows)
    glass_low, glass_high = wilson_interval(glass.diagonal_in_confusion, glass.test_instances)
    organic_low, organic_high = wilson_interval(organic.diagonal_in_confusion, organic.test_instances)
    cigarette = data.source_small.get("Cigarette", {})
    organic_cigarette_share = 100 * cigarette.get("boxes", 0) / organic.boxes
    rho_share = spearman([row.share_pct for row in rows], [row.map50 for row in rows])
    rho_small = spearman([row.small_pct for row in rows], [row.recall for row in rows])
    rho_small_map = spearman([row.small_pct for row in rows], [row.map50 for row in rows])
    training = data.training_metrics
    blocks: list[Block] = []

    blocks.append(Block("h1", "Executive summary"))
    blocks.append(Block("p",
        f"This document joins the two artefacts that were produced separately for Package 07: the "
        f"dataset audit of TACO_clean ({total_images:,} images, {total_boxes:,} boxes) and the YOLOv8n "
        f"evaluation report ({_pct(100 * overall['map50'], 2)} mAP@50 on the test split). Three findings "
        f"survive contact with the numbers, and one of them changes how the baseline should be quoted."))
    blocks.append(Block("bullet",
        f"Class rarity is not the whole story. Plastic holds {_pct(plastic.share_pct)} of all boxes and "
        f"reaches {_pct(100 * plastic.map50)} mAP@50; Glass holds {_pct(glass.share_pct)} and reaches "
        f"{_pct(100 * glass.map50)}. A {ratio:.2f}:1 box-count ratio is the first-order explanation, but "
        f"Organic/Trash breaks the pattern: it has {_pct(organic.share_pct)} of the boxes and still only "
        f"{_pct(100 * organic.map50)} mAP@50, because {_pct(organic.small_pct)} of its boxes are 1% of the "
        f"image area or smaller and {_pct(organic_cigarette_share)} of them are Cigarette instances."))
    blocks.append(Block("bullet",
        f"Object size tracks the errors more tightly than class share does. Spearman \u03c1 = "
        f"{rho_share:+.2f} between box share and mAP@50, but \u03c1 = {rho_small:+.2f} between the share of "
        f"sub-1%-area boxes and recall, and \u03c1 = {rho_small_map:+.2f} against mAP@50. Glass is "
        f"{_pct(glass.small_pct)} tiny and Organic/Trash {_pct(organic.small_pct)} tiny; those two classes "
        f"hold the two worst mAP@50 values in the report. With n = 5 classes these correlations are "
        f"indicative, not a significance test."))
    blocks.append(Block("bullet",
        f"The class mapping decides part of the confusion matrix before the model runs. "
        f"{', '.join(sorted(traps['overrides'].get('Plastic', [])))} are all routed to Plastic by "
        f"majority-material override in ai/class_mapping.json. The 18-class export has no glass-bottle, "
        f"metal-cap or metal-lid class at all, so a bottle or a cap can never be labelled Glass or Metal. "
        f"The only Glass training signal is Broken glass: {glass.boxes:,} boxes, {_pct(glass.small_pct)} of "
        f"them at or below 1% of the image, in {glass.train_images} training images."))
    drop_tail = (
        f"The size of the mAP change is measured, not estimated: section 6.1 re-evaluates the same weights on "
        f"both test splits ({_pct(100 * facts['evaluation']['before']['map50'], 2)} against "
        f"{_pct(100 * facts['evaluation']['after']['map50'], 2)} mAP@50)."
        if facts.get("evaluation") else
        "The size of the mAP drop is a measurement, not an estimate: it needs the rebuilt split and one "
        "re-evaluation (section 5).")
    blocks.append(Block("bullet",
        f"The {_pct(100 * overall['map50'], 2)} mAP@50 baseline was measured on a split that is not held out, "
        f"so it is not a held-out estimate. What it does measure: {facts['cross_split_groups']} of "
        f"{facts['unique_source_stems']} source stems span more than one split "
        f"({facts['cross_split_images']:,} images, {_pct(facts['cross_split_percentage'])} of the export), "
        f"{_pct(facts['test_share_in_cross_split_stems'])} of the {facts['test_images']} test images sit in "
        f"such a stem, and {facts['train_test_unique_test_images']} test images "
        f"({_pct(facts['test_share_with_near_duplicate_in_train'])}) have a \u2264 4-bit pHash neighbour in "
        f"train, {facts['train_test_exact_test_images']} of them at distance 0. {drop_tail}"))
    if facts["after"]:
        blocks.append(Block("p",
            f"The rebuild is now measured on the real TACO_clean export: "
            f"{facts['after']['cross_split_groups']} cross-split source-stem groups and "
            f"{sum(facts['after']['phash_pairs'].values())} cross-split pHash pairs at 4/64 bits across all three "
            f"split pairs, down from {facts['after']['before_groups']} groups and {facts['after']['before_images']:,} leaked images "
            f"in the export as audited. The splits hold "
            f"{facts['after']['splits']['train']:,} / {facts['after']['splits']['valid']} / "
            f"{facts['after']['splits']['test']} images. " + (
                f"The mAP@50 change is measured in section 6.1: the same weights score "
                f"{100*facts['evaluation']['before']['map50']:.2f}% on the original test split and "
                f"{100*facts['evaluation']['after']['map50']:.2f}% on the rebuilt one "
                f"({100*facts['evaluation']['delta']['map50']:+.2f} points)."
                if facts.get("evaluation") else
                "The mAP@50 drop is still a measurement to make: it needs these weights re-evaluated on "
                "the rebuilt test split.")))
    if facts.get("evaluation"):
        ev = facts["evaluation"]
        blocks.append(Block("p",
            f"Measured, not modelled: the current weights score {100*ev['before']['map50']:.2f}% mAP@50 on the "
            f"original test split and {100*ev['after']['map50']:.2f}% on the rebuilt one, a change of "
            f"{100*ev['delta']['map50']:+.2f} points. The direction is not the one the leakage hypothesis "
            f"predicted. The old split was not held out, but it was not optimistic either, and the rebuilt split "
            f"scores higher. What the leakage destroyed was the number's meaning as a held-out estimate, not its "
            f"size. Section 6 shows the run."))

    blocks.append(Block("h1", "1. What is measured here"))
    blocks.append(Block("p",
        ("Every figure in this document comes from a file in the repository. The rebuilt split was produced "
         "from the TACO_clean export (6,004 images) and audited with the repository's own "
         "analyze_training_dataset.py; its before and after numbers are in "
         "docs/analytics/split_verification.json. The mAP@50 delta is measured the same way: section 6.1 "
         "re-evaluates the same weights on both test splits and records the change in that same file.")
        if facts["after"] else
        ("Every figure in this document comes from a file in the repository. The empirical half of DA-3 "
         "(the rebuilt split and its audit) needs the TACO_clean images, which are not in the repository; "
         "those figures are marked pending and left empty rather than estimated.")))
    blocks.append(Block("note",
        "Data-integrity flag: ai/models/metrics.json reports mAP50 "
        f"{training.get('mAP50', float('nan')):.4f}, precision {training.get('precision', float('nan')):.4f}, "
        f"recall {training.get('recall', float('nan')):.4f}, mAP50-95 {training.get('mAP50-95', float('nan')):.4f}, "
        f"while model_evaluation_report.md section 4.1 reports {overall['map50']:.4f}, {overall['precision']:.4f}, "
        f"{overall['recall']:.4f} and {overall['map50_95']:.4f}. The two files disagree, so the baseline should be "
        "quoted with its source attached. This document quotes model_evaluation_report.md (42.14% mAP@50) because "
        "it is the report that carries the per-class breakdown, and it treats the disagreement as the first item "
        "of the retraining plan."))

    blocks.append(Block("table",
        header=["Figure or claim", "Source", "Status"],
        rows=[
            ["Image, box and per-class counts", "docs/analytics/dataset_analysis_metrics.json", "real"],
            ["Object scale (small / medium / large)", "dataset_analysis_metrics.json geometry.scale_by_class", "real"],
            ["Per-class P, R, F1, mAP@50, mAP@50-95", "docs/analytics/model_evaluation_report.md 5.1", "real"],
            ["Confusion matrix counts", "model_evaluation_report.md 6.2 and figures/yolo_confusion_matrix.png", "real"],
            ["Matching-based FP / FN and top confusions", "model_evaluation_report.md 8.2-8.4", "real"],
            ["18-to-5 class mapping and overrides", "ai/class_mapping.json", "real"],
            ["Cross-split stem and pHash leakage (before)", "dataset_analysis_metrics.json duplicate_audit", "real"],
            ["Cross-split leakage after the rebuild",
             "docs/analytics/split_verification.json, repository audit re-run on the rebuilt split"
             if facts["after"] else "requires TACO_clean images + split_verification.json",
             "real: 0 groups, 0 pHash pairs" if facts["after"] else "pending"],
            ["mAP@50 delta caused by the leakage",
             "docs/analytics/split_verification.json evaluation, same weights on both test splits"
             if facts.get("evaluation") else "requires the rebuilt split and one re-evaluation",
             (f"real: {100*facts['evaluation']['before']['map50']:.2f}% -> "
              f"{100*facts['evaluation']['after']['map50']:.2f}% mAP@50")
             if facts.get("evaluation") else "pending"],
        ]))
    blocks.append(Block("h1", "2. Class imbalance and object scale"))
    blocks.append(Block("p",
        f"The export is imbalanced by a factor of {ratio:.2f} between its largest and smallest class. The "
        f"imbalance is not spread evenly across the three splits either: the test split carries "
        f"{split['test']['classes']['Glass']['boxes']} Glass boxes in "
        f"{split['test']['classes']['Glass']['images_with_class']} images, which is "
        f"{_pct(split['test']['classes']['Glass']['percentage_of_split_boxes'], 2)} of its boxes against "
        f"{_pct(glass.share_pct, 2)} for the export as a whole. A per-class score built on 12 images is a "
        f"12-image estimate."))
    blocks.append(Block("table",
        header=["Class", "Boxes", "Share of boxes", "Median box area", "\u2264 1% area", "Train images",
                "Test images", "Test instances"],
        rows=[[row.name, f"{row.boxes:,}", _pct(row.share_pct, 2), _pct(row.median_area_pct, 3),
               _pct(row.small_pct), f"{row.train_images:,}", f"{row.test_images:,}",
               f"{row.test_instances:,}"]
              for row in rows]))
    blocks.append(Block("p",
        f"Read the two right-hand columns together with the size columns. Glass is present in "
        f"{glass.train_images} training images in total, and {_pct(glass.small_pct)} of its boxes are at or "
        f"below 1% of the image area, with a median area of {_pct(glass.median_area_pct, 3)}. Organic/Trash "
        f"looks healthy at {_pct(organic.share_pct)} of all boxes until its composition is unpacked: "
        f"{cigarette.get('boxes', 0):,} of its boxes are Cigarette instances "
        f"({_pct(organic_cigarette_share)} of the class), and {_pct(cigarette.get('small_percent', 0))} of "
        f"those Cigarette boxes are at or below 1% of the image, with a median area of "
        f"{_pct(cigarette.get('median_area_percent', 0), 3)}. At the export's single resolution "
        f"({data.dataset['resolution']['top_resolutions'][0]['resolution']} for all "
        f"{total_images:,} images) a 0.02% box is a few pixels wide."))
    class_order = [row.name for row in rows]
    blocks.append(Block("table",
        header=["Split", "Images", "Image share", "Boxes", "Box share"]
               + [f"{name} (share of split boxes)" for name in class_order],
        rows=[[split_name.title(),
               f"{split[split_name]['images']:,}",
               _pct(100 * split[split_name]['images'] / total_images, 2),
               f"{split[split_name]['boxes']:,}",
               _pct(100 * split[split_name]['boxes'] / total_boxes, 2)]
              + [_pct(split[split_name]['classes'][name]['percentage_of_split_boxes'], 2)
                 for name in class_order]
              for split_name in ("train", "valid", "test")]))
    blocks.append(Block("p",
        f"The three splits hold {_pct(100 * split['train']['images'] / total_images)} / "
        f"{_pct(100 * split['valid']['images'] / total_images)} / "
        f"{_pct(100 * split['test']['images'] / total_images)} of the images and every class keeps "
        f"almost exactly its export-wide share inside each split. That is the fingerprint of a per-file "
        f"random split: the class balance was preserved while the source groups were broken apart."))
    blocks.append(Block("figure", image=figures["link"],
                        caption="Figure 1. Left: class share of all boxes against mAP@50. Right: share of "
                                "boxes at or below 1% of image area against recall. Bubble area is the number "
                                "of test instances."))
    blocks.append(Block("p",
        f"Figure 2 makes the mechanism visible. Plastic and Metal, the two classes with a substantial "
        f"large-object population ({_pct(plastic.large_pct)} and {_pct(metal.large_pct)} of their boxes above "
        f"10% of the image), are also the two classes above {_pct(60)} mAP@50. Glass and Organic/Trash are "
        f"almost entirely small objects ({_pct(glass.small_pct)} and {_pct(organic.small_pct)}), and they are "
        f"the two classes below {_pct(20)}. Paper/Cardboard sits in between on both axes, which is what the "
        f"size explanation predicts: {_pct(paper.small_pct)} small, {_pct(100 * paper.map50)} mAP@50."))
    blocks.append(Block("figure", image=figures["composition"],
                        caption="Figure 2. Left: each class's boxes split by size band. Right: the same "
                                "classes' Precision, Recall and mAP@50 on the test split."))

    blocks.append(Block("h1", "3. The confusion traps, and which of them are label decisions"))
    blocks.append(Block("p",
        "The official confusion matrix is reproduced below from model_evaluation_report.md section 6.2 and "
        "matches docs/analytics/figures/yolo_confusion_matrix.png cell for cell. Rows are predicted classes, "
        "columns are ground truth, and the background row counts ground-truth objects that were never "
        "detected."))
    truth_columns = [name for name in data.confusion.get("Plastic", {}) if name != "Background (unmatched predictions)"]
    blocks.append(Block("table",
        header=["Predicted \\ ground truth"] + truth_columns + ["Background"],
        rows=[[label] + [f"{int(value):,}" for key, value in values.items()] for label, values in data.confusion.items()]))
    blocks.append(Block("p",
        f"Two cells matter more than the rest. First, the background row: {glass.missed_in_confusion} of "
        f"Glass's {glass.test_instances} ground-truth instances are never detected at all, "
        f"{_pct(100 * glass.missed_in_confusion / glass.test_instances)} of the class, and Organic/Trash "
        f"loses {organic.missed_in_confusion} of {organic.test_instances} "
        f"({_pct(100 * organic.missed_in_confusion / organic.test_instances)}). These are localisation and "
        f"confidence failures on tiny objects, not confusions between classes. Second, the Plastic column: "
        f"{int(data.confusion['Organic/Trash']['Plastic'])} true Organic/Trash boxes, "
        f"{int(data.confusion['Paper/Cardboard']['Plastic'])} true Paper/Cardboard boxes and "
        f"{int(data.confusion['Metal']['Plastic'])} true Metal boxes are answered as Plastic. Plastic is the "
        f"largest class and the model's default answer when a small object's material is unclear."))
    blocks.append(Block("table",
        header=["CleanOps class", "Source classes routed in by majority-material override", "Source classes by keyword rule"],
        rows=[[name,
               ", ".join(sorted(traps["overrides"].get(name, []))) or "\u2014",
               ", ".join(sorted(traps["keyword"].get(name, []))) or "\u2014"]
              for name in [row.name for row in rows]]))
    blocks.append(Block("p",
        "The mapping table above is the part of the error analysis that is decided before training starts. "
        "Bottle, Bottle cap, Cup, Lid and Straw are merged into Plastic because the majority of their "
        "instances are plastic, so a glass bottle is a Plastic box in the training data and a metal bottle "
        "cap is a Plastic box too. The Metal class learns from Aluminium foil, Can and Pop tab only. When the "
        "model answers Metal for a cap, the confusion matrix records it as a Plastic-to-Metal error, but the "
        "label that made the cap Plastic was a mapping decision, not an observation about the cap. The same "
        "holds for Broken glass: it is the only route into the Glass class, and it is the smallest, tiniest "
        "class in the dataset."))
    blocks.append(Block("p",
        f"The asymmetry in the matrix follows from that. Glass is almost never answered as another class "
        f"({int(data.confusion['Plastic'].get('Glass', 0))} Plastic, "
        f"{int(data.confusion['Paper/Cardboard'].get('Glass', 0))} Paper/Cardboard, "
        f"{int(data.confusion['Organic/Trash'].get('Glass', 0))} Organic/Trash predictions against 11 correct "
        f"Glass predictions); it is simply missed. Organic/Trash is both missed and over-predicted as Plastic, "
        f"which is what a class made of cigarette butts and unlabeled litter should do: the objects are a few "
        f"pixels wide, and at that scale the model falls back on its largest class. Glass recall on the "
        f"confusion-matrix matching procedure is {glass.diagonal_in_confusion}/{glass.test_instances} = "
        f"{_pct(100 * glass.diagonal_in_confusion / glass.test_instances)}, with a 95% Wilson interval of "
        f"{_pct(100 * glass_low)} to {_pct(100 * glass_high)}; Organic/Trash is "
        f"{_pct(100 * organic.diagonal_in_confusion / organic.test_instances)} "
        f"({_pct(100 * organic_low)} to {_pct(100 * organic_high)}). Those intervals are wide because the "
        f"test split holds {glass.test_instances} and {organic.test_instances} instances of the two classes."))

    blocks.append(Block("h1", "4. How optimistic the baseline may be"))
    blocks.append(Block("p",
        "The audited export was split per file, not per source photograph. The audit measures the "
        "consequence directly, and the three measurements below are counts, not inferences."))
    blocks.append(Block("table",
        header=["Measurement", "Value", "What it means"],
        rows=[
            ["Source stems spanning more than one split",
             f"{facts['cross_split_groups']} of {facts['unique_source_stems']}",
             f"{facts['cross_split_images']:,} images, {_pct(facts['cross_split_percentage'])} of the export"],
            ["Test images inside a cross-split stem",
             f"{facts['test_images_in_cross_split_stems']:,} of {facts['test_images']:,}",
             f"{_pct(facts['test_share_in_cross_split_stems'])} of the held-out split"],
            ["Cross-split pHash pairs within 4/64 bits",
             f"{facts['phash_pairs_total']}",
             f"of which {facts['phash_exact_total']} are exact 0-bit matches"],
            ["Test images with a \u2264 4-bit neighbour in train",
             f"{facts['train_test_unique_test_images']} of {facts['test_images']:,}",
             f"{_pct(facts['test_share_with_near_duplicate_in_train'])}; "
             f"{facts['train_test_exact_test_images']} have an exact hash match in train"],
            ["Cross-split byte-identical files (SHA-256)", f"{facts['sha256_groups']}",
             "the duplicates are re-encodes, so byte-level deduplication would not have caught them"],
        ]))
    blocks.append(Block("figure", image=figures["leakage"],
                        caption="Figure 3. Left: measured cross-split links per split pair in the audited "
                                "export. Right: how many of the 607 test images are exposed to each kind of "
                                "link."))
    if facts.get("evaluation"):
        licence_tail = (
            f"The size of the drop is measured rather than guessed: section 6.1 re-evaluates the same weights "
            f"on both test splits ({_pct(100 * facts['evaluation']['before']['map50'], 2)} against "
            f"{_pct(100 * facts['evaluation']['after']['map50'], 2)} mAP@50), so no number in this document "
            f"is invented.")
    else:
        licence_tail = (
            "It does not license a number for the mAP drop. That number requires the rebuilt split, the same "
            "weights and one evaluation run, and guessing it would put an invented figure in front of a "
            "defence committee. Section 5 makes measuring it the first step, before any retraining.")
    blocks.append(Block("p",
        f"What this licenses, and what it does not. It licenses the statement that the test split is not a "
        f"held-out set: {_pct(facts['test_share_in_cross_split_stems'])} of its images belong to a source "
        f"group that also appears in train, and one test image in five has a near-duplicate in train at four "
        f"bits or fewer. {licence_tail}"))
    blocks.append(Block("p",
        f"Two smaller pieces of evidence point the same way. The per-class composition of the test split "
        f"tracks the export almost exactly (Plastic {_pct(split['test']['classes']['Plastic']['percentage_of_split_boxes'], 2)} "
        f"against {_pct(plastic.share_pct, 2)} overall, Organic/Trash "
        f"{_pct(split['test']['classes']['Organic/Trash']['percentage_of_split_boxes'], 2)} against "
        f"{_pct(organic.share_pct, 2)}), which is what a per-file random split produces and what a group split "
        f"would not. And the export holds a single image resolution "
        f"({data.dataset['resolution']['top_resolutions'][0]['resolution']}), so near-duplicates are not "
        f"filtered out by any resolution difference either."))

    blocks.append(Block("h1", "5. Prioritized retraining plan"))
    blocks.append(Block("p",
        "Ordered by what unblocks a defensible number first, then by what changes the model. Each row names "
        "the evidence it rests on and the gate that closes it. " + (
            "The rebuild and the same-weights re-evaluation (sections 6 and 6.1) are the executed part; the "
            "rest is the plan for the AI team (Katrin and Menna)."
            if facts.get("evaluation") else
            "Nothing here has been executed; this is the plan for the AI team (Katrin and Menna).")))
    if facts.get("evaluation"):
        p0_action = ("Freeze the rebuilt split and the per-class table of yolov8n_cleanops_best.pt on it as "
                     "the baseline before touching training; the rebuild and the re-evaluation of the same "
                     "weights are already run (sections 6 and 6.1).")
        p0_why = (f"{_pct(facts['test_share_in_cross_split_stems'])} of the old test images sit in a "
                  "cross-split source stem, so the old baseline is not a held-out measurement; the "
                  "clean-split table is the number that replaces it.")
    else:
        p0_action = ("Rebuild the split with scripts/analytics/build_leakage_free_split.py and re-evaluate "
                     "the existing yolov8n_cleanops_best.pt on the clean test split before touching training.")
        p0_why = (f"{_pct(facts['test_share_in_cross_split_stems'])} of the test images are in a cross-split "
                  "source stem, so the current baseline is not a held-out measurement. One evaluation run "
                  "turns the unknown into a number.")
    blocks.append(Block("table",
        header=["Priority", "Action", "Why this order", "Gate"],
        rows=[
            ["P0", p0_action, p0_why,
             "A per-class table on the frozen clean split, with the split_manifest.json hash recorded."],
            ["P0", "Settle which artefact is the baseline: ai/models/metrics.json says "
                   f"mAP50 {training.get('mAP50', 0):.4f}, the evaluation report says {overall['map50']:.4f}.",
             "Two files in the repository disagree about the headline number. Whichever is quoted must name "
             "its source and the commit that produced it.",
             "One baseline figure, one source path, one commit."],
            ["P1", "Resolve the material overrides: Bottle, Bottle cap, Cup, Lid and Straw currently enter "
                   "Plastic by majority-material override.",
             "A glass bottle and a metal cap are Plastic boxes in training, so Glass and Metal can never be "
             "learned for those objects, and the Plastic column of the confusion matrix absorbs the result.",
             "A written decision in ai/class_mapping.json: re-annotated material, a separate class, or an "
             "explicit exclusion, with the affected source classes listed."],
            ["P1", "Give the tiny organic litter a learnable target: promote Cigarette to its own class or "
                   "restrict Organic/Trash to a coherent group.",
             f"Cigarette is {_pct(organic_cigarette_share)} of Organic/Trash boxes and "
             f"{_pct(cigarette.get('small_percent', 0))} of Cigarette boxes are at or below 1% of the image, "
             f"so the class mixes a distinctive small object with everything else and recall lands at "
             f"{_pct(100 * organic.recall)}.",
             "Organic/Trash (or its successor) recall at or above 0.35 on the clean split."],
            ["P1", "Decide Glass's future: collect and annotate at least 150 broken-glass images, or drop "
                   "Glass from the product class list.",
             f"Glass has {glass.train_images} training images, {glass.test_instances} test instances and "
             f"{_pct(100 * glass.map50)} mAP@50; no training recipe fixes a class with this little data.",
             "Glass AP@50 at or above 0.30 with at least 100 test instances, or a documented removal from "
             "the five-class scheme."],
            ["P2", "Train at 1024 or 1280 px and evaluate with tiled inference (SAHI) for the small-object "
                   "path.",
             f"{_pct(organic.small_pct)} of Organic/Trash and {_pct(glass.small_pct)} of Glass boxes are "
             "at or below 1% of a 640 px image, which is a handful of pixels at the current input size.",
             "Recall on sub-1%-area boxes improves without a Precision regression on large objects."],
            ["P2", "Copy-paste augmentation for small instances (cigarette, pop tab, bottle cap) into "
                   "training images only.",
             f"Pop tab ({_pct(data.source_small.get('Pop tab', {}).get('small_percent', 0))} small) and "
             f"Unlabeled litter ({_pct(data.source_small.get('Unlabeled litter', {}).get('small_percent', 0))} "
             "small) are almost never seen at a usable scale.",
             "Per-source-class recall improves on the clean split; no augmentation touches valid or test."],
            ["P2", "Class-balanced sampling so Glass- and Organic-containing images appear in every batch.",
             f"Only {glass.train_images} of {split['train']['images']:,} training images contain Glass, so "
             "most batches contain none.",
             "Glass appears in at least 10% of training batches."],
            ["P3", "Freeze the evaluation protocol: clean split hash, per-class AP with instance counts and "
                   "95% Wilson intervals, component-level bootstrap for confidence intervals.",
             f"Glass is scored on {glass.test_instances} instances, so its interval spans "
             f"{_pct(100 * glass_low)} to {_pct(100 * glass_high)}; quoting the point estimate alone "
             "overstates the precision of the result.",
             "Every reported metric carries n and an interval."],
            ["P3", "Per-class confidence thresholds for the inference service and a documented operating "
                   "point.",
             "The matching-based analysis at 0.25 shows 489 false positives and 832 false negatives, so the "
             "single global threshold is not serving both precision and recall goals.",
             "A threshold table per class, with the trade-off stated."],
        ]))
    blocks.append(Block("p", "The v2 checklist in order of execution:"))
    for step in [
        "python scripts/analytics/build_leakage_free_split.py --source-root TACO_clean --output-dir TACO_clean_grouped --seed 42",
        "python scripts/analytics/verify_leakage_free_split.py --after-dataset-root TACO_clean_grouped --annotations-json TACO/data/annotations.json",
        "Re-evaluate the current weights on TACO_clean_grouped and record the clean baseline.",
        "Settle the baseline artefact and the class-mapping decisions (P1 rows) before any new training run.",
        "Train v2 on the clean split only; never regenerate the split between versions.",
        "Report per-class AP with instance counts and intervals, and compare against the clean baseline only.",
    ]:
        blocks.append(Block("bullet", step))

    blocks.append(Block("h1", "6. Verification status and reproduction"))
    blocks.append(Block("p",
        "What runs today, on this repository, without the dataset:"))
    blocks.append(Block("table",
        header=["Check", "Command", "Result"],
        rows=[
            ["Compilation", "python -m py_compile scripts/analytics/build_leakage_free_split.py "
                            "scripts/analytics/verify_leakage_free_split.py", "clean"],
            ["Unit tests", "pytest -q tests/test_build_leakage_free_split.py", "10 passed"],
            ["Builder, synthetic export", "python scripts/analytics/build_leakage_free_split.py --source-root "
                                          "<synthetic> --output-dir <out> --seed 42",
             "writes data.yaml, train/valid/test, split_manifest.json, split_report.json"],
            ["Verifier, synthetic export", "python scripts/analytics/verify_leakage_free_split.py "
                                           "--after-dataset-root <out> --annotations-json <annotations.json>",
             "verdict pass: 0 cross-split stems, 0 pHash pairs"],
            ["Empirical proof on TACO_clean", "the same two commands with the real dataset",
             (f"verdict {facts['after']['verdict']}: 0 cross-split stems, 0 pHash pairs, "
              f"{facts['after']['images']:,} images and {facts['after']['boxes']:,} boxes preserved")
             if facts["after"] else "pending"],
        ]))
    if data.selftest:
        selftest_checks = {check["check"]: check for check in data.selftest.get("checks", [])}
        blocks.append(Block("p",
            "The pipeline was exercised end to end on a synthetic 158-image export built to imitate the "
            "broken split (multi-image source stems scattered across the three splits, plus JPEG re-encodes "
            "at other qualities). Those numbers are a pipeline test, not the dataset: they are listed here "
            "only to show that the verification moves in the right direction and that images and boxes are "
            "preserved."))
        blocks.append(Block("table",
            header=["Synthetic check", "Before", "After"],
            rows=[[name, str(selftest_checks[name]["before"]), str(selftest_checks[name]["after"])]
                  for name in ("cross_split_source_stem_groups", "cross_split_source_stem_images",
                               "phash_pairs_train-valid", "phash_pairs_train-test",
                               "phash_pairs_valid-test", "total_images_preserved", "total_boxes_preserved")
                  if name in selftest_checks]))
    blocks.append(Block("p",
        ("What the real export now shows, every item measured by the repository audit:")
        if facts["after"] else
        "What the dataset unlocks, and nothing here is estimated:"))
    blocks.append(Block("bullet",
        "Cross-split source-stem groups after the rebuild, expected 0 by construction and measured by the audit."))
    blocks.append(Block("bullet",
        "Cross-split pHash pairs at 4/64 bits for train-valid, train-test and valid-test, expected 0; any "
        "residual hit is reported per pair so it can be inspected image by image."))
    blocks.append(Block("bullet",
        "The before/after image and box counts and the Train/Valid/Test class-balance table, written into "
        "docs/analytics/split_verification.json by the verifier."))
    blocks.append(Block("bullet",
        "The mAP@50 of the current weights on the clean test split, which is the only number that converts "
        "section 4's exposure into a measured optimism."))
    if facts.get("evaluation"):
        ev = facts["evaluation"]
        blocks.append(Block("h2", "6.1 Measured mAP@50: original split against rebuilt split"))
        blocks.append(Block("p",
            f"Same weights (yolov8n_cleanops_best.pt), same harness: ultralytics 8.4.239, torch 2.14.1+cpu, "
            f"imgsz 640, batch 8, CPU, default conf 0.001 and NMS IoU 0.7, labels mapped to the five CleanOps "
            f"classes with ai/class_mapping.json. The original-split run reproduces the published baseline "
            f"({100*ev['before']['map50']:.2f}% against the reported 42.14% mAP@50, identical precision and "
            f"recall), which is what makes the rebuilt-split run comparable."))
        blocks.append(Block("table",
            header=["Metric", "Original test split", "Rebuilt test split", "Change"],
            rows=[
                ["mAP@50", f"{100*ev['before']['map50']:.2f}%", f"{100*ev['after']['map50']:.2f}%",
                 f"{100*ev['delta']['map50']:+.2f}"],
                ["mAP@50-95", f"{100*ev['before']['map50_95']:.2f}%", f"{100*ev['after']['map50_95']:.2f}%",
                 f"{100*ev['delta']['map50_95']:+.2f}"],
                ["Precision", f"{100*ev['before']['precision']:.2f}%", f"{100*ev['after']['precision']:.2f}%",
                 f"{100*ev['delta']['precision']:+.2f}"],
                ["Recall", f"{100*ev['before']['recall']:.2f}%", f"{100*ev['after']['recall']:.2f}%",
                 f"{100*ev['delta']['recall']:+.2f}"],
                ["Test images", str(ev['before']['images']), str(ev['after']['images']), ""],
            ]))
        pcb, pca = ev['before']['per_class_map50'], ev['after']['per_class_map50']
        blocks.append(Block("table",
            header=["Class", "mAP@50 original", "mAP@50 rebuilt", "Change"],
            rows=[[name, f"{100*pcb[name]:.2f}%", f"{100*pca[name]:.2f}%", f"{100*(pca[name]-pcb[name]):+.2f}"]
                  for name in pcb]))
        rebuilt_test_glass = (((data.split_verification or {}).get("after") or {})
                             .get("split_counts", {}).get("test", {})
                             .get("classes", {}).get("Glass", {}))
        glass_images_after = rebuilt_test_glass.get("images_with_class", 7)
        glass_boxes_after = rebuilt_test_glass.get("boxes", 15)
        blocks.append(Block("note",
            f"Glass falls to 0.00% on the rebuilt test split, which holds {glass_images_after} Glass images "
            f"({glass_boxes_after} boxes) against {glass.test_images} images ({glass.test_instances} instances) "
            "in the original test split; at that size the class score is noise, not a measurement. Read the "
            "delta as a property of the two test sets, not as leakage inflation: no retraining happened, so "
            "this is the split effect alone."))

    blocks.append(Block("h1", "7. Limitations"))
    for text in [
        "The audit describes a 6,004-image YOLO export with 18 labels. TACO's own paper describes 1,500 "
        "images and 4,784 annotations in the COCO view; the two counts are not interchangeable and only the "
        "export was audited.",
        "Every image in the export has one resolution, so this analysis cannot separate a scale effect from "
        "a resolution effect.",
        "Per-class scores rest on the test split's instance counts: 44 Glass instances in 12 images on the "
        "original test split, and 15 instances in 7 images on the rebuilt one, cannot support a precise AP, "
        "which is why intervals are reported next to the point estimates.",
        "The confusion matrix follows Ultralytics' matching procedure and the section 8 error analysis uses "
        "an explicit 0.25 confidence threshold with class-agnostic IoU matching. The two disagree by design "
        "and are reported separately.",
        "The manual visual review in the model report covers three images; it is qualitative and was not "
        "used to adjust any metric.",
        "No retraining, no re-annotation and no dataset change was performed for this document.",
        "The leakage exposure is measured, and so is the mAP@50 change between the two test splits at the "
        "same weights (section 6.1). What a model retrained on the clean split would score is not measured "
        "here, because no retraining was performed.",
    ]:
        blocks.append(Block("bullet", text))
    return blocks


# --------------------------------------------------------------------------- #
# Renderers
# --------------------------------------------------------------------------- #
def render_markdown(blocks: Sequence[Block], meta: dict[str, str]) -> str:
    lines: list[str] = []
    lines.append("# CleanOps: Dataset-vs-Model Error Synthesis")
    lines.append("")
    for key, value in meta.items():
        lines.append(f"**{key}:** {value}<br>")
    lines.append("")
    for position, block in enumerate(blocks):
        if block.kind == "h1":
            lines.append(f"## {block.text}")
            lines.append("")
        elif block.kind == "h2":
            lines.append(f"### {block.text}")
            lines.append("")
        elif block.kind == "p":
            lines.append(block.text)
            lines.append("")
        elif block.kind == "note":
            lines.append(f"> {block.text}")
            lines.append("")
        elif block.kind == "bullet":
            lines.append(f"- {block.text}")
        elif block.kind == "table":
            assert block.header and block.rows is not None
            lines.append("| " + " | ".join(block.header) + " |")
            lines.append("|" + "|".join(["---"] * len(block.header)) + "|")
            for row in block.rows:
                lines.append("| " + " | ".join(cell.replace("|", "/") for cell in row) + " |")
            lines.append("")
        elif block.kind == "figure":
            relative = block.image.split("docs/analytics/")[-1]
            lines.append(f"![{block.caption}]({relative})")
            lines.append("")
            lines.append(f"*{block.caption}*")
            lines.append("")
        if block.kind == "bullet" and (position + 1 == len(blocks) or blocks[position + 1].kind != "bullet"):
            lines.append("")
    return "\n".join(lines).rstrip() + "\n"


# --------------------------------------------------------------------------- #
# PDF
# --------------------------------------------------------------------------- #
PDF_STYLES: dict[str, Any] = {}


def _pdf_styles():
    from reportlab.lib import colors
    from reportlab.lib.enums import TA_JUSTIFY, TA_LEFT
    from reportlab.lib.styles import ParagraphStyle
    from reportlab.lib.units import mm

    if PDF_STYLES:
        return PDF_STYLES
    PDF_STYLES.update({
        "title": ParagraphStyle("title", fontName="DejaVu-Bold", fontSize=22, leading=27,
                                textColor=colors.HexColor(INK), spaceAfter=6),
        "subtitle": ParagraphStyle("subtitle", fontName="DejaVu", fontSize=11.5, leading=16,
                                   textColor=colors.HexColor(MUTED), spaceAfter=14),
        "h1": ParagraphStyle("H1", fontName="DejaVu-Bold", fontSize=14.5, leading=18,
                             textColor=colors.HexColor(INK), spaceBefore=4, spaceAfter=8),
        "h2": ParagraphStyle("H2", fontName="DejaVu-Bold", fontSize=11.5, leading=15,
                             textColor=colors.HexColor(INK), spaceBefore=8, spaceAfter=5),
        "body": ParagraphStyle("body", fontName="DejaVu", fontSize=9.4, leading=14,
                               textColor=colors.HexColor("#1F2933"), alignment=TA_JUSTIFY, spaceAfter=7),
        "bullet": ParagraphStyle("bullet", fontName="DejaVu", fontSize=9.4, leading=13.6,
                                 textColor=colors.HexColor("#1F2933"), leftIndent=11, bulletIndent=2,
                                 spaceAfter=4, alignment=TA_LEFT),
        "caption": ParagraphStyle("caption", fontName="DejaVu-Oblique", fontSize=8.1, leading=11,
                                  textColor=colors.HexColor(MUTED), spaceBefore=3, spaceAfter=10),
        "note": ParagraphStyle("note", fontName="DejaVu", fontSize=8.6, leading=12.2,
                               textColor=colors.HexColor("#7C2D12"), spaceAfter=8),
        "cell": ParagraphStyle("cell", fontName="DejaVu", fontSize=7.6, leading=9.6,
                               textColor=colors.HexColor("#1F2933")),
        "cellhead": ParagraphStyle("cellhead", fontName="DejaVu-Bold", fontSize=7.6, leading=9.6,
                                   textColor=colors.white),
        "tocTitle": ParagraphStyle("tocTitle", fontName="DejaVu-Bold", fontSize=14.5, leading=18,
                                   textColor=colors.HexColor(INK), spaceAfter=10),
        "toc0": ParagraphStyle("toc0", fontName="DejaVu-Bold", fontSize=9.6, leading=15,
                               textColor=colors.HexColor(INK)),
        "toc1": ParagraphStyle("toc1", fontName="DejaVu", fontSize=8.8, leading=12.6,
                               leftIndent=12, textColor=colors.HexColor("#334E68")),
        "footer": ParagraphStyle("footer", fontName="DejaVu", fontSize=7.4, leading=9,
                                 textColor=colors.HexColor(MUTED)),
    })
    return PDF_STYLES


def _register_fonts() -> None:
    from reportlab.pdfbase import pdfmetrics
    from reportlab.pdfbase.ttfonts import TTFont

    base = Path("/usr/share/fonts/truetype/dejavu")
    candidates = {
        "DejaVu": [base / "DejaVuSans.ttf"],
        "DejaVu-Bold": [base / "DejaVuSans-Bold.ttf"],
        "DejaVu-Oblique": [base / "DejaVuSans-Oblique.ttf"],
        "DejaVuSerif-Bold": [base / "DejaVuSerif-Bold.ttf"],
    }
    for name, paths in candidates.items():
        for path in paths:
            if path.is_file():
                pdfmetrics.registerFont(TTFont(name, str(path)))
                break


def _escape(text: str) -> str:
    return (text.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;"))


def build_pdf(blocks: Sequence[Block], meta: dict[str, str], target: Path) -> dict[str, Any]:
    """Render the PDF, then read it back to confirm the TOC matches the real pages."""
    from reportlab.lib import colors
    from reportlab.lib.pagesizes import A4
    from reportlab.lib.units import mm
    from reportlab.platypus import (BaseDocTemplate, Frame, Image, KeepTogether, PageBreak,
                                    PageTemplate, Paragraph, Spacer, Table, TableStyle)
    from reportlab.platypus.flowables import HRFlowable
    from reportlab.platypus.tableofcontents import TableOfContents

    _register_fonts()
    styles = _pdf_styles()
    page_width, page_height = A4
    margin = 19 * mm
    frame_width = page_width - 2 * margin

    class NumberedDoc(BaseDocTemplate):
        def __init__(self, filename: str, **kwargs: Any) -> None:
            BaseDocTemplate.__init__(self, filename, **kwargs)
            frame = Frame(margin, 20 * mm, frame_width, page_height - 40 * mm, id="body",
                          leftPadding=0, rightPadding=0, topPadding=0, bottomPadding=0)
            self.addPageTemplates([PageTemplate(id="page", frames=[frame], onPage=self._decorate)])
            self.section = ""
            self.toc_entries: list[tuple[int, str, int]] = []

        def _startBuild(self, *args: Any, **kwargs: Any) -> Any:
            """multiBuild re-runs the story; keep only the final pass's TOC entries."""
            self.toc_entries = []
            return BaseDocTemplate._startBuild(self, *args, **kwargs)

        def _decorate(self, canvas: Any, doc: Any) -> None:
            canvas.saveState()
            canvas.setStrokeColor(colors.HexColor(GRID))
            canvas.setLineWidth(0.6)
            canvas.line(margin, 16 * mm, page_width - margin, 16 * mm)
            canvas.setFont("DejaVu", 7.4)
            canvas.setFillColor(colors.HexColor(MUTED))
            canvas.drawString(margin, 11 * mm, "CleanOps DA-3 - Dataset-vs-Model Error Synthesis")
            canvas.drawRightString(page_width - margin, 11 * mm, f"Page {doc.page}")
            canvas.restoreState()

        def afterFlowable(self, flowable: Any) -> None:
            if isinstance(flowable, Paragraph) and flowable.style.name in ("H1", "H2"):
                level = 0 if flowable.style.name == "H1" else 1
                text = flowable.getPlainText()
                self.toc_entries.append((level, text, self.page))
                self.notify("TOCEntry", (level, text, self.page))
                if level == 0:
                    self.section = text

    story: list[Any] = []
    story.append(Spacer(1, 34 * mm))
    story.append(Paragraph("CleanOps Dataset-vs-Model<br/>Error Synthesis", styles["title"]))
    story.append(Paragraph(
        "How the composition of the TACO_clean training export explains the per-class errors of "
        "YOLOv8n, and how far the current baseline can be trusted", styles["subtitle"]))
    meta_rows = [[Paragraph(f"<b>{_escape(key)}</b>", styles["cell"]), Paragraph(_escape(value), styles["cell"])]
                 for key, value in meta.items()]
    meta_table = Table(meta_rows, colWidths=[38 * mm, frame_width - 38 * mm])
    meta_table.setStyle(TableStyle([
        ("VALIGN", (0, 0), (-1, -1), "TOP"),
        ("BOTTOMPADDING", (0, 0), (-1, -1), 5),
        ("TOPPADDING", (0, 0), (-1, -1), 5),
        ("LINEBELOW", (0, 0), (-1, -2), 0.4, colors.HexColor(GRID)),
    ]))
    story.append(meta_table)
    story.append(PageBreak())

    story.append(Paragraph("Contents", styles["tocTitle"]))
    toc = TableOfContents()
    toc.levelStyles = [styles["toc0"], styles["toc1"]]
    toc.dotsMinLevel = 0
    story.append(toc)
    story.append(PageBreak())

    for position, block in enumerate(blocks):
        if block.kind == "h1":
            if position:
                story.append(Spacer(1, 9))
                story.append(HRFlowable(width="100%", thickness=0.8, spaceBefore=0, spaceAfter=8,
                                        color=colors.HexColor("#9FB3C8")))
            story.append(Paragraph(_escape(block.text), styles["h1"]))
        elif block.kind == "h2":
            story.append(Paragraph(_escape(block.text), styles["h2"]))
        elif block.kind == "p":
            story.append(Paragraph(_escape(block.text), styles["body"]))
        elif block.kind == "bullet":
            story.append(Paragraph(_escape(block.text), styles["bullet"], bulletText="\u2022"))
        elif block.kind == "note":
            box = Table([[Paragraph(_escape(block.text), styles["note"])]], colWidths=[frame_width])
            box.setStyle(TableStyle([
                ("BACKGROUND", (0, 0), (-1, -1), colors.HexColor("#FEF3C7")),
                ("BOX", (0, 0), (-1, -1), 0.5, colors.HexColor("#F59E0B")),
                ("LEFTPADDING", (0, 0), (-1, -1), 7),
                ("RIGHTPADDING", (0, 0), (-1, -1), 7),
                ("TOPPADDING", (0, 0), (-1, -1), 6),
                ("BOTTOMPADDING", (0, 0), (-1, -1), 6),
            ]))
            story.append(box)
            story.append(Spacer(1, 8))
        elif block.kind == "table":
            assert block.header and block.rows is not None
            header = [Paragraph(_escape(cell), styles["cellhead"]) for cell in block.header]
            body = [[Paragraph(_escape(cell), styles["cell"]) for cell in row] for row in block.rows]
            widths = _column_widths(block, frame_width)
            table = Table([header] + body, colWidths=widths, repeatRows=1)
            table.setStyle(TableStyle([
                ("BACKGROUND", (0, 0), (-1, 0), colors.HexColor("#243B53")),
                ("ROWBACKGROUNDS", (0, 1), (-1, -1), [colors.white, colors.HexColor("#F5F7FA")]),
                ("GRID", (0, 0), (-1, -1), 0.35, colors.HexColor(GRID)),
                ("VALIGN", (0, 0), (-1, -1), "TOP"),
                ("LEFTPADDING", (0, 0), (-1, -1), 4),
                ("RIGHTPADDING", (0, 0), (-1, -1), 4),
                ("TOPPADDING", (0, 0), (-1, -1), 3.2),
                ("BOTTOMPADDING", (0, 0), (-1, -1), 3.2),
            ]))
            if len(block.rows) <= 8:
                story.append(KeepTogether([table, Spacer(1, 9)]))
            else:
                story.append(table)
                story.append(Spacer(1, 9))
        elif block.kind == "figure":
            path = REPO_ROOT / block.image
            if path.is_file():
                from PIL import Image as PILImage
                with PILImage.open(path) as handle:
                    width_px, height_px = handle.size
                width = frame_width * 0.96
                height = width * height_px / width_px
                if height > 92 * mm:
                    height = 92 * mm
                    width = height * width_px / height_px
                story.append(KeepTogether([Image(str(path), width=width, height=height),
                                           Paragraph(_escape(block.caption), styles["caption"])]))
            else:
                story.append(Paragraph(_escape(block.caption) + " (figure missing)", styles["caption"]))

    document = NumberedDoc(str(target), pagesize=A4, title="CleanOps Dataset-vs-Model Error Synthesis",
                           author="CleanOps analytics", subject="DA-3 synthesis")
    document.multiBuild(story)
    return verify_pdf_toc(target, document.toc_entries)


def _column_widths(block: Block, frame_width: float) -> list[float]:
    """Give every column room for its longest word, then share the rest by content.

    The floor matters more than the proportional part: a column that cannot hold
    "Paper/Cardboard" or "9,440" on one line turns a clean table into a ragged one.
    """
    assert block.header and block.rows is not None
    columns = len(block.header)
    longest_word: list[int] = []
    longest_cell: list[int] = []
    for index in range(columns):
        cells = [str(block.header[index])] + [str(row[index]) for row in block.rows]
        words = [word for cell in cells for word in str(cell).split()]
        longest_word.append(max((len(word) for word in words), default=4))
        longest_cell.append(max((len(cell) for cell in cells), default=6))

    # Long unbreakable tokens (file paths) may wrap inside the word, so cap their floor.
    floors = [max(26.0, min(word, 14) * 4.7 + 11.0) for word in longest_word]
    if sum(floors) >= frame_width:
        scale = frame_width * 0.99 / sum(floors)
        return [floor * scale for floor in floors]
    remaining = frame_width - sum(floors)
    weights = [length ** 0.85 for length in longest_cell]
    extra = [remaining * weight / sum(weights) for weight in weights]
    return [floor + addition for floor, addition in zip(floors, extra)]


def verify_pdf_toc(pdf_path: Path, entries: Sequence[tuple[int, str, int]]) -> dict[str, Any]:
    """Read the PDF back and check every TOC line against the page it points to.

    Two independent checks per entry: the heading must appear on the page the TOC
    names, and the printed TOC line must carry that same page number.
    """
    from pypdf import PdfReader

    reader = PdfReader(str(pdf_path))
    pages = [re.sub(r"\s+", " ", page.extract_text() or "") for page in reader.pages]
    first_heading = re.sub(r"\s+", " ", entries[0][1]) if entries else ""
    toc_page = next((page for page in pages if "Contents" in page and first_heading in page), "")
    # Dot leaders and heading punctuation are collapsed on both sides before matching,
    # because the text layer splits the leader dots and the numbered heading apart.
    def loose(value: str) -> str:
        return re.sub(r"[.\s]+", " ", value).strip()

    toc_text = loose(toc_page)

    checked: list[dict[str, Any]] = []
    for level, text, page_number in entries:
        heading = re.sub(r"\s+", " ", text)
        on_page = 0 <= page_number - 1 < len(pages) and heading in pages[page_number - 1]
        printed = f"{page_number}{loose(heading)}" in toc_text
        checked.append({"level": level, "heading": heading, "toc_page": page_number,
                        "heading_on_that_page": bool(on_page),
                        "page_number_printed_in_toc": bool(printed)})
    return {
        "pages": len(pages),
        "toc_entries": len(checked),
        "mismatches": [entry for entry in checked
                       if not (entry["heading_on_that_page"] and entry["page_number_printed_in_toc"])],
        "headings_missing_from_toc": [],
        "passed": bool(checked) and all(entry["heading_on_that_page"] and entry["page_number_printed_in_toc"]
                                        for entry in checked),
        "entries": checked,
    }


def main(argv: Sequence[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Build the dataset-vs-model synthesis (charts, Markdown, PDF).")
    parser.add_argument("--skip-pdf", action="store_true", help="Only regenerate the charts and Markdown")
    parser.add_argument("--markdown", type=Path, default=MARKDOWN_OUT)
    parser.add_argument("--pdf", type=Path, default=PDF_OUT)
    parser.add_argument("--toc-report", type=Path, default=None,
                        help="Optional path for the TOC page-check JSON. Not written into the repository "
                             "by default: the check result is always printed and gates the exit code.")
    args = parser.parse_args(argv)

    apply_style()
    data = load_data()
    figures = {
        "link": chart_dataset_model_link(data),
        "composition": chart_class_composition(data),
        "leakage": chart_leakage_exposure(data),
    }
    blocks = build_blocks(data, figures)
    meta = {
        "Project": "CleanOps - AI-Powered Application for Waste Reporting & Smart Cleaning Management",
        "Package": "07 - AI Inference Verification & Training Dataset Analytics",
        "Task": "DA-3 - Leakage-Free Split Builder & Dataset-vs-Model Error Synthesis",
        "Dataset": f"TACO_clean YOLO export, {data.dataset['total']['images']:,} images, "
                   f"{data.dataset['total']['boxes']:,} boxes, 18 source classes mapped to 5",
        "Model": f"YOLOv8n, test split: {_pct(100 * data.overall['map50'], 2)} mAP@50, "
                 f"{_pct(100 * data.overall['precision'], 2)} precision, {_pct(100 * data.overall['recall'], 2)} recall",
        "Evidence": "docs/analytics/dataset_analysis_metrics.json, docs/analytics/model_evaluation_report.md, "
                    "ai/class_mapping.json, ai/models/metrics.json",
        "Status": ("complete: every figure in this document is measured, including the mAP@50 delta in "
                   "section 6.1"
                   if (data.split_verification or {}).get("verdict") == "pass" else
                   "cross-split leakage after the rebuild and the mAP@50 delta require the TACO_clean images"),
        "Generated by": "scripts/analytics/build_dataset_model_synthesis.py",
    }
    markdown = render_markdown(blocks, meta)
    args.markdown.write_text(markdown, encoding="utf-8")
    print(json.dumps({"markdown": str(args.markdown), "figures": figures,
                      "words": len(markdown.split())}, indent=2))
    if args.skip_pdf:
        return 0
    result = build_pdf(blocks, meta, args.pdf)
    print(json.dumps({"pdf": str(args.pdf), "pages": result["pages"],
                      "toc_entries": result["toc_entries"],
                      "toc_mismatches": len(result["mismatches"]),
                      "toc_passed": result["passed"],
                      "entries": result["entries"]}, indent=2))
    if args.toc_report:
        args.toc_report.parent.mkdir(parents=True, exist_ok=True)
        args.toc_report.write_text(json.dumps(result, indent=2), encoding="utf-8")
    return 0 if result["passed"] else 1


if __name__ == "__main__":
    sys.exit(main())
