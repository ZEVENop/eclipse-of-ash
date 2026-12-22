#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
python3 art/create_sky_audio.py
blender -b -t 4 -P art/world_blender.py
blender -b -t 4 -P art/actors_blender.py -- assets/actors
blender -b -t 4 -P art/cosmic_blender.py
if [ -f art/architecture_blender.py ]; then blender -b -t 4 -P art/architecture_blender.py; fi
