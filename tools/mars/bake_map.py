"""Berechnet aus den echten Mars-Daten die Karte: Höhen, Farbe, Licht, Umland und Horizont.
Zuerst tools/mars/fetch.py laufen lassen.

Aufruf: python -I tools/mars/bake_map.py <Datenordner> [Schritt ...]
Schritte (der Reihe nach, ohne Angabe alle): ground light textures wide outer horizon
Die Ergebnisse liegen in <Datenordner>/work. Danach packt tools/pack_terrain.gd sie für Godot ein.
"""
import os
import sys
import time
from concurrent.futures import ProcessPoolExecutor

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
from PIL import Image

from relief import ELEVATION, FLAT, SUN, TOWARDS, fine_relief, grid, light_in_photo, ndimage, shadow_edge, sky_open, slopes, smooth, sun_on, sun_visible, turn
from world import Level, gauss, height, levels, load, look_around, natural, pick, shine

HALF = 512.0  # halbe Kantenlänge der begehbaren Karte
FINE = 0.25  # Meter je Bildpunkt des Bodenbilds
MARGIN = 16.0
MID_HALF = 1536.0
FAR_HALF = 6144.0
OUTER_RADIUS = 6000.0  # hier endet das echte Umland, dahinter steht das Panorama
LANDER = (9.5, -15.0)  # wie Lander.SITE

DATA = sys.argv[1]
WORK = os.path.join(DATA, "work")


def put(name, a):
    np.save(os.path.join(WORK, name + ".npy"), a)


def get(name):
    return np.load(os.path.join(WORK, name + ".npy"))


def centers(half, step):
    return np.arange(-half + step / 2, half, step, dtype=np.float32)


def image(a, name):
    Image.fromarray((np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8)).save(os.path.join(WORK, name + ".png"), compress_level=1)


def brightness(rgb):
    lin = (rgb.astype(np.float32) / 255) ** 2.2
    return lin @ np.array([0.35, 0.40, 0.25], np.float32)


# ---- Boden: Höhen im Nahbereich ----

def ground():
    parts = levels(DATA)
    near = parts[0]
    half = HALF + MARGIN
    n = round(2 * half / FINE)
    x = centers(half, FINE)
    rgb = turn(load(DATA, "near_color")).transpose(1, 2, 0)
    h = grid(near.h, near.x0, 1.0, x[0], FINE, n)
    # Was das Höhenmodell nicht zeigt, verrät das Satellitenbild: Brocken, Rippel, Stufen.
    light = gauss(brightness(rgb), 1.1)
    h += fine_relief(light, FINE, 20.0)
    # Ebener Boden unter dem Landemodul
    d = np.hypot(x[None] - LANDER[0], x[:, None] - LANDER[1])
    level = float(h[d < 5].mean())
    w = smooth(5.0, 12.0, d)
    h = level * (1 - w) + h * w
    put("h25", h.astype(np.float32))

    # Mittlerer Bereich mit 0,75 m, gleiche Behandlung
    m = round(2 * MID_HALF / 0.75)
    mx = centers(MID_HALF, 0.75)
    raw = turn(load(DATA, "mid_color")).transpose(1, 2, 0)
    pixel = 3200.0 / raw.shape[0]
    mid_rgb = np.stack([grid(raw[..., c].astype(np.float32), -1600 + pixel / 2, pixel, mx[0], 0.75, m, 1) for c in range(3)], -1)
    mid = grid(near.h, near.x0, 1.0, mx[0], 0.75, m)
    mid += fine_relief(gauss(brightness(mid_rgb), 0.8), 0.75, 20.0)
    put("mid_h", mid.astype(np.float32))
    put("mid_rgb", mid_rgb)

    # Gitter für das Spiel: 1 m, am Kartenrand auf gerade Stücke von 8 m gebracht
    size = round(2 * HALF) + 1
    g = grid(gauss(h, 0.45 / FINE), x[0], FINE, -HALF, 1.0, size, 1)
    edge = np.minimum(np.arange(size), size - 1 - np.arange(size)).astype(np.float32)
    along = np.arange(size)
    for axis in (0, 1):
        for side in (0, -1):
            line = np.take(g, side, axis)
            change = np.interp(along, along[::8], line[::8]) - line
            fade = 1 - smooth(0, 14, edge)
            half_mask = (along < size / 2) if side == 0 else (along >= size / 2)
            change = np.outer(fade * half_mask, change)
            g += change if axis == 0 else change.T
    g = np.round(g * 256) / 256  # lässt sich viel besser komprimieren
    put("h1", g.astype(np.float32))
    g.astype(np.float32).tofile(os.path.join(WORK, "heights.bin"))
    gx, gz = slopes(g, 1.0)
    steep = np.degrees(np.arctan(np.hypot(gx, gz)))
    print("  Höhe %.1f bis %.1f m, steiler als 50 Grad: %.1f %%, Landeplatz %.1f Grad" % (
        g.min(), g.max(), 100 * (steep > 50).mean(), steep[482:542, 482:542].mean()))


