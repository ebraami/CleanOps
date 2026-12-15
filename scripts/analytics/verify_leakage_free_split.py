#!/usr/bin/env python3
"""Prove (or disprove) that a rebuilt split is leakage-free, as a JSON summary.

The verification re-uses the repository's own audit, unmodified:
``scripts/analytics/analyze_training_dataset.py``. Because that script writes its
output next to itself (``docs/analytics/``), it is copied into a temporary
sandbox tree first, so running the verification never overwrites the audited
``docs/analytics/dataset_analysis_metrics.json`` of the current export.

Two modes:

  # Full run: audit the rebuilt split and compare it with the current export
  python scripts/analytics/verify_leakage_free_split.py \
      --after-dataset-root /path/to/TACO_clean_grouped \
      --annotations-json TACO/data/annotations.json \
      --out docs/analytics/split_verification.json

  # Comparison only, from an audit JSON produced earlier
  python scripts/analytics/verify_leakage_free_split.py \
      --after-metrics /path/to/dataset_analysis_metrics.json

Without an "after" source the script still writes the summary, with the current
export's real numbers in ``before`` and ``after: null`` plus
``verdict: "pending_dataset"``. Nothing is estimated.

Exit codes: 0 verdict pass, 1 verdict fail, 2 bad arguments,
3 pending (the dataset needed for the "after" side was not supplied).
"""

from __future__ import annotations

import argparse
import json
import shutil
import subprocess
import sys
import tempfile
from datetime import datetime, timezone
from pathlib import Path
from typing import Any, Sequence

REPO_ROOT = Path(__file__).resolve().parents[2]
AUDIT_SCRIPT = REPO_ROOT / "scripts" / "analytics" / "analyze_training_dataset.py"
CLASS_MAPPING = REPO_ROOT / "ai" / "class_mapping.json"
BEFORE_METRICS = REPO_ROOT / "docs" / "analytics" / "dataset_analysis_metrics.json"
DEFAULT_OUT = REPO_ROOT / "docs" / "analytics" / "split_verification.json"
SPLITS = ("train", "valid", "test")
SPLIT_PAIRS = (("train", "valid"), ("train", "test"), ("valid", "test"))


def load_json(path: Path) -> dict[str, Any]:
    return json.loads(path.read_text(encoding="utf-8"))


def extract(metrics: dict[str, Any]) -> dict[str, Any]:
    """The leakage, size and class-balance facts of one audit result."""
    duplicates = metrics.get("duplicate_audit", {})
    stems = duplicates.get("source_filename_stems", {})
    pairs = duplicates.get("cross_split_pairs", {})
    phash_pairs: dict[str, dict[str, Any]] = {}
    dhash_pairs: dict[str, dict[str, Any]] = {}
    for left, right in SPLIT_PAIRS:
        key = f"{left}-{right}"
        for target, method in ((phash_pairs, "phash"), (dhash_pairs, "dhash")):
            stats = pairs.get(key, {}).get(method, {})
            target[key] = {
                "pairs_within_threshold": stats.get("pairs_within_threshold"),
                "minimum_distance": stats.get("minimum_distance"),
                "exact_hash_pairs": (stats.get("distance_histogram") or {}).get("0"),
                "unique_images_left": stats.get("unique_left_images_with_candidate"),
                "unique_images_right": stats.get("unique_right_images_with_candidate"),
            }
    return {
        "images": metrics.get("total", {}).get("images"),
        "boxes": metrics.get("total", {}).get("boxes"),
        "split_counts": {
            split: {
                "images": metrics.get("split_counts", {}).get(split, {}).get("images"),
                "boxes": metrics.get("split_counts", {}).get(split, {}).get("boxes"),
                "classes": {
                    name: {
                        "boxes": info.get("boxes"),
                        "percentage_of_split_boxes": info.get("percentage_of_split_boxes"),
                        "images_with_class": info.get("images_with_class"),
                    }
                    for name, info in metrics.get("split_counts", {}).get(split, {}).get("classes", {}).items()
                },
            }
            for split in SPLITS
        },
        "overall_class_counts": metrics.get("overall_class_counts", {}),
        "data_quality": metrics.get("data_quality", {}),
        "leakage": {
            "cross_split_exact_sha256_groups": duplicates.get("sha256", {}).get("cross_split_exact_sha256_groups"),
            "unique_source_stems": stems.get("unique_source_stems"),
            "cross_split_source_stem_groups": stems.get("cross_split_groups"),
            "cross_split_source_stem_images": stems.get("cross_split_images"),
            "cross_split_source_stem_percentage": stems.get("cross_split_image_percentage"),
            "cross_split_source_stem_images_by_split": stems.get("cross_split_images_by_split"),
            "source_stem_groups_by_split_pair": stems.get("overlapping_source_groups_by_split_pair"),
            "phash_threshold_bits": duplicates.get("perceptual_pair_threshold_bits"),
            "phash_pairs_by_split_pair": phash_pairs,
            "dhash_pairs_by_split_pair": dhash_pairs,
        },
    }


