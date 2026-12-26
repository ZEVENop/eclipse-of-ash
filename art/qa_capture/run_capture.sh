#!/bin/bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
export XAUTHORITY="$ROOT/gameplay-capture/Xauthority"
touch "$XAUTHORITY"
xauth -f "$XAUTHORITY" add 127.0.0.1:89 . "$(mcookie)"
/usr/lib/xorg/Xorg :89 -config "$ROOT/gameplay-capture/xorg_capture.conf" -auth "$XAUTHORITY" -nolisten local -nolisten unix -listen tcp -noreset -logfile "$ROOT/gameplay-capture/XorgCapture.log" > "$ROOT/gameplay-capture/xorg-capture-start.log" 2>&1 &
pid=$!; trap 'kill "$pid" 2>/dev/null || true' EXIT
sleep 2
kill -0 "$pid"
export DISPLAY=127.0.0.1:89 LIBGL_ALWAYS_SOFTWARE=1 HOME="$ROOT/toolchain/home" XDG_DATA_HOME="$ROOT/gameplay-capture/data" XDG_CONFIG_HOME="$ROOT/gameplay-capture/config" XDG_CACHE_HOME="$ROOT/gameplay-capture/cache" PROBE_IMAGE="$ROOT/gameplay-capture/probe.png"
mkdir -p "$XDG_DATA_HOME" "$XDG_CONFIG_HOME" "$XDG_CACHE_HOME"
"$ROOT/toolchain/Godot_v4.3-stable_linux.x86_64" --rendering-method gl_compatibility --audio-driver Dummy --resolution 960x540 --position 0,0 "$@"
