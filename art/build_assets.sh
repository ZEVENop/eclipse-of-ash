#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
python3 art/create_sky_audio.py
base64 -d art/app_icon_wolf_eclipse.b64 > assets/icon.png
mkdir -p ui/class_portraits
while read -r name encoded; do printf "%s" "$encoded" | base64 -d > "ui/class_portraits/$name"; done < art/class_portraits.b64
python3 art/create_day_night_skies.py
mkdir -p assets/pbr
if [ -f art/polyhaven-pbr.zip ]; then
  unzip -oq art/polyhaven-pbr.zip -d assets/pbr
  sha256sum -c assets/pbr/SHA256SUMS
else
  python3 ci/fetch_polyhaven_pbr.py
fi
blender -b -t 4 -P art/world_blender.py

# Do not regenerate procedural organic actors; use verified licensed rigs.
blender -b -t 4 -P art/cosmic_blender.py
if [ -f art/architecture_blender.py ]; then blender -b -t 4 -P art/architecture_blender.py; fi
bash art/build_rigged_assets.sh
