#!/usr/bin/env python3
"""Build a leakage-free train/valid/test split for the CleanOps TACO_clean export.

Why this exists
---------------
The TACO_clean YOLO export was produced with a per-file random split, so the same
source photograph (and near-identical frames of it) ended up in train, valid and
test at the same time. ``docs/analytics/dataset_analysis_metrics.json`` measures
that exposure: 229 of 333 ``.rf.`` source stems span more than one split (5,446
images, 90.7% of the export) and 230 cross-split pHash pairs sit within 4/64 bits,
96 of them at distance 0. Any metric measured on that test split is therefore not
a held-out measurement.

This script rebuilds the split from scratch:

* every image is a node;
* two images are linked when they share the same ``.rf.`` source stem (the part
  of the filename before ``.rf.``, case preserved - identical to the definition
  used by ``scripts/analytics/analyze_training_dataset.py``) **or** when their
  64-bit perceptual hashes differ by at most ``--hash-threshold`` bits;
* connected components are the atomic unit of assignment, so a whole source
  group always lands in exactly one split;
* components are distributed to train/valid/test at roughly 80/10/10, with the
  rare classes named by ``--stratify-classes`` balanced across the three splits;
* the source dataset is never modified: everything is written into
  ``--output-dir`` as ``data.yaml`` + ``train/``, ``valid/``, ``test/``.

The output layout is exactly what ``analyze_training_dataset.py`` expects, so the
audit can be re-run against the new split to prove ``cross_split_groups = 0`` and
zero pHash candidate pairs (see ``scripts/analytics/verify_leakage_free_split.py``).

Typical use
-----------
  python scripts/analytics/build_leakage_free_split.py \
      --source-root /path/to/TACO_clean \
      --output-dir /path/to/TACO_clean_grouped \
      --seed 42

  python scripts/analytics/verify_leakage_free_split.py \
      --after-dataset-root /path/to/TACO_clean_grouped \
      --annotations-json TACO/data/annotations.json

Exit codes: 0 success, 2 bad arguments, 3 unsafe or unusable output directory,
4 inconsistent source dataset.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import math
import os
import random
import shutil
import sys
import time
from collections import Counter, defaultdict
from dataclasses import dataclass, field
from pathlib import Path
from typing import Any, Iterable, Sequence

import numpy as np
import yaml
from PIL import Image, ImageOps

try:  # The audit script uses OpenCV's DCT when it is importable; match it exactly.
    import cv2
except ImportError:  # pragma: no cover - numpy fallback keeps the hash comparable
    cv2 = None


REPO_ROOT = Path(__file__).resolve().parents[2]
DEFAULT_CLASS_MAPPING = REPO_ROOT / "ai" / "class_mapping.json"
SPLITS: tuple[str, str, str] = ("train", "valid", "test")
IMAGE_EXTENSIONS = {".jpg", ".jpeg", ".png", ".webp", ".bmp"}
MANIFEST_NAME = "split_manifest.json"
REPORT_NAME = "split_report.json"


# --------------------------------------------------------------------------- #
# Dataset discovery
# --------------------------------------------------------------------------- #
@dataclass
class ImageRecord:
    """One image file of the source export."""

    name: str
    path: Path
    label_path: Path | None
    source_split: str
    stem: str
    phash: int
    dhash: int


@dataclass
class Component:
    """A connected component of linked images; the atomic unit of assignment."""

    index: int
    members: list[int] = field(default_factory=list)
    class_boxes: Counter = field(default_factory=Counter)
    rare_rank: int = 10_000
    tiebreak: float = 0.0

    @property
    def size(self) -> int:
        return len(self.members)


def source_stem(filename: str) -> str:
    """Filename prefix before ``.rf.``, case preserved (audit-compatible)."""
    return filename.split(".rf.")[0] if ".rf." in filename else Path(filename).stem


def split_image_dirs(dataset_root: Path) -> list[tuple[str, Path]]:
    """Return ``(split_name, images_dir)`` for every split present in the export."""
    found: list[tuple[str, Path]] = []
    for split in SPLITS:
        candidate = dataset_root / split / "images"
        if candidate.is_dir():
            found.append((split, candidate))
    if not found:
        flat = dataset_root / "images"
        if flat.is_dir():
            found.append(("train", flat))
    return found


def iter_images(dataset_root: Path) -> list[tuple[str, Path, Path | None]]:
    """Every image of the export as ``(source_split, image_path, label_path)``."""
    rows: list[tuple[str, Path, Path | None]] = []
    for split, image_dir in split_image_dirs(dataset_root):
        label_dir = image_dir.parent / "labels"
        for path in sorted(image_dir.iterdir()):
            if not path.is_file() or path.suffix.lower() not in IMAGE_EXTENSIONS:
                continue
            label = label_dir / f"{path.stem}.txt"
            rows.append((split, path, label if label.is_file() else None))
    return rows


def load_yaml_names(dataset_root: Path) -> tuple[list[str], dict[str, Any]]:
    """Class names from ``data.yaml`` plus the parsed document."""
    yaml_path = dataset_root / "data.yaml"
    if not yaml_path.is_file():
        raise SystemExit(f"data.yaml not found under {dataset_root}")
    document = yaml.safe_load(yaml_path.read_text(encoding="utf-8")) or {}
    raw_names = document.get("names")
    if isinstance(raw_names, list):
        names = [str(name) for name in raw_names]
    elif isinstance(raw_names, dict):
        names = [str(raw_names[key]) for key in sorted(raw_names, key=lambda k: int(k))]
    else:
        raise SystemExit(f"{yaml_path} has no usable 'names' entry")
    return names, document


def resolve_cleanops_names(names: Sequence[str], class_mapping_path: Path) -> list[str]:
    """CleanOps class name for each source label id.

    The export carries either the 18 original TACO ids (normal case: ``clean_taco.py``
    keeps them and the notebook remaps later) or the 5 CleanOps ids. The mapping is
    resolved from ``ai/class_mapping.json`` in the first case and is the identity in
    the second, so stratification works on either flavour of the dataset.
    """
    cleanops = ["Plastic", "Paper/Cardboard", "Glass", "Metal", "Organic/Trash"]
    if class_mapping_path.is_file():
        mapping = json.loads(class_mapping_path.read_text(encoding="utf-8"))
        cleanops = [mapping["cleanops_classes"][str(i)] for i in range(len(mapping["cleanops_classes"]))]
        old_to_new = {int(k): int(v) for k, v in mapping["taco_class_id_to_cleanops_id"].items()}
        if len(old_to_new) == len(names):
            return [cleanops[old_to_new[i]] for i in range(len(names))]
    if [name.strip() for name in names] == cleanops:
        return list(cleanops)
    raise SystemExit(
        "Cannot resolve the label taxonomy: data.yaml has "
        f"{len(names)} names and neither ai/class_mapping.json ({class_mapping_path}) "
        "nor the CleanOps 5-class order matches. Pass --class-mapping."
    )


# --------------------------------------------------------------------------- #
# Perceptual hashes (identical definitions to analyze_training_dataset.py)
# --------------------------------------------------------------------------- #
def _dct2(pixels: np.ndarray) -> np.ndarray:
    """Orthonormal 2-D DCT-II used when OpenCV is unavailable."""
    n = pixels.shape[0]
    x = np.arange(n, dtype=np.float32)
    k = x[:, None]
    basis = np.cos((np.pi / n) * (x + 0.5) * k).astype(np.float32)
    basis[0, :] *= math.sqrt(1 / n)
    basis[1:, :] *= math.sqrt(2 / n)
    return basis @ pixels @ basis.T


def phash64(image: Image.Image) -> int:
    """64-bit DCT perceptual hash of the EXIF-oriented image (audit definition)."""
    pixels = np.asarray(
        ImageOps.exif_transpose(image).convert("L").resize((32, 32), Image.Resampling.LANCZOS),
        dtype=np.float32,
    )
    dct = cv2.dct(pixels) if cv2 is not None else _dct2(pixels)
    low = dct[:8, :8]
    bits = low > np.median(low)
    value = 0
    for bit in bits.ravel():
        value = (value << 1) | int(bit)
    return value


def dhash64(image: Image.Image) -> int:
    """Canonical 64-bit difference hash over 8 rotations/reflections (audit definition)."""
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


_POPCOUNT = np.asarray([int(i).bit_count() for i in range(256)], dtype=np.uint8)


def hamming_pairs(indices_a: Sequence[int], hashes: np.ndarray, indices_b: Sequence[int],
                  threshold: int) -> list[tuple[int, int]]:
    """Index pairs ``(i, j)`` whose 64-bit hashes differ by at most ``threshold`` bits."""
    if not len(indices_a) or not len(indices_b) or threshold < 0:
        return []
    a = hashes[np.asarray(indices_a)]
    b = hashes[np.asarray(indices_b)]
    pairs: list[tuple[int, int]] = []
    batch = 128
    for start in range(0, len(a), batch):
        chunk = a[start:start + batch]
        xor = np.bitwise_xor(chunk[:, None], b[None, :])
        byte_values = xor.view(np.uint8).reshape(xor.shape + (8,))
        distances = _POPCOUNT[byte_values].sum(axis=2)
        rows, cols = np.where(distances <= threshold)
        for row, col in zip(rows.tolist(), cols.tolist()):
            pairs.append((indices_a[start + row], indices_b[col]))
    return pairs


# --------------------------------------------------------------------------- #
# Connected components
# --------------------------------------------------------------------------- #
class DisjointSet:
    def __init__(self, size: int) -> None:
        self.parent = list(range(size))
        self.rank = [0] * size

    def find(self, item: int) -> int:
        root = item
        while self.parent[root] != root:
            root = self.parent[root]
        while self.parent[item] != root:
            self.parent[item], item = root, self.parent[item]
        return root

    def union(self, left: int, right: int) -> bool:
        a, b = self.find(left), self.find(right)
        if a == b:
            return False
        if self.rank[a] < self.rank[b]:
            a, b = b, a
        self.parent[b] = a
        if self.rank[a] == self.rank[b]:
            self.rank[a] += 1
        return True


def read_label_classes(label_path: Path | None, id_to_class: Sequence[str]) -> Counter:
    """CleanOps class box counts for one label file."""
    counts: Counter = Counter()
    if label_path is None:
        return counts
    for line in label_path.read_text(encoding="utf-8", errors="replace").splitlines():
        parts = line.split()
        if len(parts) != 5:
            continue
        try:
            class_id = int(parts[0])
            values = [float(v) for v in parts[1:]]
        except ValueError:
            continue
        if class_id < 0 or class_id >= len(id_to_class):
            continue
        if not all(math.isfinite(v) for v in values):
            continue
        counts[id_to_class[class_id]] += 1
    return counts


def build_components(records: Sequence[ImageRecord], id_to_class: Sequence[str],
                     threshold: int, link_hash: str,
                     stratify_classes: Sequence[str]) -> tuple[list[Component], dict[str, int]]:
    """Union every stem group and every hash-close pair into connected components."""
    size = len(records)
    dsu = DisjointSet(size)

    by_stem: dict[str, list[int]] = defaultdict(list)
    for index, record in enumerate(records):
        by_stem[record.stem].append(index)
    stem_links = 0
    for indices in by_stem.values():
        for other in indices[1:]:
            if dsu.union(indices[0], other):
                stem_links += 1

    hash_links = 0
    if threshold >= 0:
        phash = np.asarray([record.phash for record in records], dtype=np.uint64)
        dhash = np.asarray([record.dhash for record in records], dtype=np.uint64)
        all_indices = list(range(size))
        for left, right in hamming_pairs(all_indices, phash, all_indices, threshold):
            if left < right and dsu.union(left, right):
                hash_links += 1
        if link_hash == "both":
            for left, right in hamming_pairs(all_indices, dhash, all_indices, threshold):
                if left < right and dsu.union(left, right):
                    hash_links += 1

    grouped: dict[int, list[int]] = defaultdict(list)
    for index in range(size):
        grouped[dsu.find(index)].append(index)

    rare_order = {name: position for position, name in enumerate(stratify_classes)}
    components: list[Component] = []
    for root in sorted(grouped):
        members = sorted(grouped[root], key=lambda i: records[i].name)
        component = Component(index=len(components), members=members)
        for member in members:
            component.class_boxes.update(read_label_classes(records[member].label_path, id_to_class))
        ranks = [rare_order[name] for name in component.class_boxes if name in rare_order]
        component.rare_rank = min(ranks) if ranks else 10_000
        components.append(component)

    stats = {
        "images": size,
        "source_stems": len(by_stem),
        "stem_links": stem_links,
        "hash_links": hash_links,
        "components": len(components),
        "largest_component_images": max((c.size for c in components), default=0),
        "single_image_components": sum(1 for c in components if c.size == 1),
    }
    return components, stats


# --------------------------------------------------------------------------- #
# Assignment
# --------------------------------------------------------------------------- #
def _image_fill(images: dict[str, int], total_images: int,
                ratios: dict[str, float], split: str) -> float:
    """Split size as a fraction of its own target: 1.0 means exactly on target."""
    if not total_images:
        return 0.0
    return images[split] / (ratios[split] * total_images)


def assign_components(components: Sequence[Component], id_to_class: Sequence[str],
                      ratios: dict[str, float], stratify: Sequence[str],
                      seed: int) -> tuple[dict[str, list[int]], list[dict[str, Any]]]:
    """Deterministic, stratified assignment of whole components to splits.

    Two stages, both deterministic:

    1. Shape the split. Components are visited rarest-class-first, then
       largest-first, with the seed breaking remaining ties, and each one joins
       the split that is proportionally furthest behind on image count. This is
       the largest-remainder rule, so the image shares land on the target ratios
       instead of being distorted by a few rare boxes.
    2. Repair the rare classes. If a split ends up with less than half of its
       proportional share of a stratified class, one component carrying that
       class is moved in from the split that holds the most of it, choosing the
       move that disturbs the image shares least.
    """
    rng = random.Random(seed)
    total_images = sum(component.size for component in components)
    order = sorted(components, key=lambda c: (c.rare_rank, -c.size, rng.random()))
    images = {split: 0 for split in SPLITS}
    placement: dict[int, str] = {}

    for component in order:
        best_split = min(
            SPLITS,
            key=lambda split: (_image_fill(images, total_images, ratios, split), SPLITS.index(split)),
        )
        placement[component.index] = best_split
        images[best_split] += component.size

    def class_boxes(split: str, name: str) -> int:
        return sum(components[index].class_boxes.get(name, 0)
                   for index, assigned in placement.items() if assigned == split)

    repairs: list[dict[str, Any]] = []
    class_totals: dict[str, int] = {}
    for component in components:
        for name, count in component.class_boxes.items():
            class_totals[name] = class_totals.get(name, 0) + count

    for name in stratify:
        total = class_totals.get(name, 0)
        if not total:
            continue
        for recipient in SPLITS:
            floor = max(1, round(ratios[recipient] * total * 0.5))
            if class_boxes(recipient, name) >= floor:
                continue
            candidates: list[tuple[float, int, str]] = []
            for component in components:
                if not component.class_boxes.get(name):
                    continue
                donor = placement[component.index]
                if donor == recipient:
                    continue
                size = component.size
                disturbance = (
                    abs(images[recipient] + size - ratios[recipient] * total_images)
                    + abs(images[donor] - size - ratios[donor] * total_images)
                )
                candidates.append((disturbance, component.index, donor))
            if not candidates:
                continue
            candidates.sort(key=lambda item: (item[0], item[1]))
            _, component_index, donor = candidates[0]
            placement[component_index] = recipient
            images[donor] -= components[component_index].size
            images[recipient] += components[component_index].size
            repairs.append({"class": name, "component": component_index,
                            "from": donor, "to": recipient,
                            "images": components[component_index].size,
                            "boxes": components[component_index].class_boxes[name]})

    assignment: dict[str, list[int]] = {split: [] for split in SPLITS}
    for component in components:
        assignment[placement[component.index]].append(component.index)
    return assignment, repairs


# --------------------------------------------------------------------------- #
# Verification of the produced assignment
# --------------------------------------------------------------------------- #
def verify_assignment(records: Sequence[ImageRecord], components: Sequence[Component],
                      assignment: dict[str, list[int]], threshold: int) -> dict[str, Any]:
    """Recompute cross-split leakage directly on the finished assignment."""
    split_of_image: dict[int, str] = {}
    for split, component_indices in assignment.items():
        for component_index in component_indices:
            for member in components[component_index].members:
                split_of_image[member] = split

    stem_splits: dict[str, set[str]] = defaultdict(set)
    for index, record in enumerate(records):
        stem_splits[record.stem].add(split_of_image[index])
    cross_split_stems = {stem: splits for stem, splits in stem_splits.items() if len(splits) > 1}
    cross_split_stem_images = sum(
        1 for index, record in enumerate(records) if record.stem in cross_split_stems
    )

    phash = np.asarray([record.phash for record in records], dtype=np.uint64)
    per_pair: dict[str, dict[str, int]] = {}
    total_hash_pairs = 0
    for left, right in (("train", "valid"), ("train", "test"), ("valid", "test")):
        left_indices = [i for i in range(len(records)) if split_of_image[i] == left]
        right_indices = [i for i in range(len(records)) if split_of_image[i] == right]
        pairs = hamming_pairs(left_indices, phash, right_indices, threshold)
        per_pair[f"{left}-{right}"] = {
            "phash_pairs_within_threshold": len(pairs),
            "unique_left_images": len({i for i, _ in pairs}),
            "unique_right_images": len({j for _, j in pairs}),
        }
        total_hash_pairs += len(pairs)

    return {
        "hash_threshold_bits": threshold,
        "cross_split_source_stem_groups": len(cross_split_stems),
        "cross_split_source_stem_images": cross_split_stem_images,
        "cross_split_phash_pairs": total_hash_pairs,
        "cross_split_phash_by_pair": per_pair,
        "passed": len(cross_split_stems) == 0 and total_hash_pairs == 0,
        "examples": [
            {"source_stem": stem, "splits": sorted(splits)}
            for stem, splits in list(cross_split_stems.items())[:10]
        ],
    }


# --------------------------------------------------------------------------- #
# Output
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
    entries = list(resolved_output.iterdir())
    if not entries:
        return
    if not force:
        raise SystemExit(
            f"output directory is not empty: {resolved_output}\n"
            "Pass --force to replace a previous build."
        )
    if not (resolved_output / MANIFEST_NAME).is_file():
        raise SystemExit(
            f"refusing to delete {resolved_output}: it has no {MANIFEST_NAME} and was "
            "not created by this script."
        )
    shutil.rmtree(resolved_output)


def transfer(source: Path, target: Path, mode: str) -> None:
    target.parent.mkdir(parents=True, exist_ok=True)
    if target.exists() or target.is_symlink():
        target.unlink()
    if mode == "copy":
        shutil.copy2(source, target)
    elif mode == "hardlink":
        try:
            os.link(source, target)
        except OSError:
            shutil.copy2(source, target)
    elif mode == "symlink":
        target.symlink_to(source.resolve())
    else:  # pragma: no cover - argparse restricts the values
        raise ValueError(f"unknown link mode {mode}")


def write_output(records: Sequence[ImageRecord], components: Sequence[Component],
                 assignment: dict[str, list[int]], output_dir: Path, names: Sequence[str],
                 yaml_document: dict[str, Any], mode: str, seed: int,
                 threshold: int) -> dict[str, Any]:
    """Write data.yaml, the split trees, the manifest and the report."""
    output_dir.mkdir(parents=True, exist_ok=True)
    manifest: dict[str, Any] = {
        "tool": "scripts/analytics/build_leakage_free_split.py",
        "seed": seed,
        "hash_threshold_bits": threshold,
        "source_stem_rule": "filename prefix before '.rf.', case preserved",
        "splits": {},
        "components": [],
    }
    missing_labels: list[str] = []
    for split in SPLITS:
        manifest["splits"][split] = []
        for component_index in assignment[split]:
            component = components[component_index]
            for member in component.members:
                record = records[member]
                transfer(record.path, output_dir / split / "images" / record.name, mode)
                if record.label_path is not None:
                    transfer(record.label_path, output_dir / split / "labels" / record.label_path.name, mode)
                else:
                    missing_labels.append(record.name)
                manifest["splits"][split].append(
                    {"name": record.name, "source_split": record.source_split,
                     "component": component_index, "source_stem": record.stem}
                )
    for component in components:
        manifest["components"].append(
            {"component": component.index, "images": component.size,
             "class_boxes": dict(component.class_boxes),
             "members": [records[m].name for m in component.members]}
        )

    document: dict[str, Any] = {
        "path": ".",
        "train": "train/images",
        "val": "valid/images",
        "test": "test/images",
    }
    if "nc" in yaml_document:
        document["nc"] = yaml_document["nc"]
    elif "names" not in yaml_document:
        document["nc"] = len(names)
    document["names"] = list(names)
    (output_dir / "data.yaml").write_text(
        yaml.safe_dump(document, sort_keys=False, allow_unicode=True), encoding="utf-8"
    )
    (output_dir / MANIFEST_NAME).write_text(
        json.dumps(manifest, indent=2, ensure_ascii=False), encoding="utf-8"
    )
    return {"missing_labels": missing_labels, "manifest": str(output_dir / MANIFEST_NAME)}


def summarise(records: Sequence[ImageRecord], components: Sequence[Component],
              assignment: dict[str, list[int]], id_to_class: Sequence[str],
              stratify: Sequence[str], ratios: dict[str, float]) -> dict[str, Any]:
    """Per-split image, box and rare-class counts for the console report."""
    class_names = sorted(set(id_to_class))
    summary: dict[str, Any] = {"splits": {}, "total_images": len(records)}
    total_boxes: Counter = Counter()
    split_boxes: dict[str, Counter] = {}
    for split in SPLITS:
        boxes: Counter = Counter()
        images_with_class: Counter = Counter()
        image_count = 0
        for component_index in assignment[split]:
            component = components[component_index]
            image_count += component.size
            boxes.update(component.class_boxes)
            for name in component.class_boxes:
                images_with_class[name] += component.size
        split_boxes[split] = boxes
        total_boxes.update(boxes)
        summary["splits"][split] = {
            "images": image_count,
            "components": len(assignment[split]),
            "boxes": sum(boxes.values()),
            "classes": {name: {"boxes": int(boxes[name]),
                               "images_with_class": int(images_with_class[name])}
                        for name in class_names},
        }
    for split in SPLITS:
        split_total = summary["splits"][split]["boxes"] or 1
        for name in class_names:
            entry = summary["splits"][split]["classes"][name]
            entry["percentage_of_split_boxes"] = round(100 * entry["boxes"] / split_total, 3)
            entry["percentage_of_all_boxes"] = round(
                100 * entry["boxes"] / (sum(total_boxes.values()) or 1), 3
            )
        summary["splits"][split]["image_share"] = round(
            100 * summary["splits"][split]["images"] / (len(records) or 1), 3
        )
    summary["stratified_classes"] = list(stratify)
    summary["target_image_share_percent"] = {split: round(100 * ratios[split], 3) for split in SPLITS}
    summary["image_share_deviation_points"] = {
        split: round(summary["splits"][split]["image_share"] - 100 * ratios[split], 3)
        for split in SPLITS
    }
    summary["rare_class_images"] = {
        split: {name: summary["splits"][split]["classes"][name]["images_with_class"]
                for name in stratify if name in summary["splits"][split]["classes"]}
        for split in SPLITS
    }
    return summary


# --------------------------------------------------------------------------- #
# Driver
# --------------------------------------------------------------------------- #
def build_split(source_root: Path, output_dir: Path | None, seed: int = 42,
                threshold: int = 4, ratios: dict[str, float] | None = None,
                stratify: Sequence[str] = ("Glass", "Paper/Cardboard"),
                class_mapping: Path = DEFAULT_CLASS_MAPPING, link_hash: str = "phash",
                link_mode: str = "copy", force: bool = False,
                dry_run: bool = False) -> dict[str, Any]:
    """Cluster the export into components and (unless ``dry_run``) write the new split."""
    started = time.time()
    ratios = ratios or {"train": 0.8, "valid": 0.1, "test": 0.1}
    if abs(sum(ratios.values()) - 1.0) > 1e-6:
        raise SystemExit("--ratios must sum to 1.0")
    if not 0 <= threshold <= 64:
        raise SystemExit("--hash-threshold must be between 0 and 64")
    if not source_root.is_dir():
        raise SystemExit(f"source dataset not found: {source_root}")

    names, yaml_document = load_yaml_names(source_root)
    id_to_class = resolve_cleanops_names(names, class_mapping)
    stratify = [name for name in stratify if name in set(id_to_class)]

    rows = iter_images(source_root)
    if not rows:
        raise SystemExit(f"no images found under {source_root} (expected <split>/images/)")

    seen: dict[str, Path] = {}
    duplicates: list[str] = []
    records: list[ImageRecord] = []
    for source_split, path, label_path in rows:
        if path.name in seen:
            if hashlib.sha256(path.read_bytes()).hexdigest() == hashlib.sha256(seen[path.name].read_bytes()).hexdigest():
                duplicates.append(path.name)
                continue
            raise SystemExit(
                f"two different files share the name {path.name} "
                f"({seen[path.name]} and {path}). Rename one before splitting."
            )
        seen[path.name] = path
        with Image.open(path) as handle:
            image = ImageOps.exif_transpose(handle).convert("RGB")
            record_hash = phash64(image)
            difference_hash = dhash64(image) if link_hash == "both" else 0
        records.append(ImageRecord(name=path.name, path=path, label_path=label_path,
                                   source_split=source_split, stem=source_stem(path.name),
                                   phash=record_hash, dhash=difference_hash))

    components, link_stats = build_components(records, id_to_class, threshold, link_hash, stratify)
    assignment, rare_class_repairs = assign_components(components, id_to_class, ratios, stratify, seed)
    verification = verify_assignment(records, components, assignment, threshold)
    summary = summarise(records, components, assignment, id_to_class, stratify, ratios)

    report: dict[str, Any] = {
        "tool": "scripts/analytics/build_leakage_free_split.py",
        "source_root": str(source_root),
        "output_dir": None if dry_run else str(output_dir),
        "seed": seed,
        "ratios": ratios,
        "hash_threshold_bits": threshold,
        "link_hash": link_hash,
        "link_mode": link_mode,
        "source_split_names": list(names),
        "cleanops_class_per_source_id": list(id_to_class),
        "stratified_classes": list(stratify),
        "linking": link_stats,
        "rare_class_repairs": rare_class_repairs,
        "duplicate_filenames_skipped": duplicates,
        "leakage_verification": verification,
        "split_summary": summary,
        "runtime_seconds": round(time.time() - started, 2),
    }
    if dry_run:
        report["dry_run"] = True
        return report

    if output_dir is None:
        raise SystemExit("--output-dir is required unless --dry-run is used")
    check_output_dir(output_dir, source_root, force)
    written = write_output(records, components, assignment, output_dir, names, yaml_document,
                           link_mode, seed, threshold)
    report["written"] = written
    report["data_yaml"] = str(output_dir / "data.yaml")
    (output_dir / REPORT_NAME).write_text(
        json.dumps(report, indent=2, ensure_ascii=False), encoding="utf-8"
    )
    return report


def parse_ratios(text: str) -> dict[str, float]:
    parts = [chunk for chunk in text.replace(" ", "").split(",") if chunk]
    if len(parts) != 3:
        raise argparse.ArgumentTypeError("--ratios needs three comma-separated numbers, e.g. 0.8,0.1,0.1")
    try:
        values = [float(part) for part in parts]
    except ValueError as error:
        raise argparse.ArgumentTypeError(f"--ratios must be numeric: {error}") from error
    if any(value <= 0 for value in values):
        raise argparse.ArgumentTypeError("--ratios values must be positive")
    return dict(zip(SPLITS, values))


def main(argv: Sequence[str] | None = None) -> int:
    parser = argparse.ArgumentParser(
        description="Cluster TACO_clean images into leakage-free connected components and "
                    "assign whole components to train/valid/test.",
        formatter_class=argparse.ArgumentDefaultsHelpFormatter,
    )
    parser.add_argument("--source-root", type=Path, required=True,
                        help="TACO_clean folder containing data.yaml and train/valid/test")
    parser.add_argument("--output-dir", type=Path,
                        help="New folder that receives data.yaml plus train/, valid/, test/")
    parser.add_argument("--seed", type=int, default=42,
                        help="Deterministic seed for component ordering")
    parser.add_argument("--hash-threshold", type=int, default=4,
                        help="pHash Hamming-distance cutoff in bits (0-64)")
    parser.add_argument("--link-hash", choices=("phash", "both"), default="phash",
                        help="Hash used for linking; 'both' also unions dHash pairs")
    parser.add_argument("--ratios", type=parse_ratios, default={"train": 0.8, "valid": 0.1, "test": 0.1},
                        help="Target split ratios as train,valid,test")
    parser.add_argument("--stratify-classes", default="Glass,Paper/Cardboard",
                        help="Comma-separated rare classes balanced across the splits")
    parser.add_argument("--class-mapping", type=Path, default=DEFAULT_CLASS_MAPPING,
                        help="Path to ai/class_mapping.json")
    parser.add_argument("--link-mode", choices=("copy", "hardlink", "symlink"), default="copy",
                        help="How image and label files are placed in the output tree")
    parser.add_argument("--force", action="store_true",
                        help="Replace a previous build in --output-dir")
    parser.add_argument("--dry-run", action="store_true",
                        help="Report the planned split without writing anything")
    parser.add_argument("--quiet", action="store_true", help="Suppress the JSON summary")
    args = parser.parse_args(argv)

    if not args.dry_run and args.output_dir is None:
        parser.error("--output-dir is required unless --dry-run is used")

    report = build_split(
        source_root=args.source_root,
        output_dir=args.output_dir,
        seed=args.seed,
        threshold=args.hash_threshold,
        ratios=args.ratios,
        stratify=[chunk.strip() for chunk in args.stratify_classes.split(",") if chunk.strip()],
        class_mapping=args.class_mapping,
        link_hash=args.link_hash,
        link_mode=args.link_mode,
        force=args.force,
        dry_run=args.dry_run,
    )
    if not args.quiet:
        print(json.dumps(report, indent=2, ensure_ascii=False))
    verification = report["leakage_verification"]
    return 0 if verification["passed"] else 1


if __name__ == "__main__":
    sys.exit(main())
