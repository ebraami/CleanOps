#!/usr/bin/env python3
"""Fetch the source images for the CleanOps v3 street-litter dataset (DA-6A).

This is the download step that turns the committed manifests into a buildable
tree. Nothing here is committed as images: TACO photographs carry their own
Flickr licences and the clean-street negatives carry per-file Commons licences,
so both stay out of git and are fetched, verified and attributed at build time.

Two sources:

* **TACO** (``--taco``): the 1,500-image ``trash in context`` pool. The
  annotation file in the repo (``TACO/data/annotations.json``) gives each
  photo's Flickr id; images are served from
  ``https://img.tacodataset.org/img/<flickr_id>.jpg``. Files land in
  ``<root>/batch_N/<photo id>.jpg``, because TACO reuses photo file names across
  batches and the batch directory is part of the build's source key.

* **Clean-street negatives** (``--negatives``): the verified rows of the
  committed manifest CSV. Every downloaded file's SHA-256 is checked against the
  CSV before it is kept, and a ``provenance.json`` is written next to the images
  so licence, author and source page travel into the build manifest.

Usage:
  python scripts/analytics/fetch_v3_sources.py \\
      --taco --taco-root data/TACO_street_raw \\
      --annotations TACO/data/annotations.json \\
      --negatives \\
      --negatives-manifest docs/analytics/da6a_v3/negatives_verified_manifest.csv \\
      --negatives-root data/clean_street_negatives

Exit codes: 0 success, 1 a file failed verification or a download failed.
"""
from __future__ import annotations

import argparse
import csv
import hashlib
import html
import json
import pathlib
import re
import sys
import time
import urllib.error
import urllib.request

TACO_IMG = "https://img.tacodataset.org/img/{flickr_id}.jpg"
HEADERS = {"User-Agent": "cleanops-da6a-dataset/1.0 (research dataset build)"}
BATCH_SIZE = 100


def sha256_of(path: pathlib.Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(1 << 20), b""):
            digest.update(chunk)
    return digest.hexdigest()


def clean_author(value: str) -> str:
    """Commons returns author fields as HTML anchors; attribution needs text.

    The consolidated manifest carries the API's raw value, e.g.
    '<a href="//commons.wikimedia.org/wiki/User:P.Fisxo">P.Fisxo</a>'. Writing
    that into the build manifest would put markup where a person's name belongs.
    """
    text = re.sub(r"<[^>]+>", "", str(value or ""))
    return html.unescape(text).strip()


def download(url: str, target: pathlib.Path, pause: float = 0.4, retries: int = 3) -> None:
    """Download one file, politely.

    Wikimedia answers a fast burst with HTTP 429. Every request therefore waits
    ``pause`` seconds first, and a 429 is retried with a growing backoff rather
    than failing the file; a run that still fails reports the file by name.
    """
    target.parent.mkdir(parents=True, exist_ok=True)
    if target.is_file() and target.stat().st_size > 0:
        return
    request = urllib.request.Request(url, headers=HEADERS)
    for attempt in range(retries):
        time.sleep(pause if attempt == 0 else pause + 5 * attempt)
        try:
            with urllib.request.urlopen(request, timeout=120) as response:
                target.write_bytes(response.read())
            return
        except urllib.error.HTTPError as error:
            if error.code != 429 or attempt == retries - 1:
                raise
            print(f"429 on {url.rsplit('/', 1)[-1]}, backing off", file=sys.stderr)


def taco_url(image: dict) -> str:
    """The annotation's own image URL.

    TACO's pool is not one host. 898 of the 1,353 reviewed street photos are
    Flickr photographs served from img.tacodataset.org, and 455 are
    OpenLitterMap uploads served from olm-s3 (a different licence). Building a
    URL from the numeric Flickr id alone 404s every OpenLitterMap image, so the
    annotation's recorded URL is the only correct source.
    """
    for field in ("flickr_url", "flickr_640_url", "coco_url"):
        value = str(image.get(field) or "").strip()
        if value:
            return value
    flickr_id = str(image.get("flickr_url", "")).rsplit("/", 1)[-1].removesuffix(".jpg")
    return TACO_IMG.format(flickr_id=flickr_id) if flickr_id else ""


