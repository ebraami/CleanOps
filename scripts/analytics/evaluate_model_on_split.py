#!/usr/bin/env python3
"""Score one YOLO checkpoint on the audited leakage-free CleanOps test split.

Why this exists
---------------
DA-4 measured v1 and two v2 checkpoints with a harness that was never committed,
so PR #44 could ship a checkpoint whose committed metrics (test mAP@50 0.8070)
the file itself did not reproduce (0.0318 on the same 601 images). DA-5B commits
that harness as a script, freezes the promotion gates before the next checkpoint
exists, and adds the confidence-threshold sweep AI-3C needs to set
CONF_THRESHOLD and TAU_DET from measurement instead of habit.

What one run produces
---------------------
* overall and per-class Precision, Recall, AP@50, AP@50-95 on ``--split``;
* a 5x5 + background confusion summary and the top confusion pairs;
* a confidence sweep (default 0.20 ... 0.50) with per-class precision/recall,
  F1, false positives per image and, when ``--background-root`` is supplied, the
  empty-background false-positive rate;
* the pre-registered gates A-E of
  ``docs/analytics/model_comparison_v1_v2-43b603ac.md`` applied against the v1
  baseline, plus one GO / HOLD / NO-GO decision;
* a JSON record and a short Markdown report, both self-describing: weights hash,
  split identity, harness versions, threshold grid and selection rule.

Two run modes
-------------
``reproduction``  the scored checkpoint is the v1 baseline checkpoint itself, so
                  the run checks that the committed v1 numbers are reproducible
                  (tolerance ``--reproduction-tolerance``, default 0.005).
``promotion``     any other checkpoint is judged against the v1 baseline by the
                  gates C/D/E; gates A/B decide whether the numbers may be used
                  at all.

The mode is chosen from the weights hash unless ``--mode`` says otherwise.

Usage
-----
    python scripts/analytics/evaluate_model_on_split.py \
        --weights ai/models/yolov8n_cleanops_best.pt \
        --data TACO_clean_v2 \
        --split test \
        --baseline-json ai/models/metrics.json \
        --out-json docs/analytics/model_evaluation_v1_601_split.json \
        --out-md docs/analytics/model_evaluation_v1_601_split.md

    # promotion run for a candidate checkpoint, with the threshold sweep
    python scripts/analytics/evaluate_model_on_split.py \
        --weights runs/detect/train/weights/best.pt --label v2-run-a \
        --data TACO_clean_v2 --background-root TACO_clean_v2/train/images

Exit codes
----------
The code separates "the harness could not produce a verdict" from "the
checkpoint produced a verdict", because a wrapper that cannot tell a refused
input from a failed gate is a wrapper that hides the failure:

0  GO, or a reproduction that matches the recorded baseline
1  NO-GO: the gates ran and the checkpoint failed them
2  bad arguments or a missing dependency (nothing was measured)
3  unusable dataset: the split tree or its labels cannot be read
4  refused split: not the audited 601-image / 1,621-instance split
5  HOLD: the gates ran but an input they need is missing (gate B evidence)
"""

from __future__ import annotations

import argparse
import hashlib
import json
import math
import os
import sys
import tempfile
import time
from datetime import datetime, timezone
from pathlib import Path
from typing import Any, Iterable, Sequence

REPO_ROOT = Path(__file__).resolve().parents[2]
DEFAULT_BASELINE_JSON = REPO_ROOT / "ai" / "models" / "metrics.json"
DEFAULT_BASELINE_WEIGHTS = REPO_ROOT / "ai" / "models" / "yolov8n_cleanops_best.pt"
DEFAULT_CLASS_MAPPING = REPO_ROOT / "ai" / "class_mapping.json"

# The audited leakage-free split this harness is defined on (DA-4, section 5).
EXPECTED_IMAGES = 601
EXPECTED_INSTANCES = 1621
EXPECTED_MANIFEST_SHA256 = (
    "8462bab73ce84ecfebb8eb213b348d6e922a9a13648852659df03f37b09040b0"
)
# DA-5A shipped the v2 build from this train split; gate B wants that identity.
EXPECTED_V2_FINGERPRINT = (
    "04778364116b1d496c50e634271cbdd0142184fc08d040cb19c480436682ae87"
)
# The bytes of the committed manifest, not just the fingerprint it declares: a
# manifest that declares the right fingerprint but whose content was edited is
# not the manifest this harness was written against.
EXPECTED_V2_MANIFEST_FILE_SHA256 = (
    "439d947c22ba93cdd3f22b96c01b02ae106624f7ff62a8a2ad538c699df1e76b"
)

CLASS_ORDER: tuple[str, ...] = (
    "Plastic",
    "Paper/Cardboard",
    "Glass",
    "Metal",
    "Organic/Trash",
)
BACKGROUND = "background"

# Gate constants, taken verbatim from the pre-registered rules (DA-4 section 8).
COLLATERAL_AP50_TOLERANCE = 0.02
SWEEP_THRESHOLDS: tuple[float, ...] = (0.20, 0.25, 0.30, 0.35, 0.40, 0.45, 0.50)
MATCH_IOU = 0.50

IMAGE_SUFFIXES = {".jpg", ".jpeg", ".png", ".webp", ".bmp"}

EXIT_GO = 0
EXIT_NO_GO = 1
EXIT_USAGE = 2
EXIT_DATASET = 3
EXIT_SPLIT_REFUSED = 4
EXIT_HOLD = 5


# --------------------------------------------------------------------------- #
# Small helpers
# --------------------------------------------------------------------------- #
def sha256_file(path: Path, chunk: int = 1 << 20) -> str:
    """SHA-256 of a file, streamed."""
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for block in iter(lambda: handle.read(chunk), b""):
            digest.update(block)
    return digest.hexdigest()


def utc_now() -> str:
    return datetime.now(timezone.utc).isoformat(timespec="seconds")


def r4(value: float | None) -> float | None:
    """Round for reporting without pretending to more precision than exists."""
    if value is None:
        return None
    return round(float(value), 4)


def load_yaml(path: Path) -> dict[str, Any]:
    import yaml

    with path.open("r", encoding="utf-8") as handle:
        return yaml.safe_load(handle) or {}


def resolve_dataset(data: Path, split: str) -> dict[str, Any]:
    """Resolve ``--data`` (a YOLO data.yaml or a dataset root) into split paths.

    Returns ``{"root", "images_dir", "labels_dir", "names", "yaml"}``. Raises
    ``SystemExit(3)`` when the split tree cannot be found, so a typo never turns
    into an empty evaluation.
    """
    data = data.expanduser()
    names: list[str] = list(CLASS_ORDER)
    yaml_path: Path | None = None

    if data.is_file() and data.suffix in {".yaml", ".yml"}:
        yaml_path = data.resolve()
        cfg = load_yaml(yaml_path)
        raw_names = cfg.get("names")
        if isinstance(raw_names, dict):
            names = [str(raw_names[key]) for key in sorted(raw_names, key=int)]
        elif isinstance(raw_names, list):
            names = [str(item) for item in raw_names]
        root_value = cfg.get("path") or "."
        candidates = [
            Path(str(root_value)).expanduser(),
            (yaml_path.parent / str(root_value)).resolve(),
            (REPO_ROOT / str(root_value)).resolve(),
        ]
        root = next((c for c in candidates if c.is_dir()), candidates[0])
        split_key = {"val": "val", "valid": "val", "valid ": "val"}.get(split, split)
        raw_split = cfg.get(split_key) or cfg.get(split) or f"{split}/images"
        images_rel = str(raw_split)
        images_dir = Path(images_rel)
        if not images_dir.is_absolute():
            images_dir = (root / images_rel).resolve()
        labels_dir = images_dir.parent / "labels"
    else:
        root = data.resolve()
        images_dir = root / split / "images"
        labels_dir = root / split / "labels"
        for yaml_candidate in (root / "data.yaml", root / f"{split}.yaml"):
            if yaml_candidate.is_file():
                yaml_path = yaml_candidate
                break

    if not images_dir.is_dir():
        print(
            f"[dataset] {images_dir} is not a directory: pass --data as a YOLO "
            f"data.yaml or a dataset root that holds {split}/images",
            file=sys.stderr,
        )
        raise SystemExit(EXIT_DATASET)

    return {
        "root": str(root),
        "images_dir": images_dir,
        "labels_dir": labels_dir,
        "names": names,
        "yaml": str(yaml_path) if yaml_path else None,
    }


def label_files(images_dir: Path, labels_dir: Path) -> list[tuple[Path, Path]]:
    """Every (image, label) pair of a split, sorted by image name.

    A missing label file is kept with the path it would have had: for YOLO an
    absent label file is an empty label file, and the counts below treat it that
    way instead of silently dropping the image.
    """
    pairs: list[tuple[Path, Path]] = []
    for image in sorted(images_dir.iterdir()):
        if image.suffix.lower() not in IMAGE_SUFFIXES:
            continue
        pairs.append((image, labels_dir / f"{image.stem}.txt"))
    return pairs


