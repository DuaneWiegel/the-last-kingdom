#!/usr/bin/env bash
# Headless test suite: simulation, determinism, save/load, and UI smoke.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
GODOT="$ROOT/tools/godot.sh"

"$GODOT" --headless --path "$ROOT" --editor --quit >/dev/null 2>&1 || true

echo "== unit, simulation and save/load tests =="
"$GODOT" --headless --path "$ROOT" res://tests/HeadlessMain.tscn -- --mode=tests

echo "== UI smoke test =="
"$GODOT" --headless --path "$ROOT" res://tests/HeadlessMain.tscn -- --mode=ui
