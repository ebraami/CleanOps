"""
Contract tests for POST /api/v1/detect-url (FastAPI AI service, ai/inference/app.py).

Checks, against docs/diagrtest_detect_url_contract.pyams/api-contract-overview.png (section 5):
  * JSON field parity: /detect-url returns the same DetectResponse as /detect
  * SSRF protection: localhost / private / link-local / non-http URLs are rejected
    BEFORE any download; Firebase Storage HTTPS URLs are accepted
  * Timeout handling when the remote host is slow
  * Zero-detection fallback: severity.score == 0

Run from the repository root:
    pip install pytest fastapi httpx pillow numpy python-multipart
    pytest ai/tests/test_detect_url_contract.py -v

No model weights and no network are needed (fake model + fake fetcher).
"""
import io
import socket
import sys
from contextlib import contextmanager
from pathlib import Path

import numpy as np
import pytest
from fastapi.testclient import TestClient
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parents[2]))

import ai.inference.app as app_module  # noqa: E402
from ai.inference.app import ImageDecodeError, Settings, create_app  # noqa: E402
from ai.inference.severity_calculator import calculate_severity  # noqa: E402

W, H = 640, 480
CLASS_NAMES = {0: "Plastic", 1: "Paper/Cardboard", 2: "Glass", 3: "Metal", 4: "Organic/Trash"}

# ---- Contract (docs/diagrams/api-contract-overview.png, section 5) ----------------
# detect-url -> "downloads image safely & returns identical DetectResponse JSON";
# DetectResponse = detections[], summary.total_coverage_ratio, severity.{score, level, dominant_class}
CONTRACT_REQUIRED = {
    "": {"detections", "summary", "severity"},
    "summary": {"total_coverage_ratio"},
    "severity": {"score", "level", "dominant_class"},
}
# ---- Full schema as implemented by DetectResponse in app.py (snapshot) -------------
EXPECTED_TOP = {"image", "model", "detections", "summary", "severity", "report_flags", "inference_ms"}
EXPECTED_DETECTION = {"id", "class_id", "class_name", "confidence", "bbox", "bbox_normalized",
                      "area_px", "coverage_ratio", "flags"}
EXPECTED_SUMMARY = {"detection_count", "total_coverage_ratio", "class_counts"}
EXPECTED_SEVERITY = {"score", "level", "dominant_class", "worst_hazard_class"}
LEVELS = {"LOW", "MEDIUM", "HIGH", "CRITICAL"}


# ---- Fakes --------------------------------------------------------------------------
class FakeBoxes:
    def __init__(self, dets):
        # dets: list of (x1, y1, x2, y2, conf, cls_id)
        arr = np.array(dets, dtype=float).reshape(-1, 6)
        self.xyxy, self.conf, self.cls = arr[:, :4], arr[:, 4], arr[:, 5].astype(int)


class FakeResult:
    def __init__(self, dets):
        self.boxes, self.names = FakeBoxes(dets), CLASS_NAMES


class FakeModel:
    names = CLASS_NAMES

    def __init__(self, dets=()):
        self.dets = list(dets)

    def predict(self, **kwargs):
        return [FakeResult(self.dets)]


def png_bytes(w=W, h=H):
    buf = io.BytesIO()
    Image.new("RGB", (w, h), (90, 90, 90)).save(buf, "PNG")
    return buf.getvalue()


class RecordingFetcher:
    """Replaces the network download; records every call."""
    def __init__(self, data=None, error=None):
        self.data, self.error, self.calls = data if data is not None else png_bytes(), error, []

    def __call__(self, url, max_bytes, timeout_s):
        self.calls.append((url, max_bytes, timeout_s))
        if self.error:
            raise self.error
        return self.data


@contextmanager
def client_for(dets=(), fetcher=None, loader=None):
    settings = Settings(model_path=Path("fake_model.pt"))
    app = create_app(settings=settings,
                     model_loader=loader or (lambda p: FakeModel(dets)),
                     url_fetcher=fetcher or RecordingFetcher())
    with TestClient(app) as client:
        yield client


GLASS_DET = [(100, 100, 300, 300, 0.90, 2)]                      # 1 glass item
THREE_DETS = [(0, 0, 200, 200, 0.9, 0), (250, 50, 400, 250, 0.8, 2), (420, 300, 600, 460, 0.7, 3)]


def post_url(client, url="https://firebasestorage.googleapis.com/v0/b/x/o/a.png?alt=media"):
    return client.post("/api/v1/detect-url", json={"image_url": url})


def key_structure(obj):
    """Recursive key
