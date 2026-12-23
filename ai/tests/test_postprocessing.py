"""NMS, tiny-noise, bad-image, severity and MODEL_PATH edge cases (AI-3B)."""
import io
from pathlib import Path

import pytest
from PIL import Image

from ai.inference.postprocess import filter_boxes, is_blank
from ai.inference.severity_calculator import calculate_severity
from ai.tests.test_inference_api import inference_app, make_client, png_bytes, upload

AREA = 640 * 480


def test_overlapping_boxes_keep_the_most_confident():
    assert filter_boxes([[0, 0, 100, 100], [2, 2, 100, 100]], [0.6, 0.9], AREA) == [1]


def test_separate_boxes_are_both_kept():
    assert filter_boxes([[0, 0, 100, 100], [200, 200, 300, 300]], [0.9, 0.8], AREA) == [0, 1]


def test_tiny_and_empty_boxes_are_rejected():
    assert filter_boxes([[0, 0, 6, 6], [5, 5, 5, 50]], [0.9, 0.9], AREA) == []


def test_api_counts_a_duplicate_once_and_drops_noise():
    # same object predicted as Plastic and Glass, plus a 6x6 speck
    dets = [(0, 0, 200, 200, 0.9, 0), (0, 0, 200, 200, 0.6, 2), (500, 400, 506, 406, 0.8, 3)]
    with make_client(dets) as client:
        body = upload(client, png_bytes()).json()
    assert body["summary"]["class_counts"] == {"Plastic": 1}


@pytest.mark.parametrize("color", [(0, 0, 0), (255, 255, 255)])
def test_blank_photo_returns_clean_empty_result(color):
    with make_client([(0, 0, 200, 200, 0.9, 0)]) as client:
        r = upload(client, png_bytes(color=color))
    assert r.status_code == 200
    assert r.json()["report_flags"] == ["no_waste_detected"]
    assert r.json()["severity"]["score"] == 0.0


def test_grey_photo_is_not_blank():
    assert not is_blank(Image.new("RGB", (8, 8), (90, 90, 90)))


@pytest.mark.parametrize("data", [b"", b"not an image", png_bytes()[:40]])
def test_bad_uploads_are_400_not_500(data):
    with make_client() as client:
        assert upload(client, data).status_code == 400


def test_low_confidence_lowers_severity():
    weak = calculate_severity(0.5, "glass", 2, confidence=0.25)["severity_score"]
    strong = calculate_severity(0.5, "glass", 2, confidence=0.9)["severity_score"]
    assert weak == pytest.approx(strong * 0.75, abs=0.01)


@pytest.mark.parametrize("value, name", [("", "yolov8n_cleanops_best.pt"), ("/w/v2.pt", "v2.pt")])
def test_model_path_env(monkeypatch, value, name):
    monkeypatch.setenv("MODEL_PATH", value)
    assert inference_app.Settings.from_env().model_path.name == name
