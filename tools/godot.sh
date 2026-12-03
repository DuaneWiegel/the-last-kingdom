#!/usr/bin/env bash
# Resolve the pinned Godot binary, bootstrapping it when missing.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
if [ -n "${GODOT_BIN:-}" ]; then
  exec "$GODOT_BIN" "$@"
fi
BIN="$ROOT/.tools/Godot_v4.3-stable_linux.x86_64"
if [ ! -x "$BIN" ]; then
  "$ROOT/tools/bootstrap.sh" >/dev/null
fi
exec "$BIN" "$@"
