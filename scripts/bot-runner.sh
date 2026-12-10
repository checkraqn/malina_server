#!/usr/bin/env sh
set -eu

BOOT_CONF="${1:-/boot/server.conf}"

. ./scripts/load-boot-config.sh "$BOOT_CONF"

case "${BOT_PLATFORM:-discord}" in
  discord)
    exec python3 ./bot/discord_bot.py
    ;;
  telegram)
    exec python3 ./bot/telegram_bot.py
    ;;
  *)
    echo "Unsupported BOT_PLATFORM: ${BOT_PLATFORM}"
    exit 1
    ;;
esac
