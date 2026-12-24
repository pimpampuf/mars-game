"""Berechnet die kachelbaren Nahaufnahmen des Bodens: Kies mit Steinen, Sand mit Windrippeln und
Felsplatten. Alles entsteht als Höhenfeld und wird mit der Sonne des Spiels beleuchtet. Die
Bilder dürfen deshalb im Spiel nie gedreht werden, sonst passen die Schatten nicht.

Aufruf: python -I tools/mars/bake_ground.py <Datenordner> [gravel sand bedrock patches clouds footprint]
Danach packt tools/pack_terrain.gd die Bilder für Godot ein.
Rot, Grün, Blau = Farbe im Vergleich zum Durchschnitt (Wurzel aus Farbe / 2), Alpha = Sonnenlicht.
"""
import os
import sys
import time
from concurrent.futures import ProcessPoolExecutor

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
from PIL import Image
from scipy.spatial import cKDTree

from relief import ELEVATION, FLAT, SUN, TOWARDS, ndimage, smooth

N = 2048
SIZES = {"gravel": 4.0, "sand": 5.0, "bedrock": 6.0}  # Kantenlänge in Metern, wie TILE_METERS in ground_detail.gdshaderinc


def blur(a, pixels):
    return ndimage.gaussian_filter(a, pixels, mode="wrap")


def noise(rng, low, high, slope=1.0):
    """Kachelbares Rauschen mit `low` bis `high` Wellen je Kachel, Streuung 1."""
    k = np.hypot(np.fft.fftfreq(N)[:, None], np.fft.rfftfreq(N)[None]) * N
    gain = np.where((k >= low) & (k <= high), 1.0 / np.maximum(k, 1) ** slope, 0)
    a = np.fft.irfft2(np.fft.rfft2(rng.standard_normal((N, N))) * gain, (N, N)).astype(np.float32)
    return a / a.std()


def bumps(rng, low, high, slope, steep, pixel):
    """Unebenheiten in Metern, so hoch, dass die mittlere Steigung `steep` beträgt. Die Sonne steht
    nur 15 Grad hoch: Ab einer Steigung von 0,27 wirft jeder Krümel schon Schatten."""
    a = noise(rng, low, high, slope)
    gx, gz = np.roll(a, -1, 1) - a, np.roll(a, -1, 0) - a
    return a * (steep * pixel / np.sqrt((gx * gx + gz * gz).mean()))


def shape_of(rng, size, height):
    """Ein kantiger Stein als kleines Höhenfeld, `size` = Radius in Bildpunkten: steile Seiten,
    eine leicht schiefe Oberseite, verwitterte Kanten."""
    reach = int(np.ceil(size * 1.3)) + 1
    v, u = np.mgrid[-reach:reach + 1, -reach:reach + 1].astype(np.float32) / max(size, 0.5)
    turn = rng.uniform(0, 2 * np.pi)
    u, v = u * np.cos(turn) - v * np.sin(turn), u * np.sin(turn) + v * np.cos(turn)
    u /= rng.uniform(0.85, 1.2)
    v /= rng.uniform(0.6, 1.0)
    planes = []
    sides = rng.integers(5, 9)
    for k in range(sides):
        a = turn + 2 * np.pi * (k + rng.uniform(-0.35, 0.35)) / sides
        planes.append((rng.uniform(0.72, 1.0) - np.cos(a) * u - np.sin(a) * v) / rng.uniform(0.3, 1.1))
    for k in range(rng.integers(2, 5)):
        a, lean = rng.uniform(0, 2 * np.pi), rng.uniform(0.02, 0.16) if k == 0 else rng.uniform(0.2, 0.6)
        planes.append(rng.uniform(0.55, 0.75) + 0.25 * (k > 0) - lean * (np.cos(a) * u + np.sin(a) * v))
    planes = np.stack(planes)
    round_off = rng.uniform(9, 26)
    least = planes.min(0)
    top = least - np.log(np.exp(-(planes - least) * round_off).sum(0)) / round_off
    return top.astype(np.float32) * size * height


