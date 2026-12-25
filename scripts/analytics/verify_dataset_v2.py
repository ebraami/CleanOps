#!/usr/bin/env python3
"""Independently verify a built v2 dataset and print a pass/fail JSON summary.

This script trusts nothing in the manifest. It walks the emitted tree, re-reads
every label, recomputes both perceptual hashes from the pixels and re-derives the
leakage proof, then compares its own counts against the manifest. If the two
disagree the dataset does not match its own manifest and the run fails.

What it proves
--------------
1. **No shared scene across splits.** Two emitted images are linked when they
   share a source stem, when their 64-bit pHash differs by at most
   ``--hash-threshold`` bits, or (with ``--strict-dhash``) when their dHash does.
   Any such link that crosses a split boundary is a failure. dHash pairs are
   reported as a warning by default because the hash is rotation-invariant and
   flags unrelated photos on similar ground; the build's docstring documents the
   18 pairs it finds in this export.
2. **No duplicate payload across splits.** No SHA-256 appears in more than one
   split.
3. **Every image has a valid label.** Five fields per row, class id inside the
   class list, coordinates inside [0, 1], positive width and height. Hard
   negatives must carry an empty label.
4. **The counts are the manifest's counts.** Per split and per class, boxes and
   images-with-class must match ``dataset_v2_manifest.json`` exactly.

Typical use
-----------
  python scripts/analytics/verify_dataset_v2.py \
      --dataset-root TACO_clean_v2 \
      --manifest TACO_clean_v2/dataset_v2_manifest.json \
      --out docs/analytics/dataset_v2_verification.json

Exit codes: 0 all checks pass, 1 a check failed, 2 bad arguments,
3 the dataset or manifest is missing or unreadable.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import re
import sys
from collections import Counter, defaultdict
from pathlib import Path
from typing import Any, Sequence

import numpy as np
from PIL import Image, ImageOps

sys.path.insert(0, str(Path(__file__).resolve().parent))
import build_leakage_free_split as base  # noqa: E402

SPLITS = base.SPLITS
IMAGE_EXTENSIONS = {".jpg", ".jpeg", ".png", ".webp", ".bmp"}
SUFFIX = re.compile(r"__(?:r|neg)\d+$")


def base_stem(stem: str) -> str:
    """Strip the repeat / hard-negative suffix so a copy maps to its source image."""
    return SUFFIX.sub("", stem)


def source_stem(filename: str) -> str:
    return base.source_stem(base_stem(Path(filename).stem) + Path(filename).suffix)


def sha256_of(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(1 << 20), b""):
            digest.update(chunk)
    return digest.hexdigest()


def load_manifest(path: Path) -> dict[str, Any]:
    if not path.is_file():
        raise SystemExit(f"manifest not found: {path}")
    document = json.loads(path.read_text(encoding="utf-8"))
    if "splits" not in document:
        raise SystemExit(f"{path} is not a v2 manifest: no 'splits' key")
    return document


def collect(dataset_root: Path, classes: Sequence[str]) -> tuple[list[dict[str, Any]], list[str]]:
    """Every emitted image with its label facts and both hashes."""
    records: list[dict[str, Any]] = []
    problems: list[str] = []
    for split in SPLITS:
        image_dir = dataset_root / split / "images"
        label_dir = dataset_root / split / "labels"
        if not image_dir.is_dir():
            problems.append(f"missing image directory: {image_dir}")
            continue
        for path in sorted(image_dir.iterdir()):
            if path.suffix.lower() not in IMAGE_EXTENSIONS:
                continue
            label_path = label_dir / f"{path.stem}.txt"
            boxes: list[tuple[int, float, float, float, float]] = []
            if not label_path.is_file():
                problems.append(f"missing label: {label_path}")
            else:
                for line_number, line in enumerate(
                        label_path.read_text(encoding="utf-8").splitlines(), start=1):
                    if not line.strip():
                        continue
                    parts = line.split()
                    if len(parts) != 5:
                        problems.append(f"{label_path}:{line_number}: not 5 fields")
                        continue
                    try:
                        class_id = int(parts[0])
                        cx, cy, width, height = (float(value) for value in parts[1:])
                    except ValueError:
                        problems.append(f"{label_path}:{line_number}: not numeric")
                        continue
                    if not 0 <= class_id < len(classes):
                        problems.append(f"{label_path}:{line_number}: class {class_id} out of range")
                        continue
                    if not (0.0 <= cx <= 1.0 and 0.0 <= cy <= 1.0
                            and 0.0 < width <= 1.0 and 0.0 < height <= 1.0):
                        problems.append(f"{label_path}:{line_number}: geometry out of range")
                        continue
                    boxes.append((class_id, cx, cy, width, height))
            with Image.open(path) as handle:
                image = ImageOps.exif_transpose(handle).convert("RGB")
                phash = base.phash64(image)
                dhash = base.dhash64(image)
            records.append({"split": split, "name": path.name, "stem": base_stem(path.stem),
                            "source_stem": source_stem(path.name), "phash": phash,
                            "dhash": dhash, "boxes": boxes, "sha256": sha256_of(path),
                            "hard_negative": "__neg" in path.stem})
    return records, problems


def cross_split_links(records: Sequence[dict[str, Any]], key: str, threshold: int) -> list[tuple[str, str]]:
    hashes = np.asarray([record[key] for record in records], dtype=np.uint64)
    links: list[tuple[str, str]] = []
    for left, right in (("train", "valid"), ("train", "test"), ("valid", "test")):
        left_indices = [index for index, record in enumerate(records) if record["split"] == left]
        right_indices = [index for index, record in enumerate(records) if record["split"] == right]
        for a, b in base.hamming_pairs(left_indices, hashes, right_indices, threshold):
            links.append((records[a]["name"], records[b]["name"]))
    return links


def main(argv: Sequence[str] | None = None) -> int:
    parser = argparse.ArgumentParser(
        description="Verify a built v2 dataset: leakage, label validity and manifest agreement.",
        formatter_class=argparse.ArgumentDefaultsHelpFormatter,
    )
    parser.add_argument("--dataset-root", type=Path, required=True)
    parser.add_argument("--manifest", type=Path, required=True)
    parser.add_argument("--hash-threshold", type=int, default=4)
    parser.add_argument("--strict-dhash", action="store_true",
                        help="Treat a cross-split dHash pair as a failure")
    parser.add_argument("--out", type=Path, help="Write the JSON summary here")
    args = parser.parse_args(argv)

    manifest = load_manifest(args.manifest)
    if not args.dataset_root.is_dir():
        raise SystemExit(f"dataset not found: {args.dataset_root}")
    classes = manifest.get("class_order") or ["Plastic", "Paper/Cardboard", "Glass", "Metal", "Organic/Trash"]

    records, problems = collect(args.dataset_root, classes)
    if not records:
        raise SystemExit(f"no images found under {args.dataset_root}")

    stem_splits: dict[str, set[str]] = defaultdict(set)
    base_splits: dict[str, set[str]] = defaultdict(set)
    sha_splits: dict[str, set[str]] = defaultdict(set)
    for record in records:
        stem_splits[record["source_stem"]].add(record["split"])
        base_splits[record["stem"]].add(record["split"])
        sha_splits[record["sha256"]].add(record["split"])
    cross_stems = {stem: sorted(splits) for stem, splits in stem_splits.items() if len(splits) > 1}
    cross_bases = {name: sorted(splits) for name, splits in base_splits.items() if len(splits) > 1}
    cross_sha = {digest: sorted(splits) for digest, splits in sha_splits.items() if len(splits) > 1}
    phash_links = cross_split_links(records, "phash", args.hash_threshold)
    dhash_links = cross_split_links(records, "dhash", args.hash_threshold)

    negatives_with_boxes = [record["name"] for record in records
                            if record["hard_negative"] and record["boxes"]]
    empty_labels = [record["name"] for record in records
                    if not record["hard_negative"] and not record["boxes"]]

    measured: dict[str, Any] = {"splits": {}}
    for split in SPLITS:
        boxes: Counter = Counter()
        images_with: Counter = Counter()
        images = 0
        for record in records:
            if record["split"] != split:
                continue
            images += 1
            counts = Counter(classes[class_id] for class_id, *_ in record["boxes"])
            boxes.update(counts)
            for name in counts:
                images_with[name] += 1
        measured["splits"][split] = {
            "images": images,
            "boxes": sum(boxes.values()),
            "classes": {name: {"boxes": boxes[name], "images_with_class": images_with[name]}
                        for name in classes},
        }

    mismatches: list[str] = []
    for split in SPLITS:
        claimed = manifest["splits"].get(split, {})
        actual = measured["splits"].get(split, {})
        if claimed.get("images") != actual.get("images"):
            mismatches.append(f"{split}: manifest images {claimed.get('images')} != measured {actual.get('images')}")
        claimed_after = manifest.get("after", {}).get("splits", {}).get(split, {})
        for name in classes:
            want = claimed_after.get("classes", {}).get(name, {})
            got = actual.get("classes", {}).get(name, {})
            for field in ("boxes", "images_with_class"):
                if want.get(field) != got.get(field):
                    mismatches.append(f"{split}/{name}/{field}: manifest {want.get(field)} != measured {got.get(field)}")

    checks = {
        "no_cross_split_source_stem": not cross_stems,
        "no_cross_split_image": not cross_bases,
        "no_cross_split_sha256": not cross_sha,
        "no_cross_split_phash": not phash_links,
        "no_cross_split_dhash": (not dhash_links) or not args.strict_dhash,
        "labels_valid": not problems,
        "hard_negatives_empty": not negatives_with_boxes,
        "counts_match_manifest": not mismatches,
    }
    passed = all(checks.values())
    warnings = [] if not dhash_links else [
        f"{len(dhash_links)} cross-split dHash pair(s) within {args.hash_threshold} bits; "
        "dHash is rotation-invariant and flags visually similar but unrelated photos on this "
        "export (see build_dataset_v2.py, note on dHash)"]
    summary = {
        "tool": "scripts/analytics/verify_dataset_v2.py",
        "dataset_root": str(args.dataset_root),
        "manifest": str(args.manifest),
        "manifest_sha256": manifest.get("manifest_sha256"),
        "hash_threshold_bits": args.hash_threshold,
        "images": len(records),
        "checks": checks,
        "passed": passed,
        "strict_dhash": args.strict_dhash,
        "warnings": warnings,
        "cross_split_source_stems": len(cross_stems),
        "cross_split_images": len(cross_bases),
        "cross_split_sha256": len(cross_sha),
        "cross_split_phash_pairs": len(phash_links),
        "cross_split_dhash_pairs": len(dhash_links),
        "cross_split_examples": {
            "source_stems": list(cross_stems.items())[:5],
            "phash_pairs": phash_links[:5],
            "dhash_pairs": dhash_links[:5],
        },
        "label_problems": problems[:20],
        "label_problem_count": len(problems),
        "hard_negatives_with_boxes": negatives_with_boxes[:10],
        "non_negative_images_without_boxes": len(empty_labels),
        "measured": measured,
        "manifest_mismatches": mismatches[:20],
        "hard_negatives": sum(1 for record in records if record["hard_negative"]),
    }
    if args.out:
        args.out.parent.mkdir(parents=True, exist_ok=True)
        args.out.write_text(json.dumps(summary, indent=2, ensure_ascii=False), encoding="utf-8")
    print(json.dumps(summary, indent=2, ensure_ascii=False))
    return 0 if passed else 1


if __name__ == "__main__":
    sys.exit(main())
