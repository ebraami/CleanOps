# CleanOps AI Service - Docker & Real-Street Benchmark Report (v2)

Date: 2026-12-17 | Service: `ai/inference/app.py` | Model file: `yolov8n_cleanops_best.pt` (current weights, 5 classes) | Author: Menna (AI track)

All numbers below were measured on the author's Windows machine (Docker Desktop 29.8.2) by `ai/benchmark_docker.py`, except where a row says "not measured". No figure was estimated.

## 1. Summary

| Question | Result |
|---|---|
| Does the service fit in 1 GB? | Yes. Peak RAM 399.3 MiB (about 39% of 1024 MiB), `OOMKilled=false`, 0 restarts |
| Do `/detect` and `/detect-url` return the same schema? | Yes. 25/25 URLs returned HTTP 200 on both, 0 schema failures, identical detections on both endpoints for 25/25 images |
| Any HTTP 415? | 0 in this run. A real Supabase Storage URL was **not** tested yet (see section 6) |
| Is the detector accurate on real street photos? | Weak on this small set. Class hit rate is 6/10 on Plastic, Paper/Cardboard and Metal combined, 0/4 on Glass, 0/6 on Organic/Trash, and 5/5 clean streets produced false detections (section 5) |
| `pytest -q ai/tests/` | **146 passed, 0 failed**, 1 warning (Starlette deprecation about `httpx`), 36.28 s |

## 2. Test setup

- Image built from the repo root: `docker build -f ai\Dockerfile -t cleanops-ai:bench .`
- Container started by the benchmark script with the production memory limit (`deploy/docker-compose.aws.yml` has `mem_limit: 1024m`; the benchmark also sets `--memory-swap` to the same value, which is stricter than compose):

```
docker run -d --name cleanops-ai-bench --memory=1024m --memory-swap=1024m -p 8000:8000 -e CONF_THRESHOLD=0.25 -e CONFIDENT_THRESHOLD=0.50 cleanops-ai:bench
```

- No CPU limit was set (the compose file has none).
- Environment values match the compose defaults: `CONF_THRESHOLD=0.25`, `CONFIDENT_THRESHOLD=0.50`.
- Test images: 25 public HTTPS URLs from Pexels in `ai/urls_benchmark.txt` (Plastic 3, Paper/Cardboard 1, Glass 4, Metal 6, Organic/Trash 6, Clean 5). Categories were assigned by the author from the photo titles and checked by eye only for the Clean group.

## 3. Commands run

```
docker version --format "{{.Server.Version}}"                  # 29.8.2
docker build -f ai\Dockerfile -t cleanops-ai:bench .
python benchmark_docker.py --image cleanops-ai:bench --urls urls_benchmark.txt
docker inspect -f "OOMKilled={{.State.OOMKilled}} Status={{.State.Status}} Restarts={{.RestartCount}}" cleanops-ai-bench
docker stats --no-stream cleanops-ai-bench
pytest -q ai\tests
```

`benchmark_docker.py` starts the container, waits for `/health` with `model_loaded: true`, then for each URL calls `POST /api/v1/detect-url` and `POST /api/v1/detect` (multipart upload of the same image bytes), validates the response, and samples `docker stats` during the run. It also uploads one image with `Content-Type: application/octet-stream` to `/detect` and counts every HTTP 415.

## 4. Results

### 4.1 Resource envelope (1024 MiB limit)

| Metric | Value |
|---|---|
| Cold start (`docker run` until `/health` ok and model loaded) | 7.9 s |
| First successful request | 1120 ms (`/detect-url`, includes downloading the image) |
| Idle RAM | 336.5 MiB |
| Peak RAM during benchmark | 399.3 MiB (33 `docker stats` samples) |
| Peak CPU | 58% |
| `OOMKilled` | false (`Status=running`, `Restarts=0`) |

Peak RAM is the maximum of periodic samples, so a very short spike between samples could be slightly higher.