class Field:
    def __init__(self, rng, base, color, meters):
        self.rng, self.h, self.color, self.pixel = rng, base, color, meters / N
        self.dusty = 0.55  # so viel Staub liegt oben auf den Steinen

    def stones(self, count, small, large, power, colors, height=(0.5, 0.95), sunk=0.15, where=None):
        """Steine mit Radius small bis large (Meter) verteilen, kleine viel häufiger als große."""
        rng, placed = self.rng, 0
        q = rng.uniform(size=count * 8)
        radius = (small ** -power + q * (large ** -power - small ** -power)) ** (-1 / power)
        radius[:count].sort()
        for r in radius:
            if placed >= count:
                break
            x, y = rng.integers(0, N, 2)
            if where is not None and rng.uniform() > where[y, x]:
                continue
            placed += 1
            s = r / self.pixel
            top = shape_of(rng, s, rng.uniform(*height)) * self.pixel
            k = top.shape[0] // 2
            j, i = np.arange(y - k, y + k + 1) % N, np.arange(x - k, x + k + 1) % N
            ground = self.h[np.ix_(j, i)]
            level = ground[k, k] - sunk * r
            if s > 6:  # raue Oberfläche und verwitterte Kanten
                rough = (self.grain[np.ix_((j * 2) % N, (i * 2) % N)] * 0.012 + self.grain[np.ix_(j, i)] * 0.010) * r
                top = top + rough
            top = level + top
            cover = np.clip((top - ground) / (0.6 * self.pixel) + 0.5, 0, 1)
            self.h[np.ix_(j, i)] = np.maximum(ground, top)
            c = colors[rng.integers(len(colors))] * rng.uniform(0.75, 1.25)
            # Auf flachen Stellen bleibt Staub liegen.
            gy, gx = np.gradient(top / self.pixel)
            dusty = smooth(0.75, 0.25, np.hypot(gx, gy)) * self.dusty
            under = self.color[np.ix_(j, i)]
            stone = c * (1 - dusty[..., None]) + self.dust * dusty[..., None]
            self.color[np.ix_(j, i)] = under * (1 - cover[..., None]) + stone * cover[..., None]


def light(h, pixel):
    """Sonnenlicht mit Schatten und Himmelslicht für ein kachelbares Höhenfeld."""
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) / (2 * pixel)
    gz = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) / (2 * pixel)
    lit = np.maximum(SUN[1] - gx * SUN[0] - gz * SUN[2], 0) / np.sqrt(1 + gx * gx + gz * gz)
    at = np.arange(N) + TOWARDS[0] / TOWARDS[1]
    low = at.astype(int)
    part = (at - low).astype(np.float32)
    seen = np.zeros_like(h)
    samples = 5
    for s in range(samples):
        drop = pixel / TOWARDS[1] * np.tan(ELEVATION + np.radians(0.5) * ((s + 0.5) / samples - 0.5) * 2)
        edge = np.full(N, -1e3, np.float32)
        result = np.empty_like(h)
        for j in range(int(N * 1.6), -1, -1):
            top = np.maximum(edge, h[(j + 1) % N])
            edge = top[low % N] * (1 - part) + top[(low + 1) % N] * part - drop
            if j < N:
                result[j] = edge
        seen += smooth(-0.35 * pixel, 0.35 * pixel, h - result)
    sky = np.zeros_like(h)
    weight = 0
    for d in range(12):
        a = 2 * np.pi * (d + 0.5) / 12
        highest = np.zeros_like(h)
        for reach in np.unique(np.round(np.geomspace(1, 0.35 / pixel, 11)).astype(int)):
            moved = np.roll(h, (-round(np.cos(a) * reach), -round(np.sin(a) * reach)), (0, 1))
            highest = np.maximum(highest, (moved - h) / (reach * pixel))
        w = 1 + 0.5 * np.dot([np.sin(a), np.cos(a)], TOWARDS)
        sky += w * (1 - highest / np.sqrt(1 + highest ** 2))
        weight += w
    return lit * seen / samples, sky / weight


