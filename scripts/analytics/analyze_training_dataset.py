#!/usr/bin/env python3
"""Reproducible CleanOps TACO_clean audit and report-figure generator.

Example:
  python scripts/analytics/analyze_training_dataset.py \
    --dataset-root C:/path/to/TACO_clean \
    --annotations-json TACO/data/annotations.json

The analysis reads the original 18-class YOLO labels and applies the exact
18-to-5 class IDs stored in ai/class_mapping.json. It never edits the dataset.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import math
import statistics
from collections import Counter, defaultdict
from pathlib import Path
from typing import Any

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
import numpy as np
import yaml
from PIL import Image, ImageDraw, ImageFont, ImageOps

try:
    import cv2
except ImportError:  # pragma: no cover - fallback is used without OpenCV
    cv2 = None


ROOT = Path(__file__).resolve().parents[2]
ANALYTICS = ROOT / "docs" / "analytics"
FIGURES = ANALYTICS / "figures"
SPLITS = ("train", "valid", "test")
IMAGE_EXTENSIONS = {".jpg", ".jpeg", ".png", ".webp", ".bmp"}
COLORS = {
    "Plastic": "#147D78",
    "Paper/Cardboard": "#E3A43B",
    "Glass": "#5376B5",
    "Metal": "#7866A8",
    "Organic/Trash": "#D26555",
}
HAZARD = {"Plastic": 0.4, "Paper/Cardboard": 0.2, "Glass": 0.8,
          "Metal": 0.5, "Organic/Trash": 0.6}


def load_font(size: int, bold: bool = False) -> ImageFont.FreeTypeFont | ImageFont.ImageFont:
    candidates = [
        Path("C:/Windows/Fonts/arialbd.ttf" if bold else "C:/Windows/Fonts/arial.ttf"),
        Path("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf" if bold
             else "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"),
    ]
    for candidate in candidates:
        if candidate.exists():
            return ImageFont.truetype(str(candidate), size)
    return ImageFont.load_default()


def normalized_names(yaml_names: Any) -> list[str]:
    if isinstance(yaml_names, list):
        return [str(name) for name in yaml_names]
    if isinstance(yaml_names, dict):
        return [str(yaml_names[key]) for key in sorted(yaml_names, key=lambda x: int(x))]
    raise ValueError("Dataset data.yaml must contain a list or integer-keyed names mapping")


def d_hash(image: Image.Image) -> int:
    """Eight-way rotation/mirror canonical 64-bit difference hash."""
    gray = ImageOps.exif_transpose(image).convert("L")
    values: list[int] = []
    for mirrored in (False, True):
        base = ImageOps.mirror(gray) if mirrored else gray
        for angle in (0, 90, 180, 270):
            view = base.rotate(angle, expand=True) if angle else base
            pixels = np.asarray(view.resize((9, 8), Image.Resampling.LANCZOS))
            bits = pixels[:, 1:] > pixels[:, :-1]
            value = 0
            for bit in bits.ravel():
                value = (value << 1) | int(bit)
            values.append(value)
    return min(values)


def p_hash(image: Image.Image) -> int:
    """64-bit DCT perceptual hash of the EXIF-oriented image."""
    pixels = np.asarray(
        ImageOps.exif_transpose(image).convert("L").resize((32, 32), Image.Resampling.LANCZOS),
        dtype=np.float32,
    )
    if cv2 is not None:
        dct = cv2.dct(pixels)
    else:
        n = 32
        x = np.arange(n, dtype=np.float32)
        k = x[:, None]
        basis = np.cos((np.pi / n) * (x + 0.5) * k).astype(np.float32)
        basis[0, :] *= math.sqrt(1 / n)
        basis[1:, :] *= math.sqrt(2 / n)
        dct = basis @ pixels @ basis.T
    low = dct[:8, :8]
    bits = low > np.median(low)
    value = 0
    for bit in bits.ravel():
        value = (value << 1) | int(bit)
    return value


def hamming_pairs(left: list[dict[str, Any]], right: list[dict[str, Any]],
                  key: str, threshold: int = 4) -> dict[str, Any]:
    """Compare all cross-split hashes in bounded memory and count close pairs."""
    if not left or not right:
        return {"pairs_within_threshold": 0, "minimum_distance": None,
                "examples": []}
    a = np.asarray([item[key] for item in left], dtype=np.uint64)
    b = np.asarray([item[key] for item in right], dtype=np.uint64)
    popcount = np.asarray([int(i).bit_count() for i in range(256)], dtype=np.uint8)
    best = 64
    hits = 0
    examples: list[dict[str, Any]] = []
    distance_histogram = np.zeros(threshold + 1, dtype=np.int64)
    left_candidate: set[str] = set()
    right_candidate: set[str] = set()
    left_exact: set[str] = set()
    right_exact: set[str] = set()
    batch_size = 96
    for start in range(0, len(a), batch_size):
        chunk = a[start:start + batch_size]
        xor = np.bitwise_xor(chunk[:, None], b[None, :])
        byte_values = xor.view(np.uint8).reshape(xor.shape + (8,))
        distances = popcount[byte_values].sum(axis=2)
        best = min(best, int(distances.min()))
        distance_histogram += np.bincount(
            distances[distances <= threshold].astype(np.int64), minlength=threshold + 1
        )[:threshold + 1]
        rows, cols = np.where(distances <= threshold)
        hits += len(rows)
        left_candidate.update(left[start + int(row)]["name"] for row in rows)
        right_candidate.update(right[int(col)]["name"] for col in cols)
        zero_rows, zero_cols = np.where(distances == 0)
        left_exact.update(left[start + int(row)]["name"] for row in zero_rows)
        right_exact.update(right[int(col)]["name"] for col in zero_cols)
        for row, col in zip(rows[:max(0, 100 - len(examples))], cols[:max(0, 100 - len(examples))]):
            examples.append({
                "left": left[start + int(row)]["name"],
                "right": right[int(col)]["name"],
                "distance": int(distances[row, col]),
            })
    return {"pairs_within_threshold": int(hits), "minimum_distance": best,
            "threshold_bits": threshold,
            "distance_histogram": {str(i): int(value) for i, value in enumerate(distance_histogram)},
            "unique_left_images_with_candidate": len(left_candidate),
            "unique_right_images_with_candidate": len(right_candidate),
            "unique_left_images_with_exact_hash": len(left_exact),
            "unique_right_images_with_exact_hash": len(right_exact),
            "examples_capped_at_100": examples}


def sha_leakage(records: dict[str, list[dict[str, Any]]]) -> dict[str, Any]:
    by_digest: dict[str, list[dict[str, str]]] = defaultdict(list)
    for split, rows in records.items():
        for row in rows:
            by_digest[row["sha256"]].append({"split": split, "name": row["name"]})
    groups = [items for items in by_digest.values() if len({x["split"] for x in items}) > 1]
    return {"cross_split_exact_sha256_groups": len(groups),
            "cross_split_exact_sha256_images": sum(len(group) for group in groups),
            "examples": groups[:20]}


def source_stem_leakage(records: dict[str, list[dict[str, Any]]]) -> dict[str, Any]:
    """Measure overlap of the export's source-name prefix before '.rf.'."""
    groups: dict[str, dict[str, list[str]]] = defaultdict(lambda: defaultdict(list))
    for split, rows in records.items():
        for row in rows:
            groups[row["source_stem"]][split].append(row["name"])
    overlapping = {key: split_files for key, split_files in groups.items() if len(split_files) > 1}
    pair_counts = {}
    for left, right in (("train", "valid"), ("train", "test"), ("valid", "test")):
        pair_counts[f"{left}-{right}"] = sum(left in files and right in files for files in overlapping.values())
    per_split_images = {split: sum(len(files.get(split, [])) for files in overlapping.values())
                        for split in records}
    membership = Counter("+".join(split for split in SPLITS if split in files)
                         for files in overlapping.values())
    return {"grouping_definition": "filename prefix before .rf.; case preserved",
            "unique_source_stems": len(groups), "cross_split_groups": len(overlapping),
            "cross_split_images": sum(sum(len(files) for files in group.values())
                                       for group in overlapping.values()),
            "cross_split_image_percentage": pct(sum(per_split_images.values()),
                                                sum(len(rows) for rows in records.values())),
            "cross_split_images_by_split": per_split_images,
            "overlapping_source_groups_by_split_pair": pair_counts,
            "overlapping_group_membership_patterns": dict(membership),
            "examples": [{"source_stem": key, "images_by_split": {split: len(files) for split, files in value.items()}}
                         for key, value in list(overlapping.items())[:20]]}


