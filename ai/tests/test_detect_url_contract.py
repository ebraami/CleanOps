"""
Contract tests for POST /api/v1/detect-url (FastAPI AI service, ai/inference/app.py).

Checks, against docs/diagrams/api-contract-overview.png (section 5):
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
from ai.inference.app import ImageDecodeError, Settings, create_app, validate_image_url  # noqa: E402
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
    """Recursive key skeleton so two responses can be compared field-for-field."""
    if isinstance(obj, dict):
        return {k: key_structure(v) for k, v in sorted(obj.items())}
    if isinstance(obj, list):
        return [key_structure(obj[0])] if obj else []
    return type(obj).__name__


# ==== 1. Field parity ===============================================================
def test_response_has_all_contract_required_fields():
    with client_for(THREE_DETS) as c:
        body = post_url(c).json()
    assert CONTRACT_REQUIRED[""] <= set(body)
    assert CONTRACT_REQUIRED["summary"] <= set(body["summary"])
    assert CONTRACT_REQUIRED["severity"] <= set(body["severity"])
    assert isinstance(body["detections"], list)


def test_response_matches_implemented_schema_exactly():
    with client_for(THREE_DETS) as c:
        r = post_url(c)
    assert r.status_code == 200
    body = r.json()
    assert set(body) == EXPECTED_TOP
    assert set(body["summary"]) == EXPECTED_SUMMARY
    assert set(body["severity"]) == EXPECTED_SEVERITY
    assert len(body["detections"]) == 3
    for d in body["detections"]:
        assert set(d) == EXPECTED_DETECTION
        assert set(d["bbox"]) == {"x1", "y1", "x2", "y2"}
        assert set(d["bbox_normalized"]) == {"x_center", "y_center", "width", "height"}


def test_field_types_and_ranges():
    with client_for(THREE_DETS) as c:
        body = post_url(c).json()
    assert isinstance(body["severity"]["score"], float) and 0.0 <= body["severity"]["score"] <= 10.0
    assert body["severity"]["level"] in LEVELS
    assert isinstance(body["severity"]["dominant_class"], str)
    assert 0.0 <= body["summary"]["total_coverage_ratio"] <= 1.0
    assert body["summary"]["detection_count"] == len(body["detections"]) == 3
    assert body["image"] == {"width": W, "height": H}
    assert all(0.0 <= d["confidence"] <= 1.0 for d in body["detections"])


def test_detect_url_and_detect_return_identical_structure():
    """Contract: detect-url returns 'identical DetectResponse JSON' to the multipart /detect."""
    with client_for(THREE_DETS) as c:
        r_url = post_url(c)
        r_file = c.post("/api/v1/detect", files={"file": ("a.png", png_bytes(), "image/png")})
    assert r_url.status_code == r_file.status_code == 200
    a, b = r_url.json(), r_file.json()
    assert key_structure(a) == key_structure(b)
    a.pop("inference_ms"), b.pop("inference_ms")          # timing is the only value that may differ
    assert a == b


def test_severity_matches_severity_calculator():
    with client_for(GLASS_DET) as c:
        body = post_url(c).json()
    expected = calculate_severity(body["summary"]["total_coverage_ratio"], "glass", 1)
    assert body["severity"]["score"] == expected["severity_score"]
    assert body["severity"]["level"] == expected["severity_level"]
    assert body["severity"]["dominant_class"] == "Glass"


# ==== 2. Zero-detection fallback ======================================================
def test_zero_detections_gives_severity_zero():
    with client_for(dets=[]) as c:
        r = post_url(c)
    assert r.status_code == 200
    body = r.json()
    assert body["detections"] == []
    assert body["summary"]["detection_count"] == 0
    assert body["summary"]["total_coverage_ratio"] == 0.0
    assert body["severity"]["score"] == 0
    assert body["severity"]["level"] == "LOW"
    assert body["severity"]["dominant_class"] is None
    assert "no_waste_detected" in body["report_flags"]


# ==== 3. SSRF protection ==============================================================
REJECTED_URLS = [
    "http://localhost/x.jpg",
    "http://127.0.0.1/x.jpg",
    "http://127.0.0.1:8000/health",
    "http://10.0.0.5/x.jpg",
    "http://172.16.0.1/x.jpg",
    "http://192.168.1.10/x.jpg",
    "http://169.254.169.254/latest/meta-data/",        # cloud metadata endpoint
    "http://0.0.0.0/x.jpg",
    "http://[::1]/x.jpg",
    "http://[::ffff:127.0.0.1]/x.jpg",                  # IPv4-mapped IPv6 loopback
    "http://2130706433/x.jpg",                          # 127.0.0.1 written as a decimal integer
    "http://user:pass@firebasestorage.googleapis.com/x.jpg",   # credentials in URL
    "file:///etc/passwd",
    "ftp://example.com/x.jpg",
    "not a url",
]


@pytest.mark.parametrize("url", REJECTED_URLS)
def test_ssrf_urls_are_rejected_before_any_download(url):
    fetcher = RecordingFetcher()
    with client_for(THREE_DETS, fetcher=fetcher) as c:
        r = post_url(c, url)
    assert r.status_code == 400, f"{url} was not rejected (status {r.status_code})"
    assert fetcher.calls == [], f"{url}: the server tried to download it"


FIREBASE_URLS = [
    "https://firebasestorage.googleapis.com/v0/b/cleanops.appspot.com/o/reports%2Fabc.jpg?alt=media&token=t0k3n",
    "https://storage.googleapis.com/cleanops.appspot.com/reports/abc.jpg",
    "https://cleanops.firebasestorage.app/reports/abc.jpg",
]


@pytest.mark.parametrize("url", FIREBASE_URLS)
def test_firebase_https_urls_are_accepted(url, monkeypatch):
    # Resolve every hostname to a public address so the test needs no network.
    monkeypatch.setattr(socket, "getaddrinfo",
                        lambda host, port, *a, **k: [(socket.AF_INET, socket.SOCK_STREAM, 6, "", ("142.250.74.46", 443))])
    fetcher = RecordingFetcher()
    with client_for(THREE_DETS, fetcher=fetcher) as c:
        r = post_url(c, url)
    assert r.status_code == 200
    assert [call[0] for call in fetcher.calls] == [url]


def test_default_fetcher_does_not_follow_redirects(monkeypatch):
    """A public URL that redirects to http://127.0.0.1/ must not be followed."""
    seen = {}

    class FakeResp:
        status_code = 302
        headers = {"location": "http://127.0.0.1/admin", "content-type": "text/html"}
        def iter_bytes(self, chunk_size=0):
            return iter(())
        def __enter__(self): return self
        def __exit__(self, *a): return False

    def fake_stream(method, url, **kwargs):
        seen.update(kwargs)
        return FakeResp()

    monkeypatch.setattr(app_module.httpx, "stream", fake_stream)
    with pytest.raises(ImageDecodeError):
        app_module.default_url_fetcher("https://example.com/x.jpg", 1024, 5.0)
    assert seen.get("follow_redirects") is False