def read_label(path: Path) -> list[tuple[int, float, float, float, float]]:
    """Parse a YOLO label file into ``(class_id, cx, cy, w, h)`` rows."""
    rows: list[tuple[int, float, float, float, float]] = []
    if not path.is_file():
        return rows
    for line in path.read_text(encoding="utf-8", errors="replace").splitlines():
        parts = line.split()
        if len(parts) != 5:
            continue
        try:
            cls = int(float(parts[0]))
            cx, cy, width, height = (float(value) for value in parts[1:])
        except ValueError:
            continue
        rows.append((cls, cx, cy, width, height))
    return rows


def count_split(pairs: Sequence[tuple[Path, Path]], names: Sequence[str]) -> dict[str, Any]:
    """Split identity: images, instances, and the population behind each class."""
    per_class = {name: {"instances": 0, "images": 0} for name in names}
    instances = 0
    empty_images = 0
    for _, label_path in pairs:
        rows = read_label(label_path)
        if not rows:
            empty_images += 1
        seen: set[int] = set()
        for cls, *_ in rows:
            instances += 1
            if 0 <= cls < len(names):
                per_class[names[cls]]["instances"] += 1
                seen.add(cls)
        for cls in seen:
            if 0 <= cls < len(names):
                per_class[names[cls]]["images"] += 1
    return {
        "images": len(pairs),
        "instances": instances,
        "images_without_boxes": empty_images,
        "per_class": per_class,
    }


def find_manifest(dataset: dict[str, Any]) -> dict[str, Any]:
    """Locate the split manifest next to the dataset, if one was built there."""
    root = Path(dataset["root"])
    for name in ("split_manifest.json", "dataset_v2_manifest.json"):
        candidate = root / name
        if candidate.is_file():
            return {
                "path": str(candidate),
                "sha256": sha256_file(candidate),
                "name": name,
            }
    return {}


def manifest_identity(manifest: dict[str, Any]) -> dict[str, Any]:
    """Read the identity a manifest actually carries.

    The audited DA-3/DA-4 split is identified by the SHA-256 of its
    ``split_manifest.json``. The DA-5A v2 build ships
    ``dataset_v2_manifest.json``, whose own identity is the
    ``dataset_fingerprint`` field (a hash over every emitted image and label
    hash); the file hash of that manifest is a different value and comparing it
    to the DA-4 constant would fail a correct build.
    """
    info: dict[str, Any] = {"name": manifest.get("name"), "path": manifest.get("path")}
    payload: dict[str, Any] = {}
    if manifest.get("path"):
        try:
            payload = json.loads(Path(manifest["path"]).read_text(encoding="utf-8"))
        except Exception as exc:  # noqa: BLE001
            info["read_error"] = f"{type(exc).__name__}: {exc}"
    if info["name"] == "split_manifest.json":
        info["kind"] = "split_manifest"
        info["identity"] = manifest.get("sha256")
        info["expected"] = EXPECTED_MANIFEST_SHA256
        info["identity_matches"] = info["identity"] == EXPECTED_MANIFEST_SHA256
        info["file_sha256_matches"] = info["identity_matches"]
    elif info["name"] == "dataset_v2_manifest.json":
        info["kind"] = "dataset_v2_manifest"
        info["identity"] = payload.get("dataset_fingerprint")
        info["expected"] = EXPECTED_V2_FINGERPRINT
        info["identity_matches"] = info["identity"] == EXPECTED_V2_FINGERPRINT
        info["file_sha256"] = manifest.get("sha256")
        info["file_sha256_expected"] = EXPECTED_V2_MANIFEST_FILE_SHA256
        info["file_sha256_matches"] = manifest.get("sha256") == EXPECTED_V2_MANIFEST_FILE_SHA256
    else:
        info["kind"] = "none"
        info["identity_matches"] = False
    info["payload"] = payload
    return info


def verify_split_content(
    pairs: Sequence[tuple[Path, Path]], manifest_payload: dict[str, Any], split: str
) -> dict[str, Any]:
    """Check every image in the split against the manifest's per-file hashes.

    Counting images is not identity: a different 601 images with the same box
    total would pass a count check. Where the manifest carries per-file SHA-256
    values, each file is hashed and compared.
    """
    files = ((manifest_payload.get("splits") or {}).get(split) or {}).get("files") or []
    expected = {entry["name"]: entry.get("sha256") for entry in files if "name" in entry}
    if not expected:
        return {"available": False, "reason": "the manifest carries no per-file hashes for this split"}
    matched = 0
    mismatched: list[str] = []
    for image, _ in pairs:
        wanted = expected.get(image.name)
        if wanted is None:
            mismatched.append(f"{image.name} (not listed in the manifest)")
            continue
        if sha256_file(image) == wanted:
            matched += 1
        else:
            mismatched.append(image.name)
    unlisted_manifest_files = len(expected) - (len(pairs) - len([m for m in mismatched if "not listed" in m]))
    return {
        "available": True,
        "matched": matched,
        "mismatched": len(mismatched),
        "mismatched_sample": mismatched[:5],
        "manifest_files": len(expected),
        "split_files": len(pairs),
        "unlisted_manifest_files": max(0, unlisted_manifest_files),
        "passed": not mismatched and len(expected) == len(pairs),
    }


def label_digest(pairs: Sequence[tuple[Path, Path]]) -> str:
    """Deterministic digest over the label bytes of one split.

    Sorted ``<label file name>:<sha256 of its bytes>`` lines, hashed once. Same
    files, same digest; one changed coordinate changes it. This is what a pinned
    value can be compared against, because it is derived from the files on disk
    rather than from a record that was true at some earlier time.
    """
    lines = []
    for _, label_path in pairs:
        digest = sha256_file(label_path) if label_path.is_file() else "missing"
        lines.append(f"{label_path.name}:{digest}")
    return hashlib.sha256("\n".join(sorted(lines)).encode("utf-8")).hexdigest()


def check_label_evidence(manifest: dict[str, Any], verification_path: str | None) -> dict[str, Any]:
    """Can the trusted evidence establish that the labels are the audited ones?

    The DA-5A manifest carries per-file hashes for images only; the labels are
    covered by the build fingerprint and by the verifier that re-derived the
    leakage proof from the emitted files. Without one of those, label identity
    cannot be established, and gate A fails closed rather than assuming it.
    """
    files = ((manifest.get("payload") or {}).get("splits") or {})
    label_hashes = any(
        "label_sha256" in entry
        for split in files.values()
        for entry in (split.get("files") or [])
    )
    if label_hashes:
        return {"available": True, "source": "per-file label hashes in the manifest"}

    if not verification_path:
        return {
            "available": False,
            "reason": (
                "the manifest has no per-file label hashes and no dataset verification "
                "record was supplied (--dataset-verification)"
            ),
        }
    path = Path(verification_path).expanduser()
    if not path.is_file():
        return {"available": False, "reason": f"{path} does not exist"}
    try:
        payload = json.loads(path.read_text(encoding="utf-8"))
    except Exception as exc:  # noqa: BLE001
        return {"available": False, "reason": f"{path} is not readable JSON: {exc}"}

    # The build record binds to the manifest's own recorded hash, not to the
    # bytes of the committed copy: a reformatted copy hashes differently while
    # still being the same manifest. Both are accepted, the internal one first.
    internal = (manifest.get("payload") or {}).get("manifest_sha256")
    file_sha = sha256_file(Path(manifest["path"])) if manifest.get("path") else None
    recorded = payload.get("manifest_sha256")
    bound = bool(recorded) and recorded in {internal, file_sha}
    passed = bool(payload.get("passed"))
    return {
        "available": True,
        "source": Path(path).name,
        "sha256": sha256_file(path),
        "manifest_bound": bound,
        "manifest_hash_source": "internal manifest_sha256" if recorded == internal else "file hash",
        "verification_passed": passed,
        "label_problem_count": payload.get("label_problem_count"),
        "passed": bool(bound and passed),
        "reason": (
            "verification record binds to this manifest and passed"
            if bound and passed
            else "verification record does not bind to this manifest or did not pass"
        ),
    }