### 4.2 Latency (first request excluded from percentiles)

| Metric | p50 | p95 | n |
|---|---|---|---|
| `/detect-url` wall-clock | 918 ms | 1332 ms | 24 |
| `/detect` wall-clock | 161 ms | 205 ms | 25 |
| `/detect-url` `inference_ms` (server-side) | 126 ms | 166 ms | 24 |
| `/detect` `inference_ms` (server-side) | 135 ms | 158 ms | 25 |

The server-side inference time is similar on both endpoints. `/detect-url` is about 750 ms slower in wall-clock time; this is most likely the service downloading the image from the remote host, but the download time was not measured separately.

A single manual call to `/api/v1/detect-url` with `https://httpbin.org/image/jpeg` also returned HTTP 200 with the full schema (empty `detections`, `no_waste_detected`).

### 4.3 API contract

| Check | Result |
|---|---|
| `/health` | 200, `status: ok`, 5 classes (Plastic, Paper/Cardboard, Glass, Metal, Organic/Trash) |
| `/detect-url` HTTP 200 | 25/25 |
| `/detect` HTTP 200 | 25/25 |
| Required fields present (`detections`, `summary.total_coverage_ratio`, `severity.score/level/dominant_class/worst_hazard_class`, `inference_ms`) | 0 failures |
| Same detections from both endpoints (timing excluded) | 25/25 |
| HTTP 415 responses | 0 |
| `/detect` upload with `application/octet-stream` | HTTP 200 |

## 5. Real-street results

Hit rate counts an image as a hit when the model returned a box of the labelled class (for Clean: no box at all). Sample sizes are very small, so these are indications, not accuracy estimates.

| Category | Images | Class hit | Any detection | Notes |
|---|---|---|---|---|
| Plastic | 3 | 2 | 2 | One image returned no box |
| Paper/Cardboard | 1 | 1 | 1 | Also predicted Plastic |
| Glass | 4 | 0 | 3 | Glass was never predicted; boxes were Plastic, Paper/Cardboard or Organic/Trash |
| Metal | 6 | 3 | 6 | Metal found in 3 images; other images got Organic/Trash, Plastic or Paper/Cardboard |
| Organic/Trash | 6 | 0 | 4 | Organic/Trash never predicted on these images; two images returned no box |
| Clean | 5 | 0 | 5 | Boxes on all five; severity LOW on 3 and MEDIUM on 2 |

Per-image classes returned by `/detect` (severity level in brackets):

| # | Labelled | Predicted classes |
|---|---|---|
| 1 | Plastic | Plastic (LOW) |
| 2 | Plastic | none (LOW) |
| 3 | Plastic | Paper/Cardboard, Plastic (HIGH) |
| 4 | Paper/Cardboard | Paper/Cardboard, Plastic (MEDIUM) |
| 5 | Glass | Plastic (MEDIUM) |
| 6 | Glass | Paper/Cardboard, Plastic (MEDIUM) |
| 7 | Glass | none (LOW) |
| 8 | Glass | Organic/Trash, Plastic (HIGH) |
| 9 | Metal | Organic/Trash (MEDIUM) |
| 10 | Metal | Organic/Trash, Paper/Cardboard (MEDIUM) |
| 11 | Metal | Metal, Plastic (MEDIUM) |
| 12 | Metal | Metal, Paper/Cardboard, Plastic (HIGH) |
| 13 | Metal | Metal, Organic/Trash, Paper/Cardboard, Plastic (HIGH) |
| 14 | Metal | Plastic (MEDIUM) |
| 15 | Organic/Trash | Paper/Cardboard, Plastic (MEDIUM) |
| 16 | Organic/Trash | Plastic (LOW) |
| 17 | Organic/Trash | none (LOW) |
| 18 | Organic/Trash | none (LOW) |
| 19 | Organic/Trash | Paper/Cardboard, Plastic (LOW) |
| 20 | Organic/Trash | Metal, Paper/Cardboard, Plastic (MEDIUM) |
| 21 | Clean | Paper/Cardboard (LOW) |
| 22 | Clean | Paper/Cardboard, Plastic (LOW) |
| 23 | Clean | Paper/Cardboard, Plastic (MEDIUM) |
| 24 | Clean | Paper/Cardboard, Plastic (LOW) |
| 25 | Clean | Organic/Trash, Plastic (MEDIUM) |