def gravel(rng, meters):
    pixel = meters / N
    uneven = noise(rng, 1, 7, 1.6)
    h = uneven * 0.014 + bumps(rng, 7, 50, 1.4, 0.05, pixel) + bumps(rng, 60, 500, 1.0, 0.075, pixel)
    dust = np.array([1.12, 0.98, 0.86], np.float32)
    color = dust * (1 + 0.08 * noise(rng, 2, 24, 1.0) + 0.05 * noise(rng, 200, 1000, 0.2))[..., None]
    f = Field(rng, h.astype(np.float32), color.astype(np.float32), meters)
    f.grain, f.dust = noise(rng, 20, 300, 1.4), dust
    kinds = np.array([[0.55, 0.57, 0.60], [0.86, 0.80, 0.74], [1.15, 1.00, 0.86], [0.42, 0.44, 0.47], [0.70, 0.64, 0.60], [1.55, 1.42, 1.28]], np.float32)
    crowd = smooth(-0.9, 1.6, noise(rng, 2, 12, 1.0))
    # Flach halten: Von der Seite sieht man von flachen Bildern nur die Schatten, lange wirken wie
    # Löcher. Alles über 2 cm sind im Spiel echte Steine (scripts/stone_carpet.gd).
    f.stones(26000, 0.0035, 0.011, 2.2, kinds, (0.35, 0.7), sunk=0.25, where=0.25 + 0.75 * crowd)
    f.dusty = 0.3
    f.stones(6500, 0.011, 0.024, 2.2, kinds, (0.28, 0.5), where=0.12 + 0.88 * crowd)
    f.stones(420, 0.024, 0.045, 2.2, kinds, (0.2, 0.34), sunk=0.05, where=0.05 + 0.95 * crowd)
    f.stones(9000, 0.003, 0.007, 2.2, kinds, (0.35, 0.7), sunk=0.2)
    return f


def sand(rng, meters):
    pixel = meters / N
    y, x = np.mgrid[0:N, 0:N].astype(np.float32) / N
    bend = noise(rng, 1, 5, 1.7) * 0.75 + noise(rng, 5, 16, 1.6) * 0.16
    phase = 2 * np.pi * (24 * x + 17 * y) + bend * 2 * np.pi * 0.9
    wave = np.sin(phase + 0.45 * np.sin(phase))  # Luvseite flach, Leeseite steil
    size = 0.0072 * (1 + 0.35 * noise(rng, 2, 9, 1.2).clip(-2, 2))
    h = wave * size + noise(rng, 1, 5, 1.6) * 0.016 + bumps(rng, 80, 700, 0.8, 0.05, pixel)
    base = np.array([1.0, 0.97, 0.95], np.float32)
    grain = noise(rng, 300, 1024, 0.0)
    color = base * (1 + 0.16 * wave * 0.6 + 0.10 * grain + 0.05 * noise(rng, 2, 20, 1.0))[..., None]
    f = Field(rng, h.astype(np.float32), color.astype(np.float32), meters)
    f.grain, f.dust = noise(rng, 20, 300, 1.4), np.array([1.15, 0.97, 0.82], np.float32)
    kinds = np.array([[1.25, 1.12, 0.98], [0.85, 0.82, 0.80], [1.6, 1.3, 1.05]], np.float32)
    f.stones(5000, 0.003, 0.008, 2.2, kinds, where=smooth(-0.2, 1.0, wave) * 0.9 + 0.1)
    f.stones(60, 0.01, 0.035, 2.0, kinds, where=smooth(0.3, 1.5, noise(rng, 2, 8, 1.0)))
    return f


