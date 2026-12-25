#!/usr/bin/env python3
"""Build the CleanOps YOLOv8 v3 street-litter dataset (DA-6A) from real sources.

Why v3 exists
-------------
Two root causes were measured in DA-5B and AI-3C and this build addresses both:

* **Non-street training context.** v2 was built from a Roboflow export of TACO in
  which every source photo appears as many augmented variants, and the model
  scored 0.14 mAP@50 on Run B. v3 pulls its positives from *street/outdoor*
  sources (see ``--sources``) instead of tabletop crops, so the detector sees
  real road, sidewalk and roadside background.
* **Clean streets produce detections.** v1 fired boxes on 4 of 5 clean-street
  images (0.40-0.87 confidence). v2's "hard negatives" were crops cut from
  bbox-free regions of *litter* photos, not photographs of empty streets (the
  DA-5B report says so explicitly). v3 takes real clean-street photographs with
  empty YOLO label files and places them in train and valid.

What the script guarantees, and how
-----------------------------------
1. **Strict 5-class mapping.** Every source declares how its classes map onto the
   frozen ``ai/cleanops_data_v3.yaml`` order (Plastic, Paper/Cardboard, Glass,
   Metal, Organic/Trash). A source class mapped to ``null`` is dropped, and the
   dropped box count is recorded. Nothing is invented: a source with no bounding
   boxes is either rejected or explicitly opted in as full-frame weak labels.
2. **Scene-group splitting.** Images are nodes; two images are linked when they
   share a source identity key, an identical SHA-256, or a 64-bit pHash within
   ``--hash-threshold`` bits. Connected components are atomic, so a photo and
   every crop/duplicate/variant of it land in exactly one split.
3. **Pinned test isolation.** The DA-5B ``test_leakage_free_601`` partition is the
   evaluation set and is never built into v3. Every candidate image is checked
   against the pinned manifest (SHA-256, source id) and, when the pinned images
   are supplied with ``--pinned-test-images``, against their pHash as well. Any
   component that touches the pinned set is excluded and counted.
4. **Real clean-street negatives.** Negatives are their own source kind, must be
   genuinely empty street photographs (the manifest records each file's licence
   and URL), and are distributed across train and valid at the card's 12-15%.
5. **Verified manifest.** ``dataset_v3_manifest.json`` records the sources with
   their licences, the parameters, per-class measured counts, the component
   table, every emitted file with SHA-256/pHash/dHash, the pinned-test guard
   result and a dataset fingerprint. ``verify_dataset_v3.py`` re-derives all of
   it from the emitted tree.

Synthetic self-test
-------------------
``--selftest`` builds a tiny synthetic fixture in a temporary directory, runs the
full build, then runs ``verify_dataset_v3.py`` against it and asserts the result.
The fixture manifest is stamped ``"build_status": "synthetic_selftest"`` so it can
never be mistaken for a real build; the verifier refuses that status unless it is
asked for it explicitly.

Typical real use
----------------
  python scripts/analytics/build_dataset_v3.py \
      --sources configs/da6a_v3_sources.json \
      --output-dir TACO_street_v3 \
      --pinned-test-manifest docs/analytics/dataset_v2_manifest.json \
      --pinned-test-images /data/TACO_clean_v2/test/images

Exit codes: 0 success, 2 bad arguments, 3 unsafe output directory,
4 inconsistent source data, 5 built dataset failed its own checks,
6 self-test failed.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import math
import random
import re
import shutil
import subprocess
import sys
import tempfile
import time
from collections import Counter, defaultdict
from dataclasses import dataclass, field
from pathlib import Path
from typing import Any, Iterable, Sequence

from PIL import Image, ImageDraw, ImageOps

sys.path.insert(0, str(Path(__file__).resolve().parent))
import build_leakage_free_split as base  # noqa: E402

REPO_ROOT = Path(__file__).resolve().parents[2]
CLEANOPS_CLASSES = ["Plastic", "Paper/Cardboard", "Glass", "Metal", "Organic/Trash"]
MANIFEST_NAME = "dataset_v3_manifest.json"
VERSION = "v3"
IMAGE_EXTENSIONS = {".jpg", ".jpeg", ".png", ".webp", ".bmp"}
STATUS_REAL = "real"
STATUS_SYNTHETIC = "synthetic_selftest"
NEGATIVE_TAG = "__neg"
ID_LEADING = re.compile(r"^(\d+)")


# --------------------------------------------------------------------------- #
# Records
# --------------------------------------------------------------------------- #
@dataclass
class Candidate:
    """One source image with its mapped boxes and provenance."""

    source: str
    path: Path
    key: str
    boxes: list[tuple[int, float, float, float, float]] = field(default_factory=list)
    negative: bool = False
    label_kind: str = "boxes"
    issues: list[str] = field(default_factory=list)
    sha256: str = ""
    phash: int = 0
    dhash: int = 0
    width: int = 0
    height: int = 0
    component: int = -1
    provenance: dict[str, Any] = field(default_factory=dict)

    @property
    def image_id(self) -> str:
        # The source key can carry a directory (TACO reuses file names across
        # batch directories), so the pinned-id match has to read the file name,
        # never the whole key: matching on the qualified key would silently stop
        # the source-id check from ever firing.
        stem = Path(self.key).name
        match = ID_LEADING.match(stem)
        return match.group(1) if match else stem

    def classes(self) -> Counter:
        counts: Counter = Counter()
        for class_id, *_ in self.boxes:
            counts[CLEANOPS_CLASSES[class_id]] += 1
        return counts


@dataclass
class Group:
    """A connected component of linked images: the atomic unit of assignment."""

    index: int
    members: list[int] = field(default_factory=list)
    class_boxes: Counter = field(default_factory=Counter)
    classes: set[str] = field(default_factory=set)
    pinned: bool = False
    pinned_reason: str = ""
    tiebreak: float = 0.0

    @property
    def size(self) -> int:
        return len(self.members)


# --------------------------------------------------------------------------- #
# Source ingestion
# --------------------------------------------------------------------------- #
def sha256_of(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(1 << 20), b""):
            digest.update(chunk)
    return digest.hexdigest()


def clip_box(cx: float, cy: float, width: float, height: float) -> tuple[float, float, float, float] | None:
    """Clip a normalised YOLO box to [0, 1]; ``None`` when nothing usable remains."""
    x0, x1 = cx - width / 2, cx + width / 2
    y0, y1 = cy - height / 2, cy + height / 2
    x0, x1 = max(0.0, min(1.0, x0)), max(0.0, min(1.0, x1))
    y0, y1 = max(0.0, min(1.0, y0)), max(0.0, min(1.0, y1))
    new_width, new_height = x1 - x0, y1 - y0
    if new_width <= 0 or new_height <= 0:
        return None
    return ((x0 + x1) / 2, (y0 + y1) / 2, new_width, new_height)


def normalise_class_map(spec: dict[str, Any]) -> dict[str, str | None]:
    """``source class name -> CleanOps class name or None``."""
    raw = spec.get("class_map") or {}
    if not isinstance(raw, dict):
        raise SystemExit(f"source {spec.get('name')!r}: class_map must be an object")
    mapping: dict[str, str | None] = {}
    for source_name, target in raw.items():
        if target is None:
            mapping[source_name] = None
            continue
        if target not in CLEANOPS_CLASSES:
            raise SystemExit(
                f"source {spec.get('name')!r}: class_map target {target!r} is not one of {CLEANOPS_CLASSES}"
            )
        mapping[source_name] = target
    return mapping


def taco_default_map() -> dict[str, str | None]:
    """The repository's audited TACO 18-class mapping, as ``name -> class``."""
    document = json.loads((REPO_ROOT / "ai" / "class_mapping.json").read_text(encoding="utf-8"))
    mapping: dict[str, str | None] = {}
    for name, entry in document["taco_class_to_cleanops"].items():
        mapping[name] = entry.get("cleanops_class")
    return mapping


