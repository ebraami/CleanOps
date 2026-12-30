# DA-6A: street-litter v3 dataset report

Build status: **real**. Every number below is read from
`docs/analytics/dataset_v3_manifest.json`, written by
`scripts/analytics/build_dataset_v3.py` and re-derivable with
`scripts/analytics/verify_dataset_v3.py`. Nothing here is estimated; where a
figure is not measured, the report says so.

Manifest fingerprint `9947605a332e166d` (a digest over the
emitted files), the manifest's canonical digest `2ad532cfd5cd8a91`
(computed over the manifest content with its own `manifest_sha256` field
excluded), and the manifest file's SHA-256 `8c0e35485f0a1590` (what
`sha256sum docs/analytics/dataset_v3_manifest.json` returns; the two differ by
construction), generated `2026-12-25T15:55:16+0200`, seed 42, perceptual threshold
4 bits.

## 1. What the dataset is

Positives are photographs of litter **in street and outdoor context**, taken
from TACO's 1,500-image `trash in context` pool and filtered by a full visual
review pass (section 4). Negatives are real photographs of clean streets,
sidewalks and plazas with an empty YOLO label file. The label space is the
frozen five classes from `ai/cleanops_data_v3.yaml`: Plastic, Paper/Cardboard,
Glass, Metal, Organic/Trash. Images are never committed to git; section 9 gives
the download and rebuild steps.

## 2. Counts

| quantity | value |
| --- | ---: |
| source candidates considered | 1422 |
| excluded by the pinned DA-5B guard | 190 |
| images measured (hashed) | 1422 |
| verified street positives used | 1057 |
| candidates that had mappable boxes before the pinned guard | 1247 |
| clean-street negatives used | 69 |
| total images | 1126 |
| scene components (positives) | 1313 |
| dropped: no mappable boxes | 106 |
| dropped: missing or unreadable | 0 |
| train images | 940 (881 positive, 59 negative) |
| valid images | 186 (176 positive, 10 negative) |
| train boxes | 2494 |
| valid boxes | 548 |

Test is **not** built here. The evaluation set is the pinned DA-5B
`test_leakage_free_601` partition, which lives outside this tree and which this
build excludes by construction (section 6).

## 3. Per-class counts, train and valid

| class | train boxes | train images | valid boxes | valid images | total boxes | total images |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Plastic | 1397 | 699 | 305 | 139 | 1702 | 838 |
| Paper/Cardboard | 122 | 97 | 33 | 23 | 155 | 120 |
| Glass | 202 | 55 | 22 | 15 | 224 | 70 |
| Metal | 314 | 172 | 72 | 36 | 386 | 208 |
| Organic/Trash | 459 | 161 | 116 | 34 | 575 | 195 |

Valid share target 15%; measured
176 of 1057 positive images
(16.7%) across
175 of 1054
positive components. The measured share sits slightly above the 15% target
because the fill loop stops once the valid pool reaches about 1.15x the target
rather than at the target itself. Splitting is component-atomic, so a
photograph and every duplicate, crop or re-encode of it land in exactly one
split, and every class is seeded into both splits before the fill runs.

### 3.1 Class balance across the splits

| class | train images | valid images | valid share |
| --- | ---: | ---: | ---: |
| Plastic | 699 | 139 | 16.6% |
| Paper/Cardboard | 97 | 23 | 19.2% |
| Glass | 55 | 15 | 21.4% |
| Metal | 172 | 36 | 17.3% |
| Organic/Trash | 161 | 34 | 17.4% |

Global valid share 16.7%. The widest deviation is
Glass at 21.4%, 1.29x the global share, and every
class sits between 16.6% and 21.4%. This matters because a
class concentrated in valid leaves training with too few examples to learn it,
which is what an earlier version of this assignment did: it walked a rare-class
first ordering when filling valid and pushed Glass to 64% and Organic/Trash to
67% valid against an 18% global share. The fill now runs over a separately
shuffled order that ignores rare-class priority, and the verifier's
`class_balance_within_2x` check fails the run if any class exceeds twice the
global valid share or disappears from a split.

## 4. How the positive pool was verified

