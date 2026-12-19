#!/bin/bash
set -e
[ "$EUID" -ne 0 ] && echo "Run with sudo: sudo ./uninstall.sh" && exit 1
systemctl disable --now gc2607-camera.service touchpad-fix.service 2>/dev/null || true
rm -f /etc/systemd/system/gc2607-camera.service /etc/systemd/system/touchpad-fix.service /etc/modprobe.d/v4l2loopback.conf /etc/initramfs-tools/hooks/ipu6-fw /etc/kernel/postinst.d/zz-gc2607-camera /lib/systemd/system-sleep/gc2607-resume /usr/local/bin/fix-cam
rm -rf /opt/gc2607-driver /lib/modules/*/updates/gc2607.ko /lib/modules/*/updates/ipu-bridge.ko
depmod -a && update-initramfs -u && systemctl daemon-reload
echo "Uninstall complete."
