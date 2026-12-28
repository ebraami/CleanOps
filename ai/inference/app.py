"""CleanOps - FastAPI waste detection inference service (YOLOv8).

Run (from the repository root):
    pip install -r ai/inference/requirements.txt
    uvicorn app:app --app-dir ai/inference --host 0.0.0.0 --port 8000
    # interactive docs: http://localhost:8000/docs

Endpoints
    GET  /health              liveness + model status (200 when the model is loaded, 503 otherwise)
    POST /api/v1/detect       multipart/form-data, field "file" = JPEG / PNG / WebP image
    POST /api/v1/detect-url   application/json, {"image_url": "https://..."} -> same DetectResponse
    POST /api/v1/verify-cleanup  application/json, {"before_url": ..., "after_url": ...} -> cleanup audit

Configuration (environment variables, all optional)
    MODEL_PATH            trained weights                       (default: ai/models/yolov8n_cleanops_best.pt)
    CONF_THRESHOLD        detection confidence cut-off          (default: 0.25)
    CONFIDENT_THRESHOLD   boxes below this get `low_det_conf`   (default: 0.50)
    IOU_THRESHOLD         NMS IoU threshold                     (default: 0.70)
    MAX_DET               maximum detections per image          (default: 100)
    IMGSZ                 inference image size                  (default: 640)
    MAX_UPLOAD_MB         maximum upload size in MB             (default: 10)
    MAX_IMAGE_PIXELS      maximum decoded image size in pixels  (default: 50000000)
    MIN_BOX_AREA_RATIO    smaller boxes are dropped as noise    (default: 0.0002)
    DEDUP_IOU_THRESHOLD   cross-class duplicate IoU cut-off     (default: 0.60)
    BLUR_VARIANCE_THRESHOLD  Laplacian variance blur warning    (default: 50.0)

The defaults follow CleanOps AI YOLOv8 inference specifications (`docs/LLD/13_AI_Service_Integration_Contract/ai-service-openapi.yaml`, conf 0.25, NMS IoU 0.70, max_det 100, imgsz 640).
"""
from __future__ import annotations
import hmac
import io
import ipaddress
import logging
import os
import socket
import sys
import threading
import time
from contextlib import asynccontextmanager
from dataclasses import dataclass
from pathlib import Path
from typing import Any, Callable, Literal, Optional
from urllib.parse import urlparse

import httpx
import numpy as np
from fastapi import Depends, FastAPI, File, Header, HTTPException, Request, UploadFile
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse
from PIL import Image, ImageOps
from pydantic import BaseModel, ConfigDict, Field

try:
    from ai.inference.pipeline import HAZARD_WEIGHTS, map_label_to_class
    from ai.inference.severity_calculator import calculate_severity
    from ai.inference.postprocess import (DUPLICATE_MAX_HAMMING, check_blur_and_exposure, dhash_similarity,
                                          filter_boxes, is_blank, union_area)
except ImportError:
    _inference_dir = str(Path(__file__).resolve().parent)
    if _inference_dir not in sys.path:
        sys.path.insert(0, _inference_dir)
    from pipeline import HAZARD_WEIGHTS, map_label_to_class
    from severity_calculator import calculate_severity
    from postprocess import (DUPLICATE_MAX_HAMMING, check_blur_and_exposure, dhash_similarity,
                             filter_boxes, is_blank, union_area)

logger = logging.getLogger("cleanops.inference")

API_VERSION = "1.0.0"
DEFAULT_MODEL_PATH = Path(__file__).resolve().parents[1] / "models" / "yolov8n_cleanops_best.pt"
TAU_DET = 0.40  # boxes below this are ignored by severity (same value as pipeline.py)

