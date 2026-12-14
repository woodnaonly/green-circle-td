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

# New process and profile for the cold resume. Audio stays enabled. A timeout,
# object leak or missing pass line is a failed test even when Godot exits 0.
export XDG_DATA_HOME="$profile/cold"
mkdir -p "$XDG_DATA_HOME"
for mode in retreat resume; do
    godot --headless --path . --quit-after 360 res://tests/checkpoint.tscn -- "$mode" >"$profile/log" 2>&1 || { cat "$profile/log"; exit 1; }
    cat "$profile/log"
    grep -q "^checkpoint $mode: 0 failures$" "$profile/log"
    if grep -Eq 'SCRIPT ERROR|ERROR:|ObjectDB instances|Leaked instance|resources still in use' "$profile/log"; then
        exit 1
    fi
done

# Optional: sh tests/scout.sh route also plays W2–6 before the fixtures.
# Use normal delta for audio shutdown and GUI input. Do not fast-forward.
export XDG_DATA_HOME="$profile/orders"
mkdir -p "$XDG_DATA_HOME"
godot --headless --max-fps 24 --path . --quit-after 15000 res://tests/targeting.tscn -- "${1:-short}" >"$profile/log" 2>&1 || { cat "$profile/log"; exit 1; }
cat "$profile/log"
grep -q '^targeting: 0 failures$' "$profile/log"
if grep -Eq 'SCRIPT ERROR|ERROR:|ObjectDB instances|Leaked instance|resources still in use' "$profile/log"; then
    exit 1
fi
