"""Unit tests for the leakage-free split builder.

The tests build a small synthetic TACO_clean-style export (dummy JPEG files and
YOLO label files) so they run in a second without the real dataset. They prove
the property that matters: images linked by a shared ``.rf.`` source stem, or by
a pHash distance within the threshold, always land in the same split, and the
builder never touches the source export.

Run from the repository root:

    pytest -q tests/test_build_leakage_free_split.py
"""

from __future__ import annotations

import hashlib
import importlib.util
import io
import json
import sys
from pathlib import Path

import numpy as np
import pytest
import yaml
from PIL import Image, ImageDraw, ImageFilter

SCRIPT = Path(__file__).resolve().parents[1] / "scripts" / "analytics" / "build_leakage_free_split.py"
CLEANOPS_NAMES = ["Plastic", "Paper/Cardboard", "Glass", "Metal", "Organic/Trash"]
TACO_18_NAMES = [
    "Aluminium foil", "Bottle cap", "Bottle", "Broken glass", "Can", "Carton",
    "Cigarette", "Cup", "Lid", "Other litter", "Other plastic", "Paper",
    "Plastic bag - wrapper", "Plastic container", "Pop tab", "Straw",
    "Styrofoam piece", "Unlabeled litter",
]
TACO_18_TO_5 = [3, 0, 0, 2, 3, 1, 4, 0, 0, 4, 0, 1, 0, 0, 3, 0, 0, 4]


def load_builder():
    """Import the builder module by path (no package __init__ needed)."""
    spec = importlib.util.spec_from_file_location("build_leakage_free_split", SCRIPT)
    assert spec and spec.loader
    module = importlib.util.module_from_spec(spec)
    sys.modules[spec.name] = module
    spec.loader.exec_module(module)
    return module


builder = load_builder()