# --------------------------------------------------------------------------- #
# Settings
# --------------------------------------------------------------------------- #
@dataclass(frozen=True)
class Settings:
    model_path: Path = DEFAULT_MODEL_PATH
    conf_threshold: float = 0.25
    confident_threshold: float = 0.50
    iou_threshold: float = 0.70
    max_det: int = 100
    imgsz: int = 640
    max_upload_mb: float = 10.0
    max_image_pixels: int = 50_000_000
    min_box_area_ratio: float = 0.0002
    dedup_iou_threshold: float = 0.60
    internal_key: str = ""
    blur_variance_threshold: float = 50.0

    @classmethod
    def from_env(cls) -> "Settings":
        env = os.environ
        d = cls()
        return cls(
            model_path=Path(env.get("MODEL_PATH") or d.model_path),  # empty value -> default
            conf_threshold=float(env.get("CONF_THRESHOLD", d.conf_threshold)),
            confident_threshold=float(env.get("CONFIDENT_THRESHOLD", d.confident_threshold)),
            iou_threshold=float(env.get("IOU_THRESHOLD", d.iou_threshold)),
            max_det=int(env.get("MAX_DET", d.max_det)),
            imgsz=int(env.get("IMGSZ", d.imgsz)),
            max_upload_mb=float(env.get("MAX_UPLOAD_MB", d.max_upload_mb)),
            max_image_pixels=int(env.get("MAX_IMAGE_PIXELS", d.max_image_pixels)),
            min_box_area_ratio=float(env.get("MIN_BOX_AREA_RATIO", d.min_box_area_ratio)),
            dedup_iou_threshold=float(env.get("DEDUP_IOU_THRESHOLD", d.dedup_iou_threshold)),
            internal_key=env.get("CLEANOPS_AI_INTERNAL_KEY", "").strip(),
            blur_variance_threshold=float(env.get("BLUR_VARIANCE_THRESHOLD", d.blur_variance_threshold)),
        )


# --------------------------------------------------------------------------- #
# Response schema
# --------------------------------------------------------------------------- #
class ImageInfo(BaseModel):
    width: int = Field(description="Width in pixels after EXIF orientation correction")
    height: int = Field(description="Height in pixels after EXIF orientation correction")


class BBox(BaseModel):
    """Corner coordinates in pixels of the (EXIF-corrected) uploaded image."""
    x1: float
    y1: float
    x2: float
    y2: float


class BBoxNormalized(BaseModel):
    """YOLO-style box, every value normalised to 0-1 by the image width / height."""
    x_center: float
    y_center: float
    width: float
    height: float


class Detection(BaseModel):
    id: int = Field(description="1-based rank, highest confidence first")
    class_id: int
    class_name: str
    confidence: float = Field(ge=0, le=1)
    bbox: BBox
    bbox_normalized: BBoxNormalized
    area_px: float = Field(description="Box area in pixels")
    coverage_ratio: float = Field(ge=0, le=1, description="Box area / image area")
    flags: list[Literal["low_det_conf"]] = Field(
        default_factory=list, description="`low_det_conf`: confidence is below CONFIDENT_THRESHOLD")


class Summary(BaseModel):
    detection_count: int
    total_coverage_ratio: float = Field(
        ge=0, le=1, description="Share of the image covered by the UNION of all boxes (overlaps counted once)")
    class_counts: dict[str, int]


class SeverityInfo(BaseModel):
    score: float = Field(ge=0, le=10, description="Rule-weighted severity score (0.0 - 10.0)")
    level: Literal["LOW", "MEDIUM", "HIGH", "CRITICAL"]
    dominant_class: Optional[str] = Field(
        default=None, description="Most frequent detected CleanOps class (ties broken by highest confidence)")
    worst_hazard_class: Optional[str] = Field(
        default=None, description="Mapped severity material class with the highest hazard weight")


class DetectUrlRequest(BaseModel):
    image_url: str = Field(..., min_length=1, description="HTTP or HTTPS URL of a JPEG / PNG / WebP image")


class VerifyCleanupRequest(BaseModel):
    before_url: str = Field(..., min_length=1, description="Photo taken before the cleanup")
    after_url: str = Field(..., min_length=1, description="Photo taken after the cleanup")


class VerifyCleanupResponse(BaseModel):
    cleared: bool
    before_count: int = Field(ge=0)
    after_count: int = Field(ge=0)
    after_severity_score: float = Field(ge=0, le=10)
    after_severity_level: Literal["LOW", "MEDIUM", "HIGH", "CRITICAL"]
    duplicate_suspect: bool
    similarity_score: float = Field(ge=0, le=1)
    blur_warning: bool
    audit_summary: str


class ModelInfo(BaseModel):
    name: str
    conf_threshold: float
    iou_threshold: float
    max_det: int
    imgsz: int


