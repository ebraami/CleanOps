# AI-1B: Real-Weight Docker Inference Test, 1 GB RAM Benchmark & Dataset Handoff

- **Date:** TODO (e.g. 14 Dec 2026)
- **Author:** Menna
- **Code tested:** `main` snapshot downloaded on TODO (date), file `ai/Dockerfile`
- **Model:** `ai/models/yolov8n_cleanops_best.pt` (YOLOv8n, 5 classes: Plastic, Paper/Cardboard, Glass, Metal, Organic/Trash)
- **Validation metrics (`ai/models/metrics.json`):** mAP50 = TODO, mAP50-95 = TODO, precision = TODO, recall = TODO

## 1. Summary

| Check | Result |
|---|---|
| `ai/Dockerfile` builds locally | TODO (pass / fail, build time) |
| Container runs with `--memory=1024m` (as in `deploy/docker-compose.aws.yml`) | TODO |
| Cold start until `GET /health` = 200 | TODO s |
| `test_real_weights_end_to_end` inside the container | TODO (passed / failed) |
| `POST /api/v1/detect-url` on real HTTPS images, 5 classes + 1 clean street | TODO (6 / 6 returned 200) |
| Peak RAM under the 1024 MiB cap | TODO MiB (TODO %) |
| OOMKilled / restarts | TODO / TODO |
| Dataset hand-off | Done, see section 7 |

## 2. How it was run

```
docker build -f ai/Dockerfile -t cleanops-ai:bench .
python benchmark_docker.py --image cleanops-ai:bench --urls urls.txt          # TODO: add --env / --cpus if the AWS compose sets them
docker cp ai\tests cleanops-ai-bench:/app/ai/tests
docker exec cleanops-ai-bench pip install --no-cache-dir pytest httpx
docker exec -w /app cleanops-ai-bench python -m pytest ai/tests/test_pipeline_e2e.py -k test_real_weights_end_to_end -v
```

The container command used by the benchmark: TODO (copy the `Command:` line from the results below).

## 3. Latency, memory and cold-start results

TODO: paste the content of `benchmark_output/benchmark_results.md` here.

## 4. Real-weight end-to-end test

```
TODO: paste the pytest output (the lines with the test name and the final "1 passed" / "failed" line)
```

## 5. Test images (real HTTPS URLs)

| Class | Image URL | Result |
|---|---|---|
| Plastic | TODO | TODO |
| Paper/Cardboard | TODO | TODO |
| Glass | TODO | TODO |
| Metal | TODO | TODO |
| Organic/Trash | TODO | TODO |
| Clean street | TODO | TODO (expected: few or no detections) |

## 6. Recommended Spring Boot HTTP timeouts

- `connectTimeout`: TODO ms
- `readTimeout`: TODO ms

How they were derived: `readTimeout = max(5000, 3 x warm p95 total latency, 1.5 x first request)`, rounded up to 500 ms; `connectTimeout` is 3000 ms because the backend and the AI service share a Docker network. Latency includes downloading the image from its URL, so slow image hosts need the larger read timeout.

## 7. Dataset hand-off for Data Analysis

- **Link:** TODO (shared AI/Data Drive folder, `TACO_clean.zip`)
- **Layout:** `train/`, `valid/`, `test/`, each with `images/*.jpg` and `labels/*.txt` (YOLO format), plus `data.yaml`, `class_mapping.json`, `README.txt`
- **Classes (same order as the model and `ai/cleanops_data.yaml`):** 0 Plastic, 1 Paper/Cardboard, 2 Glass, 3 Metal, 4 Organic/Trash
- **Counts:** train 4,817 images / 14,684 boxes; valid 580 / 1,929; test 607 / 1,821
- **Split:** leakage-free (no photo appears in more than one split), class-stratified 80/10/10, produced by `clean_taco.py` (seed 42)
- **Mapping:** the Task-3 keyword rule applied to the 18 TACO classes; `Bottle`, `Bottle cap`, `Cup`, `Lid` and `Straw` take the majority material (Plastic)
- TODO: confirm that the class names in `ai/cleanops_data.yaml` have the same order as above

## 8. Screenshots attached on the portal

1. `GET /health` returns `status: ok`, `model_loaded: true`
2. `POST /api/v1/detect-url` request and response
3. `docker stats --no-stream` showing memory against the 1 GiB limit

## 9. Limitations

- Measured on a laptop (TODO: CPU / RAM, Docker Desktop with WSL2), not on the AWS EC2 `t3.small`. The memory numbers carry over, but latency on EC2 can differ, so re-measure there if possible.
- Latency is measured from the client and includes fetching the image from its URL.
- Each image was requested several times, so the warm numbers measure repeated requests, not a large diverse set.
- Merged TACO classes mean glass bottles, metal caps and paper cups are labelled Plastic in the dataset, and the Glass class contains only broken glass.
