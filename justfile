# zmk-config tasks (https://github.com/casey/just)
#
# The repo root is a Zephyr module (zephyr/module.yml), so builds run in a
# separate west workspace (zmk-workspace/, gitignored) just like CI:
#
#   just init    once after cloning: set up zmk-workspace/
#   just update  after changing config/west.yml pins
#   just build   build one board+shield combo (or by firmware filename)
#   just download  fetch firmware from the latest successful CI run
#   just flash   copy an image onto a board in bootloader mode
#
# Example workflow:
#   just init
#   just build seeeduino_xiao_ble mykeeb_v7a5_left
#   just flash zmk-workspace/mykeeb_v7a5_left-seeeduino_xiao_ble-build

default:
    @just --list

# Set up the west workspace (zmk-workspace/) like CI: copy config/ in,
# west init -l, west update, west zephyr-export.
# Run once after cloning.
init:
    #!/usr/bin/env bash
    set -euo pipefail
    ws="{{ justfile_directory() }}/zmk-workspace"
    mkdir -p "$ws/config"
    cp -R "{{ justfile_directory() }}/config/." "$ws/config/"
    cd "$ws"
    "${WEST:-west}" init -l ./config
    "${WEST:-west}" update
    "${WEST:-west}" zephyr-export

# Refresh config/ inside the workspace and run west update.
# Run after changing pins in config/west.yml.
update:
    #!/usr/bin/env bash
    set -euo pipefail
    cp -R "{{ justfile_directory() }}/config/." "{{ justfile_directory() }}/zmk-workspace/config/"
    cd "{{ justfile_directory() }}/zmk-workspace"
    "${WEST:-west}" update

# Build one firmware image. Accepts either:
#   just build seeeduino_xiao_ble mykeeb_v7a5_left   (board + shield)
#   just build mykeeb_v7a5_left-seeeduino_xiao_ble-zmk.uf2
#     (a single firmware/build-dir name; shield and board are parsed from
#      the <shield>-<board>-... pattern produced by CI and by just build)
#
# The image lands in zmk-workspace/<shield>-<board>-build/zephyr/zmk.uf2.
build *args:
    #!/usr/bin/env bash
    set -euo pipefail
    scripts/build.sh {{ args }}

# Download the firmware artifact of the latest successful GitHub Actions
# run into firmware/<timestamp>/ and symlink the images into firmware/.
# Requires the gh CLI.
download:
    scripts/download.sh

# Copy a firmware image onto a board in UF2 bootloader mode.
# Waits for the XIAO-SENSE bootloader USB drive, so put one half into
# bootloader mode first (double-press its reset button).
#
# Usage:
# - just flash FILE_OR_BUILD_DIR            (flash the given image)
# - just flash --download FILENAME.uf2       (download from CI, then flash)
# - just flash --build FILENAME.uf2          (rebuild from source, then flash)
flash *args:
    #!/usr/bin/env bash
    set -euo pipefail
    mode=""
    file=""
    for arg in {{ args }}; do
        case "$arg" in
            --download|--build) mode="$arg" ;;
            *) file="$arg" ;;
        esac
    done
    if [[ -z "$file" ]]; then
        echo "usage: just flash [--download|--build] FILE" >&2
        exit 1
    fi
    case "$mode" in
        --download)
            # download.sh symlinks every artifact file by basename into
            # firmware/, so resolve via the symlink regardless of how deep
            # gh run download nested the artifact
            scripts/download.sh
            file="firmware/$(basename "$file")"
            ;;
        --build)
            scripts/build.sh "$file"
            IFS=- read -r shield board rest <<<"$(basename "$file")"
            file="zmk-workspace/${shield}-${board}-build"
            ;;
    esac
    scripts/flash.sh "$file"
