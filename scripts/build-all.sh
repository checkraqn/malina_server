#!/usr/bin/env sh
set -eu

PROFILES="lite hdmi hdmi-lan ultimate custom5"

for p in $PROFILES; do
  echo "=== Building profile: $p ==="
  sh ./scripts/build-profile.sh "$p"
done

echo "All 5 profiles processed."