# ---- Licht ----

def rim(outer_edge, outer, x):
    """Schattenhöhen der gröberen Stufe für die Ränder eines feineren Felds."""
    def around(elevation):
        k = min(range(len(outer_edge)), key=lambda i: abs(outer_edge[i][0] - elevation))
        n = len(x)
        a = np.full((n, n), -1e5, np.float32)
        a[-1] = outer.at(outer_edge[k][1], x, np.full(n, x[-1], np.float32))
        for i in (-1, -2, -3):
            a[:, i] = outer.at(outer_edge[k][1], np.full(n, x[i], np.float32), x)
        return a
    return around


def light():
    parts = levels(DATA)
    near, wide, whole, far = parts
    n = 1600  # 8 m, 12,8 km
    x = centers(6400, 8.0)
    big = Level(height([wide, whole, far], *np.meshgrid(x, x)), x[0], x[0], 8.0)
    spread, samples = 0.45, 5
    angles = [ELEVATION + np.radians(spread) * ((k + 0.5) / samples - 0.5) * 2 for k in range(samples)]
    big_edges = [(a, shadow_edge(big.h, 8.0, a)) for a in angles]
    big_sun = sun_on(big.h, 8.0)
    big_seen = sun_visible(big.h, 8.0, spread=spread, samples=samples)
    put("big_h", big.h)
    put("big_light", np.stack([big_sun * big_seen, sky_open(big.h, 8.0, 1200)], -1).astype(np.float32))

    mx = centers(MID_HALF, 0.75)
    mid = Level(get("mid_h"), mx[0], mx[0], 0.75)
    around = rim(big_edges, big, mx)
    mid_edges = [(a, shadow_edge(mid.h, 0.75, a, around(a))) for a in angles]
    seen = sun_visible(mid.h, 0.75, around, spread, samples)
    small = ndimage.zoom(mid.h, 0.25, order=1)
    ao = ndimage.zoom(sky_open(small, 3.0, 300), 4.0, order=1)
    put("mid_light", np.stack([sun_on(mid.h, 0.75) * seen, ao], -1).astype(np.float32))

    h = get("h25")
    fx = centers(HALF + MARGIN, FINE)
    seen = sun_visible(h, FINE, rim(mid_edges, mid, fx), spread, samples)
    small = ndimage.zoom(h, 0.25, order=1)
    ao = ndimage.zoom(sky_open(small, 1.0, 120), 4.0, order=1)
    put("near_light", np.stack([sun_on(h, FINE), seen, ao], -1).astype(np.float32))
    c = slice(2080, 2145)
    print("  Sonne am Landeplatz: %.2f sichtbar, Licht %.2f (eben wäre %.2f)" % (seen[c, c].mean(), sun_on(h, FINE)[c, c].mean(), FLAT))


# ---- Bilder ----

def ground_kinds(tint, h, step):
    """Wo dunkler Sand liegt und wo Fels durchkommt, je 0 bis 1."""
    bright = tint @ np.array([0.35, 0.40, 0.25], np.float32)
    warm = tint[..., 0] / np.maximum(tint[..., 2], 1e-3)
    soft = gauss(h, 1.5 / step)
    gx, gz = slopes(soft, step)
    steep = np.hypot(gx, gz)
    sand = smooth(2.35, 1.88, gauss(warm, 1.5 / step)) * smooth(0.19, 0.13, gauss(bright, 1.5 / step)) * smooth(0.55, 0.35, steep)
    # Kanten und Kuppen sind freigeweht, dort liegt der Fels offen.
    edge = (gauss(h, 0.8 / step) - gauss(h, 5.0 / step))
    rock = np.maximum(smooth(0.05, 0.28, edge), smooth(0.42, 0.75, steep))
    # Im Flachen liegt er dort frei, wo das Satellitenbild etwas heller ist als die Umgebung.
    lighter = gauss(bright, 1.5 / step) / np.maximum(gauss(bright, 22 / step), 1e-3)
    rock = np.maximum(rock, smooth(1.05, 1.16, lighter)) * (1 - sand)
    return gauss(sand, 0.6 / step), gauss(rock, 0.6 / step)


