#!/usr/bin/env python3
"""Generate the lexūne app icon from original vector geometry, without dependencies.

The open-book mark and macron are intentionally simple at small home-screen
sizes. The full-bleed RGB canvas is opaque; iOS applies its own icon mask.
"""
import json
import math
from pathlib import Path
import struct
import zlib

ROOT = Path(__file__).resolve().parents[1]
ICONSET = ROOT / "WordOfTheDay/Resources/Assets.xcassets/AppIcon.appiconset"
BACKGROUND = (138, 0, 1)
INK = (250, 246, 237)


def curve(start, c1, c2, end, segments=32):
    result = []
    for i in range(1, segments + 1):
        t = i / segments
        s = 1 - t
        result.append(tuple(s**3 * start[j] + 3*s*s*t*c1[j] +
                            3*s*t*t*c2[j] + t**3*end[j] for j in range(2)))
    return result


def shapes():
    # Two independently curved pages meeting at an open central gutter.
    left = [(494, 430)]
    left += curve(left[-1], (425, 356), (334, 344), (238, 365))
    left += [(238, 657)]
    left += curve(left[-1], (338, 630), (430, 653), (494, 716))
    left += [(494, 430)]
    right = [(1024-x, y) for x, y in left]
    # The macron echoes the distinctive ū in the wordmark.
    macron = [(415, 251), (609, 251), (609, 280), (415, 280)]
    # Fine lower cover lines create a little depth without a literal 3D icon.
    lower = [(209, 411), (209, 699)]
    lower += curve(lower[-1], (332, 665), (433, 690), (494, 753))
    lower += [(494, 727)]
    lower += curve(lower[-1], (415, 665), (327, 649), (228, 672))
    lower += [(228, 411)]
    return [left, right, macron, lower, [(1024-x, y) for x, y in lower]]


def scanline(poly, y):
    intersections = []
    for a, b in zip(poly, poly[1:] + poly[:1]):
        if min(a[1], b[1]) <= y < max(a[1], b[1]):
            intersections.append(a[0] + (y-a[1]) * (b[0]-a[0]) / (b[1]-a[1]))
    intersections.sort()
    return zip(intersections[::2], intersections[1::2])


def chunk(tag, payload):
    return (struct.pack(">I", len(payload)) + tag + payload +
            struct.pack(">I", zlib.crc32(tag + payload) & 0xffffffff))


def render(size):
    aa = 3
    side = size * aa
    scale = side / 1024
    polys = [[(x*scale, y*scale) for x, y in p] for p in shapes()]
    # Accumulate 3x3 sample coverage, then emit an opaque truecolor PNG.
    mask = bytearray(side * side)
    for y in range(side):
        for poly in polys:
            for start, end in scanline(poly, y + 0.5):
                lo = max(0, math.ceil(start - 0.5))
                hi = min(side, math.ceil(end - 0.5))
                if hi > lo:
                    mask[y*side+lo:y*side+hi] = bytes([1]) * (hi-lo)
    colors = [bytes(round(b + (f-b)*n/(aa*aa)) for b, f in zip(BACKGROUND, INK))
              for n in range(aa*aa+1)]
    rows = bytearray()
    for y in range(size):
        rows.append(0)  # PNG filter: none
        offsets = [(y*aa+j)*side for j in range(aa)]
        for x in range(size):
            start = x*aa
            coverage = sum(sum(mask[o+start:o+start+aa]) for o in offsets)
            rows.extend(colors[coverage])
    return (b"\x89PNG\r\n\x1a\n" +
            chunk(b"IHDR", struct.pack(">IIBBBBB", size, size, 8, 2, 0, 0, 0)) +
            chunk(b"IDAT", zlib.compress(rows, 9)) + chunk(b"IEND", b""))


def main():
    manifest = json.loads((ICONSET / "Contents.json").read_text())
    for image in manifest["images"]:
        filename = image["filename"]
        size = round(float(image["size"].split("x")[0]) * int(image["scale"][0]))
        (ICONSET / filename).write_bytes(render(size))
        print(f"Generated {filename}: {size}x{size} RGB")


if __name__ == "__main__":
    main()
