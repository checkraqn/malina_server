#!/usr/bin/env sh
set -eu

BOOT_CONF="${1:-/boot/server.conf}"

if [ -f "./scripts/load-boot-config.sh" ]; then
  . ./scripts/load-boot-config.sh "$BOOT_CONF"
elif [ -f "$BOOT_CONF" ]; then
  set -a
  . "$BOOT_CONF"
  set +a
fi

HDMI_EN="${HDMI_ENABLED:-1}"
HDMI_RES="${HDMI_MODE:-640x480}"
I2C_EN="${I2C_DISPLAY_ENABLED:-1}"
APPLY="${APPLY_DISPLAY:-0}"

echo "Display setup: HDMI=$HDMI_EN ($HDMI_RES), I2C=$I2C_EN, apply=$APPLY"

if [ "$APPLY" = "1" ]; then
  if command -v tvservice >/dev/null 2>&1; then
    if [ "$HDMI_EN" = "1" ]; then
      tvservice -e "CEA 4 HDMI" >/dev/null 2>&1 || tvservice -p >/dev/null 2>&1 || true
    else
      tvservice -o >/dev/null 2>&1 || true
    fi
  fi
  if [ "$I2C_EN" = "1" ]; then
    modprobe i2c-dev >/dev/null 2>&1 || true
  fi
fi