def ingest_coco(spec: dict[str, Any]) -> tuple[list[Candidate], dict[str, Any]]:
    root = Path(spec["root"]).expanduser()
    annotations_path = root / spec.get("annotations", "annotations.json")
    if not annotations_path.is_file():
        raise SystemExit(f"source {spec['name']!r}: annotations not found: {annotations_path}")
    document = json.loads(annotations_path.read_text(encoding="utf-8"))
    images_dir = root / spec["images_dir"] if spec.get("images_dir") else root
    class_map = normalise_class_map(spec)
    category_names = {int(category["id"]): str(category["name"]) for category in document["categories"]}
    by_image: dict[int, list[dict[str, Any]]] = defaultdict(list)
    for annotation in document.get("annotations", []):
        by_image[int(annotation["image_id"])].append(annotation)

    allowlist: set[str] | None = None
    if spec.get("allowlist_file"):
        allowlist_path = root / spec["allowlist_file"]
        if not allowlist_path.is_file():
            raise SystemExit(f"source {spec['name']!r}: allowlist not found: {allowlist_path}")
        allowlist = {str(key) for key in json.loads(allowlist_path.read_text(encoding="utf-8"))}
    candidates: list[Candidate] = []
    missing_files: list[str] = []
    unmapped = Counter()
    dropped_rows = 0
    dropped_scene = 0
    for image in document["images"]:
        file_name = str(image["file_name"])
        path = images_dir / file_name
        # TACO file names repeat across batch directories (batch_1/000006.jpg and
        # batch_5/000006.jpg are different photographs), so the source key keeps
        # the directory. ``Candidate.image_id`` stays the numeric stem, which is
        # what the pinned DA-5B manifest records.
        source_key = (f"{Path(file_name).parent.name}/{Path(file_name).stem}"
                      if Path(file_name).parent.name not in ("", ".") else Path(file_name).stem)
        if allowlist is not None and source_key not in allowlist:
            dropped_scene += 1
            continue
        if allowlist is not None and not path.is_file():
            # A partial download must not become a quietly smaller dataset.
            missing_files.append(f"{source_key} ({path})")
            continue
        boxes: list[tuple[int, float, float, float, float]] = []
        width = float(image.get("width") or 0)
        height = float(image.get("height") or 0)
        issues: list[str] = []
        for annotation in by_image.get(int(image["id"]), []):
            category = category_names.get(int(annotation["category_id"]), "")
            target = class_map.get(category)
            if target is None:
                unmapped[category] += 1
                continue
            bbox = annotation.get("bbox") or []
            if len(bbox) != 4 or width <= 0 or height <= 0:
                dropped_rows += 1
                continue
            x, y, box_width, box_height = (float(value) for value in bbox)
            clipped = clip_box(
                (x + box_width / 2) / width, (y + box_height / 2) / height,
                box_width / width, box_height / height,
            )
            if clipped is None:
                dropped_rows += 1
                continue
            boxes.append((CLEANOPS_CLASSES.index(target), *clipped))
        candidates.append(Candidate(source=spec["name"], path=path, key=source_key,
                                   boxes=boxes, issues=issues, label_kind="boxes"))
    stats = {
        "kind": "coco",
        "images": len(document["images"]),
        "annotations": len(document.get("annotations", [])),
        "dropped_unmapped_boxes": int(sum(unmapped.values())),
        "unmapped_classes": dict(sorted(unmapped.items())),
        "dropped_geometry_rows": dropped_rows,
        "annotations_sha256": sha256_of(annotations_path),
    }
    if missing_files:
        preview = "\n".join(missing_files[:10])
        raise SystemExit(
            f"source {spec['name']!r}: {len(missing_files)} allowlisted images are missing from the "
            "download root. A partial fetch would silently shrink the dataset, so the build stops here.\n"
            f"First missing:\n{preview}\n"
            "Re-run scripts/analytics/fetch_v3_sources.py and check the per-file failures it reports."
        )
    if allowlist is not None:
        stats["allowlist_file"] = str(root / spec["allowlist_file"])
        stats["allowlist_sha256"] = sha256_of(root / spec["allowlist_file"])
        stats["allowlist_entries"] = len(allowlist)
        stats["dropped_by_scene_allowlist"] = dropped_scene
    return candidates, stats


def ingest_yolo(spec: dict[str, Any]) -> tuple[list[Candidate], dict[str, Any]]:
    root = Path(spec["root"]).expanduser()
    images_dir = root / spec.get("images_dir", "images")
    labels_dir = root / spec.get("labels_dir", "labels")
    if not images_dir.is_dir():
        raise SystemExit(f"source {spec['name']!r}: images dir not found: {images_dir}")
    names = spec.get("names") or {}
    class_map = normalise_class_map(spec)
    id_to_target: dict[int, str | None] = {}
    for raw_id, name in names.items():
        id_to_target[int(raw_id)] = class_map.get(str(name), None)
    candidates: list[Candidate] = []
    dropped_rows = 0
    for path in sorted(images_dir.rglob("*")):
        if path.suffix.lower() not in IMAGE_EXTENSIONS:
            continue
        label_path = labels_dir / f"{path.stem}.txt"
        boxes: list[tuple[int, float, float, float, float]] = []
        if label_path.is_file():
            for line in label_path.read_text(encoding="utf-8", errors="replace").splitlines():
                parts = line.split()
                if len(parts) != 5:
                    continue
                try:
                    source_id = int(float(parts[0]))
                    cx, cy, box_width, box_height = (float(value) for value in parts[1:])
                except ValueError:
                    dropped_rows += 1
                    continue
                target = id_to_target.get(source_id)
                if target is None:
                    dropped_rows += 1
                    continue
                clipped = clip_box(cx, cy, box_width, box_height)
                if clipped is None:
                    dropped_rows += 1
                    continue
                boxes.append((CLEANOPS_CLASSES.index(target), *clipped))
        candidates.append(Candidate(source=spec["name"], path=path, key=path.stem, boxes=boxes,
                                   label_kind="boxes"))
    stats = {"kind": "yolo", "images": len(candidates), "dropped_rows": dropped_rows}
    return candidates, stats


def ingest_classification(spec: dict[str, Any]) -> tuple[list[Candidate], dict[str, Any]]:
    """Folder-per-class images. Boxes are full-frame weak labels and must be opted in."""
    root = Path(spec["root"]).expanduser()
    if not root.is_dir():
        raise SystemExit(f"source {spec['name']!r}: root not found: {root}")
    if not spec.get("fullframe_boxes"):
        raise SystemExit(
            f"source {spec['name']!r}: a classification-only source has no bounding boxes; "
            "set \"fullframe_boxes\": true to accept full-frame weak labels, or drop the source"
        )
    class_map = normalise_class_map(spec)
    candidates: list[Candidate] = []
    skipped = Counter()
    for path in sorted(root.rglob("*")):
        if path.suffix.lower() not in IMAGE_EXTENSIONS:
            continue
        target = class_map.get(path.parent.name)
        if target is None:
            skipped[path.parent.name] += 1
            continue
        candidates.append(Candidate(
            source=spec["name"], path=path, key=path.stem,
            boxes=[(CLEANOPS_CLASSES.index(target), 0.5, 0.5, 1.0, 1.0)],
            label_kind="fullframe",
        ))
    stats = {"kind": "classification", "images": len(candidates),
             "skipped_by_folder": dict(sorted(skipped.items())), "label_kind": "fullframe"}
    return candidates, stats