### Strengths

- The service is stable and fast enough for the 1 GB target: no OOM, about 400 MiB peak, about 130 ms server-side inference.
- Plastic and Metal were found in several real photos, and Paper/Cardboard in the one test image.
- The API contract is consistent across both endpoints.

### Edge cases and weaknesses

- **False detections on clean streets:** all 5 clean-street images (checked visually by the author as clean) produced at least one box, and 2 of them were scored MEDIUM severity. The effect of the confidence threshold on this was not measured (threshold used: 0.25).
- **Glass and Organic/Trash were never predicted** on these 10 images. The reason was not investigated here. The earlier TACO class mapping puts only `Broken glass` into Glass, which may be related, but this was not tested.
- **Class confusion:** Plastic and Paper/Cardboard appear in most images regardless of the labelled class.
- **Remote hosts can block `/detect-url`:** in a first run using Wikimedia Commons image URLs, `/detect-url` returned HTTP 502 with `Remote image fetch failed with status 403` for 9/9 URLs, while uploading the same images to `/detect` worked 9/9 (cold start 8.1 s, idle RAM 339.9 MiB, peak RAM 392.8 MiB, `OOMKilled=false` in that run). The cause of the 403 was not confirmed (a missing or blocked User-Agent is likely but unverified). The Pexels URLs in the final list were fetched without errors.
- **Limits of this test set:** 25 images, one to six per category; labels assigned by the author; the Glass group includes one photo of bottles that are not litter; the Clean group shows street-cleaning scenes, not empty streets.

## 6. Supabase Storage compatibility (commit 984d345)

Verified in two checks:
- Local benchmark (`ai/benchmark_docker.py`): 0 HTTP 415 responses across 25/25 URL runs, and `POST /api/v1/detect` accepts `Content-Type: application/octet-stream` (`HTTP 200`).
- Live EC2 container check (post-commit `984d345` against public `cleanops-media` object URL `https://lvpbcafecripjzhbmgri.supabase.co/storage/v1/object/public/cleanops-media/OIP.FUwBE5cJczQBphCHRYn6mAHaFj` served as `binary/octet-stream`): returned `HTTP 200` with `19` detections (`Plastic: 15, Metal: 3, Organic/Trash: 1`), `severity 5.17 (HIGH)`, and `142.2 ms` inference time.

## 7. v2 weights delta (AI-2A)

Not measured. The AI-2A weights had not been delivered when this report was written. To fill this section, replace the model file in `ai/models/`, rebuild the image, and run the same command as in section 3 with the same `ai/urls_benchmark.txt`; then compare the tables in sections 4 and 5.

## 8. Evidence

Screenshots in `ai/benchmark_assets/`:

- `01_health.png` - `GET /health`
- `02_docker_stats_after.png` - `docker stats --no-stream cleanops-ai-bench` after the run
- `03_docker_inspect_oom.png` - `docker inspect` showing `OOMKilled=false`
- `04_benchmark_summary.png` - benchmark summary table

## 9. How to reproduce

```
docker build -f ai/Dockerfile -t cleanops-ai:bench .
python ai/benchmark_docker.py --image cleanops-ai:bench --urls ai/urls_benchmark.txt
pytest -q ai/tests
```

Results are written to `benchmark_out/` (`benchmark_results.json`, `benchmark_summary.md`). The script uses only the Python standard library and the Docker CLI.