class DetectResponse(BaseModel):
    image: ImageInfo
    model: ModelInfo
    detections: list[Detection]
    summary: Summary
    severity: SeverityInfo
    report_flags: list[Literal["no_waste_detected", "dense_scene"]] = Field(
        default_factory=list,
        description="`no_waste_detected`: no box reached the confidence cut-off. "
                    "`dense_scene`: the max_det cap was reached, so more objects may exist.")
    inference_ms: float


class HealthResponse(BaseModel):
    model_config = ConfigDict(protected_namespaces=())

    status: Literal["ok", "degraded"]
    model_loaded: bool
    model_file: str
    classes: list[str] = Field(default_factory=list)
    api_version: str = API_VERSION
    detail: Optional[str] = None


# --------------------------------------------------------------------------- #
# Image decoding and geometry helpers
# --------------------------------------------------------------------------- #
class ImageDecodeError(Exception):
    def __init__(self, status_code: int, detail: str):
        super().__init__(detail)
        self.status_code = status_code
        self.detail = detail


def decode_image(data: bytes, max_pixels: int) -> Image.Image:
    """Decode uploaded bytes into an RGB image with the EXIF orientation applied.

    Raises ImageDecodeError (400 corrupt / not an image, 413 too many pixels)."""
    try:
        img = Image.open(io.BytesIO(data))
        if img.width * img.height > max_pixels:
            raise ImageDecodeError(413, f"Image is too large ({img.width}x{img.height}); limit is {max_pixels} pixels")
        img = ImageOps.exif_transpose(img)  # phone photos are often stored rotated + an EXIF flag
        return img.convert("RGB")
    except ImageDecodeError:
        raise
    except Exception as exc:  # unreadable, truncated, not an image, decompression bomb ...
        raise ImageDecodeError(400, "The uploaded file is not a valid image") from exc


def _to_numpy(x: Any) -> np.ndarray:
    return x.cpu().numpy() if hasattr(x, "cpu") else np.asarray(x)




def build_response(result: Any, image_size: tuple[int, int], settings: Settings, inference_ms: float) -> DetectResponse:
    """Turn one Ultralytics Results object into the API response."""
    width, height = image_size
    image_area = float(width * height)

    boxes = result.boxes
    xyxy = _to_numpy(boxes.xyxy).astype(float).reshape(-1, 4)
    conf = _to_numpy(boxes.conf).astype(float).reshape(-1)
    cls = _to_numpy(boxes.cls).astype(int).reshape(-1)
    names = result.names

    order = np.argsort(-conf, kind="stable")          # highest confidence first
    xyxy, conf, cls = xyxy[order], conf[order], cls[order]
    xyxy[:, [0, 2]] = np.clip(xyxy[:, [0, 2]], 0, width)
    xyxy[:, [1, 3]] = np.clip(xyxy[:, [1, 3]], 0, height)

    raw_count = len(conf)
    keep = filter_boxes(xyxy.tolist(), conf.tolist(), image_area,
                        settings.min_box_area_ratio, settings.dedup_iou_threshold)
    xyxy, conf, cls = xyxy[keep], conf[keep], cls[keep]

    detections: list[Detection] = []
    class_counts: dict[str, int] = {}
    for i, ((x1, y1, x2, y2), c, k) in enumerate(zip(xyxy, conf, cls), start=1):
        bw, bh = x2 - x1, y2 - y1
        area = bw * bh
        name = str(names[int(k)])
        class_counts[name] = class_counts.get(name, 0) + 1
        detections.append(Detection(
            id=i,
            class_id=int(k),
            class_name=name,
            confidence=round(float(min(max(c, 0.0), 1.0)), 4),
            bbox=BBox(x1=round(float(x1), 2), y1=round(float(y1), 2), x2=round(float(x2), 2), y2=round(float(y2), 2)),
            bbox_normalized=BBoxNormalized(
                x_center=round(float((x1 + x2) / 2 / width), 6), y_center=round(float((y1 + y2) / 2 / height), 6),
                width=round(float(bw / width), 6), height=round(float(bh / height), 6)),
            area_px=round(float(area), 2),
            coverage_ratio=round(float(area / image_area), 6),
            flags=["low_det_conf"] if c < settings.confident_threshold else [],
        ))



    total_coverage = round(min(union_area(xyxy) / image_area, 1.0), 6)

    # Weak boxes are still returned, but they do not drive severity
    mask = conf >= TAU_DET
    confident = [d for d, ok in zip(detections, mask) if ok]

    report_flags: list[str] = []
    if not confident:
        report_flags.append("no_waste_detected")
    if raw_count >= settings.max_det:
        report_flags.append("dense_scene")

    if confident:
        counts: dict[str, int] = {}
        for d in confident:
            counts[d.class_name] = counts.get(d.class_name, 0) + 1
        dominant_class = max(counts, key=lambda name: counts[name])
        mapped_classes = [map_label_to_class(d.class_name) for d in confident]
        worst_hazard_class = max(mapped_classes, key=lambda c: HAZARD_WEIGHTS.get(c, 0.3))
        sev_raw = calculate_severity(
            bbox_area_ratio=min(union_area(xyxy[mask]) / image_area, 1.0),
            waste_class=worst_hazard_class,
            item_count=len(confident),
            confidence=float(conf[0]),
        )
        severity = SeverityInfo(
            score=sev_raw["severity_score"],
            level=sev_raw["severity_level"],
            dominant_class=dominant_class,
            worst_hazard_class=worst_hazard_class,
        )
    else:
        severity = SeverityInfo(score=0.0, level="LOW", dominant_class=None, worst_hazard_class=None)

    return DetectResponse(
        image=ImageInfo(width=width, height=height),
        model=ModelInfo(name=settings.model_path.stem, conf_threshold=settings.conf_threshold,
                        iou_threshold=settings.iou_threshold, max_det=settings.max_det, imgsz=settings.imgsz),
        detections=detections,
        summary=Summary(detection_count=len(detections),
                        total_coverage_ratio=total_coverage,
                        class_counts=class_counts),
        severity=severity,
        report_flags=report_flags,
        inference_ms=round(inference_ms, 1),
    )