def load_baseline(path: Path) -> dict[str, Any]:
    """Read the v1 baseline from ``ai/models/metrics.json`` or a prior run JSON."""
    if not path.is_file():
        print(f"[baseline] {path} does not exist", file=sys.stderr)
        raise SystemExit(EXIT_USAGE)
    raw = json.loads(path.read_text(encoding="utf-8"))

    block = None
    for key in ("test_leakage_free_601", "test_601", "metrics"):
        if isinstance(raw.get(key), dict):
            block = raw[key]
            break
    if block is None and {"map50", "map50_95"} <= set(raw):
        block = raw
    if block is None:
        print(
            f"[baseline] {path} has no test_leakage_free_601 block: expected the "
            "v1 audited record or an --out-json from this script",
            file=sys.stderr,
        )
        raise SystemExit(EXIT_USAGE)

    def pick(*keys: str) -> float:
        for key in keys:
            value = block.get(key)
            if value is not None:
                return float(value)
        return 0.0

    per_class = block.get("ap50_per_class") or {
        name: (block.get("per_class", {}).get(name, {}) or {}).get("ap50", 0.0)
        for name in CLASS_ORDER
    }
    return {
        "path": str(path),
        "version": raw.get("version") or raw.get("label") or "unknown",
        "weights_sha256": block.get("weights_sha256") or raw.get("weights_sha256"),
        "images": block.get("images"),
        "instances": block.get("instances"),
        "map50": pick("map50", "mAP50"),
        "map50_95": pick("map50_95", "mAP50-95"),
        "precision": pick("precision"),
        "recall": pick("recall"),
        "ap50_per_class": {name: float(per_class.get(name) or 0.0) for name in CLASS_ORDER},
    }


def checkpoint_metadata(weights: Path) -> dict[str, Any]:
    """Training provenance carried inside the checkpoint, when readable."""
    meta: dict[str, Any] = {"sha256": sha256_file(weights), "bytes": weights.stat().st_size}
    try:
        import torch

        ckpt = torch.load(weights, map_location="cpu", weights_only=False)
        args = ckpt.get("train_args") or {}
        meta.update(
            {
                "date": ckpt.get("date"),
                "version": ckpt.get("version"),
                "epochs": ckpt.get("epoch"),
                "train_data": args.get("data"),
                "train_imgsz": args.get("imgsz"),
                "train_epochs": args.get("epochs"),
                "train_seed": args.get("seed"),
                "train_model": args.get("model"),
            }
        )
    except Exception as exc:  # noqa: BLE001 - provenance is optional, never fatal
        meta["read_error"] = f"{type(exc).__name__}: {exc}"
    return meta


# --------------------------------------------------------------------------- #
# Evaluation: official metrics, then one prediction pass reused by the sweep
# --------------------------------------------------------------------------- #
def require_ultralytics():
    try:
        import ultralytics  # noqa: F401
        import torch  # noqa: F401
    except ImportError as exc:
        print(
            "[deps] this script needs ultralytics and torch: pip install ultralytics "
            f"(torch is pulled in). Import error: {exc}",
            file=sys.stderr,
        )
        raise SystemExit(EXIT_USAGE) from exc
    import ultralytics
    import torch

    return ultralytics, torch


def write_eval_yaml(dataset: dict[str, Any], split: str, names: Sequence[str]) -> Path:
    """Write a data.yaml that points at exactly the split this run counted.

    The harness must load the same files it measured, so the yaml is generated
    from the resolved paths rather than trusting the dataset's own yaml to agree
    with them (the committed cleanops_data.yaml points at a directory that is not
    in the repository).
    """
    import yaml

    root = Path(dataset["root"])
    images_dir = Path(dataset["images_dir"])
    # Absolute paths on purpose: ultralytics only re-roots the train/val/test
    # keys against "path", so a "valid" key left relative would be resolved
    # against the current working directory instead of the dataset.
    absolute = str(images_dir.resolve())
    payload = {
        "path": str(root),
        "train": absolute,
        "val": absolute,
        "valid": absolute,
        "test": absolute,
        "nc": len(names),
        "names": {index: name for index, name in enumerate(names)},
    }
    path = Path(tempfile.mkdtemp(prefix="da5b-data-")) / "data.yaml"
    path.write_text(yaml.safe_dump(payload, sort_keys=False), encoding="utf-8")
    return path


def run_validation(
    weights: Path,
    dataset: dict[str, Any],
    split: str,
    imgsz: int,
    batch: int,
    device: str,
    conf: float,
    iou: float,
    names: Sequence[str],
) -> dict[str, Any]:
    """Official ultralytics evaluation: the AP numbers this project reports."""
    from ultralytics import YOLO

    data_arg = str(write_eval_yaml(dataset, split, names))
    project = tempfile.mkdtemp(prefix="da5b-val-")
    model = YOLO(str(weights))
    metrics = model.val(
        data=data_arg,
        split=split,
        imgsz=imgsz,
        batch=batch,
        device=device,
        conf=conf,
        iou=iou,
        plots=False,
        save_json=False,
        verbose=False,
        project=project,
        name="val",
        exist_ok=True,
    )

    box = metrics.box
    present = [int(index) for index in getattr(box, "ap_class_index", [])]
    per_class: dict[str, dict[str, float]] = {}
    for position, class_index in enumerate(present):
        name = names[class_index] if class_index < len(names) else f"class_{class_index}"
        per_class[name] = {
            "precision": r4(box.p[position]),
            "recall": r4(box.r[position]),
            "ap50": r4(box.ap50[position]),
            "ap50_95": r4(box.ap[position]),
        }
    for name in names:
        per_class.setdefault(name, {"precision": 0.0, "recall": 0.0, "ap50": 0.0, "ap50_95": 0.0})

    return {
        "map50": r4(box.map50),
        "map50_95": r4(box.map),
        "precision": r4(box.mp),
        "recall": r4(box.mr),
        "ap50_per_class": {name: per_class[name]["ap50"] for name in names},
        "per_class": per_class,
        "speed_ms_per_image": r4(getattr(metrics, "speed", {}).get("inference")),
    }


def run_predictions(
    weights: Path,
    pairs: Sequence[tuple[Path, Path]],
    imgsz: int,
    batch: int,
    device: str,
    iou: float,
    conf_floor: float = 0.001,
) -> list[dict[str, Any]]:
    """One inference pass over the split, kept at the lowest confidence.

    Everything the sweep and the confusion audit need is derived from this pass,
    so the seven operating points cost one inference run, not seven.
    """
    from ultralytics import YOLO

    model = YOLO(str(weights))
    images = [str(image) for image, _ in pairs]
    results: list[dict[str, Any]] = []
    # Chunked on purpose: a single 600-image list makes ultralytics hold every
    # decoded frame at once, which is enough to be killed on a small CPU host.
    chunk_size = max(batch, 32)
    for start in range(0, len(images), chunk_size):
        chunk = images[start : start + chunk_size]
        stream = model.predict(
            source=chunk,
            imgsz=imgsz,
            batch=batch,
            device=device,
            conf=conf_floor,
            iou=iou,
            stream=True,
            verbose=False,
        )
        for result in stream:
            boxes = getattr(result, "boxes", None)
            if boxes is None or len(boxes) == 0:
                results.append({"detections": []})
                continue
            xyxy = boxes.xyxy.cpu().numpy()
            conf = boxes.conf.cpu().numpy()
            cls = boxes.cls.cpu().numpy().astype(int)
            results.append(
                {
                    "detections": [
                        {
                            "cls": int(cls[i]),
                            "conf": float(conf[i]),
                            "box": [float(value) for value in xyxy[i]],
                        }
                        for i in range(len(conf))
                    ]
                }
            )
        del stream
    if len(results) != len(images):
        print(
            f"[predictions] {len(results)} results for {len(images)} images: the pass "
            "lost images, so no number from it is trustworthy",
            file=sys.stderr,
        )
        raise SystemExit(EXIT_DATASET)
    return results


def iou_xyxy(a: Sequence[float], b: Sequence[float]) -> float:
    x1 = max(a[0], b[0])
    y1 = max(a[1], b[1])
    x2 = min(a[2], b[2])
    y2 = min(a[3], b[3])
    inter = max(0.0, x2 - x1) * max(0.0, y2 - y1)
    if inter <= 0.0:
        return 0.0
    area_a = max(0.0, a[2] - a[0]) * max(0.0, a[3] - a[1])
    area_b = max(0.0, b[2] - b[0]) * max(0.0, b[3] - b[1])
    union = area_a + area_b - inter
    return inter / union if union > 0 else 0.0


def gt_boxes(pairs: Sequence[tuple[Path, Path]], names: Sequence[str]) -> list[list[dict[str, Any]]]:
    """Ground truth in pixels, read from the label files of the same split."""
    from PIL import Image

    per_image: list[list[dict[str, Any]]] = []
    for image_path, label_path in pairs:
        with Image.open(image_path) as handle:
            width, height = handle.size
        boxes = []
        for cls, cx, cy, box_w, box_h in read_label(label_path):
            if not (0 <= cls < len(names)):
                continue
            boxes.append(
                {
                    "cls": cls,
                    "box": [
                        (cx - box_w / 2) * width,
                        (cy - box_h / 2) * height,
                        (cx + box_w / 2) * width,
                        (cy + box_h / 2) * height,
                    ],
                }
            )
        per_image.append(boxes)
    return per_image


