#!/usr/bin/env sh
set -eu

PROFILE="${1:-ultimate}"
OUT_DIR="${OUT_DIR:-$PWD/output}"
PKG_DIR="$OUT_DIR/$PROFILE/package"
IMG_DIR="$OUT_DIR/$PROFILE/img"
IMG_FILE="$IMG_DIR/malina-server-${PROFILE}-test.img"
BOOT_IMG="$IMG_DIR/boot.fat"
ROOT_IMG="$IMG_DIR/root.ext4"

if [ ! -d "$PKG_DIR" ]; then
  echo "Package directory not found: $PKG_DIR"
  echo "Run ./scripts/build-profile.sh $PROFILE first."
  exit 1
fi

mkdir -p "$IMG_DIR"
rm -f "$IMG_FILE" "${IMG_FILE}.gz" "$BOOT_IMG" "$ROOT_IMG"

# Partition layout (128 MiB total):
# p1: 1 MiB .. 33 MiB (32 MiB = 65536 sectors of 512B) -> FAT32 boot
# p2: 33 MiB .. 128 MiB (95 MiB = 194560 sectors of 512B) -> ext4 root
BOOT_OFFSET_MIB=1
BOOT_SIZE_MIB=32
ROOT_OFFSET_MIB=33
ROOT_SIZE_MIB=95

truncate -s 128M "$IMG_FILE"
parted -s "$IMG_FILE" mklabel msdos
parted -s "$IMG_FILE" mkpart primary fat32 "${BOOT_OFFSET_MIB}MiB" "$((BOOT_OFFSET_MIB + BOOT_SIZE_MIB))MiB"
parted -s "$IMG_FILE" mkpart primary ext4 "${ROOT_OFFSET_MIB}MiB" 100%

# Build FAT32 boot image and copy files via mtools (no mount needed)
BOOT_STAGE="$IMG_DIR/stage_boot"
ROOT_STAGE="$IMG_DIR/stage_root"
rm -rf "$BOOT_STAGE" "$ROOT_STAGE"
mkdir -p "$BOOT_STAGE" "$ROOT_STAGE/opt/malina-server"

if [ -f "$PKG_DIR/boot/server.conf" ]; then
  cp -f "$PKG_DIR/boot/server.conf" "$BOOT_STAGE/server.conf"
fi
cat > "$BOOT_STAGE/TEST_IMAGE_README.txt" <<EOF
Malina Server Test Image (BETA)
Profile: $PROFILE
Note: Lightweight test partition image (FAT32 + ext4) packed without loop mount.
EOF

truncate -s "${BOOT_SIZE_MIB}M" "$BOOT_IMG"
mkfs.vfat -F 32 -n MALINA_BOOT "$BOOT_IMG" >/dev/null
mcopy -i "$BOOT_IMG" -s "$BOOT_STAGE"/* ::/

# Build ext4 root image directly from directory via mkfs.ext4 -d (no mount needed)
cp -rf "$PKG_DIR/." "$ROOT_STAGE/opt/malina-server/"
truncate -s "${ROOT_SIZE_MIB}M" "$ROOT_IMG"
mkfs.ext4 -F -L malina_root -d "$ROOT_STAGE" "$ROOT_IMG" >/dev/null

# Inject partition images into the raw .img at their exact byte offsets
dd if="$BOOT_IMG" of="$IMG_FILE" bs=1M seek="$BOOT_OFFSET_MIB" conv=notrunc status=none
dd if="$ROOT_IMG" of="$IMG_FILE" bs=1M seek="$ROOT_OFFSET_MIB" conv=notrunc status=none

rm -rf "$BOOT_STAGE" "$ROOT_STAGE" "$BOOT_IMG" "$ROOT_IMG"

gzip -9 -k "$IMG_FILE"
ls -lh "$IMG_FILE" "${IMG_FILE}.gz"
