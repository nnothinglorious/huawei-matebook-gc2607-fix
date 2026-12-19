#!/bin/bash
# 1. Если /dev/media0 отсутствует, перезагружаем модули IPU6
if [ ! -e /dev/media0 ]; then
    modprobe -r intel_ipu6_isys intel_ipu6_psys intel_ipu6 2>/dev/null || true
    sleep 1
    modprobe ipu_bridge
    modprobe intel_ipu6
    modprobe intel_ipu6_isys
fi

for i in $(seq 1 15); do
    [ -e /dev/media0 ] && break
    sleep 1
done

# 2. Загружаем драйвер сенсора
modprobe gc2607 2>/dev/null || insmod /opt/gc2607-driver/gc2607.ko 2>/dev/null || true
sleep 1

# 3. Пересоздаём чистый /dev/video0
modprobe -r v4l2loopback 2>/dev/null || true
modprobe v4l2loopback devices=1 video_nr=0 card_label="Intel MIPI Camera" exclusive_caps=1

# 4. Принудительно сбрасываем и заново включаем маршрут CSI2 4 -> Capture 32
CAP_DEV=$(media-ctl -d /dev/media0 -e "Intel IPU6 ISYS Capture 32" 2>/dev/null || echo /dev/video33)
media-ctl -d /dev/media0 -l '"Intel IPU6 CSI2 0":1 -> "Intel IPU6 ISYS Capture 0":0[0]' 2>/dev/null || true
media-ctl -d /dev/media0 -l '"Intel IPU6 CSI2 4":1 -> "Intel IPU6 ISYS Capture 32":0[0]' 2>/dev/null || true
sleep 0.5
media-ctl -d /dev/media0 -V '"gc2607 3-0037":0 [fmt:SGRBG10_1X10/1920x1080]'
media-ctl -d /dev/media0 -V '"Intel IPU6 CSI2 4":0 [fmt:SGRBG10_1X10/1920x1080]'
media-ctl -d /dev/media0 -V '"Intel IPU6 CSI2 4":1 [fmt:SGRBG10_1X10/1920x1080]'
media-ctl -d /dev/media0 -l '"Intel IPU6 CSI2 4":1 -> "Intel IPU6 ISYS Capture 32":0[1]'
v4l2-ctl -d "$CAP_DEV" --set-fmt-video=width=1920,height=1080,pixelformat=BA10

# 5. Запуск потоковой трансляции в /dev/video0
exec /opt/gc2607-driver/cam_stream.py