def union_box_area(boxes: list[tuple[float, float, float, float]]) -> float:
    """Exact normalized union area of axis-aligned boxes, counting overlap once."""
    if not boxes:
        return 0.0
    xs = sorted({x for box in boxes for x in (box[0], box[2])})
    total = 0.0
    for x0, x1 in zip(xs, xs[1:]):
        if x1 <= x0:
            continue
        ys = sorted((y0, y1) for bx0, y0, bx1, y1 in boxes if bx0 < x1 and bx1 > x0)
        covered = 0.0
        if ys:
            low, high = ys[0]
            for y0, y1 in ys[1:]:
                if y0 > high:
                    covered += high - low
                    low, high = y0, y1
                else:
                    high = max(high, y1)
            covered += high - low
        total += (x1 - x0) * covered
    return min(max(total, 0.0), 1.0)


def notebook_rule(name: str) -> tuple[str, str]:
    lower = name.lower()
    if any(word in lower for word in ("plastic", "polypropylene", "styrofoam", "foam", "polystyrene", "six pack rings")):
        return "Plastic", "Training notebook material keyword"
    if any(word in lower for word in ("paper", "carton", "cardboard", "magazine", "tissue", "pizza box", "egg carton")):
        return "Paper/Cardboard", "Training notebook material keyword"
    if "glass" in lower:
        return "Glass", "Training notebook material keyword"
    if any(word in lower for word in ("metal", "aluminium", "aluminum", "can", "aerosol", "battery", "pop tab")):
        return "Metal", "Training notebook material keyword"
    return "Organic/Trash", "Training notebook fallback"


