"""Shared post-processing and bad-image guards (used by app.py and pipeline.py)."""
from __future__ import annotations

from typing import List, Sequence

from PIL import Image

# Boxes smaller than this share of the image are treated as background noise.
DEFAULT_MIN_AREA_RATIO = 0.0002
# Boxes (of any class) overlapping more than this are the same object.
DEFAULT_DEDUP_IOU = 0.60


def iou(a: Sequence[float], b: Sequence[float]) -> float:
    iw = max(0.0, min(a[2], b[2]) - max(a[0], b[0]))
    ih = max(0.0, min(a[3], b[3]) - max(a[1], b[1]))
    inter = iw * ih
    union = (a[2] - a[0]) * (a[3] - a[1]) + (b[2] - b[0]) * (b[3] - b[1]) - inter
    return inter / union if union > 0 else 0.0


def filter_boxes(boxes: Sequence[Sequence[float]], scores: Sequence[float], image_area: float,
                 min_area_ratio: float = DEFAULT_MIN_AREA_RATIO,
                 dedup_iou: float = DEFAULT_DEDUP_IOU) -> List[int]:
    """Indices to keep, highest confidence first: drops tiny boxes, then class-agnostic NMS."""
    kept: List[int] = []
    for i in sorted(range(len(boxes)), key=lambda i: -scores[i]):
        x1, y1, x2, y2 = boxes[i]
        area = max(0.0, x2 - x1) * max(0.0, y2 - y1)
        if area <= 0 or area / image_area < min_area_ratio:
            continue
        if any(iou(boxes[i], boxes[k]) > dedup_iou for k in kept):
            continue
        kept.append(i)
    return kept


def is_blank(image: Image.Image) -> bool:
    """True for an (almost) completely black or completely white photo."""
    low, high = image.convert("L").getextrema()
    return high <= 10 or low >= 245


def union_area(boxes_xyxy: np.ndarray) -> float:
    """Exact area of the union of axis-aligned boxes (overlaps counted once)."""
    import numpy as np     

    boxes = np.asarray(boxes_xyxy, dtype=float).reshape(-1, 4)
    if boxes.shape[0] == 0:
        return 0.0
    xs = np.unique(boxes[:, [0, 2]])
    ys = np.unique(boxes[:, [1, 3]])
    if len(xs) < 2 or len(ys) < 2:
        return 0.0
    covered = np.zeros((len(ys) - 1, len(xs) - 1), dtype=bool)
    xi = np.searchsorted(xs, boxes[:, [0, 2]])
    yi = np.searchsorted(ys, boxes[:, [1, 3]])
    for (x0, x1), (y0, y1) in zip(xi, yi):
        covered[y0:y1, x0:x1] = True
    cell_area = np.outer(np.diff(ys), np.diff(xs))
    return float(cell_area[covered].sum())


DEFAULT_BLUR_VARIANCE_THRESHOLD = 50.0
DUPLICATE_MAX_HAMMING = 8  # out of 64 bits (similarity >= 0.875)


def compute_dhash(image: Image.Image) -> int:
    """64-bit difference hash: compares horizontally adjacent pixels of a 9x8 grayscale copy."""
    small = image.convert("L").resize((9, 8), Image.Resampling.LANCZOS)
    px = small.tobytes()
    value = 0
    for row in range(8):
        for col in range(8):
            i = row * 9 + col
            value = (value << 1) | int(px[i] > px[i + 1])
    return value


def dhash_similarity(img_a: Image.Image, img_b: Image.Image) -> tuple[float, int]:
    """(similarity 0-1, hamming distance 0-64) between the dHashes of two images."""
    distance = bin(compute_dhash(img_a) ^ compute_dhash(img_b)).count("1")
    return 1.0 - distance / 64.0, distance


def check_blur_and_exposure(image: Image.Image,
                            threshold: float = DEFAULT_BLUR_VARIANCE_THRESHOLD) -> tuple[bool, float]:
    """(warning, Laplacian variance). Warns on blank or very blurry / dark photos."""
    import numpy as np

    gray = image.convert("L")
    gray.thumbnail((512, 512))
    g = np.asarray(gray, dtype=np.float32)
    if min(g.shape) < 3:
        return True, 0.0
    lap = g[:-2, 1:-1] + g[2:, 1:-1] + g[1:-1, :-2] + g[1:-1, 2:] - 4.0 * g[1:-1, 1:-1]
    variance = float(lap.var())
    return bool(is_blank(image) or variance < threshold), variance
