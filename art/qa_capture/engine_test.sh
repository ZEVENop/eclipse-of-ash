#!/bin/bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
VERSION="$1"; PROJECT="$2"; OUT="$ROOT/engine-trial/$VERSION-real"
mkdir -p "$OUT"; export XAUTHORITY="$OUT/Xauthority"
touch "$XAUTHORITY"; xauth -f "$XAUTHORITY" add 127.0.0.1:93 . "$(mcookie)"
/usr/lib/xorg/Xorg :93 -config "$ROOT/gameplay-capture/xorg_capture.conf" -auth "$XAUTHORITY" -nolisten local -nolisten unix -listen tcp -noreset -logfile "$OUT/Xorg.log" > "$OUT/xorg-start.log" 2>&1 &
pid=$!;trap 'kill "$pid" 2>/dev/null || true' EXIT
sleep 2;kill -0 "$pid"
export DISPLAY=127.0.0.1:93 LIBGL_ALWAYS_SOFTWARE=1 HOME="$OUT/home" XDG_DATA_HOME="$OUT/home/data" XDG_CONFIG_HOME="$OUT/home/config" XDG_CACHE_HOME="$OUT/home/cache" BENCH_OUT="$OUT"
mkdir -p "$HOME" "$XDG_DATA_HOME" "$XDG_CONFIG_HOME" "$XDG_CACHE_HOME"
GODOT="$ROOT/toolchain/Godot_v4.3-stable_linux.x86_64"
if [ "$VERSION" = 4.8 ];then GODOT=/opt/godot/4.8/Godot_v4.8-stable_linux.x86_64;fi
timeout 480 "$GODOT" --path "$PROJECT" --rendering-method gl_compatibility --audio-driver Dummy --resolution 960x540 --position 0,0 --script "$ROOT/gameplay-capture/render_benchmark.gd" > "$OUT/bench.log" 2>&1
grep -E 'OpenGL|RENDER_BENCH|SCRIPT ERROR|Parse Error' "$OUT/bench.log" | head -25