def fine_taxonomy_crosswalk(annotations_path: Path, class_map: dict[str, Any]) -> list[dict[str, Any]]:
    if not annotations_path.exists():
        return []
    data = json.loads(annotations_path.read_text(encoding="utf-8"))
    parent_mapping = class_map["taco_class_to_cleanops"]
    result = []
    for category in sorted(data["categories"], key=lambda item: int(item["id"])):
        name = category["name"]
        parent = category.get("supercategory", "")
        if parent in parent_mapping:
            parent_rule = parent_mapping[parent]
            cleanops = parent_rule["cleanops_class"]
            short_rule = "majority override" if "majority" in parent_rule["rule"] else "keyword rule"
            basis = f"{parent}: {short_rule}"
        elif name in parent_mapping:
            exact_rule = parent_mapping[name]
            cleanops = exact_rule["cleanops_class"]
            short_rule = "majority override" if "majority" in exact_rule["rule"] else "keyword rule"
            basis = f"{name}: {short_rule}"
        else:
            cleanops, notebook_basis = notebook_rule(name)
            short_rule = "material keyword" if "keyword" in notebook_basis else "Organic/Trash fallback"
            basis = f"{parent}: {short_rule}"
        result.append({"taco_id": int(category["id"]), "category": name,
                       "supercategory": parent, "cleanops_class": cleanops,
                       "mapping_basis": basis})
    return result


def image_paths(split_root: Path) -> list[Path]:
    image_dir = split_root / "images"
    return sorted(path for path in image_dir.iterdir()
                  if path.is_file() and path.suffix.lower() in IMAGE_EXTENSIONS)


