#!/usr/bin/env python3
"""Frame raw 6.9-inch simulator screenshots as App Store marketing images (roadmap #65).

Input : the raw screenshots CI writes to ci-out/screenshots-store (also published on the
        ci-results branch under ios/screenshots-store), e.g. 01-ana-sayfa.png.
Output: 1320x2868 PNGs (App Store 6.9" portrait size, RGB, no alpha) with a warm linen
        gradient (v3 "Sıcak Mutfak"), a big Turkish headline + subline and the screenshot inside a
        rounded, device-like frame with a soft shadow. Captions and colours come from
        tools/screenshot_captions.json (colours mirror App/Sources/Design/Theme.swift).

Fonts: nothing is bundled. The first font found is used, in this order:
  --font / --subline-font arguments, then
  macOS  : Georgia Bold (serif, like the app's New York titles), Arial Bold,
  Linux  : DejaVu Serif Bold, DejaVu Sans Bold (package fonts-dejavu-core, preinstalled on
           GitHub's ubuntu runners), Liberation Sans Bold,
  Windows: Georgia Bold, Arial Bold,
  last   : Pillow's built-in font (Pillow >= 10.1 scales it).
All of these include the Turkish letters (ç ğ ı İ ö ş ü).

Usage:
  pip install Pillow
  python3 tools/frame_screenshots.py \
      --input ci-out/screenshots-store --output ci-out/screenshots-framed
  # local preview from the ci-results branch:
  git fetch origin ci-results && git worktree add /tmp/ci ci-results
  python3 tools/frame_screenshots.py --input /tmp/ci/ios/screenshots-store --output framed
"""

from __future__ import annotations

import argparse
import fnmatch
import json
import sys
from dataclasses import dataclass
from pathlib import Path

try:
    from PIL import Image, ImageDraw, ImageFilter, ImageFont
except ImportError:  # pragma: no cover - guidance for CI logs
    sys.exit("Pillow is required: pip install Pillow")

ROOT = Path(__file__).resolve().parent.parent
DEFAULT_CAPTIONS = ROOT / "tools" / "screenshot_captions.json"

HEADLINE_FONTS = [
    "/System/Library/Fonts/Supplemental/Georgia Bold.ttf",
    "/Library/Fonts/Georgia Bold.ttf",
    "/usr/share/fonts/truetype/dejavu/DejaVuSerif-Bold.ttf",
    "/usr/share/fonts/dejavu/DejaVuSerif-Bold.ttf",
    "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
    "/usr/share/fonts/dejavu/DejaVuSans-Bold.ttf",
    "/usr/share/fonts/truetype/liberation/LiberationSans-Bold.ttf",
    "C:/Windows/Fonts/georgiab.ttf",
    "C:/Windows/Fonts/arialbd.ttf",
    "/System/Library/Fonts/Supplemental/Arial Bold.ttf",
    "DejaVuSans-Bold.ttf",
]
SUBLINE_FONTS = [
    "/System/Library/Fonts/Supplemental/Arial Bold.ttf",
    "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
    "/usr/share/fonts/dejavu/DejaVuSans-Bold.ttf",
    "/usr/share/fonts/truetype/liberation/LiberationSans-Bold.ttf",
    "C:/Windows/Fonts/arialbd.ttf",
    "DejaVuSans-Bold.ttf",
]

# Layout, in pixels of the 1320-wide canvas.
SIDE_MARGIN = 96
TOP_MARGIN = 150
HEADLINE_SIZE = 104
HEADLINE_MIN_SIZE = 72
HEADLINE_MAX_LINES = 3
SUBLINE_SIZE = 50
LINE_GAP = 0.18  # extra spacing between lines, as a share of the font size
TEXT_TO_DEVICE = 90
BOTTOM_MARGIN = 110
BEZEL_RATIO = 0.028  # bezel thickness relative to device width
CORNER_RATIO = 0.13  # outer corner radius relative to device width
SHADOW_BLUR = 46
SHADOW_OFFSET = 34


@dataclass(frozen=True)
class Screen:
    order: int
    pattern: str
    headline: str
    subline: str


def hex_rgb(value: str) -> tuple[int, int, int]:
    value = value.lstrip("#")
    if len(value) != 6:
        raise ValueError(f"Expected #RRGGBB, got {value!r}")
    return tuple(int(value[i:i + 2], 16) for i in (0, 2, 4))  # type: ignore[return-value]


