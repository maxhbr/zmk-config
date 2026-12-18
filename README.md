# zmk-config

Personal [ZMK](https://zmk.dev/) user config for my split keyboards:
[mykeeb v7a5](https://github.com/maxhbr/zmk-stuff/tree/main/mykeeb/rev7)
(Seeeduino XIAO BLE) plus dormant taira / nyx / v7a2 / revxlp / totem
shields.

> **The keyboard itself lives elsewhere.** This repo only holds the ZMK
> firmware configuration: keymaps, shield devicetree, and build setup. The
> physical keyboard — hardware design, PCB, case, and the pinout/matrix
> this firmware targets — is defined in
> **[maxhbr/zmk-stuff](https://github.com/maxhbr/zmk-stuff)** (`mykeeb/rev7`).
> If a key does not type what the keymap art says, check the hardware
> definition there first.

- Firmware pins upstream `zmkfirmware/zmk` at `v0.3.0` (see `config/west.yml`);
  CI builds via the matching reusable workflow (`.github/workflows/build.yml`).
- Boards live in `boards/shields/`, the build matrix in `build.yaml`,
  shared keyboard config in `config/`.
- Tasks are defined in the `justfile` (see `just --list`), with the
  implementing scripts under `scripts/`.
- The keymap expects a **NEO 2.0** layout configured on the host OS — the
  firmware sends standard HID codes at NEO physical positions, so the host
  layout must be NEO for the printed legends to match.

This README covers the day-to-day workflow for **mykeeb v7a5**:
[flashing](#flashing), [pairing](#pairing-bluetooth), and
[recovery](#troubleshooting--recovery).

## Build

### CI (recommended)

Push to GitHub; the *Build ZMK firmware* workflow builds everything in
`build.yaml` and uploads the `firmware` artifact. Then download:

```console
$ just download     # needs the gh CLI; waits for the last run, downloads into firmware/
```

### Locally

Requirements: `just`, `west`, the Zephyr ARM toolchain, CMake/Ninja,
`dtc`, and `gh` for the download path (if your `west` binary is named
`west-arm`, run `just` with `WEST=west-arm`). Init once, then build per
half:

```console
$ just init                                              # west workspace in zmk-workspace/
$ just build seeeduino_xiao_ble mykeeb_v7a5_left    # → zmk-workspace/mykeeb_v7a5_left-seeeduino_xiao_ble-build/
$ just build seeeduino_xiao_ble mykeeb_v7a5_right
```

The firmware image is `<build-dir>/zephyr/zmk.uf2` per half.

## Flashing

The Seeeduino XIAO BLE exposes a UF2 bootloader mass-storage device.
No flasher tool needed — copy the file.

**Which file goes where:**

| File | Half | Notes |
|---|---|---|
| `mykeeb_v7a5_left-seeeduino_xiao_ble-zmk.uf2` | **left** | central half: talks to the host, runs the split central role |
| `mykeeb_v7a5_right-seeeduino_xiao_ble-zmk.uf2` | **right** | peripheral half |

Manual steps:

1. Enter the bootloader on the half you are flashing: double-press the
   physical **reset button** on that XIAO (LEDs fade, a USB drive named
   `XIAO-SENSE` appears). There are also keymap shortcuts — see the
   [escape hatches](#on-keyboard-escape-hatches) below, but note they
   need a working keyboard, so the reset button is the reliable route.
2. Copy the matching `zmk.uf2` to the drive; the board reboots when done.

Automated (waits for the `XIAO-SENSE` drive, mounts, copies; the
board reboots itself once the file lands — recipes run from the
repo root regardless of your current directory):

```console
$ just flash firmware/mykeeb_v7a5_left-seeeduino_xiao_ble-zmk.uf2
# or: just flash --download <filename>   (download from CI into firmware/, then flash)
# or: just flash --build <filename>      (rebuild from source, then flash)
```

Repeat for the right half with the right file.

## Pairing (Bluetooth)

The **left half is the central**: only it talks to the host. Pair with the
keyboard named **`mykeeb v7a5`** (`ZMK_KEYBOARD_NAME`); the right half
connects to the left on its own once both halves are powered and have
stored bonds.

1. Flash both halves, then power the **left half** (battery or USB).
2. On the host, start Bluetooth discovery and pair `mykeeb v7a5`.
3. Power/wake the right half too, wait a few seconds, test both halves.

Notes:

- The keyboard sleeps after **30 minutes idle** (`CONFIG_ZMK_IDLE_SLEEP_TIMEOUT`);
  press any key to wake. If the halves lost each other, a keypress on the
  right half triggers a reconnect attempt.
- To prefer USB: `&out OUT_TOG` on the MISC layer toggles the output target
  (USB ↔ BLE).
- **After changing Kconfig options that alter the HID report (e.g.
  `CONFIG_ZMK_POINTING`), remove and re-pair the keyboard on each host** —
  old bonds keep a stale HID descriptor and mouse keys will not work.
  Fastest route: the [settings-reset image](#settings-reset-full-wipe) below.

## Troubleshooting & recovery

### On-keyboard escape hatches

| Action | How | Scope |
|---|---|---|
| Enter bootloader (left half) | hold **TAB/ESC + outer top-right key** (combo, 100 ms) | resets the left/central half — combos run on the central |
| Enter bootloader (right half) | `&bootloader` key on the MISC layer (press it on the right half) | resets the half the key is pressed on; needs both halves connected |
| Unpair current profile | hold **TAB/ESC + Q + W + E + R** (combo, 100 ms) | clears the bond of the *active* profile on the left/central half only — then [re-pair](#pairing-bluetooth) |
| Output toggle (USB/BLE) | `&out OUT_TOG` on the MISC layer | |
| Back to BASE layer | `&to BASE` from NAV or MISC | |

The combos press keys at keymap positions 0–4 / 13 — i.e. the outermost
top-left key (TAB/ESC) together with its row neighbors, or with the
outermost top-right key. If the keyboard seems dead, try the reset button
bootloader route instead — combos need working firmware.

### One half misbehaves

Reflash that half via the bootloader (double-press its reset button).
If the halves refuse to connect to each other: the central↔peripheral
bond lives on both halves and the combo cannot clear it — use the
[settings-reset image](#settings-reset-full-wipe) on **both** halves
instead, then re-flash the normal firmware and re-pair.

### Settings reset (full wipe)

If bonds or profiles are corrupted, flash the dedicated settings-reset
image `settings_reset_xiao-seeeduino_xiao_ble-zmk.uf2` (in the same CI
artifact) **to each half**. On boot it unpairs every stored profile and
clears the Bluetooth profile settings. Then flash the regular firmware
again and [re-pair](#pairing-bluetooth).

### Keyboard not recognized after firmware change

Almost always a stale pairing (HID descriptor mismatch, see above) —
remove the device on the host and pair again. For a deterministic
recovery: settings-reset image on both halves, re-flash, re-pair.

## Layout reference

Three layers: **BASE** (NEO 2.0), **NAV** (numbers/navigation, hold
`MO_TOG(NAV)`), **MISC** (F-keys, bootloader, output toggle, mouse keys
and buttons). Physically each half is a 3×6 grid plus a staggered inner
column and a 5-key thumb cluster.

- Mouse move: `&mmv`, scroll: `&msc` (smooth scrolling via HID resolution
  multipliers; hosts without support fall back to regular wheel events).
  While the MISC layer is active, movement and scrolling are scaled to
  **1/4 speed** for precision aiming (scaler input processors).
- Layer switch: `MO_TOG(x)` = momentary on hold, toggle on tap (200 ms term).

See `boards/shields/mykeeb_v7a5/mykeeb_v7a5.keymap` for the full maps with
box-art diagrams, and
[zmk-stuff](https://github.com/maxhbr/zmk-stuff/tree/main/mykeeb/rev7)
for the hardware they describe.