def analyze(args: argparse.Namespace) -> dict[str, Any]:
    dataset_root = args.dataset_root.resolve()
    dataset_yaml = yaml.safe_load((dataset_root / "data.yaml").read_text(encoding="utf-8"))
    old_names = normalized_names(dataset_yaml["names"])
    class_map = json.loads((ROOT / "ai" / "class_mapping.json").read_text(encoding="utf-8"))
    cleanops_names = [class_map["cleanops_classes"][str(i)]
                      for i in range(len(class_map["cleanops_classes"]))]
    old_to_new = {int(k): int(v) for k, v in class_map["taco_class_id_to_cleanops_id"].items()}
    if len(old_to_new) != len(old_names):
        raise ValueError(f"18-class map has {len(old_to_new)} entries, dataset has {len(old_names)} names")

    per_split: dict[str, list[dict[str, Any]]] = {split: [] for split in SPLITS}
    split_class_boxes = {split: Counter() for split in SPLITS}
    split_class_images = {split: Counter() for split in SPLITS}
    image_rows: list[dict[str, Any]] = []
    box_rows: list[dict[str, Any]] = []
    issues = Counter()
    resolutions: Counter[str] = Counter()

    for split in SPLITS:
        paths = image_paths(dataset_root / split)
        label_dir = dataset_root / split / "labels"
        for path in paths:
            label_path = label_dir / f"{path.stem}.txt"
            if not label_path.exists():
                issues["missing_label_files"] += 1
                label_text = ""
            else:
                label_text = label_path.read_text(encoding="utf-8", errors="replace")
            boxes: list[dict[str, Any]] = []
            union_boxes = []
            with Image.open(path) as original:
                image = ImageOps.exif_transpose(original).convert("RGB")
                width, height = image.size
                resolutions[f"{width}x{height}"] += 1
            source_stem = path.name.split(".rf.")[0] if ".rf." in path.name else path.stem
            item = {"name": path.name, "source_stem": source_stem, "path": str(path), "sha256": hashlib.sha256(path.read_bytes()).hexdigest(),
                        "dhash": d_hash(image), "phash": p_hash(image)}
            if not label_text.strip():
                issues["empty_label_files"] += 1
            for line_number, line in enumerate(label_text.splitlines(), start=1):
                parts = line.split()
                if not parts:
                    continue
                if len(parts) != 5:
                    issues["malformed_label_rows"] += 1
                    continue
                try:
                    source_id = int(parts[0])
                    cx, cy, bw, bh = map(float, parts[1:])
                except ValueError:
                    issues["malformed_label_rows"] += 1
                    continue
                if source_id not in old_to_new:
                    issues["class_ids_out_of_range"] += 1
                    continue
                if not all(math.isfinite(v) for v in (cx, cy, bw, bh)) or bw <= 0 or bh <= 0:
                    issues["invalid_box_geometry"] += 1
                    continue
                if min(cx, cy, bw, bh) < 0 or max(cx, cy, bw, bh) > 1:
                    issues["coordinates_out_of_normalized_range"] += 1
                clean_id = old_to_new[source_id]
                clean_class = cleanops_names[clean_id]
                x0, y0 = max(0.0, cx - bw / 2), max(0.0, cy - bh / 2)
                x1, y1 = min(1.0, cx + bw / 2), min(1.0, cy + bh / 2)
                if x1 <= x0 or y1 <= y0:
                    issues["invalid_box_geometry"] += 1
                    continue
                box = {"source_id": source_id, "source_name": old_names[source_id],
                       "clean_id": clean_id, "clean_class": clean_class,
                       "cx": cx, "cy": cy, "w": bw, "h": bh,
                       "width_px": bw * width, "height_px": bh * height,
                       "area": bw * bh, "aspect": bw / bh,
                       "xyxy": (x0, y0, x1, y1), "line": line_number}
                boxes.append(box)
                union_boxes.append(box["xyxy"])
                split_class_boxes[split][clean_class] += 1
                box_rows.append({"split": split, **box})
            for clean_class in {box["clean_class"] for box in boxes}:
                split_class_images[split][clean_class] += 1
            item.update({"split": split, "width": width, "height": height,
                         "boxes": boxes, "box_count": len(boxes)})
            item["severity"] = severity_for(boxes, union_boxes)
            per_split[split].append(item)
            image_rows.append(item)
        known_stems = {path.stem for path in paths}
        issues["orphan_label_files"] += sum(
            1 for label_path in label_dir.glob("*.txt") if label_path.stem not in known_stems
        )

    image_counts = {split: len(per_split[split]) for split in SPLITS}
    box_counts = {split: sum(split_class_boxes[split].values()) for split in SPLITS}
    all_class_counts = Counter()
    for split in SPLITS:
        all_class_counts.update(split_class_boxes[split])
    total_boxes = sum(all_class_counts.values())

    # Compare every cross-split image pair using two independent perceptual hashes.
    pair_hash_results = {}
    for a, b in (("train", "valid"), ("train", "test"), ("valid", "test")):
        pair_hash_results[f"{a}-{b}"] = {
            "dhash": hamming_pairs(per_split[a], per_split[b], "dhash", threshold=args.hash_threshold),
            "phash": hamming_pairs(per_split[a], per_split[b], "phash", threshold=args.hash_threshold),
        }
    taxonomy = fine_taxonomy_crosswalk(args.annotations_json.resolve(), class_map)

    metrics: dict[str, Any] = {
        "project": "CleanOps",
        "dataset": "TACO_clean",
        "dataset_root_argument": "TACO_clean (provided through --dataset-root)",
        "source_taxonomy_file": "TACO/data/annotations.json",
        "split_counts": {split: {"images": image_counts[split], "boxes": box_counts[split],
                                  "images_with_boxes": sum(row["box_count"] > 0 for row in per_split[split]),
                                  "images_without_boxes": sum(row["box_count"] == 0 for row in per_split[split]),
                                  "classes": {name: {"boxes": int(split_class_boxes[split][name]),
                                                     "percentage_of_split_boxes": pct(split_class_boxes[split][name], box_counts[split]),
                                                     "images_with_class": int(split_class_images[split][name])}
                                                     for name in cleanops_names}}
                         for split in SPLITS},
        "overall_class_counts": {name: {"boxes": int(all_class_counts[name]),
                                         "percentage": pct(all_class_counts[name], total_boxes)}
                                 for name in cleanops_names},
        "total": {"images": sum(image_counts.values()), "boxes": total_boxes,
                  "classes": len(cleanops_names), "mapped_source_classes": len(old_names)},
        "data_quality": {key: int(issues[key]) for key in (
            "missing_label_files", "orphan_label_files", "empty_label_files",
            "malformed_label_rows", "class_ids_out_of_range", "invalid_box_geometry",
            "coordinates_out_of_normalized_range")},
        "duplicate_audit": {"sha256": sha_leakage(per_split),
                            "source_filename_stems": source_stem_leakage(per_split),
                            "perceptual_pair_threshold_bits": args.hash_threshold,
                            "cross_split_pairs": pair_hash_results},
        "geometry": geometry_summary(box_rows),
        "objects_per_image": object_summary(image_rows),
        "resolution": {"unique_resolutions": len(resolutions),
                       "top_resolutions": [{"resolution": k, "images": v} for k, v in resolutions.most_common(12)],
                       "width": scalar_summary([row["width"] for row in image_rows]),
                       "height": scalar_summary([row["height"] for row in image_rows])},
        "severity_projection": severity_summary(image_rows),
        "scale_thresholds": {"small_max_fraction": 0.01, "medium_max_fraction": 0.10,
                              "large_min_fraction_exclusive": 0.10},
        "fine_taxonomy_60_to_5": taxonomy,
        "source_18_class_order": old_names,
        "cleanops_class_order": cleanops_names,
        "method": {"dhash": "64-bit difference hash; minimum across 8 rotations/reflections",
                   "phash": "64-bit DCT perceptual hash on EXIF-oriented 32x32 grayscale image",
                   "union_area": "Exact union of clipped normalized YOLO boxes; overlaps counted once",
                   "severity_formula": "min(10, 5*union_coverage + 3*max_hazard_weight + 0.4*min(objects,5))",
                   "severity_thresholds": {"LOW": "<2.5", "MEDIUM": "2.5-<5.0", "HIGH": "5.0-<7.5", "CRITICAL": ">=7.5"}},
    }

    FIGURES.mkdir(parents=True, exist_ok=True)
    make_split_chart(metrics)
    make_geometry_chart(box_rows)
    make_objects_chart(image_rows)
    make_annotated_grid(image_rows, cleanops_names)
    duplicate_figure = make_duplicate_review_figure(per_split, pair_hash_results)
    metrics["duplicate_audit"]["visual_review_figure"] = duplicate_figure
    output_json = ANALYTICS / "dataset_analysis_metrics.json"
    output_json.write_text(
        json.dumps(metrics, indent=2, ensure_ascii=False,
                   default=lambda value: value.item() if isinstance(value, np.generic) else str(value)),
        encoding="utf-8",
    )
    return metrics