def load_font(candidates: list[str], size: int, override: str | None) -> ImageFont.FreeTypeFont | ImageFont.ImageFont:
    for path in ([override] if override else []) + candidates:
        try:
            return ImageFont.truetype(path, size)
        except OSError:
            continue
    print(f"warning: no TrueType font found, using Pillow's default ({size}px)", file=sys.stderr)
    try:
        return ImageFont.load_default(size=size)
    except TypeError:  # Pillow < 10.1
        return ImageFont.load_default()


def load_config(path: Path) -> tuple[dict, list[Screen]]:
    data = json.loads(path.read_text(encoding="utf-8"))
    screens = [
        Screen(int(item["order"]), str(item["match"]), str(item["headline"]), str(item.get("subline", "")))
        for item in data.get("screens", [])
    ]
    return data, screens


def find_screen(name: str, screens: list[Screen]) -> Screen | None:
    for screen in screens:
        if fnmatch.fnmatch(name, screen.pattern):
            return screen
    return None


def gradient(size: tuple[int, int], stops: list[tuple[int, int, int]]) -> Image.Image:
    """Vertical multi-stop gradient."""
    width, height = size
    column = Image.new("RGB", (1, height))
    pixels = column.load()
    segments = len(stops) - 1
    for y in range(height):
        position = y / max(1, height - 1) * segments
        index = min(int(position), segments - 1)
        t = position - index
        a, b = stops[index], stops[index + 1]
        pixels[0, y] = tuple(round(a[c] + (b[c] - a[c]) * t) for c in range(3))
    return column.resize((width, height))


def add_glow(canvas: Image.Image, color: tuple[int, int, int]) -> None:
    """Soft warm glow behind the device, cheap: a blurred ellipse composited in place."""
    width, height = canvas.size
    layer = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    ImageDraw.Draw(layer).ellipse(
        (width * 0.05, height * 0.42, width * 0.95, height * 0.98), fill=color + (110,)
    )
    layer = layer.filter(ImageFilter.GaussianBlur(160))
    canvas.alpha_composite(layer)


def text_width(font, text: str) -> float:
    return font.getlength(text) if hasattr(font, "getlength") else font.getbbox(text)[2]


def wrap(text: str, font, max_width: int) -> list[str]:
    lines: list[str] = []
    current = ""
    for word in text.split():
        candidate = f"{current} {word}".strip()
        if not current or text_width(font, candidate) <= max_width:
            current = candidate
        else:
            lines.append(current)
            current = word
    if current:
        lines.append(current)
    return lines


def fit_headline(text: str, max_width: int, override: str | None):
    size = HEADLINE_SIZE
    while True:
        font = load_font(HEADLINE_FONTS, size, override)
        lines = wrap(text, font, max_width)
        too_wide = any(text_width(font, line) > max_width for line in lines)
        if (len(lines) <= HEADLINE_MAX_LINES and not too_wide) or size <= HEADLINE_MIN_SIZE:
            return font, lines, size
        size -= 4


def draw_centered_lines(draw: ImageDraw.ImageDraw, lines: list[str], font, size: int, top: float,
                        width: int, color: tuple[int, int, int]) -> float:
    line_height = size * (1 + LINE_GAP)
    y = top
    for line in lines:
        x = (width - text_width(font, line)) / 2
        draw.text((x, y), line, font=font, fill=color)
        y += line_height
    return y


def rounded_mask(size: tuple[int, int], radius: int) -> Image.Image:
    mask = Image.new("L", size, 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, size[0] - 1, size[1] - 1), radius=radius, fill=255)
    return mask


