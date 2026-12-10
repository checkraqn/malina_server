#!/usr/bin/env sh
set -eu

CACHE_DIR="${CACHE_DIR:-$PWD/.cache/malina}"
OUT_DIR="${OUT_DIR:-$PWD/output}"
BETA_DIR="$OUT_DIR/ultimate-beta"

sh ./scripts/build-profile.sh ultimate

mkdir -p "$BETA_DIR"
cp -rf "$OUT_DIR/ultimate/." "$BETA_DIR/"

cat > "$BETA_DIR/BETA.txt" <<EOF
MALINA_RELEASE_STAGE=beta
MALINA_PROFILE=ultimate
TARGET_BOARD=raspberrypi02w
EOF

echo "Ultimate beta package ready at: $BETA_DIR"
