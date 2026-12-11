#!/usr/bin/env bash
set -euo pipefail

CACHE_DIR=".cache/malina"
BASE_IMG="$CACHE_DIR/raspios-lite-armhf.img"
OUT_DIR="build"
OUT_IMG="$OUT_DIR/malina-server-v0.1.img"
CONF_SRC="boot/server.conf"

mkdir -p "$OUT_DIR"

if [ ! -f "$BASE_IMG" ]; then
  echo "[ERROR] Missing $BASE_IMG. Run scripts/build-profile.sh first."
  exit 1
fi

echo "[IMAGE] Copying base image to $OUT_IMG..."
cp "$BASE_IMG" "$OUT_IMG"

LOOP_DEV="$(sudo losetup --find --show --partscan "$OUT_IMG")"
BOOT_MNT="/tmp/malina_boot"
ROOT_MNT="/tmp/malina_root"
mkdir -p "$BOOT_MNT" "$ROOT_MNT"

cleanup() {
  set +e
  mountpoint -q "$BOOT_MNT" && sudo umount "$BOOT_MNT"
  mountpoint -q "$ROOT_MNT" && sudo umount "$ROOT_MNT"
  [ -n "${LOOP_DEV:-}" ] && sudo losetup -d "$LOOP_DEV" 2>/dev/null || true
}
trap cleanup EXIT

sudo mount "${LOOP_DEV}p1" "$BOOT_MNT"
sudo mount "${LOOP_DEV}p2" "$ROOT_MNT"

if [ -f "$CONF_SRC" ]; then
  sudo cp "$CONF_SRC" "$BOOT_MNT/server.conf"
  sudo cp "$CONF_SRC" "$ROOT_MNT/boot/server.conf" 2>/dev/null || true
fi

sudo mkdir -p "$ROOT_MNT/opt/malina_server"
[ -d "webui" ] && sudo cp -r webui "$ROOT_MNT/opt/malina_server/"
[ -d "bot" ] && sudo cp -r bot "$ROOT_MNT/opt/malina_server/"

sync

sudo umount "$ROOT_MNT"
sudo umount "$BOOT_MNT"
sudo losetup -d "$LOOP_DEV"
LOOP_DEV=""

cp "$CONF_SRC" "$OUT_DIR/server.conf" 2>/dev/null || true
tar -czf "$OUT_DIR/malina-server-v0.1-firmware.tar.gz" -C "$OUT_DIR" "$(basename "$OUT_IMG")" "server.conf"
echo "[IMAGE] Built: $OUT_DIR/malina-server-v0.1-firmware.tar.gz"
ls -lh "$OUT_DIR"