def paste_device(canvas: Image.Image, shot: Image.Image, top: int, palette: dict) -> None:
    width, height = canvas.size
    available_height = height - top - BOTTOM_MARGIN
    max_device_width = width - 2 * SIDE_MARGIN
    aspect = shot.width / shot.height

    # Device outer size: screen + bezel on every side, fitted into the free area.
    device_height = available_height
    device_width = int(device_height * aspect)
    if device_width > max_device_width:
        device_width = max_device_width
        device_height = int(device_width / aspect)
    bezel = max(10, int(device_width * BEZEL_RATIO))
    outer_radius = int(device_width * CORNER_RATIO)
    screen_size = (device_width - 2 * bezel, device_height - 2 * bezel)
    left = (width - device_width) // 2

    # Shadow (warm brown, never grey) under the device.
    shadow = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    ImageDraw.Draw(shadow).rounded_rectangle(
        (left, top + SHADOW_OFFSET, left + device_width, top + SHADOW_OFFSET + device_height),
        radius=outer_radius,
        fill=hex_rgb(palette["shadow"]) + (150,),
    )
    canvas.alpha_composite(shadow.filter(ImageFilter.GaussianBlur(SHADOW_BLUR)))

    # Bezel.
    body = Image.new("RGBA", (device_width, device_height), hex_rgb(palette["bezel"]) + (255,))
    canvas.paste(body, (left, top), rounded_mask(body.size, outer_radius))

    # Screen with rounded corners.
    screen = shot.convert("RGBA").resize(screen_size, Image.LANCZOS)
    inner_radius = max(0, outer_radius - bezel)
    canvas.paste(screen, (left + bezel, top + bezel), rounded_mask(screen_size, inner_radius))


def frame(shot_path: Path, screen: Screen, config: dict, args: argparse.Namespace) -> Image.Image:
    palette = config["palette"]
    width = int(config["canvas"]["width"])
    height = int(config["canvas"]["height"])

    canvas = gradient(
        (width, height), [hex_rgb(palette["top"]), hex_rgb(palette["middle"]), hex_rgb(palette["bottom"])]
    ).convert("RGBA")
    add_glow(canvas, hex_rgb(palette["glow"]))

    draw = ImageDraw.Draw(canvas)
    text_area = width - 2 * SIDE_MARGIN
    headline_font, lines, headline_size = fit_headline(screen.headline, text_area, args.font)
    y = draw_centered_lines(draw, lines, headline_font, headline_size, TOP_MARGIN, width,
                            hex_rgb(palette["headline"]))
    if screen.subline:
        subline_font = load_font(SUBLINE_FONTS, SUBLINE_SIZE, args.subline_font)
        sub_lines = wrap(screen.subline, subline_font, text_area)
        y = draw_centered_lines(draw, sub_lines, subline_font, SUBLINE_SIZE, y + SUBLINE_SIZE * 0.4, width,
                                hex_rgb(palette["subline"]))

    with Image.open(shot_path) as shot:
        paste_device(canvas, shot, int(y + TEXT_TO_DEVICE), palette)
    return canvas.convert("RGB")


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--input", type=Path, default=ROOT / "ci-out" / "screenshots-store")
    parser.add_argument("--output", type=Path, default=ROOT / "ci-out" / "screenshots-framed")
    parser.add_argument("--captions", type=Path, default=DEFAULT_CAPTIONS)
    parser.add_argument("--font", help="TrueType font for headlines")
    parser.add_argument("--subline-font", help="TrueType font for sublines")
    parser.add_argument("--all", action="store_true",
                        help="also frame screenshots without a caption (file name as headline)")
    args = parser.parse_args(argv)

    if not args.input.is_dir():
        print(f"No screenshots folder at {args.input}; nothing to frame.")
        return 0
    config, screens = load_config(args.captions)
    args.output.mkdir(parents=True, exist_ok=True)

    framed = 0
    next_extra = 100
    for path in sorted(args.input.glob("*.png")):
        screen = find_screen(path.stem, screens)
        if screen is None:
            if not args.all:
                continue
            screen = Screen(next_extra, path.stem, path.stem.replace("-", " ").capitalize(), "")
            next_extra += 1
        try:
            image = frame(path, screen, config, args)
        except (OSError, ValueError) as error:
            print(f"skip {path.name}: {error}", file=sys.stderr)
            continue
        target = args.output / f"{screen.order:02d}-{path.stem}.png"
        image.save(target, optimize=True)
        framed += 1
        print(f"framed {path.name} -> {target.name} ({image.width}x{image.height})")

    missing = [s.pattern for s in screens if not any(fnmatch.fnmatch(p.stem, s.pattern)
                                                     for p in args.input.glob("*.png"))]
    for pattern in missing:
        print(f"note: no screenshot matches {pattern!r}")
    print(f"{framed} framed screenshot(s) in {args.output}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
