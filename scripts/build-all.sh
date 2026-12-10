#!/usr/bin/env sh
set -eu

# Build Ultimate base first so lighter profiles reuse it from cache
sh ./scripts/build-profile.sh ultimate

for p in hdmi-lan hdmi lite custom5; do
  echo "=== Deriving profile from Ultimate cache: $p ==="
  sh ./scripts/build-profile.sh "$p"
done

echo "All 5 profiles processed using Ultimate base cache."
