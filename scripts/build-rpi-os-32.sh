#!/usr/bin/env sh
set -eu

PROFILE="${1:-ultimate}"
CACHE_DIR="${CACHE_DIR:-$PWD/.cache/malina}"
OUT_DIR="${OUT_DIR:-$PWD/output}"
PKG_DIR="$OUT_DIR/$PROFILE/package"
IMG_OUT_DIR="$OUT_DIR/$PROFILE/rpi32"
DL_DIR="$CACHE_DIR/dl"

# Official Raspberry Pi OS Lite (32-bit, armhf) latest download URL
RPI_OS_32_URL="${RPI_OS_32_URL:-https://downloads.raspberrypi.com/raspios_lite_armhf_latest}"
ARCHIVE_PATH="$DL_DIR/raspios_lite_armhf_latest.img.xz"
RAW_IMG="$IMG_OUT_DIR/malina-server-${PROFILE}-rpi32.img"

if [ ! -d "$PKG_DIR" ]; then
  echo "Package directory not found: $PKG_DIR"
  echo "Run ./scripts/build-profile.sh $PROFILE first."
  exit 1
fi

mkdir -p "$IMG_OUT_DIR" "$DL_DIR"

echo "Downloading 32-bit Raspberry Pi OS Lite image..."
curl -fL --retry 3 --retry-delay 2 -o "$ARCHIVE_PATH" "$RPI_OS_32_URL"

echo "Decompressing 32-bit image to $RAW_IMG ..."
rm -f "$RAW_IMG" "${RAW_IMG}.xz"
xz -dk -c "$ARCHIVE_PATH" > "$RAW_IMG"

# Read partition start sectors (512-byte sectors) from partition table
P1_START_SEC="$(parted -sm "$RAW_IMG" unit s print | awk -F: '/^1:/ {gsub(/s$/, "", $2); print $2}')"
P2_START_SEC="$(parted -sm "$RAW_IMG" unit s print | awk -F: '/^2:/ {gsub(/s$/, "", $2); print $2}')"

if [ -z "$P1_START_SEC" ] || [ -z "$P2_START_SEC" ]; then
  echo "Failed to read partitions from $RAW_IMG"
  exit 1
fi

P1_OFFSET_BYTES="$((P1_START_SEC * 512))"
P2_OFFSET_BYTES="$((P2_START_SEC * 512))"
echo "Partitions: boot offset=${P1_OFFSET_BYTES}B, root offset=${P2_OFFSET_BYTES}B"

STAGE_DIR="$IMG_OUT_DIR/stage"
rm -rf "$STAGE_DIR"
mkdir -p "$STAGE_DIR/malina-server"
cp -rf "$PKG_DIR/." "$STAGE_DIR/malina-server/"

# Create first-boot service inside staged root to install & launch Malina Server
cat > "$STAGE_DIR/malina-firstboot.sh" <<'EOF'
#!/usr/bin/env sh
set -eu

mkdir -p /opt/malina-server
cp -rf /root/malina-stage/malina-server/. /opt/malina-server/
chmod +x /opt/malina-server/scripts/*.sh || true

if [ -f /boot/firmware/server.conf ]; then
  cp -f /boot/firmware/server.conf /boot/server.conf || true
elif [ -f /boot/server.conf ]; then
  cp -f /boot/server.conf /boot/firmware/server.conf 2>/dev/null || true
fi

cat > /etc/systemd/system/malina-server.service <<'UNIT'
[Unit]
Description=Malina Server Service
After=network-online.target
Wants=network-online.target

[Service]
Type=simple
WorkingDirectory=/opt/malina-server
ExecStartPre=/bin/sh -c 'APPLY_NETWORK=1 /opt/malina-server/scripts/apply-network.sh /boot/server.conf || true'
ExecStartPre=/bin/sh -c 'APPLY_DISPLAY=1 /opt/malina-server/scripts/apply-display.sh /boot/server.conf || true'
ExecStart=/bin/sh -c 'if [ -f /opt/malina-server/webui/server.py ]; then python3 /opt/malina-server/webui/server.py & fi; exec /bin/sh /opt/malina-server/scripts/bot-runner.sh /boot/server.conf'
Restart=always
RestartSec=5

[Install]
WantedBy=multi-user.target
UNIT

systemctl daemon-reload || true
systemctl enable malina-server.service || true
systemctl disable malina-firstboot.service || true
rm -f /etc/systemd/system/malina-firstboot.service
EOF
chmod +x "$STAGE_DIR/malina-firstboot.sh"

# Inject server.conf into FAT32 boot partition via mcopy
if [ -f "$PKG_DIR/boot/server.conf" ]; then
  mcopy -o -i "${RAW_IMG}@@${P1_OFFSET_BYTES}" "$PKG_DIR/boot/server.conf" ::/server.conf || true
  mcopy -o -i "${RAW_IMG}@@${P1_OFFSET_BYTES}" "$PKG_DIR/boot/server.conf" ::/firmware/server.conf 2>/dev/null || true
fi

# Inject staged payload into ext4 root partition using debugfs (no root mount required)
debugfs -w -R "mkdir /root/malina-stage" "${RAW_IMG}?offset=${P2_OFFSET_BYTES}" >/dev/null
debugfs -w -R "mkdir /root/malina-stage/malina-server" "${RAW_IMG}?offset=${P2_OFFSET_BYTES}" >/dev/null
debugfs -w -R "write $STAGE_DIR/malina-firstboot.sh /root/malina-stage/malina-firstboot.sh" "${RAW_IMG}?offset=${P2_OFFSET_BYTES}" >/dev/null

# Enable one-shot firstboot systemd unit in rootfs
FIRSTBOOT_UNIT="$STAGE_DIR/malina-firstboot.service"
cat > "$FIRSTBOOT_UNIT" <<'UNIT'
[Unit]
Description=Malina Server Firstboot Setup
After=local-fs.target

[Service]
Type=oneshot
ExecStart=/bin/sh /root/malina-stage/malina-firstboot.sh

[Install]
WantedBy=multi-user.target
UNIT
debugfs -w -R "write $FIRSTBOOT_UNIT /etc/systemd/system/malina-firstboot.service" "${RAW_IMG}?offset=${P2_OFFSET_BYTES}" >/dev/null
debugfs -w -R "ln /etc/systemd/system/malina-firstboot.service /etc/systemd/system/multi-user.target.wants/malina-firstboot.service" "${RAW_IMG}?offset=${P2_OFFSET_BYTES}" >/dev/null

rm -rf "$STAGE_DIR"
xz -T0 -9 -k "$RAW_IMG"
ls -lh "$RAW_IMG" "${RAW_IMG}.xz"
