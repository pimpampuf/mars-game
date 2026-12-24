"""Bausteine für das Gelände: echte Höhen verfeinern, Sonnenlicht, Schatten und Himmelslicht.

Alle Felder liegen wie im Spiel: Spalte = x, Zeile = z. Die Karte ist gegenüber der echten um
180 Grad gedreht. Dann kommt die Sonne in den Satellitenbildern aus derselben Richtung wie im
Spiel, und die kleinen echten Schatten darin passen zum Licht.
"""
import numpy as np
from scipy import ndimage

# Mitte der Spielkarte in Metern der Kartenprojektion (Osten, Norden), dazu deren Marsradius
EAST, NORTH = 8143960.0, -283110.0
# Wie in scripts/sun.gd
ELEVATION, AZIMUTH = np.radians(15.0), np.radians(46.0)
SUN = np.array([np.cos(ELEVATION) * np.sin(AZIMUTH), np.sin(ELEVATION), np.cos(ELEVATION) * np.cos(AZIMUTH)])
TOWARDS = np.array([np.sin(AZIMUTH), np.cos(AZIMUTH)])  # Richtung zur Sonne in der Ebene (x, z)
FLAT = SUN[1]  # so viel Sonne bekommt ebener Boden
# So stark reagiert die Bildhelligkeit auf Neigung. Gemessen an den Höhendaten wären es 1,6, etwas
# mehr macht das Relief ruhiger, denn unsere Sonne steht viel tiefer als die im Bild.
IMAGE_TAN = 2.1


def smooth(edge0, edge1, x):
    t = np.clip((x - edge0) / (edge1 - edge0), 0, 1)
    return t * t * (3 - 2 * t)


def turn(a):
    return a[..., ::-1, ::-1]


def sample(a, x, z, first, step, order=1):
    """Feld a an den Stellen x, z (Meter) ablesen. first = Koordinate des ersten Werts."""
    return ndimage.map_coordinates(a, [(np.asarray(z) - first) / step, (np.asarray(x) - first) / step],
                                   order=order, mode="nearest", output=np.float32)


def grid(a, first, step, new_first, new_step, n, order=3):
    """Feld a auf ein neues, gleich ausgerichtetes Raster bringen."""
    offset = (new_first - first) / step
    return ndimage.affine_transform(a, [new_step / step] * 2, [offset] * 2, (n, n), order=order,
                                    mode="nearest", output=np.float32)


def slopes(h, step):
    gz, gx = np.gradient(h, step)
    return gx, gz


def fine_relief(brightness, step, wave):
    """Kleine Höhenunterschiede aus der Helligkeit eines Satellitenbilds: Was heller ist, neigt
    sich zur Sonne. Nur Formen, die kleiner sind als `wave` Meter; größere kennt das Höhenmodell."""
    signal = np.log(np.maximum(brightness, 1e-3))
    signal -= ndimage.gaussian_filter(signal, wave / step / 2.5)
    lean = np.clip(signal / IMAGE_TAN, -0.45, 0.45)
    pad = 64
    lean = np.pad(lean, pad, mode="reflect")
    kz = np.fft.fftfreq(lean.shape[0], step).astype(np.float32)[:, None] * 2 * np.pi
    kx = np.fft.rfftfreq(lean.shape[1], step).astype(np.float32)[None, :] * 2 * np.pi
    along = -(kx * TOWARDS[0] + kz * TOWARDS[1])  # Neigung zur Sonne = minus Ableitung zur Sonne hin
    k2 = kx * kx + kz * kz
    low = np.exp(-k2 * (wave / 6) ** 2 / 2)
    spectrum = np.fft.rfft2(lean) * (-1j * along) / (along * along + 0.12 * k2 + 1e-9) * (1 - low)
    h = np.fft.irfft2(spectrum, lean.shape).astype(np.float32)
    return h[pad:-pad, pad:-pad]


def sun_on(h, step, elevation=ELEVATION):
    """Sonnenlicht je nach Neigung, ohne Schatten. 0 bis 1."""
    gx, gz = slopes(h, step)
    along = (gx * TOWARDS[0] + gz * TOWARDS[1]) * np.cos(elevation)
    return np.maximum(np.sin(elevation) - along, 0) / np.sqrt(1 + gx * gx + gz * gz)


def shadow_edge(h, step, elevation, around=None):
    """Bis zu welcher Höhe an jedem Punkt Schatten liegt. Läuft Zeile für Zeile von der Sonne weg.
    `around` liefert für Punkte am Rand die Schattenhöhe des Umlands."""
    n = h.shape[0]
    shift = TOWARDS[0] / TOWARDS[1]
    drop = step / TOWARDS[1] * np.tan(elevation)
    out = np.empty_like(h)
    at = np.arange(n) + shift
    low = np.minimum(at.astype(int), n - 2)
    part = (at - low).astype(np.float32)
    inside = at <= n - 1
    edge = np.full((n, n), -1e5, np.float32) if around is None else around
    out[-1] = edge[-1]
    for j in range(n - 2, -1, -1):
        top = np.maximum(out[j + 1], h[j + 1])
        out[j] = np.where(inside, top[low] * (1 - part) + top[low + 1] * part - drop, edge[j])
    return out


def sun_visible(h, step, around=None, spread=0.5, samples=5):
    """1 = Sonne, 0 = Schatten, mit weichem Rand. `around` = Funktion Sonnenhöhe -> Rand."""
    result = np.zeros_like(h)
    for k in range(samples):
        elevation = ELEVATION + np.radians(spread) * ((k + 0.5) / samples - 0.5) * 2
        edge = shadow_edge(h, step, elevation, around(elevation) if around else None)
        result += smooth(-0.35 * step, 0.35 * step, h - edge)
    return result / samples


def light_in_photo(h, step):
    """Wie hell das Gelände im Satellitenbild allein durch Licht und Schatten wirkt, 1 = eben.
    Dort steht die Sonne höher, aber in derselben Richtung."""
    high = np.radians(33.0)
    seen = smooth(-0.35 * step, 0.35 * step, h - shadow_edge(h, step, high))
    lit = (sun_on(h, step, high) * seen + 0.13) / (np.sin(high) + 0.13)
    # Kleine Unterschiede teils stehen lassen, sonst wirkt der Boden wie einfarbig gestrichen.
    wide = ndimage.gaussian_filter(lit, 5.0 / step)
    return np.clip(wide * (np.maximum(lit, 0.05) / np.maximum(wide, 0.05)) ** 0.6, 0.2, 2.5)


def sky_open(h, step, reach, directions=16, steps=14):
    """Anteil des Himmels, den man von jedem Punkt aus sieht. Heller zur Sonne hin."""
    total = np.zeros_like(h)
    weight = 0.0
    for d in range(directions):
        angle = 2 * np.pi * (d + 0.5) / directions
        way = np.array([np.sin(angle), np.cos(angle)])
        highest = np.zeros_like(h)
        for s in np.unique(np.round(np.geomspace(1, reach / step, steps)).astype(int)):
            moved = ndimage.shift(h, [-way[1] * s, -way[0] * s], order=1, mode="nearest")
            highest = np.maximum(highest, (moved - h) / (s * step))
        w = 1 + 0.6 * float(way @ TOWARDS)
        total += w * (1 - highest / np.sqrt(1 + highest * highest))
        weight += w
    return total / weight
