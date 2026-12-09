"""Re-cut soup bowls whose white rim was eaten by background removal (white bowl on white marble).

The bowl is a circle in the overhead photo: take the smallest circle around what is left of it
(thin marble flaps opened away first), slightly inset, clip the mask to it and fill it, so the
missing rim comes back from the original pixels. Bowls on a saucer or a board pull the table in:
check every result and keep the old cut-out when it does. Then the same framing as the original pipeline: crop, 6% margin, 640 px.
Usage: python -I tools/art/fix_bowl_rims.py <dir of original JPGs> <out dir> [circle inset, default 0.99]
"""
import pathlib
import sys

import cv2
import numpy as np
from PIL import Image, ImageFilter
from rembg import new_session, remove
from scipy import ndimage

INSET = 0.99           # circle scale, keeps the marble outside the rim
KEEP_SHARE = 0.03      # other mask parts at least this share of the bowl stay (lemon slice ...)
MARGIN = 1.06
LIMIT = 640


def bowl_mask(alpha: np.ndarray, inset: float = INSET) -> np.ndarray:
    """The bowl as the smallest circle around what is left of it (rim pieces included), the
    mask clipped to that circle (drops marble flaps), plus separate garnish parts."""
    solid = alpha > 128
    opened = ndimage.binary_opening(solid, iterations=6)  # cut thin flaps off the rim
    labels, count = ndimage.label(opened)
    if count == 0:
        return np.zeros_like(alpha)
    sizes = ndimage.sum(opened, labels, range(1, count + 1))
    main = int(np.argmax(sizes)) + 1
    points = cv2.findNonZero((labels == main).astype(np.uint8))
    (cx, cy), radius = cv2.minEnclosingCircle(points)
    circle = np.zeros_like(alpha)
    cv2.circle(circle, (int(round(cx)), int(round(cy))), int(radius * inset), 255, -1, cv2.LINE_AA)
    circle = np.array(Image.fromarray(circle).filter(ImageFilter.GaussianBlur(1.2)))
    garnish = np.isin(labels, [i + 1 for i, s in enumerate(sizes)
                               if i + 1 != main and s >= sizes[main - 1] * KEEP_SHARE])
    garnish = ndimage.binary_dilation(garnish, iterations=6) & solid
    return np.maximum(circle, np.where(garnish, alpha, 0).astype(np.uint8))


def main() -> None:
    src, out = pathlib.Path(sys.argv[1]), pathlib.Path(sys.argv[2])
    out.mkdir(parents=True, exist_ok=True)
    session = new_session("birefnet-general")
    for path in sorted(src.glob("*.jpg")):
        image = Image.open(path).convert("RGB")
        cut = remove(image, session=session)
        alpha = np.array(cut.getchannel("A"))
        rgba = image.convert("RGBA")
        inset = float(sys.argv[3]) if len(sys.argv) > 3 else INSET
        rgba.putalpha(Image.fromarray(bowl_mask(alpha, inset)))
        bbox = rgba.getchannel("A").point(lambda v: 255 if v > 8 else 0).getbbox()
        if bbox:
            rgba = rgba.crop(bbox)
        side = int(max(rgba.size) * MARGIN)
        canvas = Image.new("RGBA", (side, side), (0, 0, 0, 0))
        canvas.paste(rgba, ((side - rgba.width) // 2, (side - rgba.height) // 2))
        if side > LIMIT:
            canvas = canvas.resize((LIMIT, LIMIT), Image.LANCZOS)
        canvas.save(out / f"{path.stem}.png", optimize=True)
        print("ok", path.stem, flush=True)


if __name__ == "__main__":
    main()
