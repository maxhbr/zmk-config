#!/usr/bin/env bash
# Copy a firmware image onto a board in UF2 bootloader mode.
# Called by just: just flash <file-or-build-dir>
#
# Waits for a USB mass-storage device with the given label (default
# XIAO-SENSE, the Seeeduino XIAO BLE bootloader), mounts it via udisksctl
# and copies the UF2 file. Enter bootloader mode on the board first
# (double-press reset on the XIAO BLE).
#
# The firmware argument may be:
#   - a .uf2 file
#   - a west build directory (then <dir>/zephyr/zmk.uf2 is used)
set -euo pipefail

label="${XIAO_LABEL:-XIAO-SENSE}"
dev="/dev/disk/by-label/$label"

if [[ $# -ne 1 ]]; then
    echo "usage: $0 <file.uf2 or build-dir>" >&2
    exit 1
fi
firmware="$1"

if [[ -d "$firmware" ]]; then
    if [[ -f "$firmware/zephyr/zmk.uf2" ]]; then
        firmware="$firmware/zephyr/zmk.uf2"
    fi
fi
if [[ ! -f "$firmware" ]]; then
    echo "error: firmware file '$firmware' not found" >&2
    exit 1
fi

echo "waiting for $dev"
while sleep 1; do
    if [[ -e "$dev" ]]; then
        sleep 1
        (
            set -x
            udisksctl mount -b "$dev"
            mnt="$(findmnt -nr -o target -S "$dev")"
            cp "$firmware" "$mnt"
        )
        sync
        # no unmount needed: once the copy completes, the UF2 bootloader
        # reboots the board and the drive vanishes on its own
        break
    fi
done