def pct(value: int | float, total: int | float) -> float:
    return round((100.0 * value / total) if total else 0.0, 3)


def severity_for(boxes: list[dict[str, Any]], union_boxes: list[tuple[float, float, float, float]]) -> dict[str, Any]:
    if not boxes:
        return {"score": 0.0, "level": "LOW", "coverage": 0.0, "worst_hazard_class": None}
    coverage = union_box_area(union_boxes)
    worst_class = max((box["clean_class"] for box in boxes), key=lambda name: HAZARD[name])
    score = round(min(10.0, coverage * 5.0 + HAZARD[worst_class] * 3.0 + min(len(boxes), 5) * 0.4), 2)
    level = "CRITICAL" if score >= 7.5 else "HIGH" if score >= 5 else "MEDIUM" if score >= 2.5 else "LOW"
    return {"score": score, "level": level, "coverage": round(coverage, 6),
            "worst_hazard_class": worst_class}


def scalar_summary(values: list[float]) -> dict[str, float]:
    if not values:
        return {"min": 0, "median": 0, "mean": 0, "max": 0}
    return {"min": round(float(min(values)), 3), "median": round(float(statistics.median(values)), 3),
            "mean": round(float(statistics.mean(values)), 3), "max": round(float(max(values)), 3)}


def geometry_summary(box_rows: list[dict[str, Any]]) -> dict[str, Any]:
    areas = [row["area"] for row in box_rows]
    aspects = [row["aspect"] for row in box_rows]
    result = {"boxes": len(box_rows), "width_fraction": scalar_summary([row["w"] for row in box_rows]),
              "height_fraction": scalar_summary([row["h"] for row in box_rows]),
              "width_pixels": scalar_summary([row["width_px"] for row in box_rows]),
              "height_pixels": scalar_summary([row["height_px"] for row in box_rows]),
              "area_fraction": scalar_summary(areas),
              "area_percent": scalar_summary([x * 100 for x in areas]),
              "aspect_ratio": scalar_summary(aspects), "scale_by_class": {}}
    for name in COLORS:
        group = [row for row in box_rows if row["clean_class"] == name]
        group_areas = [row["area"] for row in group]
        result["scale_by_class"][name] = {
            "boxes": len(group),
            "small_le_1pct": sum(x <= 0.01 for x in group_areas),
            "medium_gt_1_to_10pct": sum(0.01 < x <= 0.10 for x in group_areas),
            "large_gt_10pct": sum(x > 0.10 for x in group_areas),
            "median_area_percent": round(statistics.median(group_areas) * 100, 3) if group else 0,
        }
    source_counts = Counter(row["source_name"] for row in box_rows)
    focus = ["Cigarette", "Bottle cap", "Pop tab", "Styrofoam piece", "Unlabeled litter"]
    result["small_object_source_classes"] = {}
    for source_name in focus:
        group = [row["area"] for row in box_rows if row["source_name"] == source_name]
        result["small_object_source_classes"][source_name] = {
            "boxes": int(source_counts[source_name]),
            "small_le_1pct": sum(x <= 0.01 for x in group),
            "small_percent": pct(sum(x <= 0.01 for x in group), len(group)),
            "median_area_percent": round(statistics.median(group) * 100, 3) if group else None,
        }
    return result


