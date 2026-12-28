"""Baut den Innenraum der Kapsel und backt sein komplettes Licht in eine Textur, dazu Loch und Reparaturkasten.

Aufruf: python interior.py <Projektordner> [Testbild-Ordner] [--look | --quick] [--leak]
--leak rechnet nur Loch und Kasten neu (leak.py), das Licht im Raum bleibt, wie es ist.
Maße passen zu scripts/capsule_interior.gd: Radius 2 m, Boden bei 0, Fenster bei +-35 Grad.
Die Bildschirme setzt das Spiel selbst ein, weil sie sich bewegen.
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit as k  # noqa: E402
import leak  # noqa: E402
from kit import Paint, bmesh, bpy, place, turn_z  # noqa: E402
import numpy as np  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402

PROJECT = os.path.abspath(sys.argv[1])
PREVIEW = sys.argv[2] if len(sys.argv) > 2 and not sys.argv[2].startswith("--") else None

RADIUS, WALL, CEILING, DOME_TOP = 2.0, 2.3, 2.95, 0.75
WINDOW, HALF, LOW, HIGH = math.radians(35), math.radians(15), 1.2, 2.05
SUN_ELEVATION, SUN_AZIMUTH, SITE = math.radians(15), math.radians(46), (9.5, -15.0)
ALARM_RANGE = 2.0  # wie in shaders/interior.gdshaderinc
RANGE = 2.5  # hellster Wert in der Textur, das Spiel rechnet ihn zurück
QUICK = "--quick" in sys.argv  # kleine Texturen zum Prüfen des Ablaufs
SMALL, LARGE = (256, 512) if QUICK else (2048, 4096)
deg = math.radians


def materials():
    return {
        "panel": Paint("panel", (0.72, 0.71, 0.68), 0.55, dust=0, grime=0.5, grain=0.0006, variation=0.05),
        "padding": Paint("padding", (0.66, 0.65, 0.61), 0.85, dust=0, grime=0.6, weave=0.0009, variation=0.08),
        "gap": Paint("gap", (0.03, 0.03, 0.033), 0.9, dust=0),
        "grey": Paint("grey", (0.22, 0.225, 0.235), 0.45, 0.5, dust=0, grime=0.5, grain=0.0006),
        "steel": Paint("steel", (0.50, 0.50, 0.50), 0.22, 1.0, dust=0, grime=0.35),
        "dark": Paint("dark", (0.035, 0.036, 0.040), 0.5, 0.2, dust=0, grain=0.0005),
        "rubber": Paint("rubber", (0.075, 0.077, 0.082), 0.8, dust=0, studs=0.004, grime=0.4, variation=0.2),
        "seat": Paint("seat", (0.085, 0.10, 0.125), 0.8, dust=0, weave=0.0011, grime=0.5, variation=0.15),
        "orange": Paint("orange", (0.70, 0.17, 0.02), 0.5, dust=0, grime=0.4),
        "red": Paint("red", (0.55, 0.025, 0.02), 0.3, 0.2, dust=0, grime=0.4),
        "green": Paint("green", (0.03, 0.30, 0.10), 0.4, dust=0, grime=0.3),
        "blue": Paint("blue", (0.04, 0.12, 0.32), 0.5, dust=0, grime=0.3),
        "tank": Paint("tank", (0.30, 0.42, 0.50), 0.35, 0.5, dust=0, grime=0.5, variation=0.1),
        "bag": Paint("bag", (0.62, 0.60, 0.54), 0.9, dust=0, weave=0.0016, grime=0.7, variation=0.12),
        "print": Paint("print", (0.04, 0.04, 0.05), 0.7, dust=0),
        "white": Paint("white", (0.85, 0.85, 0.83), 0.6, dust=0),
        "leaf": Paint("leaf", (0.07, 0.26, 0.035), 0.45, dust=0, variation=0.4),
        "soil": Paint("soil", (0.06, 0.035, 0.02), 0.95, dust=0),
        "lamp": Paint("lamp", (1.0, 0.90, 0.76), 0.5, dust=0, emission=15.0),
        "led_green": Paint("led_green", (0.12, 0.95, 0.30), 0.4, dust=0, emission=2.2),
        "led_amber": Paint("led_amber", (1.0, 0.45, 0.06), 0.4, dust=0, emission=2.2),
        "led_blue": Paint("led_blue", (0.10, 0.45, 1.0), 0.4, dust=0, emission=2.0),
        "porthole": Paint("porthole", (0.80, 0.50, 0.30), 0.2, dust=0, emission=0.8),
        "yellow": Paint("yellow", (0.95, 0.58, 0.015), 0.45, dust=0, grime=0.4, grain=0.0005, variation=0.05),
        "bare": Paint("bare", (0.62, 0.61, 0.60), 0.3, 1.0, dust=0, grain=0.0004),
        "foam": Paint("foam", (0.50, 0.36, 0.19), 0.95, dust=0, variation=0.35),
        "foil": Paint("foil", (0.66, 0.44, 0.19), 0.25, 1.0, dust=0),
        "beacon": Paint("beacon", (0.60, 0.02, 0.012), 0.25, dust=0),
        "soot": Paint("soot", (0.035, 0.03, 0.027), 0.9, dust=0, variation=0.3),
        "crack": Paint("crack", (0.25, 0.23, 0.21), 0.3, dust=0),
    }


def inn(angle, radius=RADIUS, z=0.0):
    """Lage an der Wand: x nach links, +y zeigt in den Raum, Winkel ab der Luke."""
    return turn_z(-angle) @ place(0, radius, z) @ turn_z(math.pi)


def at(angle, radius, z):
    return Vector((radius * math.sin(angle), radius * math.cos(angle), z))


def shell(m):
    """Hülle mit offenen Fenstern, Fensterlaibungen und Boden."""
    bm = bmesh.new()

    def quad(points, inward):
        f = bm.faces.new([bm.verts.new(p) for p in points])
        f.normal_update()
        if f.normal.dot(inward) < 0:
            f.normal_flip()

    r = RADIUS + 0.045
    rows = [-0.06, LOW, HIGH, WALL]
    for i in range(72):
        a, b = deg(5 * i - 180), deg(5 * i - 175)
        middle = (a + b) / 2
        window = abs(abs(middle) - WINDOW) < HALF
        for n in range(3):
            if not (window and n == 1):
                quad([at(a, r, rows[n]), at(b, r, rows[n]), at(b, r, rows[n + 1]), at(a, r, rows[n + 1])], -at(middle, 1, 0))
    m.add("gap", bm)
    bm = bmesh.new()
    outer, inner = RADIUS + 0.20, RADIUS - 0.03
    for side in (-1, 1):
        for edge in (-1, 1):
            a = WINDOW * side + HALF * edge
            quad([at(a, inner, LOW), at(a, outer, LOW), at(a, outer, HIGH), at(a, inner, HIGH)],
                 Vector((-math.cos(a), math.sin(a), 0)) * edge)
        for i in range(6):
            a = WINDOW * side - HALF + deg(5 * i)
            b = a + deg(5)
            for z, up in ((LOW, 1), (HIGH, -1)):
                quad([at(a, inner, z), at(b, inner, z), at(b, outer, z), at(a, outer, z)], Vector((0, 0, up)))
    m.add("grey", bm)
    m.lathe("dark", [(2.12, -0.03), (0, -0.03)], 72)
    face_room(m)
    for i in range(6):  # Gummimatten mit Fugen
        a = math.tau * i / 6
        m.extrude("rubber", sector(0.63, 1.93, a + 0.012, a + math.tau / 6 - 0.012), 0.03, Matrix.Rotation(math.pi / 2, 4, "X") @ place(0, -0.0, 0), 0.006)
    m.cylinder("rubber", 0.61, 0.03, place(0, 0, -0.015), 48, 0.006)
    m.ring("steel", 0.62, 0.006, place(0, 0, -0.002), 64, 8)


def sector(r0, r1, a0, a1, steps=14):
    """Kreisring-Stück in der XZ-Ebene."""
    angles = [a0 + (a1 - a0) * i / steps for i in range(steps + 1)]
    return [(r1 * math.sin(a), r1 * math.cos(a)) for a in angles] + [(r0 * math.sin(a), r0 * math.cos(a)) for a in angles[::-1]]


MISSING_PLATE = (276, 1.715)  # beim Absturz abgefallen, siehe damage()


def walls(m):
    edges = [52, 84, 116, 148, 180, 212, 244, 276, 308]
    for lo, hi in zip(edges, edges[1:]):
        a, b = deg(lo) + 0.006, deg(hi) - 0.006
        for z0, z1, name in ((0.14, 1.07, "panel"), (1.155, 1.70, "padding"), (1.715, 2.24, "padding")):
            if (lo, z0) == MISSING_PLATE:
                continue
            depth = 0.045 if name == "padding" else 0.035
            m.curved_plate(name, RADIUS + 0.03, z0, z1, a, b, depth, columns=10, bevel=0.018 if name == "padding" else 0.006, inward=True)
            for corner in (a + 0.022, b - 0.022):
                for z in (z0 + 0.045, z1 - 0.045):
                    m.bolt("steel", inn(corner, RADIUS + 0.03 - depth + 0.002, z), 0.0105, 0.005)
    m.curved_plate("grey", RADIUS + 0.03, 0.0, 0.125, deg(17), deg(343), 0.05, columns=60, bevel=0.01, inward=True)
    # Orangefarbener Streifen rundum, unterbrochen von Luke und Fensterpulten
    m.curved_plate("orange", RADIUS + 0.03, 1.082, 1.142, deg(17), deg(343), 0.032, columns=64, bevel=0.004, inward=True)
    for side in (-1, 1):  # rund um die Fenster
        spans = [(WINDOW + HALF, deg(52), LOW - 0.05, 2.24), (deg(17.2), WINDOW - HALF, LOW - 0.05, 2.24),
                 (WINDOW - HALF, WINDOW + HALF, HIGH, 2.24), (deg(17.2), deg(52), 0.14, 1.07)]
        for a, b, z0, z1 in spans:
            lo, hi = sorted((a * side, b * side))
            m.curved_plate("panel", RADIUS + 0.03, z0, z1, lo + 0.002, hi - 0.002, 0.035, columns=8, bevel=0.004, inward=True)
        m.curved_plate("panel", RADIUS + 0.03, 1.155, LOW, *sorted((deg(17.2) * side, deg(52) * side)), 0.035, columns=10, bevel=0.004, inward=True)
        # Dichtung und Rahmen, folgt der Wölbung
        for name, grow, thick, r in (("dark", 0.0, 0.017, 1.985), ("grey", 0.045, 0.030, 1.985)):
            path = []
            for x, z in k.rounded(2 * HALF * RADIUS + 2 * grow, HIGH - LOW + 2 * grow, 0.03 + grow, 5):
                path.append(at(WINDOW * side + x / RADIUS, r, (LOW + HIGH) / 2 + z))
            fine = []
            for p, q in zip(path, path[1:] + path[:1]):
                steps = max(int((q - p).length / 0.08), 1)
                fine += [at(math.atan2(p.x + (q.x - p.x) * t / steps, p.y + (q.y - p.y) * t / steps), r, p.z + (q.z - p.z) * t / steps) for t in range(steps)]
            m.tube(name, fine + fine[:1], thick, 10, 1)
        for i in range(7):
            a = WINDOW * side + HALF * (i / 3.0 - 1.0)
            for z in (LOW - 0.045, HIGH + 0.045):
                m.bolt("steel", inn(a, 1.957, z), 0.010, 0.006)
    # Handläufe
    for lo, hi, z in ((60, 80, 1.97), (100, 126, 1.97), (-80, -60, 1.97), (-126, -100, 1.97)):
        points = [at(deg(lo), 1.96, z), at(deg(lo), 1.90, z)] + [at(deg(lo + (hi - lo) * i / 5), 1.885, z) for i in range(6)] + [at(deg(hi), 1.90, z), at(deg(hi), 1.96, z)]
        m.tube("orange", points, 0.014, 10, 3)
    # Kabelstränge an der Wandkante
    for n, name in enumerate(("dark", "blue", "white", "orange", "dark")):
        wobble = random.Random(n)
        points = [at(deg(20 + 320 * i / 40), 1.93 + 0.006 * wobble.uniform(-1, 1), 2.275 - n * 0.0 - 0.022 * (n % 3) + 0.004 * wobble.uniform(-1, 1)) - Vector((0, 0, 0)) + at(deg(20 + 320 * i / 40), -0.022 * (n // 3), 0) for i in range(41)]
        m.tube(name, points, 0.0095, 7, 2)
    for i in range(20):
        m.box("steel", (0.03, 0.055, 0.09), inn(deg(28 + 304 * i / 19), 1.935, 2.255), 0.006)


def ceiling(m):
    slope = math.atan2(CEILING - WALL, RADIUS - DOME_TOP)
    m.lathe("gap", [(DOME_TOP, CEILING + 0.03), (RADIUS + 0.045, WALL)], 72)
    flip(m)
    for i in range(12):
        a = math.tau * i / 12
        for t0, t1 in ((0.03, 0.36), (0.50, 0.97)):
            if i == LOOSE_PANEL and t0 < 0.1:  # hängt herunter, siehe damage()
                continue
            r0, r1 = RADIUS + (DOME_TOP - RADIUS) * t0, RADIUS + (DOME_TOP - RADIUS) * t1
            z0, z1 = WALL + (CEILING - WALL) * t0, WALL + (CEILING - WALL) * t1
            m.curved_plate("panel", r0 + 0.03, z0, z1, a + 0.008, a + math.tau / 12 - 0.008, 0.035, r1 + 0.03, 0.008, 8, True)
    # Lampenring in einer Rinne
    lamp_r, lamp_z = RADIUS + (DOME_TOP - RADIUS) * 0.43, WALL + (CEILING - WALL) * 0.43
    m.ring("grey", lamp_r + 0.052, 0.018, place(0, 0, lamp_z - 0.035), 96, 8)
    m.ring("grey", lamp_r - 0.052, 0.018, place(0, 0, lamp_z + 0.01), 96, 8)
    m.ring("lamp", lamp_r, 0.036, place(0, 0, lamp_z - 0.008), 96, 10)
    m.ring("grey", RADIUS - 0.015, 0.045, place(0, 0, WALL + 0.005), 96, 12)
    for i in range(36):
        m.bolt("steel", inn(math.tau * (i + 0.5) / 36, RADIUS - 0.058, WALL + 0.005), 0.011, 0.006)
    # Kopplungsluke
    m.lathe("grey", [(0.80, 2.93), (0.77, 2.88), (0.66, 2.875), (0.62, 2.89), (0.60, 2.93), (0.60, 3.05)], 64)
    face_room(m)
    m.lathe("panel", [(0.62, 3.04), (0.58, 3.02), (0.50, 2.995), (0.18, 2.965), (0, 2.96)], 64)
    face_room(m)
    down = Matrix.Rotation(math.pi, 4, "X")
    m.lathe("steel", [(0, 0.0), (0.07, 0.0), (0.075, 0.02), (0.05, 0.05), (0, 0.055)], 32, place(0, 0, 2.965) @ down)
    m.ring("orange", 0.20, 0.016, place(0, 0, 2.895), 48, 10)
    for i in range(3):
        a = math.tau * i / 3
        m.strut("steel", (0, 0, 2.925), at(a, 0.20, 2.895), 0.010, 8)
    for i in range(8):
        a = math.tau * (i + 0.5) / 8
        m.box("steel", (0.09, 0.05, 0.05), turn_z(-a) @ place(0, 0.57, 2.965), 0.008)
        m.bolt("steel", turn_z(-a) @ place(0, 0.715, 2.874) @ Matrix.Rotation(-math.pi / 2, 4, "X"), 0.013, 0.006)
    m.text("print", "KOPPLUNG", 0.055, place(0, 0.40, 2.972) @ turn_z(math.pi) @ Matrix.Rotation(-math.pi / 2 - 0.09, 4, "X"))
    # Lüftungsschläuche
    for side in (-1, 1):
        points = [at(deg(165) * side, 1.86, 2.06), at(deg(160) * side, 1.80, 2.32), at(deg(140) * side, 1.52, 2.44), at(deg(105) * side, 1.50, 2.45), at(deg(75) * side, 1.52, 2.44), at(deg(62) * side, 1.74, 2.36)]
        if side < 0:  # abgerissen, das Ende baumelt
            points = points[:3] + [at(deg(-112), 1.50, 2.43), at(deg(-97), 1.44, 2.33), at(deg(-91), 1.42, 2.10), at(deg(-90), 1.45, 1.90)]
        m.tube("dark", points, 0.052, 14, 9)
        for i in range(8 if side > 0 else 3):
            a = deg(140 - 70 * i / 7) * side
            m.tube("steel", [at(a, 1.51, 2.445) + Vector((0, 0, 0.056 * math.cos(math.tau * n / 12))) + at(a, 0.056 * math.sin(math.tau * n / 12), 0) for n in range(13)], 0.006, 6, 1)


def face_room(m):
    """Flächen des letzten Teils zur Raummitte drehen, von hinten sind sie im Spiel unsichtbar."""
    for f in m.parts[-1][1].faces:
        f.normal_update()
        if f.normal.dot(Vector((0, 0, 1.2)) - f.calc_center_median()) < 0:
            f.normal_flip()


def flip(m):
    """Dreht die Flächen des letzten Teils um, damit es von innen beleuchtet wird."""
    bmesh.ops.reverse_faces(m.parts[-1][1], faces=m.parts[-1][1].faces)


def hatch(m):
    spot = inn(0, 1.99, 0)
    m.box("panel", (1.17, 0.05, 2.16), spot @ place(0, 0.0, 1.12), 0.01)
    # Blenden schließen die Fugen zwischen flacher Luke und runder Wand
    for side in (-1, 1):
        m.curved_plate("panel", RADIUS + 0.03, 0.0, 2.27, *sorted((deg(15.4) * side, deg(17.3) * side)), 0.075, columns=2, bevel=0.004, inward=True)
    m.curved_plate("panel", RADIUS + 0.03, 2.09, 2.275, deg(-17.3), deg(17.3), 0.055, columns=10, bevel=0.005, inward=True)
    m.frame("grey", 1.08, 2.08, 0.12, 0.13, 0.17, spot @ place(0, 0.015, 1.06))
    m.plate("panel", 0.85, 1.85, 0.075, 0.08, spot @ place(0, 0.02, 1.06), 0.015)
    m.frame("dark", 0.864, 1.864, 0.022, 0.10, 0.085, spot @ place(0, 0.015, 1.06))
    m.frame("panel", 0.70, 0.62, 0.05, 0.03, 0.06, spot @ place(0, 0.092, 0.48))
    m.frame("panel", 0.70, 0.96, 0.05, 0.03, 0.06, spot @ place(0, 0.092, 1.36))
    wheel = spot @ place(0, 0.205, 1.16) @ Matrix.Rotation(-math.pi / 2, 4, "X")
    m.ring("orange", 0.165, 0.017, wheel, 48, 12)
    m.lathe("steel", [(0, 0.115), (0.03, 0.11), (0.042, 0.09), (0.045, 0.04), (0.085, 0.03), (0.09, 0.0)], 32, spot @ place(0, 0.093, 1.16) @ Matrix.Rotation(-math.pi / 2, 4, "X"))
    for i in range(4):
        a = math.pi / 2 * i + 0.4
        m.strut("steel", wheel @ Vector((0, 0, -0.01)), wheel @ Vector((0.165 * math.sin(a), 0.165 * math.cos(a), 0)), 0.011, 10)
    for side in (-1, 1):  # Riegelstangen
        m.strut("steel", spot @ Vector((0.10 * side, 0.112, 1.16)), spot @ Vector((0.40 * side, 0.112, 1.16)), 0.014, 12)
        for z in (0.35, 1.16, 1.78):
            m.box("steel", (0.085, 0.05, 0.075), spot @ place(0.425 * side, 0.125, z), 0.01)
        for z in (0.2, 0.55, 0.9, 1.4, 1.65, 1.95):
            m.bolt("steel", spot @ place(0.48 * side, 0.146, z), 0.013, 0.007)
        m.tube("orange", [spot @ Vector((0.61 * side, y, z)) for y, z in ((0.03, 0.88), (0.10, 0.90), (0.10, 1.48), (0.03, 1.50))], 0.017, 12, 5)
    m.lathe("grey", [(0.135, 0.0), (0.135, 0.022), (0.12, 0.032), (0.098, 0.03), (0.09, 0.008)], 40, spot @ place(0, 0.094, 1.60) @ Matrix.Rotation(-math.pi / 2, 4, "X"))
    m.cylinder("porthole", 0.093, 0.01, spot @ place(0, 0.10, 1.60) @ Matrix.Rotation(-math.pi / 2, 4, "X"), 40, 0.002)
    for i in range(8):
        a = math.tau * i / 8
        m.bolt("steel", spot @ place(0.117 * math.sin(a), 0.125, 1.60 + 0.117 * math.cos(a)), 0.007, 0.005)
    m.plate("orange", 0.52, 0.12, 0.008, 0.015, spot @ place(0, 0.094, 0.83), 0.002)
    m.text("white", "AUSSTIEG", 0.09, spot @ place(0, 0.103, 0.828))
    m.box("dark", (0.42, 0.05, 0.07), spot @ place(0, 0.05, 2.165), 0.012)
    m.box("led_green", (0.32, 0.012, 0.026), spot @ place(0, 0.08, 2.165), 0.004)


def console(m, side):
    rng = random.Random(5 + side)
    base = inn(WINDOW * side, 2.0, 0)
    m.box("grey", (1.04, 0.40, 0.80), base @ place(0, 0.22, 0.44), 0.015)
    for x in (-0.255, 0.255):
        m.plate("panel", 0.47, 0.60, 0.016, 0.03, base @ place(x, 0.418, 0.46), 0.005)
        m.tube("steel", [base @ Vector((x + dx, y, 0.70)) for dx, y in ((-0.07, 0.43), (-0.065, 0.462), (0.065, 0.462), (0.07, 0.43))], 0.008, 8, 4)
        for dx in (-0.205, 0.205):
            for z in (0.20, 0.72):
                m.bolt("steel", base @ place(x + dx, 0.433, z), 0.009, 0.005)
    for i in range(6):
        m.box("dark", (0.30, 0.006, 0.010), base @ place(0.255 * side, 0.435, 0.26 + 0.028 * i), 0.001, 1)
    # Pultplatte, gleiche Lage wie die Bildschirme in scripts/capsule_interior.gd
    desk = turn_z(-WINDOW * side) @ place(0, 1.70, 0.93) @ Matrix.Rotation(0.45, 4, "X")
    m.box("dark", (1.06, 0.50, 0.05), desk, 0.014)
    m.box("orange", (1.07, 0.028, 0.035), desk @ place(0, -0.255, -0.004), 0.008)
    flat = Matrix.Rotation(math.pi / 2, 4, "X")  # Rahmen, die nach oben zeigen
    for n in range(2):
        x = -0.24 + 0.48 * n
        m.frame("grey", 0.462, 0.282, 0.024, 0.014, 0.018, desk @ place(x, 0.06, 0.024) @ flat)
        for b in range(8):
            kind = rng.choice(("led_green", "led_amber", "white", "white", "grey", "grey", "led_blue", "grey"))
            m.box(kind, (0.036, 0.028, 0.014), desk @ place(x - 0.185 + 0.053 * b, -0.125, 0.030), 0.004)
            m.box("grey", (0.036, 0.022, 0.010), desk @ place(x - 0.185 + 0.053 * b, -0.163, 0.028), 0.003)
        for b in range(5):
            m.cylinder("grey", 0.017, 0.022, desk @ place(x - 0.17 + 0.085 * b, -0.207, 0.035), 16, 0.004)
            m.box("white", (0.003, 0.014, 0.002), desk @ place(x - 0.17 + 0.085 * b, -0.202, 0.047), 0)
    # Steuerknüppel
    m.cylinder("grey", 0.040, 0.03, desk @ place(0, 0.06, 0.035), 24, 0.008)
    # Schalterleiste über dem Fenster
    over = inn(WINDOW * side, 1.965, 2.155) @ Matrix.Rotation(0.25, 4, "X")
    m.box("dark", (0.74, 0.05, 0.125), over, 0.012)
    for i in range(12):
        x = -0.32 + i * 0.058
        m.bolt("steel", over @ place(x, 0.025, -0.012), 0.009, 0.006)
        up = 1 if rng.random() > 0.4 else -1
        m.strut("steel", over @ Vector((x, 0.028, -0.012)), over @ Vector((x, 0.052, -0.012 + 0.014 * up)), 0.0036, 8)
        m.box(rng.choice(("led_green", "led_green", "led_amber", "grey")), (0.018, 0.006, 0.010), over @ place(x, 0.026, 0.034), 0.002)


def seat(m, side):
    spot = inn(deg(94) * side, 2.0, 0)
    m.box("grey", (1.18, 0.42, 0.32), spot @ place(0, 0.22, 0.19), 0.015)
    for x in (-0.29, 0.29):
        m.plate("panel", 0.53, 0.24, 0.014, 0.025, spot @ place(x, 0.428, 0.19), 0.005)
        m.box("dark", (0.16, 0.012, 0.03), spot @ place(x, 0.446, 0.255), 0.004)
        m.box("seat", (0.555, 0.46, 0.115), spot @ place(x, 0.265, 0.415), 0.042, 4)
        m.box("seat", (0.545, 0.115, 0.52), spot @ place(x, 0.085, 0.75) @ Matrix.Rotation(0.10, 4, "X"), 0.042, 4)
        m.box("seat", (0.36, 0.09, 0.19), spot @ place(x, 0.055, 1.17), 0.036, 4)
        for dx in (-0.13, 0.13):  # Gurte
            m.box("orange", (0.045, 0.006, 0.50), spot @ place(x + dx, 0.146, 0.75) @ Matrix.Rotation(0.10, 4, "X"), 0.002, 1)
            m.box("orange", (0.045, 0.30, 0.006), spot @ place(x + dx, 0.30, 0.476) @ turn_z(-0.25 * dx / 0.13), 0.002, 1)
        m.box("steel", (0.09, 0.075, 0.018), spot @ place(x, 0.40, 0.484), 0.006)
        m.cylinder("red", 0.017, 0.014, spot @ place(x, 0.40, 0.497), 16, 0.003)
    for x in (-0.61, 0.0, 0.61):
        m.tube("steel", [spot @ Vector((x, y, z)) for y, z in ((0.10, 0.30), (0.10, 0.62), (0.16, 0.66), (0.42, 0.66), (0.46, 0.62), (0.46, 0.36))], 0.013, 10, 5)
        m.box("dark", (0.045, 0.26, 0.022), spot @ place(x, 0.29, 0.673), 0.008)
    # Ablage, links beim Absturz halb aus der Wand gerissen
    if side < 0:
        spot = spot @ place(0.50, 0.17, 1.44) @ Matrix.Rotation(0.24, 4, "Y") @ place(-0.50, -0.17, -1.44)
    m.box("grey", (1.05, 0.27, 0.025), spot @ place(0, 0.17, 1.44), 0.008)
    m.tube("steel", [spot @ Vector(p) for p in ((-0.52, 0.06, 1.51), (-0.52, 0.30, 1.51), (0.52, 0.30, 1.51), (0.52, 0.06, 1.51))], 0.007, 8, 3)
    if side > 0:
        plant(m, spot @ place(0.25, 0.18, 1.453))
        m.lathe("white", [(0, 0), (0.036, 0), (0.04, 0.006), (0.04, 0.095), (0.036, 0.095), (0.035, 0.012), (0, 0.01)], 28, spot @ place(-0.08, 0.20, 1.453))
        m.tube("white", [spot @ place(-0.08, 0.20, 1.453) @ Vector(p) for p in ((-0.038, 0, 0.078), (-0.066, 0, 0.07), (-0.066, 0, 0.034), (-0.038, 0, 0.024))], 0.005, 8, 4)
        for i, (name, w) in enumerate((("blue", 0.035), ("orange", 0.028), ("white", 0.045), ("green", 0.03), ("dark", 0.04))):
            m.box(name, (w, 0.15, 0.20 - 0.012 * i), spot @ place(-0.46 + 0.045 * i, 0.16, 1.556 - 0.006 * i), 0.003, 1)
    else:
        for i, x in ((1, 0.02), (2, 0.36)):  # die dritte Tasche liegt am Boden
            cargo_bag(m, spot @ place(x, 0.17, 1.453), (0.31, 0.21, 0.21 - 0.02 * i))


def cargo_bag(m, spot, size):
    w, d, h = size
    m.box("bag", size, spot @ place(0, 0, h / 2), 0.03, 4)
    for x in (-w * 0.28, w * 0.28):
        m.box("blue", (0.028, d + 0.008, h + 0.008), spot @ place(x, 0, h / 2), 0.004, 1)
    m.plate("white", 0.09, 0.055, 0.004, 0.004, spot @ place(0, d / 2, h * 0.62), 0.001)
    m.tube("dark", [spot @ Vector(p) for p in ((-0.05, d / 2, h * 0.36), (-0.045, d / 2 + 0.02, h * 0.33), (0.045, d / 2 + 0.02, h * 0.33), (0.05, d / 2, h * 0.36))], 0.006, 7, 3)


def plant(m, spot):
    m.lathe("white", [(0, 0), (0.052, 0), (0.056, 0.005), (0.074, 0.11), (0.078, 0.115), (0.072, 0.115), (0.066, 0.10), (0, 0.10)], 32, spot)
    m.cylinder("soil", 0.067, 0.012, spot @ place(0, 0, 0.099), 24, 0.003)
    rng = random.Random(4)
    for i in range(15):
        a, lean = i * 2.4 + rng.uniform(-0.2, 0.2), rng.uniform(0.02, 0.10)
        height = 0.13 + 0.17 * (1 - lean / 0.12) + rng.uniform(-0.02, 0.03)
        tip = spot @ Vector((lean * math.sin(a), lean * math.cos(a), height))
        m.tube("leaf", [spot @ Vector((0.012 * math.sin(a), 0.012 * math.cos(a), 0.10)), spot @ Vector((lean * 0.5 * math.sin(a), lean * 0.5 * math.cos(a), height * 0.75)), tip], 0.0022, 6, 3)
        bm = bmesh.new()
        length, width = rng.uniform(0.06, 0.085), rng.uniform(0.034, 0.046)
        rows = []
        for n in range(7):
            t = n / 6
            half = width / 2 * math.sin(math.pi * min(t * 0.93 + 0.05, 1.0)) ** 0.8
            y, z = length * t, 0.018 * math.sin(t * 2.6) - 0.028 * t * t
            rows.append([bm.verts.new((x, y, z + abs(x) * 0.35)) for x in (-half, 0, half)])
        for p, q in zip(rows, rows[1:]):
            for c in range(2):
                bm.faces.new((p[c], p[c + 1], q[c + 1], q[c]))
        turn = Matrix.Translation(tip) @ turn_z(-a) @ Matrix.Rotation(rng.uniform(-0.3, 0.45), 4, "X")
        back = bm.copy()
        bmesh.ops.reverse_faces(back, faces=back.faces)
        m.add("leaf", bm, turn)
        m.add("leaf", back, turn @ place(0, 0, -0.0006))


FLOOR = 0.031  # Oberseite der Gummimatten
LOOSE_PANEL = 9  # Deckenplatte über dem Loch


def damage(m):
    """Was der Absturz angerichtet hat: Deckenplatte, Kabel, Scheibe, Kram am Boden. Dazu die beiden Warnlampen."""
    rng = random.Random(11)
    # Deckenplatte hängt an ihrer äußeren Kante
    a = math.tau * (LOOSE_PANEL + 0.5) / 12
    t0, t1 = 0.03, 0.36
    r0, r1 = RADIUS + (DOME_TOP - RADIUS) * t0, RADIUS + (DOME_TOP - RADIUS) * t1
    z0, z1 = WALL + (CEILING - WALL) * t0, WALL + (CEILING - WALL) * t1
    m.at = turn_z(-a) @ place(0.0, r0, z0) @ Matrix.Rotation(0.10, 4, "Y") @ Matrix.Rotation(1.62, 4, "X") @ place(0.0, -r0, -z0) @ turn_z(a)
    m.curved_plate("panel", r0 + 0.03, z0, z1, a - math.tau / 24 + 0.012, a + math.tau / 24 - 0.012, 0.035, r1 + 0.03, 0.008, 8, True)
    back = m.parts[-1][1].copy()
    bmesh.ops.reverse_faces(back, faces=back.faces)
    m.at = Matrix.Identity(4)
    m.add("grey", back)
    # Kabel aus der Lücke, Enden offen. Hier sprühen im Spiel die Funken (SPARKS in capsule_interior.gd)
    for name, da, end, low, bow in (("dark", -9, -7, 1.66, 0.10), ("orange", -5, -4.0, 1.86, 0.05), ("dark", 2, 0, 1.80, -0.06),
                                    ("blue", 6, 7, 1.98, 0.05), ("white", 10, 8, 1.74, -0.05), ("dark", 12, 14, 2.05, 0.02)):
        begin, stop = a + deg(da), a + deg(end)
        path = [at(begin, 1.74, 2.50), at(begin, 1.70, 2.36), at((begin + stop) / 2 + bow * 0.4, 1.66, (2.3 + low) / 2), at(stop, 1.68 + bow * 0.3, low)]
        m.tube(name, path, 0.0085, 8, 6)
        for n in range(3):  # blanke Litzen
            m.tube("bare", [path[-1], path[-1] + Vector((rng.uniform(-0.012, 0.012), rng.uniform(-0.012, 0.012), -0.03))], 0.0016, 5, 1)
    m.tube("steel", [at(a - deg(13), 1.80, 2.42), at(a, 1.72, 2.37), at(a + deg(13), 1.80, 2.42)], 0.012, 8, 5)
    # Wo die Wandplatte fehlt: zerrissene Dämmfolie, Rippen, Leitungen. Die Platte lehnt unten an der Wand.
    for n in range(4):
        m.foil("foil", 0.285, 0.55, inn(deg(280 + 8 * n), RADIUS + 0.036, 1.98) @ Matrix.Rotation(rng.uniform(-0.03, 0.03), 4, "Y"), 14, 24,
               depth=0.022, seed=40 + n, puff=0.010)
    for angle in (284, 292, 300):
        m.box("grey", (0.030, 0.030, 0.52), inn(deg(angle), RADIUS + 0.016, 1.977), 0.004)
        for z in (1.78, 1.98, 2.18):
            m.bolt("steel", inn(deg(angle), RADIUS + 0.001, z), 0.007, 0.004)
    m.tube("dark", [at(deg(276.5 + 5.2 * n), RADIUS - 0.012, 2.10 + 0.02 * math.sin(n * 1.7)) for n in range(7)], 0.012, 8, 5)
    m.tube("orange", [at(deg(276.5 + 5.2 * n), RADIUS - 0.010, 1.86 + 0.02 * math.cos(n * 2.1)) for n in range(7)], 0.008, 8, 5)
    # Sprünge in der linken Scheibe
    middle = (-WINDOW - 0.05, 1.86)
    for i in range(13):
        way = math.tau * i / 13 + rng.uniform(-0.15, 0.15)
        reach, points = rng.uniform(0.20, 0.62), []
        for n in range(8):
            t = n / 7
            u = middle[0] + math.cos(way) * reach * t / 2.1 + rng.uniform(-0.006, 0.006) * (n > 0)
            v = middle[1] + math.sin(way) * reach * t + rng.uniform(-0.010, 0.010) * (n > 0)
            u, v = min(max(u, -WINDOW - HALF), -WINDOW + HALF), min(max(v, LOW), HIGH)
            points.append(at(u, 2.10, v))
        m.tube("crack", points, 0.0019, 4, 1)
    for ring, turns in ((0.055, 11), (0.13, 13)):
        points = [at(middle[0] + ring * rng.uniform(0.8, 1.2) * math.cos(math.tau * n / turns) / 2.1,
                     2.10, middle[1] + ring * rng.uniform(0.8, 1.2) * math.sin(math.tau * n / turns)) for n in range(turns)]
        m.tube("crack", points + points[:1], 0.0016, 4, 1)
    # Tasche und Kram am Boden, in der Mitte nur Flaches
    cargo_bag(m, inn(deg(-133), 1.50, FLOOR) @ turn_z(0.7), (0.31, 0.21, 0.21))
    for name, angle, radius, turn, size in (("blue", 62, 1.22, 0.4, (0.15, 0.20, 0.03)), ("orange", 75, 1.02, 1.9, (0.14, 0.19, 0.024)),
                                            ("green", -150, 1.20, 0.9, (0.14, 0.20, 0.028))):
        spot = inn(deg(angle), radius, FLOOR) @ turn_z(turn)
        m.box(name, size, spot @ place(0, 0, size[2] / 2), 0.004, 1)
        m.box("white", (size[0] - 0.01, size[1] - 0.006, size[2] - 0.008), spot @ place(0.007, 0, size[2] / 2), 0.001, 1)
    for i in range(9):
        spot = inn(deg(rng.uniform(-170, 170)), rng.uniform(0.35, 1.30), FLOOR + 0.001 + i * 0.0006) @ turn_z(rng.uniform(0, 6))
        m.box("white", (0.148, 0.21, 0.0008), spot, 0, 1)
        for n in range(6):
            m.box("print", (0.10 - 0.02 * (n % 3), 0.006, 0.0003), spot @ place(-0.008 * (n % 3), 0.075 - n * 0.022, 0.0006), 0, 1)
    for i in range(16):  # Splitter von Wand und Verkleidung unter dem Loch
        spot = inn(deg(-62 + rng.uniform(-22, 16)), rng.uniform(1.05, 1.85), FLOOR + 0.006) @ turn_z(rng.uniform(0, 6)) @ Matrix.Rotation(rng.uniform(-0.3, 0.3), 4, "X")
        size = rng.uniform(0.02, 0.07)
        m.extrude(rng.choice(("panel", "bare", "grey", "foam")), [(0, 0), (size, size * 0.3), (size * 0.4, size * 1.2)], 0.004,
                  spot @ Matrix.Rotation(-math.pi / 2, 4, "X"), 0)
    # Warnlampen über Luke und Schränken (BEACONS in shaders/interior.gdshaderinc)
    for angle in (0.0, math.pi):
        spot = inn(angle, 1.86, 2.41) @ Matrix.Scale(1.5, 4)
        m.cylinder("grey", 0.060, 0.035, spot @ place(0, 0, 0.055), 28, 0.006)
        m.lathe("beacon", [(0, -0.060), (0.022, -0.056), (0.040, -0.040), (0.046, -0.015), (0.047, 0.040)], 28, spot)
        for i in range(4):
            b = math.tau * i / 4
            m.tube("steel", [spot @ Vector((0.052 * math.sin(b), 0.052 * math.cos(b), 0.04)), spot @ Vector((0.054 * math.sin(b), 0.054 * math.cos(b), -0.03)),
                             spot @ Vector((0.0, 0.0, -0.070))], 0.0035, 6, 5)


def back_wall(m):
    labels = {(-1, 0): "WERKZEUG", (-1, 1): "NAHRUNG", (1, 0): "PROBEN", (1, 1): "MEDIZIN"}
    for side in (-1, 1):
        spot = inn(math.pi - 0.165 * side, 2.0, 0)
        m.box("grey", (0.645, 0.36, 2.06), spot @ place(0, 0.19, 1.05), 0.014)
        for part in range(2):
            z = 0.55 + 0.985 * part
            m.plate("panel", 0.585, 0.935, 0.022, 0.03, spot @ place(0, 0.368, z), 0.007)
            m.frame("panel", 0.47, 0.60, 0.028, 0.010, 0.03, spot @ place(0, 0.389, z - 0.08))
            m.box("dark", (0.15, 0.012, 0.052), spot @ place(0, 0.392, z + 0.31), 0.006)
            m.box("steel", (0.115, 0.022, 0.018), spot @ place(0, 0.402, z + 0.317), 0.005)
            m.plate("white", 0.25, 0.062, 0.003, 0.006, spot @ place(0, 0.390, z + 0.405), 0.001)
            m.text("print", labels[side, part], 0.040, spot @ place(0, 0.3945, z + 0.403))
            for dz in (-0.33, 0.33):
                m.cylinder("steel", 0.012, 0.075, spot @ place(-0.29 * side, 0.392, z + dz), 12, 0.003)
        # Sauerstoffflaschen
        tank = inn(math.pi - deg(33) * side, 1.80, 0)
        body = [(0, 0.10), (0.05, 0.10), (0.105, 0.125), (0.132, 0.17), (0.135, 0.22), (0.135, 1.08), (0.128, 1.14), (0.10, 1.19), (0.055, 1.215), (0.035, 1.225), (0.033, 1.26), (0, 1.26)]
        m.lathe("tank", body, 40, tank)
        m.lathe("white", [(0.1365, 0.72), (0.1365, 0.86)], 40, tank)
        m.text("print", "O2", 0.10, tank @ place(0, 0.0, 0.79), radius=0.1375, depth=0.001)
        m.cylinder("grey", 0.15, 0.10, tank @ place(0, 0, 0.09), 32, 0.02)
        for z in (0.42, 1.02):
            m.lathe("steel", [(0.136, z - 0.018), (0.143, z - 0.016), (0.143, z + 0.016), (0.136, z + 0.018)], 40, tank)
            m.box("steel", (0.05, 0.12, 0.034), tank @ place(0, -0.17, z), 0.005)
        m.cylinder("steel", 0.026, 0.07, tank @ place(0, 0, 1.285), 16)
        m.cylinder("steel", 0.013, 0.10, tank @ place(0.05, 0, 1.285) @ Matrix.Rotation(math.pi / 2, 4, "Y"), 12)
        m.cylinder("green", 0.036, 0.018, tank @ place(0, 0, 1.335), 20, 0.005)
        gauge = tank @ place(0, 0.045, 1.285) @ Matrix.Rotation(-math.pi / 2, 4, "X")
        m.cylinder("steel", 0.034, 0.028, gauge, 28, 0.004)
        m.cylinder("white", 0.028, 0.003, gauge @ place(0, 0, 0.015), 28, 0)
        m.box("red", (0.003, 0.021, 0.001), gauge @ place(0.006, 0.006, 0.0175) @ turn_z(-0.8), 0)
        m.tube("dark", [tank @ Vector(p) for p in ((0.10, 0, 1.285), (0.17, -0.02, 1.30), (0.20, -0.10, 1.42), (0.15, -0.16, 1.60), (0.06, -0.17, 1.80), (0.02, -0.17, 2.05), (0.0, -0.15, 2.26))], 0.013, 10, 6)
    # Feuerlöscher und Verbandskasten
    fire = inn(deg(128), 1.885, 0.0)
    m.lathe("red", [(0, 1.22), (0.05, 1.22), (0.062, 1.235), (0.062, 1.50), (0.052, 1.535), (0.022, 1.555), (0.02, 1.58), (0, 1.58)], 32, fire)
    m.box("dark", (0.03, 0.10, 0.018), fire @ place(0, 0.03, 1.60), 0.005)
    m.box("dark", (0.026, 0.085, 0.014), fire @ place(0, 0.03, 1.575) @ Matrix.Rotation(-0.25, 4, "X"), 0.004)
    m.tube("dark", [fire @ Vector(p) for p in ((0.02, 0, 1.585), (0.07, 0.01, 1.57), (0.085, 0.01, 1.48), (0.078, 0.01, 1.34))], 0.009, 8, 5)
    m.box("steel", (0.14, 0.02, 0.03), fire @ place(0, -0.05, 1.42), 0.004)
    m.box("white", (0.075, 0.002, 0.09), fire @ place(0, 0.0615, 1.39), 0)
    kit = inn(deg(-128), 1.935, 1.42)
    m.box("green", (0.32, 0.12, 0.24), kit, 0.022, 3)
    m.box("white", (0.12, 0.004, 0.036), kit @ place(0, 0.061, 0), 0.001, 1)
    m.box("white", (0.036, 0.0045, 0.12), kit @ place(0, 0.061, 0), 0.001, 1)
    for x in (-0.1, 0.1):
        m.box("steel", (0.03, 0.014, 0.05), kit @ place(x, 0.058, 0.095), 0.004)


def sun_direction():
    game = Vector((math.cos(SUN_ELEVATION) * math.sin(SUN_AZIMUTH), math.sin(SUN_ELEVATION), math.cos(SUN_ELEVATION) * math.cos(SUN_AZIMUTH)))
    local = Matrix.Rotation(-math.atan2(*SITE), 4, "Y") @ game
    return Vector((local.x, -local.z, local.y))


def light(scene):
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    sun.data.energy, sun.data.angle, sun.data.color = 9.0, 0.012, (1.0, 0.84, 0.64)
    sun.rotation_euler = sun_direction().to_track_quat("Z", "Y").to_euler()
    bpy.context.collection.objects.link(sun)
    world = bpy.data.worlds.new("sky")
    scene.world = world
    world.use_nodes = True
    background = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
    background.inputs[0].default_value = (0.75, 0.46, 0.27, 1)
    background.inputs[1].default_value = 1.6
    # Hülle außen, damit nur durch die Fenster Licht kommt
    bpy.ops.mesh.primitive_plane_add(size=30, location=(0, 0, -3.2))
    ground = bpy.context.object
    material = bpy.data.materials.new("ground")
    material.use_nodes = True
    next(n for n in material.node_tree.nodes if n.type == "BSDF_PRINCIPLED").inputs["Base Color"].default_value = (0.4, 0.15, 0.06, 1)
    ground.data.materials.append(material)


def denoise(array, albedo, normal):
    """Entrauscht ein Bild mit dem Entrauscher von Blender (über den Compositor).
    Farbe und Ausrichtung der Flächen zeigen ihm, wo Kanten sind."""
    size = array.shape[0]
    scene = bpy.data.scenes.new("denoise")
    scene.camera = bpy.data.objects.new("c", bpy.data.cameras.new("c"))
    scene.collection.objects.link(scene.camera)
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 1
    scene.render.resolution_x = scene.render.resolution_y = size
    scene.view_settings.view_transform = "Raw"
    tree = bpy.data.node_groups.new("denoise", "CompositorNodeTree")
    tree.interface.new_socket("Image", in_out="OUTPUT", socket_type="NodeSocketColor")
    clean = tree.nodes.new("CompositorNodeDenoise")
    for socket, values in (("Image", array), ("Albedo", albedo), ("Normal", normal)):
        source = bpy.data.images.new(socket, size, size, alpha=False, float_buffer=True, is_data=True)
        rgba = np.ones((size, size, 4), dtype=np.float32)
        rgba[..., :3] = values
        source.pixels.foreach_set(rgba.ravel())
        source.update()
        image = tree.nodes.new("CompositorNodeImage")
        image.image = source
        tree.links.new(image.outputs["Image"], clean.inputs[socket])
    output = tree.nodes.new("NodeGroupOutput")
    tree.links.new(clean.outputs["Image"], output.inputs[0])
    scene.compositing_node_group = tree
    scene.render.use_compositing = True
    scene.render.compositor_device = "CPU"
    scene.render.compositor_denoise_device = "CPU"
    scene.render.image_settings.file_format = "OPEN_EXR"
    scene.render.filepath = os.path.join(bpy.app.tempdir or "/tmp", "clean.exr")
    bpy.ops.render.render(write_still=True, scene=scene.name)
    result = bpy.data.images.load(scene.render.filepath)
    result.colorspace_settings.name = "Non-Color"
    data = np.empty(size * size * 4, dtype=np.float32)
    result.pixels.foreach_get(data)
    return data.reshape(size, size, 4)[..., :3]


def build():
    m = k.Kit()
    shell(m)
    walls(m)
    ceiling(m)
    hatch(m)
    for side in (-1, 1):
        console(m, side)
        seat(m, side)
    back_wall(m)
    damage(m)
    return m


def bake_light(obj, paints, path, small, large):
    """Backt Farbe mal Licht (samt Leuchten), Alpha = wie blank die Fläche ist."""
    for paint in paints.values():
        paint.show("color")
    color = k.bake(obj, "EMIT", large, 2)
    for paint in paints.values():
        paint.show("rough")
    rough = k.bake(obj, "EMIT", small, 1)[..., :1]
    for paint in paints.values():
        paint.show("metal")
    metal = k.bake(obj, "EMIT", small, 1)[..., :1]
    for paint in paints.values():
        paint.show(None)
    lit = k.bake(obj, "DIFFUSE", small, 80, pass_filter={"DIRECT", "INDIRECT"})
    facing = k.bake(obj, "NORMAL", small, 1, normal_space="OBJECT") * 2.0 - 1.0
    factor = large // small
    lit = k.enlarge(denoise(lit, color[::factor, ::factor], facing), factor)
    colors = {name: paint.color for name, paint in paints.items()}
    for name, paint in paints.items():
        paint.color = paint.color if name in ("lamp", "led_green", "led_amber", "led_blue", "porthole") else 0.0
        paint.show("color")
    glow = k.bake(obj, "EMIT", large, 1)
    for name, paint in paints.items():
        paint.color = colors[name]
        paint.show(None)
    total = color * lit + glow * 1.6
    print("Helligkeit: Mittel", (color * lit).mean().round(3), "99 %", np.percentile(color * lit, 99).round(2))
    shine = np.clip((1.0 - rough) * (0.25 + 0.75 * metal), 0, 1)
    alpha = 0.1 + 0.9 * k.enlarge(shine, factor)
    k.save(np.concatenate((k.to_srgb(total / RANGE), alpha), axis=2), path)
    return lit[::factor, ::factor], glow_masks(obj, paints, small)


def glow_masks(obj, paints, size):
    """Wo Leuchten sitzen: erst die Deckenlampe, dann alles, was bei Alarm weiter leuchtet."""
    masks = []
    for chosen in (("lamp",), ("led_green", "led_amber", "led_blue", "porthole")):
        kept = {name: paint.color for name, paint in paints.items()}
        for name, paint in paints.items():
            paint.color = 1.0 if name in chosen else 0.0
            paint.show("color")
        masks.append(k.bake(obj, "EMIT", size, 1)[..., :1])
        for name, paint in paints.items():
            paint.color = kept[name]
            paint.show(None)
    return masks


class Alarm:
    """Licht bei Alarm. Rot = Tageslicht durch Fenster und Loch, Grün = Warnlampen, Blau = Notlicht am Boden.
    Gespeichert wird, welcher Anteil des normalen Lichts es ist (Wurzel), so genügt im Spiel eine Multiplikation."""

    def __init__(self, scene, paints):
        self.scene, self.paints, self.lamps = scene, paints, {"red": [], "low": []}
        for angle in (0.0, math.pi):
            self._lamp("red", at(angle, 1.72, 2.34), 32.0, 0.05)
        for angle in (22, 128, 180, -128, -22):
            self._lamp("low", at(deg(angle), 1.42, 0.16), 5.0, 0.04)

    def _lamp(self, kind, spot, power, size):
        lamp = bpy.data.objects.new(kind, bpy.data.lights.new(kind, "POINT"))
        lamp.data.energy, lamp.data.shadow_soft_size, lamp.location = power, size, spot
        lamp.hide_render = True
        bpy.context.collection.objects.link(lamp)
        self.lamps[kind].append(lamp)

    def _only(self, kind):
        day = kind == "day"
        self.scene.objects["sun"].hide_render = not day
        next(n for n in self.scene.world.node_tree.nodes if n.type == "BACKGROUND").inputs[1].default_value = 1.6 if day else 0.0
        for name, lamps in self.lamps.items():
            for lamp in lamps:
                lamp.hide_render = name != kind

    def bake(self, obj, lit, masks, path):
        strength = {}
        for name, paint in self.paints.items():
            strength[name] = paint.shader.inputs["Emission Strength"].default_value
            paint.shader.inputs["Emission Strength"].default_value = 0.0
        size = lit.shape[0]
        half = lit.reshape(size // 2, 2, size // 2, 2, 3).mean((1, 3))
        bright = np.maximum(half.mean(axis=2, keepdims=True), 0.03)
        shares = []
        for kind in ("day", "red", "low"):
            self._only(kind)
            part = k.bake(obj, "DIFFUSE", size // 2, 96, pass_filter={"DIRECT", "INDIRECT"})
            part = denoise(part, np.ones_like(part), k.bake(obj, "NORMAL", size // 2, 1, normal_space="OBJECT") * 2.0 - 1.0)
            print("Alarm", kind, part.mean().round(3), np.percentile(part, 99).round(2))
            shares.append(part.mean(axis=2, keepdims=True) / bright)
        self._only("day")
        for name, paint in self.paints.items():
            paint.shader.inputs["Emission Strength"].default_value = strength[name]
        share = np.sqrt(np.clip(np.concatenate(shares, axis=2) / ALARM_RANGE, 0, 1))
        lamp, small = (mask.reshape(size // 2, 2, size // 2, 2, 1).mean((1, 3)) for mask in masks)
        share *= 1 - np.clip(lamp * 2, 0, 1)
        share[..., :1] = np.maximum(share[..., :1], np.clip(small * 2, 0, 1) * math.sqrt(1 / ALARM_RANGE))
        k.save(share, path)


def shade_light(shade):
    """Wie hell es rund um den Reparaturkasten an der Wand ist, entrauscht."""
    lit = k.bake(shade, "DIFFUSE", 128, 40 if QUICK else 300, pass_filter={"DIRECT", "INDIRECT"})
    return denoise(lit, np.ones_like(lit), np.zeros_like(lit)).mean(axis=2, keepdims=True)


def bake_leak(models, wall, paints, alarm):
    """Loch und Reparaturkasten: Form, Licht und der Schatten, den der Kasten auf die Wand wirft."""
    hole = leak.Hole()
    k.save(hole.map, os.path.join(models, "hole.png"))
    leak.perforate(wall, hole)
    m = k.Kit()
    leak.rim(m, hole)
    leak.case(m)
    things = m.join("Leak", paints)
    k.finish(things, 0.004)
    shade = leak.shade()
    shade.hide_render = True
    size = 256 if QUICK else 1024
    lit, masks = bake_light(things, paints, os.path.join(models, "leak_light.png"), size, size)
    alarm.bake(things, lit, masks, os.path.join(models, "leak_alarm.png"))
    shade.hide_render = False
    light_with = shade_light(shade)
    things.hide_render = True
    ratio = np.clip(light_with / np.maximum(shade_light(shade), 0.001), 0, 1)
    to_edge = np.minimum(np.linspace(0, 1, len(ratio)), np.linspace(1, 0, len(ratio)))
    fade = np.clip(np.minimum(to_edge[:, None], to_edge[None, :]) / 0.1, 0, 1)[..., None]
    k.save(np.repeat(1 - (1 - ratio) * fade, 3, axis=2), os.path.join(models, "leak_shade.png"))
    k.export([things, shade], os.path.join(models, "leak.glb"))


def main():
    scene = k.reset()
    paints = materials()
    room = build().join("Room", paints)
    k.finish(room, 0.0012)
    light(scene)
    for paint in paints.values():  # Metall spiegelt erst im Spiel, hier zählt nur das matte Licht
        for link in list(paint.shader.inputs["Metallic"].links):
            paint.links.remove(link)
        paint.shader.inputs["Metallic"].default_value = 0.0
    if "--look" in sys.argv:
        preview(scene)
        return
    models = os.path.join(PROJECT, "models") if not QUICK else os.path.abspath(PREVIEW)
    scene.cycles.max_bounces = scene.cycles.diffuse_bounces = 5
    scene.cycles.sample_clamp_indirect = 4.0
    alarm = Alarm(scene, paints)
    if "--leak" not in sys.argv:
        lit, masks = bake_light(room, paints, os.path.join(models, "interior_light.png"), SMALL, LARGE)
        pierced = room.copy()  # bei Alarm scheint die Sonne auch durch das Loch
        pierced.data = room.data.copy()
        bpy.context.collection.objects.link(pierced)
        room.hide_render = True
        leak.perforate(pierced, leak.Hole())
        alarm.bake(pierced, lit, masks, os.path.join(models, "interior_alarm.png"))
        room.hide_render = False
        bpy.data.objects.remove(pierced)
    wall = leak.split_wall(room)
    k.export([room, wall], os.path.join(models, "interior.glb"))
    bake_leak(models, wall, paints, alarm)


def preview(scene):
    camera = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    bpy.context.collection.objects.link(camera)
    scene.camera = camera
    camera.data.sensor_fit = "VERTICAL"
    camera.data.angle = deg(70)
    scene.render.resolution_x, scene.render.resolution_y = 720, 512
    scene.cycles.samples, scene.cycles.use_denoising = 10, True
    scene.cycles.max_bounces = scene.cycles.diffuse_bounces = 3
    shots = [((0, -1.0, 1.68), (0, 1, 1.45)), ((-0.6, 0.2, 1.68), (2, -0.1, 1.05)), ((0, 0.9, 1.68), (0, -2, 1.2)), ((0.5, -0.4, 1.68), (-2, 1.0, 1.4)),
             ((0.5, 0.35, 1.68), (0.95, 1.4, 1.15)), ((0, -0.6, 1.5), (0, 0.25, 2.95))]
    for i, (spot, target) in enumerate(shots):
        camera.location = spot
        camera.rotation_euler = (Vector(target) - Vector(spot)).to_track_quat("-Z", "Y").to_euler()
        scene.render.filepath = os.path.join(PREVIEW, f"room_{i}.png")
        bpy.ops.render.render(write_still=True)


main()
