#!/usr/bin/env bash
# Build firmware for one board+shield combination into <shield>-<board>-build/.
# Called by just: just build [seeeduino_xiao_ble mykeeb_v7a5_left]
#                 just build [mykeeb_v7a5_left-seeeduino_xiao_ble-zmk.uf2]
set -euo pipefail

ROOT="$(cd -- "$(dirname "$0")/.." && pwd -P)"
CONFIG="$ROOT/config"

west_build() {
    local board="$1"
    local shield="$2"

    local build_dir="${ROOT}/zmk-workspace/${shield}-${board}-build"

    (set -x
     cd "${ROOT}/zmk-workspace"
     "${WEST:-west}" build \
        -p auto \
        -d "$build_dir" \
        -s "${ROOT}/zmk-workspace/zmk/app" \
        -b "$board" \
        -- \
        -DZMK_CONFIG="$CONFIG" \
        -DSHIELD="$shield" \
        -DZMK_EXTRA_MODULES="$ROOT" \
        -DZephyr_DIR="${ROOT}/zmk-workspace/zephyr/share/zephyr-package/cmake"
    )
    echo "firmware image: $build_dir/zephyr/zmk.uf2"
}

# Accepts either "<board> <shield>" or a firmware filename
# "<shield>-<board>-*.uf2" / "<shield>-<board>-build" (as produced by CI and
# by west_build), from which board and shield are parsed.
if [[ $# -eq 2 ]]; then
    west_build "$1" "$2"
elif [[ $# -eq 1 ]]; then
    bn="$(basename "$1")"
    IFS=- read -r shield board rest <<<"$bn"
    west_build "$board" "$shield"
else
    echo "usage: $0 BOARD SHIELD | $0 FILE" >&2
    exit 1
fi