TACO carries no scene label, and its photographs include tabletop and studio
shots that are exactly the non-street context v2 got wrong. The pool was
therefore reviewed photo by photo: 1,500 photographs rendered as 32 numbered
contact sheets (48 tiles per sheet, 240x180 per tile) and each tile judged for
street or outdoor ground context. Verdicts are recorded per photo with the
sheet and slot that produced them (`review_verdicts.json` in the build
workspace), and only photos judged street/outdoor are in the source allowlist.

| verdict | photos | share |
| --- | ---: | ---: |
| street / outdoor context | 1353 | 90.2% |
| rejected: indoor, tabletop or studio | 147 | 9.8% |
| total reviewed | 1500 | 100% |

A photo that passes the scene review still needs at least one box that maps
into the frozen five classes; 106 candidates
were dropped for having none after mapping.

## 5. Clean-street negatives

69 verified clean-street photographs, each an empty label file in its split
(59 in train, 10 in valid). Every negative carries its own
provenance row: source page, direct URL, licence and licence URL, author, pixel
dimensions and the SHA-256 that was matched against the source file. The
provenance is copied into the manifest beside each emitted file, so attribution
travels with the image and the per-file licence is never lost.

Measured negative ratio: **6.13%** = 69 negatives / 1126 total
images.

### 5.1 Deviation from the card's ratio, stated explicitly

The card asks for **60-100 clean-street negatives at roughly
12%-15% of the dataset**. Those two numbers are only
compatible with a positive pool of about 400-833
images. The verified street positive pool is 1057, because TACO turned out to
be about 90% street/outdoor at photo level rather than tabletop-heavy.

Hitting 12%-15% with 1057 positives would need
127-159 negatives, 1.3 to
1.6 times the card's own ceiling. The decision taken was to hold the card's absolute
negative count (60-100, aimed at the top of the range) and keep
every verified positive, rather than discard several hundred verified street
photographs to satisfy a percentage that was derived from a positive pool that
does not exist.

The measured ratio is therefore **6.13%**, not 12%-
15%. This is a deliberate, documented deviation: the absolute
negative count is the card's written number and the real clean-street learning
signal, and the ratio was an assumption about the positive pool.

The absolute count is met: 69 verified negatives sit inside the card's 60-100 range. The ratio is therefore the only deviation from the card, and the arithmetic above is where that deviation is set out.

## 6. Overlap and leakage checks

