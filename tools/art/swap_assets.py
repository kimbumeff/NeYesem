"""Replace each Illustrations/<name>.imageset JPG with its cut-out PNG (already pngquant-ed).

Usage: python tools/art/swap_assets.py <Illustrations dir> <png dir> [--skip name,name]
Only imagesets with a PNG in <png dir> are touched; the old JPG is deleted, Contents.json points
at the PNG. Names in --skip keep their JPG (bad cut-outs reviewed by hand).
"""
import json
import pathlib
import sys

src = pathlib.Path(sys.argv[1])
pngs = pathlib.Path(sys.argv[2])
skip = set()
if "--skip" in sys.argv:
    skip = set(sys.argv[sys.argv.index("--skip") + 1].split(","))

swapped = 0
for imageset in sorted(src.glob("*.imageset")):
    name = imageset.name[: -len(".imageset")]
    png = pngs / f"{name}.png"
    if name in skip or not png.exists():
        continue
    for old in list(imageset.glob("*.jpg")) + list(imageset.glob("*.jpeg")) + list(imageset.glob("*.png")):
        old.unlink()
    (imageset / f"{name}.png").write_bytes(png.read_bytes())
    contents = {
        "images": [{"filename": f"{name}.png", "idiom": "universal"}],
        "info": {"author": "xcode", "version": 1},
    }
    (imageset / "Contents.json").write_text(json.dumps(contents, indent=2) + "\n", encoding="utf-8")
    swapped += 1
print(f"swapped {swapped}")
