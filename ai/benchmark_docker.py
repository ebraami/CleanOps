#!/usr/bin/env python3
"""CleanOps AI container benchmark (real weights, RAM-capped). Python standard library only.

Example (PowerShell):
    python benchmark_docker.py --image cleanops-ai:bench --urls urls.txt

What it does
  1. docker run --memory=1024m -p 8000:8000 <image>, and times the COLD START (docker run -> GET /health == 200)
  2. samples `docker stats` the whole time to find the PEAK container RAM
  3. reads /openapi.json to find how POST /api/v1/detect-url wants the image URL (json body / form / query)
  4. sends 1 FIRST request, then N WARM rounds over every URL, and reports p50 / p95 latency
  5. reads OOMKilled / restart count, then writes benchmark_results.json + benchmark_results.md

Use --no-docker --base-url http://127.0.0.1:8000 to benchmark a container that is already running
(latency only: no cold start and no RAM numbers).

urls.txt format, one image per line:   <label> <https-url>      (lines starting with # are ignored)
"""
from __future__ import annotations

import argparse
import json
import math
import os
import platform
import re
import subprocess
import sys
import threading
import time
import urllib.error
import urllib.parse
import urllib.request
from datetime import datetime, timezone
from pathlib import Path

UA = {"User-Agent": "Mozilla/5.0 (CleanOps benchmark)"}
UNITS = {"b": 1, "kb": 1e3, "kib": 1024, "mb": 1e6, "mib": 1024 ** 2, "gb": 1e9, "gib": 1024 ** 3}


# --------------------------------------------------------------------------- helpers
def sh(cmd: list[str], timeout: float | None = None) -> subprocess.CompletedProcess:
    return subprocess.run(cmd, capture_output=True, text=True, timeout=timeout)


def percentile(values: list[float], q: float) -> float:
    """Nearest-rank percentile."""
    s = sorted(values)
    return s[max(1, math.ceil(q / 100 * len(s))) - 1]


def to_mib(text: str) -> float:
    m = re.match(r"\s*([\d.]+)\s*([A-Za-z]+)", text)
    return float(m.group(1)) * UNITS[m.group(2).lower()] / 1024 ** 2


def parse_mem_usage(line: str) -> tuple[float, float]:
    """'312.4MiB / 1GiB' -> (312.4, 1024.0) in MiB."""
    used, limit = line.split("/")
    return to_mib(used), to_mib(limit)


def http(method: str, url: str, *, body=None, form=None, timeout: float = 120):
    headers = dict(UA)
    data = None
    if body is not None:
        data = json.dumps(body).encode()
        headers["Content-Type"] = "application/json"
    elif form is not None:
        data = urllib.parse.urlencode(form).encode()
        headers["Content-Type"] = "application/x-www-form-urlencoded"
    req = urllib.request.Request(url, data=data, method=method, headers=headers)
    t0 = time.perf_counter()
    try:
        with urllib.request.urlopen(req, timeout=timeout) as r:
            raw, status = r.read(), r.status
    except urllib.error.HTTPError as e:
        raw, status = e.read(), e.code
    except Exception as e:                     # connection refused, timeout ...
        return 0, None, (time.perf_counter() - t0) * 1000, str(e)[:200]
    ms = (time.perf_counter() - t0) * 1000
    try:
        js = json.loads(raw)
    except Exception:
        js = None
    return status, js, ms, raw[:200].decode("utf-8", "replace")


def read_urls(path: Path) -> list[tuple[str, str]]:
    out = []
    for line in path.read_text(encoding="utf-8").splitlines():
        line = line.strip()
        if not line or line.startswith("#"):
            continue
        label, _, url = line.partition(" ")
        if url.strip().startswith("http"):
            out.append((label.strip(), url.strip()))
    return out


def check_image_url(url: str) -> tuple[bool, str]:
    try:
        req = urllib.request.Request(url, headers=UA)
        with urllib.request.urlopen(req, timeout=30) as r:
            ctype = r.headers.get("Content-Type", "")
            r.read(512)
            ok = r.status == 200 and ctype.lower().startswith("image/")
            return ok, f"HTTP {r.status} {ctype}"
    except Exception as e:
        return False, str(e)[:80]


# --------------------------------------------------------------------------- endpoint discovery
def _resolve(spec: dict, schema: dict) -> dict:
    while "$ref" in schema:
        node = spec
        for part in schema["$ref"].lstrip("#/").split("/"):
            node = node[part]
        schema = node
    return schema


