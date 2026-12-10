#!/usr/bin/env sh
set -eu

PROFILE="${1:-ultimate}"
OUT_DIR="${OUT_DIR:-$PWD/output}"
PKG_DIR="$OUT_DIR/$PROFILE/package"
IMG_DIR="$OUT_DIR/$PROFILE/img"
IMG_FILE="$IMG_DIR/malina-server-${PROFILE}-test.img"

if [ ! -d "$PKG_DIR" ]; then
  echo "Package directory not found: $PKG_DIR"
  echo "Run ./scripts/build-profile.sh $PROFILE first."
  exit 1
fi

mkdir -p "$IMG_DIR"

# Create a compact test image (128 MB: 32 MB FAT32 boot + 96 MB ext4 root)
rm -f "$IMG_FILE" "${IMG_FILE}.gz"
truncate -s 128M "$IMG_FILE"

parted -s "$IMG_FILE" mklabel msdos
parted -s "$IMG_FILE" mkpart primary fat32 1MiB 33MiB
parted -s "$IMG_FILE" mkpart primary ext4 33MiB 100%

LOOP_DEV=""
cleanup() {
  set +e
  if [ -n "${LOOP_DEV:-}" ]; then
    umount "$IMG_DIR/mnt/root" 2>/dev/null || true
    umount "$IMG_DIR/mnt/boot" 2>/dev/null || true
    losetup -d "$LOOP_DEV" 2>/dev/null || true
  fi
}
trap cleanup EXIT

LOOP_DEV="$(losetup --find --show --partscan "$IMG_FILE")"
BOOT_PART="${LOOP_DEV}p1"
ROOT_PART="${LOOP_DEV}p2"

# Fallback partition device nodes if loop partitions didn't auto-appear
if [ ! -e "$BOOT_PART" ] || [ ! -e "$ROOT_PART" ]; then
  partprobe "$LOOP_DEV" 2>/dev/null || true
  sleep 1
fi

mkfs.vfat -F 32 -n MALINA_BOOT "$BOOT_PART" >/dev/null
mkfs.ext4 -F -L malina_root "$ROOT_PART" >/dev/null

mkdir -p "$IMG_DIR/mnt/boot" "$IMG_DIR/mnt/root"
mount "$BOOT_PART" "$IMG_DIR/mnt/boot"
mount "$ROOT_PART" "$IMG_DIR/mnt/root"

# Copy boot config and package payload
if [ -f "$PKG_DIR/boot/server.conf" ]; then
  cp -f "$PKG_DIR/boot/server.conf" "$IMG_DIR/mnt/boot/server.conf"
fi
mkdir -p "$IMG_DIR/mnt/root/opt/malina-server"
cp -rf "$PKG_DIR/." "$IMG_DIR/mnt/root/opt/malina-server/"

cat > "$IMG_DIR/mnt/boot/TEST_IMAGE_README.txt" <<EOF
Malina Server Test Image (BETA)
Profile: $PROFILE
Note: This is a lightweight test partition image (FAT32 + ext4) with Malina Server files.
It does not yet include a full Raspberry Pi bootloader/kernel unless flashed into a base OS image.
EOF

sync
umount "$IMG_DIR/mnt/root"
umount "$IMG_DIR/mnt/boot"
losetup -d "$LOOP_DEV"
LOOP_DEV=""

gzip -9 -k "$IMG_FILE"
ls -lh "$IMG_FILE" "${IMG_FILE}.gz"