# ==== 4. Timeout handling ==============================================================
def test_fetcher_is_called_with_timeout_and_size_limit():
    fetcher = RecordingFetcher()
    with client_for(THREE_DETS, fetcher=fetcher) as c:
        post_url(c)
    _, max_bytes, timeout_s = fetcher.calls[0]
    assert timeout_s == 10.0
    assert max_bytes == 10 * 1024 * 1024


def test_remote_timeout_returns_gateway_error_not_500(monkeypatch):
    def fake_stream(*a, **k):
        raise app_module.httpx.ReadTimeout("timed out")
    monkeypatch.setattr(app_module.httpx, "stream", fake_stream)
    # use the REAL default fetcher so the httpx timeout path is exercised
    app = create_app(Settings(model_path=Path("fake_model.pt")),
                     model_loader=lambda p: FakeModel(THREE_DETS))
    monkeypatch.setattr(socket, "getaddrinfo",
                        lambda host, port, *a, **k: [(socket.AF_INET, socket.SOCK_STREAM, 6, "", ("142.250.74.46", 443))])
    with TestClient(app) as c:
        r = post_url(c)
    assert r.status_code in (502, 504)                    # 502 today; 504 would also be acceptable
    assert "Timeout" in r.json()["detail"]


def test_fetch_error_from_fetcher_is_passed_through():
    err = ImageDecodeError(502, "Could not fetch image URL: ConnectTimeout")
    with client_for(THREE_DETS, fetcher=RecordingFetcher(error=err)) as c:
        r = post_url(c)
    assert r.status_code == 502 and "ConnectTimeout" in r.json()["detail"]


# ==== 5. Other error paths (contract: 400 / 422 / 503) =====================================
def test_non_image_download_returns_400():
    with client_for(THREE_DETS, fetcher=RecordingFetcher(data=b"<html>not an image</html>")) as c:
        assert post_url(c).status_code == 400


def test_missing_image_url_returns_422():
    with client_for(THREE_DETS) as c:
        assert c.post("/api/v1/detect-url", json={}).status_code == 422


def test_model_not_loaded_returns_503():
    def broken_loader(path):
        raise FileNotFoundError("no weights")
    with client_for(loader=broken_loader) as c:
        assert post_url(c).status_code == 503


# ==== 6. Edge cases added for PR #17 (review fixes) ========================================
def _public_dns(monkeypatch):
    """Resolve every hostname to a public address so these tests need no network."""
    monkeypatch.setattr(socket, "getaddrinfo",
                        lambda host, port, *a, **k: [(socket.AF_INET, socket.SOCK_STREAM, 6, "", ("142.250.74.46", 443))])


