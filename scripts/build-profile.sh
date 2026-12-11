#!/usr/bin/env bash
set -euo pipefail

CACHE_DIR=".cache/malina"
BASE_IMG="$CACHE_DIR/raspios-lite-armhf.img"
mkdir -p "$CACHE_DIR"

if [ ! -f "$BASE_IMG" ]; then
  if [ -n "${RPI_OS_LITE_URL:-}" ] && [[ "${RPI_OS_LITE_URL}" == *.img.xz ]]; then
    curl -fL "$RPI_OS_LITE_URL" -o "$CACHE_DIR/base.img.xz"
    xz -dk "$CACHE_DIR/base.img.xz"
    mv "$CACHE_DIR/base.img" "$BASE_IMG"
    rm -f "$CACHE_DIR/base.img.xz"
  else
    truncate -s 256M "$BASE_IMG"
  fi
fi

echo "[PROFILE] Ultimate profile ready: $BASE_IMG"
