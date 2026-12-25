"""Tests for POST /api/v1/verify-cleanup (stub model and URL fetcher, no weights or network)."""
from __future__ import annotations

import importlib.util
import io
import sys
from pathlib import Path

import numpy as np
from fastapi.testclient import TestClient
from PIL import Image

_spec = importlib.util.spec_from_file_location("cleanops_verify_helpers",
                                               Path(__file__).with_name("test_inference_api.py"))
helpers = importlib.util.module_from_spec(_spec)
sys.modules[_spec.name] = helpers
_spec.loader.exec_module(helpers)
app_module = helpers.inference_app

BEFORE, AFTER = "http://93.184.216.34/before.jpg", "http://93.184.216.34/after.jpg"
BOXES = [(10 + i * 100, 10, 80 + i * 100, 80, 0.9, 0) for i in range(4)]


def photo(seed: int, fmt: str = "PNG", quality: int = 95) -> bytes:
    """Textured (sharp) image; different seeds give different scenes."""
    blocks = np.random.default_rng(seed).integers(0, 256, (12, 16, 3), dtype=np.uint8)
    img = Image.fromarray(blocks).resize((640, 480), Image.Resampling.NEAREST)
    buf = io.BytesIO()
    img.save(buf, format=fmt, quality=quality)
    return buf.getvalue()


class SequenceModel:
    """Returns the next list of boxes on each call (warm-up excluded)."""
    names = helpers.CLASS_NAMES

    def __init__(self, *calls):
        self.calls = list(calls)

    def predict(self, source, **kwargs):
        rows = [] if source.size == (64, 64) else self.calls.pop(0)
        return [helpers._FakeResult(rows, source.size)]


def verify(before, after, after_boxes=(), headers=None, body=None, **settings):
    images = {BEFORE: before, AFTER: after}
    app = app_module.create_app(
        app_module.Settings(model_path=Path("stub.pt"), **settings),
        model_loader=lambda path: SequenceModel(BOXES, list(after_boxes)),
        url_fetcher=lambda url, limit, timeout: images[url])
    with TestClient(app) as client:
        return client.post("/api/v1/verify-cleanup", headers=headers or {},
                           json=body or {"before_url": BEFORE, "after_url": AFTER})


def test_waste_cleared():
    data = verify(photo(1), photo(2)).json()
    assert (data["before_count"], data["after_count"]) == (4, 0)
    assert data["cleared"] and not data["duplicate_suspect"] and not data["blur_warning"]
    assert (data["after_severity_score"], data["after_severity_level"]) == (0.0, "LOW")
    assert data["audit_summary"] == "Cleared: 4 waste items reduced to 0."


def test_residual_waste():
    data = verify(photo(1), photo(2), after_boxes=BOXES[:2]).json()
    assert data["after_count"] == 2 and not data["cleared"]


def test_identical_and_reencoded_are_duplicates():
    for after in (photo(1), photo(1, "JPEG", 60)):
        data = verify(photo(1), after).json()
        assert data["duplicate_suspect"] and not data["cleared"]


def test_blank_after_photo_warns():
    buf = io.BytesIO()
    Image.new("RGB", (640, 480)).save(buf, format="PNG")
    assert verify(photo(1), buf.getvalue()).json()["blur_warning"]


def test_internal_key():
    assert verify(photo(1), photo(2), internal_key="s").status_code == 401
    bad = {"X-CleanOps-Internal-Key": "x"}
    assert verify(photo(1), photo(2), internal_key="s", headers=bad).status_code == 403


def test_ssrf_url_rejected():
    body = {"before_url": BEFORE, "after_url": "http://127.0.0.1/a.jpg"}
    assert verify(photo(1), photo(2), body=body).status_code == 400