def match_image(
    gts: Sequence[dict[str, Any]], detections: Sequence[dict[str, Any]]
) -> dict[str, Any]:
    """Greedy IoU matching for one image at one confidence threshold.

    Class-aware matching gives the TP/FP/FN behind precision and recall.
    Class-agnostic matching gives the confusion pairs: a box that lands on an
    object of another class is a confusion, not a clean miss.
    """
    ordered = sorted(detections, key=lambda d: -d["conf"])
    tp = fp = 0
    matched_gt: set[int] = set()
    for det in ordered:
        best_index, best_iou = -1, MATCH_IOU
        for index, gt in enumerate(gts):
            if index in matched_gt or gt["cls"] != det["cls"]:
                continue
            value = iou_xyxy(det["box"], gt["box"])
            if value >= best_iou:
                best_index, best_iou = index, value
        if best_index >= 0:
            matched_gt.add(best_index)
            tp += 1
        else:
            fp += 1
    fn = len(gts) - len(matched_gt)

    pairs: list[tuple[int, int]] = []
    used_pred: set[int] = set()
    for index, gt in enumerate(gts):
        best_pred, best_iou = -1, MATCH_IOU
        for position, det in enumerate(ordered):
            if position in used_pred:
                continue
            value = iou_xyxy(det["box"], gt["box"])
            if value >= best_iou:
                best_pred, best_iou = position, value
        if best_pred >= 0:
            used_pred.add(best_pred)
            pairs.append((gt["cls"], ordered[best_pred]["cls"]))
        else:
            pairs.append((gt["cls"], -1))
    for position, det in enumerate(ordered):
        if position not in used_pred:
            pairs.append((-1, det["cls"]))

    return {"tp": tp, "fp": fp, "fn": fn, "pairs": pairs, "detections": len(ordered)}


def sweep(
    predictions: Sequence[dict[str, Any]],
    ground_truth: Sequence[Sequence[dict[str, Any]]],
    names: Sequence[str],
    thresholds: Sequence[float],
) -> list[dict[str, Any]]:
    """Precision/recall/F1 per class at every confidence threshold."""
    rows: list[dict[str, Any]] = []
    for threshold in thresholds:
        per_class = {
            name: {"tp": 0, "fp": 0, "fn": 0} for name in names
        }
        confusion: dict[tuple[int, int], int] = {}
        images_with_fp = 0
        total_fp = 0
        for index, (image_pred, gts) in enumerate(zip(predictions, ground_truth)):
            kept = [d for d in image_pred["detections"] if d["conf"] >= threshold]
            outcome = match_image(gts, kept)
            total_fp += outcome["fp"]
            if outcome["fp"]:
                images_with_fp += 1
            # per-class TP/FP/FN from the class-aware pass
            ordered = sorted(kept, key=lambda d: -d["conf"])
            matched_gt: set[int] = set()
            for det in ordered:
                best_index, best_iou = -1, MATCH_IOU
                for position, gt in enumerate(gts):
                    if position in matched_gt or gt["cls"] != det["cls"]:
                        continue
                    value = iou_xyxy(det["box"], gt["box"])
                    if value >= best_iou:
                        best_index, best_iou = position, value
                if best_index >= 0:
                    matched_gt.add(best_index)
                    per_class[names[det["cls"]]]["tp"] += 1
                else:
                    per_class[names[det["cls"]]]["fp"] += 1
            for position, gt in enumerate(gts):
                if position not in matched_gt:
                    per_class[names[gt["cls"]]]["fn"] += 1
            for gt_cls, pred_cls in outcome["pairs"]:
                key = (gt_cls, pred_cls)
                confusion[key] = confusion.get(key, 0) + 1
        classes: dict[str, dict[str, float]] = {}
        macro_precision: list[float] = []
        macro_recall: list[float] = []
        macro_f1: list[float] = []
        for name in names:
            stats = per_class[name]
            tp, fp, fn = stats["tp"], stats["fp"], stats["fn"]
            precision = tp / (tp + fp) if tp + fp else 0.0
            recall = tp / (tp + fn) if tp + fn else 0.0
            f1 = 2 * precision * recall / (precision + recall) if precision + recall else 0.0
            classes[name] = {
                "tp": tp,
                "fp": fp,
                "fn": fn,
                "precision": r4(precision),
                "recall": r4(recall),
                "f1": r4(f1),
            }
            macro_precision.append(precision)
            macro_recall.append(recall)
            macro_f1.append(f1)
        tp_total = sum(stats["tp"] for stats in per_class.values())
        fn_total = sum(stats["fn"] for stats in per_class.values())
        micro_precision = tp_total / (tp_total + total_fp) if tp_total + total_fp else 0.0
        micro_recall = tp_total / (tp_total + fn_total) if tp_total + fn_total else 0.0
        micro_f1 = (
            2 * micro_precision * micro_recall / (micro_precision + micro_recall)
            if micro_precision + micro_recall
            else 0.0
        )
        rows.append(
            {
                "threshold": round(threshold, 4),
                "precision": r4(sum(macro_precision) / len(names)),
                "recall": r4(sum(macro_recall) / len(names)),
                "f1": r4(sum(macro_f1) / len(names)),
                "micro_precision": r4(micro_precision),
                "micro_recall": r4(micro_recall),
                "micro_f1": r4(micro_f1),
                "tp": tp_total,
                "fp": total_fp,
                "fn": fn_total,
                "images_with_false_positives": images_with_fp,
                "images": len(predictions),
                "false_positives_per_image": r4(total_fp / len(predictions) if predictions else 0.0),
                "per_class": classes,
                "confusion_pairs": confusion_pairs(confusion, names, limit=8),
            }
        )
    return rows


def confusion_pairs(
    counts: dict[tuple[int, int], int], names: Sequence[str], limit: int = 10
) -> list[dict[str, Any]]:
    """Top off-diagonal confusion pairs, plus background false positives/negatives."""
    labelled: list[dict[str, Any]] = []
    for (gt_cls, pred_cls), count in counts.items():
        if gt_cls == pred_cls:
            continue
        labelled.append(
            {
                "ground_truth": BACKGROUND if gt_cls < 0 else names[gt_cls],
                "predicted": BACKGROUND if pred_cls < 0 else names[pred_cls],
                "count": count,
            }
        )
    labelled.sort(key=lambda item: -item["count"])
    return labelled[:limit]


def confusion_matrix(
    counts: dict[tuple[int, int], int], names: Sequence[str]
) -> dict[str, Any]:
    """5x5 + background matrix: rows are ground truth, columns are predicted."""
    labels = list(names) + [BACKGROUND]
    matrix = [[0 for _ in labels] for _ in labels]
    for (gt_cls, pred_cls), count in counts.items():
        row = len(names) if gt_cls < 0 else gt_cls
        column = len(names) if pred_cls < 0 else pred_cls
        matrix[row][column] += count
    return {"labels": labels, "matrix": matrix}


def background_false_positives(
    weights: Path,
    background_dir: Path,
    imgsz: int,
    batch: int,
    device: str,
    iou: float,
    thresholds: Sequence[float],
    args_note: str = "",
) -> dict[str, Any]:
    """Detections on images that hold no object: the false-positive floor.

    On the DA-5A build these files are 40% crops cut from bbox-free regions of
    train images, written with empty labels. They are background crops, not
    photographs of empty streets, and the report says so.
    """
    images = sorted(
        path for path in background_dir.iterdir() if path.suffix.lower() in IMAGE_SUFFIXES
    )
    if not images:
        return {"images": 0, "note": f"no images in {background_dir}"}
    pairs = [(image, background_dir.parent / "labels" / f"{image.stem}.txt") for image in images]
    predictions = run_predictions(weights, pairs, imgsz, batch, device, iou)
    rows = []
    for threshold in thresholds:
        totals = [sum(1 for d in pred["detections"] if d["conf"] >= threshold) for pred in predictions]
        rows.append(
            {
                "threshold": round(threshold, 4),
                "detections": sum(totals),
                "detections_per_image": r4(sum(totals) / len(totals)),
                "images_with_a_detection": sum(1 for value in totals if value),
                "images_with_a_detection_share": r4(
                    sum(1 for value in totals if value) / len(totals)
                ),
            }
        )
    return {
        "images": len(images),
        "source": "<BACKGROUND_ROOT>",
        "provenance": args_note,
        "note": (
            "background images hold no ground-truth boxes. On the DA-5A v2 build they "
            "are the 150 hard-negative crops cut from bbox-free regions of train "
            "images; they are background crops either way, not photographs of empty "
            "streets, so this is a false-positive floor and not street behaviour."
        ),
        "rows": rows,
    }