def object_summary(image_rows: list[dict[str, Any]]) -> dict[str, Any]:
    counts = [row["box_count"] for row in image_rows]
    ordered = sorted(counts)
    q1, q3 = np.percentile(np.asarray(ordered, dtype=float), [25, 75]) if ordered else (0, 0)
    upper = q3 + 1.5 * (q3 - q1)
    return {**scalar_summary(counts), "total_objects": int(sum(counts)),
            "images_with_zero_objects": sum(value == 0 for value in counts),
            "outlier_rule": "Tukey upper fence: Q3 + 1.5*IQR",
            "outlier_fence": round(float(upper), 3),
            "outlier_images": int(sum(value > upper for value in counts)),
            "q1": round(float(q1), 3), "q3": round(float(q3), 3)}


def severity_summary(image_rows: list[dict[str, Any]]) -> dict[str, Any]:
    counts = Counter(row["severity"]["level"] for row in image_rows)
    scores = [row["severity"]["score"] for row in image_rows]
    return {"images": len(image_rows), "levels": {level: {"images": counts[level],
             "percentage": pct(counts[level], len(image_rows))}
             for level in ("LOW", "MEDIUM", "HIGH", "CRITICAL")},
            "score": scalar_summary(scores),
            "note": "Ground-truth box projection using repository rules; not model-predicted severity or severity labels."}


def apply_plot_style() -> None:
    plt.rcParams.update({"font.family": "DejaVu Sans", "font.size": 9,
                         "axes.titleweight": "bold", "axes.titlesize": 13,
                         "axes.labelcolor": "#344054", "text.color": "#1D2939",
                         "axes.spines.top": False, "axes.spines.right": False,
                         "figure.facecolor": "white", "axes.facecolor": "white",
                         "savefig.facecolor": "white", "savefig.dpi": 240})


def make_split_chart(metrics: dict[str, Any]) -> None:
    apply_plot_style()
    classes = metrics["cleanops_class_order"]
    splits = ("train", "valid", "test")
    x = np.arange(len(classes))
    width = 0.24
    fig, ax = plt.subplots(figsize=(10.5, 5.4), constrained_layout=True)
    for i, split in enumerate(splits):
        counts = [metrics["split_counts"][split]["classes"][name]["boxes"] for name in classes]
        values = [metrics["split_counts"][split]["classes"][name]["percentage_of_split_boxes"] for name in classes]
        bars = ax.bar(x + (i - 1) * width, values, width,
                      color=("#2E8B83", "#E0A545", "#6C7FB3")[i], label=f"{split.title()} (n={sum(counts):,} boxes)")
        ax.bar_label(bars, labels=[f"{v:.1f}%" for v in values], padding=3, fontsize=8)
    ax.set_ylabel("Share of bounding boxes within split (%)")
    ax.set_xticks(x, classes, rotation=13, ha="right")
    ax.set_ylim(0, max(52, ax.get_ylim()[1] * 1.18))
    ax.set_title("CleanOps class balance by data split")
    ax.grid(axis="y", color="#E6EAF0", linewidth=0.8)
    ax.set_axisbelow(True)
    ax.legend(frameon=False, ncol=3, loc="upper center", bbox_to_anchor=(0.5, 1.13))
    fig.savefig(FIGURES / "split_class_distribution.png", bbox_inches="tight")
    plt.close(fig)


def make_geometry_chart(box_rows: list[dict[str, Any]]) -> None:
    apply_plot_style()
    fig, axes = plt.subplots(1, 2, figsize=(11, 4.8), constrained_layout=True)
    bins_area = np.logspace(-4, 0, 46)
    bins_aspect = np.logspace(-2, 2, 46)
    for name, color in COLORS.items():
        group = [row for row in box_rows if row["clean_class"] == name]
        if not group:
            continue
        axes[0].hist([row["area"] for row in group], bins=bins_area, alpha=0.56,
                     color=color, label=name, histtype="stepfilled")
        axes[1].hist([row["aspect"] for row in group], bins=bins_aspect, alpha=0.48,
                     color=color, label=name, histtype="stepfilled")
    axes[0].set_xscale("log")
    axes[0].set_xlabel("Normalized box area (fraction of image, log scale)")
    axes[0].set_ylabel("Bounding boxes")
    axes[0].set_title("Object area distribution")
    axes[1].set_xscale("log")
    axes[1].set_xlabel("Width / height (log scale)")
    axes[1].set_ylabel("Bounding boxes")
    axes[1].set_title("Bounding-box aspect ratios")
    for ax in axes:
        ax.grid(axis="y", color="#E6EAF0", linewidth=0.8)
        ax.set_axisbelow(True)
    axes[1].legend(frameon=False, fontsize=8, loc="upper right")
    fig.suptitle("Bounding-box geometry by CleanOps class", fontsize=15, fontweight="bold")
    fig.savefig(FIGURES / "bbox_area_and_aspect_distribution.png", bbox_inches="tight")
    plt.close(fig)


