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