# --------------------------------------------------------------------------- #
# Pre-registered gates (DA-4 section 8) and the decision they produce
# --------------------------------------------------------------------------- #
def collect_training_evidence(
    checkpoint: dict[str, Any],
    manifest: dict[str, Any],
    claimed_fingerprint: str | None,
    record_path: str | None,
) -> dict[str, Any]:
    """Gate B evidence: does an artefact bind this checkpoint to this dataset?

    A fingerprint typed on the command line is a claim, not evidence. The gate
    passes only when a training record exists, is hashed into the record, and
    carries the same fingerprint as the dataset manifest being evaluated. The
    checkpoint's own ``train_args.data`` is reported alongside it because it is
    useful, but a path string inside a checkpoint cannot prove which pixel set
    trained it either.
    """
    dataset_fingerprint = (
        manifest.get("identity") if manifest.get("kind") == "dataset_v2_manifest" else None
    )
    evidence: dict[str, Any] = {
        "claimed_fingerprint": claimed_fingerprint,
        "dataset_manifest_kind": manifest.get("kind"),
        "dataset_fingerprint": dataset_fingerprint,
        "checkpoint_train_data": checkpoint.get("train_data"),
    }

    weights_sha = str(checkpoint.get("sha256") or "")
    record: dict[str, Any] | None = None
    if record_path:
        path = Path(record_path).expanduser()
        if not path.is_file():
            evidence.update(
                verdict="NOT VERIFIED",
                note=f"the training record {path} does not exist, so nothing binds the checkpoint to the data",
            )
            return evidence
        text = path.read_text(encoding="utf-8", errors="replace")
        record = {
            "path": str(path),
            "sha256": sha256_file(path),
            "bytes": path.stat().st_size,
            "contains_fingerprint": bool(claimed_fingerprint and claimed_fingerprint in text),
            "contains_checkpoint_sha256": bool(weights_sha and weights_sha in text),
        }
        evidence["training_record"] = record

    if not claimed_fingerprint:
        evidence.update(
            verdict="NOT VERIFIED",
            note=(
                "no dataset fingerprint was supplied, so the training provenance cannot be "
                "checked; pass --train-fingerprint with --training-record"
            ),
        )
        return evidence

    if dataset_fingerprint and dataset_fingerprint != claimed_fingerprint:
        evidence.update(
            verdict="FAIL",
            note=(
                "the claimed fingerprint does not match the manifest of the dataset being "
                f"evaluated ({dataset_fingerprint})"
            ),
        )
        return evidence

    if (
        record
        and record["contains_fingerprint"]
        and record["contains_checkpoint_sha256"]
        and dataset_fingerprint == claimed_fingerprint
    ):
        evidence.update(
            verdict="PASS",
            note=(
                f"training record {record['path']} (sha256 {record['sha256'][:12]}...) carries "
                "both the evaluated checkpoint SHA-256 and the fingerprint of the dataset "
                "manifest under evaluation"
            ),
        )
        return evidence

    reasons = []
    if record is None:
        reasons.append("no --training-record artefact was supplied")
    else:
        if not record["contains_fingerprint"]:
            reasons.append("the training record does not mention the claimed fingerprint")
        if not record["contains_checkpoint_sha256"]:
            reasons.append(
                "the training record does not name this checkpoint's SHA-256, so it could "
                "belong to another run"
            )
    if dataset_fingerprint != claimed_fingerprint:
        reasons.append("the evaluated dataset manifest does not carry the claimed fingerprint")
    evidence.update(
        verdict="NOT VERIFIED",
        note="; ".join(reasons) + " (the checkpoint's own train_args.data alone is not proof)",
    )
    return evidence


def evaluate_gates(
    metrics: dict[str, Any],
    baseline: dict[str, Any],
    counts: dict[str, Any],
    names: Sequence[str],
    manifest: dict[str, Any],
    content: dict[str, Any],
    checkpoint: dict[str, Any],
    mode: str,
    expected_images: int,
    expected_instances: int,
    tolerance: float,
    training_evidence: dict[str, Any],
) -> tuple[dict[str, Any], str]:
    """Apply gates A-E and return ``(gates, decision)``.

    Gate A is identity, not arithmetic: the manifest must be the trusted one and
    every image in the split must hash to the manifest value for that file.
    Gate B is evidence, not a claim: a dataset fingerprint typed on the command
    line proves nothing on its own, so it has to be corroborated by an artefact
    (a training record that carries the same fingerprint, or a checkpoint whose
    own ``train_args.data`` names the dataset being evaluated).

    The decision rule is the one written in the audit before any v2 number
    existed: GO needs A and B, needs E, and needs at least one of C or D to pass
    while the other does not regress; NO-GO when A, B or E fails; HOLD while an
    input is missing.
    """
    names_match = list(names) == list(CLASS_ORDER)
    identity_ok = manifest.get("identity_matches", False)
    content_ok = content.get("passed", False)
    counts_ok = (
        counts["images"] == expected_images and counts["instances"] == expected_instances
    )
    labels_ok = bool(content.get("labels_verified"))
    identity_ok = identity_ok and bool(manifest.get("file_sha256_matches", True))
    if not (counts_ok and names_match and identity_ok and content_ok):
        gate_a = "FAIL"
    elif not labels_ok:
        gate_a = "NOT VERIFIED"
    else:
        gate_a = "PASS"
    gate_a_note = (
        f"{counts['images']} images / {counts['instances']} instances; "
        f"manifest {manifest.get('name')} identity "
        f"{str(manifest.get('identity'))[:12]}... "
        f"{'matches' if identity_ok else 'does not match'} the trusted value; per-file image hashes "
        + (
            f"{content.get('matched')} matched, {content.get('mismatched')} mismatched"
            if content.get("available")
            else "not available in this manifest"
        )
        + "; labels "
        + (
            f"covered ({content.get('labels_source')})"
            if labels_ok
            else f"NOT covered ({content.get('labels_reason')})"
        )
    )

    per_class = metrics["per_class"]
    deltas = {
        name: (per_class[name]["ap50"] or 0.0) - baseline["ap50_per_class"][name]
        for name in CLASS_ORDER
    }
    overall_delta = (metrics["map50"] or 0.0) - baseline["map50"]

    if mode == "reproduction":
        reproduction_failures = {
            key: round((metrics[key] or 0.0) - baseline[key], 4)
            for key in ("map50", "map50_95", "precision", "recall")
            if abs((metrics[key] or 0.0) - baseline[key]) > tolerance
        }
        gates = {
            "A_comparability": {"verdict": gate_a, "note": gate_a_note},
            "B_leakage": {"verdict": "NOT APPLICABLE", "note": "reproduction of the v1 baseline"},
            "C_glass": {"verdict": "NOT APPLICABLE", "note": "reproduction run"},
            "D_organic": {"verdict": "NOT APPLICABLE", "note": "reproduction run"},
            "E_collateral": {"verdict": "NOT APPLICABLE", "note": "reproduction run"},
            "reproduction": {
                "verdict": "PASS" if not reproduction_failures else "FAIL",
                "tolerance": tolerance,
                "deltas": {
                    key: round((metrics[key] or 0.0) - baseline[key], 4)
                    for key in ("map50", "map50_95", "precision", "recall")
                },
                "out_of_tolerance": reproduction_failures,
            },
        }
        if gate_a == "PASS" and not reproduction_failures:
            decision = "PASS"
        elif gate_a == "NOT VERIFIED" and not reproduction_failures:
            decision = "HOLD"
        else:
            decision = "FAIL"
        return gates, decision

    # ---- gate B: auditable training provenance ----
    evidence = training_evidence
    if evidence.get("verdict") == "PASS":
        gate_b = "PASS"
    elif evidence.get("verdict") == "FAIL":
        gate_b = "FAIL"
    else:
        gate_b = "NOT VERIFIED"
    gate_b_note = evidence.get("note", "")

    glass = per_class["Glass"]
    gate_c = "PASS" if (glass["ap50"] or 0.0) > 0 and (glass["recall"] or 0.0) > 0 else "FAIL"
    organic = per_class["Organic/Trash"]["ap50"] or 0.0
    gate_d = "PASS" if organic >= baseline["ap50_per_class"]["Organic/Trash"] else "FAIL"

    collateral = {name: round(value, 4) for name, value in deltas.items()}
    gate_e_pass = overall_delta >= 0 and all(
        value >= -COLLATERAL_AP50_TOLERANCE for value in deltas.values()
    )

    # "without the other regressing" (audit section 8) is read literally: the
    # class behind the non-passing gate may not decline from its own v1 value at
    # all. The 0.02 AP@50 tolerance belongs to gate E, which names it; it is not
    # borrowed here. The only slack is floating-point rounding at the fourth
    # decimal the report carries.
    no_regression_epsilon = 5e-5
    glass_no_regression = deltas["Glass"] >= -no_regression_epsilon
    organic_no_regression = deltas["Organic/Trash"] >= -no_regression_epsilon
    improvement_pass = (gate_c == "PASS" and organic_no_regression) or (
        gate_d == "PASS" and glass_no_regression
    )

    gates = {
        "A_comparability": {"verdict": gate_a, "note": gate_a_note},
        "B_leakage": {"verdict": gate_b, "note": gate_b_note},
        "C_glass": {
            "verdict": gate_c,
            "note": (
                f"Glass AP@50 {glass['ap50']} and recall {glass['recall']} on "
                f"{counts['per_class'].get('Glass', {}).get('instances', 0)} boxes; "
                "a small sample, so this gate is deliberately weak"
            ),
        },
        "D_organic": {
            "verdict": gate_d,
            "note": (
                f"Organic/Trash AP@50 {organic} against the v1 baseline "
                f"{baseline['ap50_per_class']['Organic/Trash']}"
            ),
        },
        "E_collateral": {
            "verdict": "PASS" if gate_e_pass else "FAIL",
            "note": (
                f"overall mAP@50 delta {round(overall_delta, 4)}; per-class AP@50 "
                f"deltas {collateral}; tolerance {COLLATERAL_AP50_TOLERANCE}"
            ),
            "per_class_ap50_delta": collateral,
        },
        "improvement_path": {
            "verdict": "PASS" if improvement_pass else "FAIL",
            "note": (
                "at least one of C/D passes while the other shows no decline from its own "
                "v1 AP@50 (epsilon 5e-5 for rounding): Glass delta "
                f"{round(deltas['Glass'], 4)}, Organic/Trash delta "
                f"{round(deltas['Organic/Trash'], 4)}"
            ),
        },
    }

    if gate_a == "FAIL" or gate_b == "FAIL" or not gate_e_pass:
        decision = "NO-GO"
    elif gate_a == "NOT VERIFIED":
        decision = "HOLD"
    elif gate_b != "PASS":
        decision = "HOLD"
    elif improvement_pass:
        decision = "GO"
    else:
        decision = "NO-GO"
    return gates, decision