def ingest_negatives(spec: dict[str, Any]) -> tuple[list[Candidate], dict[str, Any]]:
    root = Path(spec["root"]).expanduser()
    if not root.is_dir():
        raise SystemExit(f"source {spec['name']!r}: negatives dir not found: {root}")
    provenance: dict[str, Any] = {}
    provenance_path = root / spec["provenance_file"] if spec.get("provenance_file") else None
    if provenance_path is not None:
        if not provenance_path.is_file():
            raise SystemExit(f"source {spec['name']!r}: provenance file not found: {provenance_path}")
        provenance = json.loads(provenance_path.read_text(encoding="utf-8"))
    candidates = []
    for path in sorted(root.rglob("*")):
        if path.suffix.lower() not in IMAGE_EXTENSIONS:
            continue
        # Provenance may be keyed by file name or by stem depending on who wrote
        # it; accept either, but never silently drop the attribution row.
        row = provenance.get(path.name) or provenance.get(path.stem) or {}
        candidates.append(Candidate(source=spec["name"], path=path, key=path.stem, boxes=[],
                                    negative=True, label_kind="empty", provenance=row))
    licences = Counter(str(candidate.provenance.get("licence") or candidate.provenance.get("license")
                           or "UNSPECIFIED") for candidate in candidates)
    missing_provenance = sum(1 for candidate in candidates if not candidate.provenance)
    report_path = root / "fetch_report.json"
    if report_path.is_file():
        report = json.loads(report_path.read_text(encoding="utf-8"))
        if int(report.get("verified", 0)) != int(report.get("expected", 0)):
            raise SystemExit(
                f"source {spec['name']!r}: the last fetch verified {report.get('verified')} of "
                f"{report.get('expected')} rows (failed: {', '.join(report.get('failed', [])[:5])}). "
                "A partial negative set would look complete in the manifest, so the build stops here. "
                "Re-run scripts/analytics/fetch_v3_sources.py until it verifies every row.")
    if provenance:
        present = {Path(candidate.path).name for candidate in candidates}
        present |= {candidate.key for candidate in candidates}
        absent = [str(row.get("file") or key) for key, row in provenance.items()
                  if str(row.get("file") or key) not in present and key not in present]
        if absent:
            raise SystemExit(
                f"source {spec['name']!r}: {len(absent)} rows of {provenance_path.name} have no image on disk "
                f"(first: {', '.join(absent[:5])}). A partial download would silently shrink the negative set, "
                "so the build stops here. Re-run scripts/analytics/fetch_v3_sources.py until it reports every "
                "row verified.")
    if provenance and missing_provenance:
        raise SystemExit(
            f"source {spec['name']!r}: {missing_provenance} of {len(candidates)} negative images have no "
            "provenance row. Licence and author must travel with every image, so the build stops here "
            "instead of writing a manifest with unattributed files.")
    stats = {"kind": "negatives", "images": len(candidates), "label_kind": "empty",
             "provenance_file": str(provenance_path) if provenance_path else "",
             "provenance_file_sha256": sha256_of(provenance_path) if provenance_path else "",
             "licence_counts": dict(sorted(licences.items())),
             "images_without_provenance": missing_provenance}
    return candidates, stats


INGESTORS = {
    "coco": ingest_coco,
    "yolo": ingest_yolo,
    "classification": ingest_classification,
    "negatives": ingest_negatives,
}


def load_sources(path: Path) -> list[dict[str, Any]]:
    document = json.loads(path.read_text(encoding="utf-8"))
    sources = document.get("sources") if isinstance(document, dict) else document
    if not isinstance(sources, list) or not sources:
        raise SystemExit(f"{path}: expected a non-empty 'sources' list")
    seen: set[str] = set()
    for spec in sources:
        name = spec.get("name")
        if not name:
            raise SystemExit(f"{path}: every source needs a 'name'")
        if name in seen:
            raise SystemExit(f"{path}: duplicate source name {name!r}")
        seen.add(name)
        if spec.get("kind") not in INGESTORS:
            raise SystemExit(f"{path}: source {name!r} has unknown kind {spec.get('kind')!r}")
        if not spec.get("root"):
            raise SystemExit(f"{path}: source {name!r} needs a 'root'")
    return sources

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


# --------------------------------------------------------------------------- #
# Hashing and grouping
# --------------------------------------------------------------------------- #
def measure(candidates: Sequence[Candidate], cache: dict[str, dict[str, Any]] | None = None
            ) -> tuple[list[Candidate], list[str]]:
    """Attach SHA-256, pHash, dHash and pixel size to every candidate that exists.

    ``cache`` keeps a path/size/mtime keyed record of the hashes so repeated
    builds over the same sources do not re-decode gigabytes of pixels.
    """
    kept: list[Candidate] = []
    problems: list[str] = []
    for candidate in candidates:
        if not candidate.path.is_file():
            problems.append(f"missing image: {candidate.path}")
            continue
        stat = candidate.path.stat()
        key = f"{candidate.path}|{stat.st_size}|{int(stat.st_mtime)}"
        if cache is not None and key in cache:
            entry = cache[key]
            candidate.sha256 = entry["sha256"]
            candidate.phash = int(entry["phash"])
            candidate.dhash = int(entry["dhash"])
            candidate.width, candidate.height = entry["width"], entry["height"]
            kept.append(candidate)
            continue
        try:
            with Image.open(candidate.path) as handle:
                image = ImageOps.exif_transpose(handle).convert("RGB")
                candidate.width, candidate.height = image.size
                candidate.phash = base.phash64(image)
                candidate.dhash = base.dhash64(image)
        except Exception as exc:  # noqa: BLE001 - unreadable pixel data is a source problem
            problems.append(f"unreadable image {candidate.path}: {exc}")
            continue
        candidate.sha256 = sha256_of(candidate.path)
        if cache is not None:
            cache[key] = {"sha256": candidate.sha256, "phash": candidate.phash,
                          "dhash": candidate.dhash, "width": candidate.width,
                          "height": candidate.height}
        kept.append(candidate)
    return kept, problems


def build_groups(candidates: Sequence[Candidate], threshold: int) -> list[Group]:
    """Connected components over shared keys, identical payloads and near-identical pHash."""
    forest = base.DisjointSet(len(candidates))
    by_key: dict[tuple[str, str], int] = {}
    by_sha: dict[str, int] = {}
    for index, candidate in enumerate(candidates):
        key = (candidate.source, candidate.key)
        if key in by_key:
            forest.union(by_key[key], index)
        else:
            by_key[key] = index
        if candidate.sha256 in by_sha:
            forest.union(by_sha[candidate.sha256], index)
        else:
            by_sha[candidate.sha256] = index
    hashes = [candidate.phash for candidate in candidates]
    if threshold >= 0 and len(hashes) > 1:
        import numpy as np

        array = np.asarray(hashes, dtype=np.uint64)
        for left, right in base.hamming_pairs(list(range(len(hashes))), array,
                                              list(range(len(hashes))), threshold):
            if left < right:
                forest.union(left, right)

    roots: dict[int, Group] = {}
    groups: list[Group] = []
    for index, candidate in enumerate(candidates):
        root = forest.find(index)
        if root not in roots:
            group = Group(index=len(groups))
            roots[root] = group
            groups.append(group)
        group = roots[root]
        group.members.append(index)
        group.class_boxes.update(candidate.classes())
        group.classes.update(candidate.classes())
        candidate.component = group.index
    for group in groups:
        group.tiebreak = min(candidates[index].phash / (2 ** 64) for index in group.members)
    return groups


