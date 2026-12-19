#!/usr/bin/env bash
set -euo pipefail
[[ $EUID -ne 0 ]] && echo "Запустите через sudo!" && exit 1

systemctl stop fprintd || true
modprobe -r gxfp 2>/dev/null || true
dkms remove -m gxfp -v 0.1.0 --all 2>/dev/null || true
rm -rf /usr/src/gxfp-0.1.0 /var/lib/fprintd/gxfp
rm -f /etc/udev/rules.d/99-gxfp.rules /etc/modules-load.d/gxfp.conf /etc/systemd/system/fprintd.service.d/gxfp.conf
rm -f /usr/local/bin/gxfp_psk_tool /usr/local/bin/gxfp_capture /usr/local/bin/gxfp_info

apt-mark unhold libfprint-2-2 || true
apt install --reinstall -y libfprint-2-2
systemctl daemon-reload && systemctl restart fprintd
echo "Драйвер отпечатков удалён."