# --------------------------------------------------------------------------- #
# Reports
# --------------------------------------------------------------------------- #
def render_markdown(record: dict[str, Any]) -> str:
    """A short, self-describing report: what was measured, on what, and the verdict."""
    metrics = record["metrics"]
    baseline = record["baseline"]
    counts = record["split"]
    gates = record["gates"]
    lines: list[str] = []
    add = lines.append

    add(f"# Model evaluation on the {record['split_name']} split: {record['label']}")
    add("")
    add(f"**Task:** DA-5B (Package 09, Sprint 4) - reproducible v1 vs v2 evaluation gate")
    add(f"**Run at:** {record['run_at']}  ")
    add(f"**Weights:** `{record['weights']['path']}`  ")
    add(f"**Weights SHA-256:** `{record['weights']['sha256']}`  ")
    add(f"**Verdict:** **{record['decision']}** ({record['mode']} run)")
    add("")
    add("## 1. What this run measured")
    add("")
    add(
        f"One checkpoint scored on the `{record['split_name']}` split of "
        f"`{record['dataset']['root']}`: {counts['images']} images, "
        f"{counts['instances']} ground-truth boxes, "
        f"{counts['per_class'].get('Glass', {}).get('instances', 0)} of them Glass in "
        f"{counts['per_class'].get('Glass', {}).get('images', 0)} images. The harness is "
        f"ultralytics {record['harness']['ultralytics']} / torch "
        f"{record['harness']['torch']}, imgsz {record['harness']['imgsz']}, batch "
        f"{record['harness']['batch']}, device {record['harness']['device']}, "
        f"conf {record['harness']['conf']}, NMS IoU {record['harness']['iou']}."
    )
    add("")
    add("## 2. Overall and per-class result")
    add("")
    add("| Metric | This run | v1 baseline | Delta |")
    add("|---|---:|---:|---:|")
    for key, label in (
        ("map50", "mAP@50"),
        ("map50_95", "mAP@50-95"),
        ("precision", "Precision"),
        ("recall", "Recall"),
    ):
        value = metrics[key]
        base = baseline[key]
        add(f"| {label} | {value} | {round(base, 4)} | {round((value or 0) - base, 4)} |")
    add("")
    add("| Class | Instances | Precision | Recall | AP@50 | AP@50-95 | v1 AP@50 | Delta |")
    add("|---|---:|---:|---:|---:|---:|---:|---:|")
    for name in CLASS_ORDER:
        row = metrics["per_class"][name]
        instances = counts["per_class"].get(name, {}).get("instances", 0)
        base = baseline["ap50_per_class"][name]
        add(
            f"| {name} | {instances} | {row['precision']} | {row['recall']} | "
            f"{row['ap50']} | {row['ap50_95']} | {round(base, 4)} | "
            f"{round((row['ap50'] or 0) - base, 4)} |"
        )
    add("")
    add("## 3. Confusion summary")
    add("")
    add(
        "Rows are ground truth, columns are predictions, at confidence "
        f"{record.get('confusion_threshold')}."
    )
    add("")
    matrix = record["confusion"]
    add("| GT \\ Pred | " + " | ".join(matrix["labels"]) + " |")
    add("|---|" + "---:|" * len(matrix["labels"]))
    for index, label in enumerate(matrix["labels"]):
        add(f"| {label} | " + " | ".join(str(value) for value in matrix["matrix"][index]) + " |")
    add("")
    if record.get("confusion_pairs"):
        add("Largest off-diagonal pairs:")
        add("")
        add("| Ground truth | Predicted as | Count |")
        add("|---|---|---:|")
        for pair in record["confusion_pairs"]:
            add(f"| {pair['ground_truth']} | {pair['predicted']} | {pair['count']} |")
        add("")
    add("## 4. Confidence sweep")
    add("")
    add("| Conf | Micro P | Micro R | Micro F1 | Macro P | Macro R | TP | FP | FN | FP / image |")
    add("|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|")
    for row in record["sweep"]:
        add(
            f"| {row['threshold']:.2f} | {row['micro_precision']} | {row['micro_recall']} | "
            f"{row['micro_f1']} | {row['precision']} | {row['recall']} | {row['tp']} | "
            f"{row['fp']} | {row['fn']} | {row['false_positives_per_image']} |"
        )
    add("")
    if record.get("recommendations"):
        rec = record["recommendations"]
        add("### Recommended cutoffs")
        add("")
        add(f"- **CONF_THRESHOLD = {rec['conf_threshold']:.2f}** - {rec['conf_rule']}")
        if rec.get("tau_det") is None:
            add(f"- **TAU_DET: unresolved** - {rec['tau_rule']}")
        else:
            add(f"- **TAU_DET = {rec['tau_det']:.2f}** - {rec['tau_rule']}")
        add("")
    if record.get("background"):
        background = record["background"]
        add("### Background false positives")
        add("")
        add(
            f"{background['images']} background images ({background['provenance']})."
        )
        add("")
        add("| Conf | Detections | Per image | Images with a detection | Share |")
        add("|---:|---:|---:|---:|---:|")
        for row in background["rows"]:
            add(
                f"| {row['threshold']:.2f} | {row['detections']} | "
                f"{row['detections_per_image']} | {row['images_with_a_detection']} | "
                f"{row['images_with_a_detection_share']} |"
            )
        add("")
    add("## 5. Gates")
    add("")
    add("| Gate | Verdict | Basis |")
    add("|---|---|---|")
    for name, gate in gates.items():
        add(f"| {name} | **{gate['verdict']}** | {gate.get('note', '')} |")
    add("")
    add("## 6. Reproducing this run")
    add("")
    add("```bash")
    add(record["command"])
    add("```")
    add("")
    add(
        "The JSON record next to this file carries the same numbers plus the harness "
        "versions, the per-file split identity and the raw confusion counts."
    )
    return "\n".join(lines) + "\n"


def recommend_cutoffs(
    rows: Sequence[dict[str, Any]], threshold_grid: Sequence[float]
) -> dict[str, Any] | None:
    """Pick CONF_THRESHOLD and TAU_DET from the measured sweep.

    The rules are fixed before the numbers are seen, so the recommendation is
    arithmetic rather than taste:

    * CONF_THRESHOLD: the threshold with the highest macro F1 (the balanced
      operating point the citizen-facing API wants: a missed report and a false
      report cost the same). Ties go to the higher threshold, i.e. to precision.
    * TAU_DET: the lowest threshold whose box-level precision is at least 0.90
      and whose recall keeps at least 75% of the recall at CONF_THRESHOLD.
      TAU_DET gates the severity aggregation, which multiplies bounding-box area
      by confidence, so a false positive there inflates a severity score rather
      than costing one detection. The 0.90 bar is this harness's proposal, not a
      project requirement: when nothing in the grid meets it the result is
      reported as unresolved rather than as a failed requirement or a made-up
      number.
    """
    if not rows:
        return None
    best = max(rows, key=lambda row: (row["micro_f1"], row["micro_precision"], row["threshold"]))
    conf_threshold = best["threshold"]
    recall_floor = 0.75 * (best["micro_recall"] or 0.0)
    tau_candidates = [
        row
        for row in rows
        if (row["micro_precision"] or 0.0) >= 0.90 and (row["micro_recall"] or 0.0) >= recall_floor
    ]
    if tau_candidates:
        tau = min(tau_candidates, key=lambda row: row["threshold"])
        tau_value = tau["threshold"]
        tau_rule = (
            "lowest threshold with box-level (micro) precision >= 0.90 and recall >= 75% "
            f"of the F1-optimal point: measured precision {tau['micro_precision']}, "
            f"recall {tau['micro_recall']}"
        )
        tau_status = "measured"
    else:
        tau_value = None
        tau_status = "unresolved"
        tau_rule = (
            "UNRESOLVED against a proposed bar (box-level precision 0.90, recall >= 75% of "
            "the F1 point; this harness's proposal, not a project rule): no threshold in "
            "0.20-0.50 met it, so no TAU_DET is recommended from this measurement. Either "
            "widen the grid, improve the model, or agree a different bar."
        )
    return {
        "tau_status": tau_status,
        "conf_threshold": conf_threshold,
        "conf_rule": (
            f"highest box-level (micro) F1 in the grid: precision {best['micro_precision']}, "
            f"recall {best['micro_recall']}, F1 {best['micro_f1']}, "
            f"{best['false_positives_per_image']} false positives per image"
        ),
        "tau_det": tau_value,
        "tau_rule": tau_rule,
    }


