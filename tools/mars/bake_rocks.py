"""Berechnet die Felsen: acht Formen samt Oberfläche, ihre Verteilung auf der Karte und ihre Schatten
für die Ferne. Braucht die Ergebnisse von bake_map.py (ground light textures).

Aufruf: python -I tools/mars/bake_rocks.py <Datenordner> [shapes place]
Danach packt tools/pack_terrain.gd alles für Godot ein (rocks, rock_look, rock_shadows).

Jede Form ist sternförmig: Zu jeder Richtung vom Mittelpunkt aus gehört genau ein Abstand. Dadurch
passt die ganze Oberfläche ohne Nähte auf ein quadratisches Bild (Oktaeder-Abbildung), und alle
Feinheitsstufen teilen sich dasselbe Bild.
"""
import os
import sys
import time
from concurrent.futures import ProcessPoolExecutor

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
from PIL import Image
from scipy.spatial import ConvexHull

from relief import ELEVATION, TOWARDS, ndimage, shadow_edge, slopes, smooth

WORK = os.path.join(sys.argv[1], "work")
gauss = ndimage.gaussian_filter

SHAPES = 8
TILE = 512  # Bildpunkte je Form im Sammelbild, 4 Formen nebeneinander
PAD = 8  # Rand um jede Form, damit sich Nachbarn nicht vermischen
CORNERS = [180, 64, 26, 14]  # Eckpunkte je Feinheitsstufe

SMALL, MEDIUM, LARGE = 0, 1, 2
CELL = {MEDIUM: 96.0, LARGE: 128.0}  # Kantenlänge der Kartenquadrate
SHAPES_PER_CELL = 2
# Muster aus kleinen Steinen, wie Rocks.SMALL_CELL und PEBBLE_CELL: Kantenlänge, Steine je Muster,
# kleinster und größter Radius. Wie viele davon liegen bleiben, sagt die Dichtekarte.
PATTERNS = ((32.0, 150, 0.055, 0.21), (8.0, 340, 0.020, 0.060))
EDGE = 505.0
LANDER = (9.5, -15.0)  # wie Lander.SITE
CLEAR_LANDER = {SMALL: 4.5, MEDIUM: 11.0, LARGE: 30.0}
CLEAR_START = {SMALL: 1.0, MEDIUM: 5.0, LARGE: 22.0}
# Von Hand gesetzte Brocken (x, z, Radius) rund um den Start, damit der erste Blick interessant ist
PLACED = [(-11.0, -23.0, 1.25), (-13.2, -21.4, 0.6), (31.0, -21.0, 1.7), (28.4, -23.2, 0.75), (4.0, -46.0, 1.1), (-34.0, -9.0, 2.0),
          (-31.5, -5.8, 0.9), (-7.0, 27.0, 1.5), (25.0, 20.0, 1.2), (43.0, -52.0, 2.2), (-24.0, -58.0, 1.6)]


# ---- Formen ----

def direction(u, v):
    """Oktaeder-Abbildung: Bildstelle (-1 bis 1) zu Richtung. Über den Rand hinaus geht es richtig weiter."""
    for _ in range(2):
        out = np.abs(u) > 1
        u, v = np.where(out, np.sign(u) * (2 - np.abs(u)), u), np.where(out, -v, v)
        out = np.abs(v) > 1
        u, v = np.where(out, -u, u), np.where(out, np.sign(v) * (2 - np.abs(v)), v)
    y = 1 - np.abs(u) - np.abs(v)
    x = np.where(y < 0, (1 - np.abs(v)) * np.where(u < 0, -1, 1), u)
    z = np.where(y < 0, (1 - np.abs(u)) * np.where(v < 0, -1, 1), v)
    d = np.stack([x, y, z], -1)
    return d / np.linalg.norm(d, axis=-1, keepdims=True)


