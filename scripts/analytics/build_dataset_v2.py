#!/usr/bin/env python3
"""Build the CleanOps YOLOv8 v2 training dataset (DA-5A) from the TACO_clean export.

What v1 got wrong, and what this script changes
-----------------------------------------------
The TACO_clean export is a per-file random split of a Roboflow export in which
every source photograph appears as roughly 18 augmented variants. Two problems
follow, both measured in ``docs/analytics/dataset_analysis_metrics.json`` and
``docs/analytics/dataset_model_synthesis.md``:

* **Leakage.** 229 of 333 ``.rf.`` source stems sit in more than one split
  (5,446 images, 90.7% of the export), so the test split was never held out.
* **Composition.** Plastic is 51% of the boxes and Glass is 3%, Glass is 97.6%
  tiny, and the model answers small unclear objects with Plastic.

This script produces a v2 export that fixes both, without inventing data:

1. **Leakage-free grouping.** Every image is a node; two images are linked when
   they share the ``.rf.`` source stem or when their 64-bit pHash differs by at
   most ``--hash-threshold`` bits (``--link-hash both`` also links on dHash, see
   the note below). Connected components are the atomic unit of
   assignment, so a source photograph and all of its variants land in exactly one
   split. This reuses ``build_leakage_free_split.py`` (DA-3, merged) unchanged,
   so the v2 split is the same 4,801 / 602 / 601 partition the DA-4 audit is
   defined on.
2. **Label audit.** Every label row is re-parsed, coordinates clipped to [0, 1],
   degenerate and out-of-range rows dropped, and boxes covering at least
   ``--large-box-area`` of the image reported for review. Nothing is deleted on
   area alone: the large boxes in this export are genuine close-up objects (see
   ``large_box_review`` in the manifest).
3. **Redundancy thinning (train only).** A train component without a rare class
   keeps at most ``--train-variant-cap`` variants, chosen for hash diversity.
   Components carrying a class from ``--keep-all-classes`` keep every variant.
   valid/test are left exactly as the audited split has them, so a v2 score stays
   comparable with the v1 baseline on the same 601 images.
4. **Class-balanced repeats (train only).** Images carrying an under-represented
   class are repeated up to ``--max-repeat`` times so the train class shares move
   towards ``--target-class-share``. Repeats are copies inside one split, so they
   cannot leak, and every repeat is recorded in the manifest.
5. **Street hard negatives.** From each train component that has a large
   bounding-box-free region, one crop is cut from that region and written with an
   empty label. The crop inherits its source component's split, so it cannot
   leak either. This is the "street background" signal the audit asked for.
6. **Verified manifest.** ``dataset_v2_manifest.json`` records the parameters, the
   measured before/after counts per class and split, the component table, every
   emitted file with its SHA-256, and the built-in leakage check.
   ``verify_dataset_v2.py`` re-derives the leakage proof from the emitted tree.

Note on dHash
-------------
dHash is computed as the minimum over eight rotations/reflections, so it is a
looser test than pHash: on this export it links photos that are visually similar
but different scenes (small objects on uniform ground). Linking on it merges
unrelated source photos and rebuilds the split, so it is off by default and the
shipped build uses the DA-3 definition, pHash only, which reproduces the audited
split exactly. ``--link-hash both`` is available for a stricter definition, and
``verify_dataset_v2.py`` reports cross-split dHash pairs on every run.

Typical use
-----------
  python scripts/analytics/build_dataset_v2.py \
      --source-root TACO_clean \
      --output-dir TACO_clean_v2 \
      --seed 42

  python scripts/analytics/verify_dataset_v2.py \
      --dataset-root TACO_clean_v2 \
      --manifest TACO_clean_v2/dataset_v2_manifest.json

Exit codes: 0 success, 2 bad arguments, 3 unsafe output directory,
4 inconsistent source dataset, 5 built dataset failed its own leakage check.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import math
import random
import sys
import time
from collections import Counter, defaultdict
from pathlib import Path
from typing import Any, Sequence

from PIL import Image, ImageOps

# Reuse the merged DA-3 grouping/assignment code instead of duplicating it.
sys.path.insert(0, str(Path(__file__).resolve().parent))
import build_leakage_free_split as base  # noqa: E402

SPLITS = base.SPLITS
CLEANOPS_CLASSES = ["Plastic", "Paper/Cardboard", "Glass", "Metal", "Organic/Trash"]
DEFAULT_CLASS_SHARE = {
    "Plastic": 0.35,
    "Paper/Cardboard": 0.10,
    "Glass": 0.10,
    "Metal": 0.10,
    "Organic/Trash": 0.35,
}
MANIFEST_NAME = "dataset_v2_manifest.json"
REPEAT_TAG = "__r"
NEGATIVE_TAG = "__neg"


# --------------------------------------------------------------------------- #
# Label handling
# --------------------------------------------------------------------------- #
def parse_label_file(label_path: Path | None, id_to_class: Sequence[str]) -> tuple[list[tuple[int, float, float, float, float]], list[str]]:
    """Validated ``(class_id, cx, cy, w, h)`` rows plus a list of issue tags."""
    rows: list[tuple[int, float, float, float, float]] = []
    issues: list[str] = []
    if label_path is None or not label_path.is_file():
        return rows, ["missing_label_file"]
    for line in label_path.read_text(encoding="utf-8", errors="replace").splitlines():
        if not line.strip():
            continue
        parts = line.split()
        if len(parts) != 5:
            issues.append("malformed_row")
            continue
        try:
            class_id = int(parts[0])
            cx, cy, width, height = (float(value) for value in parts[1:])
        except ValueError:
            issues.append("non_numeric_row")
            continue
        if class_id < 0 or class_id >= len(id_to_class):
            issues.append("class_id_out_of_range")
            continue
        if not all(math.isfinite(value) for value in (cx, cy, width, height)):
            issues.append("non_finite_row")
            continue
        if width <= 0 or height <= 0:
            issues.append("degenerate_box")
            continue
        clipped = [min(1.0, max(0.0, value)) for value in (cx, cy, width, height)]
        if clipped != [cx, cy, width, height]:
            issues.append("coordinates_clipped")
        cx, cy, width, height = clipped
        if width <= 0 or height <= 0:
            issues.append("degenerate_box_after_clip")
            continue
        rows.append((class_id, cx, cy, width, height))
    return rows, issues


def class_counts(rows: Sequence[tuple[int, float, float, float, float]],
                 id_to_class: Sequence[str] | None = None) -> Counter:
    """Boxes per CleanOps class; ``rows`` carry CleanOps class ids (0-4)."""
    counts: Counter = Counter()
    for class_id, *_ in rows:
        counts[CLEANOPS_CLASSES[class_id]] += 1
    return counts


# --------------------------------------------------------------------------- #
# Redundancy thinning
# --------------------------------------------------------------------------- #
def select_diverse_variants(members: Sequence[int], records: Sequence[base.ImageRecord],
                            keep: int) -> list[int]:
    """Pick ``keep`` members that are as perceptually distinct as possible.

    Greedy farthest-point selection on the 64-bit pHash: start from the member
    with the most label boxes (ties broken by name), then repeatedly add the
    member whose minimum Hamming distance to the already chosen set is largest.
    Deterministic for a fixed input order.
    """
    if len(members) <= keep:
        return list(members)
    ordered = sorted(members, key=lambda index: records[index].name)
    chosen = [ordered[0]]
    remaining = [index for index in ordered[1:]]
    while len(chosen) < keep and remaining:
        def distance(index: int) -> int:
            return min((records[index].phash ^ records[other].phash).bit_count() for other in chosen)
        best = max(remaining, key=lambda index: (distance(index), -ordered.index(index)))
        chosen.append(best)
        remaining.remove(best)
    return sorted(chosen)


# --------------------------------------------------------------------------- #
# Hard negatives
# --------------------------------------------------------------------------- #
def bbox_free_crop(image: Image.Image, rows: Sequence[tuple[int, float, float, float, float]],
                   fraction: float = 0.4, margin: float = 0.05,
                   grid: int = 5) -> tuple[int, int, int, int] | None:
    """Largest grid-placed crop that touches no padded bounding box."""
    width, height = image.size
    crop_w = max(64, int(round(width * fraction)))
    crop_h = max(64, int(round(height * fraction)))
    boxes = []
    for _, cx, cy, w, h in rows:
        x1 = (cx - w / 2 - margin) * width
        y1 = (cy - h / 2 - margin) * height
        x2 = (cx + w / 2 + margin) * width
        y2 = (cy + h / 2 + margin) * height
        boxes.append((x1, y1, x2, y2))
    best: tuple[float, int, int] | None = None
    for row in range(grid):
        for column in range(grid):
            left = int(round((width - crop_w) * column / max(1, grid - 1)))
            top = int(round((height - crop_h) * row / max(1, grid - 1)))
            right, bottom = left + crop_w, top + crop_h
            overlap = 0.0
            for x1, y1, x2, y2 in boxes:
                dx = max(0.0, min(right, x2) - max(left, x1))
                dy = max(0.0, min(bottom, y2) - max(top, y1))
                overlap += dx * dy
            if overlap > 0:
                continue
            # prefer central crops, then the first in scan order
            centrality = abs((left + crop_w / 2) - width / 2) + abs((top + crop_h / 2) - height / 2)
            if best is None or centrality < best[0]:
                best = (centrality, left, top)
    if best is None:
        return None
    _, left, top = best
    return left, top, left + crop_w, top + crop_h


# --------------------------------------------------------------------------- #
# Repeat factors
# --------------------------------------------------------------------------- #
def repeat_factors(image_classes: Sequence[Counter], id_to_class: Sequence[str],
                   target_share: dict[str, float], max_repeat: int) -> tuple[dict[str, int], dict[str, Any]]:
    """Integer per-class repeat vector that best matches the target box shares.

    Every candidate vector in ``{1..max_repeat}^classes`` is scored by summing the
    per-image multiplier (the largest factor among the classes the image carries)
    over the train images. The winner is the vector with the smallest L1 distance
    between achieved and target box shares; ties go to the smaller dataset, then
    to the lexicographically smaller vector, so the choice is deterministic.
    """
    classes = list(dict.fromkeys(id_to_class))
    if max_repeat < 1:
        return {name: 1 for name in classes}, {"search_space": 0}
    best: tuple[float, int, tuple[int, ...]] | None = None
    best_counts: Counter = Counter()
    candidates = 1
    from itertools import product
    for vector in product(range(1, max_repeat + 1), repeat=len(classes)):
        candidates += 1
        factors = dict(zip(classes, vector))
        counts: Counter = Counter()
        emitted = 0
        for image_counts in image_classes:
            multiplier = max((factors[name] for name in image_counts), default=1)
            emitted += multiplier
            for name, value in image_counts.items():
                counts[name] += value * multiplier
        total = sum(counts.values()) or 1
        deviation = sum(abs(counts[name] / total - target_share.get(name, 0.0)) for name in classes)
        key = (round(deviation, 6), emitted, vector)
        if best is None or key < best:
            best = key
            best_counts = counts
    assert best is not None
    factors = dict(zip(classes, best[2]))
    achieved = {name: round(100 * best_counts[name] / (sum(best_counts.values()) or 1), 2) for name in classes}
    return factors, {"search_space": candidates, "l1_deviation": round(best[0], 4),
                     "achieved_share_percent": achieved,
                     "target_share_percent": {name: round(100 * value, 2)
                                              for name, value in target_share.items()}}


# --------------------------------------------------------------------------- #
# Driver
# --------------------------------------------------------------------------- #
def check_output_dir(output_dir: Path, source_root: Path, force: bool) -> None:
    """Refuse anything that could damage the source export or unrelated data."""
    resolved_output = output_dir.resolve()
    resolved_source = source_root.resolve()
    if resolved_output == resolved_source or resolved_source in resolved_output.parents:
        raise SystemExit(f"refusing to write inside the source dataset: {resolved_output}")
    if len(resolved_output.parts) < 3:
        raise SystemExit(f"refusing to use {resolved_output} as an output directory")
    if not resolved_output.exists():
        return
    if not resolved_output.is_dir():
        raise SystemExit(f"output path exists and is not a directory: {resolved_output}")
    if not list(resolved_output.iterdir()):
        return
    if not force:
        raise SystemExit(f"output directory is not empty: {resolved_output}\n"
                         "Pass --force to replace a previous build.")
    if not (resolved_output / MANIFEST_NAME).is_file():
        raise SystemExit(f"refusing to delete {resolved_output}: it has no {MANIFEST_NAME} and was "
                         "not created by this script.")
    import shutil
    shutil.rmtree(resolved_output)


def build(source_root: Path, output_dir: Path | None, seed: int, threshold: int,
          ratios: dict[str, float], stratify: Sequence[str], class_mapping: Path,
          train_variant_cap: int, keep_all_classes: Sequence[str], max_repeat: int,
          target_share: dict[str, float], hard_negatives: int,
          negative_fraction: float, large_box_area: float, drop_box_area_above: float,
          link_mode: str, link_hash: str, box_review: Path | None,
          force: bool, dry_run: bool) -> dict[str, Any]:
    started = time.time()
    names, yaml_document = base.load_yaml_names(source_root)
    id_to_class = base.resolve_cleanops_names(names, class_mapping)
    stratify = [name for name in stratify if name in set(id_to_class)]

    rows = base.iter_images(source_root)
    if not rows:
        raise SystemExit(f"no images found under {source_root} (expected <split>/images/)")

    review_entries: list[dict[str, Any]] = []
    drops: dict[str, set[int]] = defaultdict(set)
    if box_review is not None:
        for entry in json.loads(Path(box_review).read_text(encoding="utf-8")):
            review_entries.append(entry)
            if entry.get("verdict") == "dropped":
                drops[entry["file"]].add(int(entry["box"]))

    records: list[base.ImageRecord] = []
    labels: dict[str, list[tuple[int, float, float, float, float]]] = {}
    reviewed_drops: dict[str, set[int]] = defaultdict(set)
    qa = Counter()
    large_boxes: list[dict[str, Any]] = []
    for source_split, path, label_path in rows:
        with Image.open(path) as handle:
            image = ImageOps.exif_transpose(handle).convert("RGB")
            phash = base.phash64(image)
            dhash = base.dhash64(image)
        parsed, issues = parse_label_file(label_path, id_to_class)
        for issue in issues:
            qa[issue] += 1
        if box_review is not None:
            line_count = sum(1 for line in label_path.read_text(encoding="utf-8").splitlines() if line.strip())
            if line_count != len(parsed):
                raise SystemExit(
                    f"{label_path} has rows this build cannot index; a box review needs one row per line")
        kept = []
        for box_index, (class_id, cx, cy, width, height) in enumerate(parsed):
            area = width * height
            if area >= large_box_area:
                large_boxes.append({"file": path.name, "source_split": source_split,
                                    "class": id_to_class[class_id], "area": round(area, 4)})
            if drop_box_area_above and area > drop_box_area_above:
                qa["dropped_oversized_box"] += 1
                continue
            if box_index in drops.get(path.name, ()):
                # recorded now, applied later and only to images that land in train
                reviewed_drops[path.name].add(box_index)
            # The export carries the 18 TACO ids; the v2 tree carries the 5 CleanOps ids.
            kept.append((CLEANOPS_CLASSES.index(id_to_class[class_id]), cx, cy, width, height))
        labels[path.name] = kept
        records.append(base.ImageRecord(name=path.name, path=path, label_path=label_path,
                                        source_split=source_split,
                                        stem=base.source_stem(path.name),
                                        phash=phash, dhash=dhash))

    before = summarise_records(records, labels, id_to_class)

    components, link_stats = base.build_components(records, id_to_class, threshold, link_hash, stratify)
    # Recompute component class counts from the validated labels.
    for component in components:
        component.class_boxes = Counter()
        for member in component.members:
            component.class_boxes.update(class_counts(labels[records[member].name], id_to_class))
    assignment, repairs = base.assign_components(components, id_to_class, ratios, stratify, seed)

    # --- train thinning ---------------------------------------------------- #
    keep_all = set(keep_all_classes)
    kept_images: dict[str, list[int]] = {split: [] for split in SPLITS}
    thinned: list[dict[str, Any]] = []
    for split in SPLITS:
        for component_index in assignment[split]:
            component = components[component_index]
            members = list(component.members)
            if split == "train" and not (keep_all & set(component.class_boxes)) and train_variant_cap:
                if len(members) > train_variant_cap:
                    selected = select_diverse_variants(members, records, train_variant_cap)
                    thinned.append({"component": component.index,
                                    "class_boxes": dict(component.class_boxes),
                                    "kept": len(selected), "dropped": len(members) - len(selected)})
                    members = selected
            kept_images[split].extend(sorted(members, key=lambda index: records[index].name))

    # --- reviewed label repairs, train only -------------------------------- #
    # The held-out split is frozen: repairing a label there would change the
    # denominator the v1 baseline was measured on. A dropped verdict therefore
    # only takes effect on an image that lands in train.
    train_files = {records[index].name for index in kept_images["train"]}
    applied_drops = {name: indices for name, indices in reviewed_drops.items() if name in train_files}
    labels_train = dict(labels)
    for name, indices in applied_drops.items():
        labels_train[name] = [row for position, row in enumerate(labels[name]) if position not in indices]
    qa["dropped_by_review_in_train"] = sum(len(indices) for indices in applied_drops.values())
    qa["kept_by_review_in_heldout"] = sum(
        len(indices) for name, indices in reviewed_drops.items() if name not in train_files)

    # --- class-balanced repeats (train only) ------------------------------- #
    train_image_classes = [class_counts(labels_train[records[index].name], id_to_class)
                           for index in kept_images["train"]]
    factors, factor_report = repeat_factors(train_image_classes, id_to_class,
                                            target_share, max_repeat)
    repeats: dict[str, int] = {}
    for index in kept_images["train"]:
        image_counts = class_counts(labels_train[records[index].name], id_to_class)
        repeats[records[index].name] = max([factors[name] for name in image_counts] or [1])

    # --- hard negatives ---------------------------------------------------- #
    negatives: dict[str, list[dict[str, Any]]] = {split: [] for split in SPLITS}
    if hard_negatives > 0:
        budget = hard_negatives
        for component_index in assignment["train"]:
            if budget <= 0:
                break
            component = components[component_index]
            # Prefer the variant with the most free space: the fewest boxes.
            labelled = [records[m] for m in component.members if labels[records[m].name]]
            if not labelled:
                continue
            candidate = min(labelled, key=lambda record: (len(labels[record.name]), record.name))
            with Image.open(candidate.path) as handle:
                image = ImageOps.exif_transpose(handle).convert("RGB")
                box = bbox_free_crop(image, labels[candidate.name], fraction=negative_fraction)
                if box is None:
                    continue
                crop = image.crop(box)
                source_size = list(image.size)
            name = f"{Path(candidate.name).stem}{NEGATIVE_TAG}1.jpg"
            negatives["train"].append({"name": name, "source": candidate.name,
                                       "component": component.index, "crop": list(box),
                                       "source_size": source_size, "_image": crop})
            budget -= 1

    # --- write ------------------------------------------------------------- #
    v2_split_of: dict[str, str] = {}
    for split in SPLITS:
        for index in kept_images[split]:
            v2_split_of[records[index].name] = split
    # The split a reviewed image's scene belongs to, whether or not thinning kept the file.
    assigned_split_of: dict[str, str] = {}
    for split in SPLITS:
        for component_index in assignment[split]:
            for member in components[component_index].members:
                assigned_split_of[records[member].name] = split
    reviewed_entries = [
        {
            "file": entry["file"],
            "source_split": entry.get("source_split", entry.get("split")),
            "v2_split": assigned_split_of.get(entry["file"]),
            "emitted": entry["file"] in v2_split_of,
            "box": int(entry["box"]),
            "class": entry.get("class"),
            "area": entry.get("area"),
            "verdict": entry.get("verdict"),
            "note": entry.get("note"),
        }
        for entry in review_entries
    ]

    report: dict[str, Any] = {
        "tool": "scripts/analytics/build_dataset_v2.py",
        "source_root": str(source_root),
        "output_dir": None if dry_run else str(output_dir),
        "seed": seed,
        "hash_threshold_bits": threshold,
        "ratios": ratios,
        "stratified_classes": list(stratify),
        "train_variant_cap": train_variant_cap,
        "keep_all_classes": list(keep_all_classes),
        "max_repeat": max_repeat,
        "target_class_share": target_share,
        "hard_negative_budget": hard_negatives,
        "negative_crop_fraction": negative_fraction,
        "large_box_area": large_box_area,
        "drop_box_area_above": drop_box_area_above,
        "link_mode": link_mode,
        "link_hash": link_hash,
        "class_order": list(CLEANOPS_CLASSES),
        "source_class_names": list(names),
        "cleanops_class_per_source_id": list(id_to_class),
        "linking": link_stats,
        "rare_class_repairs": repairs,
        "label_qa": dict(qa),
        "large_box_review": {
            "threshold_area": large_box_area,
            "count": len(large_boxes),
            "reviewed": len(review_entries),
            "dropped_in_review": sum(1 for entry in review_entries if entry.get("verdict") == "dropped"),
            "applied_to": "train only; valid and test keep the audited labels",
            "applied_drops": sum(len(indices) for indices in applied_drops.values()),
            "entries": reviewed_entries,
        },
        "before": before,
        "thinning": {"components_thinned": len(thinned), "examples": thinned[:10],
                     "images_dropped": sum(item["dropped"] for item in thinned)},
        "repeat_factors": factors,
        "repeat_search": factor_report,
        "hard_negatives_planned": len(negatives["train"]),
        "runtime_seconds": round(time.time() - started, 2),
    }

    after = summarise_selection(records, labels, labels_train, kept_images, repeats, negatives, id_to_class)
    report["after"] = after

    if dry_run:
        report["dry_run"] = True
        return report

    if output_dir is None:
        raise SystemExit("--output-dir is required unless --dry-run is used")
    check_output_dir(output_dir, source_root, force)
    manifest = write_dataset(records, labels, labels_train, kept_images, repeats, negatives, components,
                             output_dir, names, yaml_document, link_mode, seed, threshold,
                             report, id_to_class)
    report["manifest"] = str(output_dir / MANIFEST_NAME)
    report["manifest_sha256"] = manifest["manifest_sha256"]
    report["leakage_verification"] = manifest["leakage_verification"]
    return report


def summarise_records(records: Sequence[base.ImageRecord],
                      labels: dict[str, list[tuple[int, float, float, float, float]]],
                      id_to_class: Sequence[str]) -> dict[str, Any]:
    """Measured composition of the source export, per split and per class."""
    summary: dict[str, Any] = {"splits": {}, "classes": {}}
    total_boxes: Counter = Counter()
    total_images: Counter = Counter()
    for split in SPLITS:
        boxes: Counter = Counter()
        images_with: Counter = Counter()
        images = 0
        for record in records:
            if record.source_split != split:
                continue
            images += 1
            counts = class_counts(labels[record.name], id_to_class)
            boxes.update(counts)
            for name in counts:
                images_with[name] += 1
        total_boxes.update(boxes)
        total_images.update(images_with)
        summary["splits"][split] = {
            "images": images,
            "boxes": sum(boxes.values()),
            "classes": {name: {"boxes": boxes[name], "images_with_class": images_with[name]}
                        for name in CLEANOPS_CLASSES},
        }
    summary["classes"] = {name: {"boxes": total_boxes[name],
                                 "images_with_class": total_images[name]}
                          for name in CLEANOPS_CLASSES}
    summary["totals"] = {"images": len(records), "boxes": sum(total_boxes.values())}
    grand = sum(total_boxes.values()) or 1
    for name in CLEANOPS_CLASSES:
        summary["classes"][name]["percentage_of_boxes"] = round(100 * total_boxes[name] / grand, 2)
    return summary


def summarise_selection(records: Sequence[base.ImageRecord],
                        labels: dict[str, list[tuple[int, float, float, float, float]]],
                        labels_train: dict[str, list[tuple[int, float, float, float, float]]],
                        kept_images: dict[str, list[int]], repeats: dict[str, int],
                        negatives: dict[str, list[dict[str, Any]]],
                        id_to_class: Sequence[str]) -> dict[str, Any]:
    """Composition of the v2 dataset, counting repeats as training images."""
    summary: dict[str, Any] = {"splits": {}}
    overall_boxes: Counter = Counter()
    for split in SPLITS:
        boxes: Counter = Counter()
        images_with: Counter = Counter()
        emitted = 0
        for index in kept_images[split]:
            record = records[index]
            count = repeats.get(record.name, 1) if split == "train" else 1
            emitted += count
            source = labels_train if split == "train" else labels
            counts = class_counts(source[record.name], id_to_class)
            for name, value in counts.items():
                boxes[name] += value * count
                images_with[name] += count
        emitted += len(negatives.get(split, []))
        overall_boxes.update(boxes)
        total = sum(boxes.values()) or 1
        summary["splits"][split] = {
            "images": emitted,
            "boxes": sum(boxes.values()),
            "hard_negatives": len(negatives.get(split, [])),
            "classes": {name: {"boxes": boxes[name],
                               "images_with_class": images_with[name],
                               "percentage_of_split_boxes": round(100 * boxes[name] / total, 2)}
                        for name in CLEANOPS_CLASSES},
        }
    grand = sum(overall_boxes.values()) or 1
    summary["classes"] = {name: {"boxes": overall_boxes[name],
                                 "percentage_of_boxes": round(100 * overall_boxes[name] / grand, 2)}
                          for name in CLEANOPS_CLASSES}
    summary["totals"] = {"images": sum(s["images"] for s in summary["splits"].values()),
                         "boxes": sum(overall_boxes.values())}
    return summary


def sha256_of(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(1 << 20), b""):
            digest.update(chunk)
    return digest.hexdigest()


def write_dataset(records: Sequence[base.ImageRecord],
                  labels: dict[str, list[tuple[int, float, float, float, float]]],
                  labels_train: dict[str, list[tuple[int, float, float, float, float]]],
                  kept_images: dict[str, list[int]], repeats: dict[str, int],
                  negatives: dict[str, list[dict[str, Any]]], components: Sequence[base.Component],
                  output_dir: Path, names: Sequence[str], yaml_document: dict[str, Any],
                  link_mode: str, seed: int, threshold: int, report: dict[str, Any],
                  id_to_class: Sequence[str]) -> dict[str, Any]:
    """Write the v2 tree, the data yaml and the manifest, then self-verify."""
    output_dir.mkdir(parents=True, exist_ok=True)
    component_of = {}
    for component in components:
        for member in component.members:
            component_of[records[member].name] = component.index

    files: dict[str, list[dict[str, Any]]] = {split: [] for split in SPLITS}
    fingerprint_parts: list[str] = []
    for split in SPLITS:
        for index in kept_images[split]:
            record = records[index]
            count = repeats.get(record.name, 1) if split == "train" else 1
            for copy_index in range(1, count + 1):
                suffix = "" if copy_index == 1 else f"{REPEAT_TAG}{copy_index}"
                stem = Path(record.name).stem + suffix
                image_name = stem + Path(record.name).suffix
                label_name = stem + ".txt"
                image_target = output_dir / split / "images" / image_name
                label_target = output_dir / split / "labels" / label_name
                base.transfer(record.path, image_target, link_mode)
                label_target.parent.mkdir(parents=True, exist_ok=True)
                source_rows = labels_train if split == "train" else labels
                label_target.write_text(
                    "".join(f"{class_id} {cx:.6f} {cy:.6f} {width:.6f} {height:.6f}\n"
                            for class_id, cx, cy, width, height in source_rows[record.name]),
                    encoding="utf-8",
                )
                label_text = label_target.read_text(encoding="utf-8")
                image_sha = sha256_of(record.path)
                fingerprint_parts.append(
                    f"{split}/{image_name}:{image_sha}:{hashlib.sha256(label_text.encode()).hexdigest()}")
                files[split].append({
                    "name": image_name,
                    "sha256": image_sha,
                    "component": component_of[record.name],
                    "source_stem": record.stem,
                })
        for negative in negatives.get(split, []):
            image_target = output_dir / split / "images" / negative["name"]
            label_target = output_dir / split / "labels" / (Path(negative["name"]).stem + ".txt")
            image_target.parent.mkdir(parents=True, exist_ok=True)
            label_target.parent.mkdir(parents=True, exist_ok=True)
            negative["_image"].save(image_target, quality=95)
            label_target.write_text("", encoding="utf-8")
            negative_sha = sha256_of(image_target)
            fingerprint_parts.append(
                f"{split}/{negative['name']}:{negative_sha}:{hashlib.sha256(b'').hexdigest()}")
            files[split].append({
                "name": negative["name"],
                "sha256": negative_sha,
                "component": negative["component"],
                "source_stem": base.source_stem(negative["source"]),
                "hard_negative": True,
            })

    document: dict[str, Any] = {"path": ".", "train": "train/images",
                                "val": "valid/images", "test": "test/images",
                                "nc": len(CLEANOPS_CLASSES), "names": list(CLEANOPS_CLASSES)}
    (output_dir / "data.yaml").write_text(
        base.yaml.safe_dump(document, sort_keys=False, allow_unicode=True), encoding="utf-8")

    manifest: dict[str, Any] = {
        "tool": "scripts/analytics/build_dataset_v2.py",
        "version": "v2",
        "seed": seed,
        "hash_threshold_bits": threshold,
        "class_order": list(CLEANOPS_CLASSES),
        "source_class_names": list(names),
        "parameters": {key: report[key] for key in (
            "ratios", "stratified_classes", "train_variant_cap", "keep_all_classes",
            "max_repeat", "target_class_share", "hard_negative_budget",
            "negative_crop_fraction", "large_box_area", "drop_box_area_above", "link_mode",
            "link_hash")},
        "linking": report["linking"],
        "label_qa": report["label_qa"],
        "large_box_review": report["large_box_review"],
        "before": report["before"],
        "after": report["after"],
        "thinning": report["thinning"],
        "repeat_factors": report["repeat_factors"],
        "repeat_search": report["repeat_search"],
        "components": [{"component": component.index, "images": component.size,
                        "class_boxes": dict(component.class_boxes),
                        "members": [records[m].name for m in component.members]}
                       for component in components],
        "splits": {split: {"images": len(files[split]),
                           "hard_negatives": sum(1 for f in files[split] if f.get("hard_negative")),
                           "files": files[split]} for split in SPLITS},
    }
    for block in negatives.values():
        for negative in block:
            negative.pop("_image", None)
    manifest["dataset_fingerprint"] = hashlib.sha256(
        "\n".join(sorted(fingerprint_parts)).encode("utf-8")).hexdigest()
    manifest["leakage_verification"] = verify_manifest(manifest, threshold)
    payload = json.dumps(manifest, indent=1, ensure_ascii=False)
    manifest["manifest_sha256"] = hashlib.sha256(payload.encode("utf-8")).hexdigest()
    payload = json.dumps(manifest, indent=1, ensure_ascii=False)
    (output_dir / MANIFEST_NAME).write_text(payload, encoding="utf-8")
    return manifest


def verify_manifest(manifest: dict[str, Any], threshold: int) -> dict[str, Any]:
    """Cross-split leakage check over the emitted file table.

    A file is identified by its base name (repeat and hard-negative suffixes
    removed) so a repeated copy inside one split can never be mistaken for a
    cross-split leak, while a source stem or an identical payload appearing in
    two splits is caught.
    """
    stem_splits: dict[str, set[str]] = defaultdict(set)
    sha_splits: dict[str, set[str]] = defaultdict(set)
    for split, block in manifest["splits"].items():
        for item in block["files"]:
            stem_splits[item["source_stem"]].add(split)
            sha_splits[item["sha256"]].add(split)
    cross_stems = {stem: sorted(splits) for stem, splits in stem_splits.items() if len(splits) > 1}
    cross_sha = {digest: sorted(splits) for digest, splits in sha_splits.items() if len(splits) > 1}
    return {
        "hash_threshold_bits": threshold,
        "files": sum(len(block["files"]) for block in manifest["splits"].values()),
        "unique_source_stems": len(stem_splits),
        "cross_split_source_stems": len(cross_stems),
        "cross_split_sha256": len(cross_sha),
        "passed": not cross_stems and not cross_sha,
        "examples": list(cross_stems.items())[:5],
    }


def parse_ratios(text: str) -> dict[str, float]:
    parts = [chunk for chunk in text.replace(" ", "").split(",") if chunk]
    if len(parts) != 3:
        raise argparse.ArgumentTypeError("--ratios needs three comma-separated numbers")
    try:
        values = [float(part) for part in parts]
    except ValueError as error:
        raise argparse.ArgumentTypeError(f"--ratios must be numeric: {error}") from error
    if any(value <= 0 for value in values):
        raise argparse.ArgumentTypeError("--ratios values must be positive")
    if abs(sum(values) - 1.0) > 1e-6:
        raise argparse.ArgumentTypeError("--ratios must sum to 1.0")
    return dict(zip(SPLITS, values))


def parse_class_share(text: str) -> dict[str, float]:
    shares: dict[str, float] = {}
    for chunk in text.split(","):
        chunk = chunk.strip()
        if not chunk:
            continue
        if "=" not in chunk:
            raise argparse.ArgumentTypeError("--target-class-share entries look like Glass=0.12")
        name, value = chunk.split("=", 1)
        shares[name.strip()] = float(value)
    if shares and abs(sum(shares.values()) - 1.0) > 1e-3:
        raise argparse.ArgumentTypeError("--target-class-share values must sum to 1.0")
    return shares


def main(argv: Sequence[str] | None = None) -> int:
    parser = argparse.ArgumentParser(
        description="Build the CleanOps YOLOv8 v2 dataset: leakage-free, class-balanced, "
                    "with street hard negatives and a verified manifest.",
        formatter_class=argparse.ArgumentDefaultsHelpFormatter,
    )
    parser.add_argument("--source-root", type=Path, required=True,
                        help="TACO_clean folder containing data.yaml and train/valid/test")
    parser.add_argument("--output-dir", type=Path,
                        help="New folder that receives data.yaml, the splits and the manifest")
    parser.add_argument("--seed", type=int, default=42)
    parser.add_argument("--hash-threshold", type=int, default=4,
                        help="pHash/dHash Hamming cutoff in bits (0-64)")
    parser.add_argument("--ratios", type=parse_ratios, default={"train": 0.8, "valid": 0.1, "test": 0.1})
    parser.add_argument("--stratify-classes", default="Glass,Paper/Cardboard",
                        help="Rare classes balanced across splits; the DA-3 default keeps the "
                             "audited split reproducible")
    parser.add_argument("--link-hash", choices=("phash", "both"), default="phash",
                        help="Hashes used to link images into one component: pHash only (the DA-3 "
                             "and DA-4 definition) or pHash plus dHash (stricter, but it merges "
                             "visually similar photos and rebuilds the split)")
    parser.add_argument("--class-mapping", type=Path, default=base.DEFAULT_CLASS_MAPPING)
    parser.add_argument("--train-variant-cap", type=int, default=6,
                        help="Max variants kept per train component without a keep-all class (0 = no cap)")
    parser.add_argument("--keep-all-classes", default="Glass,Organic/Trash")
    parser.add_argument("--max-repeat", type=int, default=5,
                        help="Max copies of one train image when balancing classes")
    parser.add_argument("--target-class-share", type=parse_class_share, default=DEFAULT_CLASS_SHARE)
    parser.add_argument("--hard-negatives", type=int, default=150,
                        help="Number of bbox-free street crops to add to train (0 = none)")
    parser.add_argument("--negative-crop-fraction", type=float, default=0.4)
    parser.add_argument("--large-box-area", type=float, default=0.70,
                        help="Report boxes covering at least this share of the image")
    parser.add_argument("--drop-box-area-above", type=float, default=0.0,
                        help="Drop boxes above this area (0 = keep every valid box)")
    parser.add_argument("--box-review", type=Path,
                        help="JSON list of {file, box, verdict, note} verdicts for the large boxes; "
                             "a 'dropped' verdict removes that row from the emitted label")
    parser.add_argument("--link-mode", choices=("copy", "hardlink", "symlink"), default="copy")
    parser.add_argument("--force", action="store_true")
    parser.add_argument("--dry-run", action="store_true")
    parser.add_argument("--quiet", action="store_true")
    args = parser.parse_args(argv)
    if not args.dry_run and args.output_dir is None:
        parser.error("--output-dir is required unless --dry-run is used")

    report = build(
        source_root=args.source_root, output_dir=args.output_dir, seed=args.seed,
        threshold=args.hash_threshold, ratios=args.ratios,
        stratify=[chunk.strip() for chunk in args.stratify_classes.split(",") if chunk.strip()],
        class_mapping=args.class_mapping, train_variant_cap=args.train_variant_cap,
        keep_all_classes=[chunk.strip() for chunk in args.keep_all_classes.split(",") if chunk.strip()],
        max_repeat=args.max_repeat, target_share=args.target_class_share,
        hard_negatives=args.hard_negatives, negative_fraction=args.negative_crop_fraction,
        large_box_area=args.large_box_area, drop_box_area_above=args.drop_box_area_above,
        link_mode=args.link_mode, link_hash=args.link_hash, box_review=args.box_review,
        force=args.force, dry_run=args.dry_run,
    )
    if not args.quiet:
        print(json.dumps(report, indent=2, ensure_ascii=False))
    if not args.dry_run:
        return 0 if report["leakage_verification"]["passed"] else 5
    return 0


if __name__ == "__main__":
    sys.exit(main())