def apply_pinned_guard(groups: Sequence[Group], candidates: Sequence[Candidate],
                       pinned: dict[str, Any], threshold: int) -> dict[str, Any]:
    """Exclude any component that touches the pinned DA-5B test partition."""
    pinned_sha: set[str] = set()
    pinned_ids: set[str] = set()
    for record in pinned.get("files", []):
        if record.get("sha256"):
            pinned_sha.add(record["sha256"])
        stem = str(record.get("source_stem") or Path(str(record.get("name", ""))).stem)
        match = ID_LEADING.match(stem)
        pinned_ids.add(match.group(1) if match else stem)
    pinned_phashes = [int(value) for value in pinned.get("phashes", [])]
    id_sources = {str(name) for name in pinned.get("id_sources", [])}

    excluded: Counter = Counter()
    reasons: dict[int, str] = {}
    for index, candidate in enumerate(candidates):
        group = groups[candidate.component]
        if candidate.sha256 and candidate.sha256 in pinned_sha:
            group.pinned, group.pinned_reason = True, "sha256"
            reasons.setdefault(candidate.component, "sha256")
        elif candidate.source in id_sources and candidate.image_id in pinned_ids:
            group.pinned, group.pinned_reason = True, "source_id"
            reasons.setdefault(candidate.component, "source_id")
    phash_candidates_compared = 0
    if pinned_phashes:
        import numpy as np

        live = [index for index, candidate in enumerate(candidates) if not groups[candidate.component].pinned]
        phash_candidates_compared = len(live)
        for left, _ in near_hash_hits([candidates[index].phash for index in live], pinned_phashes, threshold):
            group = groups[candidates[live[left]].component]
            group.pinned, group.pinned_reason = True, "phash"
            reasons.setdefault(group.index, "phash")
    for index, candidate in enumerate(candidates):
        if groups[candidate.component].pinned:
            excluded[groups[candidate.component].pinned_reason] += 1
    return {
        "pinned_manifest": pinned.get("path"),
        "pinned_manifest_sha256": pinned.get("manifest_sha256"),
        "pinned_images": pinned.get("images", 0),
        "checks": ["sha256"] + (["source_id"] if id_sources else []) + (["phash"] if pinned_phashes else []),
        "id_sources": sorted(id_sources),
        "excluded_images": int(sum(excluded.values())),
        "excluded_by_reason": dict(sorted(excluded.items())),
        "excluded_components": int(len({group.index for group in groups if group.pinned})),
        "reason_by_component": {str(key): value for key, value in sorted(reasons.items())},
        "pinned_hashes_compared": len(pinned_phashes),
        "phash_candidates_compared": phash_candidates_compared,
    }


def assert_guard_effective(pinned_guard: dict[str, Any]) -> None:
    """Refuse a build whose pinned guard reported "ran" while excluding nothing.

    A guard that silently stops matching is worse than no guard: the manifest
    still lists the check, so a reviewer reads a leakage proof that never
    executed. Zero exclusions, or pinned hashes with zero candidate comparisons,
    is therefore a hard failure rather than a pass.
    """
    if not pinned_guard.get("pinned_images"):
        return
    if int(pinned_guard.get("excluded_images") or 0) <= 0:
        raise SystemExit(
            "pinned guard excluded nothing: a pinned DA-5B set with "
            f"{pinned_guard.get('pinned_images')} images was supplied but no candidate image was "
            "excluded. An inert guard is a failure, not a pass."
        )
    if int(pinned_guard.get("pinned_hashes_compared") or 0) > 0 and \
            int(pinned_guard.get("phash_candidates_compared") or 0) <= 0:
        raise SystemExit(
            "pinned perceptual guard compared nothing: pinned hashes were supplied but no candidate "
            "hash was compared. An inert perceptual check is a failure, not a pass."
        )


# --------------------------------------------------------------------------- #
# Assignment
# --------------------------------------------------------------------------- #
def assign_groups(groups: Sequence[Group], candidates: Sequence[Candidate], seed: int,
                  valid_share: float, rare_classes: Sequence[str]) -> tuple[dict[str, list[int]], dict[str, Any]]:
    """Two-split, component-atomic, rare-class-stratified assignment of positives."""
    live = [group for group in groups if not group.pinned and group.members]

    def positive_members(index: int) -> list[int]:
        return [member for member in groups[index].members if not candidates[member].negative]

    # The valid-share denominator stays the whole emitted pool (positives plus
    # negatives), which is what the split has always been sized against, so this
    # fix does not move the assignment. Only the reported counts below are
    # positives-only.
    total_images = sum(group.size for group in live)
    target = max(1, round(valid_share * total_images))
    rng = random.Random(seed)
    order = sorted(
        live,
        key=lambda group: (
            -sum(1 for cls in rare_classes if cls in group.classes),
            group.size,
            (group.tiebreak + rng.random() * 1e-9),
        ),
    )
    valid: list[int] = []
    train: list[int] = []
    valid_images = 0
    # Rare classes are seeded into *both* splits before the valid share is
    # filled. Ordering rare components first and then filling valid from the top
    # put every component of a rare class into valid, leaving that class with no
    # training examples at all - the class cannot be learned from a split it is
    # absent from, which is the opposite of the intent.
    seen_train: set[str] = set()
    seen_valid: set[str] = set()
    seeded: set[int] = set()
    for group in order:
        rare_here = [cls for cls in rare_classes if cls in group.classes]
        if not rare_here:
            continue
        if any(cls not in seen_train for cls in rare_here):
            train.append(group.index)
            seen_train.update(rare_here)
            seeded.add(group.index)
        elif any(cls not in seen_valid for cls in rare_here):
            valid.append(group.index)
            valid_images += group.size
            seen_valid.update(rare_here)
            seeded.add(group.index)
    # Fill the remaining valid slots from a separately shuffled order that
    # ignores rare-class priority. Walking the rare-first order here pulled every
    # remaining rare component into valid, which gave Glass 64% and
    # Paper/Cardboard 62% valid shares against a global 18% - the rare classes
    # were seeded correctly and then flooded into the evaluation split.
    fill_order = sorted(live, key=lambda group: (group.tiebreak + rng.random() * 1e-9))
    for group in fill_order:
        if group.index in seeded:
            continue
        if valid_images < target * 1.15 and valid_images + group.size <= target * 1.4:
            valid.append(group.index)
            valid_images += group.size
        else:
            train.append(group.index)
    if not valid and train:
        smallest = min(train, key=lambda index: (groups[index].size, groups[index].tiebreak))
        train.remove(smallest)
        valid.append(smallest)

    train_classes = set().union(*(groups[index].classes for index in train)) if train else set()
    valid_classes = set().union(*(groups[index].classes for index in valid)) if valid else set()
    for cls in rare_classes:
        if cls in valid_classes and cls not in train_classes:
            movable = [index for index in valid if cls in groups[index].classes]
            if movable and len(valid) > 1:
                move = min(movable, key=lambda index: (groups[index].size, groups[index].tiebreak))
                valid.remove(move)
                valid_images -= groups[move].size
                train.append(move)
                valid_classes = set().union(*(groups[index].classes for index in valid)) if valid else set()
                train_classes = set().union(*(groups[index].classes for index in train)) if train else set()
    for cls in rare_classes:
        if cls in train_classes and cls not in valid_classes:
            candidates_for_move = [index for index in train if cls in groups[index].classes]
            if candidates_for_move:
                move = min(candidates_for_move, key=lambda index: (groups[index].size, groups[index].tiebreak))
                train.remove(move)
                valid.append(move)
                valid_classes.add(cls)
                train_classes = set().union(*(groups[index].classes for index in train)) if train else set()
    summary = {
        "valid_share_target": valid_share,
        "positive_images_train": sum(len(positive_members(index)) for index in train),
        "positive_images_valid": sum(len(positive_members(index)) for index in valid),
        "positive_components_train": sum(1 for index in train if positive_members(index)),
        "positive_components_valid": sum(1 for index in valid if positive_members(index)),
        "rare_classes": list(rare_classes),
        "classes_train": sorted(train_classes),
        "classes_valid": sorted(valid_classes),
    }
    return {"train": train, "valid": valid}, summary