def bedrock(rng, meters):
    pixel = meters / N
    warp = 0.030 / meters * N
    yy, xx = np.mgrid[0:N, 0:N].astype(np.float32)
    wx = xx + noise(rng, 6, 60, 1.3) * warp + noise(rng, 60, 400, 1.0) * warp * 0.05
    wy = yy + noise(rng, 6, 60, 1.3) * warp + noise(rng, 60, 400, 1.0) * warp * 0.05

    def plates(count):
        seeds = rng.uniform(0, N, (count, 2))
        every = np.concatenate([seeds + [a * N, b * N] for a in (-1, 0, 1) for b in (-1, 0, 1)])
        d, k = cKDTree(every).query(np.stack([wx, wy], -1).reshape(-1, 2), k=2, workers=1)
        a, b = every[k[:, 0]], every[k[:, 1]]
        middle = (b - a) / np.maximum(np.linalg.norm(b - a, axis=1), 1e-6)[:, None]
        gap = np.einsum("ij,ij->i", (a + b) / 2 - np.stack([wx, wy], -1).reshape(-1, 2), middle)
        return gap.reshape(N, N).astype(np.float32) * pixel, (k[:, 0] % count).reshape(N, N), every[k[:, 0]].reshape(N, N, 2)

    gap, which, seat = plates(150)
    fine, which2, _ = plates(620)
    split = (rng.uniform(size=150) < 0.45)[which]
    tilt = rng.normal(0, 0.035, (150, 2))
    lift = rng.uniform(0, 0.030, 150)
    dx, dy = (xx - seat[..., 0]) * pixel, (yy - seat[..., 1]) * pixel
    plate = lift[which] + np.clip(tilt[which, 0] * dx + tilt[which, 1] * dy, -0.02, 0.02)
    layers = noise(rng, 3, 30, 1.2)
    steps = layers * 1.3 + 0.5
    ledge = np.floor(steps) + smooth(0.62, 1.0, steps - np.floor(steps))  # Schichtkanten, abgerundet
    plate += ledge * 0.0024 * smooth(0.2, 1.4, noise(rng, 2, 9, 1.2)) + bumps(rng, 12, 200, 1.3, 0.06, pixel) + bumps(rng, 150, 700, 0.8, 0.055, pixel)
    width = 0.007 + 0.006 * smooth(-1, 1.5, noise(rng, 2, 10, 1.0))
    crack = np.maximum(smooth(0, 1, gap / width - 0.2), 0) * (0.72 + 0.28 * smooth(0, 4.5, gap / width))  # Kanten rund geschliffen
    crack2 = np.where(split, smooth(0, 1, fine / 0.006 - 0.2), 1.0)
    h = plate * crack * (0.45 + 0.55 * crack2) + (crack * (0.6 + 0.4 * crack2) - 1) * 0.045
    drift = 0.004 + noise(rng, 1, 6, 1.5) * 0.016 + noise(rng, 6, 30, 1.4) * 0.003 + bumps(rng, 80, 600, 0.9, 0.06, pixel)
    covered = smooth(-0.002, 0.003, drift - h)
    stone = np.array([1.02, 0.96, 0.88], np.float32) * rng.uniform(0.86, 1.14, (150, 1))[which].astype(np.float32)
    stone = stone * (1 + 0.06 * layers + 0.05 * noise(rng, 100, 900, 0.5))[..., None]
    dust = np.array([1.05, 0.90, 0.77], np.float32)
    color = stone * (1 - covered[..., None]) + dust * (0.92 + 0.05 * noise(rng, 200, 1000, 0.2))[..., None] * covered[..., None]
    f = Field(rng, np.maximum(h, drift).astype(np.float32), color.astype(np.float32), meters)
    f.grain, f.dust = noise(rng, 20, 300, 1.4), dust
    kinds = np.array([[0.95, 0.88, 0.80], [0.72, 0.67, 0.62], [0.56, 0.54, 0.53], [1.1, 1.0, 0.9]], np.float32)
    rubble = np.clip(smooth(0.05, 0.0, gap) * 0.7 + covered * 0.5, 0, 1)
    f.stones(9000, 0.004, 0.016, 2.1, kinds, where=0.05 + rubble * 0.95)
    f.stones(420, 0.016, 0.06, 2.0, kinds, (0.35, 0.7), where=0.08 + rubble)
    return f


def make(name):
    start = time.time()
    meters = SIZES[name]
    f = globals()[name](np.random.default_rng({"gravel": 11, "sand": 22, "bedrock": 33}[name]), meters)
    sun, sky = light(f.h, meters / N)
    color = f.color * (0.25 + 0.75 * sky[..., None])
    # Aus der Ferne muss die Kachel genauso aussehen wie eine glatte Fläche.
    color /= color.mean((0, 1))
    for _ in range(4):
        sun = np.clip(sun * FLAT / sun.mean(), 0, 1)
    print("  %s: Höhe %.0f mm, hellste Farbe %.1f, im Schatten %.0f %%, %.0f s" % (
        name, (f.h.max() - f.h.min()) * 1000, np.percentile(color, 99.9), 100 * (sun < 0.02).mean(), time.time() - start))
    a = np.dstack([np.sqrt(np.clip(color / 2, 0, 1)), np.maximum(sun, 1 / 255)])
    save(a, name)


def save(a, name):
    folder = os.path.join(sys.argv[1], "work")
    os.makedirs(folder, exist_ok=True)
    Image.fromarray((a * 255 + 0.5).astype(np.uint8)).save(os.path.join(folder, name + ".png"), compress_level=1)