# --------------------------------------------------------------------------- #
# CLI
# --------------------------------------------------------------------------- #
def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(
        description=(
            "Score one YOLO checkpoint on the audited leakage-free CleanOps test "
            "split, apply the pre-registered promotion gates and sweep confidence "
            "thresholds."
        ),
        formatter_class=argparse.ArgumentDefaultsHelpFormatter,
    )
    parser.add_argument("--weights", required=True, help="checkpoint to score (.pt)")
    parser.add_argument(
        "--data",
        required=True,
        help="YOLO data.yaml or dataset root holding <split>/images and <split>/labels",
    )
    parser.add_argument("--split", default="test", help="split to evaluate")
    parser.add_argument("--imgsz", type=int, default=640, help="inference image size")
    parser.add_argument("--batch", type=int, default=8, help="batch size")
    parser.add_argument("--device", default="cpu", help="ultralytics device, e.g. cpu or 0")
    parser.add_argument("--conf", type=float, default=0.001, help="evaluation confidence floor")
    parser.add_argument("--iou", type=float, default=0.7, help="NMS IoU")
    parser.add_argument(
        "--baseline-json",
        default=str(DEFAULT_BASELINE_JSON),
        help="v1 baseline record (ai/models/metrics.json or a previous --out-json)",
    )
    parser.add_argument(
        "--baseline-weights",
        default=str(DEFAULT_BASELINE_WEIGHTS),
        help="v1 checkpoint; when --weights is this file the run is a reproduction check",
    )
    parser.add_argument("--out-json", help="write the full record here")
    parser.add_argument("--out-md", help="write the short Markdown report here")
    parser.add_argument("--label", help="run label used in the report title")
    parser.add_argument(
        "--grouped-root",
        help="alias for --data (DA-4 command compatibility)",
    )
    parser.add_argument("--out", help="alias for --out-json (DA-4 command compatibility)")
    parser.add_argument(
        "--mode",
        choices=("auto", "promotion", "reproduction"),
        default="auto",
        help="gate mode; auto treats the v1 checkpoint as a reproduction run",
    )
    parser.add_argument(
        "--thresholds",
        default=",".join(f"{value:.2f}" for value in SWEEP_THRESHOLDS),
        help="comma-separated confidence thresholds for the sweep",
    )
    parser.add_argument(
        "--confusion-threshold",
        type=float,
        default=0.25,
        help="confidence at which the confusion matrix is reported",
    )
    parser.add_argument(
        "--background-root",
        help="directory of images with no objects, for the background false-positive rate",
    )
    parser.add_argument(
        "--background-note",
        help="one line saying where the background images came from, kept in the record",
    )
    parser.add_argument(
        "--train-fingerprint",
        help=(
            "dataset fingerprint the checkpoint was trained on; a claim on its own, so gate B "
            "also needs --training-record"
        ),
    )
    parser.add_argument(
        "--expect-label-digest",
        help=(
            "pinned SHA-256 digest of this split's label bytes (see label_digest()); "
            "without it, label identity is NOT VERIFIED and gate A holds"
        ),
    )
    parser.add_argument(
        "--dataset-verification",
        default=str(REPO_ROOT / "docs" / "analytics" / "dataset_v2_verification.json"),
        help="build verification record that covers the labels (gate A label evidence)",
    )
    parser.add_argument(
        "--training-record",
        help=(
            "training log, args.yaml or run record that carries the same fingerprint; this is "
            "the artefact gate B hashes and checks"
        ),
    )
    parser.add_argument(
        "--expected-images", type=int, default=EXPECTED_IMAGES, help="split identity check"
    )
    parser.add_argument(
        "--expected-instances", type=int, default=EXPECTED_INSTANCES, help="split identity check"
    )
    parser.add_argument(
        "--expected-manifest-sha256",
        default=EXPECTED_MANIFEST_SHA256,
        help="split_manifest.json SHA-256 the audited split must hash to",
    )
    parser.add_argument(
        "--reproduction-tolerance",
        type=float,
        default=0.005,
        help="allowed drift when re-measuring the v1 baseline",
    )
    parser.add_argument(
        "--allow-nonstandard-split",
        action="store_true",
        help="score a split that is not the audited 601 / 1,621 split (gate A will fail)",
    )
    parser.add_argument("--skip-sweep", action="store_true", help="gate numbers only, no sweep")
    parser.add_argument(
        "--skip-gates",
        action="store_true",
        help="calibration run: measure without applying the promotion gates (e.g. on valid)",
    )
    parser.add_argument(
        "--save-predictions",
        help="write the raw prediction pass here so a later run can reuse it",
    )
    parser.add_argument(
        "--load-predictions",
        help="reuse a saved prediction pass instead of running inference again",
    )
    parser.add_argument(
        "--predict-only",
        action="store_true",
        help="run the prediction pass, save it and exit (useful on CPU-only hosts)",
    )
    return parser


def parse_thresholds(raw: str) -> list[float]:
    values: list[float] = []
    for chunk in raw.split(","):
        chunk = chunk.strip()
        if not chunk:
            continue
        try:
            value = float(chunk)
        except ValueError as exc:
            print(f"[args] --thresholds needs numbers: {chunk!r}", file=sys.stderr)
            raise SystemExit(EXIT_USAGE) from exc
        if not 0.0 < value < 1.0:
            print(f"[args] --thresholds values must sit in (0, 1): {value}", file=sys.stderr)
            raise SystemExit(EXIT_USAGE)
        values.append(round(value, 4))
    if not values:
        print("[args] --thresholds is empty", file=sys.stderr)
        raise SystemExit(EXIT_USAGE)
    return sorted(set(values))


def portable_command(argv: Sequence[str], dataset_root: str, weights: str) -> str:
    """The same command with machine-specific paths replaced by placeholders."""
    out = []
    for item in argv:
        if item == dataset_root:
            out.append("<DATASET_ROOT>")
        elif item == weights:
            out.append("<WEIGHTS>")
        elif item.startswith("/workspace/") or item.startswith("/content/"):
            out.append("<PATH>/" + os.path.basename(item))
        else:
            out.append(item)
    return "python scripts/analytics/evaluate_model_on_split.py " + " ".join(out)


def portable_path(path: str | Path, dataset_root: str) -> str:
    """A path as it should appear in a shipped record: placeholders, not scratch dirs."""
    text = str(path)
    root = str(dataset_root)
    if text == root:
        return "<DATASET_ROOT>"
    if text.startswith(root.rstrip("/") + "/"):
        return "<DATASET_ROOT>/" + text[len(root.rstrip("/")) + 1 :]
    repo = str(REPO_ROOT)
    if text.startswith(repo.rstrip("/") + "/"):
        return text[len(repo.rstrip("/")) + 1 :]
    if os.path.isabs(text):
        return "<PATH>/" + os.path.basename(text)
    return text


