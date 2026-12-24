#!/usr/bin/env python3
"""CleanOps AI service - Docker + real-street benchmark (v2).

One run does:
  * (optional) starts the container with --memory=1024m and measures cold start
  * GET /health, POST /api/v1/detect (multipart), POST /api/v1/detect-url
    against every URL in the urls file
  * checks the DetectResponse JSON schema and that both endpoints agree
  * latency p50 / p95 (wall-clock and server-side inference_ms), first-request time
  * per-category hit rate
  * Supabase / octet-stream check (any HTTP 415 is counted and flagged)
  * idle RAM, peak RAM, peak CPU (docker stats), docker inspect OOMKilled

Only the Python standard library is needed (plus the docker CLI for RAM/OOM).

Examples
  python benchmark_docker.py --image cleanops-ai:bench --urls urls_benchmark.txt
  python benchmark_docker.py --no-start --name cleanops-ai-bench --urls urls_benchmark.txt

urls file format, one per line:   Category | https://...
  Category = Plastic | Paper/Cardboard | Glass | Metal | Organic/Trash | Clean
  Lines starting with # are ignored.
"""
import argparse
import json
import os
import re
import subprocess
import sys
import threading
import time
import urllib.error
import urllib.parse
import urllib.request
import uuid
from concurrent.futures import ThreadPoolExecutor

UA = "CleanOpsBenchmark/2.0 (graduation project)"
WASTE = ["Plastic", "Paper/Cardboard", "Glass", "Metal", "Organic/Trash"]
TOP_KEYS = ["image", "model", "detections", "summary", "severity", "inference_ms"]
SEV_KEYS = ["score", "level", "dominant_class", "worst_hazard_class"]
DET_KEYS = ["id", "class_id", "class_name", "confidence", "bbox",
            "bbox_normalized", "area_px", "coverage_ratio"]


# ----------------------------------------------------------------- helpers
def http(method, url, data=None, headers=None, timeout=120):
    """Return (status, body_bytes, wall_ms). Never raises on HTTP errors."""
    h = {"User-Agent": UA}
    h.update(headers or {})
    req = urllib.request.Request(url, data=data, headers=h, method=method)
    t0 = time.perf_counter()
    try:
        with urllib.request.urlopen(req, timeout=timeout) as r:
            body, status = r.read(), r.status
    except urllib.error.HTTPError as e:
        body, status = e.read(), e.code
    except Exception as e:  # noqa: BLE001  (network error, timeout...)
        body, status = str(e).encode(), 0
    return status, body, (time.perf_counter() - t0) * 1000


def multipart(field, filename, content_type, payload):
    boundary = "----bench" + uuid.uuid4().hex
    head = (f"--{boundary}\r\nContent-Disposition: form-data; name=\"{field}\"; "
            f"filename=\"{filename}\"\r\nContent-Type: {content_type}\r\n\r\n").encode()
    body = head + payload + f"\r\n--{boundary}--\r\n".encode()
    return body, {"Content-Type": f"multipart/form-data; boundary={boundary}"}


def sh(cmd):
    try:
        p = subprocess.run(cmd, capture_output=True, text=True, timeout=120)
        return p.returncode, (p.stdout or "").strip()
    except Exception as e:  # noqa: BLE001
        return 1, str(e)


def to_mib(text):
    m = re.match(r"\s*([\d.]+)\s*([A-Za-z]+)", text)
    if not m:
        return None
    v, u = float(m.group(1)), m.group(2).lower()
    f = {"b": 1 / 1048576, "kb": 1000 / 1048576, "kib": 1 / 1024, "mb": 1e6 / 1048576,
         "mib": 1, "gb": 1e9 / 1048576, "gib": 1024}.get(u)
    return v * f if f else None


def docker_stats(name):
    """Return (cpu_percent, mem_mib) or (None, None)."""
    rc, out = sh(["docker", "stats", "--no-stream", "--format",
                  "{{.CPUPerc}}|{{.MemUsage}}", name])
    if rc != 0 or "|" not in out:
        return None, None
    cpu, mem = out.split("|", 1)
    try:
        cpu_v = float(cpu.strip().rstrip("%"))
    except ValueError:
        cpu_v = None
    return cpu_v, to_mib(mem.split("/")[0])


class Sampler(threading.Thread):
    def __init__(self, name):
        super().__init__(daemon=True)
        self.name_, self.stop_, self.cpu, self.mem = name, threading.Event(), [], []

    def run(self):
        while not self.stop_.is_set():
            c, m = docker_stats(self.name_)
            if c is not None:
                self.cpu.append(c)
            if m is not None:
                self.mem.append(m)
            self.stop_.wait(0.3)


