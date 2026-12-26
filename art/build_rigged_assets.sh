#!/usr/bin/env bash
# Reconstruct all Batch 2 licensed rigged actor assets. No local workspace dependency.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PYTHON="${PYTHON:-python3}"
"$PYTHON" -c 'import numpy, scipy, PIL' || {
  echo 'Install dependencies first: python3 -m pip install numpy scipy Pillow' >&2; exit 1;
}
if [ "$#" -ge 1 ]; then
  SRC="$1"
  mkdir -p "$SRC"
else
  SRC="$(mktemp -d "${TMPDIR:-/tmp}/eclipse-rigged.XXXXXX")"
  trap 'rm -rf "$SRC"' EXIT
fi
"$PYTHON" "$ROOT/art/download_rigged_sources.py" "$SRC"
"$PYTHON" "$ROOT/art/rigged_variants.py" "$SRC" "$ROOT/assets/actors"

# Hero selector assets are derived from final same GLBs.
"$PYTHON" "$ROOT/art/hero_galaxy_texture.py"
"$PYTHON" "$ROOT/art/hero_preview_pack.py"
