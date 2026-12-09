# AI Backend Contract QA Report — `POST /api/v1/detect-url`

| | |
|---|---|
| **Service** | FastAPI AI inference service (`ai/inference/app.py`, port 8000) |
| **Contract** | `docs/diagrams/api-contract-overview.png` — section 5 "Internal AI Inference Service" |
| **Related spec** | `docs/diagrams/` field contract (Screen-to-API-to-Database), Media Flow (Firebase URLs only) |
| **Tests** | `ai/tests/test_detect_url_contract.py` |
| **Tester** | Katrin Fayez |
| **Status** | Code review complete — **1 high-severity finding (SSRF)**. pytest results: fill in section 6. |

## 1. Scope

Verify that `POST /api/v1/detect-url`:

1. returns exactly the JSON fields promised by the contract (parity with `POST /api/v1/detect`);
2. is protected against SSRF (server-side request forgery);
3. handles slow / unreachable remote hosts (timeout);
4. falls back to `severity.score = 0` when nothing is detected.

## 2. Contract used as the reference

Section 5 of `api-contract-overview.png` (transcribed from the image):

- `GET /health` → `{ status: 'ok', model_loaded: true, classes: [Plastic, Paper/Cardboard, Glass, Metal, Organic/Trash] }`
- `POST /api/v1/detect` → multipart image upload → `detections[]`, `summary.total_coverage_ratio`, `severity.{score, level, dominant_class}`
- `POST /api/v1/detect-url` → JSON `{ image_url }` → "downloads image safely & returns identical DetectResponse JSON"

Media-flow rule (field-contract document): Flutter uploads to Firebase Storage; Spring Boot sends the **HTTPS Firebase download URL** to the AI service as `{"image_url": "..."}`; if the AI is down the backend stores `PENDING_AI`.

> **Limitation:** the image does not list the fields inside one `detections[]` item. For those, the reference is the `DetectResponse` schema in `app.py` (snapshot in the tests). Please confirm the full-resolution PNG matches this transcription.

## 3. Results summary

| # | Check | Result (code review) | Test(s) |
|---|---|---|---|
| 1 | Required contract fields present (`detections`, `summary.total_coverage_ratio`, `severity.score/level/dominant_class`) | **PASS** | `test_response_has_all_contract_required_fields` |
| 2 | `detect-url` returns the same `DetectResponse` as `detect` (same response model) | **PASS** | `test_detect_url_and_detect_return_identical_structure` |
| 3 | Exact field snapshot, types, ranges | **PASS** | `test_response_matches_implemented_schema_exactly`, `test_field_types_and_ranges` |
| 4 | Severity equals `calculate_severity(total_coverage, worst_class, count)` | **PASS** | `test_severity_matches_severity_calculator` |
| 5 | Zero detections → `severity.score = 0`, `level = LOW`, `dominant_class = null`, flag `no_waste_detected` | **PASS** | `test_zero_detections_gives_severity_zero` |
| 6 | Firebase HTTPS URLs accepted | **PASS** (accepted — but only because *everything* public/private is accepted, see F1) | `test_firebase_https_urls_are_accepted` |
| 7 | `localhost` / private IPs / link-local / non-http schemes rejected | **FAIL — F1** | `test_ssrf_urls_are_rejected_before_any_download` |
| 8 | Redirects not followed | **FAIL — F1** | `test_default_fetcher_does_not_follow_redirects` |
| 9 | Timeout handled (no 500, bounded wait) | **PASS with notes — F2** | `test_remote_timeout_returns_gateway_error_not_500`, `test_fetcher_is_called_with_timeout_and_size_limit` |
| 10 | Error paths: invalid image 400, missing field 422, model down 503 | **PASS** | `test_non_image_download_returns_400`, `test_missing_image_url_returns_422`, `test_model_not_loaded_returns_503` |

## 4. Findings

### F1 — SSRF protection is missing (HIGH)

`detect_url()` only checks that the scheme is `http`/`https` and that a host exists. Nothing checks *where* the host points:

- `http://localhost:8000/health`, `http://127.0.0.1/...`, `http://10.x.x.x`, `http://192.168.x.x` and the cloud metadata address `http://169.254.169.254/...` are all passed to the downloader.
- `default_url_fetcher` uses `follow_redirects=True`, so even a public URL can redirect the server to an internal address.
- URLs with embedded credentials and decimal / IPv6-mapped loopback forms (`http://2130706433/`, `http://[::ffff:127.0.0.1]/`) are also not blocked.

The service is internal, but the URL ultimately comes from user-controlled input (report photos), so it must not be able to reach internal services. This contradicts the task requirement "localhost/private IPs are rejected".

**Recommended fix** (needs the owner of `app.py` to review/merge): see Appendix A. It validates the resolved IPs (public addresses only), rejects credentials, and disables automatic redirects. Optional hardening: restrict hosts to Firebase Storage (`firebasestorage.googleapis.com`, `storage.googleapis.com`, `*.firebasestorage.app`) via an environment variable.

