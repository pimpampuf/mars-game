"""Setzt die geladenen Mars-Daten zu einer Welt aus mehreren Stufen zusammen: nah fein, fern grob."""
import os

import numpy as np

from relief import EAST, NORTH, SUN, TOWARDS, grid, ndimage, sample, shadow_edge, sky_open, slopes, smooth, sun_on, sun_visible, turn

MARS_RADIUS = 3389500.0
gauss = ndimage.gaussian_filter


def natural(rgb, light=None):
    """Echte Farbe schätzen: Das Satellitenbild enthält Infrarot und ist stark überzeichnet.
    `light` = Sonnenlicht, das im Bild steckt und herausgerechnet wird."""
    lin = np.maximum(rgb.astype(np.float32) / 255.0, 0.004) ** 2.2
    bright = lin @ np.array([0.35, 0.40, 0.25], np.float32)
    ratio = np.log(lin[..., 0] / lin[..., 2])
    dusty = smooth(-1.2, 1.9, ratio)[..., None]
    sand = np.array([1.22, 0.95, 0.74], np.float32)
    rock = np.array([1.50, 0.90, 0.55], np.float32)
    dust = np.array([1.75, 0.84, 0.41], np.float32)
    hue = np.where(dusty < 0.5, sand + (rock - sand) * dusty * 2, rock + (dust - rock) * (dusty * 2 - 1))
    if light is not None:
        bright = bright / light
    albedo = 0.045 + 0.30 * np.clip(bright / 0.42, 0, 1.6) ** 0.8
    return hue * albedo[..., None]


def denoise(h, step):
    """Messrauschen glätten, echte Kanten behalten."""
    soft, crisp = gauss(h, 4.5 / step), gauss(h, 1.8 / step)
    gx, gz = slopes(soft, step)
    cliff = ndimage.maximum_filter(smooth(0.6, 0.95, np.hypot(gx, gz)), round(7 / step))
    cliff = gauss(cliff, 2.0 / step)
    return soft * (1 - cliff) + crisp * cliff


class Level:
    """Eine Stufe: Höhen, Licht und Farbe auf einem Raster. x0, z0 = Mitte des ersten Felds."""

    def __init__(self, h, x0, z0, step):
        self.h, self.x0, self.z0, self.step = h.astype(np.float32), x0, z0, step
        self.nx, self.nz = h.shape[1], h.shape[0]
        self.light = self.color = None

    def holds(self, x, z, margin):
        return ((x > self.x0 + margin) & (x < self.x0 + (self.nx - 1) * self.step - margin)
                & (z > self.z0 + margin) & (z < self.z0 + (self.nz - 1) * self.step - margin))

    def at(self, a, x, z, order=1):
        return ndimage.map_coordinates(a, [(z - self.z0) / self.step, (x - self.x0) / self.step], order=order,
                                       mode="nearest", output=np.float32)


def load(folder, name):
    return np.load(os.path.join(folder, name + ".npy"))


def fill(h, x0, z0, step, far):
    """Lücken der feinen Daten mit den groben füllen und am Rand weich überblenden."""
    n, m = h.shape
    zz, xx = np.mgrid[0:n, 0:m].astype(np.float32)
    rough = far.at(far.h, x0 + xx * step, z0 + zz * step, 3)
    good = np.isfinite(h)
    if good.all():
        return h
    depth = ndimage.distance_transform_edt(np.pad(good, 1))[1:-1, 1:-1] * step
    clean = np.where(good, h, rough)
    # Beide Datensätze liegen ein paar Meter auseinander: den Unterschied zum Rand hin angleichen.
    offset = gauss(np.where(good, h - rough, 0), 1500 / step) / np.maximum(gauss(good.astype(np.float32), 1500 / step), 0.02)
    w = smooth(0, 2500, depth)
    return clean * w + (rough + offset * smooth(0.02, 0.5, gauss(good.astype(np.float32), 1500 / step))) * (1 - w) * good \
        + (rough + offset * smooth(0.02, 0.5, gauss(good.astype(np.float32), 1500 / step))) * (~good)


