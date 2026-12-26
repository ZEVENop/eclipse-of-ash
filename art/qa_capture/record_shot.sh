#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SHOT="${1:?shot}"
FPS="${GAMEPLAY_FPS:-30}"
SIZE="${GAMEPLAY_SIZE:-1280x720}"
export GAMEPLAY_FPS="$FPS" GAMEPLAY_SIZE="$SIZE"
PROJECT="${2:-$ROOT/v22work/Eclipse-Blade}"
OUT="$ROOT/gameplay-capture/recordings/$SHOT"
mkdir -p "$OUT"
export XAUTHORITY="$OUT/Xauthority"
touch "$XAUTHORITY"
NUMBER="${CAPTURE_DISPLAY:-89}"
xauth -f "$XAUTHORITY" add "127.0.0.1:$NUMBER" . "$(mcookie)"
/usr/lib/xorg/Xorg ":$NUMBER" -config "$ROOT/gameplay-capture/xorg_capture.conf" -auth "$XAUTHORITY" -nolisten local -nolisten unix -listen tcp -noreset -logfile "$OUT/Xorg.log" > "$OUT/xorg-start.log" 2>&1 &
pid=$!;trap 'kill "$pid" 2>/dev/null || true' EXIT
sleep 2;kill -0 "$pid"
export DISPLAY="127.0.0.1:$NUMBER" LIBGL_ALWAYS_SOFTWARE=1 HOME="$OUT/home" XDG_DATA_HOME="$OUT/home/data" XDG_CONFIG_HOME="$OUT/home/config" XDG_CACHE_HOME="$OUT/home/cache" GAMEPLAY_SHOT="$SHOT"
mkdir -p "$HOME" "$XDG_DATA_HOME" "$XDG_CONFIG_HOME" "$XDG_CACHE_HOME"
# MovieWriter records actual game video + engine mixer WAV/PCM at fixed
# simulation speed. It is deliberately not a hardware framerate benchmark.
timeout 900 "$ROOT/toolchain/Godot_v4.3-stable_linux.x86_64" --path "$PROJECT" --rendering-method gl_compatibility --audio-driver Dummy --resolution "$SIZE" --position 0,0 --fixed-fps "$FPS" --write-movie "$OUT/raw.avi" --script "$PROJECT/tests/gameplay_record_v22.gd" > "$OUT/log.txt" 2>&1
grep -E 'GAMEPLAY22|MovieWriter|SCRIPT ERROR|Parse Error' "$OUT/log.txt" | tail -20
ffprobe -v error -show_entries format=duration,size:stream=codec_type,codec_name,avg_frame_rate,width,height "$OUT/raw.avi" > "$OUT/probe.txt"
