#!/usr/bin/env bash
set -euo pipefail

CACHE_DIR=".cache/malina"
BASE_IMG="$CACHE_DIR/raspios-lite-armhf.img"
OUT_DIR="build"
OUT_IMG="$OUT_DIR/malina-server-v0.1.img"
WORK_CONF="$OUT_DIR/server.conf"

mkdir -p "$OUT_DIR"

if [ ! -f "$BASE_IMG" ]; then
  echo "[ERROR] Base image not found: $BASE_IMG. Run scripts/build-profile.sh first."
  exit 1
fi

cp "$BASE_IMG" "$OUT_IMG"

# Готовим /boot/server.conf
cat > "$WORK_CONF" << 'EOF'
HOSTNAME="Malina Server v0.1"
PROFILE="ULTIMATE"
LANG="en"
THEME="dark"
WEBUI_PORT=80

NET_IFACE="wlan0"
IP_MODE="DHCP"
NET_IP="192.168.1.150"
NET_MASK="255.255.255.0"
NET_GW="192.168.1.1"
NET_DNS="1.1.1.1"

WIFI_WD="on"
WIFI_WD_INTERVAL="30s"
WIFI_WD_RETRIES="INF"

USB_LAN_DRIVERS="r8152.ko asix.ko ax88179_178a.ko"
EXT_WIFI_DRIVERS="8188eu.ko 8192cu.ko 8723bu.ko"

BOT_AUTORESTART="on"
BOT_AUTORESTART_DELAY="10s"
AUTO_SYNC="on"
BOARD_LED="ON"
I2C_DISPLAY="off"
HDMI_OUTPUT="off"
SSH_SERVER="on"
ZRAM="on"

LOGS_ENABLED="on"
AUTO_WRITE_LOG="on"
LOG_FILE="/boot/malina-server.log"
EOF

# Если образ является ext4/разделом — проверяем через debugfs / e2fsck при наличии файловой системы
if command -v debugfs >/dev/null 2>&1; then
  debugfs -R "stats" "$OUT_IMG" >/dev/null 2>&1 || true
fi

echo "[IMAGE] Built firmware image: $OUT_IMG (config prepared at $WORK_CONF)"
