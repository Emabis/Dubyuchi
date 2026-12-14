#!/bin/sh
set -eu
cd "$(dirname "$0")"
archive=$(mktemp)
stage=$(mktemp -d)
trap 'rm -f "$archive"; rm -rf "$stage"' EXIT
cat asset-pack/assets.tar.xz.?? > "$archive"
if command -v sha256sum >/dev/null; then
  digest=$(sha256sum "$archive")
else
  digest=$(shasum -a 256 "$archive")
fi
if [ "${digest%% *}" != "631c840bdab7109b744a376ce510cc07f5fd94ac91c813356b2cc82c1fc9b978" ]; then
  echo "Incomplete or damaged asset pack. Check all 17 parts." >&2
  exit 1
fi
tar -xkf "$archive" -C "$stage"
cp -Rn "$stage/assets" .
echo "Assets installed. Open project.godot in Godot 4.7."
