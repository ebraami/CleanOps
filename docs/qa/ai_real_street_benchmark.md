# AI `/detect-url` HTTPS Fetch Test & 25 Real-Street Photo Benchmark

**Run date:** 2026-12-01  |  **Repository revision:** `a791285`  |  **Model:** `yolov8n_cleanops_best.pt`
**Endpoint:** local FastAPI `POST /api/v1/detect-url`  |  **Runtime:** CPU, 127.0.0.1:18080

## Objective and method

The live route was called with JSON `{"image_url":"https://..."}` for 25 public, annotated TACO/OpenLitterMap litter photos tagged with outdoor contexts (pavement, sand/dirt, trash, vegetation, or water); indoor-tagged scenes were excluded. Five photos were selected for each CleanOps class. Only source records marked `CC` or `ODBL (c) OpenLitterMap & Contributors` were considered; original files were not copied into this repository. Material-specific category names take precedence (for example, glass bottle is mapped to Glass); ambiguous broad categories use the repository class map and training notebook keyword rules. The displayed ground-truth class is the most frequent mapped class in that image; ties were excluded.

Candidate images were fetched over HTTPS, checked for decodable image content, and compared with the local `TACO_clean` image set using the same rotation/flip-invariant 64-bit dHash method used by the repository cleaner. Exact fingerprint overlaps were excluded. This guards against exact/near-identical exported copies, but is not a guarantee against every visually similar photo.

Each API request was timed end-to-end from the local client; the response’s `inference_ms` separately records model inference. The `<15 s` target is assessed using total request round-trip time. Requests were sent sequentially to a local service process, not to a deployed staging environment.

## Results summary

- HTTPS cases completed: **25/25**; non-200/request failures: **0**.
- Dominant-class matches: **12/25** successful responses (48.0%). This is a small benchmark, not a population-level accuracy estimate.
- Requests under 15 seconds: **25/25**.
- Total round-trip latency: mean **3272.6 ms**, p95 **6455.7 ms**, max **13639.0 ms**.
- Model inference latency: mean **157.8 ms** across successful responses.
- Severity score across successful responses: mean **2.51/10**, range **1.05–4.81**.

### Class summary

| Ground-truth dominant class | Cases | Dominant-class matches | Mean severity | Mean API round-trip |
|---|---:|---:|---:|---:|
| Plastic | 5 | 3/5 | 2.14/10 | 2521.2 ms |
| Paper/Cardboard | 5 | 5/5 | 1.79/10 | 3117.5 ms |
| Glass | 5 | 0/5 | 3.14/10 | 6639.7 ms |
| Metal | 5 | 4/5 | 3.16/10 | 2794.9 ms |
| Organic/Trash | 5 | 0/5 | 2.33/10 | 1289.7 ms |

### Dominant-class confusion matrix

Rows are the mapped ground-truth dominant class; columns are the API's predicted dominant class. This is image-level agreement across these 25 selected examples, not object-level detection precision/recall.

| Ground truth \ Prediction | Plastic | Paper/Cardboard | Glass | Metal | Organic/Trash |
|---|---:|---:|---:|---:|---:|
| Plastic | 3 | 1 | 0 | 0 | 1 |
| Paper/Cardboard | 0 | 5 | 0 | 0 | 0 |
| Glass | 3 | 0 | 0 | 1 | 1 |
| Metal | 1 | 0 | 0 | 4 | 0 |
| Organic/Trash | 5 | 0 | 0 | 0 | 0 |

### Findings

- The HTTPS fetch path returned HTTP 200 for all 25 inputs. All 25 round trips met the 15-second target; the slowest took 13.64 seconds, leaving about 1.36 seconds of headroom.
- Paper/Cardboard matched in 5/5 images; Metal in 4/5; Plastic in 3/5. Glass matched in 0/5 and Organic/Trash in 0/5. All five Organic/Trash examples were predicted as Plastic, so this class confusion deserves targeted review.
- Mean model inference was 157.8 ms, compared with 3,272.6 ms mean end-to-end time. The gap suggests remote image fetching and request overhead dominate these runs; this benchmark did not measure fetch time separately.
- Severity scores ranged from 1.05 to 4.81. There was no expert-rated severity label for these photos, so the score values were recorded but severity accuracy was not assessed.

## Per-image results