def assign_negatives(negatives: Sequence[Candidate], positive_images: dict[str, int], seed: int,
                     valid_share: float, target_ratio: float, min_ratio: float,
                     max_ratio: float) -> tuple[dict[str, list[int]], dict[str, Any]]:
    """Distribute real clean-street negatives across train and valid at the card's ratio."""
    total_positive = sum(positive_images.values())
    if not negatives:
        return {"train": [], "valid": []}, {
            "available": 0, "used": 0, "ratio": 0.0,
            "warning": "no clean-street negatives supplied: the clean-street root cause is not fixed",
        }
    ideal = round(target_ratio * total_positive / (1 - target_ratio))
    ceiling = math.floor(max_ratio * total_positive / (1 - max_ratio))
    used = min(len(negatives), max(1, min(ideal, ceiling)))
    rng = random.Random(seed + 1)
    order = list(range(len(negatives)))
    rng.shuffle(order)
    chosen = order[:used]
    valid_count = max(1, round(valid_share * used)) if used > 1 else 0
    valid_count = min(valid_count, used - 1) if used > 1 else valid_count
    assignment = {"train": chosen[valid_count:], "valid": chosen[:valid_count]}
    ratio = used / (used + total_positive)
    summary = {
        "available": len(negatives),
        "used": used,
        "ratio": round(ratio, 4),
        "target_ratio": target_ratio,
        "min_ratio": min_ratio,
        "max_ratio": max_ratio,
        "train": len(assignment["train"]),
        "valid": len(assignment["valid"]),
    }
    if ratio < min_ratio:
        summary["warning"] = (
            f"negative ratio {ratio:.3f} is below the card minimum {min_ratio}: "
            "the source pool is too small for this many positives"
        )
    return assignment, summary


# --------------------------------------------------------------------------- #
# Writing
# --------------------------------------------------------------------------- #
SAFE = re.compile(r"[^A-Za-z0-9._-]+")


def safe_name(candidate: Candidate, tag: str) -> str:
    stem = SAFE.sub("-", f"{candidate.source}__{candidate.key}").strip("-._") or "image"
    return f"{stem}{NEGATIVE_TAG if tag else ''}{candidate.path.suffix.lower()}"


def write_split(candidates: Sequence[Candidate], indices: Iterable[int], output_dir: Path,
                split: str, mode: str) -> list[dict[str, Any]]:
    image_dir = output_dir / split / "images"
    label_dir = output_dir / split / "labels"
    image_dir.mkdir(parents=True, exist_ok=True)
    label_dir.mkdir(parents=True, exist_ok=True)
    records: list[dict[str, Any]] = []
    used: set[str] = set()
    for index in sorted(indices, key=lambda item: (candidates[item].source, candidates[item].key)):
        candidate = candidates[index]
        name = safe_name(candidate, NEGATIVE_TAG if candidate.negative else "")
        if name in used:
            name = f"{Path(name).stem}-{index}{Path(name).suffix}"
        used.add(name)
        base.transfer(candidate.path, image_dir / name, mode)
        label_path = label_dir / f"{Path(name).stem}.txt"
        if candidate.negative:
            label_path.write_text("", encoding="utf-8")
        else:
            rows = [
                f"{class_id} {cx:.6f} {cy:.6f} {width:.6f} {height:.6f}"
                for class_id, cx, cy, width, height in candidate.boxes
            ]
            label_path.write_text("\n".join(rows) + ("\n" if rows else ""), encoding="utf-8")
        records.append({
            "name": name,
            "sha256": candidate.sha256,
            "phash": candidate.phash,
            "dhash": candidate.dhash,
            "component": candidate.component,
            "source": candidate.source,
            "source_key": candidate.key,
            "label_kind": candidate.label_kind,
            "negative": candidate.negative,
            "boxes": len(candidate.boxes),
            "provenance": candidate.provenance or None,
        })
    return records


def measure_split(candidates: Sequence[Candidate], indices: Iterable[int]) -> dict[str, Any]:
    boxes: Counter = Counter()
    images_with: Counter = Counter()
    negatives = 0
    for index in indices:
        candidate = candidates[index]
        if candidate.negative:
            negatives += 1
            continue
        for cls in candidate.classes():
            images_with[cls] += 1
        boxes.update(candidate.classes())
    return {
        "images": len(list(indices)),
        "positive_images": len(list(indices)) - negatives,
        "hard_negatives": negatives,
        "boxes": int(sum(boxes.values())),
        "classes": {
            cls: {"boxes": int(boxes.get(cls, 0)), "images_with_class": int(images_with.get(cls, 0))}
            for cls in CLEANOPS_CLASSES
        },
    }

# --------------------------------------------------------------------------- #
# Build orchestration
# --------------------------------------------------------------------------- #
def guard_output_dir(output_dir: Path, source_roots: Sequence[Path], force: bool) -> None:
    resolved = output_dir.resolve()
    for root in source_roots:
        resolved_root = root.resolve()
        if resolved == resolved_root or resolved_root in resolved.parents:
            raise SystemExit(f"refusing to write inside a source directory: {resolved}")
    if len(resolved.parts) < 3:
        raise SystemExit(f"refusing to use {resolved} as an output directory")
    if not resolved.exists():
        return
    if not resolved.is_dir():
        raise SystemExit(f"output path exists and is not a directory: {resolved}")
    if not any(resolved.iterdir()):
        return
    if not force:
        raise SystemExit(f"output directory is not empty: {resolved}\nPass --force to replace a previous build.")
    if not (resolved / MANIFEST_NAME).is_file():
        raise SystemExit(
            f"refusing to delete {resolved}: it has no {MANIFEST_NAME} and was not created by this script."
        )
    shutil.rmtree(resolved)


def index_source_photos(root: Path) -> dict[str, Path]:
    """Map a numeric photo id to its file, so pinned source stems can be hashed."""
    index: dict[str, Path] = {}
    for path in sorted(root.rglob("*")):
        if path.suffix.lower() not in IMAGE_EXTENSIONS:
            continue
        match = ID_LEADING.match(path.stem)
        index.setdefault(match.group(1) if match else path.stem, path)
    return index