def levels(folder):
    """Alle Stufen, Mittelpunkt ist der Landeplatz. Höhe 0 = Boden am Mittelpunkt."""
    # Die Quelle beginnt links bei 8127993 und oben bei -244781, siehe fetch.py.
    west, top = 8127993 - EAST, -244781 - NORTH
    far = Level(turn(load(folder, "far_heights")), -829.5 * 200, -829.5 * 200, 200.0)
    h = turn(load(folder, "all_heights"))
    x0, z0 = -(west + (h.shape[1] - 0.5) * 32), top - (h.shape[0] - 1) * 32 - 0.5
    whole = Level(fill(h, x0, z0, 32.0, far), x0, z0, 32.0)
    h = turn(load(folder, "wide_heights"))
    x0, z0 = -(west + (h.shape[1] - 0.5) * 8), 10000 - (h.shape[0] - 1) * 8 - 0.5
    x, z = np.meshgrid(x0 + np.arange(h.shape[1]) * 8.0, z0 + np.arange(h.shape[0]) * 8.0)
    wide = Level(np.where(np.isfinite(h), h, whole.at(whole.h, x, z, 3)), x0, z0, 8.0)
    near = Level(denoise(turn(load(folder, "near_heights")), 1.0), -1599.5, -1599.5, 1.0)
    result = [near, wide, whole, far]
    zero = float(near.h[1599:1601, 1599:1601].mean())
    for level in result:
        level.h = level.h - zero
    return result


def shine(parts):
    """Sonnenlicht samt Schatten für jede Stufe. Die gröbere liefert die Schatten von außen."""
    for level in parts:
        n = max(level.h.shape)
        square = np.pad(level.h, ((0, n - level.h.shape[0]), (0, n - level.h.shape[1])), mode="edge")
        level.light = (sun_on(square, level.step) * sun_visible(square, level.step, samples=3))[:level.nz, :level.nx]


def look_around(parts, eye, azimuths, elevations, start=1.0, stop=160000.0, count=2600):
    """Für jede Blickrichtung den ersten Punkt des Geländes finden. Liefert Entfernung, x, z."""
    d = np.geomspace(start, stop, count).astype(np.float32)
    drop = d * d / (2 * MARS_RADIUS)
    distance = np.full((len(elevations), len(azimuths)), np.inf, np.float32)
    order = np.argsort(elevations)
    for k in range(0, len(azimuths), 256):
        a = azimuths[k:k + 256][:, None]
        x, z = eye[0] + np.sin(a) * d, eye[2] - np.cos(a) * d
        h = height(parts, x, z)
        angle = np.arctan2(h - eye[1] - drop, d)
        top = np.maximum.accumulate(angle, axis=1)
        for i in range(top.shape[0]):
            first = np.searchsorted(top[i], elevations[order])
            hit = first < count
            distance[order[hit], k + i] = d[first[hit]]
    return distance


def height(parts, x, z):
    out = parts[-1].at(parts[-1].h, x, z, 1)
    for level in parts[-2::-1]:
        inside = level.holds(x, z, level.step * 4)
        if inside.any():
            out = np.where(inside, level.at(level.h, x, z, 1), out)
    return out


def pick(parts, name, x, z):
    """Licht oder Farbe an Punkten, immer aus der feinsten Stufe, die den Punkt enthält."""
    out = None
    for level in parts[::-1]:
        a = getattr(level, name)
        if a is None:
            continue
        value = level.at(a, x, z) if a.ndim == 2 else np.stack([level.at(a[..., c], x, z) for c in range(a.shape[2])], -1)
        if out is None:
            out = value
        else:
            inside = level.holds(x, z, level.step * 4)
            out = np.where(inside if a.ndim == 2 else inside[..., None], value, out)
    return out
