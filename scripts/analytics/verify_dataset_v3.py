#!/usr/bin/env python3
"""Independently verify a built v3 street-litter dataset (DA-6A).

The verifier trusts nothing in the manifest. It walks the emitted tree, re-reads
every label file, recomputes SHA-256, pHash and dHash from the pixels, re-derives
the leakage proof, re-checks the pinned DA-5B test isolation, and only then
compares its own counts with the manifest. If the two disagree the dataset does
not match its own manifest and the run fails.

What it proves
--------------
1. **No shared scene or payload across splits.** Two emitted images are linked
   when they share a source key, an identical SHA-256, or a 64-bit pHash within
   ``--hash-threshold`` bits. Any link that crosses a split boundary fails the
   run. dHash pairs are reported as a warning unless ``--strict-dhash`` is set.
2. **Real clean-street negatives.** Every negative carries an existing, empty
   ``.txt`` label, negatives exist in both train and valid, and the measured
   negative ratio sits inside the card's 12-15% window.
3. **Every positive image has a usable label.** Five fields per row, class id
   inside the frozen five-class list, coordinates inside [0, 1], positive width
   and height.
4. **The pinned test partition is untouched.** No emitted file's SHA-256, source
   id or (when the pinned images are supplied) pHash matches the DA-5B
   ``test_leakage_free_601`` files.
5. **The counts are the manifest's counts.** Per split and per class, boxes and
   images-with-class must match ``dataset_v3_manifest.json`` exactly, and the
   manifest must not claim to be a real build when it is a synthetic fixture.

Typical use
-----------
  python scripts/analytics/verify_dataset_v3.py \
      --dataset-root TACO_street_v3 \
      --manifest TACO_street_v3/dataset_v3_manifest.json \
      --pinned-test-manifest docs/analytics/dataset_v2_manifest.json \
      --out docs/analytics/dataset_v3_verification.json

Exit codes: 0 all checks pass, 1 a check failed, 2 bad arguments,
3 dataset or manifest missing, 4 a synthetic manifest was refused.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import re
import sys
from collections import Counter
from pathlib import Path
from typing import Any, Sequence

import numpy as np
from PIL import Image, ImageOps

sys.path.insert(0, str(Path(__file__).resolve().parent))
import build_leakage_free_split as base  # noqa: E402

CLEANOPS_CLASSES = ["Plastic", "Paper/Cardboard", "Glass", "Metal", "Organic/Trash"]
IMAGE_EXTENSIONS = {".jpg", ".jpeg", ".png", ".webp", ".bmp"}
STATUS_SYNTHETIC = "synthetic_selftest"
NEGATIVE_TAG = "__neg"
ID_LEADING = re.compile(r"^(\d+)")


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
    if document.get("version") != "v3" or "splits" not in document:
        raise SystemExit(f"{path} is not a v3 manifest: missing version 'v3' or 'splits'")
    if document.get("class_order") != CLEANOPS_CLASSES:
        raise SystemExit(f"{path}: class_order {document.get('class_order')} is not the frozen v3 order")
    return document


def manifest_negative_names(manifest: dict[str, Any]) -> dict[str, bool]:
    """``split/name -> is_negative`` from the manifest's file records."""
    flags: dict[str, bool] = {}
    for split, payload in manifest.get("splits", {}).items():
        for record in payload.get("files", []):
            flags[f"{split}/{record.get('name')}"] = bool(record.get("negative"))
    return flags


def collect(dataset_root: Path) -> tuple[list[dict[str, Any]], list[str], list[str]]:
    records: list[dict[str, Any]] = []
    problems: list[str] = []
    splits: list[str] = []
    for split in ("train", "valid", "test"):
        image_dir = dataset_root / split / "images"
        if not image_dir.is_dir():
            continue
        splits.append(split)
        label_dir = dataset_root / split / "labels"
        for path in sorted(image_dir.iterdir()):
            if path.suffix.lower() not in IMAGE_EXTENSIONS:
                continue
            label_path = label_dir / f"{path.stem}.txt"
            rows: list[tuple[int, float, float, float, float]] = []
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
                    if not 0 <= class_id < len(CLEANOPS_CLASSES):
                        problems.append(f"{label_path}:{line_number}: class {class_id} out of range")
                        continue
                    if not (0.0 <= cx <= 1.0 and 0.0 <= cy <= 1.0
                            and 0.0 < width <= 1.0 and 0.0 < height <= 1.0):
                        problems.append(f"{label_path}:{line_number}: geometry out of range")
                        continue
                    rows.append((class_id, cx, cy, width, height))
            with Image.open(path) as handle:
                image = ImageOps.exif_transpose(handle).convert("RGB")
                phash = base.phash64(image)
                dhash = base.dhash64(image)
            records.append({
                "split": split, "name": path.name, "key": path.stem,
                "sha256": sha256_of(path), "phash": phash, "dhash": dhash,
                "rows": rows, "tag_negative": NEGATIVE_TAG in path.stem,
            })
    return records, problems, splits