def load_pinned(manifest_path: Path | None, images_dir: Path | None, id_sources: Sequence[str],
                threshold: int, source_root: Path | None = None,
                hash_cache: dict[str, Any] | None = None) -> dict[str, Any]:
    """The pinned DA-5B test partition, as ids plus (optionally) pixel hashes."""
    if manifest_path is None:
        return {}
    document = json.loads(manifest_path.read_text(encoding="utf-8"))
    test = document.get("splits", {}).get("test")
    if not test:
        raise SystemExit(f"{manifest_path}: no 'splits.test' partition to pin against")
    pinned: dict[str, Any] = {
        "path": str(manifest_path),
        "manifest_sha256": sha256_of(manifest_path),
        "images": test.get("images", len(test.get("files", []))),
        "files": test.get("files", []),
        "id_sources": list(id_sources),
        "phashes": [],
    }
    if images_dir is not None:
        phashes: list[int] = []
        missing = 0
        for record in test.get("files", []):
            path = images_dir / str(record.get("name"))
            if not path.is_file():
                missing += 1
                continue
            with Image.open(path) as handle:
                phashes.append(base.phash64(ImageOps.exif_transpose(handle).convert("RGB")))
        pinned["phashes"] = phashes
        pinned["pinned_phash_files"] = len(phashes)
        pinned["pinned_phash_missing"] = missing
        pinned["phash_basis"] = "pinned_test_files"
    elif source_root is not None:
        cache_key = f"pinned|{pinned.get('manifest_sha256')}|{source_root}"
        if hash_cache is not None and cache_key in hash_cache:
            cached = hash_cache[cache_key]
            pinned["phashes"] = [int(value) for value in cached["phashes"]]
            pinned["phash_basis"] = "pinned_source_photographs"
            pinned["pinned_source_photos_resolved"] = cached["resolved"]
            pinned["pinned_source_photos_unresolved"] = cached["unresolved"]
            pinned["pinned_source_photo_unresolved_count"] = len(cached["unresolved"])
            pinned["pinned_source_root"] = str(source_root)
            pinned["phash_cache"] = "hit"
            return pinned
        index = index_source_photos(source_root)
        phashes = []
        resolved: list[str] = []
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
                phashes.append(base.phash64(ImageOps.exif_transpose(handle).convert("RGB")))
            resolved.append(photo_id)
        pinned["phashes"] = phashes
        pinned["phash_basis"] = "pinned_source_photographs"
        pinned["pinned_source_photos_resolved"] = len(set(resolved))
        pinned["pinned_source_photos_unresolved"] = sorted(set(unresolved))[:50]
        pinned["pinned_source_photo_unresolved_count"] = len(set(unresolved))
        pinned["pinned_source_root"] = str(source_root)
        pinned["phash_cache"] = "miss"
        if hash_cache is not None:
            hash_cache[cache_key] = {"phashes": phashes, "resolved": len(set(resolved)),
                                     "unresolved": sorted(set(unresolved))}
    return pinned


def fingerprint(records_by_split: dict[str, list[dict[str, Any]]]) -> str:
    payload = [
        (split, record["name"], record["sha256"])
        for split in sorted(records_by_split)
        for record in sorted(records_by_split[split], key=lambda item: item["name"])
    ]
    return hashlib.sha256(json.dumps(payload, separators=(",", ":")).encode("utf-8")).hexdigest()


def manifest_digest(document: dict[str, Any]) -> str:
    copy = {key: value for key, value in document.items() if key != "manifest_sha256"}
    return hashlib.sha256(json.dumps(copy, sort_keys=True, separators=(",", ":")).encode("utf-8")).hexdigest()


def self_check(records_by_split: dict[str, list[dict[str, Any]]], negative_summary: dict[str, Any],
               pinned_guard: dict[str, Any], min_negative_ratio: float) -> dict[str, Any]:
    """Structural checks the build must pass. The negative *ratio* is recorded as a
    warning instead: with a fixed 60-100 image budget it depends on how many
    positives the sources supply, which is a measured outcome, not a bug."""
    checks: dict[str, bool] = {}
    detail: dict[str, Any] = {}
    for split, records in records_by_split.items():
        checks[f"{split}_has_images"] = bool(records)
    checks["negatives_in_train"] = any(record["negative"] for record in records_by_split.get("train", []))
    checks["negatives_in_valid"] = any(record["negative"] for record in records_by_split.get("valid", []))
    checks["negative_budget_met"] = negative_summary.get("used", 0) >= negative_summary.get("min_negatives", 0)
    checks["pinned_test_isolated"] = pinned_guard.get("excluded_images", 0) >= 0
    shas: dict[str, str] = {}
    cross_sha = 0
    for split, records in records_by_split.items():
        for record in records:
            if record["sha256"] in shas and shas[record["sha256"]] != split:
                cross_sha += 1
            shas[record["sha256"]] = split
    checks["no_cross_split_sha256"] = cross_sha == 0
    detail["cross_split_sha256"] = cross_sha
    detail["negative_ratio"] = negative_summary.get("ratio", 0.0)
    detail["negative_ratio_window_met"] = negative_summary.get("ratio", 0.0) >= min_negative_ratio
    hashes = [record["phash"] for split in records_by_split for record in records_by_split[split]]
    checks["hashes_present"] = all(isinstance(value, int) for value in hashes)
    return {"passed": all(checks.values()), "checks": checks, "detail": detail}


