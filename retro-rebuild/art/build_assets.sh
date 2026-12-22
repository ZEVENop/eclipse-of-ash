#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
python3 art/create_sky_audio.py
blender -b -t 4 -P art/world_blender.py

# Do not regenerate procedural organic actors; use verified licensed rigs.
blender -b -t 4 -P art/cosmic_blender.py
if [ -f art/architecture_blender.py ]; then blender -b -t 4 -P art/architecture_blender.py; fi
bash art/build_rigged_assets.sh