def pct(values, p):
    if not values:
        return None
    s = sorted(values)
    k = max(0, min(len(s) - 1, int(round(p / 100 * len(s) + 0.5)) - 1))
    return s[k]


def fmt(x, nd=0):
    return "-" if x is None else f"{x:.{nd}f}"


# ------------------------------------------------------------ schema check
def check_schema(resp):
    problems = []
    if not isinstance(resp, dict):
        return ["response is not a JSON object"]
    for k in TOP_KEYS:
        if k not in resp:
            problems.append(f"missing {k}")
    summ = resp.get("summary") or {}
    if "total_coverage_ratio" not in summ:
        problems.append("missing summary.total_coverage_ratio")
    sev = resp.get("severity") or {}
    for k in SEV_KEYS:
        if k not in sev:
            problems.append(f"missing severity.{k}")
    if not isinstance(resp.get("inference_ms"), (int, float)):
        problems.append("inference_ms not a number")
    dets = resp.get("detections")
    if not isinstance(dets, list):
        problems.append("detections not a list")
    else:
        for d in dets:
            for k in DET_KEYS:
                if k not in d:
                    problems.append(f"detection missing {k}")
                    break
    return problems


def strip_timing(resp):
    r = dict(resp)
    r.pop("inference_ms", None)
    return json.dumps(r, sort_keys=True)