def make_objects_chart(image_rows: list[dict[str, Any]]) -> None:
    apply_plot_style()
    counts = [row["box_count"] for row in image_rows]
    fig, ax = plt.subplots(figsize=(9.5, 4.8), constrained_layout=True)
    bins = np.arange(0, max(counts + [1]) + 2) - 0.5
    ax.hist(counts, bins=bins, color="#287F78", edgecolor="white", linewidth=0.8)
    median = statistics.median(counts) if counts else 0
    mean = statistics.mean(counts) if counts else 0
    ax.axvline(median, color="#E1A33D", linewidth=2, linestyle="--", label=f"Median = {median:g}")
    ax.axvline(mean, color="#CB6456", linewidth=2, linestyle=":", label=f"Mean = {mean:.2f}")
    ax.set_xlabel("Ground-truth objects per image")
    ax.set_ylabel("Images")
    ax.set_title("Objects per image across all three splits")
    ax.set_xlim(-0.5, min(max(counts + [1]) + 0.5, max(15, np.percentile(counts, 99.5) + 1)))
    ax.text(0.99, 0.91, "X-axis capped at 99.5th percentile; full maximum is in the report.",
            transform=ax.transAxes, ha="right", va="top", fontsize=8, color="#586A78")
    ax.grid(axis="y", color="#E6EAF0", linewidth=0.8)
    ax.set_axisbelow(True)
    ax.legend(frameon=False)
    fig.savefig(FIGURES / "objects_per_image_histogram.png", bbox_inches="tight")
    plt.close(fig)


