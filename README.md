# Huawei MateBook (Intel Core Ultra / IPU6) — GC2607 Camera, Touchpad & Touchscreen Fix

Automated setup for GalaxyCore GC2607 (`GCTI2607`) MIPI camera (24 FPS), FocalTech touchpad (`FTSC1000`), and touchscreen on Ubuntu (Linux 6.17–7.0+).

## Features
- **GC2607 Driver (24 FPS):** Optimized VTS=1335 / HTS=2048 timings.
- **IPU6 Bridge Patch:** Auto-patches `ipu-bridge.c` for `GCTI2607` and skips duplicate ACPI nodes (`-EEXIST`).
- **Initramfs Firmware Hook:** Bundles `ipu6epmtl_fw.bin` into initramfs.
- **Zero-copy Stream Pipeline (`cam_stream.py`):** Captures RAW10 via `mmap`, debayers (`GB2BGR`), applies white balance LUT, and outputs 720p YUYV to `/dev/video0` (`Intel MIPI Camera`).
- **Auto-rebuild & Suspend/Resume:** Rebuilds kernel modules automatically on `apt` kernel upgrades and recovers touchpad/touchscreen & camera after boot/sleep.

## Installation (Disable Secure Boot in BIOS first)
```bash
git clone https://github.com/nnothinglorious/huawei-matebook-gc2607-fix.git huawei-matebook-gc2607-fix
sudo ./install.sh
sudo reboot
```

## Maintenance
- Manual rebuild: `sudo fix-cam && sudo reboot`
- Uninstall: `sudo ./uninstall.sh`

## Credits
- Original GC2607 V4L2 sensor driver: [sammy2142/gc2607-v4l2-driver](https://github.com)

## Fingerprint Sensor (Goodix GXFP5130)

Automated DKMS kernel module, TLS-PSK provisioning, and patched `libfprint` (SIGFM) setup:

    sudo ./install-fingerprint.sh
    fprintd-enroll
    sudo pam-auth-update

* **Uninstall:** `sudo ./uninstall-fingerprint.sh`
* **Credits:** [Void755/gxfpmoc](https://github.com)

### Fingerprint Notes (GXFP5130 / FW GF_GCC_EC_20069)
* Reboot after running `install-fingerprint.sh` before running `fprintd-enroll`.
* Lift your finger completely for ~1–1.5s between scans (15–17 touches total).