# --------------------------------------------------------------------------- #
# Application factory
# --------------------------------------------------------------------------- #
ModelLoader = Callable[[Path], Any]
UrlFetcher = Callable[[str, int, float], bytes]

def _check_ip_is_public(ip: ipaddress.IPv4Address | ipaddress.IPv6Address) -> None:
    """Reject loopback, private, link-local, unspecified, multicast, or reserved IP addresses."""
    if isinstance(ip, ipaddress.IPv6Address) and ip.ipv4_mapped:
        ip = ip.ipv4_mapped
    if (
        not ip.is_global
        or ip.is_private
        or ip.is_loopback
        or ip.is_link_local
        or ip.is_multicast
        or ip.is_unspecified
        or ip.is_reserved
    ):
        raise ValueError("image_url must point to a public host")


def validate_image_url(raw_url: str) -> str:
    """SSRF guard: http(s) only, block localhost/private/link-local/loopback, no credentials."""
    cleaned = raw_url.strip()
    if not cleaned or any(ch.isspace() for ch in cleaned):
        raise ValueError("image_url must be a valid http or https URL")

    parsed = urlparse(cleaned)
    scheme = parsed.scheme.lower()
    if scheme not in ("http", "https") or not parsed.hostname:
        raise ValueError("image_url must be a valid http or https URL")
    if parsed.username is not None or parsed.password is not None:
        raise ValueError("image_url must not contain credentials")
    try:
        port = parsed.port or (443 if scheme == "https" else 80)
    except ValueError as exc:
        raise ValueError("image_url has an invalid port") from exc
    if port <= 0 or port > 65535:
        raise ValueError("image_url has an invalid port")

    host = parsed.hostname.strip().rstrip(".").lower()
    if not host or host == "localhost" or host.endswith(".localhost") or host.endswith(".local"):
        raise ValueError("image_url must point to a public host")

    if host.isdigit():
        _check_ip_is_public(ipaddress.ip_address(int(host)))
        return cleaned

    try:
        literal_ip = ipaddress.ip_address(host.split("%")[0])
        _check_ip_is_public(literal_ip)
        return cleaned
    except ValueError as exc:
        if "public host" in str(exc):
            raise

    try:
        infos = socket.getaddrinfo(host, port, type=socket.SOCK_STREAM)
    except socket.gaierror as exc:
        raise ValueError("Could not resolve image host") from exc
    for info in infos:
        ip = ipaddress.ip_address(info[4][0].split("%")[0])
        _check_ip_is_public(ip)
    return cleaned