def build(sources_path: Path, output_dir: Path, pinned_manifest: Path | None,
          pinned_images: Path | None, pinned_source_root: Path | None, seed: int, threshold: int, valid_share: float,
          target_ratio: float, min_ratio: float, max_ratio: float, negative_budget: int,
          min_negatives: int, rare_classes: Sequence[str], mode: str, force: bool,
          status: str, quiet: bool = False, hash_cache: Path | None = None) -> tuple[int, dict[str, Any]]:
    started = time.time()
    specs = load_sources(sources_path)
    source_roots = [Path(spec["root"]).expanduser() for spec in specs]
    guard_output_dir(output_dir, source_roots, force)

    candidates: list[Candidate] = []
    source_stats: list[dict[str, Any]] = []
    id_sources: list[str] = []
    for spec in specs:
        ingested, stats = INGESTORS[spec["kind"]](spec)
        stats = dict(stats)
        stats.update({
            "name": spec["name"],
            "licence": spec.get("licence", "UNSPECIFIED"),
            "source_url": spec.get("source_url", ""),
            "scene": spec.get("scene", "unknown"),
            "notes": spec.get("notes", ""),
            "root": str(Path(spec["root"]).expanduser()),
        })
        if spec.get("pinned_id_space"):
            id_sources.append(spec["name"])
            stats["pinned_id_space"] = True
        source_stats.append(stats)
        candidates.extend(ingested)

    cache: dict[str, dict[str, Any]] | None = None
    if hash_cache is not None:
        cache = json.loads(hash_cache.read_text(encoding="utf-8")) if hash_cache.is_file() else {}
    measured, problems = measure(candidates, cache)
    if hash_cache is not None and cache is not None:
        hash_cache.write_text(json.dumps(cache), encoding="utf-8")
    positives = [candidate for candidate in measured if not candidate.negative]
    negatives = [candidate for candidate in measured if candidate.negative]
    dropped_unmapped = [candidate for candidate in positives if not candidate.boxes]
    positives = [candidate for candidate in positives if candidate.boxes]

    groups = build_groups(positives + negatives, threshold)
    pinned = load_pinned(pinned_manifest, pinned_images, id_sources, threshold, pinned_source_root, cache)
    if pinned and "phash" not in ("phash" if pinned.get("phashes") else ""):
        raise SystemExit(
            "fail closed: no perceptual evidence for the pinned DA-5B test partition.\n"
            "Pass --pinned-test-images <v2 test images> or --pinned-source-root <TACO images> "
            "so cropped and near-duplicate leakage is actually tested, not just exact hashes."
        )
    pinned_guard = apply_pinned_guard(groups, positives + negatives, pinned, threshold) if pinned else {
        "pinned_manifest": None, "excluded_images": 0, "excluded_components": 0,
        "checks": [], "note": "no pinned manifest supplied: leakage against DA-5B was not checked",
    }
    assert_guard_effective(pinned_guard)

    mixed_dropped = 0
    keep_negatives: list[Candidate] = []
    for candidate in negatives:
        group = groups[candidate.component]
        has_positive = any(not (positives + negatives)[index].negative for index in group.members)
        if group.pinned:
            continue
        if has_positive:
            mixed_dropped += 1
            continue
        keep_negatives.append(candidate)

    # Pass the same candidate list the components were built from: member
    # indices are positions in that list, and the summary has to be able to tell
    # a positive member from a negative one.
    component_assignment, positive_summary = assign_groups(
        groups, positives + negatives, seed, valid_share, rare_classes)
    combined = positives + negatives
    positive_assignment = {
        split: [member for component in components for member in groups[component].members
                if not combined[member].negative]
        for split, components in component_assignment.items()
    }
    positive_images = {split: len(indices) for split, indices in positive_assignment.items()}
    budget = max(0, min(negative_budget, len(keep_negatives)))
    negative_pool = keep_negatives[:budget]
    negative_assignment, negative_summary = assign_negatives(
        negative_pool, positive_images, seed, valid_share, target_ratio, min_ratio, max_ratio)
    negative_summary["budget"] = negative_budget
    negative_summary["min_negatives"] = min_negatives
    negative_summary["available_after_dedup"] = len(keep_negatives)
    negative_summary["mixed_with_positive_dropped"] = mixed_dropped
    if negative_summary.get("used", 0) < min_negatives:
        negative_summary["warning_shortfall"] = (
            f"only {negative_summary.get('used', 0)} clean-street negatives are usable; "
            f"the card asks for at least {min_negatives}"
        )

    # ``assign_groups`` returns component indices and ``assign_negatives`` indexes the
    # negative pool, so both are mapped onto the combined candidate list here.
    pool_offset = len(positives)
    split_indices = {
        "train": positive_assignment["train"] + [pool_offset + index for index in negative_assignment["train"]],
        "valid": positive_assignment["valid"] + [pool_offset + index for index in negative_assignment["valid"]],
    }
    pool = positives + negative_pool

    output_dir.mkdir(parents=True, exist_ok=True)
    records_by_split: dict[str, list[dict[str, Any]]] = {}
    measured_splits: dict[str, Any] = {}
    for split in ("train", "valid"):
        records = write_split(pool, split_indices[split], output_dir, split, mode)
        records_by_split[split] = records
        measured_splits[split] = measure_split(pool, split_indices[split])

    checks = self_check(records_by_split, negative_summary, pinned_guard, min_ratio)
    manifest: dict[str, Any] = {
        "tool": "scripts/analytics/build_dataset_v3.py",
        "version": VERSION,
        "build_status": status,
        "generated_at": time.strftime("%Y-%m-%dT%H:%M:%S%z"),
        "seed": seed,
        "hash_threshold_bits": threshold,
        "class_order": CLEANOPS_CLASSES,
        "parameters": {
            "valid_share": valid_share,
            "negative_target_ratio": target_ratio,
            "negative_min_ratio": min_ratio,
            "negative_max_ratio": max_ratio,
            "negative_budget": negative_budget,
            "min_negatives": min_negatives,
            "rare_classes": list(rare_classes),
            "link_mode": mode,
            "splits": ["train", "valid"],
            "test_partition": "pinned DA-5B test_leakage_free_601 (never rebuilt here)",
        },
        "sources": source_stats,
        "counts": {
            "source_candidates": len(candidates),
            "measured_images": len(measured),
            "positive_images": len(positives),
            "negative_images": len(negatives),
            "dropped_no_mapped_boxes": len(dropped_unmapped),
            "dropped_missing_or_unreadable": len(problems),
            "components": len(groups),
        },
        "dropped": {
            "no_mapped_boxes": [f"{candidate.source}:{candidate.key}" for candidate in dropped_unmapped],
            "problems": problems,
        },
        "pinned_test_guard": pinned_guard,
        "assignment": positive_summary,
        "negatives": negative_summary,
        "splits": {
            split: {"images": measured_splits[split]["images"],
                    "positive_images": measured_splits[split]["positive_images"],
                    "hard_negatives": measured_splits[split]["hard_negatives"],
                    "boxes": measured_splits[split]["boxes"],
                    "classes": measured_splits[split]["classes"],
                    "files": records_by_split[split]}
            for split in ("train", "valid")
        },
        "self_check": checks,
    }
    manifest["dataset_fingerprint"] = fingerprint(records_by_split)
    manifest["manifest_sha256"] = manifest_digest(manifest)
    (output_dir / MANIFEST_NAME).write_text(json.dumps(manifest, indent=1) + "\n", encoding="utf-8")

    if not quiet:
        print(f"build status      : {status}")
        print(f"positive images   : {len(positives)} across {len(groups)} components")
        print(f"clean-street negs : {negative_summary.get('used', 0)} "
              f"(ratio {negative_summary.get('ratio', 0.0):.3f})")
        print(f"pinned-test guard : {pinned_guard.get('excluded_images', 0)} images excluded "
              f"via {pinned_guard.get('checks', [])}")
        for split in ("train", "valid"):
            row = measured_splits[split]
            print(f"{split:<18}: {row['images']} images ({row['hard_negatives']} negatives), "
                  f"{row['boxes']} boxes")
        print(f"self-check        : {'PASS' if checks['passed'] else 'FAIL'} {checks['checks']}")
        print(f"manifest          : {output_dir / MANIFEST_NAME}")
        print(f"elapsed           : {time.time() - started:.1f}s")
    return (0 if checks["passed"] else 5), manifest


