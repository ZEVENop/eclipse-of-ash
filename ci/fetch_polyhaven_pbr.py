#!/usr/bin/env python3
"""Recreate compact vendored CC0 textures from official 1K Poly Haven sources."""
import io
from pathlib import Path
from urllib.request import urlopen
from PIL import Image

dest = Path(__file__).resolve().parent.parent / "assets" / "pbr"
dest.mkdir(parents=True, exist_ok=True)
for asset in ("cobblestone_floor_04", "forest_ground_04", "castle_brick_01", "wood_planks_dirt"):
    for channel in ("diff", "nor_gl", "rough"):
        url = f"https://dl.polyhaven.org/file/ph-assets/Textures/jpg/1k/{asset}/{asset}_{channel}_1k.jpg"
        with urlopen(url, timeout=60) as response:
            im = Image.open(io.BytesIO(response.read())).convert("RGB")
        assert im.size == (1024, 1024)
        im.thumbnail((512, 512), Image.Resampling.LANCZOS)
        im.save(dest / f"{asset}_{channel}.jpg", quality=90, subsampling=0, optimize=True)
