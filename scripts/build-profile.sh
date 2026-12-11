#!/usr/bin/env bash
set -euo pipefail

CACHE_DIR=".cache/malina"
BASE_IMG="$CACHE_DIR/raspios-lite-armhf.img"
DEFAULT_URL="https://downloads.raspberrypi.com/raspios_lite_armhf/images/raspios_lite_armhf-2024-11-19/2024-11-19-raspios-bookworm-armhf-lite.img.xz"
IMG_URL="${RPI_OS_LITE_URL:-$DEFAULT_URL}"

mkdir -p "$CACHE_DIR"

if [ ! -f "$BASE_IMG" ]; then
  echo "[PROFILE] Downloading base image from: $IMG_URL"
  curl -fL --retry 3 --retry-delay 5 "$IMG_URL" -o "$CACHE_DIR/base.img.xz"
  xz -df "$CACHE_DIR/base.img.xz"
  mv "$CACHE_DIR/base.img" "$BASE_IMG"
fi

echo "[PROFILE] Base image ready: $BASE_IMG"
ls -lh "$BASE_IMG"
