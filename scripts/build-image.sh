#!/usr/bin/env bash
set -euo pipefail

CACHE_DIR=".cache/malina"
BASE_IMG="$CACHE_DIR/raspios-lite-armhf.img"
OUT_DIR="build"
OUT_IMG="$OUT_DIR/malina-server-v0.1.img"
CONF_OUT="$OUT_DIR/server.conf"

mkdir -p "$OUT_DIR"

if [ ! -f "$BASE_IMG" ]; then
  echo "[ERROR] Missing $BASE_IMG. Run scripts/build-profile.sh first."
  exit 1
fi

cp "$BASE_IMG" "$OUT_IMG"
cp /boot/server.conf "$CONF_OUT" 2>/dev/null || cat > "$CONF_OUT" << 'EOF'
HOSTNAME="Malina Server v0.1"
PROFILE="ULTIMATE"
LANG="en"
THEME="dark"
WEBUI_PORT=80
AUTO_SYNC="on"
EOF

tar -czf "$OUT_DIR/malina-server-v0.1-firmware.tar.gz" -C "$OUT_DIR" "$(basename "$OUT_IMG")" "server.conf"
echo "[IMAGE] Built: $OUT_DIR/malina-server-v0.1-firmware.tar.gz"