ALLOWED_OCTET_TYPES = ("application/octet-stream", "binary/octet-stream")


def default_url_fetcher(url: str, max_bytes: int, timeout_s: float = 10.0) -> bytes:
    """Download remote image bytes safely, enforcing content-type, redirect block, and byte limits."""
    try:
        headers = {"User-Agent": "CleanOps-AI/1.0 (+https://github.com/ebraami/CleanOps)"}
        with httpx.stream("GET", url, headers=headers, follow_redirects=False, timeout=timeout_s) as resp:
            if 300 <= resp.status_code < 400:
                raise ImageDecodeError(400, "Redirects are not followed for image URLs")
            if resp.status_code >= 400:
                raise ImageDecodeError(502, f"Remote image fetch failed with status {resp.status_code}")
            content_type = (resp.headers.get("content-type") or "").split(";")[0].strip().lower()
            if content_type and not (content_type.startswith("image/") or content_type in ALLOWED_OCTET_TYPES):
                raise ImageDecodeError(415, f"Unsupported remote content type '{content_type}'")
            buf = bytearray()
            for chunk in resp.iter_bytes(chunk_size=65_536):
                buf.extend(chunk)
                if len(buf) > max_bytes:
                    raise ImageDecodeError(413, f"Remote image is larger than {max_bytes // (1024 * 1024):g} MB")
            if not buf:
                raise ImageDecodeError(400, "Remote image is empty")
            return bytes(buf)
    except ImageDecodeError:
        raise
    except httpx.HTTPError as exc:
        raise ImageDecodeError(502, f"Could not fetch image URL: {type(exc).__name__}") from exc


def _run_inference(data: bytes, settings: Settings, state: Any) -> DetectResponse:
    """Decode bytes, run thread-safe YOLO prediction, and return unified DetectResponse."""
    try:
        image = decode_image(data, settings.max_image_pixels)
    except ImageDecodeError as exc:
        raise HTTPException(status_code=exc.status_code, detail=exc.detail)
    return _run_image(image, settings, state)


def _confident_count(response: DetectResponse) -> int:
    """Count detections at or above TAU_DET matching severity logic."""
    if "no_waste_detected" in response.report_flags:
        return 0
    return sum(1 for d in response.detections if d.confidence >= TAU_DET)


def _format_cleanup_summary(
    before_count: int,
    after_count: int,
    duplicate: bool,
    similarity: float,
    blur_warning: bool,
    after_blank: bool = False,
) -> str:
    """Build a concise human-readable audit summary without changing contract flags."""
    if duplicate:
        return f"Warning: similar before/after image detected ({similarity:.0%} match)."
    if after_blank:
        return "Manual review required: after photo is blank or unreadable."
    if after_count:
        noun = "item" if after_count == 1 else "items"
        base = f"Residual waste detected: {after_count} {noun} still present."
    else:
        noun = "item" if before_count == 1 else "items"
        base = f"Cleared: {before_count} waste {noun} reduced to 0."
    if blur_warning:
        return f"{base} Blurry or blank after photo — manual review recommended."
    return base


def _run_image(image: Image.Image, settings: Settings, state: Any) -> DetectResponse:
    """Run detection on an already decoded image."""
    if is_blank(image):  # nothing to detect: same JSON contract, no model call
        width, height = image.size
        return DetectResponse(
            image=ImageInfo(width=width, height=height),
            model=ModelInfo(name=settings.model_path.stem, conf_threshold=settings.conf_threshold,
                            iou_threshold=settings.iou_threshold, max_det=settings.max_det, imgsz=settings.imgsz),
            detections=[], summary=Summary(detection_count=0, total_coverage_ratio=0.0, class_counts={}),
            severity=SeverityInfo(score=0.0, level="LOW"),
            report_flags=["no_waste_detected"], inference_ms=0.0)

    try:
        with state.lock:
            started = time.perf_counter()
            results = state.model.predict(
                source=image, conf=settings.conf_threshold, iou=settings.iou_threshold,
                imgsz=settings.imgsz, max_det=settings.max_det, verbose=False)
            inference_ms = (time.perf_counter() - started) * 1000
        response = build_response(results[0], image.size, settings, inference_ms)
    except Exception:
        logger.exception("Inference failed")
        raise HTTPException(status_code=500, detail="Inference failed")

    logger.info("detect: %dx%d -> %d detections, severity=%.2f (%s) in %.0f ms",
                image.width, image.height, response.summary.detection_count,
                response.severity.score, response.severity.level, inference_ms)
    return response


