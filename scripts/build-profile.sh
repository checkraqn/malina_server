#!/usr/bin/env sh
set -eu

PROFILE="${1:-ultimate}"
CACHE_DIR="${CACHE_DIR:-$PWD/.cache/malina}"
OUT_DIR="${OUT_DIR:-$PWD/output}"
BASE_CACHE="$CACHE_DIR/base/ultimate"
PKG_DIR="$OUT_DIR/$PROFILE/package"

# Base feature set starts from Ultimate and trims down for lighter profiles
FEAT_HDMI=1
FEAT_LAN=1
FEAT_I2C=1
FEAT_WEBUI=1
FEAT_MINIMAL_LOGS=1

case "$PROFILE" in
  ultimate)
    ;;
  hdmi-lan)
    FEAT_WEBUI=0
    ;;
  hdmi)
    FEAT_LAN=0
    FEAT_WEBUI=0
    ;;
  lite)
    FEAT_HDMI=0
    FEAT_LAN=0
    FEAT_WEBUI=0
    ;;
  custom5)
    FEAT_WEBUI=0
    ;;
  *)
    echo "Unknown profile: $PROFILE"
    echo "Usage: $0 {ultimate|hdmi-lan|hdmi|lite|custom5}"
    exit 1
    ;;
esac

mkdir -p "$CACHE_DIR/dl" "$CACHE_DIR/ccache" "$BASE_CACHE" "$PKG_DIR/boot" "$PKG_DIR/scripts" "$PKG_DIR/bot" "$PKG_DIR/assets"

if [ "$PROFILE" = "ultimate" ]; then
  cat > "$BASE_CACHE/base.env" <<EOF
MALINA_BASE=ultimate
MALINA_STAGE=beta
FEAT_HDMI=1
FEAT_LAN=1
FEAT_I2C=1
FEAT_WEBUI=1
FEAT_MINIMAL_LOGS=1
TARGET_BOARD=raspberrypi02w
EOF
  cp -f "$BASE_CACHE/base.env" "$OUT_DIR/ultimate/profile.env"
  echo "Updated Ultimate base cache at: $BASE_CACHE"
else
  if [ ! -f "$BASE_CACHE/base.env" ]; then
    echo "Ultimate base cache not found, building base first..."
    sh "$0" ultimate
  fi
  cp -f "$BASE_CACHE/base.env" "$OUT_DIR/$PROFILE/profile.env"
  cat >> "$OUT_DIR/$PROFILE/profile.env" <<EOF
MALINA_PROFILE=$PROFILE
MALINA_STAGE=beta
FEAT_HDMI=$FEAT_HDMI
FEAT_LAN=$FEAT_LAN
FEAT_I2C=$FEAT_I2C
FEAT_WEBUI=$FEAT_WEBUI
FEAT_MINIMAL_LOGS=$FEAT_MINIMAL_LOGS
EOF
  echo "Derived '$PROFILE' from cached Ultimate base (no full rebuild)."
fi

# Assemble profile payload from repo files and trim disabled features
cp -f ./boot/server.conf "$PKG_DIR/boot/server.conf"
cp -f ./scripts/load-boot-config.sh ./scripts/bot-runner.sh ./scripts/apply-network.sh ./scripts/apply-display.sh "$PKG_DIR/scripts/"
cp -f ./bot/discord_bot.py ./bot/telegram_bot.py "$PKG_DIR/bot/"

if [ -f "./assets/malina-server-beta.png" ]; then
  cp -f ./assets/malina-server-beta.png "$PKG_DIR/assets/malina-server-beta.png"
fi

cat > "$PKG_DIR/BETA_LOGO.txt" <<EOF
MALINA SERVER - BETA
Logo file: assets/malina-server-beta.png
EOF

if [ "$FEAT_HDMI" = "0" ]; then
  sed -i 's/^HDMI_ENABLED=.*/HDMI_ENABLED=0/' "$PKG_DIR/boot/server.conf"
fi

if [ "$FEAT_WEBUI" = "1" ] && [ -d "./webui" ]; then
  mkdir -p "$PKG_DIR/webui"
  cp -rf ./webui/. "$PKG_DIR/webui/"
fi

echo "Profile: $PROFILE (BETA, HDMI=$FEAT_HDMI, LAN=$FEAT_LAN, I2C=$FEAT_I2C, WEBUI=$FEAT_WEBUI, MINIMAL_LOGS=$FEAT_MINIMAL_LOGS)"
echo "Package dir: $PKG_DIR"
