#!/bin/bash
set -e

KVER=$(uname -r)
DRV_DIR="/opt/gc2607-driver"
UPD_DIR="/lib/modules/$KVER/updates"

echo "=== Пересборка модулей камеры GC2607 и IPU-Bridge под ядро $KVER ==="

# 1. Проверяем наличие заголовков нового ядра
if [ ! -d "/lib/modules/$KVER/build" ]; then
    echo "Устанавливаем linux-headers-$KVER..."
    sudo apt update
    sudo apt install -y "linux-headers-$KVER"
fi

# 2. Собираем наш 30-FPS драйвер gc2607.ko
echo "-> Сборка gc2607.ko..."
cd "$DRV_DIR"
make clean && make
sudo mkdir -p "$UPD_DIR"
sudo cp gc2607.ko "$UPD_DIR/"

# 3. Скачиваем точные исходники нового ядра и патчим ipu-bridge.c
echo "-> Скачивание исходников ядра и сборка ipu-bridge.ko..."
rm -rf /tmp/ipu_rebuild && mkdir -p /tmp/ipu_rebuild && cd /tmp/ipu_rebuild
apt source "linux-image-unsigned-$KVER" 2>/dev/null || apt source "linux-image-$KVER"
cd linux-*
BRIDGE_C=$(find drivers/media/pci/intel/ -name "ipu-bridge.c")

sed -i '/IPU_SENSOR_CONFIG("OVTI.*"/a \	IPU_SENSOR_CONFIG("GCTI2607", 1, 336000000),' "$BRIDGE_C"

python3 -c '
p = "'"$BRIDGE_C"'"
s = open(p).read()
old = """\t\tret = software_node_register_node_group(sensor->group);
\t\tif (ret)
\t\t\tgoto err_put_ivsc;"""
new = """\t\tret = software_node_register_node_group(sensor->group);
\t\tif (ret == -EEXIST) {
\t\t\tdev_warn(bridge->dev, "Skipping duplicate sensor node %s\\n", acpi_dev_name(adev));
\t\t\tcontinue;
\t\t}
\t\tif (ret)
\t\t\tgoto err_put_ivsc;"""
assert old in s, "Pattern not found in ipu-bridge.c"
open(p, "w").write(s.replace(old, new, 1))
'

cd "$(dirname "$BRIDGE_C")"
cat << 'MK' > Makefile.single
obj-m += ipu-bridge.o
all:
	make -C /lib/modules/$(shell uname -r)/build M=$(PWD) modules
MK
make -f Makefile.single -j$(nproc)
sudo cp ipu-bridge.ko "$UPD_DIR/"

# 4. Обновляем зависимости ядра и initramfs
echo "-> Обновление depmod и initramfs..."
sudo depmod -a
sudo update-initramfs -u

# 5. Чистим временные файлы
rm -rf /tmp/ipu_rebuild

echo ""
echo "=== Готово! Перезагрузите ноутбук (sudo reboot), чтобы применить новые модули ==="