def fetch_taco(annotations: pathlib.Path, root: pathlib.Path, batch_size: int = BATCH_SIZE) -> int:
    document = json.loads(annotations.read_text(encoding="utf-8"))
    images = document["images"]
    failures: list[tuple[str, str]] = []
    hosts: dict[str, int] = {}
    for index, image in enumerate(images):
        file_name = str(image["file_name"])
        stem = pathlib.Path(file_name).stem
        # Keep TACO's own batch directory: photo file names repeat across batches.
        batch = pathlib.Path(file_name).parent.name
        if not batch or batch == ".":
            batch = f"batch_{index // batch_size + 1}"
        # Keep the annotation's own suffix: TACO mixes .jpg and .JPG, and the
        # build resolves the exact file name it reads from the annotations.
        suffix = pathlib.Path(file_name).suffix or ".jpg"
        target = root / batch / f"{stem}{suffix}"
        url = taco_url(image)
        if not url:
            failures.append((file_name, "no image URL in the annotation"))
            continue
        host = url.split("/")[2] if "://" in url else "unknown"
        try:
            download(url, target)
            hosts[host] = hosts.get(host, 0) + 1
        except Exception as error:  # noqa: BLE001
            failures.append((file_name, f"{host}: {error}"))
    for name, reason in failures:
        print(f"FAILED {name}: {reason}", file=sys.stderr)
    print(f"TACO: {len(images) - len(failures)} of {len(images)} images present under {root}")
    for host, count in sorted(hosts.items()):
        print(f"  {host}: {count} fetched or already present")
    if failures:
        print(f"TACO: {len(failures)} images could not be fetched; the build will refuse a partial pool",
              file=sys.stderr)
    return len(failures)


def fetch_negatives(manifest: pathlib.Path, root: pathlib.Path) -> int:
    rows = list(csv.DictReader(manifest.open(newline="")))
    provenance: dict[str, dict] = {}
    failed = 0
    for row in rows:
        name = str(row["file"])
        target = root / name
        try:
            download(str(row["direct_url_1280"]), target)
        except Exception as error:  # noqa: BLE001
            print(f"failed {name}: {error}", file=sys.stderr)
            failed += 1
            continue
        actual = sha256_of(target)
        expected = str(row.get("sha256", "")).strip().lower()
        if expected and actual != expected:
            # A partial or corrupt download must not stay in the cache: the next
            # run would skip it as "already present" and keep the bad bytes.
            try:
                target.unlink()
            except OSError:
                pass
            print(f"hash mismatch {name}: manifest {expected[:12]} != file {actual[:12]}; removed", file=sys.stderr)
            failed += 1
            continue
        provenance[pathlib.Path(name).stem] = {
            "file": name,
            "sha256": actual,
            "scene_group": row.get("scene_group", ""),
            "reason_or_scene": row.get("reason_or_scene", ""),
            "commons_title": row.get("commons_title", ""),
            "source_page": row.get("source_page", ""),
            "direct_url_1280": row.get("direct_url_1280", ""),
            "original_url": row.get("original_url", ""),
            "license": row.get("license", ""),
            "license_url": row.get("license_url", ""),
            "author": clean_author(row.get("author", "")),
            "author_raw": row.get("author", ""),
            "width": row.get("width", ""),
            "height": row.get("height", ""),
        }
    (root / "provenance.json").write_text(json.dumps(provenance, indent=1) + "\n")
    # The build reads this to refuse a partial set: a fetch that verified 66 of
    # 69 rows must not become a 66-negative dataset that looks complete.
    verified_files = {str(row["file"]) for row in rows
                      if pathlib.Path(str(row["file"])).stem in provenance}
    report = {
        "manifest": str(manifest),
        "expected": len(rows),
        "verified": len(provenance),
        "failed": sorted({str(row["file"]) for row in rows} - verified_files),
    }
    (root / "fetch_report.json").write_text(json.dumps(report, indent=1) + "\n")
    print(f"negatives: {len(provenance)} of {len(rows)} verified and written with provenance under {root}")
    return failed


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--taco", action="store_true", help="Fetch the TACO street pool")
    parser.add_argument("--taco-root", type=pathlib.Path, default=pathlib.Path("data/TACO_street_raw"))
    parser.add_argument("--annotations", type=pathlib.Path, default=pathlib.Path("TACO/data/annotations.json"))
    parser.add_argument("--negatives", action="store_true", help="Fetch the verified clean-street negatives")
    parser.add_argument("--negatives-manifest", type=pathlib.Path,
                        default=pathlib.Path("docs/analytics/da6a_v3/negatives_verified_manifest.csv"))
    parser.add_argument("--negatives-root", type=pathlib.Path, default=pathlib.Path("data/clean_street_negatives"))
    args = parser.parse_args(argv)

    failed = 0
    if args.taco:
        failed += fetch_taco(args.annotations, args.taco_root)
    if args.negatives:
        failed += fetch_negatives(args.negatives_manifest, args.negatives_root)
    if not args.taco and not args.negatives:
        parser.error("nothing to do: pass --taco and/or --negatives")
    return 1 if failed else 0


if __name__ == "__main__":
    raise SystemExit(main())