def patches():
    """Weiches Rauschen, das im Spiel die Kacheln gegeneinander verschiebt. Alle Werte gleich häufig."""
    a = noise(np.random.default_rng(5), 2, 9, 1.2)
    a = np.sort(a.ravel()).searchsorted(a[::8, ::8]) / a.size
    save(a, "patches")


def clouds():
    """Dünne Schleier aus Eis und Staub, vom Wind zu Fasern gezogen. Kachelbar, 512 Bildpunkte."""
    rng = np.random.default_rng(8)
    y, x = np.mgrid[0:N, 0:N].astype(np.float32)
    bend = noise(rng, 1, 5, 1.6), noise(rng, 1, 5, 1.6)

    def fibres(low, high, slope, along):
        """Rauschen, das in x-Richtung `along`-mal so lang ist wie in y-Richtung."""
        ky, kx = np.fft.fftfreq(N)[:, None] * N, np.fft.rfftfreq(N)[None] * N
        k = np.hypot(ky, kx * along)
        gain = np.where((k >= low) & (k <= high), 1.0 / np.maximum(k, 1) ** slope, 0)
        a = np.fft.irfft2(np.fft.rfft2(rng.standard_normal((N, N))) * gain, (N, N))
        a = ndimage.map_coordinates(a, [y + bend[0] * 70, x + bend[1] * 70], order=1, mode="grid-wrap")
        return (a / a.std()).astype(np.float32)

    banks = smooth(-0.9, 2.3, fibres(1, 40, 1.5, 1.8))
    threads = 0.25 + 0.75 * smooth(-1.8, 2.4, fibres(3, 300, 1.45, 5.0))
    a = banks ** 1.3 * threads
    a = a.reshape(N // 4, 4, N // 4, 4).mean((1, 3))
    save(np.clip(a / np.percentile(a, 99.8), 0, 1), "clouds")


def footprint():
    """Abdruck des rechten Stiefels als Höhenbild, Spitze oben. 0 = 16 mm tief, 1 = 8 mm hoch."""
    rng = np.random.default_rng(4)
    wide, high = 128, 256
    step = 0.22 / wide  # Maße wie Footprints.SIZE
    x = (np.arange(wide) + 0.5) * step - 0.11
    y = 0.17 - (np.arange(high) + 0.5) * step  # gemessen vom Fußballen aus
    x, y = np.meshgrid(x, y)
    half = np.interp(y, [-.212, -.205, -.19, -.165, -.12, -.08, -.03, .02, .05, .08, .10, .112],
                     [0, .020, .036, .046, .043, .040, .048, .060, .061, .052, .034, 0])
    sole = np.abs(x + 0.004 - 0.010 * smooth(-0.12, 0.05, y)) < half
    crumbs = ndimage.gaussian_filter(rng.standard_normal(sole.shape), 1.6) * 3.5
    lumps = ndimage.gaussian_filter(rng.standard_normal(sole.shape), 5) * 12
    inside = ndimage.distance_transform_edt(sole) * step + 0.0007 * lumps
    outside = ndimage.distance_transform_edt(~sole) * step
    waist = smooth(-0.128, -0.118, y) * smooth(-0.062, -0.072, y)
    ribs = smooth(-0.35, 0.35, np.sin(2 * np.pi * y / 0.026)) - 0.5
    h = -smooth(0.0, 0.006, inside) * (0.0125 - 0.004 * waist)
    h += smooth(0.007, 0.010, inside) * (1 - waist) * ribs * 0.0055
    h += np.exp(-(outside / 0.011) ** 2) * ~sole * (0.0042 + 0.0018 * lumps)
    h += 0.0006 * crumbs * np.exp(-(outside / 0.03) ** 2)
    save(np.clip((ndimage.gaussian_filter(h, 0.8) + 0.016) / 0.024, 0, 1), "footprint")


if __name__ == "__main__":
    names = sys.argv[2:] or [*SIZES, "patches", "clouds", "footprint"]
    for extra in (patches, clouds, footprint):
        if extra.__name__ in names:
            names.remove(extra.__name__)
            extra()
    with ProcessPoolExecutor(3) as pool:
        list(pool.map(make, names))