def default_model_loader(path: Path) -> Any:
    if not path.is_file():
        raise FileNotFoundError(f"Model weights not found: {path}")
    from ultralytics import YOLO  # imported lazily: heavy import, and not needed by the unit tests
    return YOLO(str(path))


def _class_names(model: Any) -> list[str]:
    names = getattr(model, "names", None) or {}
    return [str(v) for v in (names.values() if isinstance(names, dict) else names)]


def create_app(
    settings: Optional[Settings] = None,
    model_loader: ModelLoader = default_model_loader,
    url_fetcher: UrlFetcher = default_url_fetcher,
) -> FastAPI:
    settings = settings or Settings.from_env()
    def require_key(x_cleanops_internal_key: Optional[str] = Header(default=None)):
        if not settings.internal_key:
            return  # disabled for local and CI runs
        if x_cleanops_internal_key is None:
            raise HTTPException(status_code=401, detail="Missing internal key")
        if not hmac.compare_digest(x_cleanops_internal_key.encode(), settings.internal_key.encode()):
            raise HTTPException(status_code=403, detail="Invalid internal key")

    @asynccontextmanager
    async def lifespan(app: FastAPI):
        app.state.settings = settings
        app.state.model = None
        app.state.model_error = None
        app.state.lock = threading.Lock()  # one inference at a time: Ultralytics models are not thread-safe
        try:
            app.state.model = model_loader(settings.model_path)
            try:  # warm-up so the first real request is not slow (best effort)
                app.state.model.predict(source=Image.new("RGB", (64, 64)), imgsz=settings.imgsz, verbose=False)
            except Exception:
                logger.warning("Model warm-up failed (continuing)", exc_info=True)
            logger.info("Model loaded: %s", settings.model_path.name)
        except Exception as exc:
            app.state.model_error = f"{type(exc).__name__}: {exc}"
            logger.error("Could not load the model: %s", app.state.model_error)
        yield
        app.state.model = None

    app = FastAPI(
        title="CleanOps Waste Detection & Severity Inference Service",
        description="YOLOv8 waste detection + severity scoring for CleanStreet AI. Upload a street photo or pass an image URL "
                    "to get bounding boxes, classes, confidences, union coverage ratios, and 0-10 severity score as JSON.",
        version=API_VERSION,
        lifespan=lifespan,
    )
    cors_raw = os.getenv("AI_CORS_ORIGINS", "http://localhost:3000,http://127.0.0.1:8080")
    cors_origins = [o.strip() for o in cors_raw.split(",") if o.strip()]
    app.add_middleware(
        CORSMiddleware,
        allow_origins=cors_origins,
        allow_methods=["GET", "POST"],
        allow_headers=["Content-Type", "X-CleanOps-Internal-Key"],
    )

    @app.get("/health", response_model=HealthResponse, responses={503: {"model": HealthResponse}}, tags=["health"])
    def health(request: Request):
        state = request.app.state
        if state.model is None:
            body = HealthResponse(status="degraded", model_loaded=False, model_file=settings.model_path.name,
                                  detail=state.model_error or "Model not loaded")
            return JSONResponse(status_code=503, content=body.model_dump())
        return HealthResponse(status="ok", model_loaded=True, model_file=settings.model_path.name,
                              classes=_class_names(state.model))

    @app.post(
        "/api/v1/detect",
                dependencies=[Depends(require_key)],
        response_model=DetectResponse,
        tags=["detection"],
        summary="Detect waste in an uploaded image",
        responses={
            400: {"description": "Empty file, or not a valid / readable image"},
            413: {"description": "File or image too large"},
            415: {"description": "Content type is not an image"},
            422: {"description": "Missing `file` form field"},
            500: {"description": "Inference failed"},
            503: {"description": "Model is not loaded"},
        },
    )
    def detect(request: Request, file: UploadFile = File(..., description="JPEG / PNG / WebP street photo")):
        state = request.app.state
        if state.model is None:
            raise HTTPException(status_code=503, detail="Model is not loaded")

        content_type = (file.content_type or "").lower()
        if not (content_type.startswith("image/") or content_type in ALLOWED_OCTET_TYPES):
            raise HTTPException(status_code=415, detail=f"Unsupported content type '{content_type}'; upload an image")

        limit = int(settings.max_upload_mb * 1024 * 1024)
        data = file.file.read(limit + 1)              # never read more than limit + 1 bytes
        if len(data) > limit:
            raise HTTPException(status_code=413, detail=f"File is larger than {settings.max_upload_mb:g} MB")
        if not data:
            raise HTTPException(status_code=400, detail="Empty file")

        return _run_inference(data, settings, state)

    @app.post(
        "/api/v1/detect-url",
                dependencies=[Depends(require_key)],
        response_model=DetectResponse,
        tags=["detection"],
        summary="Detect waste and compute severity from a remote image URL",
        responses={
            400: {"description": "Invalid URL, empty body, or invalid image"},
            413: {"description": "Remote file or image too large"},
            415: {"description": "Remote content type is not an image"},
            500: {"description": "Inference failed"},
            502: {"description": "Could not download image from URL"},
            503: {"description": "Model is not loaded"},
        },
    )
    def detect_url(request: Request, body: DetectUrlRequest):
        state = request.app.state
        if state.model is None:
            raise HTTPException(status_code=503, detail="Model is not loaded")

        raw_url = body.image_url.strip()
        try:
            validate_image_url(raw_url)
        except ValueError as exc:
            raise HTTPException(status_code=400, detail=str(exc))

        limit = int(settings.max_upload_mb * 1024 * 1024)
        try:
            data = url_fetcher(raw_url, limit, 5.0)
        except ImageDecodeError as exc:
            raise HTTPException(status_code=exc.status_code, detail=exc.detail)

        return _run_inference(data, settings, state)

    @app.post(
        "/api/v1/verify-cleanup",
        dependencies=[Depends(require_key)],
        response_model=VerifyCleanupResponse,
        tags=["verification"],
        summary="Compare before / after photos of a cleanup",
        responses={
            400: {"description": "Invalid URL, empty body, or invalid image"},
            413: {"description": "Remote file or image too large"},
            415: {"description": "Remote content type is not an image"},
            500: {"description": "Inference failed"},
            502: {"description": "Could not download image from URL"},
            503: {"description": "Model is not loaded"},
        },
    )
    def verify_cleanup(request: Request, body: VerifyCleanupRequest):
        state = request.app.state
        if state.model is None:
            raise HTTPException(status_code=503, detail="Model is not loaded")

        urls = [body.before_url.strip(), body.after_url.strip()]
        for url in urls:  # validate both before downloading anything
            try:
                validate_image_url(url)
            except ValueError as exc:
                raise HTTPException(status_code=400, detail=str(exc))

        limit = int(settings.max_upload_mb * 1024 * 1024)
        try:
            from concurrent.futures import ThreadPoolExecutor
            with ThreadPoolExecutor(max_workers=2) as pool:
                f_before = pool.submit(url_fetcher, urls[0], limit, 5.0)
                f_after = pool.submit(url_fetcher, urls[1], limit, 5.0)
                before_bytes = f_before.result()
                after_bytes = f_after.result()
            before = decode_image(before_bytes, settings.max_image_pixels)
            after = decode_image(after_bytes, settings.max_image_pixels)
        except ImageDecodeError as exc:
            raise HTTPException(status_code=exc.status_code, detail=exc.detail)

        results = [_run_image(img, settings, state) for img in (before, after)]
        before_count, after_count = [_confident_count(r) for r in results]

        similarity, distance = dhash_similarity(before, after)
        duplicate = distance <= DUPLICATE_MAX_HAMMING
        after_blank = is_blank(after)
        blur_warning, _ = check_blur_and_exposure(after, settings.blur_variance_threshold)
        cleared = after_count == 0 and not duplicate and not after_blank
        summary = _format_cleanup_summary(
            before_count, after_count, duplicate, similarity, blur_warning, after_blank=after_blank
        )

        return VerifyCleanupResponse(
            cleared=cleared, before_count=before_count, after_count=after_count,
            after_severity_score=results[1].severity.score,
            after_severity_level=results[1].severity.level,
            duplicate_suspect=duplicate, similarity_score=round(similarity, 4),
            blur_warning=blur_warning, audit_summary=summary)

    return app


app = create_app()