def place_on_image(d):
    """Umkehrung von direction()."""
    d = d / np.abs(d).sum(-1, keepdims=True)
    x, y, z = d[..., 0], d[..., 1], d[..., 2]
    u = np.where(y < 0, (1 - np.abs(z)) * np.where(x < 0, -1, 1), x)
    v = np.where(y < 0, (1 - np.abs(x)) * np.where(z < 0, -1, 1), z)
    return u, v


class Noise:
    """Wolkiges Rauschen im Raum, Streuung 1."""

    def __init__(self, rng, size=96, slope=2.6):
        k = np.sqrt(sum(np.meshgrid(np.fft.fftfreq(size) ** 2, np.fft.fftfreq(size) ** 2, np.fft.rfftfreq(size) ** 2, indexing="ij"))) * size
        gain = np.where(k >= 3, 1 / np.maximum(k, 1) ** slope, 0)
        a = np.fft.irfftn(np.fft.rfftn(rng.standard_normal((size,) * 3)) * gain, (size,) * 3, axes=(0, 1, 2))
        self.a, self.size = (a / a.std()).astype(np.float32), size

    def __call__(self, p, waves):
        """`waves` = etwa so viele Beulen auf der Länge 1."""
        return ndimage.map_coordinates(self.a, (p.reshape(-1, 3) * waves * self.size / 6 + 31.7).T, order=1,
                                       mode="grid-wrap").reshape(p.shape[:-1])


class Shape:
    """Ein Fels aus Ebenen (Bruchflächen), Schichten, Rauschen und Löchern."""

    def __init__(self, number):
        self.rng = rng = np.random.default_rng(100 + number)
        kind = ["block", "block", "wedge", "slab", "slab", "round", "boulder", "block"][number]
        self.noise = Noise(rng)
        half = {"block": (0.95, 0.72, 0.8), "wedge": (1.0, 0.8, 0.72), "slab": (1.0, 0.42, 0.85), "round": (0.9, 0.8, 0.85), "boulder": (0.95, 0.62, 0.78)}[kind]
        half = np.array(half) * rng.uniform(0.9, 1.1, 3)
        normals, distances = [], []
        for axis in range(3):
            for side in (-1, 1):
                n = np.eye(3)[axis] * side + rng.normal(0, 0.20 if kind != "wedge" else 0.26, 3)
                normals.append(n / np.linalg.norm(n))
                distances.append(half[axis] * rng.uniform(0.85, 1.05))
        for _ in range({"block": 3, "wedge": 2, "slab": 2, "round": 0, "boulder": 2}[kind]):  # große Bruchflächen, sonst wirkt er wie ein Ziegel
            n = rng.normal(size=3)
            n /= np.linalg.norm(n)
            normals.append(n)
            distances.append(np.abs(n) @ half * rng.uniform(0.44, 0.62))
        for _ in range({"block": 20, "wedge": 18, "slab": 18, "round": 30, "boulder": 26}[kind]):  # abgeschlagene Ecken
            n = rng.normal(size=3)
            n /= np.linalg.norm(n)
            normals.append(n)
            distances.append(np.abs(n) @ half * rng.uniform(*{"block": (0.64, 0.92), "wedge": (0.60, 0.88), "slab": (0.68, 0.95), "round": (0.60, 0.74), "boulder": (0.62, 0.80)}[kind]))
        self.normals, self.distances = np.array(normals), np.array(distances)
        self.sharp = {"block": 38, "wedge": 34, "slab": 30, "round": 14, "boulder": 20}[kind]
        self.rough = {"block": 1.0, "wedge": 1.05, "slab": 0.9, "round": 1.25, "boulder": 1.15}[kind]
        # Schichten: waagrechte Lagen, die unterschiedlich weit zurückgewittert sind
        self.layered = {"block": 0.045 if number != 0 else 0.015, "wedge": 0.03, "slab": 0.085, "round": 0.0, "boulder": 0.02}[kind]
        edges = np.cumsum(rng.uniform(0.035, 0.16, 60)) - 2.4
        depth = rng.uniform(0, 1, 60) ** 1.5
        fine = np.linspace(-1.6, 1.6, 3000)
        index = np.searchsorted(edges, fine).clip(0, 59)
        self.table = fine, gauss(depth[index], 5), gauss(rng.uniform(0.78, 1.14, 60)[index], 4)
        self.bed = np.array([rng.normal(0, 0.10), 1, rng.normal(0, 0.10)])
        self.bed /= np.linalg.norm(self.bed)
        count = {"round": 90}.get(kind, 7)
        c = rng.normal(size=(count, 3))
        self.pits = c / np.linalg.norm(c, axis=1)[:, None], rng.uniform(0.035, 0.13, count), rng.uniform(0.02, 0.055, count)
        self.scale = 1.0
        t = np.linspace(-1, 1, 160)
        self.scale = 1 / self.radius(direction(*np.meshgrid(t, t))).max()

    def layer_at(self, p):
        return p @ self.bed + 0.035 * self.noise(p, 1.6)

    def radius(self, d):
        flat = d.reshape(-1, 3)
        r = np.empty(len(flat), np.float32)
        for k in range(0, len(flat), 60000):
            part = flat[k:k + 60000]
            r[k:k + 60000] = ((np.maximum(part @ self.normals.T, 0) / self.distances) ** self.sharp).sum(1) ** (-1 / self.sharp)
        p = flat * r[:, None]
        side = 1 - (flat @ self.bed) ** 2
        r = r * (1 - self.layered * np.interp(self.layer_at(p), self.table[0], self.table[1]) * smooth(0.15, 0.7, side))
        # Abgeplatzte Stellen: Das Rauschen springt in Stufen, die Kanten dazwischen sind scharf.
        chips = self.noise(p, 1.5) * 1.3
        chips = np.floor(chips) + smooth(0.0, 0.22, chips - np.floor(chips))
        r += self.rough * (0.028 * self.noise(p, 0.9) + 0.017 * chips + 0.0085 * self.noise(p, 4.2) + 0.0034 * self.noise(p, 11.0))
        for c, wide, deep in zip(*self.pits):
            away = 2 - 2 * (flat @ c)
            near = away < (2.2 * wide) ** 2
            r[near] -= deep * np.exp(-(away[near] / (wide * wide)) ** 1.5)
        return (r * self.scale).reshape(d.shape[:-1]).astype(np.float32)


