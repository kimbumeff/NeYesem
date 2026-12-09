"""Cut food photos out of their background for the v3 artwork (SYSTEM.md §v3, "cut-outs").

Usage (in a venv with rembg, Pillow and scipy; BiRefNet-general downloads on first run):
    python -I tools/art/cutout.py <dir with *.imageset holding JPG/PNG photos> <out dir>

For every imageset: remove the background (BiRefNet), drop stray fragments smaller than 2% of
the main object, crop to the object, centre it on a square canvas with a 6% margin and limit it
to 640 px (recipes) or 400 px (ingredients). Then compress and swap them in:
    pngquant --quality=50-90 --force --ext .png <out dir>/*.png
    python tools/art/swap_assets.py App/Resources/Assets.xcassets/Illustrations <out dir>
White bowls on white marble can lose part of their rim: re-cut those with fix_bowl_rims.py and
check every result by eye before swapping.
"""
import pathlib
import sys

import numpy as np
from PIL import Image
from rembg import new_session, remove
from scipy import ndimage

MARGIN = 1.06
FRAGMENT_SHARE = 0.02


def clean(cut: Image.Image) -> Image.Image:
    alpha = np.array(cut.getchannel("A"))
    solid = alpha > 32
    labels, count = ndimage.label(solid)
    if count > 1:
        sizes = ndimage.sum(solid, labels, range(1, count + 1))
        keep = [i + 1 for i, size in enumerate(sizes) if size >= sizes.max() * FRAGMENT_SHARE]
        alpha = np.where(np.isin(labels, keep), alpha, 0).astype(np.uint8)
        cut.putalpha(Image.fromarray(alpha))
    return cut


def main() -> None:
    src, out = pathlib.Path(sys.argv[1]), pathlib.Path(sys.argv[2])
    out.mkdir(parents=True, exist_ok=True)
    session = new_session("birefnet-general")
    for imageset in sorted(src.glob("*.imageset")):
        name = imageset.name[: -len(".imageset")]
        photos = list(imageset.glob("*.jpg")) + list(imageset.glob("*.jpeg")) + list(imageset.glob("*.png"))
        if not photos:
            continue
        cut = clean(remove(Image.open(photos[0]).convert("RGB"), session=session))
        bbox = cut.getbbox()
        if bbox:
            cut = cut.crop(bbox)
        side = int(max(cut.size) * MARGIN)
        canvas = Image.new("RGBA", (side, side), (0, 0, 0, 0))
        canvas.paste(cut, ((side - cut.width) // 2, (side - cut.height) // 2))
        limit = 640 if name.startswith("recipe-") else 400
        if side > limit:
            canvas = canvas.resize((limit, limit), Image.LANCZOS)
        canvas.save(out / f"{name}.png", optimize=True)
        print("ok", name, flush=True)


if __name__ == "__main__":
    main()