# Freigewehte Felsplatten rund um den Start (x, z, Radius), damit man sie gleich zu sehen bekommt
OUTCROPS = [(-4.5, -7.0, 6.0), (-17.0, -19.0, 9.0), (2.0, -29.0, 8.0), (17.0, -1.0, 6.5), (-9.0, 9.0, 6.0), (27.0, -27.0, 9.0),
            (-38.0, -30.0, 11.0), (14.0, 24.0, 9.0), (-30.0, 22.0, 10.0), (44.0, -8.0, 10.0)]


def outcrops():
    """Wie stark jede Stelle der begehbaren Karte (0,25 m Raster samt Rand) zu so einer Platte gehört."""
    rng = np.random.default_rng(3)
    x = centers(HALF + MARGIN, FINE)
    rough = sum(gauss(rng.standard_normal((len(x), len(x))).astype(np.float32), m / FINE) * m for m in (1.0, 3.0)) * 5
    total = np.zeros_like(rough)
    for cx, cz, r in OUTCROPS:
        j, i = np.abs(x - cz) < r * 1.7, np.abs(x - cx) < r * 1.7
        d = np.hypot(x[i][None] - cx, x[j][:, None] - cz) / r
        part = np.ix_(j, i)
        total[part] = np.maximum(total[part], smooth(0.0, 0.16, 1 - d + rough[part]))
    return total


def textures():
    rgb = turn(load(DATA, "near_color")).transpose(1, 2, 0)
    h, lit = get("h25"), get("near_light")
    tint = natural(rgb, light_in_photo(h, FINE))
    c = slice(round(MARGIN / FINE), -round(MARGIN / FINE))
    sand, rock = ground_kinds(tint, h, FINE)
    bare = outcrops() * (1 - sand)
    rock = np.maximum(rock, bare)
    tint = tint * (1 + bare[..., None] * np.array([0.03, 0.09, 0.15], np.float32))  # Fels ist blasser als Staub
    put("near_tint", tint[c, c].astype(np.float16))
    half = lambda a: a[c, c].reshape(2048, 2, 2048, 2).mean((1, 3))
    # Farbe und Licht getrennt: Zusammen in einem Bild gäbe es beim Verdichten bunte Flecken.
    image(np.dstack([np.sqrt(half(tint[..., k] * lit[..., 2] ** 0.5)) for k in range(3)]), "ground_color")
    image(lit[c, c, 0] * lit[c, c, 1], "ground_light")
    image(np.dstack([half(sand), half(rock), np.zeros((2048, 2048)), half(lit[..., 1])]), "ground_info")

    tint = natural(get("mid_rgb"), light_in_photo(get("mid_h"), 0.75))
    lit = get("mid_light")
    put("mid_tint", tint.astype(np.float16))
    image(np.dstack([np.sqrt(tint * lit[..., 1:2] ** 0.5), lit[..., 0]]), "ground_mid")


# ---- Umland als Dreiecksnetz ----

