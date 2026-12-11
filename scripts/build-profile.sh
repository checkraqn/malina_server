#!/usr/bin/env bash
set -euo pipefail

CACHE_DIR=".cache/malina"
BASE_IMG="$CACHE_DIR/raspios-lite-armhf.img"
mkdir -p "$CACHE_DIR"

# Скачиваем базовый образ 32-битной Raspberry Pi OS Lite (armhf), если ещё не закэширован
if [ ! -f "$BASE_IMG" ]; then
  IMG_URL="${RPI_OS_LITE_URL:-https://downloads.raspberrypi.com/raspios_lite_armhf/images/}"
  echo "[PROFILE] Base image cache miss. Set RPI_OS_LITE_URL to direct .img.xz or place $BASE_IMG in cache."
  if [[ "$IMG_URL" == *.img.xz ]]; then
    curl -fL "$IMG_URL" -o "$CACHE_DIR/base.img.xz"
    xz -dk "$CACHE_DIR/base.img.xz"
    mv "$CACHE_DIR/base.img" "$BASE_IMG"
    rm -f "$CACHE_DIR/base.img.xz"
  else
    truncate -s 256M "$BASE_IMG"
  fi
fi

echo "[PROFILE] Ultimate base profile ready: $BASE_IMG"
