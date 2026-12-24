"""Baut den Astronauten im Stil der Kapsel: weiße Schalen, dunkler Stoff, orange Akzente, Goldvisier.

Aufruf: python astronaut.py <Projektordner> [Testbild-Ordner] [Schalter]
  --look   nur Testbilder, keine Texturen
  --shape  nur Form und Skelett neu, Texturen bleiben (nur wenn sich die Form nicht geändert hat)
Der Astronaut steht aufrecht, Blick nach +Y (im Spiel -Z), Füße bei z = 0. Die Bewegungen
berechnet scripts/astronaut_motion.gd, die Gelenke liest es aus dem Skelett.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit as k  # noqa: E402
from kit import Paint, along, bpy, place, turn_z  # noqa: E402
from shells import Form, Suit, smooth  # noqa: E402

import numpy as np  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402

PROJECT = os.path.abspath(sys.argv[1])
PREVIEW = sys.argv[2] if len(sys.argv) > 2 and not sys.argv[2].startswith("--") else None
SIZE = 2048
FRONT, RIGHT, BACK, LEFT = 0.0, math.pi / 2, math.pi, -math.pi / 2

# Gelenke der rechten Seite in Metern.
WAIST, CHEST, NECK = (0, -0.005, 1.06), (0, -0.01, 1.20), (0, -0.005, 1.545)
HIP, KNEE, ANKLE, BALL, TIP = (0.105, 0, 0.93), (0.105, 0, 0.51), (0.105, 0, 0.105), (0.105, 0.135, 0.03), (0.105, 0.235, 0.03)
SHOULDER, ARM_LENGTHS, ARM_OUT = (0.205, -0.01, 1.420), (0.285, 0.260, 0.17), math.radians(20)

LEG = Form([(0.97, .108, -.005, .094, .096, .104, 2.1), (0.86, .108, .000, .087, .092, .096, 2.1),
            (0.74, .107, .004, .080, .085, .083, 2.05), (0.62, .105, .004, .068, .073, .067, 2),
            (0.51, .105, .002, .058, .064, .056, 2), (0.42, .105, -.004, .058, .056, .064, 2),
            (0.34, .106, -.010, .058, .052, .066, 2), (0.24, .105, -.006, .049, .047, .051, 2),
            (0.15, .105, .000, .046, .050, .048, 2), (0.09, .105, .000, .048, .055, .050, 2)])
ARM = Form([(.06, 0, 0, .060, .062, .062, 2), (0, 0, 0, .064, .066, .066, 2), (-.08, 0, 0, .058, .060, .060, 2),
            (-.18, 0, 0, .050, .052, .053, 2), (-.285, 0, 0, .045, .046, .047, 2), (-.36, 0, .002, .048, .048, .046, 2),
            (-.44, 0, .002, .043, .042, .040, 2), (-.545, 0, 0, .034, .036, .034, 2)])
TORSO = Form([(1.03, 0, 0, .142, .104, .106, 2.3), (1.10, 0, 0, .138, .104, .098, 2.3), (1.18, 0, 0, .152, .116, .104, 2.4),
              (1.26, 0, 0, .170, .132, .114, 2.5), (1.34, 0, 0, .186, .140, .120, 2.6), (1.41, 0, 0, .194, .134, .120, 2.6),
              (1.455, 0, 0, .184, .122, .115, 2.45), (1.495, 0, 0, .148, .110, .110, 2.2), (1.535, 0, 0, .110, .104, .104, 2)])
PELVIS = Form([(.82, 0, 0, .070, .060, .080, 2.2), (.87, 0, 0, .135, .092, .120, 2.3), (.93, 0, 0, .160, .110, .134, 2.3),
               (1.00, 0, 0, .158, .114, .124, 2.3), (1.06, 0, 0, .148, .107, .108, 2.3)])
HELMET = Form([(1.545, 0, .010, .098, .098, .098, 2), (1.565, 0, .010, .118, .122, .118, 2), (1.60, 0, .010, .135, .147, .140, 2.05),
               (1.65, 0, .010, .146, .164, .156, 2.1), (1.70, 0, .010, .149, .168, .162, 2.1), (1.75, 0, .010, .144, .161, .159, 2.1),
               (1.80, 0, .010, .126, .139, .143, 2.05), (1.835, 0, .010, .097, .106, .112, 2), (1.853, 0, .010, .066, .071, .077, 2),
               (1.862, 0, .010, .032, .034, .038, 2), (1.864, 0, .010, .004, .004, .004, 2)])
for _form, _factor in ((HELMET, 0.94),):
    _form.z = 1.545 + (_form.z - 1.545) * _factor
    _form.values[:, 1:5] *= _factor
    _form.slope[:, 5:] /= _factor
# Schuh: liegt entlang y, "vorn" ist hier oben.
SHOE = Form([(-.095, 0, .048, .016, .018, .018, 2), (-.087, 0, .048, .038, .048, .028, 2.2), (-.060, 0, .048, .050, .078, .032, 2.5),
             (-.01, 0, .048, .054, .092, .032, 2.5), (.04, 0, .048, .053, .080, .032, 2.5), (.09, 0, .048, .055, .058, .032, 2.6),
             (.14, 0, .048, .057, .045, .032, 2.7), (.185, 0, .048, .053, .037, .032, 2.6), (.215, 0, .048, .041, .029, .029, 2.3),
             (.235, 0, .048, .017, .013, .016, 2)])


def materials():
    def paint(name, color, roughness, metal=0.0, **options):
        return Paint(name, color, roughness, metal, fineness=3.0, dusty_below=0.80, **options)
    return {
        "white": paint("white", (0.62, 0.605, 0.575), 0.50, dust=0.8, grime=0.8, streaks=0.2, grain=0.0004, variation=0.07),
        "cloth": paint("cloth", (0.085, 0.10, 0.125), 0.85, dust=0.6, grime=0.4, weave=0.0005, variation=0.2),
        "balg": paint("balg", (0.050, 0.055, 0.065), 0.75, dust=0.55, grime=0.4, weave=0.0003, variation=0.2),
        "orange": paint("orange", (0.72, 0.17, 0.025), 0.45, dust=0.6, grime=0.6, streaks=0.2, grain=0.0004),
        "grey": paint("grey", (0.30, 0.30, 0.31), 0.42, 0.75, dust=0.7, grime=0.6, grain=0.0003),
        "steel": paint("steel", (0.58, 0.57, 0.55), 0.25, 1.0, dust=0.4, grime=0.4),
        "dark": paint("dark", (0.035, 0.035, 0.04), 0.55, dust=0.5),
        "rubber": paint("rubber", (0.045, 0.045, 0.05), 0.8, dust=1.0, grime=0.3, grain=0.0006),
        "foil": paint("foil", (0.92, 0.38, 0.06), 0.30, 1.0, dust=0.25, crinkle=0.006, variation=0.2),
        "visor": paint("visor", (0.95, 0.50, 0.14), 0.07, 1.0),
        "glass": paint("glass", (0.012, 0.014, 0.018), 0.06, dust=0.1),
        "screen": paint("screen", (0.05, 0.42, 0.55), 0.2, dust=0.0),
        "lamp": paint("lamp", (0.9, 0.88, 0.8), 0.15, dust=0.0),
        "print": paint("print", (0.05, 0.05, 0.06), 0.6, dust=0.3),
    }


BONES = ["hips", "spine", "chest", "head", "pack"]
for _s in ("l", "r"):
    BONES += [f"{b}_{_s}" for b in ("thigh", "knee", "shin", "foot", "toe", "arm", "elbow", "forearm", "hand")]


def between(names, stops):
    """Übergang von Knochen zu Knochen entlang z: zwischen stops[i] und stops[i+1] von names[i] nach names[i+1]."""
    def share(co):
        for i, (low, high) in enumerate(stops):
            if co.z > low or i == len(stops) - 1:
                t = smooth(low, high, co.z)
                return {names[i]: t, names[i + 1]: 1.0 - t}
    return share


def torso(m):
    m.bone = "chest"
    m.surface("white", [[TORSO.at(z, math.tau * i / 48, 0.0) for i in range(48)]
                        for z in np.concatenate((np.linspace(1.18, 1.50, 14), (1.51, 1.522, 1.535)))])
    m.sleeve("grey", TORSO, 1.168, 1.196, 0.004, 0.010, 0.004, 48, 2)
    # Brust- und Rückenschale, an den Seiten eigene Bleche
    m.plate("white", TORSO, FRONT, 1.212, 1.462, 0.25, 0.002, 0.013, 0.04, 0.005, 0.004, 0.27)
    for side in (-1, 1):
        m.plate("white", TORSO, side * 1.38, 1.21, 1.335, 0.12, 0.002, 0.010, 0.022, 0.004)
        m.plate("orange", TORSO, side * 0.56, 1.408, 1.446, 0.036, 0.013, 0.005, 0.008, 0.002)
        # Öffnung für den Arm mit Faltenbalg bis zum Gelenk
        socket = Matrix.Translation((side * 0.150, -0.009, 1.408)) @ Matrix.Rotation(side * math.radians(98), 4, "Y")
        m.lathe("grey", [(0.074, -0.014), (0.090, -0.012), (0.094, 0.004), (0.094, 0.024), (0.089, 0.032), (0.072, 0.034)], 32, socket)
        rows = [(0.0, 0.030)] + [(0.072 + 0.010 * math.sqrt(1 - (2 * (i % 4) / 4 - 1) ** 2), 0.028 + 0.0038 * i) for i in range(13)] + [(0.0, 0.074)]
        m.lathe("balg", rows, 28, socket)
    # Bedieneinheit
    m.plate("grey", TORSO, FRONT, 1.262, 1.378, 0.150, 0.012, 0.022, 0.018, 0.005)
    m.plate("dark", TORSO, 0.13, 1.312, 1.366, 0.082, 0.033, 0.003, 0.006, 0.001)
    m.plate("screen", TORSO, 0.13, 1.318, 1.360, 0.070, 0.0345, 0.003, 0.004, 0.001)
    for i, name in enumerate(("orange", "steel", "steel")):
        m.plate(name, TORSO, -0.36, 1.325 + 0.0 * i + i * 0.0145, 1.336 + i * 0.0145, 0.026, 0.033, 0.005, 0.004, 0.001)
    for i in range(4):
        m.plate("steel" if i else "orange", TORSO, -0.33 + i * 0.21, 1.276, 1.298, 0.020, 0.033, 0.006, 0.006, 0.0015)
    m.patch("print", "MARS 01", 0.027, TORSO, FRONT, 1.426, 0.0185)
    # Halsring, leicht nach vorn geneigt
    neck = place(0, 0.004, 1.538) @ Matrix.Rotation(math.radians(-5), 4, "X")
    m.lathe("grey", [(0.100, -0.030), (0.134, -0.022), (0.138, -0.012), (0.138, 0.004), (0.130, 0.012), (0.100, 0.014)], 48, neck)
    m.lathe("steel", [(0.120, 0.008), (0.129, 0.010), (0.129, 0.018), (0.120, 0.022), (0.100, 0.022)], 48, neck)
    for i in range(10):
        a = math.tau * (i + 0.5) / 10
        m.bolt("steel", neck @ turn_z(-a) @ place(0, 0.137, -0.004), 0.005, 0.003)
    # Schläuche vom Rucksack zur Brust
    for side in (-1, 1):
        m.tube("balg", [(side * 0.120, -0.150, 1.165), (side * 0.172, -0.085, 1.150), (side * 0.192, 0.000, 1.162),
                        (side * 0.165, 0.092, 1.190), (side * 0.112, 0.140, 1.222), (side * 0.080, 0.152, 1.245)], 0.0125, 12, 6)
        m.cylinder("orange", 0.017, 0.022, along((side * 0.104, 0.146, 1.226), (side * 0.080, 0.155, 1.246)), 16, 0.003)
        m.cylinder("steel", 0.015, 0.018, along((side * 0.080, 0.155, 1.246), (side * 0.068, 0.158, 1.258)), 16, 0.003)
    # Taille: Faltenbalg über drei Knochen
    m.bone = between(["chest", "spine", "hips"], [(1.13, 1.19), (1.04, 1.12)])
    m.bellows("balg", TORSO, 1.045, 1.175, -0.002, 0.012, 5, 48)


def pelvis(m):
    m.bone = "hips"
    m.cloth("cloth", PELVIS, 0.825, 1.055, folds=0.005, rows=16, segments=40, caps=True)
    m.sleeve("grey", PELVIS, 1.026, 1.056, 0.002, 0.010, 0.004, 40, 2)
    m.plate("orange", PELVIS, FRONT, 1.022, 1.060, 0.060, 0.010, 0.008, 0.008, 0.003)
    m.plate("steel", PELVIS, FRONT, 1.030, 1.052, 0.034, 0.017, 0.004, 0.005, 0.0015)
    m.plate("balg", PELVIS, FRONT, 0.880, 1.030, 0.040, 0.004, 0.006, 0.008, 0.002, 0.0, 0.058)
    m.plate("balg", PELVIS, BACK, 0.900, 1.030, 0.110, 0.004, 0.006, 0.030, 0.002, 0.0, 0.190)
    for side in (-1, 1):
        m.plate("white", PELVIS, side * 1.62, 0.940, 1.018, 0.105, 0.004, 0.012, 0.022, 0.004, 0.002)
        # Gürteltaschen
        m.plate("grey", PELVIS, side * 0.98, 0.965, 1.030, 0.070, 0.004, 0.030, 0.010, 0.005, 0.002)
        m.plate("orange", PELVIS, side * 0.98, 1.000, 1.010, 0.072, 0.033, 0.003, 0.002, 0.001)
        m.plate("cloth", PELVIS, side * 2.25, 0.950, 1.030, 0.085, 0.004, 0.038, 0.012, 0.006, 0.003)
        m.plate("steel", PELVIS, side * 2.25, 0.998, 1.008, 0.018, 0.040, 0.004, 0.003, 0.001)


def leg(m, s):
    """Rechtes Bein, für links wird gespiegelt (m.at)."""
    m.bone = between(["hips", f"thigh_{s}"], [(0.86, 0.98)])
    m.cloth("cloth", LEG, 0.78, 0.97, folds=0.006, rows=13, segments=32)
    m.bone = f"thigh_{s}"
    # Hinten kürzer, damit die Schalen beim Beugen nicht zusammenstoßen
    m.sleeve("white", LEG, lambda a: 0.600 + 0.030 * (1 - math.cos(a)) / 2, lambda a: 0.822 + 0.040 * math.sin(a) - 0.010 * math.cos(a),
             0.006, 0.010, 0.005)
    # Beinschlaufe des Gurtzeugs
    m.sleeve("balg", LEG, lambda a: 0.862 + 0.030 * math.sin(a) + 0.012 * math.cos(a), lambda a: 0.884 + 0.030 * math.sin(a) + 0.012 * math.cos(a),
             0.004, 0.005, 0.002, 32, 1)
    m.plate("steel", LEG, 0.5, 0.880, 0.914, 0.026, 0.009, 0.004, 0.004, 0.0015)
    m.plate("orange", LEG, RIGHT, 0.665, 0.815, 0.036, 0.0145, 0.004, 0.010, 0.002)
    m.plate("white", LEG, 0.05, 0.640, 0.778, 0.090, 0.0145, 0.007, 0.018, 0.003, 0.002, 0.106)
    m.plate("grey", LEG, 0.05, 0.655, 0.672, 0.060, 0.021, 0.003, 0.005, 0.001)
    m.bone = between([f"thigh_{s}", f"knee_{s}", f"shin_{s}"], [(0.525, 0.575), (0.445, 0.495)])
    m.bellows("balg", LEG, 0.385, 0.625, -0.001, 0.011, 9, 28)
    m.bone = f"knee_{s}"
    m.plate("white", LEG, FRONT, 0.452, 0.572, 0.088, 0.012, 0.012, 0.036, 0.005, 0.010, 0.094)
    m.plate("orange", LEG, FRONT, 0.492, 0.530, 0.040, 0.030, 0.007, 0.012, 0.002, 0.004, tuck=0.012)
    for side in (-1, 1):
        m.plate("grey", LEG, side * 1.45, 0.490, 0.530, 0.038, 0.010, 0.010, 0.018, 0.003)
    m.bone = f"shin_{s}"
    m.sleeve("white", LEG, 0.226, lambda a: 0.432 - 0.034 * (1 - math.cos(a)) / 2, 0.007, 0.010, 0.004)
    m.plate("white", LEG, FRONT, 0.248, 0.412, 0.056, 0.015, 0.008, 0.016, 0.003, 0.003, 0.076)
    m.plate("orange", LEG, FRONT, 0.262, 0.274, 0.040, 0.023, 0.003, 0.004, 0.001)
    m.plate("grey", LEG, BACK, 0.255, 0.375, 0.050, 0.015, 0.005, 0.014, 0.002, 0.0, 0.066)
    m.sleeve("grey", LEG, 0.216, 0.234, 0.006, 0.013, 0.004, 32, 2)
    m.bone = between([f"shin_{s}", f"foot_{s}"], [(0.150, 0.200)])
    m.bellows("balg", LEG, 0.136, 0.236, 0.001, 0.010, 5, 26)
    m.bone = f"foot_{s}"
    m.sleeve("white", LEG, 0.085, lambda a: 0.162 + 0.010 * math.cos(a), 0.007, 0.011, 0.005, 32, 3)
    m.plate("grey", LEG, FRONT, 0.120, 0.158, 0.050, 0.017, 0.004, 0.008, 0.0015)
    shoe(m, s)


def shoe(m, s):
    at = m.at
    # Form liegt: z der Form wird zu y, y der Form zu z.
    m.at = at @ place(HIP[0], 0, 0) @ Matrix(((1, 0, 0, 0), (0, 0, 1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))

    def share(co):
        t = smooth(BALL[1] - 0.022, BALL[1] + 0.022, co.y)
        return {f"toe_{s}": t, f"foot_{s}": 1.0 - t}

    m.bone = share
    m.cloth("dark", SHOE, -0.095, 0.235, folds=0.0, rows=22, segments=26, caps=True)
    m.bone = f"foot_{s}"
    m.plate("white", SHOE, FRONT, -0.012, 0.108, 0.100, 0.001, 0.007, 0.018, 0.003, 0.002, 0.082)
    for side in (-1, 1):
        m.plate("white", SHOE, side * 1.12, -0.078, 0.100, 0.060, 0.001, 0.007, 0.020, 0.003, 0.0, 0.046)
    m.plate("orange", SHOE, FRONT, 0.030, 0.050, 0.108, 0.007, 0.004, 0.005, 0.001)
    m.at = at @ place(HIP[0], 0, 0)
    m.box("orange", (0.030, 0.012, 0.050), place(0, -0.091, 0.082), 0.004)
    # Sohle mit Profil
    outline = []
    for i in range(40):
        a = math.tau * i / 40
        y = 0.071 + 0.171 * math.cos(a)
        wide = 0.052 + 0.007 * smooth(0.02, 0.15, y) - 0.004 * smooth(0.0, -0.09, y)
        outline.append((wide * math.copysign(abs(math.sin(a)) ** 0.72, math.sin(a)), y))
    m.bone = share
    rows = [[(x * g, y0 + (y - 0.072) * (g - 1) * 0.5 + (y - y0), z) for x, y in outline for y0 in (y,)]
            for g, z in ((0.93, 0.008), (1.02, 0.012), (1.05, 0.020), (1.05, 0.034), (0.99, 0.040))]
    m.surface("rubber", rows, caps=True)
    for i in range(9):
        y = -0.070 + i * 0.034
        wide = 0.080 if 0.06 < y < 0.19 else 0.066
        m.box("rubber", (wide, 0.018, 0.012), place(0, y, 0.006), 0.003, 1)


def arm(m, s):
    """Rechter Arm, hängt in seinen eigenen Koordinaten gerade nach unten."""
    base = m.at
    m.at = base @ place(*SHOULDER) @ Matrix.Rotation(-ARM_OUT, 4, "Y")
    inverse = m.at.inverted()
    upper, lower, _ = ARM_LENGTHS
    elbow, wrist = -upper, -upper - lower

    def local(share):
        return lambda co: share(inverse @ co)

    # Hängt ganz am Arm: So sticht beim Schwingen nichts durch die Schulterkappe.
    m.bone = f"arm_{s}"
    m.bellows("balg", ARM, -0.125, 0.017, 0.002, 0.012, 5, 28)
    m.sphere("balg", 0.070, None, 16)
    # Schulterkappe, nach außen gekippt
    cap = Matrix.Rotation(math.radians(38), 4, "Y") @ place(0, 0, 0.004)
    m.lathe("white", [(0.078, -0.030), (0.092, -0.030), (0.0965, -0.026), (0.0975, 0.000), (0.094, 0.028), (0.083, 0.055),
                      (0.064, 0.077), (0.038, 0.091), (0.0, 0.096)], 40, cap)
    m.lathe("orange", [(0.0965, -0.016), (0.1005, -0.014), (0.1010, 0.000), (0.0995, 0.008), (0.0955, 0.010)], 40, cap)
    m.lathe("grey", [(0.0, 0.094), (0.020, 0.094), (0.022, 0.097), (0.020, 0.100), (0.0, 0.101)], 20, cap)
    m.sleeve("white", ARM, elbow + 0.052, lambda a: -0.088 + 0.018 * math.sin(a), 0.009, 0.008, 0.003, 32, 4, 0.010)
    m.plate("grey", ARM, 1.35, elbow + 0.070, elbow + 0.084, 0.060, 0.015, 0.003, 0.004, 0.001)
    m.bone = local(between([f"arm_{s}", f"elbow_{s}", f"forearm_{s}"],
                           [(elbow + 0.008, elbow + 0.045), (elbow - 0.045, elbow - 0.008)]))
    m.bellows("balg", ARM, elbow - 0.078, elbow + 0.068, -0.001, 0.009, 7, 28)
    m.bone = f"elbow_{s}"
    m.plate("white", ARM, BACK, elbow - 0.038, elbow + 0.040, 0.062, 0.009, 0.010, 0.024, 0.004, 0.006)
    m.bone = f"forearm_{s}"
    m.cloth("cloth", ARM, wrist + 0.0, wrist + 0.050, folds=0.001, rows=3)
    m.sleeve("white", ARM, wrist + 0.040, lambda a: elbow - 0.048 - 0.014 * (1 + math.cos(a)) / 2, 0.006, 0.009, 0.003, 32, 4)
    m.sleeve("orange", ARM, wrist + 0.052, wrist + 0.064, 0.0145, 0.002, 0.001, 32, 1)
    m.sleeve("steel", ARM, wrist + 0.012, wrist + 0.030, 0.006, 0.011, 0.004, 28, 1)
    m.sleeve("grey", ARM, wrist - 0.006, wrist + 0.010, 0.004, 0.012, 0.004, 28, 1)
    if s == "l":  # Armcomputer, zeigt nach außen
        m.plate("grey", ARM, 0.95, elbow - 0.165, elbow - 0.085, 0.074, 0.013, 0.013, 0.010, 0.003)
        m.plate("glass", ARM, 0.95, elbow - 0.157, elbow - 0.093, 0.058, 0.0255, 0.002, 0.005, 0.0008)
        m.plate("screen", ARM, 0.95, elbow - 0.150, elbow - 0.108, 0.048, 0.027, 0.001, 0.003, 0.0004)
    else:
        m.plate("white", ARM, 1.2, elbow - 0.170, elbow - 0.080, 0.050, 0.013, 0.007, 0.014, 0.002, 0.002)
    glove(m, s, wrist)
    m.at = base


def glove(m, s, wrist):
    """Hand hängt entspannt, Handfläche zum Bein, Daumen nach vorn."""
    m.bone = f"hand_{s}"
    palm = Form([(wrist - .108, 0, .002, .016, .040, .040, 2.6), (wrist - .092, 0, .002, .0210, .047, .046, 2.8),
                 (wrist - .06, 0, .002, .0225, .048, .045, 2.7), (wrist - .03, 0, .001, .022, .037, .036, 2.3),
                 (wrist + .002, 0, 0, .029, .031, .031, 2)])
    m.cloth("cloth", palm, wrist - 0.105, wrist + 0.002, folds=0.0008, rows=12, segments=28, caps=True)
    m.plate("grey", palm, RIGHT, wrist - 0.086, wrist - 0.026, 0.062, 0.001, 0.007, 0.014, 0.002, 0.003, 0.048)
    m.plate("orange", palm, RIGHT, wrist - 0.064, wrist - 0.056, 0.040, 0.010, 0.002, 0.002, 0.0008)
    lengths = ((0.040, 0.027, 0.022), (0.043, 0.030, 0.023), (0.040, 0.028, 0.022), (0.033, 0.022, 0.019))
    for i, bones in enumerate(lengths):
        y = 0.036 - i * 0.0238
        p = Vector((0.002, y, wrist - 0.098))
        points, bend = [p + Vector((0, 0, 0.012)), p.copy()], math.radians(10 + 3 * i)
        for length, more in zip(bones, (24, 26, 0)):
            p = p + Vector((-math.sin(bend) * length, 0, -math.cos(bend) * length))
            points.append(p.copy())
            bend += math.radians(more + 2 * i)
        thick = (0.0138, 0.0142, 0.0138, 0.0124)[i]
        m.tube("cloth", points, thick, 9, 2)
        m.sphere("rubber", thick * 1.05, Matrix.Translation(points[-1]), 10)
        m.sphere("dark", thick * 1.13, Matrix.Translation(points[1] + Vector((0.003, 0, 0.002))), 10)
        m.sphere("dark", thick * 1.07, Matrix.Translation(points[2]), 8)
    thumb = [(-0.004, 0.030, wrist - 0.030), (-0.012, 0.050, wrist - 0.056), (-0.022, 0.058, wrist - 0.086), (-0.032, 0.058, wrist - 0.108)]
    m.tube("cloth", thumb, 0.0155, 10, 3)
    m.sphere("rubber", 0.0162, Matrix.Translation(thumb[-1]), 12)


def helmet(m):
    m.bone = "head"
    m.surface("white", [[HELMET.at(z, math.tau * i / 56, 0.0) for i in range(56)]
                        for z in HELMET.z[0] + (HELMET.z[-1] - HELMET.z[0]) * np.sin(np.linspace(0.0, math.pi / 2, 26))])
    low, high, wide = 1.588, 1.768, 0.336
    m.plate("visor", HELMET, FRONT, low, high, wide, 0.002, 0.012, 0.084, 0.004, 0.005, across=24, up=8, steps=8)
    m.rim("dark", HELMET, FRONT, low - 0.006, high + 0.006, wide + 0.012, 0.090, 0.012, 0.002, 0.015, 0.003, 24, 8)
    m.rim("white", HELMET, FRONT, low - 0.018, high + 0.018, wide + 0.036, 0.100, 0.014, 0.001, 0.020, 0.004, 24, 8)
    # Sonnenblende über dem Visier
    m.plate("white", HELMET, FRONT, 1.772, 1.808, 0.210, 0.010, 0.020, 0.017, 0.005, 0.004, 0.150, across=14)
    m.plate("orange", HELMET, FRONT, 1.782, 1.797, 0.066, 0.0325, 0.004, 0.004, 0.001)
    for side in (-1, 1):
        ear = Matrix.Translation((side * 0.138, -0.010, 1.672)) @ Matrix.Rotation(side * math.pi / 2, 4, "Y")
        m.lathe("white", [(0.0, 0.0), (0.046, -0.010), (0.047, 0.012), (0.042, 0.018), (0.030, 0.019)], 36, ear)
        m.lathe("orange", [(0.030, 0.012), (0.032, 0.020), (0.026, 0.022), (0.024, 0.014)], 36, ear)
        m.lathe("grey", [(0.026, 0.012), (0.024, 0.017), (0.0, 0.018)], 36, ear)
        # Lampe neben dem Visier
        lamp = place(side * 0.138, 0.050, 1.742) @ turn_z(-side * 0.18)
        m.box("grey", (0.030, 0.062, 0.036), lamp, 0.007)
        m.cylinder("steel", 0.0135, 0.010, lamp @ place(0, 0.032, 0) @ Matrix.Rotation(math.pi / 2, 4, "X"), 20, 0.002)
        m.cylinder("lamp", 0.0105, 0.006, lamp @ place(0, 0.0365, 0) @ Matrix.Rotation(math.pi / 2, 4, "X"), 20, 0.001)
        m.plate("orange", HELMET, side * 2.45, 1.632, 1.775, 0.028, 0.001, 0.004, 0.008, 0.001, 0.0, 0.020)
    m.plate("grey", HELMET, BACK, 1.640, 1.700, 0.140, 0.001, 0.010, 0.018, 0.003)
    for i in range(4):
        m.plate("dark", HELMET, BACK, 1.650 + i * 0.0115, 1.6565 + i * 0.0115, 0.100, 0.010, 0.002, 0.003, 0.0008)
    m.bone = between(["head", "chest"], [(1.535, 1.565)])
    m.bellows("balg", Form([(1.52, 0, .004, .102, .102, .102, 2), (1.575, 0, .008, .102, .104, .102, 2)]), 1.522, 1.572, 0.0, 0.007, 3, 48)


def backpack(m):
    m.bone = "pack"
    back = turn_z(math.pi)  # Vorderseite der Bauteile zeigt nach hinten
    m.at = back
    m.box("white", (0.330, 0.150, 0.400), place(0, 0.205, 1.315), 0.028, 3)
    m.box("white", (0.262, 0.112, 0.110), place(0, 0.200, 1.530), 0.024, 3)
    m.box("grey", (0.250, 0.060, 0.330), place(0, 0.118, 1.330), 0.012, 2)
    # Rückseite: Blech mit Aufschrift, Lüftung, Klappe
    m.panel("white", 0.270, 0.190, 0.012, 0.022, place(0, 0.280, 1.385))
    m.text("print", "MARS 01", 0.052, place(0, 0.2905, 1.425))
    m.panel("orange", 0.230, 0.012, 0.003, 0.003, place(0, 0.292, 1.383))
    for i in range(5):
        m.panel("dark", 0.150, 0.0065, 0.0025, 0.003, place(0.022, 0.292, 1.312 + i * 0.0115))
    m.panel("grey", 0.034, 0.050, 0.004, 0.006, place(-0.092, 0.292, 1.335))
    for i in range(3):
        m.panel("screen", 0.018, 0.0075, 0.003, 0.002, place(-0.092, 0.296, 1.322 + i * 0.013))
    m.panel("grey", 0.250, 0.085, 0.010, 0.016, place(0, 0.280, 1.215))
    for x in (-0.085, 0.0, 0.085):
        m.cylinder("steel", 0.016, 0.012, place(x, 0.294, 1.215) @ Matrix.Rotation(math.pi / 2, 4, "X"), 20, 0.003)
        m.cylinder("dark", 0.010, 0.014, place(x, 0.295, 1.215) @ Matrix.Rotation(math.pi / 2, 4, "X"), 16, 0.002)
    m.panel("grey", 0.190, 0.060, 0.008, 0.014, place(0, 0.255, 1.537))
    m.panel("orange", 0.060, 0.014, 0.005, 0.004, place(0, 0.263, 1.537))
    for side in (-1, 1):
        # Seiten: orange Flächen und Griffe
        out = place(side * 0.165, 0.205, 1.335) @ turn_z(-side * math.pi / 2)
        m.panel("orange", 0.100, 0.250, 0.006, 0.018, out)
        m.panel("white", 0.066, 0.110, 0.005, 0.012, out @ place(0, 0.005, 0.045))
        m.panel("dark", 0.056, 0.040, 0.004, 0.008, out @ place(0, 0.005, -0.075))
        m.tube("steel", [(side * 0.095, 0.205, 1.580), (side * 0.095, 0.205, 1.608), (side * 0.055, 0.205, 1.616),
                         (side * 0.015, 0.205, 1.608), (side * 0.015, 0.205, 1.580)], 0.0065, 10, 5)
        # Goldene Tanks unten
        m.at = back @ place(side * 0.082, 0.205, 1.082)
        m.lathe("foil", [(0, -0.052), (0.030, -0.047), (0.052, -0.030), (0.060, -0.008), (0.060, 0.030), (0.050, 0.040), (0, 0.045)], 28)
        m.ring("steel", 0.060, 0.004, place(0, 0, 0.012), 32, 8)
        m.cylinder("grey", 0.016, 0.018, place(0, 0, -0.056), 16, 0.003)
        m.at = back
    m.cylinder("grey", 0.011, 0.030, place(0.118, 0.215, 1.520), 14, 0.003)
    m.cylinder("dark", 0.0035, 0.230, place(0.118, 0.215, 1.640), 8, 0.001, top=0.0022)
    m.sphere("orange", 0.0075, place(0.118, 0.215, 1.757), 12)
    m.at = Matrix.Identity(4)


def build(paints):
    m = Suit(BONES)
    torso(m)
    pelvis(m)
    for s, mirror in (("r", 1.0), ("l", -1.0)):
        m.at = Matrix.Diagonal((mirror, 1, 1, 1))
        leg(m, s)
        arm(m, s)
    m.at = Matrix.Identity(4)
    helmet(m)
    backpack(m)
    return m.join("Astronaut", paints)


def skeleton(suit):
    data = bpy.data.armatures.new("Skeleton")
    armature = bpy.data.objects.new("Skeleton", data)
    bpy.context.collection.objects.link(armature)
    k.select(armature)
    bpy.ops.object.mode_set(mode="EDIT")

    def bone(name, head, tail, parent=None):
        b = data.edit_bones.new(name)
        b.head, b.tail, b.roll = head, tail, 0.0
        if parent:
            b.parent = data.edit_bones[parent]

    middle = (0, 0, HIP[2])
    bone("hips", middle, WAIST)
    bone("spine", WAIST, CHEST, "hips")
    bone("chest", CHEST, NECK, "spine")
    bone("head", NECK, (0, 0, 1.86), "chest")
    bone("pack", (0, -0.13, 1.12), (0, -0.13, 1.60), "chest")
    down = Vector((math.sin(ARM_OUT), 0, -math.cos(ARM_OUT)))
    elbow = Vector(SHOULDER) + down * ARM_LENGTHS[0]
    wrist = elbow + down * ARM_LENGTHS[1]
    hand = wrist + down * ARM_LENGTHS[2]
    for s, side in (("r", 1), ("l", -1)):
        def at(p, dy=0.0, side=side):
            return (p[0] * side, p[1] + dy, p[2])
        bone(f"thigh_{s}", at(HIP), at(KNEE), "hips")
        bone(f"knee_{s}", at(KNEE), at(KNEE, 0.06), f"thigh_{s}")
        bone(f"shin_{s}", at(KNEE), at(ANKLE), f"thigh_{s}")
        bone(f"foot_{s}", at(ANKLE), at(BALL), f"shin_{s}")
        bone(f"toe_{s}", at(BALL), at(TIP), f"foot_{s}")
        bone(f"arm_{s}", at(SHOULDER), at(elbow), "chest")
        bone(f"elbow_{s}", at(elbow), at(elbow, -0.06), f"arm_{s}")
        bone(f"forearm_{s}", at(elbow), at(wrist), f"arm_{s}")
        bone(f"hand_{s}", at(wrist), at(hand), f"forearm_{s}")
    bpy.ops.object.mode_set(mode="OBJECT")
    suit.modifiers.new("Skeleton", "ARMATURE").object = armature
    suit.parent = armature
    return armature


def export(suit, armature):
    bpy.ops.object.select_all(action="DESELECT")
    armature.select_set(True)
    suit.select_set(True)
    bpy.context.view_layer.objects.active = armature
    path = os.path.join(PROJECT, "models", "astronaut.glb")
    bpy.ops.export_scene.gltf(filepath=path, use_selection=True, export_materials="NONE", export_tangents=False,
                              export_animations=False, export_skins=True, export_influence_nb=4)
    print("astronaut.glb", os.path.getsize(path) // 1024, "KB")


def look(suit, armature=None):
    sys.path.insert(0, PREVIEW)
    import rlib
    scene, camera = rlib.setup((620, 900), 20)
    shots = [((0, 6, 1.1), (0, 0, 0.96), 2.05), ((-4.2, -4.2, 1.8), (0, 0, 0.96), 2.05), ((5, 0.4, 1.2), (0, 0, 0.96), 2.05),
             ((2.2, 3.6, 1.9), (0, 0, 1.45), 1.0), ((-0.6, -4, 1.8), (0, -0.05, 1.42), 0.9), ((2.4, 3.2, 0.9), (0.05, 0.02, 0.45), 1.0)]
    only = [int(c) for c in os.environ.get("SHOTS", "012345")]
    for index in only:
        place_, target, ortho = shots[index]
        rlib.shot(scene, camera, place_, target, f"{PREVIEW}/suit_{index}.png", ortho=ortho)


def bake(suit, paints):
    """Alles in drei Texturen. Alpha der dritten ist 0,1, wo etwas leuchtet, sonst 1."""
    size = int(os.environ.get("SIZE", SIZE))
    r = {}
    for what in ("color", "rough", "metal"):
        for paint in paints.values():
            paint.show(what)
        r[what] = k.bake(suit, "EMIT", size, 2)
    for name, paint in paints.items():
        paint.glow = 1.0 if name in ("screen", "lamp") else 0.0
        paint.show("glow")
    glow = k.bake(suit, "EMIT", size, 1)[..., 0]
    for paint in paints.values():
        paint.show(None)
    r["normal"] = k.bake(suit, "NORMAL", size, 2)
    shade = k.enlarge(k.bake(suit, "AO", size // 2, 40), 2)[..., 0]
    path = os.path.join(PROJECT, "models", "astronaut")
    k.save(k.to_srgb(r["color"]), path + "_color.png")
    k.save(r["normal"], path + "_normal.png")
    k.save(np.stack((shade, r["rough"][..., 0], r["metal"][..., 0], 1.0 - 0.9 * np.clip(glow, 0, 1)), axis=2), path + "_orm.png")


def main():
    k.reset()
    paints = materials()
    suit = build(paints)
    k.finish(suit)
    if "--look" in sys.argv:
        look(suit)
        return
    if "--shape" not in sys.argv:
        bake(suit, paints)
    export(suit, skeleton(suit))


main()