# --------------------------------------------------------------------------- #
# Synthetic dataset
# --------------------------------------------------------------------------- #
def _structured_image(seed: int, size: int = 64) -> Image.Image:
    """A smooth, structured image so perceptual hashes are stable and meaningful."""
    rng = np.random.default_rng(seed)
    canvas = Image.new("RGB", (size, size), (30, 40, 50))
    draw = ImageDraw.Draw(canvas)
    for band in range(6):
        shade = int(40 + band * 30)
        draw.rectangle([0, band * size // 6, size, (band + 1) * size // 6],
                       fill=(shade, shade // 2, 255 - shade))
    for _ in range(4):
        x0 = int(rng.integers(4, size - 20))
        y0 = int(rng.integers(4, size - 20))
        draw.ellipse([x0, y0, x0 + int(rng.integers(8, 18)), y0 + int(rng.integers(8, 18))],
                     fill=tuple(int(v) for v in rng.integers(0, 255, 3)))
    return canvas


def _noise_image(seed: int, size: int = 64) -> Image.Image:
    rng = np.random.default_rng(seed)
    array = rng.integers(0, 255, (size, size, 3), dtype=np.uint8)
    return Image.fromarray(array, "RGB")


def _write(path: Path, image: Image.Image, boxes: list[tuple[int, float, float, float, float]]) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    image.save(path, format="JPEG", quality=92)
    label = path.parent.parent / "labels" / f"{path.stem}.txt"
    label.parent.mkdir(parents=True, exist_ok=True)
    label.write_text(
        "".join(f"{cls} {cx:.6f} {cy:.6f} {w:.6f} {h:.6f}\n" for cls, cx, cy, w, h in boxes),
        encoding="utf-8",
    )


def _find_near_duplicate(base: Image.Image, target_min: int = 1, target_max: int = 4) -> Image.Image | None:
    """Return a re-encoded copy of ``base`` whose pHash sits in [min, max] bits away.

    Real TACO exports hold several re-encodes of one photograph, so JPEG quality
    changes, a slight blur and a small brightness shift are the realistic knobs.
    """
    array = np.asarray(base, dtype=np.int16)
    candidates: list[Image.Image] = []
    for quality in (30, 40, 50, 60, 75, 85):
        buffer = io.BytesIO()
        base.save(buffer, format="JPEG", quality=quality)
        buffer.seek(0)
        candidates.append(Image.open(buffer).convert("RGB"))
    for radius in (0.5, 1.0, 1.5, 2.0):
        candidates.append(base.filter(ImageFilter.GaussianBlur(radius)))
    for shift in range(2, 60, 2):
        candidates.append(Image.fromarray(np.clip(array + shift, 0, 255).astype(np.uint8), "RGB"))
    for candidate in candidates:
        distance = (builder.phash64(candidate) ^ builder.phash64(base)).bit_count()
        if target_min <= distance <= target_max:
            return candidate
    return None


@pytest.fixture()
def synthetic_dataset(tmp_path: Path) -> dict:
    """A synthetic export: stem groups, a pHash-only pair, rare-class images."""
    root = tmp_path / "TACO_clean"
    images = root / "train" / "images"

    # 1. A stem group: three visually unrelated images that share one .rf. stem.
    for index, seed in enumerate((11, 12, 13)):
        _write(images / f"A_jpg.rf.{index:032x}.jpg", _structured_image(seed),
               [(0, 0.5, 0.5, 0.2, 0.2)])

    # 2. A pHash-only group: different stems, near-identical pixels.
    base = _structured_image(99)
    _write(images / "B_jpg.rf.00000000000000000000000000000001.jpg", base,
           [(1, 0.4, 0.4, 0.3, 0.3)])
    near = _find_near_duplicate(base)
    assert near is not None, "fixture could not produce a 1-4 bit pHash neighbour"
    _write(images / "C_jpg.rf.00000000000000000000000000000002.jpg", near,
           [(1, 0.4, 0.4, 0.3, 0.3)])
    _write(images / "D_jpg.rf.00000000000000000000000000000003.jpg", base,
           [(1, 0.4, 0.4, 0.3, 0.3)])

    # 3. Unrelated single-image components, some carrying the rare Glass class.
    glass_files: list[str] = []
    for index in range(12):
        name = f"glass_{index:03d}_jpg.rf.{index:032x}.jpg"
        _write(images / name, _structured_image(500 + index),
               [(2, 0.5, 0.5, 0.05, 0.05), (0, 0.2, 0.2, 0.1, 0.1)])
        glass_files.append(name)
    for index in range(88):
        name = f"plain_{index:03d}_jpg.rf.{index + 1000:032x}.jpg"
        class_id = 4 if index % 3 == 0 else 0
        _write(images / name, _noise_image(9000 + index),
               [(class_id, 0.5, 0.5, 0.3, 0.3)])

    (root / "data.yaml").write_text(
        yaml.safe_dump({"path": ".", "train": "train/images", "val": "valid/images",
                        "test": "test/images", "nc": 5, "names": CLEANOPS_NAMES},
                       sort_keys=False),
        encoding="utf-8",
    )
    return {
        "root": root,
        "glass_files": glass_files,
        "linked_stem": ["A_jpg.rf.%032x.jpg" % index for index in range(3)],
        "linked_hash": [
            "B_jpg.rf.00000000000000000000000000000001.jpg",
            "C_jpg.rf.00000000000000000000000000000002.jpg",
            "D_jpg.rf.00000000000000000000000000000003.jpg",
        ],
    }


def _snapshot(root: Path) -> dict[str, str]:
    return {
        str(path.relative_to(root)): hashlib.sha256(path.read_bytes()).hexdigest()
        for path in sorted(root.rglob("*")) if path.is_file()
    }


def _run(dataset: dict, output: Path, **kwargs) -> dict:
    return builder.build_split(
        source_root=dataset["root"],
        output_dir=output,
        seed=kwargs.pop("seed", 42),
        threshold=kwargs.pop("threshold", 4),
        class_mapping=kwargs.pop("class_mapping", dataset["root"].parent / "no_mapping.json"),
        **kwargs,
    )


def _split_of(report: dict, output: Path) -> dict[str, str]:
    manifest = json.loads((output / "split_manifest.json").read_text(encoding="utf-8"))
    return {entry["name"]: split for split, rows in manifest["splits"].items() for entry in rows}


# --------------------------------------------------------------------------- #
# Tests
# --------------------------------------------------------------------------- #
def test_components_keep_linked_stems_and_hashes_in_one_split(synthetic_dataset, tmp_path):
    output = tmp_path / "out"
    report = _run(synthetic_dataset, output)

    placement = _split_of(report, output)
    stem_splits = {placement[name] for name in synthetic_dataset["linked_stem"]}
    hash_splits = {placement[name] for name in synthetic_dataset["linked_hash"]}

    assert len(stem_splits) == 1, f"stem group was split: {stem_splits}"
    assert len(hash_splits) == 1, f"pHash group was split: {hash_splits}"
    assert report["leakage_verification"]["passed"] is True
    assert report["leakage_verification"]["cross_split_source_stem_groups"] == 0
    assert report["leakage_verification"]["cross_split_phash_pairs"] == 0
    assert report["linking"]["components"] < report["linking"]["images"]


def test_near_duplicate_pair_is_linked_by_hash_not_only_by_stem(synthetic_dataset, tmp_path):
    """B, C and D have different stems, so only the pHash edge can join them."""
    records = []
    for name in synthetic_dataset["linked_hash"]:
        path = synthetic_dataset["root"] / "train" / "images" / name
        with Image.open(path) as handle:
            records.append((name, builder.phash64(handle.convert("RGB"))))
    distances = {
        f"{records[0][0]}~{records[1][0]}": (records[0][1] ^ records[1][1]).bit_count(),
        f"{records[0][0]}~{records[2][0]}": (records[0][1] ^ records[2][1]).bit_count(),
    }
    assert any(0 < distance <= 4 for distance in distances.values()), distances
    assert len({builder.source_stem(name) for name, _ in records}) == 3


def test_split_ratios_and_rare_class_stratification(synthetic_dataset, tmp_path):
    output = tmp_path / "out"
    report = _run(synthetic_dataset, output)
    splits = report["split_summary"]["splits"]

    total_images = sum(splits[split]["images"] for split in ("train", "valid", "test"))
    assert total_images == report["linking"]["images"]
    assert all(splits[split]["images"] > 0 for split in ("train", "valid", "test"))
    assert 0.60 <= splits["train"]["images"] / total_images <= 0.92
    for split in ("valid", "test"):
        assert splits[split]["classes"]["Glass"]["boxes"] > 0, (
            f"Glass is missing from {split}: {splits[split]['classes']['Glass']}"
        )
    assert splits["train"]["classes"]["Glass"]["boxes"] > 0


def test_same_seed_is_deterministic_and_source_is_untouched(synthetic_dataset, tmp_path):
    before = _snapshot(synthetic_dataset["root"])
    first = _run(synthetic_dataset, tmp_path / "one", seed=7)
    second = _run(synthetic_dataset, tmp_path / "two", seed=7)
    after = _snapshot(synthetic_dataset["root"])

    assert before == after, "the builder modified the source export"
    assert _split_of(first, tmp_path / "one") == _split_of(second, tmp_path / "two")


def test_output_layout_matches_audit_expectations(synthetic_dataset, tmp_path):
    output = tmp_path / "out"
    report = _run(synthetic_dataset, output)

    document = yaml.safe_load((output / "data.yaml").read_text(encoding="utf-8"))
    assert document["names"] == CLEANOPS_NAMES
    assert document["train"] == "train/images"
    assert document["val"] == "valid/images"
    assert document["test"] == "test/images"

    for split in ("train", "valid", "test"):
        image_dir = output / split / "images"
        label_dir = output / split / "labels"
        assert image_dir.is_dir() and label_dir.is_dir()
        for image_path in image_dir.iterdir():
            assert (label_dir / f"{image_path.stem}.txt").is_file()
    source_label = (synthetic_dataset["root"] / "train" / "labels"
                    / ("A_jpg.rf.%032x.txt" % 0))
    placed = next((output / split / "labels" / source_label.name
                   for split in ("train", "valid", "test")
                   if (output / split / "labels" / source_label.name).is_file()), None)
    assert placed is not None
    assert placed.read_bytes() == source_label.read_bytes()
    assert (output / "split_report.json").is_file()
    assert report["duplicate_filenames_skipped"] == []


def test_eighteen_class_mapping_is_resolved(synthetic_dataset, tmp_path):
    """The real export carries 18 TACO ids; ai/class_mapping.json maps them to 5."""
    mapping = tmp_path / "class_mapping.json"
    mapping.write_text(json.dumps({
        "cleanops_classes": {str(i): name for i, name in enumerate(CLEANOPS_NAMES)},
        "taco_class_id_to_cleanops_id": {str(i): value for i, value in enumerate(TACO_18_TO_5)},
    }), encoding="utf-8")

    root = synthetic_dataset["root"]
    (root / "data.yaml").write_text(
        yaml.safe_dump({"path": ".", "train": "train/images", "val": "valid/images",
                        "test": "test/images", "nc": 18, "names": TACO_18_NAMES}, sort_keys=False),
        encoding="utf-8",
    )
    # Re-label every image with the 18-class ids: Broken glass (3) -> Glass (2).
    for label in (root / "train" / "labels").glob("*.txt"):
        rows = []
        for line in label.read_text(encoding="utf-8").splitlines():
            parts = line.split()
            if not parts:
                continue
            clean_id = int(parts[0])
            source_id = TACO_18_TO_5.index(clean_id)
            rows.append(" ".join([str(source_id)] + parts[1:]))
        label.write_text("\n".join(rows) + "\n", encoding="utf-8")

    report = _run(synthetic_dataset, tmp_path / "out18", class_mapping=mapping)
    assert report["source_split_names"] == TACO_18_NAMES
    assert report["cleanops_class_per_source_id"][3] == "Glass"
    assert report["split_summary"]["splits"]["test"]["classes"]["Glass"]["boxes"] > 0


def test_refuses_to_overwrite_unmanaged_directory(synthetic_dataset, tmp_path):
    output = tmp_path / "occupied"
    output.mkdir()
    (output / "keep.txt").write_text("do not delete", encoding="utf-8")
    with pytest.raises(SystemExit):
        _run(synthetic_dataset, output, force=True)
    assert (output / "keep.txt").is_file()


def test_refuses_output_inside_source(synthetic_dataset):
    with pytest.raises(SystemExit):
        _run(synthetic_dataset, synthetic_dataset["root"] / "clean")


def test_dry_run_writes_nothing(synthetic_dataset, tmp_path):
    output = tmp_path / "never"
    report = _run(synthetic_dataset, output, dry_run=True)
    assert report["dry_run"] is True
    assert not output.exists()
    assert report["leakage_verification"]["passed"] is True


def test_cli_runs_and_writes_report(synthetic_dataset, tmp_path, capsys):
    output = tmp_path / "cli"
    exit_code = builder.main([
        "--source-root", str(synthetic_dataset["root"]),
        "--output-dir", str(output),
        "--seed", "3",
        "--class-mapping", str(tmp_path / "absent.json"),
    ])
    captured = capsys.readouterr()
    assert exit_code == 0
    assert (output / "data.yaml").is_file()
    payload = json.loads(captured.out)
    assert payload["seed"] == 3
    assert payload["leakage_verification"]["passed"] is True