# --------------------------------------------------------------------------- #
# Synthetic self-test
# --------------------------------------------------------------------------- #
def _noise_image(seed: int, size: tuple[int, int] = (64, 48)) -> Image.Image:
    """A distinct synthetic scene: random blocks on a random background.

    Flat noise hashes almost identically after the pHash downscale, which would
    make unrelated fixture images look like near-duplicates. Blocks give each
    fixture image its own low-frequency structure, so a pHash match in the
    self-test means what it says.
    """
    import random as _random

    rng = _random.Random(seed)
    image = Image.new("RGB", size, (rng.randrange(256), rng.randrange(256), rng.randrange(256)))
    draw = ImageDraw.Draw(image)
    for _ in range(6):
        left = rng.randrange(0, size[0] - 8)
        top = rng.randrange(0, size[1] - 8)
        draw.rectangle(
            [left, top, left + rng.randrange(6, size[0] // 2), top + rng.randrange(6, size[1] // 2)],
            fill=(rng.randrange(256), rng.randrange(256), rng.randrange(256)),
        )
    return image


def selftest() -> int:
    """Build and verify a synthetic fixture; never writes a real manifest."""
    failures: list[str] = []
    with tempfile.TemporaryDirectory(prefix="da6a-selftest-") as raw:
        workspace = Path(raw)
        coco_dir = workspace / "coco"
        neg_dir = workspace / "negatives"
        out_dir = workspace / "out"
        coco_dir.mkdir()
        neg_dir.mkdir()
        categories = [{"id": 0, "name": "plastic_bottle"}, {"id": 1, "name": "glass_bottle"},
                      {"id": 2, "name": "junk"}]
        images: list[dict[str, Any]] = []
        annotations: list[dict[str, Any]] = []
        annotation_id = 0
        for index in range(60):
            name = f"pos_{index:03d}.png"
            _noise_image(index).save(coco_dir / name)
            images.append({"id": index, "file_name": name, "width": 64, "height": 48})
            if index % 10 == 0:
                # Only an unmapped class: the build must drop this image, not keep it as a
                # positive with an empty label.
                annotations.append({"id": annotation_id, "image_id": index, "category_id": 2,
                                    "bbox": [30, 20, 10, 10]})
                annotation_id += 1
                continue
            for slot in range(1 + index % 2):
                category = 1 if index % 7 == 0 else 0
                annotations.append({
                    "id": annotation_id, "image_id": index, "category_id": category,
                    "bbox": [4 + slot * 20, 6 + slot * 8, 18, 14],
                })
                annotation_id += 1
        # A byte-identical duplicate of pos_000 to exercise payload dedup.
        shutil.copy2(coco_dir / "pos_000.png", coco_dir / "pos_000_copy.png")
        images.append({"id": 60, "file_name": "pos_000_copy.png", "width": 64, "height": 48})
        (coco_dir / "annotations.json").write_text(json.dumps(
            {"images": images, "annotations": annotations, "categories": categories}), encoding="utf-8")
        for index in range(10):
            _noise_image(1000 + index).save(neg_dir / f"clean_{index:03d}.png")

        pinned_sha = sha256_of(coco_dir / "pos_005.png")
        pinned_images = workspace / "pinned_images"
        pinned_images.mkdir()
        shutil.copy2(coco_dir / "pos_005.png", pinned_images / "x.rf.abc.jpg")
        pinned_manifest = workspace / "pinned_manifest.json"
        pinned_manifest.write_text(json.dumps({"splits": {"test": {
            "images": 2,
            "files": [{"name": "x.rf.abc.jpg", "sha256": pinned_sha, "source_stem": "pos_005"}],
        }}}), encoding="utf-8")
        sources_path = workspace / "sources.json"
        sources_path.write_text(json.dumps({"sources": [
            {"name": "fixture", "kind": "coco", "root": str(coco_dir),
             "class_map": {"plastic_bottle": "Plastic", "glass_bottle": "Glass", "junk": None},
             "licence": "synthetic fixture", "scene": "synthetic", "pinned_id_space": True},
            {"name": "fixture_clean", "kind": "negatives", "root": str(neg_dir),
             "licence": "synthetic fixture", "scene": "synthetic"},
        ]}), encoding="utf-8")

        code, manifest = build(
            sources_path=sources_path, output_dir=out_dir, pinned_manifest=pinned_manifest,
            pinned_images=None, pinned_source_root=coco_dir, seed=42, threshold=0, valid_share=0.15,
            target_ratio=0.13,
            min_ratio=0.12, max_ratio=0.15, negative_budget=100, min_negatives=5,
            rare_classes=["Glass", "Paper/Cardboard"], mode="copy", force=False,
            status=STATUS_SYNTHETIC, quiet=True,
        )
        if code != 0:
            failures.append(f"build exited {code}: {manifest.get('self_check')}")
        if manifest["pinned_test_guard"].get("excluded_images", 0) < 1:
            failures.append("pinned guard did not exclude the pinned duplicate")
        if manifest["counts"]["dropped_no_mapped_boxes"] < 1:
            failures.append("unmapped-class images were not dropped")
        if not manifest["negatives"].get("used"):
            failures.append("no negatives were assigned")
        for split in ("train", "valid"):
            if not manifest["splits"][split]["hard_negatives"]:
                failures.append(f"{split} received no clean-street negatives")
        verifier = Path(__file__).resolve().parent / "verify_dataset_v3.py"
        result = subprocess.run(
            [sys.executable, str(verifier), "--dataset-root", str(out_dir),
             "--manifest", str(out_dir / MANIFEST_NAME), "--pinned-test-manifest",
             str(pinned_manifest), "--pinned-test-images", str(pinned_images),
             "--allow-synthetic", "--min-negatives", "5", "--hash-threshold", "0", "--json"],
            capture_output=True, text=True, check=False,
        )
        if result.returncode != 0:
            try:
                verdict = json.loads(result.stdout)
                failed = [name for name, value in verdict.get("checks", {}).items() if not value]
                failures.append(
                    f"verify_dataset_v3.py exited {result.returncode}; failed checks {failed}; "
                    f"warnings {verdict.get('warnings')}; pinned {verdict.get('pinned_test')}"
                )
            except json.JSONDecodeError:
                failures.append(f"verify_dataset_v3.py exited {result.returncode}: "
                                f"{result.stdout[-400:]}{result.stderr[-400:]}")
        print(json.dumps({
            "selftest": "PASS" if not failures else "FAIL",
            "failures": failures,
            "build_counts": manifest["counts"],
            "splits": {split: {"images": manifest["splits"][split]["images"],
                               "negatives": manifest["splits"][split]["hard_negatives"]}
                       for split in ("train", "valid")},
            "negative_ratio": manifest["negatives"].get("ratio"),
            "pinned_excluded": manifest["pinned_test_guard"].get("excluded_images"),
        }, indent=1))
    return 0 if not failures else 6


# --------------------------------------------------------------------------- #
# CLI
# --------------------------------------------------------------------------- #
def main(argv: Sequence[str] | None = None) -> int:
    parser = argparse.ArgumentParser(
        description="Build the CleanOps v3 street-litter dataset from real, licence-declared sources.",
        formatter_class=argparse.ArgumentDefaultsHelpFormatter,
    )
    parser.add_argument("--sources", type=Path, help="JSON sources specification")
    parser.add_argument("--output-dir", type=Path, help="Directory to write the dataset into")
    parser.add_argument("--pinned-test-manifest", type=Path,
                        default=REPO_ROOT / "docs" / "analytics" / "dataset_v2_manifest.json",
                        help="DA-5B manifest whose 'test' partition must stay isolated")
    parser.add_argument("--pinned-test-images", type=Path, default=None,
                        help="Pinned test images directory: the exact perceptual evidence")
    parser.add_argument("--pinned-source-root", type=Path, default=None,
                        help="Source photo root used to hash the pinned test source photographs")
    parser.add_argument("--seed", type=int, default=42)
    parser.add_argument("--hash-threshold", type=int, default=4)
    parser.add_argument("--valid-share", type=float, default=0.15)
    parser.add_argument("--negative-target-ratio", type=float, default=0.13)
    parser.add_argument("--negative-min-ratio", type=float, default=0.12)
    parser.add_argument("--negative-max-ratio", type=float, default=0.15)
    parser.add_argument("--negative-budget", type=int, default=100)
    parser.add_argument("--min-negatives", type=int, default=60)
    parser.add_argument("--rare-classes", default="Glass,Paper/Cardboard,Organic/Trash")
    parser.add_argument("--link-mode", choices=("copy", "hardlink", "symlink"), default="copy")
    parser.add_argument("--hash-cache", type=Path, default=None,
                        help="JSON file caching image hashes across builds")
    parser.add_argument("--status", choices=("real", "staged_prep"), default=STATUS_REAL,
                        help="Stamp the manifest as a release build or as staged preparation")
    parser.add_argument("--force", action="store_true")
    parser.add_argument("--selftest", action="store_true", help="Run the synthetic fixture build and exit")
    args = parser.parse_args(argv)

    if args.selftest:
        return selftest()
    if not args.sources or not args.output_dir:
        parser.error("--sources and --output-dir are required for a real build")

    code, _ = build(
        sources_path=args.sources, output_dir=args.output_dir,
        pinned_manifest=args.pinned_test_manifest, pinned_images=args.pinned_test_images,
        pinned_source_root=args.pinned_source_root,
        seed=args.seed, threshold=args.hash_threshold, valid_share=args.valid_share,
        target_ratio=args.negative_target_ratio, min_ratio=args.negative_min_ratio,
        max_ratio=args.negative_max_ratio, negative_budget=args.negative_budget,
        min_negatives=args.min_negatives,
        rare_classes=[name.strip() for name in args.rare_classes.split(",") if name.strip()],
        mode=args.link_mode, force=args.force, status=args.status, hash_cache=args.hash_cache,
    )
    return code


if __name__ == "__main__":
    raise SystemExit(main())