def run_audit(after_root: Path, annotations_json: Path | None, threshold: int,
              timeout: int = 7200,
              audit_script: Path = AUDIT_SCRIPT) -> tuple[dict[str, Any], list[str]]:
    """Run the repository audit against ``after_root`` inside a throwaway tree."""
    notes: list[str] = []
    if not audit_script.is_file():
        raise SystemExit(f"audit script not found: {audit_script}")
    if annotations_json is None or not annotations_json.is_file():
        raise SystemExit(
            "the audit needs TACO/data/annotations.json for its 60-to-5 crosswalk; "
            "pass --annotations-json"
        )
    sandbox = Path(tempfile.mkdtemp(prefix="cleanops-split-verify-"))
    try:
        (sandbox / "scripts" / "analytics").mkdir(parents=True)
        shutil.copy2(audit_script, sandbox / "scripts" / "analytics" / audit_script.name)
        (sandbox / "ai").mkdir()
        if CLASS_MAPPING.is_file():
            shutil.copy2(CLASS_MAPPING, sandbox / "ai" / "class_mapping.json")
        else:  # pragma: no cover - repository layout guarantee
            raise SystemExit(f"class mapping not found: {CLASS_MAPPING}")
        (sandbox / "TACO" / "data").mkdir(parents=True)
        shutil.copy2(annotations_json, sandbox / "TACO" / "data" / "annotations.json")

        command = [
            sys.executable, str(sandbox / "scripts" / "analytics" / audit_script.name),
            "--dataset-root", str(after_root),
            "--annotations-json", str(sandbox / "TACO" / "data" / "annotations.json"),
            "--hash-threshold", str(threshold),
        ]
        notes.append("audit command: " + " ".join(command))
        completed = subprocess.run(command, capture_output=True, text=True, timeout=timeout)
        if completed.returncode != 0:
            raise SystemExit(
                "audit failed (exit %s):\n%s\n%s"
                % (completed.returncode, completed.stdout[-4000:], completed.stderr[-4000:])
            )
        metrics_path = sandbox / "docs" / "analytics" / "dataset_analysis_metrics.json"
        if not metrics_path.is_file():
            raise SystemExit(f"audit produced no metrics file at {metrics_path}")
        return load_json(metrics_path), notes
    finally:
        shutil.rmtree(sandbox, ignore_errors=True)


def build_checks(before: dict[str, Any] | None, after: dict[str, Any] | None) -> list[dict[str, Any]]:
    """The pass/fail table of the before-vs-after comparison."""
    checks: list[dict[str, Any]] = []

    def add(name: str, before_value: Any, after_value: Any, passed: bool | None,
            requirement: str, note: str = "") -> None:
        checks.append({"check": name, "requirement": requirement, "before": before_value,
                       "after": after_value, "pass": passed, "note": note})

    before_leakage = (before or {}).get("leakage", {})
    after_leakage = (after or {}).get("leakage", {})

    add("cross_split_source_stem_groups",
        before_leakage.get("cross_split_source_stem_groups"),
        after_leakage.get("cross_split_source_stem_groups"),
        None if after is None else after_leakage.get("cross_split_source_stem_groups") == 0,
        "must be 0")
    add("cross_split_source_stem_images",
        before_leakage.get("cross_split_source_stem_images"),
        after_leakage.get("cross_split_source_stem_images"),
        None if after is None else after_leakage.get("cross_split_source_stem_images") == 0,
        "must be 0")
    add("cross_split_exact_sha256_groups",
        before_leakage.get("cross_split_exact_sha256_groups"),
        after_leakage.get("cross_split_exact_sha256_groups"),
        None if after is None else after_leakage.get("cross_split_exact_sha256_groups") == 0,
        "must be 0")

    for left, right in SPLIT_PAIRS:
        key = f"{left}-{right}"
        before_pair = (before_leakage.get("phash_pairs_by_split_pair") or {}).get(key, {})
        after_pair = (after_leakage.get("phash_pairs_by_split_pair") or {}).get(key, {})
        add(f"phash_pairs_{key}",
            before_pair.get("pairs_within_threshold"),
            after_pair.get("pairs_within_threshold"),
            None if after is None else after_pair.get("pairs_within_threshold") == 0,
            "must be 0")
        add(f"phash_exact_hash_pairs_{key}",
            before_pair.get("exact_hash_pairs"),
            after_pair.get("exact_hash_pairs"),
            None if after is None else (after_pair.get("exact_hash_pairs") or 0) == 0,
            "must be 0")

    if before is not None and after is not None:
        add("total_images_preserved", before.get("images"), after.get("images"),
            before.get("images") == after.get("images"), "after == before",
            "no image may be dropped by the rebuild")
        add("total_boxes_preserved", before.get("boxes"), after.get("boxes"),
            before.get("boxes") == after.get("boxes"), "after == before")
        before_classes = {name: info.get("boxes") for name, info in before.get("overall_class_counts", {}).items()}
        after_classes = {name: info.get("boxes") for name, info in after.get("overall_class_counts", {}).items()}
        add("per_class_box_counts_preserved", before_classes, after_classes,
            before_classes == after_classes, "after == before",
            "class balance must be unchanged; only the split membership moves")
        add("data_quality_issues_zero",
            {k: v for k, v in before.get("data_quality", {}).items() if v},
            {k: v for k, v in after.get("data_quality", {}).items() if v},
            not any(after.get("data_quality", {}).values()), "every issue counter must be 0")
    return checks


