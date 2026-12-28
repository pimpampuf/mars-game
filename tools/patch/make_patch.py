"""Zeichnet den Flicken der Startszene: models/patch_color.png und models/patch_normal.png.

Aufruf: python tools/patch/make_patch.py <Projektordner>   (braucht numpy, scipy, pillow und die Schrift DejaVu Sans)
Farbe: Alpha = Leuchtleiste (0,1 = nein, 1 = ja). Normale: Blau = Umgebungsschatten, Alpha = Glanz (0,1 bis 1).
Maße wie HALF in scripts/patch.gd.
"""
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage

W, H = 1220, 860  # 0,5 mm je Bildpunkt
FONT = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
rng = np.random.default_rng(3)
y, x = np.mgrid[0:H, 0:W].astype(np.float32)
x, y = x - W / 2 + 0.5, y - H / 2 + 0.5


def box(width, height, corner):
    """Abstand zum Rand eines Rechtecks mit runden Ecken, innen positiv."""
    qx, qy = np.abs(x) - width / 2 + corner, np.abs(y) - height / 2 + corner
    return corner - np.hypot(np.maximum(qx, 0), np.maximum(qy, 0)) - np.minimum(np.maximum(qx, qy), 0)


def step(a, b, v):
    t = np.clip((v - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def noise(sigma):
    n = ndimage.gaussian_filter(rng.standard_normal((H, W)), sigma, mode="wrap")
    return (n / n.std()).astype(np.float32)


def paint(mask, new):
    global color
    color = color * (1 - mask[..., None]) + np.asarray(new, np.float32) * mask[..., None]


def drawn(draw_on):
    picture = Image.new("L", (W, H), 0)
    draw_on(ImageDraw.Draw(picture))
    return np.asarray(picture, np.float32) / 255


rim = box(W, H, 60)
inside = box(W - 190, H - 190, 34)
height = np.zeros((H, W), np.float32)
gloss = np.full((H, W), 0.25, np.float32)
# Mitte: silbriges Gewebe, in Rauten gesteppt
color = np.ones((H, W, 3), np.float32) * np.array([0.60, 0.61, 0.61], np.float32)
u, v = (x + y) / 118, (x - y) / 118
seam = np.minimum(np.abs(u - np.round(u)), np.abs(v - np.round(v))) * 118 / 1.414
height += 9.0 * (1 - np.exp(-seam / 13))
stitch = (seam < 1.6) & (((x + W) % 14) < 9)
threads = np.sin(x * np.pi / 3.0) * np.sin(y * np.pi / 3.0)
height += threads * 0.35 + noise(26) * 1.3
color *= (0.93 + 0.07 * np.clip(seam / 16, 0, 1) + 0.025 * threads + 0.02 * noise(40))[..., None]
paint(stitch.astype(np.float32) * 0.8, (0.30, 0.31, 0.32))
# Aufnäher mit Schrift
label = box(560, 236, 16)
on = step(-1, 1, label)
height = height * (1 - on) + on * (11 + noise(30) * 0.4)
paint(on, (0.90, 0.88, 0.82))
paint(step(-1, 1, label) * (1 - step(6, 8, label)), (0.12, 0.12, 0.13))
small = ImageFont.truetype(FONT, 25)


def words(d):
    d.text((W / 2, H / 2 - 42), "FLICKEN", font=ImageFont.truetype(FONT, 88), fill=255, anchor="mm")
    d.text((W / 2, H / 2 + 72), "DRUCKFEST  ·  FEST ANDRÜCKEN", font=small, fill=255, anchor="mm")


paint(drawn(words), (0.10, 0.10, 0.11))
stripes = on * (np.abs(y - 28) < 13) * (label > 14) * ((((x + y) % 44) < 22))
paint(step(-1, 1, label) * (np.abs(y - 28) < 13) * (label > 14), (0.95, 0.60, 0.05))
paint(stripes, (0.10, 0.10, 0.11))
# Rahmen: orangefarbenes Gummi mit Rillen
frame = 1 - step(-1.5, 1.5, inside)
height = height * (1 - frame) + frame * (17 + 5 * step(0, 16, rim) - 3.2 * np.exp(-((rim - 30) / 4.0) ** 2) - 3.2 * np.exp(-((rim - 66) / 4.0) ** 2))
paint(frame, (0.86, 0.30, 0.05))
color *= (1 - frame * 0.10 * np.clip(noise(2) * 0.3 + noise(60) * 0.4, -1, 1))[..., None]
gloss = gloss * (1 - frame) + frame * 0.55
# Leuchtleiste rund um das Gewebe
glow = step(0, 2, inside + 9) * (1 - step(9, 11, inside + 9))
glow *= step(0.06, 0.10, np.abs(((np.arctan2(y * 1.5, x) / np.pi * 24) % 1) - 0.5))
height -= glow * 4
paint(glow, (0.75, 0.75, 0.72))
# Stahlecken und Druckknöpfe
metal = np.zeros((H, W), np.float32)
for sx in (-1, 1):
    for sy in (-1, 1):
        a, b = x * sx - (W / 2 - 20), y * sy - (H / 2 - 20)
        plate = step(-1, 1, np.minimum(np.minimum(-a, -b), (a + b + 150) * 0.7) + 0.0) * step(10, 13, rim)
        height = height * (1 - plate) + plate * 27
        metal = np.maximum(metal, plate)
spots = [(sx * 556, sy * 376) for sx in (-1, 1) for sy in (-1, 1)] + [(k * 168, s * 382) for k in (-1.5, -0.5, 0.5, 1.5) for s in (-1, 1)] \
    + [(s * 562, k * 150) for k in (-1, 0, 1) for s in (-1, 1)]
for cx, cy in spots:
    r = np.hypot(x - cx, y - cy)
    base, knob = 1 - step(19, 21, r), 1 - step(11, 13, r)
    height = np.maximum(height, base * 31 + knob * 5) - knob * 5 * (np.abs((x - cx) + (y - cy) * 0.6) < 2)
    metal = np.maximum(metal, base)
paint(metal, (0.62, 0.63, 0.64))
color *= (1 + metal * 0.03 * noise(1))[..., None]
gloss = gloss * (1 - metal) + metal * 0.95
# Kratzer und Schmutz
scratch = np.zeros((H, W), np.float32)
for _ in range(26):
    ax, ay, way, long = rng.uniform(0, W), rng.uniform(0, H), rng.uniform(0, 6.3), rng.uniform(20, 90)
    scratch = np.maximum(scratch, drawn(lambda d: d.line((ax, ay, ax + np.cos(way) * long, ay + np.sin(way) * long), fill=110, width=1)))
color = color * (1 - 0.35 * scratch[..., None])
color *= (1 - 0.10 * step(0.6, 2.0, noise(34)))[..., None]

soft = ndimage.gaussian_filter(height, 0.8)
shade = np.clip(1 + (soft - ndimage.gaussian_filter(soft, 9)) * 0.055, 0.35, 1) * np.clip(1 + (soft - ndimage.gaussian_filter(soft, 24)) * 0.02, 0.6, 1)
dx, dy = np.gradient(soft, axis=1), np.gradient(soft, axis=0)
scale = 1 / np.sqrt(1 + (dx * 0.55) ** 2 + (dy * 0.55) ** 2)
normal = np.stack((-dx * 0.55 * scale * 0.5 + 0.5, dy * 0.55 * scale * 0.5 + 0.5, shade, 0.1 + 0.9 * gloss), -1)
out = os.path.join(sys.argv[1], "models")
to8 = lambda a: (np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8)  # noqa: E731
Image.fromarray(to8(np.dstack((color, 0.1 + 0.9 * glow)))).resize((1024, 720), Image.LANCZOS).save(os.path.join(out, "patch_color.png"))
Image.fromarray(to8(normal)).resize((1024, 720), Image.LANCZOS).save(os.path.join(out, "patch_normal.png"))
