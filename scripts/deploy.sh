#!/usr/bin/env bash
set -euo pipefail

CONF="/boot/server.conf"
TARGET_DIR="/opt/malina-server"

[ -f "$CONF" ] && source "$CONF"

mkdir -p "$TARGET_DIR/bot" "$TARGET_DIR/webui" "$TARGET_DIR/scripts"

[ -d bot ] && cp -r bot/* "$TARGET_DIR/bot/"
[ -d webui ] && cp -r webui/* "$TARGET_DIR/webui/"
[ -d scripts ] && cp -r scripts/* "$TARGET_DIR/scripts/"

echo "[DEPLOY] Malina Server v0.1 files synced to $TARGET_DIR (profile=${PROFILE:-ULTIMATE})"