The pinned DA-5B evaluation partition is the leakage reference:
`docs/analytics/dataset_v2_manifest.json`
(recorded digest `439d947c22ba93cd`, which equals that
file's own SHA-256 `439d947c22ba93cd`; 601 images). The guard is fail-closed: if the pinned hashes or the perceptual
evidence are unavailable, the build stops rather than shipping an unproven
split.

| check | result |
| --- | --- |
| checks applied | sha256, source_id, phash |
| images excluded by the pinned guard | 190 |
| components excluded | 190 |
| cross-split SHA-256 duplicates | 0 |
| cross-split perceptual (pHash) near-duplicates | 0 (components are atomic; a pHash match joins two images into one component, so a cross-split near-duplicate cannot exist) |
| scene-group overlap between splits | 0 by construction: component ids are assigned to exactly one split |

Exclusion reason counts: {"source_id": 190}.

The isolation is proven twice. First by the build's guard, which compared
1126 candidate hashes against
569 pinned source-photograph pHashes and excluded
190 images. Second by an independent re-check with
`verify_dataset_v3.py`, which re-read the emitted tree, re-hashed every file,
resolved the pinned manifest's source stems to their photographs and compared
them: 640694 hash comparisons, 0 hits, `pinned_test_isolated`
true. Reproduce it with:

```bash
python scripts/analytics/verify_dataset_v3.py \
    --dataset-root ai/TACO_street_v3 \
    --manifest ai/TACO_street_v3/dataset_v3_manifest.json \
    --pinned-test-manifest docs/analytics/dataset_v2_manifest.json \
    --pinned-source-root data/TACO_street_raw
```

569 pinned source photographs resolve to files and 11
distinct stems do not, so the manifest's 601 records cover
580 distinct source photographs. The
11 unresolved stems are covered by the SHA-256 and source-id
checks and by the build's own guard; the report does not claim a perceptual
comparison for them.

The perceptual check is a real two-set comparison: every candidate hash is
compared against every pinned hash at the threshold
(4 bits), not a set compared with itself. The pinned
id check matches on TACO's numeric stem and is deliberately conservative: a
stem match excludes the whole component, because TACO reuses file names across
batch directories and a false exclusion costs one image while a false merge
would invalidate the leakage proof.

## 7. Empty labels for negatives

59 + 10 = 69 negatives are emitted with a zero-byte
`.txt` label. The verifier re-reads every label file in the tree and fails if a
negative carries any box, or if a positive's label count does not match the
manifest.

## 8. Class balance: what is strong, thin or documented as limited

- **Plastic, Metal** carry the largest box counts and are spread across both
  splits.
- **Glass** is recovered: 224
  boxes over
  70
  images, from broken glass plus the newly documented glass bottle, cup and jar
  rows.
- **Paper/Cardboard** is thin:
  155
  boxes over
  120
  images. TACO's current category names carry paper only through "Normal
  paper", "Magazine paper", "Wrapping paper", "Paper bag", "Paper straw",
  "Corrugated carton" and "Tissues"; coated paper objects (paper cups, pizza
  boxes, drink cartons, meal cartons) are composite and were deliberately
  dropped rather than labelled as paper.
- **Organic/Trash** is carried by Cigarette (the audited v1/v2 convention) and
  Food waste, which makes it effectively a **cigarette-butt class**. "Unlabeled
  litter" and "Other litter" name no material and are dropped for v3 rather
  than counted here: a category that does not state a material is not evidence
  of a material class, and an Organic/Trash bin filled with unknowns would look
  healthy while teaching the model nothing. Consequence for training:
  per-class precision on non-cigarette organic waste will be weak until
  material-labelled organic data exists.

## 9. Rebuilding this dataset (for Katrin)

Images are not in git: TACO photographs carry their own Flickr licences and each
negative carries its own Commons licence, so both are fetched and attributed at
build time. Everything else needed to reproduce this dataset from public
sources **is** committed, under `docs/analytics/da6a_v3/`:

| file | what it is |
| --- | --- |
| `street_allowlist.json` | the 1,353 TACO photos that passed the street review, as batch-qualified ids |
| `street_review_verdicts.csv` | all 1,500 reviewed photos with verdict, reason, scene group and the sheet/tile each was judged on |
| `negatives_verified_manifest.csv` | the verified clean-street negatives with licence, author, source page, dimensions and SHA-256 |
| `sources.json` | the build's source spec, including the TACO class map into the frozen five classes |
| `README.md` | the same commands as below, with the expected counts |

The build is deterministic given the same inputs: fixed seed, sorted ingestion,
content-addressed grouping. The manifest records every emitted file's SHA-256,
pHash and dHash, so a rebuild can be compared file by file.

```bash
python scripts/analytics/fetch_v3_sources.py \
    --taco --taco-root data/TACO_street_raw --annotations TACO/data/annotations.json \
    --negatives --negatives-root data/clean_street_negatives

cp docs/analytics/da6a_v3/street_allowlist.json data/TACO_street_raw/allowlist.json

python scripts/analytics/build_dataset_v3.py \
    --sources docs/analytics/da6a_v3/sources.json \
    --output-dir ai/TACO_street_v3 \
    --pinned-test-manifest docs/analytics/dataset_v2_manifest.json \
    --pinned-source-root data/TACO_street_raw \
    --hash-cache /tmp/v3_hashcache.json \
    --status real

python scripts/analytics/verify_dataset_v3.py \
    --dataset-root ai/TACO_street_v3 \
    --manifest ai/TACO_street_v3/dataset_v3_manifest.json \
    --pinned-test-manifest docs/analytics/dataset_v2_manifest.json \
    --pinned-source-root data/TACO_street_raw
```

### Download route, measured

TACO's images are not one host. Of the 1353 allowlisted photos, 898
are Flickr photographs served from `img.tacodataset.org` and 455 are
OpenLitterMap uploads served from `olm-s3.s3.eu-west-1.amazonaws.com`; the
annotation's own `flickr_url` field is the only correct URL for both. Building a
URL from the numeric Flickr id alone returns 404 for every OpenLitterMap image:
a 20-image sample drawn across the batches resolved 13 of 20 that way, and 20 of
20 once the annotation's recorded URL was used. The fetch script therefore uses
the recorded URL, keeps TACO's own batch directory and file suffix, prints every
file it could not fetch with its host and error, and exits non-zero when any
failed. The build then refuses a pool where an allowlisted image is missing from
disk, so a partial download stops the run instead of producing a smaller dataset
with a clean-looking manifest.

If a URL has died since the annotation was written, fetch that image through
TACO's documented route and let the allowlist map onto it by id: the allowlist
keys are batch-qualified photo ids, not paths, so any copy of the same photo at
the same id satisfies the build.

A correct run against the committed manifests reports 1057 positives, 69
negatives, 940 train and 186 valid images, 2494
train and 548 valid boxes, a 6.13% negative ratio, and a manifest
fingerprint starting `9947605a`. Any other count means a different input.

Then point `ai/cleanops_data_v3.yaml` at the built tree: `path: ./TACO_street_v3`
resolves from the YAML's own directory.

The verifier re-derives the counts, the class balance, the component table and
the overlap results from the emitted files, refuses a manifest stamped
`synthetic_selftest`, and exits non-zero on any mismatch. `--pinned-source-root`
lets it re-prove the perceptual isolation against the pinned manifest's source
photographs; without it, the pinned perceptual check reports as not-run with the
exact command to complete it rather than passing silently.

## 10. What is measured, and what is not

Measured: every count in sections 2, 3, 5 and 6, from the emitted tree and the
manifest; the street review in section 4, from the recorded per-photo verdicts;
the mapping counts in Appendix A, from the annotation file.

Not measured, and not claimed:

- The negative **ratio** is below the card window at 6.13%; the absolute count (69) is inside 60-100. Section 5.1 explains why the two cannot both hold.
-A model was trained and evaluated on this dataset after this report was written (2026-12-26). See docs/ai/ai4c_yolov8_v3_street_report.md and ai/models/v3_street_comparison.json: Gate 1 NO-GO, mAP50 0.0855 on the pinned 601-image test split, production remains v1.


- 11 distinct pinned source stems do not resolve to a photograph, so their
  perceptual comparison is not covered; they are covered by SHA-256 and source
  id. Every other pinned source photograph was compared by pHash twice (build
  and verifier).
- Per-image licences were not established one by one. Section 11 covers the
  measured position and what it means for redistribution.
- pLitterStreet was not used: its Zenodo file endpoint returned HTTP 403 and the
  route was not retried. UAVVaste was not used: its single "rubbish" category
  would add unlabelled-material boxes. TrashNet was not used: its tabletop
  crops would reintroduce the v2 bias this task exists to fix. No other street
  dataset claim in the card is verified by this report.

## 11. Licensing and redistribution

**The measured position.** TACO's annotations are CC BY 4.0, but the photographs
are not one licence family, and the annotation records nothing for many of them.
Over the 1353 allowlisted photos the annotation's `license` field reads
298 CC, 455 "ODBL (c) OpenLitterMap & Contributors", and
600 with no licence recorded. Over the 1057 positives actually
emitted the same field reads 230 CC, 348 ODbL and
479 with none recorded.

"No licence recorded in the annotation" is **not** "no licence". It means this
task did not establish the terms for those images; they are unresolved, not
permissive. They need a per-image check that this task did not do.

**What the repository ships.** Scripts, ids and manifests: the allowlist, the
review verdicts, the negatives manifest with its per-image licence and author
columns, the build spec and the scripts. No images. Every image is fetched from
its source at build time and never committed, which keeps the change free of
image redistribution and keeps the per-image terms with the image.

**What the built dataset inherits.** Per-image terms, inherited from the source
photographs. Two consequences worth stating plainly:

- ODbL is a share-alike *database* licence. A built dataset that contains
  348 ODbL images may carry obligations that a plain CC dataset would
  not, and those obligations attach to how the dataset is shared, not only to how
  an image is credited.
- The 479 unrecorded images are unresolved. Nothing in this build
  grants rights to redistribute them.

The clean-street negatives are a separate and simpler case: all 69 are CC0,
public domain, CC BY or CC BY-SA, and each carries its author and source page in
`docs/analytics/da6a_v3/negatives_verified_manifest.csv` and in the manifest's
per-file provenance.

**Recommendation for anyone using this dataset.** Treat the built dataset as
internal training data. Do not redistribute it, do not publish it as a download,
and get a licence review before any external share. The negatives can be shared
under their own per-file terms with attribution; the positives cannot be cleared
as a group.

**The conservative alternative, with its cost.** Restricting the build to the
photographs whose annotation records CC would leave 230 positives, about
a fifth of the pool, and would gut the street-context coverage this task exists
to provide. That is why it is not the default. The build does not filter by
licence silently; if a CC-only variant is wanted, it is a deliberate filter
decision that would drop 827 of the 1057 positives, and it should be
recorded in the manifest as such.

## Appendix A: mapping table

Every TACO category the build considers, its CleanOps class, its box and image
count over the 1,353 verified street photos, whether the row is inherited from
the audited v1/v2 mapping or added for v3, and the material rule. Dropped rows
are listed with the reason.

| TACO category | CleanOps class | boxes | images | row source | material rule |
| --- | --- | ---: | ---: | --- | --- |
| Broken glass | Glass | 138 | 15 | audited v1/v2 row | Task-3 keyword rule |
| Glass bottle | Glass | 100 | 71 | new v3 row | The category name states the container is a glass bottle, so the material is glass; nothing about the object is ambiguous. |
| Glass cup | Glass | 3 | 1 | new v3 row | The category name states the cup is glass; the material is named in the category itself. |
| Glass jar | Glass | 3 | 2 | new v3 row | The category name states the jar is glass; the material is named in the category itself. |
| Aluminium foil | Metal | 42 | 34 | audited v1/v2 row | Task-3 keyword rule |
| Can | Metal | 0 | 0 | audited v1/v2 row | Task-3 keyword rule |
| Drink can | Metal | 206 | 142 | new v3 row | A drinks can is a metal beverage container (aluminium or steel); the object is one metal material in ordinary use. |
| Food Can | Metal | 11 | 9 | new v3 row | A food can is a metal container (steel or aluminium); the object is one metal material in ordinary use. |
| Metal bottle cap | Metal | 73 | 49 | new v3 row | The category name states a metal bottle cap; the material is named in the category itself. |
| Metal lid | Metal | 6 | 3 | new v3 row | The category name states a metal lid; the material is named in the category itself. |
| Pop tab | Metal | 77 | 60 | audited v1/v2 row | Task-3 keyword rule |
| Scrap metal | Metal | 20 | 12 | new v3 row | The category name states metal; the material is named in the category itself. |
| Other litter | (dropped) | 0 | 0 | dropped for v3 | Dropped: the category names no material, so it cannot evidence a material class. |
| Unlabeled litter | (dropped) | 507 | 261 | dropped for v3 | Dropped: the category names no material, so it cannot evidence a material class. |
| Cigarette | Organic/Trash | 640 | 219 | audited v1/v2 row | Task-3 keyword rule |
| Food waste | Organic/Trash | 6 | 5 | new v3 row | The category name states organic food waste, which is exactly what Organic/Trash means for CleanOps; it is not a residual bucket for undecidable objects. |
| Carton | Paper/Cardboard | 0 | 0 | audited v1/v2 row | Task-3 keyword rule |
| Corrugated carton | Paper/Cardboard | 39 | 27 | new v3 row | Corrugated carton board is cardboard, a paper-fibre material; the category states the board type. |
| Magazine paper | Paper/Cardboard | 4 | 3 | new v3 row | The category name states paper; magazine stock is paper. |
| Normal paper | Paper/Cardboard | 73 | 61 | new v3 row | The category name states paper; paper is a single paper-fibre material. |
| Paper | Paper/Cardboard | 0 | 0 | audited v1/v2 row | Task-3 keyword rule |
| Paper bag | Paper/Cardboard | 21 | 19 | new v3 row | The category name states a paper bag; the material is named in the category itself. |
| Paper straw | Paper/Cardboard | 2 | 2 | new v3 row | The category name states a paper straw; the material is named in the category itself. |
| Tissues | Paper/Cardboard | 33 | 28 | new v3 row | A tissue is a paper-fibre sheet product; the object is one paper material. |
| Wrapping paper | Paper/Cardboard | 12 | 11 | new v3 row | The category name states paper; wrapping paper is paper. |
| Bottle | Plastic | 0 | 0 | audited v1/v2 row | majority-material override (merged class) |
| Bottle cap | Plastic | 0 | 0 | audited v1/v2 row | majority-material override (merged class) |
| Clear plastic bottle | Plastic | 260 | 206 | new v3 row | The category name states a clear plastic bottle; the material is named in the category itself. |
| Cup | Plastic | 0 | 0 | audited v1/v2 row | majority-material override (merged class) |
| Disposable plastic cup | Plastic | 98 | 85 | new v3 row | The category name states a disposable plastic cup; the material is named in the category itself. |
| Foam cup | Plastic | 13 | 11 | new v3 row | A foam cup is moulded polystyrene foam, a plastic; the audited mapping already sends 'Styrofoam piece' to Plastic on the same basis. |
| Foam food container | Plastic | 12 | 10 | new v3 row | A foam food container is moulded polystyrene foam, a plastic; same basis as 'Foam cup' and the audited 'Styrofoam piece' row. |
| Garbage bag | Plastic | 25 | 14 | new v3 row | A garbage bag is a polyethylene film bag; the object is one plastic material in ordinary use. |
| Lid | Plastic | 0 | 0 | audited v1/v2 row | majority-material override (merged class) |
| Other plastic | Plastic | 269 | 167 | audited v1/v2 row | Task-3 keyword rule |
| Other plastic bottle | Plastic | 31 | 30 | new v3 row | The category name states a plastic bottle; the material is named in the category itself. |
| Other plastic container | Plastic | 4 | 4 | new v3 row | The category name states a plastic container; the material is named in the category itself. |
| Other plastic cup | Plastic | 2 | 2 | new v3 row | The category name states a plastic cup; the material is named in the category itself. |
| Other plastic wrapper | Plastic | 248 | 173 | new v3 row | The category name states a plastic wrapper; the material is named in the category itself. |
| Plastic bag - wrapper | Plastic | 0 | 0 | audited v1/v2 row | Task-3 keyword rule |
| Plastic bottle cap | Plastic | 186 | 167 | new v3 row | The category name states a plastic bottle cap; the material is named in the category itself. |
| Plastic film | Plastic | 424 | 288 | new v3 row | The category name states plastic film; film is a single plastic material. |
| Plastic glooves | Plastic | 4 | 4 | new v3 row | The category name states plastic gloves (TACO spells it 'glooves'); the material is named in the category itself. |
| Plastic lid | Plastic | 67 | 60 | new v3 row | The category name states a plastic lid; the material is named in the category itself. |
| Plastic straw | Plastic | 153 | 106 | new v3 row | The category name states a plastic straw; the material is named in the category itself. |
| Plastic utensils | Plastic | 34 | 26 | new v3 row | The category name states plastic utensils; the material is named in the category itself. |
| Polypropylene bag | Plastic | 2 | 2 | new v3 row | Polypropylene is a plastic, and the category names it as the bag's material. |
| Single-use carrier bag | Plastic | 55 | 43 | new v3 row | A single-use carrier bag is a polyethylene film bag; the object is one plastic material in ordinary use. |
| Straw | Plastic | 0 | 0 | audited v1/v2 row | majority-material override (merged class) |
| Styrofoam piece | Plastic | 104 | 71 | audited v1/v2 row | Task-3 keyword rule |

Categories present in the annotations that are not in the build's class map at
all (composite, multi-material or material-unknown objects), with their box
counts over the verified street photos:

| TACO category | boxes |
| --- | ---: |
| Unlabeled litter | 507 |
| Other carton | 75 |
| Paper cup | 59 |
| Drink carton | 37 |
| Crisp packet | 32 |
| Disposable food container | 29 |
| Rope & strings | 29 |
| Meal carton | 23 |
| Spread tub | 6 |
| Egg carton | 5 |
| Six pack rings | 5 |
| Aluminium blister pack | 5 |
| Aerosol | 4 |
| Squeezable tube | 4 |
| Shoe | 4 |
| Pizza box | 3 |
| Tupperware | 3 |
| Carded blister pack | 1 |
| Battery | 1 |

## Appendix B: frozen label space

`ai/cleanops_data_v3.yaml`: `nc: 5`, names `0 Plastic, 1 Paper/Cardboard,
2 Glass, 3 Metal, 4 Organic/Trash`. The class list is unchanged from
`ai/cleanops_data_v2.yaml`; v3 adds no class and no catch-all.
