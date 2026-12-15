#!/usr/bin/env python3
"""Build the TACO_clean dataset for the Data Analysis hand-off.

Pipeline (the same one used to train the model):
    raw TACO (Kaggle YOLO export, 18 classes)
      -> clean_taco.py (default options: seed 42, 80/10/10, leakage-free split, still 18 classes)
      -> class mapping 18 -> 5 CleanOps classes (the Task-3 keyword rule + 5 merged-class overrides)
      -> TACO_clean/{train,valid,test}/{images,labels} + data.yaml + README.txt  (+ TACO_clean.zip)

Example (PowerShell):
    python make_taco_clean.py --raw C:\\path\\to\\TACO.zip --clean-script C:\\path\\to\\clean_taco.py --out TACO_clean
Requires: numpy, pillow, pyyaml (needed by clean_taco.py).
"""
from __future__ import annotations

import argparse
import json
import shutil
import subprocess
import sys
from collections import Counter
from pathlib import Path

import yaml

SPLITS = ("train", "valid", "test")
CLASS_ORDER = ["Plastic", "Paper/Cardboard", "Glass", "Metal", "Organic/Trash"]
# reference numbers of the documented split (TACO analysis report: same TACO export, default clean_taco.py options)
REFERENCE = {"train": (4817, 14684), "valid": (580, 1929), "test": (607, 1821)}


def map_to_cleanops(category_name: str) -> str:
    # Copied from the Task-3 notebook (cleanops_waste_analysis.ipynb): keyword rule -> 5 CleanOps classes
    name = category_name.lower()
    if any(w in name for w in ["plastic", "polypropylene", "styrofoam", "foam", "polystyrene", "six pack rings"]):
        return "Plastic"
    if any(w in name for w in ["paper", "carton", "cardboard", "magazine", "tissue", "pizza box", "egg carton"]):
        return "Paper/Cardboard"
    if "glass" in name:
        return "Glass"
    if any(w in name for w in ["metal", "aluminium", "aluminum", "can", "aerosol", "battery", "pop tab"]):
        return "Metal"
    return "Organic/Trash"