def discover_endpoint(spec: dict, suffix: str):
    """Return (path, kind, field) for the POST operation ending with `suffix`."""
    for path, item in spec.get("paths", {}).items():
        if not path.endswith(suffix) or "post" not in item:
            continue
        op = item["post"]
        for p in op.get("parameters", []):
            if p.get("in") == "query" and "url" in p["name"].lower():
                return path, "query", p["name"]
        content = op.get("requestBody", {}).get("content", {})
        for ctype, kind in (("application/json", "json"), ("application/x-www-form-urlencoded", "form")):
            if ctype in content:
                props = _resolve(spec, content[ctype].get("schema", {})).get("properties", {})
                cands = [k for k in props if "url" in k.lower()]
                if cands:
                    return path, kind, cands[0]
    return None


def send(base: str, path: str, kind: str, field: str, image_url: str, timeout: float):
    if kind == "json":
        return http("POST", base + path, body={field: image_url}, timeout=timeout)
    if kind == "form":
        return http("POST", base + path, form={field: image_url}, timeout=timeout)
    return http("POST", base + path + "?" + urllib.parse.urlencode({field: image_url}), timeout=timeout)


# --------------------------------------------------------------------------- RAM sampler
class MemSampler(threading.Thread):
    def __init__(self, name: str):
        super().__init__(daemon=True)
        self.container, self.samples, self.limit_mib, self._halt = name, [], None, threading.Event()

    def run(self):
        while not self._halt.is_set():
            p = sh(["docker", "stats", "--no-stream", "--format", "{{.MemUsage}}", self.container])
            if p.returncode == 0 and p.stdout.strip():
                try:
                    used, limit = parse_mem_usage(p.stdout.strip().splitlines()[0])
                    self.samples.append(used)
                    self.limit_mib = limit
                except Exception:
                    pass
            self._halt.wait(0.2)

    def stop(self):
        self._halt.set()
        self.join(timeout=15)