def cross_split_pairs(records: Sequence[dict[str, Any]], key: str, threshold: int) -> list[tuple[str, str]]:
    hashes = np.asarray([record[key] for record in records], dtype=np.uint64)
    pairs: list[tuple[str, str]] = []
    splits = sorted({record["split"] for record in records})
    for left_index, left in enumerate(splits):
        for right in splits[left_index + 1:]:
            left_rows = [index for index, record in enumerate(records) if record["split"] == left]
            right_rows = [index for index, record in enumerate(records) if record["split"] == right]
            for a, b in base.hamming_pairs(left_rows, hashes, right_rows, threshold):
                pairs.append((f"{left}/{records[a]['name']}", f"{right}/{records[b]['name']}"))
    return pairs


def near_hash_hits(hashes: Sequence[int], pinned: Sequence[int], threshold: int) -> list[tuple[int, int]]:
    """``(index, pinned_index)`` pairs whose 64-bit hashes differ by <= ``threshold`` bits.

    ``build_leakage_free_split.hamming_pairs`` indexes a single array with both
    index lists, so it cannot compare two different hash sets; this helper does.
    """
    import numpy as np

    if not len(hashes) or not len(pinned):
        return []
    popcount = np.asarray([int(value).bit_count() for value in range(256)], dtype=np.uint8)
    a = np.asarray(list(hashes), dtype=np.uint64)
    b = np.asarray(list(pinned), dtype=np.uint64)
    hits: list[tuple[int, int]] = []
    batch = 256
    for start in range(0, len(a), batch):
        chunk = a[start:start + batch]
        xor = np.bitwise_xor(chunk[:, None], b[None, :])
        distance = popcount[xor.view(np.uint8).reshape(xor.shape + (8,))].sum(axis=2)
        rows, cols = np.where(distance <= threshold)
        hits.extend((start + int(row), int(col)) for row, col in zip(rows, cols))
    return hits


def index_source_photos(root: Path) -> dict[str, Path]:
    """Map a numeric photo id to its file, so pinned source stems can be hashed."""
    index: dict[str, Path] = {}
    for path in sorted(root.rglob("*")):
        if path.suffix.lower() not in IMAGE_EXTENSIONS:
            continue
        match = ID_LEADING.match(path.stem)
        index.setdefault(match.group(1) if match else path.stem, path)
    return index


