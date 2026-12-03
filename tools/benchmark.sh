#!/usr/bin/env bash
# Scaling benchmark: reports milliseconds per simulated tick as population grows.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
GODOT="$ROOT/tools/godot.sh"
SEED="${1:-7}"
TICKS="${2:-9000}"

"$GODOT" --headless --path "$ROOT" --editor --quit >/dev/null 2>&1 || true
"$GODOT" --headless --path "$ROOT" res://tests/HeadlessMain.tscn -- --mode=bench --seed="$SEED" --ticks="$TICKS" --start=3