# ------------------------------------------------------------------- main
def load_urls(path):
    items = []
    for line in open(path, encoding="utf-8-sig"):
        line = line.strip()
        if not line or line.startswith("#"):
            continue
        if "|" in line:
            cat, url = [x.strip() for x in line.split("|", 1)]
        else:
            cat, url = "Unknown", line
        items.append((cat, url))
    return items


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--image", default="cleanops-ai:bench")
    ap.add_argument("--name", default="cleanops-ai-bench")
    ap.add_argument("--memory", default="1024m")
    ap.add_argument("--port", type=int, default=8000)
    ap.add_argument("--base-url", default=None)
    ap.add_argument("--env", action="append", default=[], help="KEY=VALUE (repeatable)")
    ap.add_argument("--urls", default="urls_benchmark.txt")
    ap.add_argument("--out-dir", default="benchmark_out")
    ap.add_argument("--no-start", action="store_true",
                    help="use an already running container/service (no cold-start number)")
    ap.add_argument("--keep", action="store_true", help="do not remove the container at the end")
    ap.add_argument("--imgsz", type=int, default=None, help="inference size inside the container")
    ap.add_argument("--weights", default=None, help="local .pt file mounted into the container")
    ap.add_argument("--burst", type=int, default=5, help="number of concurrent /detect requests")
    ap.add_argument("--max-latency-ms", type=float, default=12000, help="backend read timeout")
    a = ap.parse_args()
    if a.imgsz:
        a.out_dir = f"{a.out_dir}_{a.imgsz}"
    if a.weights and not os.path.isfile(a.weights):
        sys.exit(f"weights file not found: {a.weights}")
    if a.no_start and (a.imgsz or a.weights):
        sys.exit("--imgsz / --weights need the script to start the container")

    base = (a.base_url or f"http://localhost:{a.port}").rstrip("/")
    os.makedirs(a.out_dir, exist_ok=True)
    cache = os.path.join(a.out_dir, "images")
    os.makedirs(cache, exist_ok=True)
    R = {"base_url": base, "memory_limit": a.memory, "container": a.name}
    items = load_urls(a.urls)
    print(f"{len(items)} urls loaded from {a.urls}")

    # ---- 1. start container + cold start
    if not a.no_start:
        sh(["docker", "rm", "-f", a.name])
        envs = {"CONF_THRESHOLD": "0.25", "CONFIDENT_THRESHOLD": "0.50"}
        envs.update(dict(e.split("=", 1) for e in a.env))
        if a.imgsz:
            envs["IMGSZ"] = str(a.imgsz)
        if a.weights:
            envs["MODEL_PATH"] = "/tmp/bench_weights.pt"
        cmd = ["docker", "run", "-d", "--name", a.name, f"--memory={a.memory}",
               f"--memory-swap={a.memory}", "-p", f"{a.port}:8000"]
        for k, v in envs.items():
            cmd += ["-e", f"{k}={v}"]
        if a.weights:
            cmd += ["-v", f"{os.path.abspath(a.weights)}:/tmp/bench_weights.pt:ro"]
        cmd.append(a.image)
        print("RUN:", " ".join(cmd))
        t0 = time.perf_counter()
        rc, out = sh(cmd)
        if rc != 0:
            sys.exit(f"docker run failed: {out}")
        R["docker_run_cmd"] = " ".join(cmd)
        while True:
            st, body, _ = http("GET", base + "/health", timeout=5)
            if st == 200 and b'"model_loaded":true' in body.replace(b" ", b""):
                R["cold_start_s"] = round(time.perf_counter() - t0, 1)
                break
            if time.perf_counter() - t0 > 300:
                sys.exit("service did not become healthy in 300 s - check: docker logs " + a.name)
            time.sleep(1)
        print(f"cold start (docker run -> /health ok + model loaded): {R['cold_start_s']} s")
    else:
        R["cold_start_s"] = None

    # ---- 2. /health
    st, body, ms = http("GET", base + "/health")
    health = json.loads(body) if st == 200 else {}
    R["health"] = {"status": st, "ms": round(ms), "body": health}
    print("/health:", st, health.get("status"), health.get("classes"))
    if st != 200:
        sys.exit("/health failed")

    # ---- 3. idle RAM
    time.sleep(3)
    cpu, mem = docker_stats(a.name)
    R["idle_ram_mib"], R["idle_cpu_pct"] = mem, cpu
    print(f"idle RAM: {fmt(mem, 1)} MiB   CPU: {fmt(cpu, 2)} %")

    sampler = Sampler(a.name)
    sampler.start()

    # ---- 4. benchmark loop
    rows = []
    first_ok = None
    status_415 = 0
    for i, (cat, url) in enumerate(items, 1):
        row = {"i": i, "category": cat, "url": url,
               "supabase": "supabase" in urlparse_host(url)}
        # endpoint A: /detect-url
        st, body, ms = http("POST", base + "/api/v1/detect-url",
                            json.dumps({"image_url": url}).encode(),
                            {"Content-Type": "application/json"})
        row["url_status"], row["url_wall_ms"] = st, ms
        status_415 += st == 415
        ju = None
        if st == 200:
            if first_ok is None:
                first_ok = ("/detect-url", ms)
                row["first_url"] = True
            ju = json.loads(body)
            row["url_infer_ms"] = ju.get("inference_ms")
            row["url_schema_problems"] = check_schema(ju)
            row["classes"] = sorted({d["class_name"] for d in ju.get("detections", [])})
            row["n_det"] = len(ju.get("detections", []))
            row["severity"] = (ju.get("severity") or {})
            row["coverage"] = (ju.get("summary") or {}).get("total_coverage_ratio")
        else:
            row["error"] = body[:200].decode("utf-8", "replace")
        # endpoint B: /detect with the same image bytes
        fp = os.path.join(cache, f"{i:02d}.img")
        if not os.path.exists(fp):
            s2, b2, _ = http("GET", url)
            if s2 == 200:
                open(fp, "wb").write(b2)
            time.sleep(1)  # be polite to Wikimedia
        if os.path.exists(fp):
            payload = open(fp, "rb").read()
            ctype = "image/png" if payload[:4] == b"\x89PNG" else (
                "image/webp" if payload[8:12] == b"WEBP" else "image/jpeg")
            mp, hdr = multipart("file", f"{i:02d}.jpg", ctype, payload)
            st, body, ms = http("POST", base + "/api/v1/detect", mp, hdr)
            row["up_status"], row["up_wall_ms"] = st, ms
            status_415 += st == 415
            if st == 200:
                if first_ok is None:
                    first_ok = ("/detect", ms)
                    row["first_up"] = True
                jd = json.loads(body)
                row["up_classes"] = sorted({d["class_name"] for d in jd.get("detections", [])})
                row["up_n_det"] = len(jd.get("detections", []))
                row["up_infer_ms"] = jd.get("inference_ms")
                row["up_schema_problems"] = check_schema(jd)
                if ju is not None:
                    row["same_result"] = strip_timing(jd) == strip_timing(ju)
        else:
            row["up_status"] = "download_failed"
        print(f"[{i:02d}/{len(items)}] {cat:16s} url={row['url_status']} "
              f"up={row.get('up_status')} det={row.get('n_det')} "
              f"{fmt(row['url_wall_ms'])} ms")
        rows.append(row)

    # ---- 5. octet-stream upload check (Supabase-style content type)
    octet = None
    for f in sorted(os.listdir(cache)):
        mp, hdr = multipart("file", "t.jpg", "application/octet-stream",
                            open(os.path.join(cache, f), "rb").read())
        octet, _, _ = http("POST", base + "/api/v1/detect", mp, hdr)
        status_415 += octet == 415
        break
    R["octet_stream_upload_status"] = octet

    burst = []
    images = sorted(os.listdir(cache))
    if images and a.burst > 0:
        payload = open(os.path.join(cache, images[0]), "rb").read()
        ctype = "image/png" if payload[:4] == b"\x89PNG" else (
            "image/webp" if payload[8:12] == b"WEBP" else "image/jpeg")
        mp, hdr = multipart("file", "burst.jpg", ctype, payload)

        def one(_):
            status, _body, ms = http("POST", base + "/api/v1/detect", mp, hdr)
            return status, ms

        with ThreadPoolExecutor(max_workers=a.burst) as pool:
            burst = list(pool.map(one, range(a.burst)))
    R["burst"] = {"n": len(burst), "ok": sum(1 for s, _ in burst if s == 200),
                  "p95_wall_ms": pct([ms for _, ms in burst], 95)}

    sampler.stop_.set()
    sampler.join(timeout=15)
    R["peak_ram_mib"] = max(sampler.mem) if sampler.mem else None
    R["peak_cpu_pct"] = max(sampler.cpu) if sampler.cpu else None
    R["ram_samples"] = len(sampler.mem)

    # ---- 6. OOM
    rc, out = sh(["docker", "inspect", "-f",
                  "{{.State.OOMKilled}} {{.State.Status}} {{.RestartCount}}", a.name])
    R["docker_inspect_oom_status_restarts"] = out if rc == 0 else None
    R["oom_killed"] = out.split()[0] if rc == 0 and out else None

    # ---- 7. aggregate
    def lat(key, status_key, first_key):
        v = [r[key] for r in rows if r.get(status_key) == 200
             and not r.get(first_key) and isinstance(r.get(key), (int, float))]
        return {"p50": pct(v, 50), "p95": pct(v, 95), "n": len(v)}
    R["first_ok_request"] = {"endpoint": first_ok[0], "wall_ms": first_ok[1]} if first_ok else None
    L = R["latency"] = {
        "detect_url_wall_ms": lat("url_wall_ms", "url_status", "first_url"),
        "detect_wall_ms": lat("up_wall_ms", "up_status", "first_up"),
        "detect_url_inference_ms": lat("url_infer_ms", "url_status", "first_url"),
        "detect_inference_ms": lat("up_infer_ms", "up_status", "first_up"),
    }
    ok_url = sum(1 for r in rows if r["url_status"] == 200)
    ok_up = sum(1 for r in rows if r.get("up_status") == 200)
    bad_schema = sum(1 for r in rows if r.get("url_schema_problems") or r.get("up_schema_problems"))
    R["totals"] = {"urls": len(rows), "detect_url_200": ok_url, "detect_200": ok_up,
                   "schema_failures": bad_schema, "http_415_total": status_415,
                   "same_result_both_endpoints": sum(1 for r in rows if r.get("same_result")),
                   "compared": sum(1 for r in rows if "same_result" in r)}
    cats = {}
    for r in rows:
        c = cats.setdefault(r["category"], {"n": 0, "up_ok": 0, "up_class_hit": 0, "up_any": 0,
                                            "url_ok": 0, "url_class_hit": 0, "url_any": 0})
        c["n"] += 1
        if r.get("up_status") == 200:
            c["up_ok"] += 1
            c["up_any"] += r["up_n_det"] > 0
            c["up_class_hit"] += (r["category"] in r["up_classes"]) if r["category"] != "Clean" else (r["up_n_det"] == 0)
        if r["url_status"] == 200:
            c["url_ok"] += 1
            c["url_any"] += r["n_det"] > 0
            c["url_class_hit"] += (r["category"] in r["classes"]) if r["category"] != "Clean" else (r["n_det"] == 0)
    R["per_category"] = cats
    R["rows"] = rows

    clean = [r for r in rows if r["category"] == "Clean" and r.get("up_status") == 200]
    R["clean_zero_box_pct"] = (round(100 * sum(r["up_n_det"] == 0 for r in clean) / len(clean), 1)
                               if clean else None)
    walls = [r[k] for r in rows for k, s in (("url_wall_ms", "url_status"), ("up_wall_ms", "up_status"))
             if r.get(s) == 200]
    walls += [ms for s, ms in burst if s == 200]
    p95 = pct(walls, 95)
    checks = {
        "all requests 200": bool(rows) and all(r["url_status"] == 200 and r.get("up_status") == 200
                                               for r in rows) and all(s == 200 for s, _ in burst),
        "OOMKilled=false": R["oom_killed"] == "false",
        "p95 wall within limit": p95 is not None and p95 <= a.max_latency_ms,
    }
    R["gate"] = {"imgsz": a.imgsz, "p95_wall_ms": p95, "checks": checks,
                 "result": "PASS" if all(checks.values()) else "FAIL"}
    json.dump(R, open(os.path.join(a.out_dir, "benchmark_results.json"), "w"), indent=2, default=str)

    # ---- 8. markdown summary
    md = []
    md.append("| Metric | Value |\n|---|---|")
    md.append(f"| Memory limit | {a.memory} (swap = same) |")
    md.append(f"| Cold start (docker run to healthy) | {fmt(R['cold_start_s'], 1)} s |")
    fo = R["first_ok_request"]
    md.append(f"| First successful request (cold model) | {fmt(fo['wall_ms']) if fo else '-'} ms ({fo['endpoint'] if fo else '-'}) |")
    md.append(f"| Idle RAM | {fmt(R['idle_ram_mib'], 1)} MiB |")
    md.append(f"| Peak RAM during benchmark | {fmt(R['peak_ram_mib'], 1)} MiB ({R['ram_samples']} samples) |")
    md.append(f"| Peak CPU | {fmt(R['peak_cpu_pct'], 0)} % |")
    md.append(f"| OOMKilled | {R['oom_killed']} |")
    for k, label in [("detect_url_wall_ms", "/detect-url wall"), ("detect_wall_ms", "/detect wall"),
                     ("detect_url_inference_ms", "/detect-url inference_ms"),
                     ("detect_inference_ms", "/detect inference_ms")]:
        md.append(f"| {label} p50 / p95 | {fmt(L[k]['p50'])} / {fmt(L[k]['p95'])} ms (n={L[k]['n']}) |")
    t = R["totals"]
    md.append(f"| /detect-url 200 | {t['detect_url_200']}/{t['urls']} |")
    md.append(f"| /detect 200 | {t['detect_200']}/{t['urls']} |")
    md.append(f"| Schema failures | {t['schema_failures']} |")
    md.append(f"| Same result both endpoints | {t['same_result_both_endpoints']}/{t['compared']} |")
    md.append(f"| HTTP 415 responses | {t['http_415_total']} |")
    md.append(f"| /detect with application/octet-stream | HTTP {octet} |")
    md.append("\n| Category | URLs | /detect ok | /detect class hit | /detect any det | /detect-url ok | /detect-url class hit |\n|---|---|---|---|---|---|---|")
    for c, v in cats.items():
        md.append(f"| {c} | {v['n']} | {v['up_ok']} | {v['up_class_hit']} | {v['up_any']} | {v['url_ok']} | {v['url_class_hit']} |")
    md.append("\n(For the Clean category, 'class hit' means no detection.)")
    g = R["gate"]
    md.append(f"\n**Gate (imgsz={a.imgsz or 'default'}, {a.memory}): {g['result']}**")
    md.append(f"- p95 wall_ms: {fmt(g['p95_wall_ms'])} (limit {fmt(a.max_latency_ms)})")
    md.append(f"- burst: {R['burst']['ok']}/{R['burst']['n']} ok")
    md.append(f"- clean images with 0 boxes: {fmt(R['clean_zero_box_pct'], 1)} % (n={len(clean)})")
    for name, ok in g["checks"].items():
        md.append(f"- {name}: {'ok' if ok else 'FAILED'}")
    text = "\n".join(md)
    open(os.path.join(a.out_dir, "benchmark_summary.md"), "w", encoding="utf-8").write(text + "\n")
    print("\n" + text)

    fails = [r for r in rows if r["url_status"] != 200 or r.get("up_status") != 200]
    if fails:
        print("\nFAILED REQUESTS:")
        for r in fails:
            print(f"  #{r['i']} {r['category']} url={r['url_status']} up={r.get('up_status')} "
                  f"{r.get('error', '')[:100]}")
    print(f"\nFull data: {os.path.join(a.out_dir, 'benchmark_results.json')}")
    if not a.no_start and not a.keep:
        print("Container left running for docker stats / inspect screenshots; "
              f"remove later with: docker rm -f {a.name}")


def urlparse_host(url):
    return urllib.parse.urlparse(url).netloc.lower()


if __name__ == "__main__":
    main()
