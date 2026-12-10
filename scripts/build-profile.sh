#!/usr/bin/env sh
set -eu

PROFILE="${1:-ultimate}"
CACHE_DIR="${CACHE_DIR:-$PWD/.cache/malina}"
OUT_DIR="${OUT_DIR:-$PWD/output}"

case "$PROFILE" in
  lite|hdmi|hdmi-lan|ultimate|custom5)
    ;;
  *)
    echo "Unknown profile: $PROFILE"
    echo "Usage: $0 {lite|hdmi|hdmi-lan|ultimate|custom5}"
    exit 1
    ;;
esac

mkdir -p "$CACHE_DIR/dl" "$CACHE_DIR/ccache" "$OUT_DIR/$PROFILE"

echo "Profile: $PROFILE"
echo "Cache dir: $CACHE_DIR"
echo "Output dir: $OUT_DIR/$PROFILE"
echo "Target board: Raspberry Pi Zero 2 W (512 MB RAM)"
