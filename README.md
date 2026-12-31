# Ubuntu Touch 24.04-2.x (Halium 12) — Motorola Moto G31 (`coful`)

Device adaptation repository for **Motorola Moto G31 (`coful`, MT6768 / Helio G85)** targeting **Ubuntu Touch 24.04-2.x (Noble)** on **Halium 12** using UBports' `halium-generic-adaptation-build-tools`.

## Sources
- **Kernel:** [`Gamehacker271/android_kernel_motorola_coful`](https://github.com/Gamehacker271/android_kernel_motorola_coful) branch `halium-12.0` (defconfig: `coful_halium_defconfig`)
  - Linux `4.19.191-g8d7f445cecef` (LTO disabled to keep stock vendor `.ko` ABI)
  - BakaSU disabled
  - AppArmor backports (`v2.x net`, `af_unix`, `sk_peer_label` UAF fix, `query_label` 3.0rc)
  - Binder `hwbinder` async oneway workaround for `libgbinder` / `oFono`
  - 64-bit ALSA `stop_threshold` clamp for MTK hostless VoLTE in-call audio
  - `CONFIG_BT` / `CONFIG_BT_HCIVHCI` / `CONFIG_UHID` / `CONFIG_TMPFS_POSIX_ACL`
- **Build tools:** `ubports/porting/community-ports/halium-generic-adaptation-build-tools` (`main`)

## Hardware Status
- ✅ **Display & GPU:** `1080x2400`, `Mali-G52 MC2` (OpenGL ES 3.2)
- ✅ **Touch, Brightness, Vibration, Battery & Charging**
- ✅ **Wi-Fi 2.4 GHz & 5 GHz:** automatic on boot (modules loaded after `vendor.connsys.driver.ready=yes`)
- ✅ **Bluetooth 5.2:** A2DP, AVRCP & HFP (`droid-get-bt-address.sh` + `BLUEBINDER_LOCAL_EXT_FEATURES_PAGE_2_MASK=0x0400000000000000`)
- ✅ **Cellular 4G LTE & 2-Way VoLTE Calls:** verified with Bait Mexico (Altán Redes)
- ✅ **Fingerprint Sensor:** `chipone` (`libgbinder` `libbiometry2` overlay + runtime Trustonic `libMcGatekeeper.so` patcher)
- ✅ **Audio Multimedia, Camera & Sensors**
- ✅ **Waydroid:** Android container support

## Build (GitHub Actions)
Push to `main` or trigger **Actions → Build Ubuntu Touch 24.04-2.x (Halium 12) for Moto G31 (coful) → Run workflow**.

Outputs published as workflow artifacts and an official GitHub Release:
- `boot.img` (<= 32 MiB — **does not include recovery or `fastbootd`**)
- `ubuntu.img.zst`
- `device_coful.tar.xz`

## Flashing Guide

> **Prerequisite:** Your Moto G31 must be on **Motorola stock Android 12 (`S3RWBS32.125-29-2-4-3`)** with unlocked bootloader so `/vendor`, `dtbo`, and modem firmware match Halium 12 (VNDK 31). Do **not** flash over an Android 13–17 custom ROM `/vendor`.

1. Decompress the rootfs image:
   ```bash
   zstd -d ubuntu.img.zst -o ubuntu.img
   ```
2. From **stock Android 12**, reboot to `fastbootd` FIRST (while stock `boot` still provides `fastbootd`) and flash `system_a`:
   ```bash
   fastboot reboot fastboot
   fastboot flash system_a ubuntu.img
   ```
3. Reboot to bootloader fastboot, flash `vbmeta` (if needed) and Halium `boot.img` to `boot_a` only (keeps TWRP intact if installed in `boot_b`):
   ```bash
   fastboot reboot bootloader
   fastboot --disable-verity --disable-verification flash vbmeta vbmeta.img
   fastboot flash boot_a boot.img
   ```
4. Wipe userdata if switching from Android (or for a clean install):
   ```bash
   fastboot -w
   fastboot reboot
   ```

## Returning to Android / Flashing AOSP ROMs
> **Important:** The Ubuntu Touch Halium `boot.img` does **not** include a working **recovery** or **`fastbootd`**.

To flash any AOSP custom ROM (or return to Android) from Ubuntu Touch:
1. Boot into bootloader **`fastboot`**.
2. Flash **TWRP** from [`Gamehacker271/android_device_motorola_coful-twrp`](https://github.com/Gamehacker271/android_device_motorola_coful-twrp/releases):
   ```bash
   fastboot flash boot twrp-coful-boot.img
   ```
3. Reboot into **TWRP** recovery.
4. Flash your desired AOSP ROM zip via **`adb sideload`** (and format data in TWRP if switching from Ubuntu Touch).

## Early Bring-Up Debugging
The CI workflow uses `prepare-fake-ota.sh`, which enables USB networking, SSH, and insecure `adbd` by default:
- Default USB interface IP: **`10.15.19.82`**
- Check loaded vendor modules: `lsmod` and `journalctl -u coful-load-vendor-modules`
- Check Android container: `systemctl status lxc@android` / `lxc-info -n android`
- Check kernel log: `dmesg`
