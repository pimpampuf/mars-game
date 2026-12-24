"""Baut die Landekapsel von außen, backt ihre Texturen und schreibt sie nach models/.

Aufruf: python lander.py <Projektordner> [Testbild-Ordner] [Schalter]
  --look   nur Testbilder, keine Texturen
  --base / --cabin   nur die Texturen dieses Teils, so laufen beide gleichzeitig
  --paint  nur Farben neu, Schatten und Sonne aus den vorhandenen Texturen (nach Formänderungen nicht erlaubt)
Maße und Aufteilung passen zu scripts/lander.gd (Kollision, Leiter, Blinklicht).
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit as k  # noqa: E402
from kit import Paint, bpy, place, turn_z  # noqa: E402

from mathutils import Matrix, Vector  # noqa: E402

PROJECT = os.path.abspath(sys.argv[1])
PREVIEW = sys.argv[2] if len(sys.argv) > 2 and not sys.argv[2].startswith("--") else None
SIZE = 2048

# Wie in scripts/sun.gd und Lander.SITE: Richtung zur Sonne, umgerechnet in das Modell.
SUN_ELEVATION, SUN_AZIMUTH, SITE = math.radians(15), math.radians(46), (9.5, -15.0)

RIGHT = math.pi / 2


def materials():
    return {
        "foil": Paint("foil", (0.92, 0.38, 0.06), 0.30, 1.0, dust=0.3, crinkle=0.032, variation=0.2),
        "silver": Paint("silver", (0.72, 0.70, 0.66), 0.34, 1.0, dust=0.3, crinkle=0.022, variation=0.12),
        "white": Paint("white", (0.62, 0.605, 0.575), 0.55, dust=0.85, grime=0.75, streaks=0.35, grain=0.0012, variation=0.08),
        "grey": Paint("grey", (0.30, 0.30, 0.31), 0.45, 0.75, dust=0.9, grime=0.6, grain=0.0008),
        "steel": Paint("steel", (0.58, 0.57, 0.55), 0.25, 1.0, dust=0.6, grime=0.4),
        "dark": Paint("dark", (0.035, 0.035, 0.04), 0.6, dust=0.7),
        "gap": Paint("gap", (0.02, 0.02, 0.022), 0.9, dust=0.2),
        "bell": Paint("bell", (0.16, 0.12, 0.11), 0.42, 0.85, dust=0.35, grime=0.4, streaks=0.5, variation=0.4),
        "glass": Paint("glass", (0.012, 0.014, 0.018), 0.05, 0.0, dust=0.25),
        "orange": Paint("orange", (0.72, 0.17, 0.025), 0.5, dust=0.7, grime=0.6, streaks=0.3, grain=0.001),
        "print": Paint("print", (0.05, 0.05, 0.06), 0.6, dust=0.4),
        "lamp": Paint("lamp", (0.9, 0.88, 0.8), 0.15, dust=0.0),
    }


def descent_stage(m):
    """Goldener Unterbau: Achteck mit Folie, Tanks, Triebwerk."""
    inner, low, high = 1.80, 1.52, 2.96
    m.lathe("gap", [(0, 1.16), (1.42, 1.16), (1.90, 1.5), (1.90, 3.0), (0, 3.0)], 8, turn_z(math.pi / 8))
    for i in range(8):
        a = math.tau * i / 8
        side = turn_z(-a)
        width = 2 * inner * math.tan(math.pi / 8)
        out = side @ place(0, inner, (low + high) / 2)
        # Folie in zwei Bahnen, dazwischen ein Klebestreifen
        for part in (-1, 1):
            m.foil("foil", width - 0.12, (high - low) / 2 - 0.05, out @ place(0, 0.0, part * (high - low) / 4), 22, 12,
                   seed=i * 2 + part, depth=0.024)
        m.box("foil", (width - 0.1, 0.016, 0.055), out @ place(0, 0.012, 0), 0.004)
        # Schräge darunter
        lower = side @ place(0, 1.58, 1.335) @ Matrix.Rotation(-0.905, 4, "X")
        m.foil("foil", width * 0.86, 0.50, lower, 16, 8, seed=30 + i, depth=0.02, puff=0.015)
        # Kantenprofile mit Schrauben
        corner = turn_z(-a - math.pi / 8)
        edge = inner / math.cos(math.pi / 8)
        m.box("grey", (0.11, 0.05, high - low + 0.06), corner @ place(0, edge - 0.008, (low + high) / 2), 0.012)
        for z in (1.62, 1.93, 2.24, 2.55, 2.86):
            m.bolt("steel", corner @ place(0, edge + 0.017, z), 0.017, 0.01)
    octagon = turn_z(math.pi / 8)
    m.lathe("grey", [(1.7, 2.96), (2.03, 2.96), (2.075, 2.985), (2.075, 3.085), (2.045, 3.115), (0, 3.115)], 8, octagon)
    m.lathe("grey", [(1.7, 1.47), (1.985, 1.47), (2.0, 1.485), (2.0, 1.55), (1.985, 1.565), (1.7, 1.565)], 8, octagon)
    # Deck: Trittflächen und Befestigungspunkte
    for i in range(16):
        a = math.tau * (i + 0.5) / 16
        m.cylinder("steel", 0.022, 0.03, turn_z(-a) @ place(0, 1.80, 3.125), 6, 0.004)

    # Kugeltanks an den Schrägseiten
    for i in range(4):
        side = turn_z(-math.tau * (i + 0.5) / 4)
        at = side @ place(0, 1.70, 2.28)
        m.sphere("silver", 0.52, at, 40)
        face = side @ place(0, inner + 0.01, 2.28) @ Matrix.Rotation(-math.pi / 2, 4, "X")
        m.ring("grey", 0.535, 0.035, face, 48, 10)
        m.ring("grey", 0.523, 0.014, at, 48, 8)
        m.ring("grey", 0.523, 0.014, at @ Matrix.Rotation(math.pi / 2, 4, "Y"), 48, 8)
        m.cylinder("steel", 0.055, 0.07, at @ place(0, 0.38, 0.38) @ Matrix.Rotation(-math.pi / 4, 4, "X"), 16)
        m.tube("steel", [side @ Vector(p) for p in ((0, 2.10, 2.69), (0.02, 2.13, 2.80), (0.16, 1.99, 2.89), (0.3, 1.86, 2.92))], 0.018)

    # Geräteluken links und rechts, Kühler hinten
    for a in (RIGHT, -RIGHT):
        side = turn_z(-a)
        m.plate("white", 1.05, 0.86, 0.05, 0.07, side @ place(0, inner + 0.035, 2.25))
        m.plate("white", 0.92, 0.73, 0.022, 0.05, side @ place(0, inner + 0.08, 2.25))
        m.tube("steel", [side @ Vector((x, inner + y, 1.98)) for x, y in ((-0.18, 0.1), (-0.17, 0.15), (0.17, 0.15), (0.18, 0.1))], 0.012, 8, 3)
        for x in (-0.42, 0.42):
            for z in (1.93, 2.25, 2.57):
                m.bolt("steel", side @ place(x, inner + 0.10, z), 0.016)
        m.text("print", "FRACHT 1" if a > 0 else "FRACHT 2", 0.11, side @ place(0, inner + 0.10, 2.42))
    back = turn_z(math.pi)
    m.plate("grey", 1.2, 1.0, 0.045, 0.04, back @ place(0, inner + 0.03, 2.25))
    for i in range(15):
        m.box("steel", (1.08, 0.055, 0.012), back @ place(0, inner + 0.095, 1.83 + i * 0.06), 0.003)

    # Triebwerk
    m.lathe("grey", [(0.5, 1.16), (0.5, 1.08), (0.34, 1.02), (0.22, 1.0)], 32)
    bell = [(0.17, 1.02), (0.165, 0.97), (0.20, 0.90), (0.30, 0.78), (0.42, 0.65), (0.52, 0.52), (0.585, 0.40), (0.60, 0.385),
            (0.59, 0.375), (0.565, 0.395), (0.50, 0.52), (0.40, 0.65), (0.28, 0.78), (0.17, 0.92), (0, 0.95)]
    m.lathe("bell", bell, 56)
    for z, r in ((0.80, 0.292), (0.66, 0.418), (0.52, 0.527)):
        m.ring("steel", r, 0.012, place(0, 0, z), 56, 8)
    for i in range(3):
        a = math.tau * i / 3 + 0.4
        m.tube("steel", [(0.45 * math.sin(a), 0.45 * math.cos(a), 1.12), (0.40 * math.sin(a), 0.40 * math.cos(a), 0.98),
                         (0.27 * math.sin(a), 0.27 * math.cos(a), 0.88)], 0.022)


def legs(m):
    for i in range(4):
        m.at = turn_z(-math.tau * i / 4)
        top, foot = Vector((0, 1.93, 2.75)), Vector((0, 3.7, 0.20))
        knee, end = top.lerp(foot, 0.56), top.lerp(foot, 0.985)
        direction = (foot - top).normalized()
        m.strut("white", top, knee, 0.092, 24, 0.012)
        m.strut("steel", knee - direction * 0.05, end, 0.058, 20)
        for t, r in ((0.0, 0.115), (0.24, 0.103), (0.50, 0.108), (0.552, 0.118)):
            c = top.lerp(foot, t)
            m.strut("grey", c, c + direction * 0.055, r, 24, 0.01)
        m.strut("foil", top.lerp(foot, 0.05), top.lerp(foot, 0.22), 0.105, 20, 0.02)
        for side in (-1, 1):
            a, b = Vector((0.86 * side, 1.74, 1.58)), knee + direction * 0.02 + Vector((0.07 * side, 0, 0))
            m.strut("grey", a, a.lerp(b, 0.55), 0.046, 16)
            m.strut("steel", a.lerp(b, 0.5), b, 0.032, 14)
            m.sphere("grey", 0.066, place(*a), 16)
            m.sphere("grey", 0.055, place(*b), 14)
            c = Vector((0.62 * side, 1.88, 2.92))
            m.strut("grey", c, top.lerp(foot, 0.235) + Vector((0.09 * side, 0, 0)), 0.028, 12)
        # Fußteller
        m.sphere("steel", 0.085, place(0, 3.7, 0.20), 20)
        m.lathe("grey", [(0, 0.0), (0.30, 0.0), (0.44, 0.035), (0.485, 0.10), (0.487, 0.115), (0.47, 0.118), (0.43, 0.06),
                         (0.28, 0.035), (0.12, 0.05), (0.10, 0.14), (0, 0.15)], 40, place(0, 3.7, 0.015))
        for n in range(6):
            a = math.tau * n / 6
            m.box("grey", (0.018, 0.26, 0.05), place(0, 3.7, 0.075) @ turn_z(a) @ place(0, 0.24, 0) @ Matrix.Rotation(0.12, 4, "X"), 0.004)
    m.at = Matrix.Identity(4)


def ladder(m):
    top, bottom = Vector((0, 2.72, 3.12)), Vector((0, 3.66, 0.62))
    for side in (-1, 1):
        x = Vector((0.235 * side, 0, 0))
        m.strut("white", top + x, bottom + x, 0.028, 14)
        m.sphere("orange", 0.034, place(*(bottom + x)), 14)
        for t in (0.18, 0.55):
            p = top.lerp(bottom, t)
            m.strut("grey", p + x, p + x * 0.35 + Vector((0, -0.24, -0.10)), 0.016, 10)
    for i in range(9):
        p = top.lerp(bottom, (i + 0.6) / 9.2)
        m.strut("steel", p - Vector((0.235, 0, 0)), p + Vector((0.235, 0, 0)), 0.019, 12)
        m.box("dark", (0.36, 0.036, 0.012), place(p.x, p.y, p.z + 0.018), 0.003)

    # Vorbau: Rahmen, Gitterrost, Geländer
    y0, y1, z = 1.50, 2.72, 3.14
    for side in (-1, 1):
        m.box("grey", (0.05, y1 - y0, 0.075), place(0.53 * side, (y0 + y1) / 2, z), 0.01)
        m.strut("grey", (0.48 * side, 2.55, 3.09), (0.40 * side, 1.95, 2.72), 0.024, 12)
        rail = [(0.53 * side, 2.66, 3.17), (0.53 * side, 2.66, 3.95), (0.53 * side, 2.58, 4.06), (0.53 * side, 1.62, 4.06), (0.53 * side, 1.44, 4.03)]
        m.tube("orange", rail, 0.021, 12, 6)
        m.tube("white", [(0.53 * side, 2.66, 3.62), (0.53 * side, 2.0, 3.62), (0.53 * side, 1.42, 3.62)], 0.014, 10, 2)
        m.strut("white", (0.53 * side, 2.05, 3.16), (0.53 * side, 2.05, 4.06), 0.016, 10)
    for y in (y0 + 0.03, y1 - 0.02):
        m.box("grey", (1.02, 0.05, 0.075), place(0, y, z), 0.01)
    for i in range(23):
        m.box("steel", (1.02, 0.010, 0.034), place(0, y0 + 0.08 + i * 0.05, z + 0.012), 0.002, 1)
    for x in (-0.34, 0.0, 0.34):
        m.box("steel", (0.012, y1 - y0 - 0.06, 0.02), place(x, (y0 + y1) / 2, z + 0.002), 0.002, 1)


def cabin(m):
    radius = 1.43
    m.lathe("gap", [(0, 3.1), (radius, 3.1), (radius, 4.74), (0.70, 5.49), (0, 5.49)], 64)
    m.lathe("grey", [(1.40, 3.11), (1.56, 3.11), (1.575, 3.125), (1.575, 3.185), (1.50, 3.25), (1.44, 3.25)], 64)
    for i in range(28):
        m.cylinder("steel", 0.018, 0.024, turn_z(math.tau * i / 28) @ place(0, 1.54, 3.195), 6, 0.004)
    # Außenbleche: vorn Platz für Luke und Fenster, sonst zwölf Felder
    edges = [0.35, 0.90, 1.40, 1.90, 2.40, 2.90, 3.383, 3.883, 4.383, 4.883, 5.383, 5.933]
    for i in range(len(edges) - 1):
        a, b = edges[i] + 0.007, edges[i + 1] - 0.007
        for z0, z1 in ((3.265, 3.80), (3.815, 4.425)):
            m.curved_plate("white", radius, z0, z1, a, b, 0.022, columns=8)
            for a2 in (a + 0.028, b - 0.028):
                steps = 4
                for n in range(steps):
                    z = z0 + 0.05 + (z1 - z0 - 0.1) * n / (steps - 1)
                    m.bolt("steel", turn_z(-a2) @ place(0, radius + 0.020, z), 0.0095, 0.006)
    m.curved_plate("white", radius, 4.44, 4.455, 0.0, math.tau, 0.02, columns=64, bevel=0.003)
    m.curved_plate("orange", radius, 4.465, 4.60, 0.0, math.tau, 0.026, columns=72, bevel=0.005)
    m.curved_plate("white", radius, 4.61, 4.73, 0.0, math.tau, 0.022, columns=72, bevel=0.006)
    m.curved_plate("white", radius, 3.265, 4.425, -0.35 + 0.007, 0.35 - 0.007, 0.016, columns=10)
    # Kegeldach
    for i in range(10):
        a = math.tau * i / 10
        m.curved_plate("white", 1.435, 4.755, 5.46, a + 0.008, a + math.tau / 10 - 0.008, 0.02, 0.735, columns=7)
        for t in (0.12, 0.5, 0.88):
            r, z = 1.435 + (0.735 - 1.435) * t, 4.755 + 0.705 * t
            lean = Matrix.Rotation(math.atan2(0.70, 0.705), 4, "X")
            for off in (0.05, math.tau / 10 - 0.05):
                m.bolt("steel", turn_z(-a - off) @ place(0, r + 0.013, z + 0.013) @ lean, 0.0095, 0.006)
    # Kopplungsring oben
    m.lathe("grey", [(0.60, 5.45), (0.76, 5.45), (0.775, 5.47), (0.775, 5.52), (0.68, 5.56), (0.62, 5.56), (0.62, 5.74), (0.60, 5.765),
                     (0.52, 5.765), (0.50, 5.745), (0.50, 5.70), (0, 5.70)], 56)
    m.lathe("dark", [(0.46, 5.70), (0.46, 5.73), (0.43, 5.75), (0.12, 5.765), (0, 5.765)], 48)
    m.ring("steel", 0.20, 0.014, place(0, 0, 5.80), 32, 8)
    for i in range(3):
        side = turn_z(math.tau * i / 3)
        m.strut("steel", side @ Vector((0, 0.03, 5.80)), side @ Vector((0, 0.20, 5.80)), 0.011, 8)
        m.box("steel", (0.16, 0.022, 0.13), side @ place(0, 0.56, 5.80) @ Matrix.Rotation(0.35, 4, "X"), 0.008)
    for i in range(12):
        m.cylinder("steel", 0.016, 0.02, turn_z(math.tau * i / 12) @ place(0, 0.725, 5.545), 6, 0.004)
    hatch(m)
    windows(m)
    fittings(m)


def hatch(m):
    m.frame("grey", 0.96, 1.24, 0.10, 0.11, 0.13, place(0, 1.405, 3.83))
    m.plate("white", 0.77, 1.05, 0.075, 0.075, place(0, 1.40, 3.83), 0.014)
    m.frame("dark", 0.785, 1.065, 0.022, 0.085, 0.085, place(0, 1.40, 3.83))
    m.frame("grey", 0.35, 0.27, 0.035, 0.03, 0.06, place(0, 1.472, 4.09))
    m.plate("glass", 0.30, 0.22, 0.012, 0.04, place(0, 1.472, 4.09), 0.003)
    m.plate("white", 0.56, 0.34, 0.012, 0.05, place(0, 1.472, 3.56), 0.006)
    m.text("print", "MARS 01", 0.115, place(0, 1.484, 3.60))
    m.box("orange", (0.42, 0.006, 0.018), place(0, 1.486, 3.51), 0.002)
    # Drehgriff
    wheel = place(0.0, 1.535, 3.83) @ Matrix.Rotation(-math.pi / 2, 4, "X")
    m.ring("orange", 0.085, 0.012, wheel, 32, 10)
    m.cylinder("steel", 0.024, 0.07, place(0, 1.505, 3.83) @ Matrix.Rotation(-math.pi / 2, 4, "X"), 16)
    for i in range(3):
        a = math.tau * i / 3
        m.strut("steel", (0, 1.535, 3.83), (0.085 * math.sin(a), 1.535, 3.83 + 0.085 * math.cos(a)), 0.008, 8)
    for z in (3.45, 4.21):  # Scharniere
        m.cylinder("steel", 0.026, 0.13, place(0.415, 1.51, z), 16)
        m.box("grey", (0.12, 0.022, 0.09), place(0.365, 1.485, z), 0.006)
    for z in (3.42, 3.83, 4.24):
        m.box("steel", (0.05, 0.03, 0.07), place(-0.415, 1.51, z), 0.008)
    for x in (-0.443, 0.443):
        for z in (3.36, 3.6, 3.83, 4.06, 4.30):
            m.bolt("steel", place(x, 1.513, z), 0.011, 0.006)


def windows(m):
    for side in (-1, 1):
        at = turn_z(-0.625 * side) @ place(0, 1.40, 4.11)
        m.frame("grey", 0.60, 0.54, 0.075, 0.095, 0.10, at)
        m.frame("dark", 0.462, 0.402, 0.02, 0.082, 0.055, at)
        m.plate("glass", 0.44, 0.38, 0.064, 0.05, at, 0.002)
        for x in (-0.262, 0, 0.262):
            for z in (-0.232, 0, 0.232):
                if x or z:
                    m.bolt("steel", at @ place(x, 0.093, z), 0.010, 0.006)
        # Sonnenblende
        m.box("white", (0.58, 0.16, 0.014), at @ place(0, 0.14, 0.285) @ Matrix.Rotation(-0.22, 4, "X"), 0.004)


def fittings(m):
    # Steuerdüsen
    for a in (1.08, -1.08, 2.36, -2.36):
        side = turn_z(-a)
        m.plate("grey", 0.42, 0.44, 0.03, 0.05, side @ place(0, 1.445, 4.10))
        m.box("white", (0.25, 0.20, 0.25), side @ place(0, 1.56, 4.10), 0.028, 3)
        bell = [(0.022, 0), (0.030, 0.02), (0.052, 0.07), (0.070, 0.13), (0.074, 0.135), (0.066, 0.13), (0.045, 0.07), (0.018, 0.02), (0, 0.02)]
        for turn in ("up", "down", "left", "right"):
            aim = {"up": Matrix.Identity(4), "down": Matrix.Rotation(math.pi, 4, "X"),
                   "left": Matrix.Rotation(math.pi / 2, 4, "Y"), "right": Matrix.Rotation(-math.pi / 2, 4, "Y")}[turn]
            m.lathe("bell", bell, 24, side @ place(0, 1.585, 4.10) @ aim @ place(0, 0, 0.115))
        m.tube("steel", [side @ Vector(p) for p in ((0.06, 1.50, 3.98), (0.07, 1.50, 3.90), (0.05, 1.475, 3.80))], 0.012, 8)
    # Aufschrift seitlich
    for a in (1.65, -1.65):
        m.text("print", "MARS 01", 0.27, turn_z(-a) @ place(0, 0, 4.17), radius=1.4525)
        m.text("orange", "LANDEKAPSEL", 0.085, turn_z(-a) @ place(0, 0, 3.96), radius=1.4525)
    # Griffe und Leitungen
    for a in (1.15, -1.15, 2.15, -2.15):
        side = turn_z(-a)
        m.tube("orange", [side @ Vector((0, y, z)) for y, z in ((1.45, 3.42), (1.53, 3.45), (1.53, 3.71), (1.45, 3.74))], 0.014, 10, 5)
    for a in (2.75, 2.82, 2.89):
        side = turn_z(-a)
        m.tube("steel", [side @ Vector((0, y, z)) for y, z in ((1.60, 3.12), (1.51, 3.24), (1.485, 3.5), (1.485, 4.3), (1.485, 4.70), (1.42, 4.80), (0.80, 5.44))], 0.014, 8, 4)
    # Gerätekasten hinten
    back = turn_z(math.pi)
    m.box("white", (0.92, 0.36, 0.85), back @ place(0, 1.60, 3.78), 0.035, 3)
    for i in range(9):
        m.box("dark", (0.62, 0.012, 0.022), back @ place(0, 1.782, 3.55 + i * 0.055), 0.003)
    m.plate("white", 0.72, 0.16, 0.014, 0.03, back @ place(0, 1.778, 4.10))
    m.text("print", "LEBENSERHALTUNG", 0.062, back @ place(0, 1.793, 4.10))
    # Scheinwerfer unter dem Vorbau
    for x in (-0.68, 0.68):
        aim = place(x, 1.93, 3.24) @ Matrix.Rotation(-math.pi / 2 - 0.35, 4, "X")
        m.lathe("grey", [(0, -0.09), (0.05, -0.085), (0.085, -0.02), (0.092, 0.05), (0.082, 0.05)], 24, aim)
        m.lathe("lamp", [(0.082, 0.044), (0.05, 0.05), (0, 0.052)], 24, aim)
        m.strut("grey", (x, 1.90, 3.12), (x, 1.90, 3.20), 0.018, 10)
    # Schüssel
    base, center = Vector((0.75, -0.70, 5.12)), Vector((1.15, -1.05, 6.02))
    aim = Vector((0.55, 0.50, 0.67)).normalized()
    m.strut("grey", base, center - aim * 0.10, 0.032, 14)
    m.box("grey", (0.13, 0.13, 0.12), place(*(center - aim * 0.10)), 0.015)
    dish = place(*center) @ aim.to_track_quat("Z", "Y").to_matrix().to_4x4()
    outer = [(0.56 * i / 14, 0.62 * (0.56 * i / 14) ** 2) for i in range(15)]
    m.lathe("white", outer + [(0.572, 0.205), (0.565, 0.215)] + [(r, z + 0.014) for r, z in outer[::-1]], 56, dish)
    for i in range(3):
        a = math.tau * i / 3
        m.strut("steel", dish @ Vector((0.44 * math.sin(a), 0.44 * math.cos(a), 0.13)), dish @ Vector((0, 0, 0.45)), 0.008, 8)
    m.cylinder("grey", 0.045, 0.07, dish @ place(0, 0, 0.44), 16, top=0.03)
    m.cylinder("grey", 0.12, 0.07, dish @ place(0, 0, -0.03), 20)
    # Mast mit Querträger, oben sitzt das Blinklicht des Spiels
    x, y = -0.35, -0.2
    m.cylinder("grey", 0.075, 0.10, place(x, y, 5.72), 20)
    m.strut("white", (x, y, 5.6), (x, y, 6.6), 0.038, 16)
    m.strut("grey", (x, y, 6.55), (x, y, 6.62), 0.048, 16)
    m.strut("steel", (x, y, 6.6), (x, y, 8.12), 0.023, 12)
    m.strut("steel", (x - 0.42, y, 7.2), (x + 0.42, y, 7.2), 0.013, 10)
    for s in (-1, 1):
        m.strut("white", (x + 0.42 * s, y, 7.10), (x + 0.42 * s, y, 7.36), 0.022, 12)
        m.strut("steel", (x + 0.03 * s, y, 6.95), (x + 0.26 * s, y, 7.2), 0.007, 8)
    m.cylinder("grey", 0.05, 0.05, place(x, y, 8.13), 16)
    m.sphere("orange", 0.062, place(x, y, 8.22), 20)
    for s in range(3):
        a = math.tau * s / 3
        m.tube("steel", [(x + 0.05 * math.sin(a), y + 0.05 * math.cos(a), 8.14), (x + 0.085 * math.sin(a), y + 0.085 * math.cos(a), 8.22),
                         (x, y, 8.31)], 0.005, 6, 5)
    # Stabantennen
    for px, py, h in ((0.55, 0.35, 0.9), (-0.62, 0.30, 0.6)):
        m.cylinder("grey", 0.03, 0.08, place(px, py, 5.52), 12)
        m.strut("dark", (px, py, 5.5), (px * 1.25, py * 1.25, 5.5 + h), 0.006, 8)


def sun_direction():
    """Richtung zur Sonne im Modell. Im Spiel zeigt die Luke (-Z) zum Startpunkt (0, 0)."""
    up = SUN_ELEVATION
    game = Vector((math.cos(up) * math.sin(SUN_AZIMUTH), math.sin(up), math.cos(up) * math.cos(SUN_AZIMUTH)))
    yaw = math.atan2(SITE[0], SITE[1] * 1.0)
    local = Matrix.Rotation(-yaw, 4, "Y") @ game
    return Vector((local.x, -local.z, local.y))


def bake_part(obj, path):
    result = {}
    for what in ("color", "rough", "metal"):
        for paint in PAINTS.values():
            paint.show(what)
        result[what] = k.bake(obj, "EMIT", SIZE, 2)
    for paint in PAINTS.values():
        paint.show(None)
    result["normal"] = k.bake(obj, "NORMAL", SIZE, 2)
    if "--paint" in sys.argv:
        old = k.load(path + "_orm.png")
        result["ao"], result["sun"] = old[..., :1], (old[..., 3:] - 0.1) / 0.9
        return result
    result["ao"] = k.enlarge(k.bake(obj, "AO", SIZE // 2, 40), 2)
    # Wo die Sonne hinkommt. Sie steht im Spiel fest, deshalb geht das vorab.
    result["sun"] = k.bake(obj, "SHADOW", SIZE, 10)
    return result


PAINTS = {}


def main():
    scene = k.reset()
    PAINTS.update(materials())
    m = k.Kit()
    descent_stage(m)
    legs(m)
    base = m.join("Base", PAINTS)
    ladder(m)
    cabin(m)
    top = m.join("Cabin", PAINTS)
    plane()
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    sun.data.energy, sun.data.angle = 3.0, 0.009
    sun.rotation_euler = sun_direction().to_track_quat("Z", "Y").to_euler()
    bpy.context.collection.objects.link(sun)
    for obj in (base, top):
        k.finish(obj)
    if "--look" in sys.argv:
        preview(scene)
        return
    os.makedirs(os.path.join(PROJECT, "models"), exist_ok=True)
    k.export([base, top], os.path.join(PROJECT, "models", "lander.glb"))
    np = k.np
    for obj, name in ((base, "base"), (top, "cabin")):
        if ("--base" in sys.argv or "--cabin" in sys.argv) and "--" + name not in sys.argv:
            continue
        path = os.path.join(PROJECT, "models", "lander_" + name)
        r = bake_part(obj, path)
        k.save(k.to_srgb(r["color"]), path + "_color.png")
        k.save(r["normal"], path + "_normal.png")
        # Alpha beginnt bei 0,1: Bei 0 würde die Bildkompression die anderen Kanäle verwerfen.
        k.save(np.stack((r["ao"][..., 0], r["rough"][..., 0], r["metal"][..., 0], 0.1 + 0.9 * r["sun"][..., 0]), axis=2),
               path + "_orm.png")


def plane():
    bpy.ops.mesh.primitive_plane_add(size=60)
    ground = bpy.context.object
    material = bpy.data.materials.new("ground")
    material.use_nodes = True
    next(n for n in material.node_tree.nodes if n.type == "BSDF_PRINCIPLED").inputs["Base Color"].default_value = (0.35, 0.13, 0.05, 1)
    ground.data.materials.append(material)
    return ground


def preview(scene):
    world = bpy.data.worlds.new("sky")
    scene.world = world
    world.use_nodes = True
    background = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
    background.inputs[0].default_value = (0.60, 0.40, 0.26, 1)
    background.inputs[1].default_value = 0.8
    camera = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    bpy.context.collection.objects.link(camera)
    scene.camera = camera
    scene.render.resolution_x, scene.render.resolution_y = 800, 800
    scene.cycles.samples, scene.cycles.use_denoising = 16, True
    shots = [((-6.5, 9.5, 2.2), (0, 0, 3.4), 40), ((8, 6, 2.0), (0, 0, 3.0), 40), ((-1.6, 5.0, 3.9), (0, 1.2, 3.8), 38), ((-5, -8.5, 3.0), (0, 0, 3.2), 40)]
    for i, (spot, target, lens) in enumerate(shots):
        camera.location = spot
        camera.rotation_euler = (Vector(target) - Vector(spot)).to_track_quat("-Z", "Y").to_euler()
        camera.data.lens = lens
        scene.render.filepath = os.path.join(PREVIEW, f"lander_{i}.png")
        bpy.ops.render.render(write_still=True)


main()