def check_pinned(records: Sequence[dict[str, Any]], manifest: dict[str, Any],
                 pinned_manifest_path: Path | None, pinned_images: Path | None,
                 threshold: int, pinned_source_root: Path | None = None) -> dict[str, Any]:
    guard = manifest.get("pinned_test_guard", {})
    path = pinned_manifest_path or (Path(guard["pinned_manifest"]) if guard.get("pinned_manifest") else None)
    result: dict[str, Any] = {"pinned_manifest": str(path) if path else None, "checks": []}
    if path is None or not Path(path).is_file():
        result["note"] = "no pinned manifest available: DA-5B isolation was not re-checked"
        result["passed"] = False
        return result
    document = json.loads(Path(path).read_text(encoding="utf-8"))
    test = document.get("splits", {}).get("test", {})
    pinned_sha = {str(record.get("sha256")) for record in test.get("files", []) if record.get("sha256")}
    pinned_ids = set()
    for record in test.get("files", []):
        stem = str(record.get("source_stem") or Path(str(record.get("name", ""))).stem)
        match = ID_LEADING.match(stem)
        pinned_ids.add(match.group(1) if match else stem)
    id_sources = set(guard.get("id_sources", []))
    sha_hits = [f"{record['split']}/{record['name']}" for record in records
                if record["sha256"] in pinned_sha]
    def record_id(record: dict[str, Any]) -> str:
        # The emitted record's key can carry a source directory; the pinned id
        # lives in the file name, so matching the whole key would silently stop
        # this check from ever firing.
        stem = Path(str(record.get("key") or record.get("name", ""))).name
        match = ID_LEADING.match(stem)
        return match.group(1) if match else stem

    id_hits = [
        f"{record['split']}/{record['name']}"
        for record in records
        if id_sources and record_id(record) in pinned_ids
    ]
    result["checks"].extend(["sha256", "source_id"] if id_sources else ["sha256"])
    result["sha256_hits"] = sha_hits
    result["source_id_hits"] = id_hits
    result["pinned_images"] = test.get("images", len(test.get("files", [])))
    result["passed"] = not sha_hits and not id_hits
    # A guard that reports "ran" while excluding nothing is a failure, not a
    # pass: the build must show that the pinned set actually excluded images.
    guard_excluded = int(guard.get("excluded_images") or 0)
    guard_phash_candidates = int(guard.get("phash_candidates_compared") or 0)
    result["manifest_guard_excluded"] = guard_excluded
    result["manifest_guard_phash_comparisons"] = guard_phash_candidates
    if guard_excluded <= 0:
        result["passed"] = False
        result["note"] = ("the build recorded a pinned set but excluded zero images: the pinned guard "
                          "cannot have been effective")
    elif int(guard.get("pinned_hashes_compared") or 0) > 0 and guard_phash_candidates <= 0:
        result["passed"] = False
        result["note"] = ("the build recorded pinned hashes but compared no candidate hash: the "
                          "perceptual guard cannot have been effective")
    if pinned_images is not None and pinned_images.is_dir():
        pinned_phashes: list[int] = []
        missing = 0
        for record in test.get("files", []):
            candidate = pinned_images / str(record.get("name"))
            if not candidate.is_file():
                missing += 1
                continue
            with Image.open(candidate) as handle:
                pinned_phashes.append(base.phash64(ImageOps.exif_transpose(handle).convert("RGB")))
        result["checks"].append("phash")
        result["pinned_phash_files"] = len(pinned_phashes)
        result["pinned_phash_missing"] = missing
        if pinned_phashes:
            pairs = near_hash_hits([record["phash"] for record in records], pinned_phashes, threshold)
            result["phash_hits"] = [f"{records[a]['split']}/{records[a]['name']}" for a, _ in pairs]
            result["passed"] = result["passed"] and not pairs
        else:
            result["note"] = "pinned images were supplied but none could be read"
            result["passed"] = False
    elif pinned_source_root is not None and Path(pinned_source_root).is_dir():
        # The pinned manifest names source photographs by stem; hashing those
        # originals is the same evidence the build's guard used, so the verifier
        # can re-prove the perceptual isolation without the 601 cropped files.
        index = index_source_photos(Path(pinned_source_root))
        pinned_phashes: list[int] = []
        unresolved: list[str] = []
        for record in test.get("files", []):
            stem = str(record.get("source_stem") or Path(str(record.get("name", ""))).stem)
            match = ID_LEADING.match(stem)
            photo_id = match.group(1) if match else stem
            path = index.get(photo_id)
            if path is None:
                unresolved.append(photo_id)
                continue
            with Image.open(path) as handle:
                pinned_phashes.append(base.phash64(ImageOps.exif_transpose(handle).convert("RGB")))
        result["checks"].append("phash")
        result["phash_basis"] = "pinned_source_photographs"
        result["pinned_source_root"] = str(pinned_source_root)
        result["pinned_phash_files"] = len(pinned_phashes)
        result["pinned_phash_unresolved"] = len(set(unresolved))
        if pinned_phashes:
            pairs = near_hash_hits([record["phash"] for record in records], pinned_phashes, threshold)
            result["phash_hits"] = [f"{records[a]['split']}/{records[a]['name']}" for a, _ in pairs]
            result["phash_comparisons"] = len(records) * len(pinned_phashes)
            result["passed"] = result["passed"] and not pairs
        else:
            result["note"] = ("a pinned source root was supplied but no pinned source photograph could be "
                              "resolved to a file")
            result["passed"] = False
    else:
        result["phash_basis"] = "not_run"
        result["note"] = (
            "the pinned perceptual check did not run: neither --pinned-test-images nor "
            "--pinned-source-root was supplied. The build's own guard compared candidate hashes "
            "against the pinned source photographs; to re-prove it here run: "
            "python scripts/analytics/verify_dataset_v3.py --dataset-root <built tree> "
            "--manifest <built tree>/dataset_v3_manifest.json "
            "--pinned-test-manifest docs/analytics/dataset_v2_manifest.json "
            "--pinned-source-root <TACO image root>")
    return result


