#!/usr/bin/env bash
# Genesis bootstrap: install the pinned, official Godot 4.3-stable binary.
set -euo pipefail

GODOT_VERSION="4.3-stable"
GODOT_ENGINE="4.3.stable.official.77dcf97d8"
ARCH="$(uname -m)"
OS="$(uname -s)"
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TOOLS_DIR="${TOOLS_DIR:-$ROOT/.tools}"

LINUX_X86_64_SHA512="fd52bb4ba8acc30ca5accd1c566d470ad7282f891ccc0995dfafabcf92bcf76280ce182bf9d80ebd885f3ed2165d01e1fc3f2928436b15498dfbd98656c2a45a"

case "$OS" in
  Linux)
    if [ "$ARCH" != "x86_64" ]; then
      echo "Only x86_64 Linux binaries are automated by this script." >&2
      echo "Download a $GODOT_VERSION build for $ARCH from https://godotengine.org/download" >&2
      exit 1
    fi
    ASSET="Godot_v${GODOT_VERSION}_linux.x86_64.zip"
    EXPECTED_SHA512="$LINUX_X86_64_SHA512"
    BIN_NAME="Godot_v${GODOT_VERSION}_linux.x86_64"
    ;;
  Darwin)
    ASSET="Godot_v${GODOT_VERSION}_macos.universal.zip"
    EXPECTED_SHA512=""
    BIN_NAME="Godot.app/Contents/MacOS/Godot"
    ;;
  *)
    echo "This script automates Linux and macOS. On Windows download:" >&2
    echo "  https://github.com/godotengine/godot/releases/download/${GODOT_VERSION}/Godot_v${GODOT_VERSION}_win64.exe.zip" >&2
    exit 1
    ;;
esac

mkdir -p "$TOOLS_DIR"
cd "$TOOLS_DIR"

if [ -x "$TOOLS_DIR/$BIN_NAME" ]; then
  echo "Godot already present: $TOOLS_DIR/$BIN_NAME"
  "$TOOLS_DIR/$BIN_NAME" --headless --version || true
  exit 0
fi

URL="https://github.com/godotengine/godot/releases/download/${GODOT_VERSION}/${ASSET}"
echo "Downloading $URL"
if command -v curl >/dev/null 2>&1; then
  curl -L --fail --retry 3 -o "$ASSET" "$URL"
elif command -v wget >/dev/null 2>&1; then
  wget -O "$ASSET" "$URL"
elif command -v python3 >/dev/null 2>&1; then
  python3 - "$URL" "$ASSET" <<'PY'
import sys, urllib.request
urllib.request.urlretrieve(sys.argv[1], sys.argv[2])
PY
else
  echo "Need curl, wget or python3 to download Godot." >&2
  exit 1
fi

if [ -n "$EXPECTED_SHA512" ]; then
  if command -v sha512sum >/dev/null 2>&1; then
    ACTUAL="$(sha512sum "$ASSET" | awk '{print $1}')"
  else
    ACTUAL="$(shasum -a 512 "$ASSET" | awk '{print $1}')"
  fi
  if [ "$ACTUAL" != "$EXPECTED_SHA512" ]; then
    echo "Checksum mismatch for $ASSET" >&2
    echo "  expected $EXPECTED_SHA512" >&2
    echo "  actual   $ACTUAL" >&2
    rm -f "$ASSET"
    exit 1
  fi
  echo "Checksum verified against the published SHA512-SUMS.txt."
fi

if command -v unzip >/dev/null 2>&1; then
  unzip -q -o "$ASSET"
else
  python3 - "$ASSET" <<'PY'
import sys, zipfile
zipfile.ZipFile(sys.argv[1]).extractall(".")
PY
fi

if [ -f "$BIN_NAME" ]; then
  chmod +x "$BIN_NAME"
fi

echo "Installed: $TOOLS_DIR/$BIN_NAME"
"$TOOLS_DIR/$BIN_NAME" --headless --version
echo ""
echo "Engine pinned to $GODOT_ENGINE. Binaries live in .tools/ and are never committed."
