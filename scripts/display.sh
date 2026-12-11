#!/usr/bin/env bash
set -euo pipefail

CONF="/boot/server.conf"
[ -f "$CONF" ] && source "$CONF"

if [ "${PROFILE:-ULTIMATE}" = "LITE" ]; then
  echo "[DISPLAY] Locked in LITE profile"
  exit 0
fi

echo "[DISPLAY] I2C_DISPLAY=${I2C_DISPLAY:-off}, BOARD_LED=${BOARD_LED:-ON}"