# --------------------------------------------------------------------------- main
def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--image", help="docker image to run, e.g. cleanops-ai:bench")
    ap.add_argument("--urls", required=True, type=Path, help="urls.txt (label + https image URL per line)")
    ap.add_argument("--name", default="cleanops-ai-bench")
    ap.add_argument("--memory", default="1024m", help="container RAM cap (the AWS compose uses mem_limit 1024m)")
    ap.add_argument("--port", type=int, default=8000)
    ap.add_argument("--rounds", type=int, default=5, help="warm rounds over every URL")
    ap.add_argument("--startup-timeout", type=float, default=300)
    ap.add_argument("--request-timeout", type=float, default=120)
    ap.add_argument("--endpoint-suffix", default="/detect-url")
    ap.add_argument("--no-docker", action="store_true", help="benchmark an already running service (use with --base-url)")
    ap.add_argument("--base-url", help="e.g. http://127.0.0.1:8000 (only with --no-docker)")
    ap.add_argument("--cleanup", action="store_true", help="stop and remove the container at the end")
    ap.add_argument("--out", type=Path, default=Path("benchmark_output"))
    a = ap.parse_args()

    if not a.no_docker and not a.image:
        ap.error("--image is required unless --no-docker is used")
    base = a.base_url if a.no_docker else f"http://127.0.0.1:{a.port}"
    if a.no_docker and not a.base_url:
        ap.error("--base-url is required with --no-docker")
    a.out.mkdir(parents=True, exist_ok=True)

    print("== 1/6 checking the image URLs")
    rows = read_urls(a.urls)
    if not rows:
        sys.exit("urls.txt has no valid '<label> <https-url>' lines")
    valid: list[tuple[str, str]] = []
    url_check = []
    for label, url in rows:
        ok, info = check_image_url(url)
        url_check.append({"label": label, "url": url, "ok": ok, "info": info})
        print(f"   [{'OK ' if ok else 'BAD'}] {label:<16} {info}")
        if ok:
            valid.append((label, url))
    if not valid:
        sys.exit("none of the URLs is a reachable image; fix urls.txt and run again")

    env = {"python": platform.python_version(), "os": platform.platform(), "host_cpus": os.cpu_count(),
           "memory_cap": None if a.no_docker else a.memory, "image": a.image}
    cold_start_s, sampler, idle_mib = None, None, None

    if not a.no_docker:
        print("== 2/6 starting the container")
        v = sh(["docker", "version", "--format", "{{.Server.Version}}"])
        env["docker_server"] = v.stdout.strip() or "unknown"
        info = sh(["docker", "image", "inspect", a.image, "--format", "{{.Id}} {{.Size}}"])
        if info.returncode != 0:
            sys.exit(f"image '{a.image}' not found. Build it first (docker build ...).")
        iid, size = info.stdout.split()
        env["image_id"], env["image_size_mb"] = iid[:19], round(int(size) / 1024 ** 2, 1)
        sh(["docker", "rm", "-f", a.name])
        t0 = time.perf_counter()
        r = sh(["docker", "run", "-d", "--name", a.name, f"--memory={a.memory}", "-p", f"{a.port}:8000", a.image])
        if r.returncode != 0:
            sys.exit("docker run failed:\n" + r.stderr)
        print("   waiting for GET /health == 200 ...")
        deadline = time.perf_counter() + a.startup_timeout
        while True:
            st, _, _, _ = http("GET", base + "/health", timeout=3)
            if st == 200:
                cold_start_s = time.perf_counter() - t0
                break
            state = sh(["docker", "inspect", "-f", "{{.State.Status}}", a.name]).stdout.strip()
            if state in ("exited", "dead") or time.perf_counter() > deadline:
                print(sh(["docker", "logs", "--tail", "40", a.name]).stdout)
                sys.exit(f"container never became healthy (state={state})")
            time.sleep(0.25)
        print(f"   cold start: {cold_start_s:.1f} s")
        sampler = MemSampler(a.name)
        sampler.start()
        time.sleep(1.5)
        idle_mib = sampler.samples[-1] if sampler.samples else None
    else:
        print("== 2/6 --no-docker: using the running service at", base)

    print("== 3/6 finding the detect-url request format (/openapi.json)")
    st, spec, _, _ = http("GET", base + "/openapi.json", timeout=15)
    found = discover_endpoint(spec, a.endpoint_suffix) if st == 200 and spec else None
    if not found:
        sys.exit(f"could not find a POST endpoint ending with '{a.endpoint_suffix}' in /openapi.json.\n"
                 "Open http://127.0.0.1:8000/docs and send me a screenshot of that endpoint.")
    path, kind, field = found
    print(f"   POST {path}   ({kind} field '{field}')")

    print("== 4/6 first request (cold model)")
    results = []

    def one(label, url, phase):
        status, js, ms, snippet = send(base, path, kind, field, url, a.request_timeout)
        inf = js.get("inference_ms") if isinstance(js, dict) and isinstance(js.get("inference_ms"), (int, float)) else None
        dets = []
        if isinstance(js, dict) and isinstance(js.get("detections"), list):
            dets = [f"{d.get('class_name', d.get('label', '?'))} {d.get('confidence', '')}".strip()
                    for d in js["detections"][:4] if isinstance(d, dict)]
        n = js.get("summary", {}).get("detection_count") if isinstance(js, dict) and isinstance(js.get("summary"), dict) else \
            (len(js["detections"]) if isinstance(js, dict) and isinstance(js.get("detections"), list) else None)
        rec = {"phase": phase, "label": label, "url": url, "status": status, "total_ms": round(ms, 1),
               "inference_ms": inf, "detections": n, "top": dets, "error": None if status == 200 else snippet}
        results.append(rec)
        return rec

    first = one(*valid[0], "first")
    print(f"   {first['label']}: HTTP {first['status']} in {first['total_ms']:.0f} ms")

    print(f"== 5/6 warm requests ({a.rounds} rounds x {len(valid)} images)")
    for _ in range(a.rounds):
        for label, url in valid:
            one(label, url, "warm")
    if sampler:
        time.sleep(1.0)
        sampler.stop()

    oom = restarts = state = None
    if not a.no_docker:
        ins = sh(["docker", "inspect", "-f", "{{.State.OOMKilled}} {{.RestartCount}} {{.State.Status}}", a.name])
        parts = ins.stdout.split()
        if len(parts) >= 3:
            oom, restarts, state = parts[0] == "true", int(parts[1]), parts[2]
        (a.out / "container_logs_tail.txt").write_text(
            sh(["docker", "logs", "--tail", "60", a.name]).stdout + sh(["docker", "logs", "--tail", "0", a.name]).stderr,
            encoding="utf-8")

    print("== 6/6 computing the numbers")
    warm = [r for r in results if r["phase"] == "warm" and r["status"] == 200]
    failed = [r for r in results if r["status"] != 200]
    if not warm:
        sys.exit("no successful warm request; see the errors above / benchmark_results.json")
    tot = [r["total_ms"] for r in warm]
    inf = [r["inference_ms"] for r in warm if r["inference_ms"] is not None]
    stat = lambda v: {"n": len(v), "min": round(min(v), 1), "mean": round(sum(v) / len(v), 1),
                      "p50": round(percentile(v, 50), 1), "p95": round(percentile(v, 95), 1), "max": round(max(v), 1)}
    ceil500 = lambda x: int(math.ceil(x / 500.0) * 500)
    first_ok = first["status"] == 200
    read_timeout = max(5000, ceil500(max(3 * percentile(tot, 95), 1.5 * first["total_ms"] if first_ok else 0)))
    mem = None
    if sampler and sampler.samples:
        peak = max(sampler.samples)
        mem = {"idle_mib": round(idle_mib, 1) if idle_mib else None, "peak_mib": round(peak, 1),
               "limit_mib": sampler.limit_mib, "peak_percent_of_limit": round(peak / sampler.limit_mib * 100, 1),
               "headroom_mib": round(sampler.limit_mib - peak, 1), "samples": len(sampler.samples),
               "oom_killed": oom, "restart_count": restarts, "final_state": state}

    data = {"generated_utc": datetime.now(timezone.utc).isoformat(timespec="seconds"), "environment": env,
            "endpoint": {"path": path, "kind": kind, "field": field}, "url_check": url_check,
            "cold_start_s": round(cold_start_s, 1) if cold_start_s else None,
            "first_request_ms": first["total_ms"] if first_ok else None,
            "warm_total_ms": stat(tot), "warm_inference_ms": stat(inf) if inf else None,
            "memory": mem, "failed_requests": len(failed),
            "recommended_spring_boot_timeouts_ms": {"connectTimeout": 3000, "readTimeout": read_timeout},
            "requests": results}
    (a.out / "benchmark_results.json").write_text(json.dumps(data, indent=2), encoding="utf-8")

    L = []
    L.append("### Test environment")
    L.append(f"- Host: {env['os']}, {env['host_cpus']} CPUs, Python {env['python']}")
    if not a.no_docker:
        L.append(f"- Docker server {env.get('docker_server')}, image `{a.image}` ({env.get('image_size_mb')} MB), "
                 f"`docker run --memory={a.memory} -p {a.port}:8000`")
    L.append(f"- Endpoint: `POST {path}` ({kind} field `{field}`); {len(valid)} valid image URLs, "
             f"{a.rounds} warm rounds ({len(warm)} successful warm requests, {len(failed)} failed)")
    L.append("")
    L.append("### Cold start")
    L.append(f"- `docker run` -> `GET /health` = 200: **{cold_start_s:.1f} s**" if cold_start_s else "- not measured (--no-docker)")
    L.append("")
    L.append("### Latency (ms, client side = includes downloading the image from its URL)")
    L.append("| | n | min | mean | p50 | p95 | max |")
    L.append("|---|---|---|---|---|---|---|")
    L.append(f"| first request (cold model) | 1 | | {first['total_ms']:.0f} | | | |" if first_ok else "| first request | failed | | | | | |")
    s = data["warm_total_ms"]
    L.append(f"| warm, total | {s['n']} | {s['min']} | {s['mean']} | {s['p50']} | {s['p95']} | {s['max']} |")
    if data["warm_inference_ms"]:
        s = data["warm_inference_ms"]
        L.append(f"| warm, model only (`inference_ms`) | {s['n']} | {s['min']} | {s['mean']} | {s['p50']} | {s['p95']} | {s['max']} |")
    L.append("")
    L.append("Percentiles use the nearest-rank method.")
    L.append("")
    L.append("### Memory")
    if mem:
        L.append(f"- Idle after start: {mem['idle_mib']} MiB; **peak under load: {mem['peak_mib']} MiB of {mem['limit_mib']:.0f} MiB "
                 f"({mem['peak_percent_of_limit']}%)**, headroom {mem['headroom_mib']} MiB ({mem['samples']} `docker stats` samples)")
        L.append(f"- OOMKilled: **{mem['oom_killed']}**, restart count: {mem['restart_count']}, final state: {mem['final_state']}")
    else:
        L.append("- not measured (--no-docker)")
    L.append("")
    L.append("### Recommended Spring Boot HTTP timeouts")
    L.append(f"- `connectTimeout` = **3000 ms** (same Docker network / host)")
    L.append(f"- `readTimeout` = **{read_timeout} ms** = max(5000, 3 x warm p95 total, 1.5 x first request), rounded up to 500 ms")
    L.append("")
    L.append("### Per-image results")
    L.append("| phase | label | HTTP | total ms | model ms | detections | top detections |")
    L.append("|---|---|---|---|---|---|---|")
    for r in results:
        if r["phase"] == "first" or (r["phase"] == "warm" and r is next(x for x in results if x["phase"] == "warm" and x["label"] == r["label"])):
            L.append(f"| {r['phase']} | {r['label']} | {r['status']} | {r['total_ms']:.0f} | {r['inference_ms'] if r['inference_ms'] is not None else ''} | "
                     f"{r['detections'] if r['detections'] is not None else ''} | {'; '.join(r['top'])} |")
    if failed:
        L.append("")
        L.append("### Failed requests")
        for r in failed[:10]:
            L.append(f"- {r['label']}: HTTP {r['status']} {r['error']}")
    (a.out / "benchmark_results.md").write_text("\n".join(L) + "\n", encoding="utf-8")

    if a.cleanup and not a.no_docker:
        sh(["docker", "rm", "-f", a.name])
    print("\n".join(L))
    print(f"\nWritten: {a.out / 'benchmark_results.md'}  and  benchmark_results.json")
    if not a.no_docker and not a.cleanup:
        print(f"Container '{a.name}' is still running (take your screenshots now). Remove it with: docker rm -f {a.name}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
