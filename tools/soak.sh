#!/usr/bin/env bash
# Long headless simulation used for stability hunting and history generation.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
GODOT="$ROOT/tools/godot.sh"
SEED="${1:-2024}"
TICKS="${2:-12000}"
PRESET="${3:-medium}"

"$GODOT" --headless --path "$ROOT" --editor --quit >/dev/null 2>&1 || true
"$GODOT" --headless --path "$ROOT" res://tests/HeadlessMain.tscn -- \
  --mode=soak --seed="$SEED" --ticks="$TICKS" --preset="$PRESET" --start=3 --every=1000