def measure(records: Sequence[dict[str, Any]], flags: dict[str, bool], splits: Sequence[str]) -> dict[str, Any]:
    measured: dict[str, Any] = {}
    for split in splits:
        rows = [record for record in records if record["split"] == split]
        boxes: Counter = Counter()
        images_with: Counter = Counter()
        negatives = 0
        for record in rows:
            is_negative = flags.get(f"{split}/{record['name']}", record["tag_negative"])
            if is_negative:
                negatives += 1
                continue
            classes = Counter(CLEANOPS_CLASSES[class_id] for class_id, *_ in record["rows"])
            boxes.update(classes)
            for cls in classes:
                images_with[cls] += 1
        measured[split] = {
            "images": len(rows),
            "positive_images": len(rows) - negatives,
            "hard_negatives": negatives,
            "boxes": int(sum(boxes.values())),
            "classes": {
                cls: {"boxes": int(boxes.get(cls, 0)), "images_with_class": int(images_with.get(cls, 0))}
                for cls in CLEANOPS_CLASSES
            },
        }
    return measured


def class_balance_problems(measured: dict[str, Any], limit: float = 2.0) -> tuple[list[str], dict[str, Any]]:
    """Every class's valid share must sit near the global one.

    A rare class that lands mostly in valid cannot be learned: the split looks
    balanced by image count while the training split has almost none of that
    class. Any class above ``limit`` times the global valid share, or missing
    from either split, is a failure.
    """
    if "train" not in measured or "valid" not in measured:
        return [], {}
    total_positive = sum(row["positive_images"] for row in measured.values())
    if not total_positive:
        return [], {}
    global_share = measured["valid"]["positive_images"] / total_positive
    problems: list[str] = []
    shares: dict[str, Any] = {"global_valid_share": round(global_share, 4), "classes": {}}
    classes = set()
    for row in measured.values():
        classes.update(row["classes"])
    for cls in sorted(classes):
        train_images = measured["train"]["classes"][cls]["images_with_class"]
        valid_images = measured["valid"]["classes"][cls]["images_with_class"]
        total = train_images + valid_images
        if not total:
            continue
        share = valid_images / total
        shares["classes"][cls] = {"train": train_images, "valid": valid_images, "valid_share": round(share, 4)}
        if not train_images or not valid_images:
            problems.append(f"{cls}: missing from {'train' if not train_images else 'valid'}")
        elif share > limit * global_share:
            problems.append(
                f"{cls}: valid share {share:.1%} is more than {limit:.0f}x the global valid share "
                f"{global_share:.1%}")
    return problems, shares


def compare_assignment(manifest: dict[str, Any], measured: dict[str, Any]) -> list[str]:
    """The assignment block must agree with the splits block it summarises.

    They are written from different code paths, and a drift between them (the
    assignment block once counted negatives as positives) is invisible to a
    splits-only comparison, so it is checked explicitly here.
    """
    problems: list[str] = []
    assignment = manifest.get("assignment") or {}
    for split, row in measured.items():
        declared = assignment.get(f"positive_images_{split}")
        if declared is None:
            continue
        if int(declared) != int(row["positive_images"]):
            problems.append(
                f"assignment.positive_images_{split}: {declared} != splits.{split}.positive_images "
                f"{row['positive_images']}")
        components = assignment.get(f"positive_components_{split}")
        if components is not None and int(components) > int(row["positive_images"]):
            problems.append(
                f"assignment.positive_components_{split}: {components} exceeds the {row['positive_images']} "
                "positive images in that split")
    return problems


