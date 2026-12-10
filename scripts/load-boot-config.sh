#!/usr/bin/env sh
set -eu

BOOT_CONF="${1:-/boot/server.conf}"

if [ ! -f "$BOOT_CONF" ] && [ -f "./boot/server.conf" ]; then
  BOOT_CONF="./boot/server.conf"
fi

if [ ! -f "$BOOT_CONF" ]; then
  echo "Boot config not found: $BOOT_CONF"
  exit 1
fi

set -a
. "$BOOT_CONF"
set +a

export BOT_PLATFORM BOT_TOKEN BOT_PREFIX
export HDMI_ENABLED HDMI_MODE I2C_DISPLAY_ENABLED
export NET_MODE NET_IFACE STATIC_IP STATIC_NETMASK STATIC_GATEWAY STATIC_DNS DHCP_START DHCP_END
export MINIMAL_LOGS WEBUI_ENABLED WEBUI_PORT WEBUI_USER WEBUI_PASS

echo "Loaded config from: $BOOT_CONF (platform=${BOT_PLATFORM:-discord}, hdmi=${HDMI_ENABLED:-1})"
