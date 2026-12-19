#!/usr/bin/env python3
import os, fcntl, mmap, struct, subprocess
import numpy as np
import cv2

IN_W, IN_H = 1920, 1080
OUT_W, OUT_H = 1280, 720

subdev = subprocess.check_output(
    "grep -l 'gc2607' /sys/class/video4linux/v4l-subdev*/name | sed 's|/sys/class/video4linux/||;s|/name||'",
    shell=True, text=True
).strip()
if subdev:
    subprocess.run(
        f"v4l2-ctl -d /dev/{subdev} --set-ctrl exposure=1250,analogue_gain=255 2>/dev/null || "
        f"v4l2-ctl -d /dev/{subdev} --set-ctrl exposure=1250,analogue_gain=16 2>/dev/null",
        shell=True
    )

def make_lut(gain, gamma=0.52):
    x = np.arange(256, dtype=np.float32) / 255.0
    x = np.clip((x - 0.05) / 0.95, 0.0, 1.0)
    y = np.clip((x * gain) ** gamma, 0.0, 1.0)
    return np.clip(y * 255.0, 0, 255).astype(np.uint8)

lut_bgr = np.dstack([
    make_lut(1.55),
    make_lut(0.82),
    make_lut(1.42),
])

cap_dev = subprocess.check_output(
    'media-ctl -d /dev/media0 -e "Intel IPU6 ISYS Capture 32" 2>/dev/null || echo /dev/video33',
    shell=True, text=True
).strip()

VIDIOC_S_FMT    = 0xC0D05605
VIDIOC_REQBUFS  = 0xC0145608
VIDIOC_QUERYBUF = 0xC0585609
VIDIOC_QBUF     = 0xC058560F
VIDIOC_DQBUF    = 0xC0585611
VIDIOC_STREAMON = 0x40045612
VIDIOC_STREAMOFF= 0x40045613

in_fd = os.open(cap_dev, os.O_RDWR)
fmt_in = bytearray(208)
fmt_in[0:4] = struct.pack("<I", 1)
fmt_in[8:24] = struct.pack("<IIII", IN_W, IN_H, 0x30314142, 1)
fcntl.ioctl(in_fd, VIDIOC_S_FMT, fmt_in)

req = bytearray(20)
req[0:12] = struct.pack("<III", 4, 1, 1)
fcntl.ioctl(in_fd, VIDIOC_REQBUFS, req)
count = struct.unpack("<I", req[0:4])[0]

buffers = []
for i in range(count):
    buf = bytearray(88)
    struct.pack_into("<II", buf, 0, i, 1)
    struct.pack_into("<I", buf, 60, 1)
    fcntl.ioctl(in_fd, VIDIOC_QUERYBUF, buf)
    m_offset = struct.unpack_from("<I", buf, 64)[0]
    length = struct.unpack_from("<I", buf, 72)[0]
    mm = mmap.mmap(in_fd, length, mmap.MAP_SHARED, mmap.PROT_READ | mmap.PROT_WRITE, offset=m_offset)
    buffers.append(mm)
    fcntl.ioctl(in_fd, VIDIOC_QBUF, buf)

fcntl.ioctl(in_fd, VIDIOC_STREAMON, struct.pack("<I", 1))

out_proc = subprocess.Popen(
    [
        "ffmpeg", "-loglevel", "error",
        "-f", "rawvideo", "-pix_fmt", "bgr24",
        "-s", f"{OUT_W}x{OUT_H}", "-r", "25",
        "-i", "-",
        "-f", "v4l2", "-pix_fmt", "yuyv422", "/dev/video0"
    ],
    stdin=subprocess.PIPE,
    bufsize=8 * 1024 * 1024
)

try:
    dq_buf = bytearray(88)
    while True:
        struct.pack_into("<I", dq_buf, 4, 1)
        struct.pack_into("<I", dq_buf, 60, 1)
        fcntl.ioctl(in_fd, VIDIOC_DQBUF, dq_buf)
        idx = struct.unpack_from("<I", dq_buf, 0)[0]

        bayer16 = np.frombuffer(buffers[idx], dtype=np.uint16, count=IN_W * IN_H).reshape((IN_H, IN_W))
        bayer8 = (bayer16 >> 2).astype(np.uint8)
        bgr = cv2.cvtColor(bayer8, cv2.COLOR_BAYER_GB2BGR)
        small = cv2.resize(bgr, (OUT_W, OUT_H), interpolation=cv2.INTER_NEAREST)
        balanced = cv2.LUT(small, lut_bgr)

        out_proc.stdin.write(balanced.tobytes())
        out_proc.stdin.flush()
        fcntl.ioctl(in_fd, VIDIOC_QBUF, dq_buf)
except KeyboardInterrupt:
    pass
finally:
    fcntl.ioctl(in_fd, VIDIOC_STREAMOFF, struct.pack("<I", 1))
    out_proc.terminate()
    for mm in buffers:
        mm.close()
    os.close(in_fd)
