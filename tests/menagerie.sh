#!/bin/sh
# Isolate both the save and the editor from a player's normal profile.
set -eu
cd "$(dirname "$0")/.."
profile="$(mktemp -d)"
trap 'rm -rf -- "$profile"' EXIT
export XDG_DATA_HOME="$profile/data" XDG_CONFIG_HOME="$profile/config" XDG_CACHE_HOME="$profile/cache"
export GREEN_BOSS_TEST=1
mkdir -p "$XDG_DATA_HOME" "$XDG_CONFIG_HOME" "$XDG_CACHE_HOME"
godot --headless --editor --quit
godot --headless --quit-after 600 res://tests/menagerie.tscn >"$profile/log" 2>&1 || { cat "$profile/log"; exit 1; }
cat "$profile/log"
grep -q '^menagerie: .* 0 failures$' "$profile/log"
if grep -Eq 'SCRIPT ERROR|ERROR:|ObjectDB instances|Leaked instance|resources still in use' "$profile/log"; then
    exit 1
fi
