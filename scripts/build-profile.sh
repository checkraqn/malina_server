#!/usr/bin/env sh
set -eu

PROFILE="${1:-ultimate}"
CACHE_DIR="${CACHE_DIR:-$PWD/.cache/malina}"
OUT_DIR="${OUT_DIR:-$PWD/output}"
BASE_CACHE="$CACHE_DIR/base/ultimate"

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

mkdir -p "$CACHE_DIR/dl" "$CACHE_DIR/ccache" "$BASE_CACHE" "$OUT_DIR/$PROFILE"

if [ "$PROFILE" = "ultimate" ]; then
  # Build / refresh Ultimate base cache once
  cat > "$BASE_CACHE/base.env" <<EOF
MALINA_BASE=ultimate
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
  # Reuse cached Ultimate base and strip disabled features
  if [ ! -f "$BASE_CACHE/base.env" ]; then
    echo "Ultimate base cache not found, building base first..."
    sh "$0" ultimate
  fi
  cp -f "$BASE_CACHE/base.env" "$OUT_DIR/$PROFILE/profile.env"
  cat >> "$OUT_DIR/$PROFILE/profile.env" <<EOF
MALINA_PROFILE=$PROFILE
FEAT_HDMI=$FEAT_HDMI
FEAT_LAN=$FEAT_LAN
FEAT_I2C=$FEAT_I2C
FEAT_WEBUI=$FEAT_WEBUI
FEAT_MINIMAL_LOGS=$FEAT_MINIMAL_LOGS
EOF
  echo "Derived '$PROFILE' from cached Ultimate base (no full rebuild)."
fi

echo "Profile: $PROFILE (HDMI=$FEAT_HDMI, LAN=$FEAT_LAN, I2C=$FEAT_I2C, WEBUI=$FEAT_WEBUI, MINIMAL_LOGS=$FEAT_MINIMAL_LOGS)"
echo "Cache dir: $CACHE_DIR"
echo "Output dir: $OUT_DIR/$PROFILE"