def balance_table(metrics: dict[str, Any] | None) -> list[dict[str, Any]]:
    """Train/Valid/Test image and box share plus per-class box share, for the report."""
    if not metrics:
        return []
    rows: list[dict[str, Any]] = []
    total_images = metrics.get("images") or 1
    total_boxes = metrics.get("boxes") or 1
    classes = sorted(metrics.get("overall_class_counts", {}))
    for split in SPLITS:
        split_info = metrics.get("split_counts", {}).get(split, {})
        row: dict[str, Any] = {
            "split": split,
            "images": split_info.get("images"),
            "image_share_percent": round(100 * (split_info.get("images") or 0) / total_images, 3),
            "boxes": split_info.get("boxes"),
            "box_share_percent": round(100 * (split_info.get("boxes") or 0) / total_boxes, 3),
            "class_box_share_percent": {},
        }
        for name in classes:
            info = (split_info.get("classes") or {}).get(name, {})
            row["class_box_share_percent"][name] = info.get("percentage_of_split_boxes")
            row.setdefault("class_images", {})[name] = info.get("images_with_class")
        rows.append(row)
    return rows


def main(argv: Sequence[str] | None = None) -> int:
    parser = argparse.ArgumentParser(
        description="Compare the leakage audit of the current TACO_clean export with a rebuilt split.",
        formatter_class=argparse.ArgumentDefaultsHelpFormatter,
    )
    parser.add_argument("--after-dataset-root", type=Path,
                        help="Rebuilt dataset root (data.yaml + train/valid/test) to audit")
    parser.add_argument("--after-metrics", type=Path,
                        help="Reuse an audit JSON instead of running the audit again")
    parser.add_argument("--annotations-json", type=Path,
                        help="TACO/data/annotations.json required by the audit")
    parser.add_argument("--before-metrics", type=Path, default=BEFORE_METRICS,
                        help="Audit JSON of the current export")
    parser.add_argument("--hash-threshold", type=int, default=4,
                        help="pHash Hamming cutoff in bits (0-64)")
    parser.add_argument("--audit-script", type=Path, default=AUDIT_SCRIPT,
                        help="Path to analyze_training_dataset.py")
    parser.add_argument("--out", type=Path, default=DEFAULT_OUT,
                        help="Where to write the verification JSON")
    args = parser.parse_args(argv)

    before_raw = load_json(args.before_metrics) if args.before_metrics.is_file() else None
    before = extract(before_raw) if before_raw else None

    notes: list[str] = []
    after: dict[str, Any] | None = None
    if args.after_metrics is not None:
        after = extract(load_json(args.after_metrics))
        notes.append(f"after side read from {args.after_metrics}")
    elif args.after_dataset_root is not None:
        after_raw, notes = run_audit(args.after_dataset_root, args.annotations_json,
                                     args.hash_threshold, audit_script=args.audit_script)
        after = extract(after_raw)
        notes.append(f"after side audited from {args.after_dataset_root}")

    checks = build_checks(before, after)
    decided = [check for check in checks if check["pass"] is not None]
    if after is None:
        verdict = "pending_dataset"
        summary = ("The current export's leakage is measured; the rebuilt split was not audited "
                   "in this run, so no after-numbers are reported.")
    elif decided and all(check["pass"] for check in decided):
        verdict = "pass"
        summary = "The rebuilt split shows zero cross-split source-stem groups and zero pHash pairs."
    else:
        verdict = "fail"
        summary = "The rebuilt split still shows cross-split leakage; see the failing checks."

    document = {
        "generated_at": datetime.now(timezone.utc).isoformat(timespec="seconds"),
        "tool": "scripts/analytics/verify_leakage_free_split.py",
        "audit_script": "scripts/analytics/analyze_training_dataset.py",
        "hash_threshold_bits": args.hash_threshold,
        "verdict": verdict,
        "summary": summary,
        "before": before,
        "after": after,
        "checks": checks,
        "class_balance_before": balance_table(before),
        "class_balance_after": balance_table(after),
        "notes": notes + [
            "dHash pairs are reported by the audit as a secondary screen; the split builder groups "
            "on source stem and pHash only, so a non-zero dHash count after the rebuild is expected "
            "and is not source-stem or pHash leakage. Rebuild with --link-hash both to group on dHash too.",
        ],
    }
    args.out.parent.mkdir(parents=True, exist_ok=True)
    args.out.write_text(json.dumps(document, indent=2, ensure_ascii=False), encoding="utf-8")

    print(json.dumps({"verdict": verdict, "out": str(args.out),
                      "checks": [{c["check"]: c["pass"]} for c in checks]}, indent=2))
    if verdict == "pass":
        return 0
    if verdict == "fail":
        return 1
    return 3


if __name__ == "__main__":
    sys.exit(main())
