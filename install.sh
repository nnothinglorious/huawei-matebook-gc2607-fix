#!/bin/bash
set -e
[ "$EUID" -ne 0 ] && echo "Run with sudo: sudo ./install.sh" && exit 1

sed -e 's/^Types: deb$/Types: deb deb-src/' /etc/apt/sources.list.d/ubuntu.sources 2>/dev/null || true
apt update
apt install -y build-essential linux-headers-$(uname -r) v4l2loopback-dkms v4l-utils python3-opencv python3-numpy ffmpeg dpkg-dev git

mkdir -p /opt/gc2607-driver /etc/initramfs-tools/hooks /etc/kernel/postinst.d
cp driver/gc2607.c driver/Makefile /opt/gc2607-driver/
cp scripts/cam_stream.py scripts/autostart_all.sh scripts/rebuild_after_kernel_update.sh /opt/gc2607-driver/
chmod +x /opt/gc2607-driver/*.sh /opt/gc2607-driver/*.py
ln -sf /opt/gc2607-driver/rebuild_after_kernel_update.sh /usr/local/bin/fix-cam

echo 'options v4l2loopback devices=1 video_nr=0 card_label="Intel MIPI Camera" exclusive_caps=1' > /etc/modprobe.d/v4l2loopback.conf

printf '#!/bin/sh
PREREQ=""
prereqs() { echo "$PREREQ"; }
case "$1" in prereqs) prereqs; exit 0 ;; esac
. /usr/share/initramfs-tools/hook-functions
mkdir -p "${DESTDIR}/lib/firmware/intel/ipu"
cp -a /lib/firmware/intel/ipu/* "${DESTDIR}/lib/firmware/intel/ipu/" 2>/dev/null || true\n' > /etc/initramfs-tools/hooks/ipu6-fw
chmod +x /etc/initramfs-tools/hooks/ipu6-fw

printf '#!/bin/sh
set -e
[ -x /opt/gc2607-driver/rebuild_after_kernel_update.sh ] && /opt/gc2607-driver/rebuild_after_kernel_update.sh "$1"\n' > /etc/kernel/postinst.d/zz-gc2607-camera
chmod +x /etc/kernel/postinst.d/zz-gc2607-camera

printf '#!/bin/sh
case "$1" in
    pre) systemctl stop gc2607-camera.service 2>/dev/null || true ;;
    post) sleep 2; systemctl start gc2607-camera.service ;;
esac\n' > /lib/systemd/system-sleep/gc2607-resume
chmod +x /lib/systemd/system-sleep/gc2607-resume

/opt/gc2607-driver/rebuild_after_kernel_update.sh "$(uname -r)"

printf '[Unit]
Description=GC2607 MIPI Camera Pipeline
After=systemd-user-sessions.service
[Service]
Type=simple
ExecStartPre=/bin/sleep 4
ExecStart=/opt/gc2607-driver/autostart_all.sh
Restart=always
RestartSec=3
[Install]
WantedBy=multi-user.target\n' > /etc/systemd/system/gc2607-camera.service

printf '[Unit]
Description=Reload I2C HID drivers for Touchpad and Touchscreen after boot
After=multi-user.target
[Service]
Type=oneshot
ExecStartPre=/bin/sleep 4
ExecStart=/bin/bash -c "modprobe -r hid_multitouch i2c_hid_acpi 2>/dev/null || true; sleep 1; modprobe i2c_hid_acpi; modprobe hid_multitouch"
[Install]
WantedBy=multi-user.target\n' > /etc/systemd/system/touchpad-fix.service

printf 'SUBSYSTEM=="video4linux", KERNELS=="0000:00:05.0", TAG-="uaccess", OWNER="root", GROUP="root", MODE="0600", ENV{ID_V4L_CAPABILITIES}="", ENV{ID_V4L_PRODUCT}=""\n' > /etc/udev/rules.d/90-hide-ipu6-v4l2.rules
udevadm control --reload-rules || true
systemctl daemon-reload
systemctl enable gc2607-camera.service touchpad-fix.service
echo "Done! Run: sudo reboot"
