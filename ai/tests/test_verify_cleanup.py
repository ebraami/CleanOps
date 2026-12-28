"""Tests for POST /api/v1/verify-cleanup (stub model and URL fetcher, no weights or network)."""
from __future__ import annotations

import importlib.util
import io
import sys
from pathlib import Path

import numpy as np
import pytest
from fastapi.testclient import TestClient
from PIL import Image, ImageEnhance, ImageFilter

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


def verify(before, after, after_boxes=(), before_boxes=BOXES, headers=None, body=None,
           url_fetcher=None, model_loader=None, **settings):
    images = {BEFORE: before, AFTER: after}
    app = app_module.create_app(
        app_module.Settings(model_path=Path("stub.pt"), **settings),
        model_loader=model_loader or (lambda path: SequenceModel(list(before_boxes), list(after_boxes))),
        url_fetcher=url_fetcher or (lambda url, limit, timeout: images[url]))
    with TestClient(app) as client:
        return client.post("/api/v1/verify-cleanup", headers=headers or {},
                           json=body or {"before_url": BEFORE, "after_url": AFTER})


def test_waste_cleared():
    data = verify(photo(1), photo(2)).json()
    assert (data["before_count"], data["after_count"]) == (4, 0)
    assert data["cleared"] and not data["duplicate_suspect"] and not data["blur_warning"]
    assert (data["after_severity_score"], data["after_severity_level"]) == (0.0, "LOW")
    assert data["audit_summary"] == "Cleared: 4 waste items reduced to 0."


def test_residual_waste_and_tau_det_threshold():
    res = verify(photo(1), photo(2), after_boxes=BOXES[:2])
    assert res.status_code == 200
    data = res.json()
    assert data["after_count"] == 2 and not data["cleared"]
    assert data["after_severity_score"] > 0.0
    assert data["audit_summary"] == "Residual waste detected: 2 items still present."

    # Singular grammar when 1 confident residual item remains
    one = verify(photo(1), photo(2), after_boxes=BOXES[:1]).json()
    assert one["after_count"] == 1 and one["audit_summary"] == "Residual waste detected: 1 item still present."

    # Sub-threshold detection (< TAU_DET = 0.40) does not fail cleanup or trigger nonzero severity
    weak = [(10, 10, 100, 100, 0.30, 0)]
    weak_res = verify(photo(1), photo(2), after_boxes=weak).json()
    assert weak_res["after_count"] == 0 and weak_res["cleared"]
    assert weak_res["after_severity_score"] == 0.0


def test_identical_reencoded_and_brightened_are_duplicates():
    img = Image.open(io.BytesIO(photo(1)))
    bright = ImageEnhance.Brightness(img).enhance(1.25)
    bright_buf = io.BytesIO()
    bright.save(bright_buf, format="JPEG", quality=60)

    for after in (photo(1), photo(1, "JPEG", 60), bright_buf.getvalue()):
        data = verify(photo(1), after).json()
        assert data["duplicate_suspect"] and not data["cleared"]
        assert data["similarity_score"] >= 0.875


def test_blank_and_blurry_after_photos_warn():
    buf = io.BytesIO()
    Image.new("RGB", (640, 480)).save(buf, format="PNG")
    blank_res = verify(photo(1), buf.getvalue()).json()
    assert blank_res["blur_warning"]
    assert not blank_res["cleared"]
    assert "blank or unreadable" in blank_res["audit_summary"].lower()

    # Non-blank heavily blurred photo exercises Laplacian variance path cleanly
    blurry = Image.open(io.BytesIO(photo(2))).filter(ImageFilter.GaussianBlur(radius=8))
    blurry_buf = io.BytesIO()
    blurry.save(blurry_buf, format="PNG")
    blur_res = verify(photo(1), blurry_buf.getvalue()).json()
    assert blur_res["blur_warning"]


def test_internal_key():
    assert verify(photo(1), photo(2), internal_key="s").status_code == 401
    bad = {"X-CleanOps-Internal-Key": "x"}
    assert verify(photo(1), photo(2), internal_key="s", headers=bad).status_code == 403
    ok = {"X-CleanOps-Internal-Key": "s"}
    assert verify(photo(1), photo(2), internal_key="s", headers=ok).status_code == 200


def test_ssrf_blocks_before_fetch_and_upstream_errors():
    calls = []

    def tracking_fetcher(url, limit, timeout):
        calls.append(url)
        return photo(1)

    for bad_url in ("http://127.0.0.1/a.jpg", "http://localhost/a.jpg"):
        r = verify(photo(1), photo(2), body={"before_url": BEFORE, "after_url": bad_url},
                   url_fetcher=tracking_fetcher)
        assert r.status_code == 400
    assert calls == []

    for code, detail in [(413, "too large"), (415, "unsupported"), (502, "bad gateway")]:
        def fail_fetcher(url, limit, timeout, c=code, d=detail):
            raise app_module.ImageDecodeError(c, d)
        assert verify(photo(1), photo(2), url_fetcher=fail_fetcher).status_code == code

    assert verify(photo(1), b"not-an-image").status_code == 400

    def missing_model(path):
        raise FileNotFoundError(str(path))
    assert verify(photo(1), photo(2), model_loader=missing_model).status_code == 503