def mesh_of(shape, corners):
    """Dreiecksnetz mit wenigen Ecken: immer dort eine Ecke dazu, wo der Fehler am größten ist."""
    k = np.arange(5000) + 0.5
    y, a = 1 - 2 * k / 5000, k * 2.399963
    d = np.stack([np.cos(a) * np.sqrt(1 - y * y), y, np.sin(a) * np.sqrt(1 - y * y)], 1)
    r = shape.radius(d)
    chosen = list(np.unique([np.argmax(d @ c) for c in np.concatenate([np.eye(3), -np.eye(3), direction(*np.meshgrid([-.5, .5], [-.5, .5])).reshape(-1, 3)])]))
    while True:
        corner = d[chosen] * r[chosen][:, None]
        tri = ConvexHull(d[chosen]).simplices
        a, b, c = corner[tri[:, 0]], corner[tri[:, 1]], corner[tri[:, 2]]
        n = np.cross(b - a, c - a)
        flip = (n * a).sum(1) < 0
        tri[flip] = tri[flip][:, ::-1]
        if len(chosen) >= corners:
            return corner.astype(np.float32), tri[:, ::-1].astype(np.int32)  # im Uhrzeigersinn, wie Godot es will
        a, b, c = d[chosen][tri[:, 0]], d[chosen][tri[:, 1]], d[chosen][tri[:, 2]]
        inside = np.minimum(np.minimum(d @ np.cross(a, b).T, d @ np.cross(b, c).T), d @ np.cross(c, a).T)
        where = inside.argmax(1)
        a, b, c = corner[tri[where, 0]], corner[tri[where, 1]], corner[tri[where, 2]]
        n = np.cross(b - a, c - a)
        reach = (n * a).sum(1) / (n * d).sum(1)
        error = np.abs(reach - r)
        error[chosen] = 0
        order = np.argsort(-error)
        used = set()
        for i in order[:200]:
            if where[i] not in used:
                used.add(where[i])
                chosen.append(i)
            if len(used) >= max(1, min(8, len(chosen) // 6)) or len(chosen) >= corners:
                break


def make_shape(number):
    shape = Shape(number)
    content = TILE - 2 * PAD
    t = (np.arange(-PAD, TILE - PAD) + 0.5) / content * 2 - 1
    u, v = np.meshgrid(t, t)
    d = direction(u, v)
    r = shape.radius(d)
    p = d * r[..., None]
    n = np.cross(np.gradient(p, axis=0), np.gradient(p, axis=1))
    n /= np.maximum(np.linalg.norm(n, axis=-1, keepdims=True), 1e-9)
    n *= np.where((n * d).sum(-1, keepdims=True) < 0, -1, 1)

    # Verschattung in Ritzen: Wie viel vom Halbraum über jedem Punkt ist frei?
    rng = np.random.default_rng(1)
    open_sky, weight = np.zeros_like(r), 0
    for k in range(28):
        w = rng.normal(size=3)
        w = w / np.linalg.norm(w)
        way = n + w * 0.97
        way /= np.linalg.norm(way, axis=-1, keepdims=True)
        free = np.ones_like(r)
        for far in (0.03, 0.07, 0.14, 0.26):
            q = p + n * 0.006 + way * far
            long = np.linalg.norm(q, axis=-1)
            qu, qv = place_on_image(q / long[..., None])
            at = [(qv + 1) / 2 * content - 0.5 + PAD, (qu + 1) / 2 * content - 0.5 + PAD]
            free = np.minimum(free, smooth(-0.02, 0.012, long - ndimage.map_coordinates(r, at, order=1, mode="nearest")))
        open_sky += free
        weight += 1
    open_sky /= weight
    worn = smooth(-0.004, 0.010, r - gauss(r, 5))  # abgeriebene Kanten sind heller
    tone = np.interp(shape.layer_at(p), shape.table[0], shape.table[2]) if shape.layered > 0.02 else 1.0
    tone = tone * (1 + 0.09 * shape.noise(p, 1.4) + 0.06 * shape.noise(p, 6.0)) * (0.86 + 0.28 * worn)
    look = np.dstack([n * 0.5 + 0.5, np.clip(tone * (0.25 + 0.75 * open_sky) * 0.6, 0.02, 1)])
    return look.astype(np.float32), [mesh_of(shape, c) for c in CORNERS], open_sky.mean()


def shapes():
    with ProcessPoolExecutor(4) as pool:
        result = list(pool.map(make_shape, range(SHAPES)))
    sheet = np.vstack([np.hstack([result[row * 4 + k][0] for k in range(4)]) for row in range(SHAPES // 4)])
    Image.fromarray((np.clip(sheet, 0, 1) * 255 + 0.5).astype(np.uint8)).save(os.path.join(WORK, "rock_look.png"), compress_level=1)
    np.savez(os.path.join(WORK, "rock_shapes.npz"), **{
        "%s%d_%d" % (name, s, lod): mesh[k] for s, (_, meshes, _) in enumerate(result)
        for lod, mesh in enumerate(meshes) for k, name in enumerate(("points", "index"))})
    print("  %d Formen, Dreiecke je Stufe: %s, freier Himmel im Mittel %.2f" % (
        SHAPES, [len(m[1]) for m in result[0][1]], np.mean([r[2] for r in result])))


# ---- Verteilung ----

def cloud(rng, meters, octaves=3):
    """Weiches Rauschen über die Karte (1 m Raster), gleichmäßig von 0 bis 1 verteilt."""
    total = np.zeros((1024, 1024), np.float32)
    for k in range(octaves):
        total += gauss(rng.standard_normal((1024, 1024)).astype(np.float32), meters / 2.5 / 2 ** k, mode="wrap") * meters / 2 ** k / 2 ** k
    flat = np.argsort(np.argsort(total.ravel(), kind="stable"), kind="stable")
    return (flat / flat.size).reshape(total.shape).astype(np.float32)


class Site:
    """Alles, was man über den Boden wissen muss, um Felsen darauf zu verteilen."""

    def __init__(self):
        self.h = np.load(os.path.join(WORK, "h1.npy"))
        gx, gz = slopes(self.h, 1.0)
        self.gx, self.gz = gx, gz
        info = np.asarray(Image.open(os.path.join(WORK, "ground_info.png"))).astype(np.float32) / 255
        info = info.reshape(1024, 2, 1024, 2, 4).mean((1, 3))
        self.sand, self.rock = info[..., 0], info[..., 1]
        steep = np.hypot(gx, gz)[:1024, :1024]
        self.steep = steep
        cliff = smooth(0.55, 0.9, steep)
        below = smooth(-1.0, 4.0, gauss(self.h, 14)[:1024, :1024] - self.h[:1024, :1024])
        # Geröll sammelt sich unterhalb steiler Hänge.
        self.talus = np.clip(gauss(cliff, 9) * 3.0, 0, 1) * (0.25 + 0.75 * below) * smooth(0.95, 0.6, steep)

    def at(self, a, x, z):
        return a[np.clip((z + 512).astype(int), 0, 1023), np.clip((x + 512).astype(int), 0, 1023)]

    def ground(self, x, z):
        return ndimage.map_coordinates(self.h, [z + 512, x + 512], order=1, mode="nearest")

    def normal(self, x, z):
        n = np.stack([-ndimage.map_coordinates(self.gx, [z + 512, x + 512], order=1), np.ones_like(x),
                      -ndimage.map_coordinates(self.gz, [z + 512, x + 512], order=1)], -1)
        return n / np.linalg.norm(n, axis=-1, keepdims=True)


def scatter(rng, site, density, count):
    """Zufällige Stellen, so dicht wie `density` (1 m Raster) es vorgibt."""
    p = density.ravel().astype(np.float64)
    cell = rng.choice(p.size, count, p=p / p.sum())
    x = cell % 1024 + rng.uniform(size=count) - 512
    z = cell // 1024 + rng.uniform(size=count) - 512
    return x, z


def power(rng, count, small, large, k):
    q = rng.uniform(size=count)
    return (small ** -k + q * (large ** -k - small ** -k)) ** (-1 / k)


def turns(axis, angle):
    """Drehmatrizen um beliebige Achsen."""
    axis = axis / np.linalg.norm(axis, axis=-1, keepdims=True)
    c, s = np.cos(angle), np.sin(angle)
    x, y, z = axis.T
    t = 1 - c
    return np.stack([np.stack([t * x * x + c, t * x * y - s * z, t * x * z + s * y], -1),
                     np.stack([t * x * y + s * z, t * y * y + c, t * y * z - s * x], -1),
                     np.stack([t * x * z - s * y, t * y * z + s * x, t * z * z + c], -1)], -2)


def lay_down(rng, shape, x, y, z, r, normal):
    """Felsen drehen, strecken und halb im Boden versenken. Liefert Drehung, Mitte und Überstand."""
    n = len(x)
    meshes = np.load(os.path.join(WORK, "rock_shapes.npz"))
    slab = np.isin(shape, (3, 4))
    # Platten liegen flach, Blöcke beliebig gekippt
    a = rng.uniform(0, 2 * np.pi, n)
    m = turns(np.stack([np.cos(a), np.zeros(n), np.sin(a)], 1), np.where(slab, rng.normal(0, 0.10, n), rng.normal(0, 0.30, n)))
    m = m @ turns(np.tile([0, 1.0, 0], (n, 1)), rng.uniform(0, 2 * np.pi, n))
    m = m @ turns(np.tile([1.0, 0, 0], (n, 1)), np.where(slab, 0, rng.integers(0, 2, n)) * np.pi)
    if normal is not None:
        up = normal * 0.6 + [0, 0.4, 0]
        m = turns(np.cross([0, 1.0, 0], up) + [1e-6, 0, 0], np.arccos(np.clip(up[:, 1] / np.linalg.norm(up, axis=1), -1, 1))) @ m
    m = m * (np.stack([rng.uniform(0.85, 1.2, n), rng.uniform(0.7, 1.05, n), rng.uniform(0.8, 1.15, n)], 1) * r[:, None])[:, None, :]
    tall = np.zeros(n)
    for s in range(SHAPES):
        mine = shape == s
        if mine.any():
            tall[mine] = np.einsum("nj,kj->nk", m[mine][:, 1], meshes["points%d_1" % s]).max(1)
    deep = tall * np.where(slab, rng.uniform(0.0, 0.35, n), rng.uniform(-0.45, 0.25, n))
    # Gerundet lässt es sich besser verdichten.
    return np.round(m * 4096) / 4096, np.round(np.stack([x, y - deep, z], 1) * 512) / 512, tall - deep


def place():
    rng = np.random.default_rng(7)
    site = Site()
    bare = 1 - 0.985 * smooth(0.25, 0.6, site.sand)  # auf Sand liegt fast nichts
    not_steep = smooth(0.85, 0.55, site.steep)
    patch, spot = cloud(rng, 60), cloud(rng, 14)

    # Mittlere: dort, wo das Satellitenbild einzelne Buckel zeigt
    h25 = np.load(os.path.join(WORK, "h25.npy"))[64:-64, 64:-64]
    lump = gauss(h25, 1.2) - gauss(h25, 7)
    peak = (ndimage.maximum_filter(lump, 9) == lump) & (lump > 0.02)
    pz, px = np.nonzero(peak)
    size = lump[pz, px]
    x, z = (px + 0.5) / 4 - 512, (pz + 0.5) / 4 - 512
    chance = site.at(bare * not_steep * (0.12 + 0.88 * smooth(0.35, 0.9, patch)) + 0.9 * site.talus, x, z) * size ** 1.5
    pick = rng.choice(len(x), 7000, replace=False, p=chance / chance.sum())
    x1, z1, r1 = x[pick], z[pick], np.clip(size[pick] * 3.6 * rng.uniform(0.7, 1.35, len(pick)), 0.2, 0.68)
    # dazu frei verstreute, rund um den Start etwas mehr
    v = np.arange(1024) - 511.5
    welcome = np.exp(-(np.hypot(v[None], v[:, None]) / 70) ** 2)
    x2, z2 = scatter(rng, site, bare * not_steep * (0.12 + smooth(0.45, 1.0, patch) ** 2 + 0.5 * welcome) + 2.2 * site.talus + 0.5 * site.rock * bare * not_steep, 7000)
    r2 = power(rng, len(x2), 0.18, 0.7, 2.2)
    medium = np.concatenate([x1, x2]), np.concatenate([z1, z2]), np.concatenate([r1, r2])

    # Große: vor allem unterhalb steiler Hänge
    x, z = scatter(rng, site, 0.05 * bare * not_steep * smooth(0.55, 1, patch) + site.talus, 700)
    r = power(rng, len(x), 0.7, 2.5, 2.0)
    keep = []
    for i in np.argsort(-r):
        if all(np.hypot(x[i] - x[k], z[i] - z[k]) > (r[i] + r[k]) * 1.15 for k in keep) and len(keep) < 380:
            keep.append(i)
    by_hand = np.array(PLACED).T
    away = [i for i in keep if np.hypot(x[i] - LANDER[0], z[i] - LANDER[1]) > CLEAR_LANDER[LARGE] and np.hypot(x[i], z[i]) > CLEAR_START[LARGE]]
    large = tuple(np.concatenate([a, b[away]]) for a, b in zip(by_hand, (x, z, r)))

    # Kleine: überall ein paar, in Flecken viele, und als Splitter rund um die größeren
    crowd = 0.16 + 0.7 * smooth(0.35, 1, patch) * smooth(0.3, 0.9, spot) + 0.5 * site.talus + 0.25 * site.rock + 0.25 * welcome
    crowd = np.kron(gauss(crowd, 1.0), np.ones((2, 2), np.float32))  # 0,5 m Raster
    for a in (medium, large):
        for low, high, wide in ((0.1, 0.4, 0.8), (0.4, 0.7, 1.5), (0.7, 1.4, 2.8), (1.4, 3.0, 5.0)):
            mine = (a[2] >= low) & (a[2] < high)
            dots = np.zeros((2048, 2048), np.float32)
            np.add.at(dots, (((a[1][mine] + 512) * 2).astype(int).clip(0, 2047), ((a[0][mine] + 512) * 2).astype(int).clip(0, 2047)), 1)
            crowd += 0.6 * np.minimum(gauss(dots, wide * 2) * 2 * np.pi * (wide * 2) ** 2, 1.2)
    crowd *= np.kron(bare * smooth(1.0, 0.7, site.steep), np.ones((2, 2), np.float32))
    v = (np.arange(2048) + 0.5) / 2 - 512
    crowd *= smooth(CLEAR_START[SMALL], CLEAR_START[SMALL] + 1, np.hypot(v[None], v[:, None])) \
        * smooth(CLEAR_LANDER[SMALL], CLEAR_LANDER[SMALL] + 2, np.hypot(v[None] - LANDER[0], v[:, None] - LANDER[1])) \
        * (np.maximum(np.abs(v[None]), np.abs(v[:, None])) < EDGE)
    path = os.path.join(WORK, "ground_info.png")
    info = np.asarray(Image.open(path)).copy()
    # Lieber wenige Steine je Muster und davon viele zeigen: Auch die weggelassenen kosten Zeit.
    info[..., 2] = np.clip(crowd, 0, 1) ** 0.6 * 255
    Image.fromarray(info).save(path, compress_level=1)
    patterns = []
    for cell, count, low, high in PATTERNS:
        for shape in range(SHAPES):
            x, z = rng.uniform(-cell / 2, cell / 2, (2, count))
            m, spot3, _ = lay_down(rng, np.full(count, shape), x, np.zeros(count), z, power(rng, count, low, high, 1.5), None)
            patterns.append(np.concatenate([m, spot3[:, :, None]], 2).reshape(-1, 12).astype(np.float32))

    meshes = np.load(os.path.join(WORK, "rock_shapes.npz"))
    groups, shadow_points = [], []
    for kind, (x, z, r) in ((LARGE, large), (MEDIUM, medium)):
        ok = np.maximum(np.abs(x), np.abs(z)) < EDGE
        if kind != LARGE:
            ok &= (np.hypot(x - LANDER[0], z - LANDER[1]) > CLEAR_LANDER[kind]) & (np.hypot(x, z) > CLEAR_START[kind])
        x, z, r = x[ok], z[ok], r[ok]
        n = len(x)
        cell = np.floor((np.stack([x, z], 1) + 512) / CELL[kind]).astype(int)
        shape = (rng.integers(0, SHAPES_PER_CELL, n) * 3 + cell[:, 0] * 5 + cell[:, 1] * 2) % SHAPES
        m, spot3, top = lay_down(rng, shape, x, site.ground(x, z), z, r, site.normal(x, z))
        buffer = np.concatenate([m, spot3[:, :, None]], 2).reshape(n, 12).astype(np.float32)
        reach = r * 1.25
        key = cell[:, 0] * 1000000 + cell[:, 1] * 100 + shape
        order = np.argsort(key, kind="stable")
        for part in np.split(order, np.nonzero(np.diff(key[order]))[0] + 1):
            low = (spot3[part] - reach[part, None]).min(0)
            high = (spot3[part] + reach[part, None]).max(0)
            groups.append((shape[part[0]], kind, low, high - low, buffer[part], top[part].astype(np.float32)))
        shadow_points.append((shape, m, spot3, top))
        print("  %s: %d Felsen in %d Gruppen, höchster ragt %.1f m heraus, im Umkreis von 60 m um den Start: %d" % (
            ["klein", "mittel", "groß"][kind], n, len([g for g in groups if g[1] == kind]), top.max(), (np.hypot(x, z) < 60).sum()))

    with open(os.path.join(WORK, "rocks.bin"), "wb") as f:
        np.array([SHAPES, len(CORNERS)], np.int32).tofile(f)
        for s in range(SHAPES):
            for lod in range(len(CORNERS)):
                points, index = meshes["points%d_%d" % (s, lod)], meshes["index%d_%d" % (s, lod)]
                np.array([len(points), index.size], np.int32).tofile(f)
                points.tofile(f)
                index.tofile(f)
        for buffer in patterns:
            np.array([len(buffer)], np.int32).tofile(f)
            buffer.tofile(f)
        np.array([len(groups)], np.int32).tofile(f)
        for shape, kind, low, extent, buffer, top in groups:
            np.array([shape, kind, len(buffer)], np.int32).tofile(f)
            np.concatenate([low, extent]).astype(np.float32).tofile(f)
            buffer.tofile(f)
            top.tofile(f)
    shadows(site, meshes, shadow_points)


def shadows(site, meshes, rocks):
    """Schatten der mittleren und großen Felsen für die Ferne. Nah zeichnet das Spiel sie selbst."""
    n, step = 8192, 0.125
    v = np.arange(n) * step + step / 2 - 512
    ground = ndimage.affine_transform(site.h, [step, step], [step / 2, step / 2], (n, n), order=1, output=np.float32, mode="nearest")
    top = np.full((n, n), -1e4, np.float32)
    u = np.random.default_rng(3).dirichlet((1, 1, 1), 40)  # Punkte auf jedem Dreieck
    for shape, m, spot, _ in rocks:
        for s in range(SHAPES):
            mine = np.nonzero(shape == s)[0]
            points, index = meshes["points%d_1" % s], meshes["index%d_1" % s].reshape(-1, 3)
            cover = np.concatenate([points, np.einsum("ka,taj->tkj", u, points[index]).reshape(-1, 3)])
            for part in np.array_split(mine, max(1, len(mine) // 200)):
                p = np.einsum("nij,kj->nki", m[part], cover) + spot[part][:, None]
                i, j = ((p[..., 0] + 512) / step).astype(int).ravel(), ((p[..., 2] + 512) / step).astype(int).ravel()
                ok = (i >= 0) & (i < n) & (j >= 0) & (j < n)
                np.maximum.at(top, (j[ok], i[ok]), p[..., 1].ravel()[ok].astype(np.float32))
    top = np.where(top > ground, top, -1e4)
    seen = np.zeros((n, n), np.float32)
    for k in range(3):
        edge = shadow_edge(top, step, ELEVATION + np.radians(0.35) * (k - 1))
        seen += smooth(-0.04, 0.04, ground - edge) / 3
    seen = seen.reshape(n // 2, 2, n // 2, 2).mean((1, 3))
    Image.fromarray((seen * 255 + 0.5).astype(np.uint8)).save(os.path.join(WORK, "rock_shadows.png"), compress_level=1)
    print("  im Schatten von Felsen: %.2f %%" % (100 * (seen < 0.5).mean()))


if __name__ == "__main__":
    for name in sys.argv[2:] or ["shapes", "place"]:
        start = time.time()
        print(name, flush=True)
        globals()[name]()
        print("  fertig nach %.0f s" % (time.time() - start), flush=True)