def make_annotated_grid(image_rows: list[dict[str, Any]], cleanops_names: list[str]) -> None:
    candidates: dict[str, list[tuple[float, dict[str, Any], dict[str, Any]]]] = defaultdict(list)
    for image_row in image_rows:
        for box in image_row["boxes"]:
            area = box["area"]
            if 0.00015 <= area <= 0.45:
                candidates[box["clean_class"]].append((area, image_row, box))
    selected = []
    used = set()
    for name in cleanops_names:
        ranked = sorted(candidates[name], key=lambda x: x[0], reverse=True)
        choice = next((item for item in ranked if item[1]["path"] not in used), ranked[0] if ranked else None)
        if choice is None:
            raise ValueError(f"No example box found for class {name}")
        used.add(choice[1]["path"])
        selected.append((name, choice[1], choice[2]))

    cell_w, cell_h = 560, 420
    canvas = Image.new("RGB", (cell_w * 2, cell_h * 3 + 64), "#F5F7FA")
    draw = ImageDraw.Draw(canvas)
    title_font, label_font = load_font(28, True), load_font(20, True)
    small_font = load_font(15, False)
    draw.text((32, 18), "Ground-truth examples across the five CleanOps classes", fill="#14212B", font=title_font)
    for index, (name, row, target_box) in enumerate(selected):
        col, line = index % 2, index // 2
        x0, y0 = col * cell_w, 64 + line * cell_h
        with Image.open(row["path"]) as image:
            image = ImageOps.exif_transpose(image).convert("RGB")
            image.thumbnail((cell_w - 28, cell_h - 74), Image.Resampling.LANCZOS)
            background = Image.new("RGB", (cell_w, cell_h - 48), "white")
            px = (cell_w - image.width) // 2
            py = 36 + max(0, (cell_h - 84 - image.height) // 2)
            background.paste(image, (px, py))
            draw.rectangle([x0 + 8, y0 + 8, x0 + cell_w - 8, y0 + cell_h - 8],
                           outline="#D0D7E2", width=2)
            canvas.paste(background, (x0 + 1, y0 + 1))
            sx, sy = image.width / row["width"], image.height / row["height"]
            box = target_box
            bx0 = x0 + px + (box["cx"] - box["w"] / 2) * row["width"] * sx
            by0 = y0 + py + (box["cy"] - box["h"] / 2) * row["height"] * sy
            bx1 = x0 + px + (box["cx"] + box["w"] / 2) * row["width"] * sx
            by1 = y0 + py + (box["cy"] + box["h"] / 2) * row["height"] * sy
            draw.rectangle((bx0, by0, bx1, by1), outline=COLORS[box["clean_class"]], width=5)
            draw.rounded_rectangle((x0 + 16, y0 + 14, x0 + 212, y0 + 46), radius=8,
                                   fill=COLORS[name])
            draw.text((x0 + 25, y0 + 17), name, font=label_font, fill="white")
            draw.text((x0 + 18, y0 + cell_h - 38),
                      f"{row['split']} split | {row['width']}x{row['height']} | source: {target_box['source_name']}",
                      font=small_font, fill="#475467")
    canvas.save(FIGURES / "sample_annotated_grid.png", quality=95)


def make_duplicate_review_figure(per_split: dict[str, list[dict[str, Any]]],
                                 pair_hash_results: dict[str, Any]) -> str | None:
    """Save three visually comparable exact-pHash candidate pairs per split pair."""
    records = {(row["split"], row["name"]): row["path"]
               for split_rows in per_split.values() for row in split_rows}
    chosen: list[tuple[str, dict[str, Any]]] = []
    for pair, methods in pair_hash_results.items():
        candidates = [item for item in methods["phash"]["examples_capped_at_100"]
                      if item["distance"] == 0]
        candidates.sort(key=lambda item: (item["left"], item["right"]))
        seen_ids: set[str] = set()
        unique = []
        for item in candidates:
            source_id = item["left"].split(".rf.")[0]
            if source_id in seen_ids:
                continue
            seen_ids.add(source_id)
            unique.append(item)
            if len(unique) == 1:
                break
        for item in unique:
            chosen.append((pair, item))
    if not chosen:
        return None
    font = load_font(14, False)
    label_font = load_font(17, True)
    thumb_w, thumb_h = 500, 290
    row_h = 350
    canvas = Image.new("RGB", (thumb_w * 2 + 70, row_h * len(chosen) + 70), "#F3F6F9")
    draw = ImageDraw.Draw(canvas)
    title_font = load_font(26, True)
    draw.text((28, 18), "Cross-split pHash matches: visually similar image pairs", font=title_font, fill="#17324D")
    split_lookup = {"train-valid": ("train", "valid"), "train-test": ("train", "test"),
                    "valid-test": ("valid", "test")}
    for index, (pair, item) in enumerate(chosen):
        left_split, right_split = split_lookup[pair]
        y = 58 + index * row_h
        draw.text((24, y + 3), f"{pair} | pHash distance = 0/64", font=label_font, fill="#17324D")
        for col, (split, filename) in enumerate(((left_split, item["left"]), (right_split, item["right"]))):
            path = Path(records[(split, filename)])
            with Image.open(path) as source:
                image = ImageOps.exif_transpose(source).convert("RGB")
                image.thumbnail((thumb_w, thumb_h), Image.Resampling.LANCZOS)
                x = 24 + col * (thumb_w + 15)
                px = x + (thumb_w - image.width) // 2
                py = y + 54 + (thumb_h - image.height) // 2
                canvas.paste(image, (px, py))
                draw.rectangle((x, y + 49, x + thumb_w, y + 49 + thumb_h), outline="#CBD5DF", width=2)
                source_id = filename.split(".rf.")[0]
                image_id = filename.split(".rf.")[1][:8] if ".rf." in filename else filename[:8]
                draw.text((x + 5, y + 32), f"{split.title()} | {source_id} | {image_id}", font=font, fill="#344054")
        draw.line((18, y + row_h - 8, canvas.width - 18, y + row_h - 8), fill="#D5DDE5", width=1)
    target = FIGURES / "cross_split_near_duplicate_examples.png"
    canvas.save(target)
    return "docs/analytics/figures/cross_split_near_duplicate_examples.png"


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--dataset-root", type=Path, required=True,
                        help="TACO_clean folder containing data.yaml and train/valid/test")
    parser.add_argument("--annotations-json", type=Path,
                        default=ROOT / "TACO" / "data" / "annotations.json",
                        help="Original TACO COCO annotations JSON used for the 60-class crosswalk")
    parser.add_argument("--hash-threshold", type=int, default=4,
                        help="Hamming-distance cutoff (0-64) for candidate near-duplicate screening")
    args = parser.parse_args()
    if not 0 <= args.hash_threshold <= 64:
        parser.error("--hash-threshold must be between 0 and 64")
    metrics = analyze(args)
    concise_duplicates = {pair: {method: {"pairs": info["pairs_within_threshold"],
                                          "minimum": info["minimum_distance"],
                                          "exact_hash_pairs": info["distance_histogram"].get("0", 0)}
                                 for method, info in methods.items()}
                          for pair, methods in metrics["duplicate_audit"]["cross_split_pairs"].items()}
    print(json.dumps({"images": metrics["total"]["images"],
                      "boxes": metrics["total"]["boxes"],
                      "classes": metrics["overall_class_counts"],
                      "source_stem_audit": metrics["duplicate_audit"]["source_filename_stems"],
                      "perceptual_pairs": concise_duplicates,
                      "severity": metrics["severity_projection"]["levels"],
                      "metrics_json": str(ANALYTICS / "dataset_analysis_metrics.json"),
                      "figures_dir": str(FIGURES)}, indent=2, ensure_ascii=False))


if __name__ == "__main__":
    main()
