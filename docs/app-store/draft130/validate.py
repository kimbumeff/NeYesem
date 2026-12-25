"""Validate the archived iOS 1.0 Turkish listing locally. No network or credentials."""
import json
import hashlib
import struct
from pathlib import Path

HERE = Path(__file__).resolve().parent
SIZES = {
    "APP_IPHONE_67": (1320, 2868),
    "APP_IPHONE_61": (1206, 2622),
    "APP_IPAD_PRO_3GEN_129": (2064, 2752),
}
LIMITS = {"description": 4000, "subtitle": 30, "keywords": 100,
          "promotionalText": 170, "notes": 4000}


def check():
    if not __debug__:
        raise RuntimeError("Run without -O to enable validation")
    fields = json.loads((HERE / "listing.json").read_text(encoding="utf8"))
    assert fields.keys() == LIMITS.keys()
    for key, limit in LIMITS.items():
        assert 0 < len(fields[key].strip()) <= limit, key
    assert len(fields["keywords"].encode("utf8")) <= 100
    assert "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/" in fields["description"]
    for field in ("description", "notes"):
        assert "Gemini" in fields[field] and "Premium" in fields[field]
    assert "Build 130" in fields["notes"]
    payload = json.loads((HERE / "media.json").read_text(encoding="utf8"))
    assert payload.keys() == SIZES.keys()
    hashes = set()
    for key, files in payload.items():
        assert len(files) == 8
        folder = HERE / key
        assert sorted(p.name for p in folder.glob("*.png")) == [item["name"] for item in files]
        for i, item in enumerate(files, 1):
            assert item["name"].startswith(f"{i:02}-")
            data = (folder / item["name"]).read_bytes()
            assert data[:8] == b"\x89PNG\r\n\x1a\n"
            w, h, depth, color = struct.unpack(">IIBB", data[16:26])
            assert (w, h) == SIZES[key] and (depth, color) == (8, 2)
            digest = hashlib.sha256(data).hexdigest()
            assert digest == item["sha256"] and digest not in hashes
            hashes.add(digest)
    print(f"OK: {len(fields)} fields, {len(hashes)} unique RGB screenshots")


if __name__ == "__main__":
    check()
