# Ubuntu Touch 24.04-2.x (Halium 12) — Motorola Moto G31 (`coful`)

Device adaptation repository for **Motorola Moto G31 (`coful`, MT6768 / Helio G85)** targeting **Ubuntu Touch 24.04-2.x (Noble)** on **Halium 12** using UBports' `halium-generic-adaptation-build-tools`.

## Sources
- **Kernel:** [`Gamehacker271/android_kernel_motorola_coful`](https://github.com/Gamehacker271/android_kernel_motorola_coful) branch `halium-12.0` (defconfig: `coful_halium_defconfig`)
  - Linux `4.19.191-g8d7f445cecef` (LTO disabled to keep stock vendor `.ko` ABI)
  - BakaSU disabled
  - AppArmor backports (`v2.x net`, `af_unix`, `sk_peer_label` UAF fix, `query_label` 3.0rc)
  - Binder `hwbinder` async oneway workaround for `libgbinder` / `oFono`
- **Build tools:** `ubports/porting/community-ports/halium-generic-adaptation-build-tools` (`main`)

## Build (GitHub Actions)
Push to `main` or trigger **Actions → Build Ubuntu Touch 24.04-2.x (Halium 12) for Moto G31 (coful) → Run workflow**.

Outputs published as workflow artifacts and a GitHub prerelease:
- `boot.img` (<= 32 MiB, includes embedded unified UBports recovery for A/B `recovery-as-boot`)
- `ubuntu.img.zst`
- `device_coful.tar.xz`

## Flashing Guide

> **Prerequisite:** Your Moto G31 must be on **Motorola stock Android 12 (`S3RWBS32.125-29-2-4-3`)** with unlocked bootloader so `/vendor`, `dtbo`, and modem firmware match Halium 12 (VNDK 31). Do **not** flash over an Android 13–17 custom ROM `/vendor`.

1. Decompress the rootfs image:
   ```bash
   zstd -d ubuntu.img.zst -o ubuntu.img
   ```
2. Flash patched/disabled `vbmeta` and Halium `boot.img` from bootloader fastboot:
   ```bash
   fastboot --disable-verity --disable-verification flash vbmeta vbmeta.img
   fastboot flash boot boot.img
   ```
3. Reboot to `fastbootd` and flash the Ubuntu Touch system image:
   ```bash
   fastboot reboot fastboot
   fastboot flash system ubuntu.img
   ```
4. Wipe userdata if switching from Android (or first boot):
   ```bash
   fastboot -w
   fastboot reboot
   ```

## Early Bring-Up Debugging
The CI workflow uses `prepare-fake-ota.sh`, which enables USB networking, SSH, and insecure `adbd` by default:
- Default USB interface IP: **`10.15.19.82`**
- Check loaded vendor modules: `lsmod` and `journalctl -u coful-load-vendor-modules`
- Check Android container: `systemctl status lxc@android` / `lxc-info -n android`
- Check kernel log: `dmesg`