# The Kaggle export dropped the material word from these 5 merged classes -> majority material (Task-3 counts)
MERGED_CLASS_OVERRIDES = {"Bottle": "Plastic", "Bottle cap": "Plastic", "Cup": "Plastic", "Lid": "Plastic", "Straw": "Plastic"}


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--raw", required=True, type=Path, help="TACO.zip or the extracted folder (contains data.yaml)")
    ap.add_argument("--clean-script", required=True, type=Path, help="path to clean_taco.py")
    ap.add_argument("--out", type=Path, default=Path("TACO_clean"))
    ap.add_argument("--keep-18", action="store_true", help="keep the intermediate 18-class dataset")
    a = ap.parse_args()

    if not a.clean_script.is_file():
        sys.exit(f"clean_taco.py not found: {a.clean_script}")
    if not a.raw.exists():
        sys.exit(f"raw dataset not found: {a.raw}")
    tmp = a.out.parent / (a.out.name + "_18class_tmp")
    for d in (tmp, a.out):
        if d.exists():
            shutil.rmtree(d)

    print("== 1/4 cleaning the raw dataset (clean_taco.py) - about 1-3 minutes")
    r = subprocess.run([sys.executable, str(a.clean_script), "--src", str(a.raw), "--out", str(tmp)])
    if r.returncode != 0 or not (tmp / "data.yaml").exists():
        sys.exit("clean_taco.py failed (see the messages above)")

    names18 = yaml.safe_load((tmp / "data.yaml").read_text(encoding="utf-8"))["names"]
    class_map = {n: MERGED_CLASS_OVERRIDES.get(n, map_to_cleanops(n)) for n in names18}
    assert set(class_map.values()) == set(CLASS_ORDER), f"unexpected target classes: {set(class_map.values())}"
    old2new = {i: CLASS_ORDER.index(class_map[n]) for i, n in enumerate(names18)}

    print("== 2/4 mapping 18 classes -> 5 CleanOps classes")
    counts = {s: {"images": 0, "boxes": Counter(), "dupes": 0} for s in SPLITS}
    for s in SPLITS:
        (a.out / s / "images").mkdir(parents=True)
        (a.out / s / "labels").mkdir(parents=True)
        for lbl in sorted((tmp / s / "labels").glob("*.txt")):
            out_lines, seen = [], set()
            for line in lbl.read_text(encoding="utf-8").splitlines():
                p = line.split()
                if len(p) != 5:
                    continue
                nid = old2new[int(p[0])]
                key = (nid, *p[1:])
                if key in seen:                       # identical box created by merging two classes
                    counts[s]["dupes"] += 1
                    continue
                seen.add(key)
                out_lines.append(" ".join([str(nid), *p[1:]]))
                counts[s]["boxes"][nid] += 1
            if not out_lines:
                continue
            (a.out / s / "labels" / lbl.name).write_text("\n".join(out_lines) + "\n", encoding="utf-8")
            for img in (tmp / s / "images").glob(lbl.stem + ".*"):
                shutil.copy2(img, a.out / s / "images" / img.name)
            counts[s]["images"] += 1

    print("== 3/4 writing data.yaml, README.txt and checking the numbers")
    cfg = {"train": "train/images", "val": "valid/images", "test": "test/images",
           "nc": len(CLASS_ORDER), "names": {i: n for i, n in enumerate(CLASS_ORDER)}}
    (a.out / "data.yaml").write_text(yaml.safe_dump(cfg, sort_keys=False, allow_unicode=True), encoding="utf-8")
    (a.out / "class_mapping.json").write_text(json.dumps(
        {"class_order": CLASS_ORDER, "taco18_to_cleanops": {n: {"id": old2new[i], "class": class_map[n]}
                                                             for i, n in enumerate(names18)}}, indent=2), encoding="utf-8")

    lines = ["TACO_clean - cleaned, leakage-free TACO split with the 5 CleanOps classes", "",
             "Source: TACO Dataset YOLO Format (Kaggle, Roboflow v3 export, 18 classes).",
             "Cleaning: clean_taco.py (default options: seed 42, 80/10/10, class-stratified split by photo group, 0 photos shared between splits).",
             "Mapping: Task-3 keyword rule applied to the 18 class names; Bottle, Bottle cap, Cup, Lid and Straw take the majority material (Plastic).",
             "Layout: <split>/images/*.jpg and <split>/labels/*.txt (YOLO format, class ids below). data.yaml lists the same names.", "",
             "Class ids: " + ", ".join(f"{i}={n}" for i, n in enumerate(CLASS_ORDER)), "",
             "Counts (images / boxes):"]
    ok = True
    for s in SPLITS:
        nb = sum(counts[s]["boxes"].values())
        ref = REFERENCE[s]
        same = (counts[s]["images"], nb) == ref
        ok &= same
        lines.append(f"  {s:5s}: {counts[s]['images']} images / {nb} boxes   "
                     f"[{'matches' if same else 'DIFFERENT FROM'} the reference split: {ref[0]} / {ref[1]}]")
        lines.append("         " + ", ".join(f"{CLASS_ORDER[i]} {counts[s]['boxes'][i]}" for i in range(len(CLASS_ORDER))))
    lines += ["", "Limitations: merged classes can contain other materials (glass bottles, metal caps, paper cups are labelled Plastic); "
              "the Glass class contains only Broken glass."]
    (a.out / "README.txt").write_text("\n".join(lines) + "\n", encoding="utf-8")
    print("\n".join(lines))
    print("\nREFERENCE CHECK:", "OK - identical to the reference split (4817/580/607 images)" if ok else
          "numbers differ from the reference split - tell the team before handing off")

    print("== 4/4 zipping")
    z = shutil.make_archive(str(a.out), "zip", root_dir=a.out.parent, base_dir=a.out.name)
    print(f"Created {z} ({Path(z).stat().st_size / 1024 ** 2:.0f} MB). Upload this zip to the shared AI/Data Drive folder.")
    if not a.keep_18:
        shutil.rmtree(tmp)
    return 0


if __name__ == "__main__":
    sys.exit(main())