| # | Image/source | Ground truth (class counts) | Predicted dominant | Severity | Detections | API ms | Inference ms | HTTP | Match |
|---:|---|---|---|---:|---:|---:|---:|---:|:---:|
| 1 | [143 · CC](https://img.tacodataset.org/thumb/48693787953_640.jpg) | Plastic; {Plastic: 3} | Plastic | 1.64 (LOW) | 1 | 486.9 | 139.9 | 200 | Yes |
| 2 | [283 · ODBL (c) OpenLitterMap & Contributors](https://olm-s3.s3.eu-west-1.amazonaws.com/2019/04/18/qKG06FctbZtaBKTlCMp56mDDJFKTCBWS2peefWGx.jpeg) | Plastic; {Plastic: 3} | Paper/Cardboard | 1.89 (LOW) | 2 | 2795.5 | 225.9 | 200 | No |
| 3 | [393 · ODBL (c) OpenLitterMap & Contributors](https://olm-s3.s3.eu-west-1.amazonaws.com/2019/07/13/6ksIMMkTiSVQjRadN67Bbx83UKYxZsKRjsxESX3W.jpeg) | Plastic; {Plastic: 3} | Plastic | 2.30 (LOW) | 2 | 4293.1 | 187.8 | 200 | Yes |
| 4 | [589 · ODBL (c) OpenLitterMap & Contributors](https://olm-s3.s3.eu-west-1.amazonaws.com/764/ZDVnOPJQejDRgNyqQUYuJoxpeqHuW4zlJr42jaDD.jpeg) | Plastic; {Plastic: 3} | Organic/Trash | 3.20 (MEDIUM) | 3 | 4478.9 | 249.0 | 200 | No |
| 5 | [1369 · CC](https://img.tacodataset.org/thumb/48468031166_640.jpg) | Plastic; {Plastic: 3} | Plastic | 1.69 (LOW) | 1 | 551.4 | 165.4 | 200 | Yes |
| 6 | [131 · CC](https://img.tacodataset.org/thumb/48694143141_640.jpg) | Paper/Cardboard; {Paper/Cardboard: 1} | Paper/Cardboard | 1.05 (LOW) | 1 | 390.5 | 100.0 | 200 | Yes |
| 7 | [232 · ODBL (c) OpenLitterMap & Contributors](https://olm-s3.s3.eu-west-1.amazonaws.com/2019/07/25/XUXe0STwG1ytcyIypo3x0uB1xTfyXFGy40Fi4NK4.jpeg) | Paper/Cardboard; {Paper/Cardboard: 1} | Paper/Cardboard | 1.19 (LOW) | 1 | 3998.2 | 144.4 | 200 | Yes |
| 8 | [234 · ODBL (c) OpenLitterMap & Contributors](https://olm-s3.s3.eu-west-1.amazonaws.com/2019/07/25/8be157EqOFjheSBvP8pgWgwBAI2KDOUPrAsbebSW.jpeg) | Paper/Cardboard; {Paper/Cardboard: 1} | Paper/Cardboard | 2.45 (LOW) | 2 | 4532.5 | 166.6 | 200 | Yes |
| 9 | [290 · ODBL (c) OpenLitterMap & Contributors](https://olm-s3.s3.eu-west-1.amazonaws.com/2019/04/23/Pz3TDhMOdYuaQ9BtBjPZ2NaPbT74vlEerooKUg6L.jpeg) | Paper/Cardboard; {Paper/Cardboard: 1} | Paper/Cardboard | 1.36 (LOW) | 1 | 3162.0 | 123.8 | 200 | Yes |
| 10 | [381 · ODBL (c) OpenLitterMap & Contributors](https://olm-s3.s3.eu-west-1.amazonaws.com/2019/07/13/PL5IyeUwj7Lb58A19cO8geQkmmrCM1Or686PzgHE.jpeg) | Paper/Cardboard; {Paper/Cardboard: 1} | Paper/Cardboard | 2.90 (MEDIUM) | 2 | 3504.2 | 210.3 | 200 | Yes |
| 11 | [597 · ODBL (c) OpenLitterMap & Contributors](https://olm-s3.s3.eu-west-1.amazonaws.com/764/nk6kkJjUVtD58kaq1G7JKHZtHhsFQ40QZribBtuX.jpeg) | Glass; {Glass: 1} | Plastic | 2.61 (MEDIUM) | 3 | 6527.2 | 249.7 | 200 | No |
| 12 | [651 · ODBL (c) OpenLitterMap & Contributors](https://olm-s3.s3.eu-west-1.amazonaws.com/2018/10/30/nbuKLysZAnbRsXrehCklCbbryXVsb2TFhfoSzV2e.jpeg) | Glass; {Glass: 1} | Plastic | 2.07 (LOW) | 2 | 3235.0 | 143.7 | 200 | No |
| 13 | [617 · ODBL (c) OpenLitterMap & Contributors](https://olm-s3.s3.eu-west-1.amazonaws.com/2018/08/21/JkZpf2MLOuMitN6ZaN6UnP4Ab9TnL41qHlpyeBkA.jpeg) | Glass; {Glass: 3, Organic/Trash: 1} | Metal | 3.68 (MEDIUM) | 4 | 3627.7 | 162.6 | 200 | No |
| 14 | [667 · ODBL (c) OpenLitterMap & Contributors](https://olm-s3.s3.eu-west-1.amazonaws.com/2018/10/27/fehTRWJYenyvUUaoaNKsWKiIjmWXqjxEvwHKAIJo.jpeg) | Glass; {Plastic: 3, Glass: 5} | Organic/Trash | 2.51 (MEDIUM) | 1 | 6169.5 | 161.7 | 200 | No |
| 15 | [582 · ODBL (c) OpenLitterMap & Contributors](https://olm-s3.s3.eu-west-1.amazonaws.com/764/J0Ors1rts9CKkJrW4gQOJvgQliw5s1ZFITm74uMw.jpeg) | Glass; {Glass: 3, Metal: 2, Organic/Trash: 1} | Plastic | 4.81 (MEDIUM) | 10 | 13639.0 | 183.9 | 200 | No |
| 16 | [249 · ODBL (c) OpenLitterMap & Contributors](https://olm-s3.s3.eu-west-1.amazonaws.com/2019/04/18/d5i1aibOuHTAsrPTMsOYCZrcHcIlyN62LijHu6a0.jpeg) | Metal; {Metal: 2} | Metal | 2.20 (LOW) | 1 | 2296.8 | 154.4 | 200 | Yes |
| 17 | [428 · ODBL (c) OpenLitterMap & Contributors](https://olm-s3.s3.eu-west-1.amazonaws.com/2019/05/05/uDr6txuRRKBSV9UpZLP8ZdEHVPmHuxQ05Rsalb1u.jpeg) | Metal; {Metal: 2} | Metal | 3.46 (MEDIUM) | 2 | 4270.7 | 158.9 | 200 | Yes |
| 18 | [446 · ODBL (c) OpenLitterMap & Contributors](https://olm-s3.s3.eu-west-1.amazonaws.com/2019/04/17/V7S7kC38l2su711JnuA7ny903oROYMue4lR9aLdc.jpeg) | Metal; {Metal: 4} | Metal | 4.57 (MEDIUM) | 5 | 4675.1 | 172.1 | 200 | Yes |
| 19 | [491 · ODBL (c) OpenLitterMap & Contributors](https://olm-s3.s3.eu-west-1.amazonaws.com/2018/10/06/25O4vzUaxDSQU2L3bP9ZEjIUCRHtAqx48luyhPMd.jpeg) | Metal; {Metal: 2} | Plastic | 2.91 (MEDIUM) | 2 | 2160.4 | 188.2 | 200 | No |
| 20 | [1309 · CC](https://img.tacodataset.org/thumb/48323565261_640.jpg) | Metal; {Metal: 2} | Metal | 2.65 (MEDIUM) | 2 | 571.6 | 116.8 | 200 | Yes |
| 21 | [1478 · CC](https://img.tacodataset.org/thumb/48701155661_640.jpg) | Organic/Trash; {Organic/Trash: 3} | Plastic | 1.64 (LOW) | 1 | 414.9 | 88.0 | 200 | No |
| 22 | [110 · CC](https://img.tacodataset.org/thumb/48700805793_640.jpg) | Organic/Trash; {Organic/Trash: 2} | Plastic | 1.61 (LOW) | 1 | 514.4 | 117.6 | 200 | No |
| 23 | [171 · CC](https://img.tacodataset.org/thumb/48693778298_640.jpg) | Organic/Trash; {Organic/Trash: 2} | Plastic | 2.84 (MEDIUM) | 4 | 405.4 | 77.1 | 200 | No |
| 24 | [180 · CC](https://img.tacodataset.org/thumb/48694282617_640.jpg) | Organic/Trash; {Organic/Trash: 2} | Plastic | 2.04 (LOW) | 2 | 471.1 | 102.1 | 200 | No |
| 25 | [490 · ODBL (c) OpenLitterMap & Contributors](https://olm-s3.s3.eu-west-1.amazonaws.com/2018/09/04/OcGZJJYKaC0EVlQwATf3v2xH6vMgkzniLg1HFtDj.jpeg) | Organic/Trash; {Organic/Trash: 2} | Plastic | 3.53 (MEDIUM) | 4 | 4642.8 | 155.9 | 200 | No |

## Interpretation and recommendations

The endpoint response includes the detected classes, a dominant class, severity score/level, and inference time. Interpret the 25-image dominant-class match rate cautiously: the sample is balanced by class, deliberately small, and selected from annotated outdoor scenes. Severity is the service’s rule-based estimate from predicted object coverage, hazard weight, and item count; it is not a separately human-rated ground-truth severity.

For Sprint 2, keep the endpoint fetch limit and HTTPS behavior intact, review every class mismatch and no-detection case, and compare API round-trip time with `inference_ms` to distinguish image-host delay from model delay. If the local result is being used as a deployment claim, repeat the same manifest against the authorized staging URL and record its exact service revision; this run only demonstrates the checked-out API locally.

## Reproducibility and source

- Endpoint implementation: `ai/inference/app.py` (`POST /api/v1/detect-url`).
- Severity implementation: `ai/inference/severity_calculator.py` (score is bounded to 0–10 and uses coverage, material hazard weight, and item count).
- Model class mapping: `ai/class_mapping.json` and `ai/training/cleanops_yolov8_training.ipynb`.
- Image source and annotations: [TACO dataset repository](https://github.com/pedropro/TACO), `TACO/data/annotations.json`; image-level source/license metadata is recorded in that annotation file.
- Raw per-image output: `docs/qa/ai_real_street_benchmark.csv`.
- Source manifest: `docs/qa/benchmark_sources.json`.

**Limitations:** This is a 25-image smoke/benchmark run on CPU and the repository checkpoint. It does not assess sustained load, field-camera distribution, service uptime, or severity correctness against expert ratings. Image copyright/license metadata is shown per row; images themselves are not redistributed.
]
