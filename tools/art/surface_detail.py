#!/usr/bin/env python3
"""Surface detail maps (specs/style.md v3 "Textury povrchů") from the colour textures of each city.

r = lum / median(lum), dev = |r - 1|, s = min(0.15 / mean(dev), 0.5 / p95(dev)),
d = clamp(1 - dev * s, 0, 1), saved as 8-bit grey: white keeps the palette colour, darker is what
differs from the typical tone (a joint, a pebble; lighter spots darken too, the texture never
brightens). A map darkens by at most 15 % on average and 50 % at its strongest 5 %, so tuning
surface.intensity means about the same strength in every city. python3 tools/art/surface_detail.py [ASSETS_DIR]  (default: assets)
"""
import os
import sys

import numpy as np
from PIL import Image

MEAN_DARK = 0.15
P95_DARK = 0.5

# Source colour texture of each surface, relative to assets/cities/<city>/.
SOURCES = {
    "nyc": {"road": "asphalt.png", "sidewalk": "sidewalk_concrete.png", "roof": "roof_tar.png"},
    "prague": {"road": "cobblestone.png", "sidewalk": "mosaic_sidewalk.png", "roof": "roof_tiles.png"},
    "tokyo": {"road": "asphalt.png", "sidewalk": "sidewalk_tile.png", "roof": "roof.png"},
    "moscow": {"road": "asphalt.png", "sidewalk": "sidewalk.png", "roof": "roof.png"},
    "istanbul": {"road": "asphalt.png", "sidewalk": "sidewalk.png", "roof": "roof.png"},
    "hongkong": {"road": "asphalt.png", "sidewalk": "sidewalk.png", "roof": "roof.png"},
    "havana": {"road": "asphalt.png", "sidewalk": "sidewalk.png", "roof": "roof.png"},
    "paris": {"road": "asphalt.png", "sidewalk": "sidewalk.png", "roof": "roof.png"},
    "london": {"road": "asphalt.png", "sidewalk": "sidewalk.png", "roof": "roof.png"},
    "berlin": {"road": "asphalt.png", "sidewalk": "sidewalk.png", "roof": "roof.png"},
    "rome": {"road": "asphalt.png", "sidewalk": "sidewalk.png", "roof": "roof.png"},
    "tehran": {"road": "asphalt.png", "sidewalk": "sidewalk.png", "roof": "roof.png"},
    "cairo": {"road": "asphalt.png", "sidewalk": "sidewalk.png", "roof": "roof.png"},
    "mexicocity": {"road": "asphalt.png", "sidewalk": "sidewalk.png", "roof": "roof.png"},
    "miami": {"road": "asphalt.png", "sidewalk": "sidewalk.png", "roof": "roof.png"},
    "jakarta": {"road": "asphalt.png", "sidewalk": "sidewalk.png", "roof": "roof.png"},
    "buenosaires": {"road": "asphalt.png", "sidewalk": "sidewalk.png", "roof": "roof.png"},
    "rio": {"road": "asphalt.png", "sidewalk": "sidewalk.png", "roof": "roof.png"},
    "seoul": {"road": "asphalt.png", "sidewalk": "sidewalk.png", "roof": "roof.png"},
    "bangkok": {"road": "asphalt.png", "sidewalk": "sidewalk.png", "roof": "roof.png"},
    "sydney": {"road": "asphalt.png", "sidewalk": "sidewalk.png", "roof": "roof.png"},
    "mumbai": {"road": "asphalt.png", "sidewalk": "sidewalk.png", "roof": "roof.png"},
}


def detail(src: str) -> Image.Image:
    rgb = np.asarray(Image.open(src).convert("RGB"), np.float32) / 255.0
    lum = rgb[..., 0] * 0.299 + rgb[..., 1] * 0.587 + rgb[..., 2] * 0.114
    r = lum / max(float(np.median(lum)), 1e-3)
    dev = np.abs(r - 1.0)
    s = min(MEAN_DARK / max(float(dev.mean()), 1e-4), P95_DARK / max(float(np.percentile(dev, 95)), 1e-4))
    d = np.clip(1.0 - dev * s, 0.0, 1.0)
    return Image.fromarray(np.round(d * 255).astype(np.uint8), "L")


def main() -> None:
    root = sys.argv[1] if len(sys.argv) > 1 else "assets"
    for city, kinds in SOURCES.items():
        out = os.path.join(root, "cities", city, "surface")
        os.makedirs(out, exist_ok=True)
        for kind, name in kinds.items():
            img = detail(os.path.join(root, "cities", city, name))
            img.save(os.path.join(out, f"{kind}.png"), optimize=True)
            a = np.asarray(img, np.float32) / 255
            print(f"{city}/{kind}: mean {a.mean():.3f} min {a.min():.3f}")


if __name__ == "__main__":
    main()
