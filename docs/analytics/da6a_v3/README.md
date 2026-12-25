# DA-6A v3 dataset inputs

Everything needed to rebuild the v3 street-litter dataset from public sources.
No images are committed. These files are the review decisions and the verified
negative list; the fetch script turns them into a buildable tree.

## Files

| file | what it is |
| --- | --- |
| `street_allowlist.json` | the 1,353 TACO photos that passed the street/outdoor review, as batch-qualified ids (`batch_N/<photo id>`), each tagged `street/outdoor` |
| `street_review_verdicts.csv` | every one of the 1,500 reviewed photos with verdict, scene group, rejection reason, and the contact sheet and tile it was judged on, so the 147 rejections are auditable |
| `negatives_verified_manifest.csv` | the verified clean-street negatives with the columns the review produced: verdict, scene group, Commons title, source page, direct and original URL, licence, licence URL, author, dimensions and SHA-256 |
| `sources.json` | the build's source specification: both sources, the TACO class map into the frozen five classes, licences and scene notes |

TACO reuses photo file names across batch directories, so `batch_1/000006.jpg`
and `batch_5/000006.jpg` are different photographs. The batch is part of the
source key for exactly that reason; do not strip it.

## Download route

TACO's pool is not one host. Of the 1,353 allowlisted photos, 898 are Flickr
photographs served from `img.tacodataset.org` and 455 are OpenLitterMap uploads
served from `olm-s3.s3.eu-west-1.amazonaws.com`. The annotation's own
`flickr_url` field is the correct URL for both; building a URL from the numeric
Flickr id alone returns 404 for every OpenLitterMap image. Measured on a
20-image sample across the batches: 13 of 20 resolved with constructed URLs, 20
of 20 with the recorded URLs.

`fetch_v3_sources.py` prints every file it cannot fetch with its host and error,
exits non-zero if any failed, and preserves TACO's batch directory and file
suffix. The build refuses a pool where an allowlisted image is missing, so a
partial download fails loudly instead of producing a smaller dataset.

## Licensing: read before sharing anything

The photographs are not one licence family. Over the 1,353 allowlisted photos the
annotation's `license` field reads 298 CC, 455 "ODBL (c) OpenLitterMap &
Contributors", and 600 with **no licence recorded**. Over the 1,057 positives the
build actually emits it reads 230 CC, 348 ODbL and 479 with none recorded.

"No licence recorded in the annotation" is not "no licence". It means the terms
were not established, so those images are unresolved rather than permissive.

This repository ships no images. It ships ids, the allowlist, the review
verdicts and the negatives manifest; the images are fetched from their sources at
build time. That keeps the change free of image redistribution.

What the built dataset inherits:

- ODbL is a share-alike database licence, so a built dataset containing 348 ODbL
  images may carry obligations a plain CC dataset would not, and those attach to
  how the dataset is shared, not only to how an image is credited.
- The 479 unrecorded images are unresolved; nothing here grants rights to
  redistribute them.
- The 69 clean-street negatives are simpler: all CC0, public domain, CC BY or
  CC BY-SA, each with author and source page in
  `negatives_verified_manifest.csv`.

**Recommendation: treat the built dataset as internal training data. Do not
redistribute it, do not publish it as a download, and get a licence review before
any external share.**

A CC-only build is possible but costly: it would leave 230 positives, about a
fifth of the pool, and lose the street-context coverage the dataset exists for.
That is a deliberate decision to take with the project owner, not something the
build should do silently.

## Rebuild

```bash
# 1. fetch the images (TACO pool + verified negatives, SHA-256 checked)
python scripts/analytics/fetch_v3_sources.py \
    --taco --taco-root data/TACO_street_raw --annotations TACO/data/annotations.json \
    --negatives --negatives-root data/clean_street_negatives

# 2. give the build its allowlist next to the TACO root
cp docs/analytics/da6a_v3/street_allowlist.json data/TACO_street_raw/allowlist.json

# 3. build
python scripts/analytics/build_dataset_v3.py \
    --sources docs/analytics/da6a_v3/sources.json \
    --output-dir ai/TACO_street_v3 \
    --pinned-test-manifest docs/analytics/dataset_v2_manifest.json \
    --pinned-source-root data/TACO_street_raw \
    --hash-cache /tmp/v3_hashcache.json \
    --status real

# 4. verify (re-reads the tree, re-hashes every file, re-proves the pinned isolation)
python scripts/analytics/verify_dataset_v3.py \
    --dataset-root ai/TACO_street_v3 \
    --manifest ai/TACO_street_v3/dataset_v3_manifest.json \
    --pinned-test-manifest docs/analytics/dataset_v2_manifest.json \
    --pinned-source-root data/TACO_street_raw
```

## Expected result

A correct run of the manifests as committed here reports:

| quantity | value |
| --- | ---: |
| source candidates | 1,422 (1,353 TACO photos + 69 negatives) |
| positives with mappable boxes | 1,247 |
| excluded by the pinned DA-5B guard | 190 |
| positives used | 1,057 |
| clean-street negatives | 69 (59 train, 10 valid) |
| total images | 1,126 (940 train, 186 valid) |
| boxes | 3,042 (2,494 train, 548 valid) |
| negative ratio | 6.13% |
| manifest fingerprint | starts `9947605a` |

A different count means a different input: check that the allowlist was copied
in, that the negatives manifest is the verified-only version, and that the TACO
annotations file is the repo's `TACO/data/annotations.json`.

## What is still short

The negative count is 69, which clears the card's 60-100 requirement, at a
measured ratio of 6.13% rather than the card's 12-15%: with 1,057 verified street
positives, reaching 12-15% would need 127-159 negatives, above the card's own
ceiling. The report states that deviation and its arithmetic.

The negative author column in the source CSV is the Commons API's HTML anchor
markup; `fetch_v3_sources.py` strips it to plain text for the provenance it
writes, and keeps the raw value under `author_raw`.