**Residual risk after the fix:** DNS rebinding (the name could resolve differently at download time). Full protection requires connecting to the already-validated IP. Acceptable for the current pilot; note for Term 2.

### F2 — Timeout behaviour (LOW)

- A 10 s timeout is passed to `httpx`. A timeout becomes **502** `"Could not fetch image URL: ReadTimeout"` — no 500, no crash. Matches the 502 documented in the endpoint.
- Semantically a gateway timeout is **504**; 502 is acceptable but the Spring Boot side should treat both as "AI unavailable → `PENDING_AI`".
- The `httpx` timeout applies per operation (connect/read), not to the whole download, so a server that sends data very slowly can exceed 10 s in total. The 10 MB size limit still bounds it. Consider an overall deadline.

### F3 — Response is a superset of the contract (INFO)

The response also contains `image`, `model`, `report_flags`, `inference_ms` and `severity.worst_hazard_class`, which are not shown in the contract image. This is backward compatible (extra fields), but the contract diagram should be updated so Spring Boot / Flutter developers know about them. `report_flags` (`no_waste_detected`, `dense_scene`) matter for the operator-review rule.

### F4 — Only HTTPS Firebase URLs are meant to be used, but any http(s) URL is accepted (LOW)

The field contract says `imageUrl` must be an HTTPS Firebase Storage URL (validated in Spring Boot). The AI service additionally accepts plain `http://` and any host. Enforcing HTTPS (and optionally the Firebase host allow-list) at the AI service gives defence in depth.

### F5 — CORS allows every origin (INFO)

`allow_origins=["*"]`. Fine for local development; the service is internal, so it should not be exposed publicly. Restrict or remove CORS before deployment.

## 5. How to run the tests

```bash
pip install pytest fastapi httpx pillow numpy python-multipart
pytest ai/tests -v                                   # all AI tests
pytest ai/tests/test_detect_url_contract.py -v       # this contract suite only
```

Tests use a fake model and a fake downloader: no weights and no internet needed.

## 6. Test run record (fill in after running)

| Command | Date | Passed | Failed | Notes |
|---|---|---|---|---|
| `python -m pytest ai/tests -v` (before fix) | 2026-12-09 | 121 | 13 | Failed only on SSRF / redirect checks in `test_detect_url_contract.py` (`F1`); `1` skipped (`ultralytics` absent) |
| `pytest -v` (after fix F1 + `pytest.ini`) | 2026-12-09 | 134 | 0 | All `13` SSRF & redirect tests now pass; `1` skipped (`test_real_weights_end_to_end`, `ultralytics` absent) |

## Appendix A — Proposed fix for F1 (`ai/inference/app.py`)

Add near the top:

```python
import ipaddress
import socket


def validate_image_url(raw_url: str) -> str:
    """SSRF guard: http(s) only, no credentials, host must resolve to PUBLIC addresses only."""
    parsed = urlparse(raw_url.strip())
    scheme = parsed.scheme.lower()
    if scheme not in ("http", "https") or not parsed.hostname:
        raise ValueError("image_url must be a valid http or https URL")
    if parsed.username or parsed.password:
        raise ValueError("image_url must not contain credentials")
    try:
        port = parsed.port or (443 if scheme == "https" else 80)
    except ValueError:
        raise ValueError("image_url has an invalid port")
    try:
        infos = socket.getaddrinfo(parsed.hostname, port, type=socket.SOCK_STREAM)
    except socket.gaierror:
        return raw_url   # unresolvable name: nothing to connect to, the downloader fails with 502
    for info in infos:
        ip = ipaddress.ip_address(info[4][0].split("%")[0])
        if ip.version == 6 and ip.ipv4_mapped:      # ::ffff:127.0.0.1 -> 127.0.0.1
            ip = ip.ipv4_mapped
        if not ip.is_global:                        # private, loopback, link-local, reserved...
            raise ValueError("image_url must point to a public host")
    return raw_url
```

In `detect_url()` replace the `urlparse` scheme check with:

```python
        raw_url = body.image_url.strip()
        try:
            validate_image_url(raw_url)
        except ValueError as exc:
            raise HTTPException(status_code=400, detail=str(exc))
```

In `default_url_fetcher()` change `follow_redirects=True` to `False`, and right after the `>= 400` check add:

```python
            if 300 <= resp.status_code < 400:
                raise ImageDecodeError(400, "Redirects are not followed for image URLs")
```

A host name that does not resolve is not rejected by the validator (the download then fails with 502); this keeps offline CI and tests that use fake host names working. The validator logic was checked stand-alone against all URL forms in the test list (loopback, private ranges, link-local, `0.0.0.0`, IPv6 loopback and mapped, decimal-integer IP, credentials, `file://`, `ftp://`), and Firebase hostnames were accepted.
