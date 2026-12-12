#!/bin/sh
# Linux, Godot 4.7. Never write test data to a normal player's save.
set -eu
cd "$(dirname "$0")/.."
profile="$(mktemp -d)"
trap 'rm -rf -- "$profile"' EXIT
export XDG_DATA_HOME="$profile/data" XDG_CONFIG_HOME="$profile/config" XDG_CACHE_HOME="$profile/cache"
export GREEN_CIRCLE_SCOUT_TEST=1
mkdir -p "$XDG_DATA_HOME" "$XDG_CONFIG_HOME" "$XDG_CACHE_HOME"
godot --headless --path . --editor --quit
godot --headless --path . --quit-after 180 res://tests/scout.tscn >"$profile/log" 2>&1 || { cat "$profile/log"; exit 1; }
cat "$profile/log"
grep -q ' 0 failures$' "$profile/log"
! grep -Eq '(SCRIPT ERROR|ERROR:)' "$profile/log"
