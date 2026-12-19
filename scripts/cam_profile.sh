#!/bin/bash
set -e

PROFILE="$1"
STREAM_PY="/opt/gc2607-driver/cam_stream.py"

case "$PROFILE" in
    day)
        # Дневной свет / яркий офис (меньше усиление, глубже контраст)
        sed -i 's/exposure=[0-9]\+/exposure=650/g; s/analogue_gain=255/analogue_gain=120/g; s/gamma=0\.[0-9]\+/gamma=0.72/g' "$STREAM_PY"
        echo "Профиль установлен: DAY (дневной свет, exposure=650, gamma=0.72)"
        ;;
    indoor)
        # Обычное комнатное освещение (сбалансированный)
        sed -i 's/exposure=[0-9]\+/exposure=1000/g; s/analogue_gain=[0-9]\+/analogue_gain=220/g; s/gamma=0\.[0-9]\+/gamma=0.60/g' "$STREAM_PY"
        echo "Профиль установлен: INDOOR (комнатное освещение, exposure=1000, gamma=0.60)"
        ;;
    night)
        # Ночь / слабое освещение (максимальная яркость без потери 24 FPS)
        sed -i 's/exposure=[0-9]\+/exposure=1250/g; s/analogue_gain=[0-9]\+/analogue_gain=255/g; s/gamma=0\.[0-9]\+/gamma=0.52/g' "$STREAM_PY"
        echo "Профиль установлен: NIGHT (слабый свет, exposure=1250, gamma=0.52)"
        ;;
    *)
        echo "Использование: sudo cam-profile [day|indoor|night]"
        exit 1
        ;;
esac

systemctl restart gc2607-camera.service