def wide_ground():
    """Umland bis 6 km: Höhen, Farbe und Licht mit 3 m Auflösung."""
    parts = levels(DATA)
    n = 4096
    x = centers(FAR_HALF, 3.0)
    raw = turn(load(DATA, "wide_color"))
    pixel = 12800.0 / raw.shape[1]
    rgb = np.stack([grid(raw[c].astype(np.float32), -6400 + pixel / 2, pixel, x[0], 3.0, n, 1) for c in range(3)], -1)
    known = ndimage.minimum_filter((rgb.sum(-1) > 6).astype(np.float32), 9) > 0.5
    colored = known & (ndimage.uniform_filter(rgb.max(-1) - rgb.min(-1), 9) > 7)
    # Manche Bildstreifen sind nur grau, manche fehlen ganz: Farbe aus der Umgebung ergänzen.
    around = np.zeros_like(rgb)
    small = lambda a: a.reshape(n // 16, 16, n // 16, 16).mean((1, 3))
    for c in range(3):
        value, weight = small(np.where(colored, rgb[..., c], 0)), small(colored.astype(np.float32))
        blurred = sum(gauss(value, k) * w for k, w in ((3, 1.0), (12, 0.05), (45, 0.002)))
        total = sum(gauss(weight, k) * w for k, w in ((3, 1.0), (12, 0.05), (45, 0.002)))
        around[..., c] = ndimage.zoom(blurred / np.maximum(total, 1e-6), 16, order=1)
    gray = rgb.mean(-1, keepdims=True) / np.maximum(gauss(np.where(known, rgb.mean(-1), 0), 60)
                                                    / np.maximum(gauss(known.astype(np.float32), 60), 1e-3), 1)[..., None]
    filled = np.where(known[..., None], around * gray, around)
    w = gauss(colored.astype(np.float32), 4)[..., None]
    rgb = rgb * w + filled * (1 - w)

    h = height(parts, *np.meshgrid(x, x))
    relief = fine_relief(gauss(brightness(rgb), 0.8), 3.0, 45.0) * gauss(known.astype(np.float32), 12)
    h = gauss(h, 2.2) + relief
    big = get("big_h")
    bx = centers(6400, 8.0)
    outside = Level(big, bx[0], bx[0], 8.0)
    angles = [ELEVATION + np.radians(0.45) * ((k + 0.5) / 5 - 0.5) * 2 for k in range(5)]
    around_edges = rim([(a, shadow_edge(big, 8.0, a)) for a in angles], outside, x)
    lit = sun_on(h, 3.0) * sun_visible(h, 3.0, around_edges, 0.45, 5)
    ao = Level(get("big_light")[..., 1], bx[0], bx[0], 8.0)
    tint = natural(rgb, light_in_photo(h, 3.0)) * (ao.at(ao.h, *np.meshgrid(x, x)) ** 0.5)[..., None]
    put("far_h", h.astype(np.float32))
    put("far_tint", tint.astype(np.float16))
    image(np.dstack([np.sqrt(tint), lit]), "ground_far")


def outer():
    """Dreiecksnetz rund um die Karte: fein, wo man genau hinsieht, sonst grob."""
    from scipy.spatial import Delaunay
    h1 = get("h1")
    mx, fx = centers(MID_HALF, 0.75), centers(FAR_HALF, 3.0)
    mid = Level(gauss(get("mid_h"), 1.2), mx[0], mx[0], 0.75)
    far = Level(get("far_h"), fx[0], fx[0], 3.0)

    def high(x, z):
        away = np.maximum(np.abs(x), np.abs(z))
        w = smooth(MID_HALF - 60, MID_HALF - 8, away)
        return mid.at(mid.h, x, z) * (1 - w) + far.at(far.h, x, z) * w

    along = np.arange(-HALF, HALF, 8.0)
    ring = np.concatenate([np.stack([along, np.full_like(along, -HALF)], 1), np.stack([np.full_like(along, HALF), along], 1),
                           np.stack([-along, np.full_like(along, HALF)], 1), np.stack([np.full_like(along, -HALF), -along], 1)])
    ring_h = h1[(ring[:, 1] + HALF).astype(int), (ring[:, 0] + HALF).astype(int)]
    inside = ring * (1 - 8 / HALF)  # hält das Netz an der Kante sauber, fällt nachher weg
    t = np.linspace(0, 2 * np.pi, 480, endpoint=False)
    circle = np.stack([np.sin(t), np.cos(t)], 1) * OUTER_RADIUS

    def lattice(half, step, hole, radius=None):
        v = np.arange(-half + step / 2, half, step)
        p = np.stack(np.meshgrid(v, v), -1).reshape(-1, 2)
        away = np.abs(p).max(1)
        keep = away > hole
        if radius:
            keep &= np.hypot(p[:, 0], p[:, 1]) < radius
        return p[keep]

    candidates = np.concatenate([lattice(720, 4.0, HALF + 5), lattice(MID_HALF, 9.0, 720),
                                 lattice(OUTER_RADIUS, 26.0, MID_HALF, OUTER_RADIUS - 30)])
    ch = high(candidates[:, 0], candidates[:, 1])
    # Erlaubter Fehler wächst mit der Entfernung zur begehbaren Karte.
    gap = np.hypot(*np.maximum(np.abs(candidates) - 500, 0).T)
    allowed = 0.10 + 0.0021 * gap
    start = lattice(OUTER_RADIUS, 420.0, HALF + 60, OUTER_RADIUS - 200)
    points = np.concatenate([ring, inside, circle, start])
    ph = np.concatenate([ring_h, ring_h, high(circle[:, 0], circle[:, 1]), high(start[:, 0], start[:, 1])])
    for turn_no in range(30):
        mesh = Delaunay(points)
        where = mesh.find_simplex(candidates)
        ok = where >= 0
        tr = mesh.transform[where]
        b = np.einsum("ijk,ik->ij", tr[:, :2], candidates - tr[:, 2])
        corner = ph[mesh.simplices[where]]
        guess = (b * corner[:, :2]).sum(1) + (1 - b.sum(1)) * corner[:, 2]
        error = np.where(ok, np.abs(guess - ch) / allowed, 0)
        best = np.lexsort((-error, where))
        first = np.unique(where[best], return_index=True)[1]
        chosen = best[first]
        chosen = chosen[error[chosen] > 1]
        if len(chosen) == 0:
            break
        points = np.concatenate([points, candidates[chosen]])
        ph = np.concatenate([ph, ch[chosen]])
    tri = mesh.simplices
    middle = points[tri].mean(1)
    tri = tri[np.abs(middle).max(1) > HALF]
    a, b, c = points[tri[:, 0]], points[tri[:, 1]], points[tri[:, 2]]
    cross = (b[:, 0] - a[:, 0]) * (c[:, 1] - a[:, 1]) - (b[:, 1] - a[:, 1]) * (c[:, 0] - a[:, 0])
    tri[cross < 0] = tri[cross < 0][:, ::-1]  # von oben gesehen im Uhrzeigersinn, wie Godot es will

    # Boden-Arten je Ecke, für die Nahstruktur kurz hinter dem Kartenrand
    sand, rock = ground_kinds(get("mid_tint").astype(np.float32), mid.h, 0.75)
    close = np.abs(points).max(1) < MID_HALF - 5
    kinds = np.stack([np.where(close, mid.at(k, points[:, 0], points[:, 1]), 0) for k in (sand, rock)], 1)

    # Schürze an der Innenkante, verdeckt Ritzen zur Karte
    k = len(ring)
    n = len(points)
    points = np.concatenate([points, ring])
    ph = np.concatenate([ph, ring_h - 8.0])
    kinds = np.concatenate([kinds, kinds[:k]])
    i, j = np.arange(k), (np.arange(k) + 1) % k
    tri_skirt = np.concatenate([np.stack([i, j, n + j], 1), np.stack([i, n + j, n + i], 1)])
    tri = np.concatenate([tri, tri_skirt, tri_skirt[:, ::-1]])

    # In Kacheln teilen, damit nur gezeichnet wird, was im Blick liegt
    middle = points[tri].mean(1)
    r = np.hypot(middle[:, 0], middle[:, 1])
    ring_no = np.digitize(r, [900, 2000])
    sectors = np.array([12, 10, 10])[ring_no]
    tile = ring_no * 100 + (np.floor((np.arctan2(middle[:, 0], middle[:, 1]) / (2 * np.pi) + 0.5) * sectors) % sectors).astype(int)
    with open(os.path.join(WORK, "outer.bin"), "wb") as f:
        tiles = np.unique(tile)
        np.array([len(tiles)], np.int32).tofile(f)
        for t in tiles:
            part = tri[tile == t]
            used, index = np.unique(part, return_inverse=True)
            np.array([t < 100, len(used), index.size], np.int32).tofile(f)
            np.stack([points[used, 0], ph[used], points[used, 1]], 1).astype(np.float32).tofile(f)
            np.concatenate([kinds[used], np.zeros((len(used), 1)), np.ones((len(used), 1))], 1).astype(np.float32).tofile(f)
            index.astype(np.int32).tofile(f)
    print("  Umland: %d Dreiecke in %d Kacheln, %d Runden, je Ring %s" % (len(tri), len(tiles), turn_no + 1, np.bincount(ring_no)))


# ---- Horizont ----

HORIZON_SIZE = (8192, 640)
HAZE = 1 / 12000.0  # wie HAZE in shaders/atmosphere.gdshaderinc
# Licht wie in shaders/atmosphere.gdshaderinc
SUN_LIGHT = np.array([3.0, 2.36, 1.71], np.float32)
SKY_LIGHT = np.array([0.42, 0.25, 0.155], np.float32)


def horizon_part(args):
    first, last, eye, elevations = args
    parts = levels(DATA)[1:]
    shine(parts)
    wide, whole, far = parts
    raw = turn(load(DATA, "far_color")).transpose(1, 2, 0)
    pixel = 231.5427
    photo = Level(np.zeros(raw.shape[:2], np.float32), -499.5 * pixel, -499.5 * pixel, pixel)
    tint = gauss(natural(raw), (0.7, 0.7, 0))
    close = Level(np.zeros((4096, 4096), np.float32), -FAR_HALF + 1.5, -FAR_HALF + 1.5, 3.0)
    near_tint = get("far_tint").astype(np.float32)
    # Beide Farbquellen auf die gleiche Helligkeit bringen
    x = centers(5500, 200.0)
    gx, gz = np.meshgrid(x, x)
    scale = np.array([close.at(gauss(near_tint[..., c], 20), gx, gz).mean() / photo.at(tint[..., c], gx, gz).mean() for c in range(3)])
    tint *= scale

    n = HORIZON_SIZE[0]
    az = (np.arange(first, last) + 0.5) / n * 2 * np.pi - np.pi
    d = look_around(parts, eye, az, elevations, OUTER_RADIUS, 200000.0, 2600)
    hit = np.isfinite(d)
    d = np.where(hit, d, 1e6)
    x, z = np.sin(az)[None] * d + eye[0], -np.cos(az)[None] * d + eye[2]
    light = pick(parts, "light", x, z)
    color = np.stack([photo.at(tint[..., c], x, z, 1) for c in range(3)], -1)
    inside = smooth(6100, 5900, np.maximum(np.abs(x), np.abs(z)))[..., None]
    if inside.any():
        color = np.stack([close.at(near_tint[..., c], x, z) for c in range(3)], -1) * inside + color * (1 - inside)
    clear = np.where(hit, np.exp(-d * HAZE), 0)
    lit = color * (SKY_LIGHT + SUN_LIGHT * light[..., None]) * clear[..., None]
    return np.dstack([lit, clear]).astype(np.float32), d[hit].max() if hit.any() else 0


def horizon():
    parts = levels(DATA)[1:]
    eye = (0.0, 25.0, 0.0)
    t = np.linspace(-np.pi, np.pi, 1440)
    seen = look_around(parts, eye, t, np.radians(np.linspace(-15, 20, 700)), OUTER_RADIUS, 200000.0, 1500)
    top = np.linspace(-15, 20, 700)[np.isfinite(seen).any(1)].max()
    edge = height(parts, np.sin(t) * OUTER_RADIUS, -np.cos(t) * OUTER_RADIUS)
    low, high = float(edge.min()) - 60.0, OUTER_RADIUS * np.tan(np.radians(top)) + eye[1] + 30.0
    w, h = HORIZON_SIZE
    y = high + (low - high) * (np.arange(h) + 0.5) / h
    elevations = np.arctan2(y - eye[1], OUTER_RADIUS)
    step = w // 4
    with ProcessPoolExecutor(4) as pool:
        result = list(pool.map(horizon_part, [(k * step, (k + 1) * step, eye, elevations) for k in range(4)]))
    a = np.concatenate([r[0] for r in result], 1)
    put("horizon", a)
    np.savetxt(os.path.join(WORK, "horizon.txt"), [low, high])
    print("  Horizont: %.0f bis %.0f m hoch auf %.0f m Abstand, höchster Berg %.1f Grad, fernster Punkt %.0f km" % (
        low, high, OUTER_RADIUS, top, max(r[1] for r in result) / 1000))
    image(np.dstack([np.sqrt(np.clip(a[..., :3], 0, 1)), a[..., 3]]), "horizon")


STEPS = {}
if __name__ == "__main__":
    os.makedirs(WORK, exist_ok=True)
    STEPS.update(ground=ground, light=light, textures=textures, wide=wide_ground, outer=outer, horizon=horizon)
    for step in sys.argv[2:] or STEPS:
        start = time.time()
        print(step, flush=True)
        STEPS[step]()
        print("  fertig nach %.0f s" % (time.time() - start), flush=True)
