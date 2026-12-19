#!/usr/bin/env bash
set -euo pipefail

[[ $EUID -ne 0 ]] && echo "Запустите через sudo!" && exit 1
find /sys/bus/acpi/devices -name "GXFP5130*" | grep -q "GXFP5130" || { echo "GXFP5130 не найден"; exit 1; }
mokutil --sb-state 2>/dev/null | grep -q "SecureBoot enabled" && { echo "Отключите Secure Boot в BIOS"; exit 1; }

apt update && apt install -y build-essential git dkms linux-headers-$(uname -r) \
  cmake meson ninja-build pkg-config libmbedtls-dev libglib2.0-dev libgusb-dev \
  libpixman-1-dev libnss3-dev libgudev-1.0-dev libcairo2-dev libopencv-dev \
  doctest-dev libsystemd-dev systemd-dev libudev-dev fprintd libpam-fprintd

WORK_DIR="/tmp/gxfpmoc-build"
rm -rf "$WORK_DIR" && REPO="https://github.com/nnothinglorious/huawei-matebook-gc2607-fix"; URL="https:/""/huawei-matebook-gc2607-fix"; URL="https:/""/github.com/huawei-matebook-gc2607-fix"; URL="https:/""/github.com/nnothinglorious/huawei-matebook-gc2607-fix"; URL="https:/""/github.com/Metrohan/gxfp5130-linux"; git clone --depth 1 "$URL" "$WORK_DIR"
cd "$WORK_DIR"

dkms remove -m gxfp -v 0.1.0 --all 2>/dev/null || true
rm -rf /usr/src/gxfp-0.1.0 && mkdir -p /usr/src/gxfp-0.1.0 && cp -r kernel/* /usr/src/gxfp-0.1.0/ && sed -i "s/obj-\$(CONFIG_GXFP5130)/obj-m/" /usr/src/gxfp-0.1.0/Makefile
printf "PACKAGE_NAME="gxfp"
PACKAGE_VERSION="0.1.0"
BUILT_MODULE_NAME[0]="gxfp"
DEST_MODULE_LOCATION[0]="/updates/dkms"
AUTOINSTALL="yes"
" > /usr/src/gxfp-0.1.0/dkms.conf
dkms add -m gxfp -v 0.1.0 && dkms build -m gxfp -v 0.1.0 && dkms install -m gxfp -v 0.1.0

echo "KERNEL=="gxfp", GROUP="plugdev", MODE="0660"" > /etc/udev/rules.d/99-gxfp.rules
echo "gxfp" > /etc/modules-load.d/gxfp.conf
udevadm control --reload-rules && udevadm trigger && modprobe gxfp

cmake -B build -DCMAKE_INSTALL_PREFIX=/usr && cmake --build build -j"$(nproc)"
cp build/gxfp_psk_tool build/gxfp_capture build/gxfp_info /usr/local/bin/

meson setup build-fprint libfprint --prefix=/usr --libdir=lib/x86_64-linux-gnu -Ddrivers=gxfp -Ddoc=false -Dintrospection=false
ninja -C build-fprint && ninja -C build-fprint install && ldconfig
apt-mark hold libfprint-2-2

mkdir -p /etc/systemd/system/fprintd.service.d
printf "[Service]
PrivateDevices=no
DeviceAllow=/dev/gxfp rw
ReadWritePaths=/var/lib/fprintd
" > /etc/systemd/system/fprintd.service.d/gxfp.conf
systemctl daemon-reload

mkdir -p /var/lib/fprintd/gxfp
if [[ ! -f /var/lib/fprintd/gxfp/psk_raw32.bin ]]; then
    /usr/local/bin/gxfp_psk_tool --build-bb010002 "$WORK_DIR/blob.bin" --out-psk-raw32 /var/lib/fprintd/gxfp/psk_raw32.bin
    /usr/local/bin/gxfp_psk_tool --upload-bb010002 "$WORK_DIR/blob.bin"
    chmod 644 /var/lib/fprintd/gxfp/psk_raw32.bin
fi

systemctl restart fprintd && rm -rf "$WORK_DIR"
echo "Готово! Выполните: fprintd-enroll && sudo pam-auth-update"
