"""Regression tests for the DA-6A v3 pinned-test guard.

These exist because the guard went quiet twice while still reporting that it
had run: once when candidate source keys gained a batch directory (the pinned
id was read from the whole key, so the id extraction never matched), and once
by design in a build that could exclude nothing and still pass. A guard that
lists itself in the manifest while doing nothing is worse than no guard, so
both are pinned here as hard failures.
"""
from __future__ import annotations

import importlib.util
import pathlib
import sys

import pytest

MODULE_PATH = pathlib.Path(__file__).resolve().parents[1] / "scripts" / "analytics" / "build_dataset_v3.py"
spec = importlib.util.spec_from_file_location("build_dataset_v3", MODULE_PATH)
base = importlib.util.module_from_spec(spec)
sys.modules[spec.name] = base  # dataclasses resolve their module through sys.modules
spec.loader.exec_module(base)


def make_candidate(key: str, source: str = "taco", phash: int = 0) -> "base.Candidate":
    return base.Candidate(source=source, path=pathlib.Path(f"/tmp/{pathlib.Path(key).name}.jpg"),
                          key=key, boxes=[(0, 0.5, 0.5, 0.1, 0.1)], sha256=f"sha-{key}", phash=phash)


def make_pinned(stem: str, phashes: list[int] | None = None) -> dict:
    return {
        "path": "docs/analytics/dataset_v2_manifest.json",
        "manifest_sha256": "deadbeef",
        "images": 601,
        "files": [{"name": f"{stem}_JPG.rf.abc.jpg", "source_stem": stem, "sha256": "pinned-sha"}],
        "phashes": list(phashes or []),
        "id_sources": ["taco"],
    }


def test_image_id_reads_the_file_name_not_the_source_key():
    """A batch-qualified key must still yield the numeric TACO photo id."""
    candidate = make_candidate("batch_7/000042")
    assert candidate.image_id == "000042"


def test_pinned_id_guard_excludes_a_matching_photo_and_names_the_id():
    """A pinned photo present in the pool must be excluded by source id."""
    # Distinct, far-apart hashes so the two photos stay separate components and
    # the test measures the id guard, not a perceptual merge.
    candidates = [make_candidate("batch_3/000042", phash=0xAAAAAAAAAAAAAAAA),
                  make_candidate("batch_3/000777", phash=0x5555555555555555)]
    groups = base.build_groups(candidates, threshold=4)
    guard = base.apply_pinned_guard(groups, candidates, make_pinned("000042_JPG_jpg"), threshold=4)

    assert guard["excluded_images"] == 1
    assert guard["excluded_by_reason"].get("source_id") == 1
    assert "000042" not in [candidate.image_id for candidate in candidates if not groups[candidate.component].pinned]
    base.assert_guard_effective(guard)  # must not raise


def test_pinned_phash_guard_excludes_a_near_duplicate():
    """A perceptual near-duplicate of a pinned photo must be excluded by pHash."""
    phash = 0b1010101010101010101010101010101010101010101010101010101010101010
    candidates = [make_candidate("batch_9/009999", phash=phash)]
    groups = base.build_groups(candidates, threshold=4)
    guard = base.apply_pinned_guard(groups, candidates, make_pinned("000042_JPG_jpg", [phash]), threshold=4)

    assert guard["excluded_by_reason"].get("phash") == 1
    assert guard["phash_candidates_compared"] == 1
    assert guard["pinned_hashes_compared"] == 1
    base.assert_guard_effective(guard)  # must not raise


def test_inert_pinned_guard_is_a_hard_failure():
    """A guard that excluded nothing while a pinned set was supplied must fail."""
    inert = {
        "pinned_manifest": "docs/analytics/dataset_v2_manifest.json",
        "pinned_images": 601,
        "excluded_images": 0,
        "excluded_components": 0,
        "checks": ["sha256", "source_id", "phash"],
        "pinned_hashes_compared": 601,
        "phash_candidates_compared": 0,
    }
    with pytest.raises(SystemExit):
        base.assert_guard_effective(inert)


def test_pinned_hashes_with_zero_comparisons_is_a_hard_failure():
    """Pinned hashes supplied but nothing compared must fail even with exclusions."""
    guard = {
        "pinned_manifest": "docs/analytics/dataset_v2_manifest.json",
        "pinned_images": 601,
        "excluded_images": 3,
        "excluded_components": 3,
        "checks": ["sha256", "source_id", "phash"],
        "pinned_hashes_compared": 601,
        "phash_candidates_compared": 0,
    }
    with pytest.raises(SystemExit):
        base.assert_guard_effective(guard)


def test_no_pinned_set_supplied_is_not_an_error():
    """Without a pinned set the guard has nothing to prove; it must not raise."""
    base.assert_guard_effective({"pinned_images": 0, "excluded_images": 0})
