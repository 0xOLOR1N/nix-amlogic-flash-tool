# VONTAR X5 Flash Tool (Nix)

Nix flake packaging the Amlogic ADNL flash tool for the VONTAR X5 Android TV box (S905X4 SoC).

Sources fetched at build time from GitHub — no binaries stored in this repo.

## Prerequisites

- Linux x86_64 with [Nix](https://nixos.org/download/) installed (works on any distro, not just NixOS)
- USB data cable (not charge-only)
- Firmware `.img` file for your VONTAR X5

## Quick Start

### 1. Install udev rules (once) (requires sudo)

```bash
nix run .#install-udev-rules
```

### 2. Enter burn mode

1. Unplug the box from power completely
2. Insert a toothpick into the **reset/update** pinhole (back or bottom of the box)
3. While holding the button, connect the USB OTG port to your PC
4. Hold for 5-10 seconds, then release

### 3. Verify device is detected

```bash
lsusb | grep -i amlogic
# Expected: Bus xxx Device xxx: ID 1b8e:c004 Amlogic ... DNL
```

### 4. Flash

```bash
nix run .#adnl-flash-tool -- -p /path/to/firmware.img
```

Or with options:

```bash
nix run .#adnl-flash-tool -- -p /path/to/firmware.img -r 1 -e 1
```

| Flag | Description | Default |
|------|-------------|---------|
| `-p` | Path to firmware `.img` (required) | — |
| `-r` | Reboot after flash (`0`/`1`) | `0` |
| `-e` | Erase flash first (`0`/`1`) | `1` |
| `-b` | Erase bootloader (`0`/`1`) | `1` |
| `-c` | CRC check image (`0`/`1`) | `0` |
| `-t` | Device timeout in seconds | `8` |

First boot after flashing takes 3-5 minutes.

## Available Commands

| Command | Description |
|---------|-------------|
| `nix run . -- -p <img>` | Flash firmware via USB (ADNL protocol) |
| `nix run .#install-udev-rules` | Install udev rules for Amlogic USB access |
| `nix run .#install-udev-rules -- --dry-run` | Preview udev rules without installing |
| `nix build .` | Build the flash tool package |

## How It Works

The flake fetches the [Amlogic flash tools](https://github.com/PowderLinux/Amlogic-Flash-Tools-Backup) from GitHub, extracts the S905X4 zip, and uses Nix's `autoPatchelfHook` to patch the pre-compiled `adnl_burn_pkg` binary so it finds `libudev.so.1` from the Nix store. The bundled shared libraries (`usb_flow/*.so` including `liblua53.so`) are resolved via `addAutoPatchelfSearchPath`.

## Troubleshooting

**"You should put your board enter upgrade mode!"**
- Device not detected. Check USB cable (must be data, not charge-only), try a different port, re-enter burn mode.

**Device not showing in `lsusb`**
- Make sure you're using the **OTG** USB port on the box, not the regular USB-A ports.
- Try holding the reset button longer (10+ seconds).
- Some models require opening the case to access the reset button on the mainboard.

**Permission denied**
- Run `nix run .#install-udev-rules` to install udev rules, then re-plug the device.

## Credits

- Flash tools hosted by [**PowderLinux**](https://github.com/PowderLinux/Amlogic-Flash-Tools-Backup) — backup of Amlogic flash tools for Linux. The original tool authors are unknown (see [upstream credits](https://github.com/PowderLinux/Amlogic-Flash-Tools-Backup#credits)).
- `adnl_burn_pkg` binary by **Amlogic, Inc.**
- Nix flake packaging by this repo.
