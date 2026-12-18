#!/usr/bin/env bash
# Download the firmware artifacts of the latest successful GitHub Actions run.
# Called by just: just download
#
# Requires the gh CLI. Polls the newest run until it has concluded; fails if
# that conclusion is not "success". Artifacts are unpacked into
# firmware/<timestamp>/ and symlinked into firmware/ by basename.
set -euo pipefail

ROOT="$(cd -- "$(dirname "$0")/.." && pwd -P)"
FIRMWARE="$ROOT/firmware"

wait_for_github_success() {
    gh run list --limit 1
    local conclusion
    conclusion="$(gh run list --limit 1 --json conclusion --jq '.[].conclusion')"
    echo "last action run: ${conclusion}"
    if [[ -z "$conclusion" ]]; then
        sleep 10
        wait_for_github_success
    elif [[ "$conclusion" != "success" ]]; then
        echo "error: latest run did not succeed" >&2
        exit 1
    fi
    echo
}

download_firmware() {
    wait_for_github_success

    local date_dir
    date_dir="$FIRMWARE/$(date "+%F_%H-%M-%S")"
    mkdir -p "$date_dir"
    cd "$date_dir"
    gh run download --pattern firmware

    cd "$FIRMWARE"
    find "$(realpath --relative-to="$FIRMWARE" "$date_dir")" -type f |
        while read -r output; do
            local bn
            bn="$(basename "$output")"
            echo "get $bn"
            if [[ -L "$bn" || -e "$bn" ]]; then
                rm "$bn"
            fi
            ln -s "$output" "$bn"
        done
}

download_firmware
