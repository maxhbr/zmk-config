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
            # resolve to the real device node: the by-label symlink dies as
            # soon as the bootloader reboots the board
            mnt="$(findmnt -nr -o target -S "$dev")"
            real_dev="$(findmnt -nr -o source -S "$dev")"
            cp "$firmware" "$mnt"
        )
        sync
        # best-effort unmount: the UF2 bootloader reboots the board the
        # moment the copy completes, so the device is usually already gone
        udisksctl unmount -b "$real_dev" 2>/dev/null ||
            echo "note: device already detached (board rebooted), nothing to unmount"
        break
    fi
done
