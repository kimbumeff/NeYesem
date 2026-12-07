#!/usr/bin/env python3
"""Size report for the app's bundled resources (read-only: never rewrites an asset).

Usage (from the repo root):
  python3 tools/asset_report.py                 # summary + 15 largest files
  python3 tools/asset_report.py --top 40        # more of the largest files
  python3 tools/asset_report.py --estimate      # + in-memory re-encode savings (needs Pillow)
  python3 tools/asset_report.py --json out.json # machine-readable report

What is measured:
  - App/Resources/Assets.xcassets (every image set, grouped by prefix: recipe-, ing-, other)
  - JSON resources of the Core package (recipes.json, ingredient_guides.json, ...)
  - Other files in App/Resources and WatchApp/Resources

`--estimate` re-encodes each illustration JPEG in memory with a few candidate settings
(quality 0.68 at the current size, 400 px at 0.72, 400 px at 0.68) and reports the totals.
Nothing is written to disk. Note: Xcode compiles asset catalogs into Assets.car; JPEGs stay
JPEG-compressed there, so the on-disk JPEG size is a good proxy for the shipped size.
"""

from __future__ import annotations

import argparse
import io
import json
import sys
from collections import defaultdict
from dataclasses import dataclass, asdict
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
ASSETS = REPO / "App" / "Resources" / "Assets.xcassets"
SCAN_ROOTS = [
    REPO / "App" / "Resources",
    REPO / "Packages" / "NeYesemCore" / "Sources" / "NeYesemCore" / "Resources",
    REPO / "WatchApp" / "Resources",
]
IMAGE_SUFFIXES = {".jpg", ".jpeg", ".png", ".heic", ".pdf"}
# Candidate settings for --estimate: (label, max side in px or None for current, quality 1-100).
CANDIDATES = [
    ("q68 @ current size", None, 68),
    ("400px @ q72", 400, 72),
    ("400px @ q68", 400, 68),
]


@dataclass(frozen=True)
class Entry:
    path: str
    group: str
    bytes: int


def human(size: float) -> str:
    for unit in ("B", "KB", "MB"):
        if size < 1024 or unit == "MB":
            return f"{size:,.1f} {unit}" if unit != "B" else f"{int(size)} B"
        size /= 1024
    return f"{size:,.1f} MB"


def group_for(path: Path) -> str:
    if ASSETS in path.parents:
        imageset = next((p.name for p in path.parents if p.suffix == ".imageset"), None)
        if path.suffix.lower() not in IMAGE_SUFFIXES:
            return "assets: metadata"
        if imageset is None:
            return "assets: other"
        if imageset.startswith("recipe-"):
            return "assets: recipe illustrations"
        if imageset.startswith("ing-"):
            return "assets: ingredient illustrations"
        if "AppIcon" in str(path):
            return "assets: app icon"
        return "assets: other images"
    if path.suffix.lower() == ".json":
        return "json resources"
    return "other resources"


def collect() -> list[Entry]:
    entries: list[Entry] = []
    seen: set[Path] = set()
    for root in SCAN_ROOTS:
        if not root.exists():
            continue
        for file in root.rglob("*"):
            if not file.is_file() or file in seen:
                continue
            seen.add(file)
            entries.append(Entry(str(file.relative_to(REPO)).replace("\\", "/"), group_for(file), file.stat().st_size))
    return entries


def illustration_jpegs() -> list[Path]:
    if not ASSETS.exists():
        return []
    return sorted(p for p in ASSETS.rglob("*") if p.suffix.lower() in {".jpg", ".jpeg"} and "AppIcon" not in str(p))


def estimate(jpegs: list[Path]) -> dict[str, object]:
    try:
        from PIL import Image  # type: ignore
    except ImportError:
        return {"error": "Pillow is not installed (pip install Pillow); skipping estimates."}
    current = 0
    totals = {label: 0 for label, _, _ in CANDIDATES}
    dimensions: dict[str, int] = defaultdict(int)
    for path in jpegs:
        current += path.stat().st_size
        with Image.open(path) as source:
            image = source.convert("RGB")
        dimensions[f"{image.width}x{image.height}"] += 1
        for label, max_side, quality in CANDIDATES:
            candidate = image
            if max_side and max(image.size) > max_side:
                scale = max_side / max(image.size)
                candidate = image.resize((round(image.width * scale), round(image.height * scale)), Image.LANCZOS)
            buffer = io.BytesIO()
            candidate.save(buffer, format="JPEG", quality=quality, optimize=True, progressive=True)
            totals[label] += buffer.tell()
    return {
        "files": len(jpegs),
        "current_bytes": current,
        "dimensions": dict(dimensions),
        "candidates": {
            label: {"bytes": size, "saved_bytes": current - size,
                    "saved_pct": round(100 * (current - size) / current, 1) if current else 0.0}
            for label, size in totals.items()
        },
    }


def main(argv: list[str]) -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--top", type=int, default=15, help="number of largest files to list")
    parser.add_argument("--estimate", action="store_true", help="estimate JPEG re-encode savings (in memory)")
    parser.add_argument("--json", type=Path, help="also write the report as JSON to this path")
    args = parser.parse_args(argv)

    entries = collect()
    if not entries:
        print("No resources found; run from inside the repository.", file=sys.stderr)
        return 1

    by_group: dict[str, list[Entry]] = defaultdict(list)
    for entry in entries:
        by_group[entry.group].append(entry)
    total = sum(e.bytes for e in entries)

    print(f"Bundled resources: {len(entries)} files, {human(total)}\n")
    print(f"{'group':38} {'files':>6} {'size':>11} {'avg':>10} {'share':>6}")
    for group, items in sorted(by_group.items(), key=lambda kv: -sum(e.bytes for e in kv[1])):
        size = sum(e.bytes for e in items)
        print(f"{group:38} {len(items):6d} {human(size):>11} {human(size / len(items)):>10} {100 * size / total:5.1f}%")

    print(f"\nLargest {args.top} files:")
    for entry in sorted(entries, key=lambda e: -e.bytes)[: args.top]:
        print(f"  {human(entry.bytes):>10}  {entry.path}")

    report: dict[str, object] = {
        "total_bytes": total,
        "groups": {g: {"files": len(i), "bytes": sum(e.bytes for e in i)} for g, i in by_group.items()},
        "files": [asdict(e) for e in sorted(entries, key=lambda e: -e.bytes)],
    }

    if args.estimate:
        result = estimate(illustration_jpegs())
        report["estimate"] = result
        print("\nJPEG re-encode estimate (in memory, nothing written):")
        if "error" in result:
            print(f"  {result['error']}")
        else:
            print(f"  {result['files']} illustrations, {human(result['current_bytes'])} now; sizes {result['dimensions']}")
            for label, data in result["candidates"].items():  # type: ignore[union-attr]
                print(f"  {label:22} {human(data['bytes']):>10}  saves {human(data['saved_bytes'])} ({data['saved_pct']}%)")

    if args.json:
        args.json.write_text(json.dumps(report, indent=2, ensure_ascii=False), encoding="utf-8")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
