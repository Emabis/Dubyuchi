#!/bin/sh
set -eu
cd "$(dirname "$0")"
stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT
cat asset-pack/game.tar.xz.?? > "$stage/game.tar.xz"
if command -v sha256sum >/dev/null; then
    sum=$(sha256sum "$stage/game.tar.xz")
else
    sum=$(shasum -a 256 "$stage/game.tar.xz")
fi
if [ "${sum%% *}" != "95e5d1cc1c49a07f042b74dc430705d255718965402dbef554ad29fe72217c41" ]; then
    echo "Invalid game assets. Download the entire current ZIP and try again." >&2
    exit 1
fi
tar -xJf "$stage/game.tar.xz" -C "$stage"
cp -Rn "$stage/assets" .
echo "Assets installed. Open project.godot in Godot 4.7."