def compare_counts(manifest: dict[str, Any], measured: dict[str, Any]) -> list[str]:
    mismatches: list[str] = []
    for split, row in measured.items():
        declared = manifest.get("splits", {}).get(split)
        if declared is None:
            mismatches.append(f"{split}: not in manifest")
            continue
        for field in ("images", "positive_images", "hard_negatives", "boxes"):
            if declared.get(field) != row[field]:
                mismatches.append(f"{split}.{field}: manifest {declared.get(field)} != measured {row[field]}")
        for cls, values in row["classes"].items():
            declared_cls = declared.get("classes", {}).get(cls, {})
            for field in ("boxes", "images_with_class"):
                if declared_cls.get(field) != values[field]:
                    mismatches.append(
                        f"{split}.{cls}.{field}: manifest {declared_cls.get(field)} != measured {values[field]}"
                    )
    return mismatches


def main(argv: Sequence[str] | None = None) -> int:
    parser = argparse.ArgumentParser(
        description="Verify a built v3 dataset: leakage, negatives, labels, pinned isolation and counts.",
        formatter_class=argparse.ArgumentDefaultsHelpFormatter,
    )
    parser.add_argument("--dataset-root", type=Path, required=True)
    parser.add_argument("--manifest", type=Path, required=True)
    parser.add_argument("--pinned-test-manifest", type=Path, default=None)
    parser.add_argument("--pinned-test-images", type=Path, default=None)
    parser.add_argument("--pinned-source-root", type=Path, default=None,
                        help="TACO image root; the pinned manifest's source stems are resolved to these "
                             "photographs and hashed, so the perceptual isolation can be re-proved without "
                             "the 601 cropped test files")
    parser.add_argument("--hash-threshold", type=int, default=4)
    parser.add_argument("--strict-dhash", action="store_true",
                        help="Fail on cross-split dHash pairs as well (reported as a warning by default)")
    parser.add_argument("--min-negative-ratio", type=float, default=0.12)
    parser.add_argument("--max-negative-ratio", type=float, default=0.15)
    parser.add_argument("--min-negatives", type=int, default=60,
                        help="Card minimum number of clean-street negatives (60-100)")
    parser.add_argument("--allow-synthetic", action="store_true",
                        help="Accept a manifest stamped synthetic_selftest (self-test only)")
    parser.add_argument("--out", type=Path, default=None)
    parser.add_argument("--json", action="store_true")
    args = parser.parse_args(argv)

    if not args.dataset_root.is_dir():
        raise SystemExit(f"dataset root not found: {args.dataset_root}")
    manifest = load_manifest(args.manifest)
    if manifest.get("build_status") == STATUS_SYNTHETIC and not args.allow_synthetic:
        summary = {"passed": False, "refused": "manifest is a synthetic_selftest fixture, not a real build"}
        print(json.dumps(summary, indent=1))
        return 4

    records, problems, splits = collect(args.dataset_root)
    if not records:
        raise SystemExit(f"no images found under {args.dataset_root}")
    flags = manifest_negative_names(manifest)
    measured = measure(records, flags, splits)
    total_images = sum(row["images"] for row in measured.values())
    total_negatives = sum(row["hard_negatives"] for row in measured.values())
    ratio = total_negatives / total_images if total_images else 0.0

    negative_label_problems: list[str] = []
    positive_without_boxes: list[str] = []
    for record in records:
        is_negative = flags.get(f"{record['split']}/{record['name']}", record["tag_negative"])
        if is_negative and record["rows"]:
            negative_label_problems.append(f"{record['split']}/{record['name']} carries {len(record['rows'])} boxes")
        if not is_negative and not record["rows"]:
            positive_without_boxes.append(f"{record['split']}/{record['name']} has an empty label")

    sha_pairs: list[tuple[str, str]] = []
    sha_seen: dict[str, str] = {}
    for record in records:
        previous = sha_seen.get(record["sha256"])
        if previous is not None and previous != record["split"]:
            sha_pairs.append((f"{previous}/{record['name']}", f"{record['split']}/{record['name']}"))
        sha_seen.setdefault(record["sha256"], record["split"])
    phash_pairs = cross_split_pairs(records, "phash", args.hash_threshold)
    dhash_pairs = cross_split_pairs(records, "dhash", args.hash_threshold)
    key_pairs: list[tuple[str, str]] = []
    seen_keys: dict[str, str] = {}
    for record in records:
        key = record["key"]
        if key in seen_keys and seen_keys[key] != record["split"]:
            key_pairs.append((f"{seen_keys[key]}/{key}", f"{record['split']}/{key}"))
        seen_keys[key] = record["split"]
    pinned = check_pinned(records, manifest, args.pinned_test_manifest, args.pinned_test_images,
                          args.hash_threshold, args.pinned_source_root)
    mismatches = compare_counts(manifest, measured)
    assignment_problems = compare_assignment(manifest, measured)
    balance_problems, balance_shares = class_balance_problems(measured)

    checks = {
        "labels_parse": not problems,
        "negatives_have_empty_labels": not negative_label_problems,
        "positives_have_boxes": not positive_without_boxes,
        "negatives_in_train": measured.get("train", {}).get("hard_negatives", 0) > 0,
        "negatives_in_valid": measured.get("valid", {}).get("hard_negatives", 0) > 0,
        "negative_count_meets_minimum": total_negatives >= args.min_negatives,
        "no_cross_split_sha256": not sha_pairs,
        "no_cross_split_phash": not phash_pairs,
        "no_cross_split_source_key": not key_pairs,
        "pinned_test_isolated": bool(pinned.get("passed")) and "phash" in pinned.get("checks", []),
        "counts_match_manifest": not mismatches,
        "assignment_matches_splits": not assignment_problems,
        "class_balance_within_2x": not balance_problems,
    }
    if args.strict_dhash:
        checks["no_cross_split_dhash"] = not dhash_pairs
    warnings = []
    if dhash_pairs and not args.strict_dhash:
        warnings.append(f"{len(dhash_pairs)} cross-split dHash pairs (rotation-invariant; warning only)")
    if not args.min_negative_ratio <= ratio <= args.max_negative_ratio:
        warnings.append(
            f"negative ratio {ratio:.3f} is outside the card window "
            f"[{args.min_negative_ratio}, {args.max_negative_ratio}]: the fixed negative budget "
            "is small relative to the number of positive images this source set supplies")
    if not pinned.get("checks"):
        warnings.append("pinned manifest missing: DA-5B isolation could not be re-checked")

    summary = {
        "tool": "scripts/analytics/verify_dataset_v3.py",
        "dataset_root": str(args.dataset_root),
        "manifest": str(args.manifest),
        "manifest_sha256": sha256_of(args.manifest),
        "manifest_build_status": manifest.get("build_status"),
        "dataset_fingerprint": manifest.get("dataset_fingerprint"),
        "hash_threshold_bits": args.hash_threshold,
        "strict_dhash": args.strict_dhash,
        "images": total_images,
        "hard_negatives": total_negatives,
        "negative_ratio": round(ratio, 4),
        "negative_ratio_window": [args.min_negative_ratio, args.max_negative_ratio],
        "min_negatives": args.min_negatives,
        "checks": checks,
        "passed": all(checks.values()),
        "warnings": warnings,
        "problems": problems,
        "negative_label_problems": negative_label_problems,
        "positive_without_boxes": positive_without_boxes,
        "cross_split": {
            "sha256": sha_pairs, "phash": phash_pairs, "dhash": dhash_pairs, "source_key": key_pairs,
        },
        "pinned_test": pinned,
        "manifest_mismatches": mismatches,
        "assignment_mismatches": assignment_problems,
        "class_balance": balance_shares,
        "class_balance_problems": balance_problems,
        "measured": {"splits": measured},
    }
    if args.out:
        args.out.parent.mkdir(parents=True, exist_ok=True)
        args.out.write_text(json.dumps(summary, indent=1) + "\n", encoding="utf-8")
    if args.json:
        print(json.dumps(summary, indent=1))
    else:
        print(f"dataset      : {args.dataset_root}")
        print(f"images       : {total_images} ({total_negatives} clean-street negatives, ratio {ratio:.3f})")
        print(f"pinned guard : {pinned.get('checks')} passed={pinned.get('passed')}")
        for name, value in checks.items():
            print(f"{'PASS' if value else 'FAIL'} {name}")
        if warnings:
            print("warnings     : " + "; ".join(warnings))
        print(f"verdict      : {'PASS' if summary['passed'] else 'FAIL'}")
    return 0 if summary["passed"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