def main(argv: Sequence[str] | None = None) -> int:
    args = build_parser().parse_args(argv)
    started = time.time()

    data_arg = args.grouped_root or args.data
    out_json = args.out_json or args.out
    weights = Path(args.weights).expanduser()
    if not weights.is_file():
        print(f"[args] {weights} does not exist", file=sys.stderr)
        raise SystemExit(EXIT_USAGE)
    dataset = resolve_dataset(Path(data_arg), args.split)
    names = dataset["names"]
    pairs = label_files(dataset["images_dir"], dataset["labels_dir"])
    counts = count_split(pairs, names)

    if (
        counts["images"] != args.expected_images
        or counts["instances"] != args.expected_instances
    ) and not args.allow_nonstandard_split:
        print(
            f"[split] refusing to write a number: {counts['images']} images and "
            f"{counts['instances']} instances, expected {args.expected_images} and "
            f"{args.expected_instances}. A different split is a different measurement; "
            "pass --allow-nonstandard-split if that is intended.",
            file=sys.stderr,
        )
        raise SystemExit(EXIT_SPLIT_REFUSED)

    baseline = load_baseline(Path(args.baseline_json))
    checkpoint = checkpoint_metadata(weights)
    baseline_weights = Path(args.baseline_weights).expanduser()
    mode = args.mode
    if mode == "auto":
        same = (
            baseline_weights.is_file()
            and sha256_file(baseline_weights) == checkpoint["sha256"]
        )
        mode = "reproduction" if same else "promotion"

    ultralytics, torch = require_ultralytics()
    harness = {
        "ultralytics": getattr(ultralytics, "__version__", "unknown"),
        "torch": getattr(torch, "__version__", "unknown"),
        "imgsz": args.imgsz,
        "batch": args.batch,
        "device": args.device,
        "conf": args.conf,
        "iou": args.iou,
        "match_iou": MATCH_IOU,
    }

    if args.predict_only:
        predictions = run_predictions(
            weights, pairs, args.imgsz, args.batch, args.device, args.iou
        )
        payload = {
            "weights_sha256": checkpoint["sha256"],
            "split": args.split,
            "images": [str(image) for image, _ in pairs],
            "predictions": predictions,
        }
        target = Path(args.save_predictions or "predictions.json")
        target.write_text(json.dumps(payload), encoding="utf-8")
        print(json.dumps({"predict_only": True, "images": len(pairs), "out": str(target)}))
        return 0

    metrics = run_validation(
        weights,
        dataset,
        args.split,
        args.imgsz,
        args.batch,
        args.device,
        args.conf,
        args.iou,
        names,
    )

    manifest_info = manifest_identity(find_manifest(dataset))
    content_check = verify_split_content(pairs, manifest_info.get("payload") or {}, args.split)
    computed_label_digest = label_digest(pairs)
    if args.expect_label_digest:
        digest_ok = computed_label_digest == args.expect_label_digest
        content_check["labels_verified"] = digest_ok
        content_check["labels_source"] = "pinned label digest"
        content_check["labels_reason"] = (
            "label digest matches the pinned value"
            if digest_ok
            else "label digest does not match the pinned value"
        )
    else:
        content_check["labels_verified"] = False
        content_check["labels_source"] = None
        content_check["labels_reason"] = (
            "no --expect-label-digest was supplied, so label identity is not established"
        )
    content_check["label_digest"] = computed_label_digest
    content_check["expected_label_digest"] = args.expect_label_digest
    content_check["label_evidence"] = check_label_evidence(manifest_info, args.dataset_verification)
    training_evidence = collect_training_evidence(
        checkpoint, manifest_info, args.train_fingerprint, args.training_record
    )

    record: dict[str, Any] = {
        "tool": "scripts/analytics/evaluate_model_on_split.py",
        "version": "1.0.0",
        "task": "DA-5B",
        "run_at": utc_now(),
        "mode": mode,
        "label": args.label or weights.stem,
        "weights": {
            "path": str(weights),
            "sha256": checkpoint["sha256"],
            "bytes": checkpoint["bytes"],
            "provenance": checkpoint,
        },
        "dataset": {
            "root": portable_path(dataset["root"], dataset["root"]),
            "yaml": portable_path(dataset["yaml"], dataset["root"]) if dataset["yaml"] else None,
            "images_dir": portable_path(dataset["images_dir"], dataset["root"]),
            "labels_dir": portable_path(dataset["labels_dir"], dataset["root"]),
            "manifest": {
                key: (portable_path(value, dataset["root"]) if key == "path" and value else value)
                for key, value in manifest_info.items()
                if key != "payload"
            },
            "content_check": content_check,
        },
        "training_evidence": training_evidence,
        "split_name": args.split,
        "split": counts,
        "harness": harness,
        "baseline": baseline,
        "metrics": metrics,
        "command": portable_command(
            list(sys.argv[1:] if argv is None else argv),
            str(dataset["root"]),
            str(weights),
        ),
        "reproduction_command": portable_command(
            list(sys.argv[1:] if argv is None else argv),
            str(dataset["root"]),
            str(weights),
        ),
        "duration_seconds": None,
    }

    confusion_counts: dict[tuple[int, int], int] = {}
    if not args.skip_sweep:
        ground_truth = gt_boxes(pairs, names)
        if args.load_predictions:
            cached = json.loads(Path(args.load_predictions).read_text(encoding="utf-8"))
            if cached.get("weights_sha256") != checkpoint["sha256"]:
                print(
                    "[predictions] the cached pass was made with different weights: "
                    f"{cached.get('weights_sha256')} != {checkpoint['sha256']}",
                    file=sys.stderr,
                )
                raise SystemExit(EXIT_USAGE)
            if len(cached.get("predictions", [])) != len(pairs):
                print(
                    "[predictions] the cached pass does not cover this split: "
                    f"{len(cached.get('predictions', []))} of {len(pairs)} images",
                    file=sys.stderr,
                )
                raise SystemExit(EXIT_USAGE)
            predictions = cached["predictions"]
            record["predictions_source"] = portable_path(args.load_predictions, dataset["root"])
        else:
            predictions = run_predictions(
                weights, pairs, args.imgsz, args.batch, args.device, args.iou
            )
            if args.save_predictions:
                Path(args.save_predictions).write_text(
                    json.dumps(
                        {
                            "weights_sha256": checkpoint["sha256"],
                            "split": args.split,
                            "images": [str(image) for image, _ in pairs],
                            "predictions": predictions,
                        }
                    ),
                    encoding="utf-8",
                )
                record["predictions_source"] = portable_path(args.save_predictions, dataset["root"])
        thresholds = parse_thresholds(args.thresholds)
        record["sweep"] = sweep(predictions, ground_truth, names, thresholds)
        if args.skip_gates:
            record["recommendations"] = recommend_cutoffs(record["sweep"], thresholds)
            record["recommendation_source_split"] = args.split
        else:
            record["recommendations"] = None
            record["recommendation_note"] = (
                "no cutoffs are recommended from a gate run: threshold calibration belongs "
                "on the valid split (run with --skip-gates), so a promotion run cannot tune "
                "the operating point to the split it is judged on"
            )

        for image_pred, gts in zip(predictions, ground_truth):
            kept = [
                det for det in image_pred["detections"] if det["conf"] >= args.confusion_threshold
            ]
            outcome = match_image(gts, kept)
            for key in outcome["pairs"]:
                confusion_counts[key] = confusion_counts.get(key, 0) + 1
        record["confusion_threshold"] = args.confusion_threshold
        record["confusion"] = confusion_matrix(confusion_counts, names)
        record["confusion_pairs"] = confusion_pairs(confusion_counts, names)

        if args.background_root:
            background_dir = Path(args.background_root).expanduser()
            if background_dir.is_dir():
                record["background"] = background_false_positives(
                    weights,
                    background_dir,
                    args.imgsz,
                    args.batch,
                    args.device,
                    args.iou,
                    thresholds,
                    args.background_note
                    or "background images supplied with --background-root",
                )
            else:
                record["background"] = {"images": 0, "note": f"{background_dir} is not a directory"}

    if args.skip_gates:
        gates, decision = (
            {"skipped": {"verdict": "NOT EVALUATED", "note": "calibration run: --skip-gates"}},
            "CALIBRATION",
        )
    else:
        gates, decision = evaluate_gates(
        metrics,
        baseline,
        counts,
        names,
            manifest_info,
            content_check,
            checkpoint,
            mode,
            args.expected_images,
            args.expected_instances,
            args.reproduction_tolerance,
            training_evidence,
        )
    if args.split == "test":
        # the DA-4 record shape, kept so older readers keep working
        record["test_leakage_free_601"] = metrics
    record["baseline"] = dict(baseline)
    record["baseline"]["path"] = portable_path(baseline["path"], dataset["root"])
    record["gates"] = gates
    record["decision"] = decision
    record["duration_seconds"] = round(time.time() - started, 1)

    if out_json:
        path = Path(out_json)
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(json.dumps(record, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    if args.out_md:
        path = Path(args.out_md)
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(render_markdown(record), encoding="utf-8")

    print(
        json.dumps(
            {
                "label": record["label"],
                "mode": mode,
                "decision": decision,
                "map50": metrics["map50"],
                "map50_95": metrics["map50_95"],
                "precision": metrics["precision"],
                "recall": metrics["recall"],
                "ap50_per_class": metrics["ap50_per_class"],
                "split": {"images": counts["images"], "instances": counts["instances"]},
                "gates": {name: gate["verdict"] for name, gate in gates.items()},
                "recommendations": record.get("recommendations"),
                "out_json": out_json,
                "out_md": args.out_md,
            },
            indent=2,
            ensure_ascii=False,
        )
    )
    if decision in {"GO", "PASS", "CALIBRATION"}:
        return EXIT_GO
    if decision == "HOLD":
        return EXIT_HOLD
    return EXIT_NO_GO


if __name__ == "__main__":
    raise SystemExit(main())