def test_clean_empty_street_photo_returns_valid_200_with_no_waste_flag():
    """A photo with no waste -> valid 200, empty detections, severity 0 / LOW, no crash."""
    with client_for(dets=[], fetcher=RecordingFetcher()) as c:
        r = post_url(c)
    assert r.status_code == 200
    body = r.json()
    assert body["detections"] == []
    assert body["summary"]["detection_count"] == 0
    assert body["severity"]["score"] == 0
    assert body["severity"]["level"] == "LOW"
    assert "no_waste_detected" in body["report_flags"]


def test_dark_low_contrast_image_does_not_crash():
    """A (nearly) black photo is still a valid image: the service must answer 200."""
    buf = io.BytesIO()
    Image.new("RGB", (W, H), (3, 3, 3)).save(buf, "PNG")
    with client_for(dets=[], fetcher=RecordingFetcher(data=buf.getvalue())) as c:
        r = post_url(c)
    assert r.status_code == 200
    body = r.json()
    assert body["image"] == {"width": W, "height": H}
    assert body["severity"]["level"] == "LOW"


def test_malformed_json_body_returns_422_without_download():
    fetcher = RecordingFetcher()
    with client_for(THREE_DETS, fetcher=fetcher) as c:
        r = c.post("/api/v1/detect-url", content=b'{"image_url": ',
                   headers={"Content-Type": "application/json"})
    assert r.status_code == 422
    assert fetcher.calls == []


def test_redirect_to_private_ip_is_blocked(monkeypatch):
    """The real default_url_fetcher must reject any 3xx (never follow to http://127.0.0.1/)."""
    class FakeResp:
        status_code = 302
        headers = {"location": "http://127.0.0.1/admin", "content-type": "text/html"}
        def iter_bytes(self, chunk_size=0):
            return iter(())
        def __enter__(self): return self
        def __exit__(self, *a): return False

    monkeypatch.setattr(app_module.httpx, "stream", lambda *a, **k: FakeResp())
    with pytest.raises(ImageDecodeError) as exc:
        app_module.default_url_fetcher("https://example.com/x.jpg", 1024, 5.0)
    assert exc.value.status_code == 400


def test_redirect_through_endpoint_returns_400(monkeypatch):
    class FakeResp:
        status_code = 302
        headers = {"location": "http://169.254.169.254/", "content-type": "text/html"}
        def iter_bytes(self, chunk_size=0):
            return iter(())
        def __enter__(self): return self
        def __exit__(self, *a): return False

    _public_dns(monkeypatch)
    monkeypatch.setattr(app_module.httpx, "stream", lambda *a, **k: FakeResp())
    app = create_app(Settings(model_path=Path("fake_model.pt")),
                     model_loader=lambda p: FakeModel(THREE_DETS))   # real default fetcher
    with TestClient(app) as c:
        r = post_url(c, "https://example.com/redirects-to-metadata.jpg")
    assert r.status_code == 400


@pytest.mark.parametrize("url", [
    "http://localhost/x.jpg",
    "http://127.0.0.1/x.jpg",
    "http://10.0.0.5/x.jpg",
    "http://169.254.169.254/latest/meta-data/",
    "http://user:pass@firebasestorage.googleapis.com/x.jpg",
])
def test_validate_image_url_rejects_unsafe_urls(url):
    with pytest.raises(ValueError):
        validate_image_url(url)


def test_validate_image_url_accepts_firebase_https_url(monkeypatch):
    _public_dns(monkeypatch)
    url = "https://firebasestorage.googleapis.com/v0/b/cleanops.appspot.com/o/a.jpg?alt=media&token=t"
    assert validate_image_url(url) == url


def test_default_url_fetcher_accepts_binary_octet_stream_and_rejects_html(monkeypatch):
    class FakeResp:
        def __init__(self, content_type, data):
            self.status_code = 200
            self.headers = {"content-type": content_type}
            self._data = data
        def iter_bytes(self, chunk_size=0):
            return iter([self._data])
        def __enter__(self): return self
        def __exit__(self, *a): return False

    sample = png_bytes()
    monkeypatch.setattr(app_module.httpx, "stream", lambda *a, **k: FakeResp("binary/octet-stream", sample))
    assert app_module.default_url_fetcher("https://example.supabase.co/storage/v1/object/public/cleanops-media/a.jpg", 1024 * 1024, 5.0) == sample

    monkeypatch.setattr(app_module.httpx, "stream", lambda *a, **k: FakeResp("text/html", b"<html>nope</html>"))
    with pytest.raises(ImageDecodeError) as exc:
        app_module.default_url_fetcher("https://example.com/a.html", 1024 * 1024, 5.0)
    assert exc.value.status_code == 415

