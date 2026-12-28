"""Baut das Wohnmodul von außen und innen und backt seine Texturen nach models/.

Aufruf: python habitat.py <Projektordner> [Testbild-Ordner] [Schalter]
  --outside / --inside   nur diesen Teil, so laufen beide gleichzeitig
  --look   nur Testbilder, keine Texturen (mit --night den Innenraum bei Nacht)
  --quick  kleine Texturen in den Testbild-Ordner, zum Prüfen des Ablaufs
Innen und außen haben denselben Mittelpunkt und dieselben Fensterwinkel. Der Fußboden innen liegt FLOOR über dem
Gelände. Winkel zählen ab der Tür (+Y, im Spiel -Z), nach rechts positiv.
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit as k  # noqa: E402
from kit import Paint, bmesh, bpy, place, turn_z  # noqa: E402
import numpy as np  # noqa: E402
from mathutils import Matrix, Vector, noise  # noqa: E402
from mathutils.bvhtree import BVHTree  # noqa: E402

PROJECT = os.path.abspath(sys.argv[1])
PREVIEW = sys.argv[2] if len(sys.argv) > 2 and not sys.argv[2].startswith("--") else None
QUICK = "--quick" in sys.argv

# Wie in scripts/sun.gd. Die Tür zeigt zur Kapsel.
SUN_ELEVATION, SUN_AZIMUTH, SITE, CAPSULE = math.radians(15), math.radians(46), (40.0, 5.0), (9.5, -15.0)
RANGE, NIGHT_RANGE = 2.5, 1.25  # hellster Wert in der Textur, das Spiel rechnet ihn zurück
FLOOR = 0.30
GORES = 12
deg = math.radians
WINDOW, HALF, LOW, HIGH = deg(30), deg(10.8), 1.05, 1.95  # Fenster innen, Höhe über dem Fußboden


def at(angle, radius, z=0.0):
    return Vector((radius * math.sin(angle), radius * math.cos(angle), z))


class Slim(k.Kit):
    """Wie der Bausatz der Kapsel, spart aber Dreiecke bei Kleinteilen, an denen man es nicht sieht."""

    def box(self, material, size, xform=None, bevel=0.01, segments=2):
        small = max(size) < 0.16 or bevel < 0.0135
        if small:
            segments = 1
        super().box(material, size, xform, 0 if max(size) < 0.035 or bevel < 0.0035 else bevel, segments)

    def lathe(self, material, profile, segments=48, xform=None, start=0.0, sweep=math.tau):
        widest = max(p[0] for p in profile)
        if sweep > 6.2:
            segments = min(segments, 14 if widest < 0.05 else 22 if widest < 0.13 else 36 if widest < 0.6 else segments)
        super().lathe(material, profile, segments, xform, start, sweep)

    def bolt(self, material, xform, radius=0.014, height=0.008):
        self.prism(material, radius, radius * 0.82, height, 6, xform @ Matrix.Rotation(-math.pi / 2, 4, "X"), False)

    def text(self, material, body, size, xform=None, radius=None, depth=0.003):
        """Die Eins der Standardschrift ist nur ein Strich, sie bekommt hier ihren Haken."""
        super().text(material, body, size, None, radius, depth)
        bm = self.parts.pop()[1]
        if body.endswith("1") and not radius:
            end, top = min(v.co.x for v in bm.verts), max(v.co.z for v in bm.verts)
            stem = max(v.co.x for v in bm.verts if v.co.x < end + size * 0.13)
            lean = size * 0.17 if len(body) > 1 else size * 0.15
            hook = [bm.verts.new((x, depth, z)) for x, z in ((stem - 0.001 * size, top), (stem + lean, top - size * 0.15), (stem + lean, top - size * 0.25),
                                                             (stem - 0.001 * size, top - size * 0.12))]
            face = bm.faces.new(hook)
            face.normal_update()
            if face.normal.y < 0:
                face.normal_flip()
        self.add(material, bm, xform)

    def prism(self, material, low, high, height, sides, xform, bottom=True):
        bm = bmesh.new()
        rings = [[bm.verts.new((r * math.sin(math.tau * i / sides), r * math.cos(math.tau * i / sides), z)) for i in range(sides)]
                 for r, z in ((low, 0.0), (high, height))]
        for i in range(sides):
            j = (i + 1) % sides
            bm.faces.new((rings[0][j], rings[0][i], rings[1][i], rings[1][j]))
        bm.faces.new(rings[1][::-1])
        if bottom:
            bm.faces.new(rings[0])
        self.add(material, bm, xform)

    def cylinder(self, material, radius, height, xform=None, segments=24, bevel=0.006, top=None):
        if radius < 0.024 and top is None:
            sides = min(segments, 6 if radius < 0.008 else 8 if radius < 0.015 else 10)
            self.prism(material, radius, radius, height, sides, (xform or Matrix.Identity(4)) @ place(0, 0, -height / 2))
        else:
            super().cylinder(material, radius, height, xform, min(segments, 32), bevel, top)

    def tube(self, material, points, radius, sides=10, smooth=5):
        limit = 6 if radius < 0.012 else 8 if radius < 0.03 else 12
        super().tube(material, points, radius, min(sides, limit), min(smooth, 4 if radius < 0.03 else 6))

    def sphere(self, material, radius, xform=None, segments=32, squash=1.0):
        super().sphere(material, radius, xform, min(segments, 8 if radius < 0.018 else 12), squash)

    def ring(self, material, radius, thickness, xform=None, segments=48, sides=12):
        super().ring(material, radius, thickness, xform, min(segments, 36), min(sides, 5 if thickness < 0.009 else 8))


def smooth(value, low, high):
    t = min(max((value - low) / (high - low), 0.0), 1.0)
    return t * t * (3 - 2 * t)


class Skin:
    """Stoffhülle aus Bahnen: Rundung um (0, 0, z0), gemessen am Steigwinkel. Zwischen den Gurten wölbt sie sich."""

    def __init__(self, z0, radius, height, power, start, end, rows, bulge, windows):
        self.z0, self.radius, self.height, self.power = z0, radius, height, power
        self.start, self.end, self.rows, self.bulge, self.windows = start, end, rows, bulge, windows

    def rho(self, phi):
        c, s = abs(math.cos(phi)) / self.radius, abs(math.sin(phi)) / self.height
        return (c ** self.power + s ** self.power) ** (-1.0 / self.power)

    def r_at(self, z):
        t = min(max((z - self.z0) / self.height, 0.0), 1.0)
        return self.radius * (1 - t ** self.power) ** (1.0 / self.power)

    def phi_at(self, z):
        return math.atan2(z - self.z0, self.r_at(z))

    def lift(self, angle, phi):
        u = (angle / math.tau * GORES + 0.5) % 1.0
        v = (phi - self.start) / (self.end - self.start) * self.rows % 1.0
        across = 1 - abs(2 * u - 1) ** 2.4
        pillow = 1 - abs(2 * v - 1) ** 3.0
        out = across * (0.45 + 0.55 * pillow)
        p = at(angle, 3.0, phi * 3)
        out *= 0.92 + 0.35 * noise.noise(p * 1.7)
        z = self.z0 + self.rho(phi) * math.sin(phi)
        for a, half, low, high in self.windows:  # Am Fensterrahmen liegt der Stoff an
            away = max((abs(angle - a) - half) * self.radius, low - z, z - high)
            out *= smooth(away, 0.0, 0.22)
        return self.bulge * out

    def point(self, angle, phi, lift=None):
        r = self.rho(phi) + (self.lift(angle, phi) if lift is None else lift)
        return at(angle, r * math.cos(phi), self.z0 + r * math.sin(phi))


def grid(m, material, rows, toward=None, loop=False, away=None):
    """Fläche aus Punktreihen, Vorderseite zu `toward` hin oder von `away` weg."""
    bm = bmesh.new()
    lines = [[bm.verts.new(p) for p in row] for row in rows]
    for a, b in zip(lines, lines[1:]):
        for i in range(len(a) - (0 if loop else 1)):
            j = (i + 1) % len(a)
            bm.faces.new((a[i], a[j], b[j], b[i]))
    if toward is None and away is None:
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    else:
        facing = 0.0
        for f in bm.faces:
            f.normal_update()
            way = toward - f.calc_center_median() if toward is not None else f.calc_center_median() - away
            facing += f.normal.dot(way.normalized()) * f.calc_area()
        if facing < 0:
            bmesh.ops.reverse_faces(bm, faces=bm.faces)
    m.add(material, bm)


def strap(m, material, skin, angle, width, thick, start, end, steps, sign=1.0, base=0.0):
    """Gurt oder Rippe entlang einer Naht, Querschnitt mit gebrochenen Kanten."""
    rows = []
    half = width / 2
    for i in range(steps + 1):
        phi = start + (end - start) * i / steps
        r = skin.rho(phi)
        across = max(r * math.cos(phi), 0.25)
        row = []
        for x, out in ((-half, -0.03), (-half, thick * 0.7), (-half * 0.8, thick), (half * 0.8, thick), (half, thick * 0.7), (half, -0.03)):
            row.append(skin.point(angle + x / across, phi, sign * (out + base)))
        rows.append(row)
    grid(m, material, rows, **({"away": Vector((0, 0, skin.z0))} if sign > 0 else {"toward": Vector((0, 0, skin.z0 + 0.3))}))


def arcs(m, material, profile, parts=6, segments=96, start=0.0, sweep=math.tau):
    """Großer Ring in Stücken, damit die Textur-Abwicklung keinen Platz verschenkt."""
    for i in range(parts):
        m.lathe(material, profile, segments // parts, None, start + sweep * i / parts, sweep / parts)


def slab(m, material, r0, r1, a0, a1, z, thick, bevel=0.006, steps=14):
    """Gebogene Platte, Unterseite auf Höhe z."""
    angles = [a0 + (a1 - a0) * i / steps for i in range(steps + 1)]
    outline = [(r1 * math.sin(a), -r1 * math.cos(a)) for a in angles] + [(r0 * math.sin(a), -r0 * math.cos(a)) for a in angles[::-1]]
    m.extrude(material, outline, thick, place(0, 0, z) @ Matrix.Rotation(math.pi / 2, 4, "X"), bevel)


def cushion(m, material, size, xform, power=0.45, seed=0, wrinkle=0.006, columns=16, rows=9):
    """Kissen oder Sack: weiche Form mit Beulen."""
    bm = bmesh.new()

    def bend(value):
        return math.copysign(abs(value) ** power, value)

    lines = []
    for r in range(rows + 1):
        b = math.pi * (r / rows - 0.5)
        line = []
        for c in range(columns):
            a = math.tau * c / columns
            p = Vector((bend(math.cos(b)) * bend(math.cos(a)) * size[0] / 2, bend(math.cos(b)) * bend(math.sin(a)) * size[1] / 2,
                        math.copysign(abs(math.sin(b)) ** 0.8, b) * size[2] / 2))
            edge = max(abs(p.x) / size[0], abs(p.y) / size[1]) * 2
            p.z *= 1 - 0.45 * edge ** 3
            line.append(bm.verts.new(p + Vector((0, 0, 1)) * noise.noise(p * 9 + Vector((seed, 0, 0))) * wrinkle * 2))
        lines.append(line)
    for a, b in zip(lines, lines[1:]):
        for c in range(columns):
            d = (c + 1) % columns
            bm.faces.new((a[c], a[d], b[d], b[c]))
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-4)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    m.add(material, bm, xform)


# ---------------------------------------------------------------- Materialien

def coordinate(paint, z0):
    """Winkel (in Bahnen), Steigwinkel und Abstand von der Mitte als Werte im Material."""
    part = paint.nodes.new("ShaderNodeSeparateXYZ")
    paint.links.new(paint.place.outputs["Position"], part.inputs[0])
    x, y, z = part.outputs
    turn = paint.math("MULTIPLY", paint.math("ARCTAN2", x, y), GORES / math.tau)
    radius = paint.math("SQRT", paint.math("SUBTRACT", paint.math("MULTIPLY", x, x), paint.math("MULTIPLY", paint.math("MULTIPLY", y, y), -1.0)), 0.0)
    rise = paint.math("ARCTAN2", paint.math("SUBTRACT", z, z0), radius)
    return turn, rise, radius


def pattern(paint, a, b, detail=2.0):
    """Rauschen in eigenen Koordinaten."""
    where = paint.nodes.new("ShaderNodeCombineXYZ")
    paint.links.new(a, where.inputs[0])
    paint.links.new(b, where.inputs[1])
    node = paint.nodes.new("ShaderNodeTexNoise")
    node.inputs["Scale"].default_value = 1.0
    node.inputs["Detail"].default_value = detail
    paint.links.new(where.outputs[0], node.inputs["Vector"])
    return node.outputs[0]


def raise_by(paint, height, distance):
    socket = paint.shader.inputs["Normal"]
    before = socket.links[0].from_socket if socket.links else None
    paint.links.new(paint.bump(height, distance, before), socket)


def recolor(paint, factor, color):
    paint.color = paint.mix(factor, paint.color, color)
    paint.connect(paint.color, "Base Color")


def quilt(paint, skin, fold, seam_color, depth=0.7):
    """Falten, die von den Nähten in den Stoff laufen, und dunkle Nähte."""
    turn, rise, _ = coordinate(paint, skin.z0)
    row = paint.math("MULTIPLY", paint.math("SUBTRACT", rise, skin.start), skin.rows / (skin.end - skin.start))
    to_seam = paint.math("PINGPONG", row, 0.5)  # 0 an der Naht, 0,5 in der Mitte
    to_strap = paint.math("SUBTRACT", 0.5, paint.math("PINGPONG", turn, 0.5))
    down = paint.math("MULTIPLY", pattern(paint, paint.math("MULTIPLY", turn, 26.0), paint.math("MULTIPLY", row, 0.9)), paint.ramp(to_seam, 0.42, 0.03))
    side = paint.math("MULTIPLY", pattern(paint, paint.math("MULTIPLY", turn, 2.2), paint.math("MULTIPLY", row, 9.0)), paint.ramp(to_strap, 0.34, 0.02))
    raise_by(paint, down, fold)
    raise_by(paint, side, fold * 1.3)
    seam = paint.ramp(to_seam, 0.035, 0.012)
    raise_by(paint, seam, -0.008)
    recolor(paint, paint.math("MULTIPLY", seam, depth), seam_color)


def bands(paint, value, stripes, soft=0.003):
    for low, high, color in stripes:
        inside = paint.math("MULTIPLY", paint.ramp(value, low - soft, low + soft), paint.ramp(value, high + soft, high - soft))
        recolor(paint, inside, color)


def wood(name, light, dark, stretch, rough=0.5):
    """Bambusholz mit Maserung."""
    paint = Paint(name, light, rough, dust=0, grime=0.35)
    lines = paint.noise(1.0, 5.0, stretch=stretch)
    recolor(paint, paint.math("MULTIPLY", paint.ramp(lines, 0.42, 0.70), 0.7), dark)
    return paint


def planks(name, light, dark, width):
    """Dielenboden: jede Diele etwas anders, dunkle Fugen."""
    paint = Paint(name, light, 0.42, dust=0, grime=0.5)
    part = paint.nodes.new("ShaderNodeSeparateXYZ")
    paint.links.new(paint.place.outputs["Position"], part.inputs[0])
    column = paint.math("MULTIPLY", part.outputs["X"], 1 / width)
    number = paint.math("FLOOR", column, 0.0)
    shift = paint.math("MULTIPLY", part.outputs["Y"], 1 / 1.3)
    along = paint.math("SUBTRACT", shift, paint.math("MULTIPLY", number, 0.37))
    where = paint.nodes.new("ShaderNodeCombineXYZ")
    paint.links.new(number, where.inputs[0])
    paint.links.new(paint.math("FLOOR", along, 0.0), where.inputs[1])
    chance = paint.nodes.new("ShaderNodeTexWhiteNoise")
    paint.links.new(where.outputs[0], chance.inputs["Vector"])
    recolor(paint, paint.math("MULTIPLY", chance.outputs["Value"], 0.65), dark)
    grain = paint.noise(1.0, 5.0, stretch=(38.0, 1.6, 1.0))
    recolor(paint, paint.math("MULTIPLY", paint.ramp(grain, 0.45, 0.72), 0.55), tuple(c * 0.6 for c in dark))
    gap = paint.ramp(paint.math("PINGPONG", column, 0.5), 0.022, 0.008)
    joint = paint.ramp(paint.math("PINGPONG", along, 0.5), 0.0035, 0.001)
    recolor(paint, paint.math("MAXIMUM", gap, joint), (0.035, 0.02, 0.012))
    return paint


# ---------------------------------------------------------------- Außen

HULL = Skin(0.30, 3.29, 3.17, 2.9, deg(-1.0), deg(76.5), 7, 0.125,
            [(WINDOW * s, 0.52 / 3.2, 1.40, 2.28) for s in (-1, 1)])
DOOR_Y = 4.50


def outside_materials():
    cloth = Paint("cloth", (0.64, 0.625, 0.59), 0.82, dust=0.6, grime=0.55, weave=0.0012, variation=0.07, streaks=0.18, dusty_below=1.5)
    quilt(cloth, HULL, 0.021, (0.24, 0.21, 0.18))
    return {
        "cloth": cloth,
        "strap": Paint("strap", (0.74, 0.19, 0.025), 0.7, dust=0.55, grime=0.5, weave=0.0006, variation=0.12),
        "white": Paint("white", (0.62, 0.605, 0.575), 0.55, dust=0.75, grime=0.75, streaks=0.35, grain=0.0012, variation=0.08),
        "grey": Paint("grey", (0.30, 0.30, 0.31), 0.45, 0.75, dust=0.9, grime=0.6, grain=0.0008),
        "steel": Paint("steel", (0.58, 0.57, 0.55), 0.25, 1.0, dust=0.6, grime=0.4),
        "dark": Paint("dark", (0.035, 0.035, 0.04), 0.6, dust=0.7),
        "rubber": Paint("rubber", (0.045, 0.045, 0.05), 0.75, dust=0.9, weave=0.0008),
        "glass": Paint("glass", (0.075, 0.043, 0.021), 0.05, 0.0, dust=0.15),
        "orange": Paint("orange", (0.72, 0.17, 0.025), 0.5, dust=0.7, grime=0.6, streaks=0.3, grain=0.001),
        "print": Paint("print", (0.05, 0.05, 0.06), 0.7, dust=0.35),
        "sack": Paint("sack", (0.56, 0.47, 0.34), 0.95, dust=0.55, grime=0.8, weave=0.0024, variation=0.3),
        "sack2": Paint("sack2", (0.47, 0.41, 0.31), 0.95, dust=0.55, grime=0.8, weave=0.0024, variation=0.3),
        "tank": Paint("tank", (0.30, 0.42, 0.50), 0.35, 0.5, dust=0.8, grime=0.5, variation=0.1),
        "lamp": Paint("lamp", (1.0, 0.94, 0.82), 0.3, dust=0.0),
        "foil": Paint("foil", (0.92, 0.38, 0.06), 0.30, 1.0, dust=0.3, crinkle=0.02, variation=0.2),
    }


def dome(m):
    skin = HULL
    columns, rows = 14, skin.rows * 4 - 1
    for g in range(GORES):
        middle = math.tau * g / GORES
        middle = middle - math.tau if middle > math.pi else middle
        lines = [[skin.point(middle + math.tau / GORES * (0.5 - 0.5 * math.cos(math.pi * (0.12 + 0.76 * c / columns)) - 0.5)
                             / math.cos(math.pi * 0.12), skin.start + (skin.end - skin.start) * r / rows)
                  for c in range(columns + 1)] for r in range(rows + 1)]
        grid(m, "cloth", lines, away=Vector((0, 0, 0.3)))
        edge = middle + math.pi / GORES
        strap(m, "strap", skin, edge, 0.105, 0.022, skin.start, skin.end + 0.02, 18)
        # Ratsche und Umlenkbügel am unteren Ende
        for phi, w, h in ((deg(6), 0.15, 0.10), (deg(9.5), 0.13, 0.03)):
            p = skin.point(edge, phi, 0.03)
            m.box("steel" if h < 0.05 else "grey", (w, 0.035, h), turn_z(-edge) @ place(0, math.hypot(p.x, p.y), p.z), 0.008)
        anchor(m, edge)
    # Fußring: reicht unter den Boden, weil das Gelände uneben ist
    arcs(m, "grey", [(3.10, 0.29), (3.33, 0.29), (3.345, 0.275), (3.345, 0.20), (3.40, 0.17), (3.40, -0.35)], 12, 96)
    arcs(m, "strap", [(3.34, 0.285), (3.375, 0.275), (3.375, 0.225), (3.34, 0.215)], 12, 96)
    for i in range(16):
        a = math.tau * (i + 0.5) / 16
        if abs(math.sin(a / 2)) > 0.13:
            m.bolt("steel", turn_z(-a) @ place(0, 3.398, 0.115), 0.017, 0.012)
    for i in range(16):
        a = math.tau * i / 16 + 0.03
        m.box("grey", (0.05, 0.03, 0.52), turn_z(-a) @ place(0, 3.405, -0.095), 0.008)
    crown(m)
    label(m, "MODUL 1", 0.35, deg(60), 1.85)
    label(m, "MODUL 1", 0.35, deg(-60), 1.85)


def label(m, text, size, angle, z):
    """Aufdruck, der der Wölbung des Stoffs folgt."""
    m.text("print", text, size)
    bm = m.parts[-1][1]
    bmesh.ops.triangulate(bm, faces=bm.faces)
    for _ in range(3):
        long = [e for e in bm.edges if e.calc_length() > 0.09]
        if long:
            bmesh.ops.subdivide_edges(bm, edges=long, cuts=1)
            bmesh.ops.triangulate(bm, faces=bm.faces)
    for v in bm.verts:
        phi = HULL.phi_at(z) + v.co.z / 3.3
        a = angle + v.co.x / 3.35
        v.co = HULL.point(a, phi, HULL.lift(a, phi) + 0.009)


def anchor(m, a):
    """Abspannung: Gurt vom Fußring zu einer Platte mit Erdnägeln."""
    side = turn_z(-a)
    if abs(a) < deg(20):
        return
    m.strut("steel", side @ Vector((0, 3.37, 0.33)), side @ Vector((0, 3.47, 0.33)), 0.022, 10)
    m.box("strap", (0.07, 0.62, 0.012), side @ place(0, 3.70, 0.185) @ Matrix.Rotation(-0.515, 4, "X"), 0.003, 1)
    m.box("grey", (0.09, 0.12, 0.04), side @ place(0, 3.68, 0.205) @ Matrix.Rotation(-0.515, 4, "X"), 0.008)
    m.box("grey", (0.34, 0.26, 0.10), side @ place(0, 4.02, -0.01), 0.014)
    m.tube("steel", [side @ Vector((x, 3.965, z)) for x, z in ((-0.05, 0.03), (-0.045, 0.075), (0.045, 0.075), (0.05, 0.03))], 0.011, 8, 3)
    for x in (-0.12, 0.12):
        m.strut("steel", side @ Vector((x, 4.10, 0.14)), side @ Vector((x, 4.00, -0.30)), 0.017, 10)
        m.cylinder("orange", 0.030, 0.026, side @ place(x, 4.103, 0.15) @ Matrix.Rotation(-0.22, 4, "X"), 12, 0.006)


def crown(m):
    """Kopfring mit Abluft, Antenne und Messfühler."""
    arcs(m, "grey", [(0.80, 3.30), (0.84, 3.36), (0.83, 3.44), (0.76, 3.475), (0.66, 3.485)], 4, 48)
    m.lathe("white", [(0.72, 3.46), (0.70, 3.50), (0.55, 3.555), (0.30, 3.595), (0, 3.605)], 48)
    for i in range(12):
        m.cylinder("steel", 0.018, 0.03, turn_z(math.tau * (i + 0.5) / 12) @ place(0, 0.765, 3.475), 6, 0.004)
        m.box("strap", (0.10, 0.10, 0.03), turn_z(math.tau * (i + 0.5) / 12) @ place(0, 0.84, 3.375) @ Matrix.Rotation(-0.7, 4, "X"), 0.006)
    # Lüfterhaube
    m.cylinder("grey", 0.17, 0.12, place(0.1, -0.12, 3.62), 32)
    for i in range(4):
        m.lathe("white", [(0.16, 3.675 + i * 0.045), (0.215, 3.660 + i * 0.045), (0.222, 3.668 + i * 0.045), (0.16, 3.695 + i * 0.045)], 32, place(0.1, -0.12, 0))
    m.lathe("white", [(0.16, 3.85), (0.225, 3.842), (0.23, 3.852), (0.17, 3.885), (0, 3.90)], 32, place(0.1, -0.12, 0))
    m.lathe("dark", [(0.158, 3.66), (0.158, 3.87)], 24, place(0.1, -0.12, 0))
    face_out(m, Vector((0.1, -0.12, 3.76)))
    # Antenne
    m.cylinder("grey", 0.05, 0.10, place(-0.42, 0.10, 3.61), 20)
    m.strut("white", (-0.42, 0.10, 3.6), (-0.42, 0.10, 4.25), 0.018, 12)
    m.strut("steel", (-0.42, 0.10, 4.25), (-0.42, 0.10, 4.95), 0.007, 8)
    m.sphere("orange", 0.020, place(-0.42, 0.10, 4.96), 12)
    for s in range(3):
        m.strut("steel", (-0.42, 0.10, 4.20), Vector((-0.42, 0.10, 4.12)) + at(math.tau * s / 3, 0.17), 0.005, 6)
    m.strut("grey", (-0.15, 0.42, 3.55), (-0.15, 0.42, 3.86), 0.014, 10)
    aim = place(-0.15, 0.45, 3.90) @ Matrix.Rotation(-0.95, 4, "X")
    m.lathe("white", [(0, -0.03), (0.06, -0.022), (0.15, 0.035), (0.153, 0.043), (0.06, -0.006), (0, -0.012)], 28, aim)
    m.strut("steel", aim @ Vector((0, 0, -0.02)), aim @ Vector((0, 0, 0.10)), 0.006, 8)
    m.box("dark", (0.10, 0.10, 0.10), place(0.45, 0.28, 3.60), 0.01)
    m.sphere("glass", 0.042, place(0.45, 0.28, 3.665), 16)


def hull_window(m, side):
    middle = 1.83
    spot = turn_z(-WINDOW * side) @ place(0, HULL.r_at(middle) + 0.015, middle) @ Matrix.Rotation(0.24, 4, "X")
    m.extrude("strap", k.rounded(1.27, 1.09, 0.25, 5), 0.10, spot @ place(0, -0.06, 0), 0.02)
    m.frame("grey", 1.18, 1.00, 0.10, 0.10, 0.21, spot @ place(0, 0.02, 0), 5)
    m.frame("rubber", 0.99, 0.81, 0.028, 0.085, 0.13, spot @ place(0, 0.02, 0), 5)
    m.plate("glass", 0.96, 0.78, 0.075, 0.12, spot @ place(0, 0.0, 0), 0.003, 5)
    for i in range(20):  # Schrauben rundum
        ring = k.rounded(1.085, 0.905, 0.17, 5)
        x, z = ring[int(i * len(ring) / 20)]
        m.bolt("steel", spot @ place(x, 0.12, z), 0.012, 0.007)
    m.box("white", (1.10, 0.20, 0.016), spot @ place(0, 0.19, 0.515) @ Matrix.Rotation(-0.20, 4, "X"), 0.005)
    for x in (-0.48, 0.48):
        m.strut("grey", spot @ Vector((x, 0.10, 0.45)), spot @ Vector((x, 0.24, 0.49)), 0.009, 5)


def arch(width, low, high, top_corner, low_corner=0.06, steps=5):
    """Querschnitt der Schleuse in der XZ-Ebene."""
    points = []
    for cx, cz, r, start in ((width / 2 - top_corner, high - top_corner, top_corner, 0), (-width / 2 + top_corner, high - top_corner, top_corner, 1),
                             (-width / 2 + low_corner, low + low_corner, low_corner, 2), (width / 2 - low_corner, low + low_corner, low_corner, 3)):
        for i in range(steps + 1):
            a = math.pi / 2 * (start + i / steps)
            points.append((cx + r * math.cos(a), cz + r * math.sin(a)))
    return points


def tunnel(m, material, y0, y1, grow, lip=0.012, low=-0.30):
    """Stück der Schleuse zwischen zwei Tiefen, Kanten gefast."""
    rows = []
    for y, g in ((y0, grow - 0.06), (y0, grow - lip), (y0 + lip, grow), (y1 - lip, grow), (y1, grow - lip), (y1, grow - 0.06)):
        rows.append([Vector((x, y, z)) for x, z in arch(1.60 + 2 * g, low - g, 2.70 + g, 0.42 + g)])
    grid(m, material, rows, away=Vector((0, (y0 + y1) / 2, 1.2)), loop=True)


def airlock(m):
    tunnel(m, "grey", 2.30, 3.42, -0.01)
    tunnel(m, "white", 3.38, 3.90, 0.0)
    tunnel(m, "white", 3.94, 4.44, 0.0)
    for y in (3.36, 3.92, 4.46):
        tunnel(m, "grey", y - 0.035, y + 0.035, 0.030)
    # Faltenbalg zwischen Kuppel und Schleuse, folgt der Rundung der Kuppel
    for n, (grow, back, thick, name) in enumerate(((0.05, 0.05, 0.055, "strap"), (0.045, -0.03, 0.045, "rubber"), (0.04, -0.09, 0.04, "rubber"))):
        path = []
        for x, z in arch(1.60 + 2 * grow, -0.3, 2.70 + grow, 0.42 + grow, steps=6):
            r = HULL.r_at(max(z, 0.31)) if z > 0.3 else 3.40
            path.append(Vector((x, math.sqrt(max(r * r - x * x, 0)) + 0.06 - back, z)))
        fine = []
        for p, q in zip(path, path[1:]):
            count = max(int((q - p).length / 0.20), 1)
            for i in range(count):
                w = p.lerp(q, i / count)
                r = HULL.r_at(max(w.z, 0.31)) if w.z > 0.3 else 3.40
                fine.append(Vector((w.x, math.sqrt(max(r * r - w.x * w.x, 0)) + 0.06 - back, w.z)))
        fine = [p for p in fine if p.z > -0.25]
        cut = max(range(len(fine)), key=lambda i: (fine[i] - fine[i - 1]).length)
        m.tube(name, fine[cut:] + fine[:cut], thick, 8, 1)
    # Stirnwand
    face = arch(1.56, -0.28, 2.68, 0.40)
    m.extrude("white", face, 0.05, place(0, DOOR_Y - 0.05, 0), 0.014)
    front = place(0, DOOR_Y, FLOOR)
    m.frame("grey", 1.18, 2.12, 0.11, 0.09, 0.20, front @ place(0, -0.01, 1.03), 5)
    m.frame("rubber", 0.985, 1.925, 0.026, 0.065, 0.12, front @ place(0, -0.01, 1.03), 5)
    m.plate("white", 0.95, 1.89, 0.05, 0.11, front @ place(0, -0.005, 1.03), 0.014, 5)
    m.frame("white", 0.74, 0.62, 0.05, 0.022, 0.08, front @ place(0, 0.044, 0.46))
    m.plate("orange", 0.95 - 0.10, 0.085, 0.008, 0.01, front @ place(0, 0.044, 0.885), 0.002)
    lying = Matrix.Rotation(-math.pi / 2, 4, "X")
    port = front @ place(0, 0.045, 1.50) @ lying
    m.lathe("grey", [(0.21, 0.0), (0.21, 0.03), (0.19, 0.045), (0.155, 0.042), (0.145, 0.02)], 40, port)
    m.lathe("glass", [(0.15, 0.020), (0.08, 0.026), (0, 0.028)], 40, port)
    for i in range(10):
        a = math.tau * i / 10
        m.bolt("steel", front @ place(0.18 * math.sin(a), 0.086, 1.50 + 0.18 * math.cos(a)), 0.010, 0.006)
    wheel = front @ place(0, 0.125, 1.04) @ lying
    m.ring("orange", 0.115, 0.014, wheel, 36, 10)
    m.cylinder("steel", 0.030, 0.09, front @ place(0, 0.085, 1.04) @ lying, 18)
    for i in range(3):
        a = math.tau * i / 3
        m.strut("steel", wheel @ Vector((0, 0, -0.005)), wheel @ Vector((0.115 * math.sin(a), 0.115 * math.cos(a), 0)), 0.009, 5)
    for z in (0.40, 1.03, 1.66):
        m.cylinder("steel", 0.028, 0.16, front @ place(0.505, 0.085, z), 16)
        m.box("grey", (0.13, 0.024, 0.10), front @ place(0.45, 0.062, z), 0.006)
    for side in (-1, 1):
        m.tube("orange", [front @ Vector((0.66 * side, y, z)) for y, z in ((0.0, 0.72), (0.075, 0.75), (0.075, 1.40), (0.0, 1.43))], 0.016, 10, 5)
        for z in (-0.35, 0.10, 0.55, 1.60, 2.05):
            m.bolt("steel", front @ place(0.70 * side, 0.0, z), 0.013, 0.008)
    # Tastenfeld neben der Tür
    m.box("dark", (0.11, 0.03, 0.17), front @ place(-0.665, 0.012, 1.62), 0.008)
    m.box("orange", (0.05, 0.012, 0.03), front @ place(-0.665, 0.03, 1.66), 0.004)
    for r in range(3):
        for c in range(3):
            m.box("grey", (0.016, 0.01, 0.014), front @ place(-0.69 + 0.025 * c, 0.029, 1.62 - 0.024 * r), 0.002, 1)
    # Schild und Lampe
    m.plate("print", 0.86, 0.17, 0.014, 0.03, place(0, DOOR_Y, 2.535), 0.004)
    m.text("white", "MODUL 1", 0.135, place(0, DOOR_Y + 0.013, 2.533))
    m.box("grey", (0.62, 0.24, 0.035), place(0, DOOR_Y + 0.07, 2.765) @ Matrix.Rotation(-0.10, 4, "X"), 0.012)
    m.box("grey", (0.50, 0.10, 0.05), place(0, DOOR_Y + 0.115, 2.725) @ Matrix.Rotation(-0.10, 4, "X"), 0.012)
    m.box("lamp", (0.44, 0.07, 0.02), place(0, DOOR_Y + 0.115, 2.698) @ Matrix.Rotation(-0.10, 4, "X"), 0.006)
    # Seiten: Anschlüsse, Lüftung, Geländer
    for side in (-1, 1):
        out = Matrix.Translation((0.80 * side, 0, 0)) @ turn_z(-math.pi / 2 * side)
        m.plate("grey", 0.40, 0.56, 0.02, 0.05, out @ place(-4.19 * side, 0, 1.30), 0.006)
        if side > 0:
            for i in range(9):
                m.box("dark", (0.30, 0.014, 0.022), out @ place(-4.19, 0.022, 1.10 + i * 0.05), 0.003, 1)
        else:
            m.text("orange", "1", 0.44, out @ place(4.19, 0.021, 1.29))
        for y in (3.98, 4.40):
            for z in (0.15, 0.9, 1.75):
                m.bolt("steel", out @ place(-y * side, 0.0, z), 0.012, 0.007)
        m.box("orange", (0.50, 0.008, 0.05), out @ place(-4.19 * side, 0.0, 0.62), 0.002, 1)
        m.box("orange", (0.48, 0.008, 0.05), out @ place(-3.64 * side, 0.0, 0.62), 0.002, 1)
    # Tritt: Gitterrost auf Beinen
    m.box("grey", (1.24, 0.12, 0.07), place(0, DOOR_Y + 0.05, FLOOR - 0.045), 0.012)
    y0, y1, z = DOOR_Y + 0.12, DOOR_Y + 0.62, 0.155
    for x in (-0.58, 0.58):
        m.box("grey", (0.045, y1 - y0, 0.07), place(x, (y0 + y1) / 2, z), 0.008)
        for y in (y0 + 0.05, y1 - 0.05):
            m.box("grey", (0.05, 0.05, 0.50), place(x, y, z - 0.25), 0.008)
        m.tube("orange", [(x * 1.03, y1 - 0.03, 0.12), (x * 1.03, y1 - 0.03, 0.98), (x * 1.03, y1 - 0.12, 1.10), (x * 1.03, DOOR_Y + 0.10, 1.26), (x * 1.03, DOOR_Y - 0.01, 1.28)], 0.020, 12, 5)
        m.strut("white", (x * 1.03, y1 - 0.03, 0.62), (x * 1.03, DOOR_Y, 0.80), 0.013, 10)
    for y in (y0 + 0.02, y1 - 0.02):
        m.box("grey", (1.16, 0.04, 0.07), place(0, y, z), 0.008)
    for i in range(10):
        m.box("steel", (1.12, 0.012, 0.035), place(0, y0 + 0.06 + i * 0.042, z + 0.014), 0.002, 1)


def bag(m, material, spot, seed):
    """Sandsack: flach und eckig, oben eingesunken, an einem Ende zugenäht."""
    cushion(m, material, (0.60, 0.37, 0.24), spot, 0.42, seed, 0.022, 12, 6)
    end = 1 if seed % 2 else -1
    m.box(material, (0.07, 0.27, 0.030), spot @ place(0.305 * end, 0, 0.0), 0.012, 1)


def sandbags(m):
    rng = random.Random(11)
    for g in range(GORES):
        middle = math.tau * g / GORES
        if g == 0 or g in (3,):  # Tür, Versorgungseinheit
            continue
        spread = (-0.155, 0.0, 0.155)
        for i, da in enumerate(spread):
            spot = turn_z(-(middle + da + rng.uniform(-0.012, 0.012))) @ place(0, 3.62 + rng.uniform(-0.015, 0.03), 0.055) @ turn_z(rng.uniform(-0.1, 0.1)) \
                @ Matrix.Rotation(rng.uniform(-0.08, 0.04), 4, "X")
            bag(m, rng.choice(("sack", "sack", "sack2")), spot, g * 5 + i)
        if g % 2 == 0 or g in (1, 11):
            for i, da in enumerate((-0.078, 0.078)):
                spot = turn_z(-(middle + da)) @ place(0, 3.575, 0.205) @ turn_z(rng.uniform(-0.14, 0.14)) @ Matrix.Rotation(-0.10, 4, "X")
                bag(m, rng.choice(("sack", "sack2")), spot, g * 7 + i)


def supply(m):
    """Versorgungseinheit rechts am Modul mit Schläuchen zur Wand."""
    a = deg(90)
    spot = turn_z(-a) @ place(0, 3.98, 0)
    m.box("white", (1.05, 0.52, 0.80), spot @ place(0, 0, 0.52), 0.03, 3)
    for x in (-0.42, 0.42):
        m.box("grey", (0.09, 0.60, 0.48), spot @ place(x, 0, -0.10), 0.012)
    m.box("orange", (1.06, 0.53, 0.05), spot @ place(0, 0, 0.80), 0.008)
    fan = spot @ place(-0.24, 0.262, 0.50) @ Matrix.Rotation(-math.pi / 2, 4, "X")
    m.lathe("grey", [(0.21, 0.0), (0.21, 0.022), (0.185, 0.03), (0.175, 0.008)], 36, fan)
    m.lathe("dark", [(0.18, 0.004), (0, 0.006)], 36, fan)
    for i in range(6):
        t = math.tau * i / 6
        m.box("grey", (0.075, 0.15, 0.006), fan @ turn_z(t) @ place(0, 0.095, 0.010) @ Matrix.Rotation(0.4, 4, "Y"), 0.002, 1)
    for r in (0.07, 0.125):
        m.ring("steel", r, 0.005, fan @ place(0, 0, 0.026), 28, 6)
    m.plate("grey", 0.36, 0.36, 0.012, 0.03, spot @ place(0.27, 0.262, 0.52), 0.004)
    m.text("white", "LUFT", 0.075, spot @ place(0.27, 0.273, 0.63))
    for i in range(5):
        m.box("dark", (0.26, 0.010, 0.016), spot @ place(0.27, 0.273, 0.40 + i * 0.034), 0.002, 1)
    for x, h in ((-0.30, 0.0), (0.0, 0.03), (0.30, 0.0)):  # Flaschen obenauf
        bottle = spot @ place(0, -0.10 + 0.19 * (x == 0), 1.02 + h) @ place(0, (x or 0) * 0.62, 0) @ Matrix.Rotation(math.pi / 2, 4, "Y")
        m.lathe("tank", [(0, -0.44), (0.05, -0.435), (0.088, -0.39), (0.09, -0.36), (0.09, 0.34), (0.078, 0.39), (0.035, 0.42), (0.03, 0.46), (0, 0.46)], 24, bottle)
        for z in (-0.25, 0.22):
            m.lathe("steel", [(0.091, z - 0.015), (0.096, z - 0.013), (0.096, z + 0.013), (0.091, z + 0.015)], 24, bottle)
    for n, (x, z, name, thick) in enumerate(((-0.33, 0.62, "rubber", 0.040), (-0.16, 0.66, "rubber", 0.040), (0.20, 0.60, "orange", 0.022))):
        wall = 3.33
        p = [Vector((x, -0.22, z)), Vector((x, -0.31, z + 0.01)), Vector((x + 0.03, -0.40, z - 0.18)), Vector((x + 0.05, -0.47, z - 0.05)), Vector((x + 0.06, wall - 3.98 + 0.05, z + 0.04)), Vector((x + 0.06, wall - 3.98 - 0.05, z + 0.05))]
        m.tube(name, [spot @ q for q in p], thick, 9, 4)
        m.cylinder("steel", thick + 0.028, 0.06, spot @ place(x + 0.06, wall - 3.98 + 0.03, z + 0.045) @ Matrix.Rotation(math.pi / 2, 4, "X"), 20)
        m.cylinder("steel", thick + 0.016, 0.04, spot @ place(x, -0.275, z) @ Matrix.Rotation(math.pi / 2, 4, "X"), 20)
    # Leitungen über den Boden nach vorn zur Kapsel
    for n, (name, thick) in enumerate((("rubber", 0.030), ("orange", 0.020))):
        dy = 0.13 * n
        path = [spot @ Vector((0.50, 0.05 + dy, 0.25)), spot @ Vector((0.62, 0.05 + dy, 0.22)), spot @ Vector((0.74, 0.07 + dy, 0.03)), at(deg(68 - 2 * n), 4.32 + dy, 0.03),
                at(deg(52), 4.42 + dy, 0.03), at(deg(36), 4.36 + dy, 0.03), at(deg(26), 4.05 + dy, 0.03), Vector((1.12 + dy * 0.3, 3.74 + dy, 0.05)), Vector((0.92, 3.70 + dy, 0.32)), Vector((0.78, 3.70 + dy, 0.36))]
        m.tube(name, path, thick, 7, 5)
        m.cylinder("steel", thick + 0.02, 0.05, place(0.825, 3.70 + dy, 0.355) @ Matrix.Rotation(math.pi / 2, 4, "Y"), 16)


def sun_direction():
    game = Vector((math.cos(SUN_ELEVATION) * math.sin(SUN_AZIMUTH), math.sin(SUN_ELEVATION), math.cos(SUN_ELEVATION) * math.cos(SUN_AZIMUTH)))
    yaw = math.atan2(SITE[0] - CAPSULE[0], SITE[1] - CAPSULE[1])
    local = Matrix.Rotation(-yaw, 4, "Y") @ game
    return Vector((local.x, -local.z, local.y))


def add_sun(energy, angle, color=(1, 1, 1)):
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    sun.data.energy, sun.data.angle, sun.data.color = energy, angle, color
    sun.rotation_euler = sun_direction().to_track_quat("Z", "Y").to_euler()
    bpy.context.collection.objects.link(sun)
    return sun


def add_ground(z=0.0):
    bpy.ops.mesh.primitive_plane_add(size=60, location=(0, 0, z))
    ground = bpy.context.object
    material = bpy.data.materials.new("ground")
    material.use_nodes = True
    next(n for n in material.node_tree.nodes if n.type == "BSDF_PRINCIPLED").inputs["Base Color"].default_value = (0.38, 0.14, 0.055, 1)
    ground.data.materials.append(material)
    return ground


def add_world(color, strength):
    world = bpy.data.worlds.get("sky") or bpy.data.worlds.new("sky")
    bpy.context.scene.world = world
    world.use_nodes = True
    background = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
    background.inputs[0].default_value = (*color, 1)
    background.inputs[1].default_value = strength


def split_hidden(obj, eyes):
    """Trennt ab, was man von keinem Standort aus sieht. Es wirft beim Backen weiter Schatten, kommt aber nicht ins
    Spiel. Das spart Dreiecke und lässt den sichtbaren Teilen mehr Platz in der Textur."""
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    tree = BVHTree.FromBMesh(bm)
    rng = random.Random(1)
    eyes = [Vector(e) for e in eyes]
    rng.shuffle(eyes)
    seen = set()
    for f in bm.faces:
        middle, normal = f.calc_center_median(), f.normal
        spots = [middle] + [v.co.lerp(middle, 0.12) for v in f.verts][:4]
        for eye in eyes:
            if normal.dot(eye - middle) <= 0:
                continue
            for p in spots:
                start = p + normal * 0.0015
                way = eye - start
                if tree.ray_cast(start, way.normalized(), way.length)[0] is None:
                    seen.add(f)
                    break
            else:
                continue
            break
    # Dazu ein Blick in alle Richtungen: findet große Flächen, von denen man nur einen Streifen durch eine Fuge sieht
    bm.faces.ensure_lookup_table()
    box = [Vector(c) for c in obj.bound_box]
    low, high = box[0], box[6]
    for eye in eyes:
        for _ in range(60000 if len(eyes) < 80 else 15000):
            goal = Vector((rng.uniform(low.x, high.x), rng.uniform(low.y, high.y), rng.uniform(low.z, high.z)))
            _, normal, index, _ = tree.ray_cast(eye, (goal - eye).normalized())
            if index is not None and normal.dot(goal - eye) < 0:
                seen.add(bm.faces[index])
    # Fugen immer behalten, sonst sieht man durch sie nach draußen
    seen |= {f for f in bm.faces if obj.data.materials[f.material_index].name == "gap" and f.calc_area() > 0.02}
    # Nachbarn der sichtbaren Flächen behalten, damit nirgends ein Spalt aufgeht
    keep = {g for f in seen for e in f.edges for g in e.link_faces}
    total = len(bm.faces)
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if f not in keep], context="FACES")
    seen_mesh, hidden = obj.data.copy(), obj
    bm.to_mesh(seen_mesh)
    bm.free()
    name = obj.name
    obj.name = obj.data.name = "Hidden"
    seen_mesh.name = name
    result = bpy.data.objects.new(name, seen_mesh)
    bpy.context.collection.objects.link(result)
    print(f"{total} Flächen, davon sichtbar {len(seen_mesh.polygons)}", flush=True)
    return result, hidden


def count(obj):
    """Dreiecke je Material, zeigt, wo gespart werden kann."""
    share = {}
    for p in obj.data.polygons:
        name = obj.data.materials[p.material_index].name
        share[name] = share.get(name, 0) + len(p.vertices) - 2
    print(sum(share.values()), sorted(share.items(), key=lambda e: -e[1])[:20], flush=True)


def frame_camera(scene, spot, target, fov, width, height, path, samples):
    camera = scene.camera
    if not camera:
        camera = scene.camera = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
        bpy.context.collection.objects.link(camera)
    camera.location = spot
    camera.rotation_euler = (Vector(target) - Vector(spot)).to_track_quat("-Z", "Y").to_euler()
    camera.data.sensor_fit, camera.data.angle, camera.data.clip_start = "VERTICAL", deg(fov), 0.02
    scene.render.resolution_x, scene.render.resolution_y = width, height
    scene.cycles.samples, scene.cycles.use_denoising = samples, True
    scene.view_settings.view_transform = "Standard"
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)


def outside(models):
    scene = k.reset()
    paints = outside_materials()
    m = Slim()
    dome(m)
    for side in (-1, 1):
        hull_window(m, side)
    airlock(m)
    sandbags(m)
    supply(m)
    hull = m.join("Hull", paints)
    print("gesamt", sum(len(p.vertices) - 2 for p in hull.data.polygons), "Dreiecke")
    if "--look" in sys.argv:
        add_ground()
        add_sun(3.0, 0.009)
        add_world((0.60, 0.40, 0.26), 0.8)
        for i, (spot, target, fov) in enumerate((((-5.5, 10.0, 1.8), (0, 0.6, 1.6), 38), ((3.2, 8.4, 1.7), (0.3, 1.0, 1.5), 45), ((8, -6, 3.0), (0, 0, 1.5), 40), ((8.5, 3.5, 1.8), (1.5, 0.5, 1.4), 42))):
            if f"--only{i}" in sys.argv or not any(s.startswith("--only") for s in sys.argv):
                frame_camera(scene, spot, target, fov, 760, 600, os.path.join(PREVIEW, f"out_{i}.png"), 14)
        return
    eyes = [at(math.tau * (i + 0.5 * j) / 20, r, z) for i in range(20) for j, (r, z) in enumerate(((5.2, 0.5), (4.9, 1.7), (7, 3.5), (12, 1.5), (9, 9)))]
    eyes += [Vector((x, 5.4, z)) for x in (-1.3, 0, 1.3) for z in (0.4, 1.6, 2.6)]
    hull, hidden = split_hidden(hull, eyes)
    count(hull)
    k.finish(hull)
    bpy.data.objects.remove(hidden)  # Von außen liegt alles Verdeckte unter der Hülle, Schatten wirft diese selbst
    add_ground()
    add_sun(3.0, 0.009)
    k.export([hull], os.path.join(models, "habitat.glb"))
    size = 512 if QUICK else 2048
    result = {}
    for what in ("color", "rough", "metal"):
        for paint in paints.values():
            paint.show(what)
        result[what] = k.bake(hull, "EMIT", size, 2)
    for paint in paints.values():
        paint.show(None)
    path = os.path.join(models, "habitat")
    k.save(k.to_srgb(result["color"]), path + "_color.png")
    k.save(k.bake(hull, "NORMAL", size, 2), path + "_normal.png")
    shade = k.enlarge(k.bake(hull, "AO", size // 2, 40), 2)
    sun = k.bake(hull, "SHADOW", size, 10)
    # Alpha beginnt bei 0,1: Bei 0 würde die Bildkompression die anderen Kanäle verwerfen.
    k.save(np.stack((shade[..., 0], result["rough"][..., 0], result["metal"][..., 0], 0.1 + 0.9 * sun[..., 0]), axis=2), path + "_orm.png")


# ---------------------------------------------------------------- Innen

ROOM, DADO = 2.70, 0.92
LINING = Skin(0.90, ROOM, 2.0, 4.0, deg(1.0), deg(81), 5, -0.05, [(WINDOW * s, HALF, LOW, HIGH) for s in (-1, 1)])
BED = deg(-100)
GLOW_DAY = ("lamp", "strip", "grow", "shade", "bulb", "led_green", "led_amber", "led_blue", "sign", "letters")
GLOW_NIGHT = ("shade", "led_green", "led_amber", "led_blue", "sign", "letters")


def inside_materials():
    lining = Paint("lining", (0.80, 0.745, 0.64), 0.88, dust=0, grime=0.35, weave=0.0008, variation=0.06)
    quilt(lining, LINING, 0.016, (0.36, 0.27, 0.18), 0.6)
    rug = Paint("rug", (0.66, 0.55, 0.40), 0.95, dust=0, weave=0.0016, grime=0.2, variation=0.12)
    turn, _, radius = coordinate(rug, 0.0)
    clay, cream, blue, ochre = (0.46, 0.115, 0.04), (0.70, 0.60, 0.45), (0.06, 0.12, 0.17), (0.62, 0.33, 0.07)
    bands(rug, radius, ((0, 0.13, ochre), (0.13, 0.17, blue), (0.30, 0.47, clay), (0.50, 0.53, blue), (0.70, 0.74, ochre), (0.78, 0.98, clay), (1.02, 1.05, blue)))
    # Zacken in den Tonringen
    saw = rug.math("PINGPONG", rug.math("MULTIPLY", turn, 3.0), 0.5)
    level = rug.math("SUBTRACT", rug.math("MULTIPLY", rug.math("SUBTRACT", radius, 0.82), 4.2), saw)
    zig = rug.math("MULTIPLY", rug.ramp(rug.math("ABSOLUTE", level, 0.0), 0.14, 0.09), rug.math("MULTIPLY", rug.ramp(radius, 0.79, 0.80), rug.ramp(radius, 0.97, 0.96)))
    recolor(rug, zig, cream)
    raise_by(rug, rug.math("PINGPONG", radius, 0.009), 0.35)
    blanket = Paint("blanket", (0.115, 0.20, 0.20), 0.95, dust=0, weave=0.0014, grime=0.3, variation=0.15)
    part = blanket.nodes.new("ShaderNodeVectorRotate")
    part.rotation_type = "Z_AXIS"
    part.inputs["Angle"].default_value = BED + math.pi  # entlang des Betts
    blanket.links.new(blanket.place.outputs["Position"], part.inputs["Vector"])
    split = blanket.nodes.new("ShaderNodeSeparateXYZ")
    blanket.links.new(part.outputs[0], split.inputs[0])
    along = blanket.math("PINGPONG", split.outputs["X"], 0.17)
    bands(blanket, along, ((0.0, 0.022, (0.66, 0.56, 0.41)), (0.045, 0.057, (0.55, 0.28, 0.06)), (0.15, 0.18, (0.05, 0.10, 0.11))))
    knit = Paint("knit", (0.55, 0.15, 0.05), 0.95, dust=0, weave=0.003, grime=0.3, variation=0.25)
    book = {}
    for name, color in (("red", (0.42, 0.05, 0.03)), ("blue", (0.05, 0.13, 0.27)), ("teal", (0.05, 0.22, 0.21)), ("ochre", (0.62, 0.34, 0.06)), ("cream", (0.70, 0.62, 0.48)),
                        ("sage", (0.22, 0.30, 0.19))):
        book[name] = Paint(name, color, 0.6, dust=0, grime=0.3, grain=0.0004, variation=0.06)
    glow = {}
    for name, color, power in (("lamp", (1.0, 0.86, 0.67), 66.0), ("strip", (1.0, 0.84, 0.60), 22.0), ("grow", (1.0, 0.72, 0.86), 24.0), ("shade", (1.0, 0.62, 0.28), 18.0),
                               ("bulb", (1.0, 0.70, 0.34), 14.0), ("led_green", (0.12, 0.95, 0.30), 2.2), ("led_amber", (1.0, 0.45, 0.06), 2.2),
                               ("led_blue", (0.10, 0.45, 1.0), 2.0), ("sign", (0.012, 0.20, 0.06), 1.2), ("letters", (0.80, 1.0, 0.84), 1.2)):
        glow[name] = Paint(name, color, 0.5, dust=0, emission=power)
        glow[name].power = power
    return {
        "lining": lining, "rug": rug, "blanket": blanket, "knit": knit, **book, **glow,
        "floor": planks("floor", (0.50, 0.315, 0.165), (0.29, 0.155, 0.07), 0.145),
        "wood": wood("wood", (0.56, 0.36, 0.185), (0.33, 0.185, 0.082), (1.5, 1.5, 26.0)),
        "upright": wood("upright", (0.60, 0.40, 0.215), (0.38, 0.22, 0.10), (26.0, 26.0, 1.3)),
        "top": wood("top", (0.52, 0.31, 0.15), (0.30, 0.155, 0.065), (4.0, 30.0, 4.0), 0.40),
        "panel": Paint("panel", (0.74, 0.70, 0.62), 0.55, dust=0, grime=0.45, grain=0.0004, variation=0.05),
        "green": Paint("green", (0.20, 0.27, 0.185), 0.5, dust=0, grime=0.45, grain=0.0004, variation=0.08),
        "gap": Paint("gap", (0.03, 0.028, 0.026), 0.9, dust=0),
        "grey": Paint("grey", (0.24, 0.24, 0.245), 0.45, 0.5, dust=0, grime=0.5, grain=0.0006),
        "steel": Paint("steel", (0.52, 0.51, 0.49), 0.22, 1.0, dust=0, grime=0.35),
        "dark": Paint("dark", (0.035, 0.035, 0.038), 0.5, 0.2, dust=0),
        "stove": Paint("stove", (0.012, 0.012, 0.014), 0.12, dust=0),
        "orange": Paint("orange", (0.70, 0.18, 0.025), 0.45, dust=0, grime=0.4),
        "sheet": Paint("sheet", (0.80, 0.75, 0.66), 0.92, dust=0, weave=0.0012, grime=0.25, variation=0.05),
        "print": Paint("print", (0.05, 0.045, 0.045), 0.7, dust=0),
        "white": Paint("white", (0.86, 0.84, 0.79), 0.4, dust=0, grime=0.2),
        "tank": Paint("tank", (0.20, 0.36, 0.46), 0.35, 0.3, dust=0, grime=0.45, variation=0.1),
        "water": Paint("water", (0.08, 0.36, 0.55), 0.1, dust=0),
        "leaf": Paint("leaf", (0.115, 0.34, 0.045), 0.5, dust=0, variation=0.45, fineness=6.0),
        "herb": Paint("herb", (0.055, 0.21, 0.04), 0.5, dust=0, variation=0.45, fineness=6.0),
        "salad": Paint("salad", (0.28, 0.46, 0.075), 0.5, dust=0, variation=0.35, fineness=6.0),
        "tomato": Paint("tomato", (0.68, 0.045, 0.018), 0.18, dust=0),
        "unripe": Paint("unripe", (0.60, 0.33, 0.045), 0.2, dust=0),
        "soil": Paint("soil", (0.06, 0.035, 0.02), 0.95, dust=0, weave=0.004),
        "basket": Paint("basket", (0.47, 0.30, 0.14), 0.8, dust=0, studs=0.006, grime=0.8, variation=0.2),
        "guitar": wood("guitar", (0.62, 0.30, 0.085), (0.42, 0.16, 0.04), (30.0, 30.0, 2.0), 0.22),
        "skyblue": Paint("skyblue", (0.22, 0.42, 0.58), 0.5, dust=0),
        "meadow": Paint("meadow", (0.13, 0.26, 0.06), 0.6, dust=0, variation=0.3, fineness=4.0),
        "night": Paint("night", (0.012, 0.022, 0.055), 0.5, dust=0),
    }


def inn(angle, radius=ROOM, z=0.0):
    """Lage an der Wand: +y zeigt in den Raum, +x zu kleineren Winkeln."""
    return turn_z(-angle) @ place(0, radius, z) @ turn_z(math.pi)


FACE_UP = Matrix.Rotation(math.pi / 2, 4, "X")  # Teile aus der XZ-Ebene hinlegen, Vorderseite nach oben
LYING = Matrix.Rotation(-math.pi / 2, 4, "X")  # Drehteile zeigen in den Raum


def room_shell(m):
    skin = LINING
    eye = Vector((0, 0, 1.3))
    columns = 12
    cut = HALF + 0.03 / ROOM
    for g in range(GORES):
        middle = math.tau * g / GORES
        middle = middle - math.tau if middle > math.pi + 1e-6 else middle
        half = math.pi / GORES
        window = abs(abs(middle) - WINDOW) < 1e-3
        if window:
            across = [-half + (half - cut) * i / 2 for i in range(3)] + [cut * (2 * i / 6 - 1) for i in range(1, 6)] + [cut + (half - cut) * i / 2 for i in range(3)]
            low, high = skin.phi_at(LOW - 0.03), skin.phi_at(HIGH + 0.03)
            up = [skin.start + (low - skin.start) * i / 2 for i in range(3)] + [low + (high - low) * i / 5 for i in range(1, 5)] + [high + (skin.end - high) * i / 18 for i in range(19)]
        else:
            across = [half * (2 * c / columns - 1) for c in range(columns + 1)]
            up = [skin.start + (skin.end - skin.start) * i / 20 for i in range(21)]
        bm = bmesh.new()
        lines = [[bm.verts.new(skin.point(middle + a, phi)) for a in across] for phi in up]
        for r in range(len(up) - 1):
            for c in range(len(across) - 1):
                if window and low - 1e-6 <= up[r] < high - 1e-6 and abs(across[c] + across[c + 1]) / 2 < cut:
                    continue
                f = bm.faces.new((lines[r][c], lines[r][c + 1], lines[r + 1][c + 1], lines[r + 1][c]))
                f.normal_update()
                if f.normal.dot(eye - f.calc_center_median()) < 0:
                    f.normal_flip()
        m.add("lining", bm)
        edge = middle + half
        strap(m, "upright", skin, edge, 0.075, 0.055, deg(0.5), skin.end + 0.03, 18, -1.0)
        for z in (1.00, 1.55, 2.05):
            m.bolt("steel", inn(edge, skin.r_at(z) - 0.053, z), 0.011, 0.005)
    # Täfelung unten, Bretter senkrecht, oben eine Leiste
    for i in range(72):
        a = deg(5 * i + 0.0)
        middle = a + deg(2.5)
        if abs(math.sin(middle / 2)) < math.sin(deg(6.8)):
            continue
        m.curved_plate("upright", ROOM + 0.02, 0.09, DADO, a + 0.0016, a + deg(5) - 0.0016, 0.026, columns=1, bevel=0.005, inward=True)
    for a, b in ((13.4 + 48.0 * i, 13.4 + 48.0 * (i + 1)) for i in range(7)):
        b = min(b, 346.6)
        m.curved_plate("wood", ROOM + 0.03, DADO - 0.005, DADO + 0.045, deg(a), deg(b), 0.065, columns=9, bevel=0.010, inward=True)
        m.curved_plate("wood", ROOM + 0.03, 0.0, 0.095, deg(a), deg(b), 0.048, columns=9, bevel=0.008, inward=True)
    grid(m, "gap", [[at(deg(5 * i), ROOM + 0.03, z) for i in range(73)] for z in (0.0, 0.95)], toward=eye)
    m.lathe("floor", [(ROOM + 0.02, 0.0), (1.4, 0.0), (0, 0.0)], 72)
    for f in m.parts[-1][1].faces:
        f.normal_update()
        if f.normal.z < 0:
            f.normal_flip()
    m.lathe("rug", [(1.17, 0.0), (1.165, 0.012), (1.14, 0.016), (0.55, 0.016), (0, 0.016)], 64)
    # Kopfring mit Lüftung und Papierlampe
    m.lathe("wood", [(0.50, 2.90), (0.47, 2.835), (0.44, 2.82), (0.36, 2.82), (0.335, 2.845), (0.33, 2.90)], 56)
    m.lathe("panel", [(0.34, 2.88), (0, 2.88)], 40)
    for i in range(12):
        m.bolt("steel", place(*at(math.tau * (i + 0.5) / 12, 0.40, 2.82)) @ Matrix.Rotation(-math.pi / 2, 4, "X") @ Matrix.Rotation(0, 4, "Z"), 0.012, 0.005)
    m.strut("dark", (0, 0, 2.88), (0, 0, 2.70), 0.006, 8)
    m.cylinder("wood", 0.055, 0.03, place(0, 0, 2.715), 24)
    profile = []
    rows = 22
    for i in range(rows + 1):
        a = math.pi * (0.06 + 0.88 * i / rows)
        ridge = 0.006 * (1 if i % 2 else -1)
        profile.append(((0.235 + ridge) * math.sin(a), 2.55 - (0.165 + ridge * 0.6) * math.cos(a)))
    m.lathe("lamp", profile, 40)
    for i in range(1, 8):  # Reifen der Papierlampe
        a = math.pi * (0.06 + 0.88 * i / 8)
        m.ring("sheet", 0.242 * math.sin(a), 0.0028, place(0, 0, 2.55 - 0.169 * math.cos(a)), 36, 4)
    m.ring("wood", 0.048, 0.008, place(0, 0, 2.388), 24, 8)


def round_loft(m, material, middle, steps, toward):
    """Rahmen um ein rundes Rechteck auf der Wand. Schritte: (Zugabe am Rand, Radius)."""
    width, height = 2 * HALF * ROOM, HIGH - LOW
    rows = []
    for grow, radius in steps:
        row = []
        for x, z in k.rounded(width + 2 * grow, height + 2 * grow, 0.13 + grow, 6):
            row.append(at(middle + x / ROOM, radius, (LOW + HIGH) / 2 + z))
        fine = []
        for p, q in zip(row, row[1:] + row[:1]):
            fine.append(p)
            if (q - p).length > 0.3:  # lange gerade Seiten der Wandrundung anpassen
                a0, a1 = math.atan2(p.x, p.y), math.atan2(q.x, q.y)
                fine += [at(a0 + (a1 - a0) * t / 6, radius, p.z + (q.z - p.z) * t / 6) for t in range(1, 6)]
        rows.append(fine)
    grid(m, material, rows, toward=toward, loop=True)


def room_window(m, side):
    a = WINDOW * side
    eye = at(a, 1.0, 1.5)
    round_loft(m, "wood", a, [(0.095, 2.69), (0.095, 2.605), (0.085, 2.592), (0.012, 2.592), (0.0, 2.604), (0.0, 2.68)], eye)
    round_loft(m, "panel", a, [(0.0, 2.678), (0.004, 2.93)], eye)
    round_loft(m, "dark", a, [(0.004, 2.93), (-0.028, 2.93), (-0.028, 2.96)], eye)
    for x, z in k.rounded(2 * HALF * ROOM + 0.105, HIGH - LOW + 0.105, 0.18, 1):
        m.bolt("steel", inn(a + x / ROOM, 2.593, (LOW + HIGH) / 2 + z), 0.010, 0.005)
    # Fensterbrett und Vorhänge
    slab(m, "wood", 2.47, 2.68, a - deg(13), a + deg(13), LOW - 0.115, 0.028)
    rod = [at(a + deg(d), 2.545, HIGH + 0.135) for d in range(-14, 15, 2)]
    m.tube("steel", rod, 0.009, 8, 1)
    for d in (-14, 14):
        m.sphere("wood", 0.018, place(*at(a + deg(d), 2.545, HIGH + 0.135)), 14)
        m.strut("steel", at(a + deg(d * 0.93), 2.545, HIGH + 0.135), at(a + deg(d * 0.93), 2.66, HIGH + 0.135), 0.006, 8)
    for edge in (-1, 1):
        curtain(m, a, edge)


def curtain(m, middle, edge):
    """Zur Seite gerafft, mit einem Band gehalten."""
    rows = []
    for r in range(12):
        t = r / 11
        z = HIGH + 0.125 - t * (HIGH - LOW + 0.20)
        tie = math.exp(-((t - 0.62) / 0.16) ** 2)
        width = 0.215 * (1 - 0.58 * tie) * (1 - 0.15 * t)
        row = []
        for c in range(25):
            s = c / 24
            fold = math.cos(s * math.tau * 5.0) * (0.020 - 0.008 * tie)
            x = (0.655 - width * (1 - s) * 1.0) * edge
            row.append(at(middle + x / ROOM, 2.545 - fold - 0.02 * tie, z))
        rows.append(row)
    grid(m, "ochre", rows, toward=at(middle, 0.5, 1.5))
    x = (0.655 - 0.045) * edge
    m.box("cream", (0.105, 0.075, 0.026), inn(middle + x / ROOM, 2.525, HIGH + 0.125 - 0.62 * (HIGH - LOW + 0.20)), 0.010)


def exit_door(m):
    spot = inn(0, ROOM - 0.12, 0)
    m.box("panel", (1.24, 0.07, 2.30), spot @ place(0, -0.02, 1.15), 0.012)
    for side in (-1, 1):
        m.box("upright", (0.09, 0.13, 2.22), spot @ place(0.625 * side, 0.015, 1.11), 0.012)
    m.box("wood", (1.36, 0.14, 0.10), spot @ place(0, 0.085, 2.225), 0.014)
    m.frame("grey", 1.10, 2.10, 0.10, 0.10, 0.18, spot @ place(0, 0.012, 1.06), 8)
    m.plate("panel", 0.90, 1.90, 0.06, 0.10, spot @ place(0, 0.02, 1.06), 0.014, 8)
    m.frame("dark", 0.915, 1.915, 0.022, 0.075, 0.105, spot @ place(0, 0.012, 1.06), 8)
    m.frame("panel", 0.70, 0.66, 0.045, 0.022, 0.07, spot @ place(0, 0.078, 0.50))
    m.plate("orange", 0.78, 0.075, 0.008, 0.01, spot @ place(0, 0.078, 0.915), 0.002)
    port = spot @ place(0, 0.078, 1.56) @ LYING
    m.lathe("grey", [(0.205, 0.0), (0.205, 0.028), (0.19, 0.042), (0.155, 0.04), (0.145, 0.012)], 40, port)
    m.lathe("night", [(0.15, 0.014), (0.07, 0.017), (0, 0.018)], 40, port)
    for i in range(10):
        a = math.tau * i / 10
        m.bolt("steel", spot @ place(0.178 * math.sin(a), 0.118, 1.56 + 0.178 * math.cos(a)), 0.009, 0.005)
    wheel = spot @ place(0, 0.185, 1.10) @ LYING
    m.ring("orange", 0.13, 0.015, wheel, 40, 10)
    m.lathe("steel", [(0.075, 0.0), (0.07, 0.02), (0.035, 0.03), (0.034, 0.10), (0.025, 0.118), (0, 0.12)], 28, spot @ place(0, 0.078, 1.10) @ LYING)
    for i in range(4):
        a = math.pi / 2 * i + 0.4
        m.strut("steel", wheel @ Vector((0, 0, -0.005)), wheel @ Vector((0.13 * math.sin(a), 0.13 * math.cos(a), 0)), 0.010, 8)
    for side in (-1, 1):
        m.strut("steel", spot @ Vector((0.08 * side, 0.095, 1.10)), spot @ Vector((0.42 * side, 0.095, 1.10)), 0.012, 10)
        for z in (0.38, 1.10, 1.80):
            m.box("steel", (0.08, 0.045, 0.075), spot @ place(0.445 * side, 0.105, z), 0.009)
        for z in (0.2, 0.6, 1.4, 1.95):
            m.bolt("steel", spot @ place(0.50 * side, 0.112, z), 0.012, 0.006)
    # Leuchtschild
    sign = inn(0, 2.375, 2.405) @ Matrix.Rotation(-0.12, 4, "X")
    m.box("dark", (0.50, 0.07, 0.17), sign, 0.014)
    m.plate("sign", 0.46, 0.13, 0.006, 0.012, sign @ place(0, 0.034, 0), 0.002)
    m.text("letters", "AUSGANG", 0.080, sign @ place(0, 0.041, -0.002))
    for x in (-0.18, 0.18):
        m.strut("steel", sign @ Vector((x, -0.02, 0.06)), sign @ Vector((x, -0.16, 0.10)), 0.008, 8)
    # Lichtschalter
    m.box("white", (0.075, 0.016, 0.115), inn(deg(-14.6), 2.565, 1.32), 0.006)
    m.box("cream", (0.030, 0.014, 0.05), inn(deg(-14.6), 2.557, 1.32) @ Matrix.Rotation(0.12, 4, "X"), 0.004)


def bed(m):
    spot = inn(BED, ROOM, 0)
    wall, front, length = 0.21, 1.08, 1.98
    depth = front - wall
    middle = (wall + front) / 2
    # Kasten mit Schubladen
    m.box("dark", (length - 0.08, depth - 0.08, 0.10), spot @ place(0, middle - 0.02, 0.05), 0.004, 1)
    m.box("wood", (length, depth, 0.25), spot @ place(0, middle, 0.205), 0.014)
    for x in (-0.655, 0.0, 0.655):
        m.plate("wood", 0.625, 0.195, 0.018, 0.018, spot @ place(x, front - 0.002, 0.205), 0.005)
        m.box("gap", (0.14, 0.008, 0.028), spot @ place(x, front + 0.015, 0.255), 0.004, 1)
    for x in (-1, 1):
        m.box("upright", (0.045, depth + 0.03, 0.62 if x < 0 else 0.50), spot @ place((length / 2 + 0.018) * x, middle, 0.31 if x < 0 else 0.25), 0.012)
    m.box("sheet", (length - 0.03, depth - 0.02, 0.19), spot @ place(0, middle, 0.415), 0.05, 4)
    # Ablage zwischen Matratze und Wand
    outline = []
    for i in range(13):
        x = -0.98 + 1.96 * i / 12
        outline.append((x, -(ROOM - math.sqrt(2.655 ** 2 - x * x))))
    m.extrude("wood", outline + [(0.98, -wall - 0.015), (-0.98, -wall - 0.015)], 0.03, spot @ place(0, 0, 0.50) @ FACE_UP, 0.005)
    # Decke
    rows = []
    x0, x1 = -0.36, length / 2 - 0.02
    path = [(wall + 0.02, 0.512), (wall + 0.10, 0.545), (middle - 0.1, 0.56), (middle + 0.15, 0.558), (front - 0.10, 0.548), (front - 0.03, 0.525), (front + 0.022, 0.475), (front + 0.040, 0.40), (front + 0.040, 0.30), (front + 0.036, 0.23)]
    fine = []
    for i in range(len(path) - 1):
        for t in range(3):
            w = t / 3
            fine.append((path[i][0] * (1 - w) + path[i + 1][0] * w, path[i][1] * (1 - w) + path[i + 1][1] * w))
    fine.append(path[-1])
    count = 40
    for i in range(count + 1):
        x = x0 + (x1 - x0) * i / count
        row = []
        for n, (y, z) in enumerate(fine):
            hang = smooth(y, front - 0.06, front + 0.03)
            p = Vector((x * 2.2, y * 3.0, 0.3))
            wave = noise.noise(p * 1.6) * 0.030 + abs(noise.noise(p * 2.9 + Vector((3, 1, 0)))) * 0.028
            fold = math.sin(x * 17 + noise.noise(Vector((x * 3, 0, 5))) * 4) * 0.016 * hang * smooth(0.5 - z, 0.0, 0.25)
            end = smooth(x, x1 - 0.10, x1)
            lift = 0.016 * smooth(x0 + 0.10 - x, 0.0, 0.1)
            drop = noise.noise(Vector((x * 2.5, 9, 0))) * 0.03 * (n == len(fine) - 1)
            row.append(spot @ Vector((x, y + (wave * 0.5 + fold) * hang, z + wave * (1 - hang) * (1 - end) - 0.045 * end * (1 - hang) + lift + drop)))
        rows.append(row)
    grid(m, "blanket", rows, away=spot @ Vector((0.3, middle, 0.2)))
    # umgeschlagener Rand, darunter das Laken
    fold_rows = []
    for x, up in ((x0 + 0.20, 0.004), (x0 + 0.18, 0.022), (x0 + 0.02, 0.032), (x0 - 0.03, 0.022), (x0 - 0.035, 0.0), (x0 + 0.0, -0.03)):
        row = []
        for y, z in fine:
            hang = smooth(y, front - 0.06, front + 0.03)
            p = Vector((x * 2.2, y * 3.0, 0.3))
            wave = noise.noise(p * 1.6) * 0.030 + abs(noise.noise(p * 2.9 + Vector((3, 1, 0)))) * 0.028
            row.append(spot @ Vector((x, y + (up + 0.012) * hang, z + wave * (1 - hang) + (up + 0.014) * (1 - hang))))
        fold_rows.append(row)
    grid(m, "sheet", fold_rows, away=spot @ Vector((0.0, middle, 0.2)))
    # Kissen
    cushion(m, "sheet", (0.44, 0.70, 0.20), spot @ place(-0.72, middle, 0.595) @ Matrix.Rotation(0.16, 4, "Y"), 0.5, 2, 0.016, 26, 13)
    cushion(m, "ochre", (0.15, 0.40, 0.38), spot @ place(-0.80, middle - 0.05, 0.80) @ Matrix.Rotation(-0.42, 4, "Y") @ turn_z(0.06), 0.42, 5, 0.012, 22, 12)
    # Wolldecke am Fußende
    rows = []
    for i in range(11):
        x = 0.50 + 0.34 * i / 10
        edge = 0.014 if 0 < i < 10 else -0.012
        rows.append([])
        for y, z in fine[:-1]:
            hang = smooth(y, front - 0.06, front + 0.03)
            p = Vector((x * 2.2, y * 3.0, 0.3))
            wave = noise.noise(p * 1.6) * 0.030 + abs(noise.noise(p * 2.9 + Vector((3, 1, 0)))) * 0.028
            up = edge + 0.012 * abs(math.sin(i * 1.3 + y * 2)) + 0.020
            rows[-1].append(spot @ Vector((x + 0.02 * math.sin(y * 5), y + up * hang, z + wave * (1 - hang) + up * (1 - hang))))
    grid(m, "knit", rows, away=spot @ Vector((0.6, middle, 0.2)))
    for i in range(16):  # Fransen
        p = spot @ Vector((0.505 + 0.33 * i / 15, front + 0.072, 0.27))
        m.strut("knit", p, p + Vector((0, 0, -0.06)) + spot.to_3x3() @ Vector((0.006 * math.sin(i * 4), -0.004, 0)), 0.0045, 5, 0.001)
    bed_wall(m)


def bed_wall(m):
    # Regal mit Büchern
    slab(m, "wood", 2.44, 2.68, deg(-105), deg(-79), 1.30, 0.028)
    for a in (-102, -82):
        m.box("steel", (0.022, 0.18, 0.012), inn(deg(a), 2.57, 1.294), 0.003, 1)
        m.box("steel", (0.022, 0.012, 0.11), inn(deg(a), 2.655, 1.245), 0.003, 1)
    rng = random.Random(8)
    a = deg(-80.2)
    for i in range(13):
        wide, high = rng.uniform(0.020, 0.044), rng.uniform(0.155, 0.225)
        a -= wide / 2 / 2.55
        lean = 0.0 if i < 12 else -0.20
        name = ("teal", "cream", "red", "ochre", "blue", "sage", "cream", "teal", "orange", "blue", "red", "sage", "ochre")[i]
        s = inn(a + (0.015 if lean else 0), 2.565, 1.329 + high / 2) @ Matrix.Rotation(lean, 4, "Y")
        m.box(name, (wide, 0.135, high), s, 0.0035, 1)
        if i % 3 != 1:
            m.box("cream" if name != "cream" else "red", (wide * 0.8, 0.002, 0.012), s @ place(0, 0.068, high * 0.28), 0)
            m.box("cream" if name != "cream" else "red", (wide * 0.8, 0.002, 0.005), s @ place(0, 0.068, high * 0.20), 0)
        a -= (wide / 2 + 0.0015) / 2.55
    potted(m, place(*at(deg(-96.0), 2.55, 1.328)), 0.8, 7)
    picture(m, inn(deg(-102.2), 2.565, 1.415) @ Matrix.Rotation(0.12, 4, "X"), 0.17, 0.13, "earth")
    # Bilder und Gitarre
    picture(m, inn(deg(-85.5), 2.585, 1.80) @ Matrix.Rotation(-0.06, 4, "X"), 0.34, 0.26, "hills")
    picture(m, inn(deg(-95.5), 2.585, 1.79) @ Matrix.Rotation(-0.06, 4, "X"), 0.20, 0.26, "beach")
    guitar(m, inn(deg(-119.5), 2.60, 1.44) @ Matrix.Rotation(-0.04, 4, "X") @ Matrix.Rotation(0.05, 4, "Y"))
    # Lichterkette in Bögen
    spans = [-46, -61, -75.2, -90, -105, -120, -135, -150]
    for a0, a1 in zip(spans, spans[1:]):
        points = []
        for i in range(9):
            t = i / 8
            z = 2.17 - 0.12 * (1 - (2 * t - 1) ** 2)
            points.append(at(deg(a0 + (a1 - a0) * t), LINING.r_at(z) - 0.085, z))
        m.tube("dark", points, 0.003, 5, 1)
        for i in (1, 3, 5, 7):
            p = points[i]
            m.cylinder("dark", 0.007, 0.018, place(p.x, p.y, p.z - 0.010), 8, 0.002)
            m.sphere("bulb", 0.0165, place(p.x, p.y, p.z - 0.034), 10, 1.25)


def picture(m, spot, width, height, motif):
    m.frame("upright" if motif != "beach" else "dark", width + 0.045, height + 0.045, 0.026, 0.020, 0.006, spot, 2)
    m.box("white", (width, 0.006, height), spot @ place(0, 0.006, 0), 0, 1)
    w, h = width * 0.84, height * 0.80
    y = 0.0095

    def flat(name, outline, level):
        m.extrude(name, outline, 0.0008, spot @ place(0, y + 0.0008 * level, 0), 0)

    box = [(w / 2, h / 2), (-w / 2, h / 2), (-w / 2, -h / 2), (w / 2, -h / 2)]
    if motif == "earth":
        flat("night", box, 0)
        r = h * 0.36
        flat("skyblue", [(r * math.cos(t * math.tau / 28), r * math.sin(t * math.tau / 28)) for t in range(28)], 1)
        for cx, cz, s, seed in ((-0.25, 0.3, 0.42, 1), (0.30, -0.2, 0.38, 2), (-0.2, -0.45, 0.26, 3)):
            flat("meadow", [(r * (cx + s * (0.8 + 0.35 * math.sin(t * 2.3 + seed)) * math.cos(t * math.tau / 14)), r * (cz + s * (0.7 + 0.3 * math.cos(t * 1.7 + seed)) * math.sin(t * math.tau / 14))) for t in range(14)], 2)
    elif motif == "hills":
        flat("skyblue", box, 0)
        for level, (name, base, amp, f) in enumerate((("blue", 0.10, 0.10, 7.0), ("sage", -0.08, 0.09, 9.0), ("meadow", -0.24, 0.05, 12.0))):
            line = [(w * (0.5 - i / 24), h * (base + amp * math.sin(f * i / 24 + level * 2) + 0.03 * math.sin(i * 1.9))) for i in range(25)]
            flat(name, line + [(-w / 2, -h / 2), (w / 2, -h / 2)], level + 1)
        flat("cream", [(w * 0.24 + h * 0.09 * math.cos(t * math.tau / 20), h * 0.33 + h * 0.09 * math.sin(t * math.tau / 20)) for t in range(20)], 1)
    else:
        flat("ochre", box, 0)
        flat("orange", [(h * 0.17 * math.cos(t * math.tau / 24), h * 0.06 + h * 0.17 * math.sin(t * math.tau / 24)) for t in range(24)], 1)
        flat("teal", [(w / 2, h * 0.02), (-w / 2, h * 0.02), (-w / 2, -h / 2), (w / 2, -h / 2)], 2)
        flat("cream", [(w / 2, -h * 0.30), (0, -h * 0.24), (-w / 2, -h * 0.36), (-w / 2, -h / 2), (w / 2, -h / 2)], 3)


def guitar(m, spot):
    outline = []
    for i in range(48):
        t = math.tau * i / 48
        z = -math.cos(t) * 0.235
        w = (0.152 if z < 0 else 0.118) * math.sqrt(max(1 - (z / 0.235) ** 2, 0)) ** 0.62
        w *= 1 - 0.27 * math.exp(-((z - 0.035) / 0.062) ** 2)
        outline.append((math.copysign(w, math.sin(t)), z - 0.24))
    clean = []
    for p in outline:
        if not clean or (Vector(p) - Vector(clean[-1])).length > 0.004:
            clean.append(p)
    m.extrude("upright", clean, 0.075, spot @ place(0, 0.0, 0), 0.0)
    m.extrude("guitar", [(x * 0.985, (z + 0.24) * 0.988 - 0.24) for x, z in clean], 0.006, spot @ place(0, 0.074, 0), 0.003)
    m.cylinder("cream", 0.050, 0.003, spot @ place(0, 0.0805, -0.145) @ LYING, 32, 0)
    m.cylinder("gap", 0.042, 0.004, spot @ place(0, 0.0815, -0.145) @ LYING, 32, 0)
    m.box("dark", (0.11, 0.012, 0.022), spot @ place(0, 0.085, -0.335), 0.003)
    m.box("upright", (0.048, 0.030, 0.46), spot @ place(0, 0.068, 0.135), 0.008)
    m.box("dark", (0.050, 0.008, 0.50), spot @ place(0, 0.086, 0.115), 0.002, 1)
    for i in range(12):
        m.box("steel", (0.048, 0.003, 0.002), spot @ place(0, 0.091, 0.345 - 0.36 * (1 - 0.944 ** (i * 1.4))), 0, 1)
    m.box("guitar", (0.070, 0.020, 0.135), spot @ place(0, 0.062, 0.425) @ Matrix.Rotation(0.15, 4, "X"), 0.006)
    for i in range(6):
        x = -0.018 + 0.0072 * i
        m.strut("steel", spot @ Vector((x * 1.4, 0.093, -0.335)), spot @ Vector((x, 0.092, 0.362)), 0.0011, 4, 0)
        side = -1 if i < 3 else 1
        m.cylinder("white", 0.007, 0.022, spot @ place(0.045 * side, 0.060, 0.39 + 0.035 * (i % 3)) @ Matrix.Rotation(math.pi / 2, 4, "Y"), 8, 0.002)
    m.strut("wood", spot @ Vector((0, -0.02, 0.36)), spot @ Vector((0, 0.09, 0.375)), 0.012, 10)


def leaf(m, material, turn, length, width, bend, columns=2, rows=4, ruffle=0.0, seed=0.0):
    """Blatt entlang +y, von beiden Seiten sichtbar."""
    bm = bmesh.new()
    lines = []
    for n in range(rows + 1):
        t = n / rows
        half = width / 2 * math.sin(math.pi * min(0.10 + t * 0.86, 1.0)) ** 0.75
        line = []
        for c in range(columns + 1):
            s = 2 * c / columns - 1
            wave = ruffle * math.sin(seed + n * 2.4 + c * 2.1) * (abs(s) + 0.3 * t)
            line.append(bm.verts.new((s * half, length * t * math.cos(bend * t * 0.7), length * t * math.sin(bend) * (1 - 0.55 * t) + abs(s) * half * 0.35 + wave)))
        lines.append(line)
    for p, q in zip(lines, lines[1:]):
        for c in range(columns):
            bm.faces.new((p[c], p[c + 1], q[c + 1], q[c]))
    back = bm.copy()
    bmesh.ops.reverse_faces(back, faces=back.faces)
    m.add(material, bm, turn)
    m.add(material, back, turn @ place(0, 0, -0.0008))


def lettuce(m, spot, size, seed, name="salad"):
    rng = random.Random(seed)
    for ring, (count, lean, length) in enumerate(((6, 0.35, 1.0), (5, 0.85, 0.85), (4, 1.25, 0.6))):
        for i in range(count):
            a = math.tau * (i + 0.5 * ring) / count + rng.uniform(-0.2, 0.2)
            turn = spot @ turn_z(a) @ Matrix.Rotation(lean * 0.55, 4, "X")
            leaf(m, name, turn, size * length, size * length * 0.95, lean * 0.8, 3, 3, size * 0.09, rng.uniform(0, 6))


def potted(m, spot, size, seed, pot="orange", name="herb"):
    s = size
    m.lathe(pot, [(0, 0), (0.048 * s, 0), (0.052 * s, 0.005 * s), (0.068 * s, 0.10 * s), (0.072 * s, 0.105 * s), (0.066 * s, 0.106 * s), (0.060 * s, 0.09 * s), (0, 0.09 * s)], 24, spot)
    rng = random.Random(seed)
    for i in range(16):
        a = i * 2.4 + rng.uniform(-0.3, 0.3)
        lean = rng.uniform(0.25, 1.2)
        high = 0.10 + rng.uniform(0.02, 0.13)
        base = Vector((0.010 * math.sin(a), 0.010 * math.cos(a), 0.088)) * s
        tip = Vector((0.05 * lean * math.sin(a), 0.05 * lean * math.cos(a), high + 0.04)) * s
        m.strut(name, spot @ base, spot @ tip, 0.0018, 4, 0)
        leaf(m, name, spot @ place(*tip) @ turn_z(-a) @ Matrix.Rotation(rng.uniform(-0.2, 0.7), 4, "X"), 0.075 * s, 0.05 * s, 0.4, 2, 4)


def nightstand(m):
    a = deg(-61.5)
    spot = inn(a, ROOM, 0)
    m.box("wood", (0.44, 0.40, 0.46), spot @ place(0, 0.27, 0.27), 0.014)
    m.box("top", (0.47, 0.43, 0.026), spot @ place(0, 0.275, 0.512), 0.008)
    for z in (0.16, 0.37):
        m.plate("panel", 0.385, 0.185, 0.014, 0.015, spot @ place(0, 0.468, z), 0.004)
        m.sphere("upright", 0.016, spot @ place(0, 0.496, z), 14)
    lamp = spot @ place(0.02, 0.22, 0.525)
    m.lathe("teal", [(0, 0), (0.055, 0), (0.060, 0.008), (0.050, 0.02), (0.064, 0.06), (0.060, 0.10), (0.030, 0.14), (0.014, 0.155), (0.012, 0.20), (0, 0.20)], 32, lamp)
    m.lathe("shade", [(0.108, 0.175), (0.075, 0.335)], 36, lamp)
    face_out(m, lamp @ Vector((0, 0, 0.25)))
    m.lathe("shade", [(0.0745, 0.334), (0, 0.334)], 36, lamp)
    face_out(m, lamp @ Vector((0, 0, 0.0)))
    m.ring("cream", 0.108, 0.003, lamp @ place(0, 0, 0.175), 36, 6)
    m.ring("cream", 0.0755, 0.003, lamp @ place(0, 0, 0.335), 36, 6)
    clock = spot @ place(-0.14, 0.33, 0.525) @ turn_z(-0.25)
    m.box("dark", (0.115, 0.05, 0.062), clock @ place(0, 0, 0.032), 0.010)
    m.text("led_amber", "19:46", 0.034, clock @ place(0, 0.0255, 0.032), depth=0.0006)
    m.box("blue", (0.15, 0.105, 0.022), spot @ place(0.12, 0.405, 0.537) @ turn_z(0.3), 0.003, 1)
    m.box("cream", (0.14, 0.098, 0.016), spot @ place(0.12, 0.402, 0.556) @ turn_z(0.05), 0.003, 1)
    mug(m, spot @ place(-0.02, 0.41, 0.525), "cream")
    picture(m, inn(deg(-60), 2.592, 1.47) @ Matrix.Rotation(-0.02, 4, "X"), 0.26, 0.34, "beach")


def face_out(m, middle):
    for f in m.parts[-1][1].faces:
        f.normal_update()
        if f.normal.dot(f.calc_center_median() - middle) < 0:
            f.normal_flip()


def mug(m, spot, name):
    m.lathe(name, [(0, 0), (0.034, 0), (0.038, 0.006), (0.039, 0.085), (0.036, 0.087), (0.034, 0.012), (0, 0.010)], 24, spot)
    m.lathe("dark", [(0.0345, 0.068), (0, 0.068)], 20, spot)
    m.tube(name, [spot @ Vector(p) for p in ((-0.036, 0, 0.072), (-0.062, 0, 0.066), (-0.062, 0, 0.030), (-0.036, 0, 0.020))], 0.005, 8, 4)


def jar(m, spot, fill, r=0.036, h=0.10):
    m.lathe(fill, [(0, 0), (r * 0.93, 0), (r, 0.006), (r, h * 0.82), (r * 0.9, h * 0.90)], 20, spot)
    m.cylinder("upright", r * 0.98, h * 0.16, spot @ place(0, 0, h * 0.97), 20, 0.004)
    m.lathe("cream", [(r + 0.0008, h * 0.25), (r + 0.0008, h * 0.62)], 10, spot, -0.9, 1.8)
    face_out(m, spot @ Vector((0, 0, h * 0.4)))


def carton(m, spot, name, text, size):
    w, d, h = size
    m.box(name, size, spot @ place(0, 0, h / 2), 0.004, 1)
    m.box("cream" if name != "cream" else "teal", (w * 0.86, 0.002, h * 0.34), spot @ place(0, d / 2, h * 0.62), 0, 1)
    m.text("print" if name != "cream" else "white", text, min(0.032, w * 1.15 / len(text)), spot @ place(0, d / 2 + 0.0002, h * 0.62), depth=0.0014)


def kitchen(m):
    lo, hi = deg(49), deg(111)
    m.curved_plate("dark", 2.24, 0.0, 0.10, lo + 0.01, hi - 0.01, 0.01, columns=24, inward=True)
    slab(m, "wood", 2.17, 2.68, lo + 0.004, hi - 0.004, 0.10, 0.775, 0.0, 24)
    slab(m, "top", 2.10, 2.69, lo - 0.006, hi + 0.006, 0.875, 0.042, 0.009, 28)
    grid(m, "gap", [[at(lo + (hi - lo) * i / 16, 2.168, z) for i in range(17)] for z in (0.09, 0.878)], toward=Vector((0, 0, 0.5)))
    doors = 5
    for i in range(doors):
        a, b = lo + (hi - lo) * i / doors + 0.005, lo + (hi - lo) * (i + 1) / doors - 0.005
        parts = ((0.115, 0.375), (0.385, 0.625), (0.635, 0.86)) if i == 2 else ((0.115, 0.86),)
        for z0, z1 in parts:
            m.curved_plate("green", 2.17, z0, z1, a, b, 0.022, columns=6, bevel=0.005, inward=True)
            c = (a + b) / 2
            if i != 2:
                c = b - 0.035 if i % 2 == 0 else a + 0.035
                m.tube("steel", [at(c, r, z) for r, z in ((2.15, 0.66), (2.115, 0.665), (2.115, 0.795), (2.15, 0.80))], 0.006, 8, 3)
            else:
                m.tube("steel", [at(c + d, r, z1 - 0.055) for d, r in ((-0.036, 2.15), (-0.035, 2.115), (0.035, 2.115), (0.036, 2.15))], 0.006, 8, 3)
    # Fliesenspiegel
    for r in range(3):
        for i in range(22):
            a0 = lo + (hi - lo) * i / 22
            m.curved_plate(("cream", "white", "cream", "white", "teal")[(i * 7 + r * 3) % 5], 2.650, 0.972 + 0.125 * r, 1.090 + 0.125 * r, a0 + 0.0015, a0 + (hi - lo) / 22 - 0.0015, 0.022, columns=1, bevel=0.004, inward=True)
    # Spüle mit Hahn
    sink = place(*at(deg(63), 2.36, 0.917))
    m.lathe("white", [(0.13, 0), (0.175, 0.05), (0.185, 0.085), (0.178, 0.088), (0.165, 0.05), (0.12, 0.014), (0, 0.012)], 40, sink)
    m.cylinder("steel", 0.020, 0.006, sink @ place(0, 0, 0.014), 16)
    tap = inn(deg(63), 2.60, 0.917)
    m.tube("steel", [tap @ Vector(p) for p in ((0, 0, 0), (0, 0, 0.24), (0, 0.04, 0.295), (0, 0.11, 0.295), (0, 0.15, 0.25), (0, 0.15, 0.225))], 0.011, 12, 6)
    m.cylinder("steel", 0.022, 0.03, tap @ place(0, 0, 0.015), 20)
    m.strut("steel", tap @ Vector((0.0, 0.0, 0.09)), tap @ Vector((-0.07, 0.01, 0.115)), 0.007, 8)
    # Kochfeld, Kessel, Topf
    hob = inn(deg(89), 2.36, 0.918)
    m.plate("stove", 0.54, 0.34, 0.010, 0.02, hob @ FACE_UP, 0.003)
    for x in (-0.135, 0.135):
        m.ring("grey", 0.088, 0.0016, hob @ place(x, 0, 0.0105), 32, 6)
    kettle = hob @ place(0.135, 0.0, 0.0115) @ turn_z(0.7)
    m.lathe("orange", [(0, 0), (0.088, 0), (0.097, 0.012), (0.094, 0.06), (0.070, 0.115), (0.045, 0.132), (0.044, 0.138), (0.020, 0.148), (0, 0.150)], 36, kettle)
    m.sphere("upright", 0.013, kettle @ place(0, 0, 0.158), 14)
    m.tube("orange", [kettle @ Vector(p) for p in ((0.080, 0, 0.055), (0.115, 0, 0.085), (0.135, 0, 0.125), (0.150, 0, 0.130))], 0.012, 12, 5)
    m.tube("steel", [kettle @ Vector(p) for p in ((-0.070, 0, 0.115), (-0.085, 0, 0.17), (-0.03, 0, 0.215), (0.03, 0, 0.215), (0.060, 0, 0.175), (0.055, 0, 0.125))], 0.006, 8, 5)
    pot = hob @ place(-0.135, 0.0, 0.0115)
    m.lathe("steel", [(0, 0), (0.085, 0), (0.092, 0.006), (0.092, 0.105), (0.095, 0.108), (0.088, 0.108), (0.087, 0.012), (0, 0.010)], 36, pot)
    m.lathe("tomato", [(0.0875, 0.075), (0.05, 0.078), (0, 0.077)], 28, pot)
    m.strut("upright", pot @ Vector((0.02, 0.01, 0.05)), pot @ Vector((-0.10, 0.03, 0.21)), 0.007, 8)
    for x in (-1, 1):
        m.tube("steel", [pot @ Vector((0.090 * x, y, z)) for y, z in ((-0.03, 0.085),)] + [pot @ Vector((0.118 * x, -0.02, 0.088)), pot @ Vector((0.118 * x, 0.02, 0.088)), pot @ Vector((0.090 * x, 0.03, 0.085))], 0.005, 7, 4)
    # Schneidebrett mit Tomaten
    board = inn(deg(76), 2.33, 0.917) @ turn_z(0.12)
    m.plate("upright", 0.30, 0.20, 0.018, 0.02, board @ FACE_UP, 0.004)
    for x, y in ((0.06, 0.03), (0.10, -0.03)):
        tomato(m, board @ place(x, y, 0.045), 0.031)
    for i in range(3):
        m.cylinder("tomato", 0.028, 0.006, board @ place(-0.02 - 0.022 * i, -0.02 + 0.01 * i, 0.024 + 0.003 * i) @ Matrix.Rotation(0.15, 4, "Y"), 16, 0.002)
    m.box("steel", (0.15, 0.024, 0.002), board @ place(-0.03, 0.055, 0.0195), 0, 1)
    m.box("dark", (0.09, 0.020, 0.012), board @ place(0.09, 0.075, 0.024) @ turn_z(0.0), 0.004)
    # Gewürze auf der Arbeitsplatte
    for i, (name, h) in enumerate((("ochre", 0.12), ("herb", 0.12), ("red", 0.12), ("cream", 0.16), ("wood", 0.18))):
        jar(m, inn(deg(98.5 + 2.4 * i), 2.52 + 0.02 * (i % 2), 0.917), name, 0.040 + 0.006 * (i > 2), h)
    for i in range(5):  # Kochlöffel im Becher
        if i == 0:
            m.lathe("teal", [(0, 0), (0.045, 0), (0.050, 0.13), (0.045, 0.13), (0.042, 0.02), (0, 0.02)], 24, place(*at(deg(108.2), 2.34, 0.917)))
        else:
            b = at(deg(108.2), 2.34, 0.93)
            t = b + Vector((0.05 * math.sin(i * 1.7), 0.05 * math.cos(i * 1.7), 0.24 + 0.02 * i))
            m.strut("upright" if i % 2 else "steel", b, t, 0.005, 7)
            m.sphere("upright" if i % 2 else "steel", 0.018, place(*t) @ Matrix.Diagonal((1, 1, 1.4, 1)), 10)
    # Regale
    for z in (1.40, 1.72):
        slab(m, "wood", 2.40, 2.68, deg(51), deg(109), z, 0.028, steps=24)
        for a in (52.5, 74, 87, 107.5):
            m.box("steel", (0.020, 0.012, 0.13), inn(deg(a), 2.655 if z < 1.6 else 2.63, z - 0.065), 0.003, 1)
            m.strut("steel", at(deg(a), 2.645 if z < 1.6 else 2.62, z - 0.12), at(deg(a), 2.45, z - 0.004), 0.006, 7)
    m.curved_plate("strip", 2.57, 1.386, 1.3995, deg(53), deg(107), 0.030, columns=24, bevel=0.003, inward=True)
    rows = {1.428: (("NUDELN", "ochre", (0.11, 0.14, 0.23)), ("REIS", "cream", (0.10, 0.14, 0.20)), ("BOHNEN", "sage", (0.12, 0.14, 0.18)), None,
                    ("KAFFEE", "red", (0.11, 0.13, 0.21)), ("TEE", "teal", (0.09, 0.12, 0.13)), ("HAFER", "blue", (0.12, 0.14, 0.23)), ("SALZ", "cream", (0.07, 0.10, 0.12)), None, None, ("ZUCKER", "teal", (0.11, 0.13, 0.16)), None),
            1.748: (None, ("MEHL", "cream", (0.13, 0.14, 0.19)), ("SUPPE", "orange", (0.12, 0.14, 0.15)), ("LINSEN", "ochre", (0.11, 0.14, 0.20)), None, None,
                    ("KEKSE", "red", (0.13, 0.13, 0.14)), ("MILCH", "blue", (0.09, 0.12, 0.20)), ("NUDELN", "ochre", (0.11, 0.14, 0.22)), None, ("MAIS", "sage", (0.11, 0.14, 0.17)), ("KAKAO", "red", (0.10, 0.13, 0.20)))}
    rng = random.Random(3)
    for z, items in rows.items():
        a = deg(54.5)
        for i, item in enumerate(items):
            if item:
                text, name, size = item
                carton(m, inn(a + size[0] / 2 / 2.5, 2.55, z) @ turn_z(rng.uniform(-0.1, 0.1)), name, text, size)
                a += (size[0] + 0.034) / 2.5
            elif i % 2:
                for n in range(2):
                    jar(m, inn(a + 0.02, 2.55 - 0.07 * n + 0.02, z), ("tomato", "ochre")[n], 0.040, 0.13)
                    a += 0.022
                a += 0.022
            else:
                for n in range(3):  # Schalen
                    m.lathe(("teal", "cream", "orange")[n], [(0.035, 0.022 * n), (0.062, 0.022 * n + 0.028), (0.068, 0.022 * n + 0.05), (0.063, 0.022 * n + 0.05), (0.035, 0.022 * n + 0.01), (0, 0.022 * n + 0.01)], 24, inn(a + 0.030, 2.53, z))
                a += 0.066
    for i, name in enumerate(("cream", "orange", "teal", "blue")):  # Becher am Haken
        p = at(deg(91.5 + 3.4 * i), 2.435, 1.345)
        m.tube("steel", [p + Vector((0, 0, 0.055)), p + Vector((0, 0, 0.025)), p + Vector((0.008, 0, 0.012)), p + Vector((0, 0, 0.002))], 0.003, 6, 3)
        mug(m, place(*p) @ turn_z(-deg(91.5 + 3.4 * i)) @ Matrix.Rotation(math.pi / 2, 4, "Y") @ place(0.062, 0, -0.045), name)
    # Geschirrtuch
    rows = []
    for r in range(9):
        z = 0.80 - 0.034 * r
        rows.append([at(deg(67.6) + (c / 14 - 0.5) * 0.105, 2.112 - 0.006 - 0.007 * math.cos(c * 1.35) * (0.4 + r / 9), z + 0.004 * math.sin(c)) for c in range(15)])
    grid(m, "cream", rows, toward=at(deg(67.6), 1.0, 0.8))
    m.box("red", (0.215, 0.018, 0.014), inn(deg(67.6), 2.106, 0.585), 0.002, 1)
    m.box("red", (0.215, 0.018, 0.006), inn(deg(67.6), 2.106, 0.608), 0.002, 1)


def tomato(m, spot, r, name="tomato"):
    m.sphere(name, r, spot, 12, 0.86)
    for i in range(5):
        leaf(m, "herb", spot @ place(0, 0, r * 0.80) @ turn_z(math.tau * i / 5), r * 0.75, r * 0.3, 0.1, 1, 2)


def water_tank(m):
    tank = inn(deg(121.5), 2.36, 0)
    m.cylinder("dark", 0.20, 0.10, tank @ place(0, 0, 0.05), 36)
    m.lathe("tank", [(0, 0.10), (0.17, 0.10), (0.225, 0.13), (0.24, 0.18), (0.24, 1.38), (0.225, 1.44), (0.15, 1.485), (0.06, 1.50), (0, 1.50)], 48, tank)
    for z in (0.30, 1.26):
        m.lathe("steel", [(0.241, z - 0.022), (0.249, z - 0.019), (0.249, z + 0.019), (0.241, z + 0.022)], 48, tank)
    m.lathe("white", [(0.2415, 0.86), (0.2415, 1.06)], 48, tank)
    m.text("print", "WASSER", 0.098, tank @ place(0, 0, 0.958), radius=0.2425, depth=0.001)
    # Schauglas
    for z in (0.44, 0.78):
        m.cylinder("steel", 0.020, 0.035, tank @ place(0.115, 0.232, z), 14)
    m.cylinder("water", 0.011, 0.22, tank @ place(0.115, 0.232, 0.56), 12, 0)
    m.cylinder("white", 0.011, 0.10, tank @ place(0.115, 0.232, 0.71), 12, 0)
    # Zapfhahn, darunter ein Becher
    m.strut("steel", tank @ Vector((-0.03, 0.22, 0.52)), tank @ Vector((-0.03, 0.325, 0.52)), 0.016, 14)
    m.strut("steel", tank @ Vector((-0.03, 0.31, 0.525)), tank @ Vector((-0.03, 0.31, 0.46)), 0.012, 12)
    m.box("blue", (0.075, 0.018, 0.016), tank @ place(-0.03, 0.285, 0.553), 0.005)
    m.cylinder("steel", 0.045, 0.05, tank @ place(0, 0, 1.51), 24)
    m.tube("steel", [tank @ Vector(p) for p in ((0, 0, 1.52), (0, 0, 1.70), (0, -0.04, 1.77), (0, -0.16, 1.80), (0, -0.30, 1.81))], 0.017, 12, 6)
    gauge = tank @ place(0, 0.055, 1.60) @ LYING
    m.strut("steel", tank @ Vector((0, 0, 1.60)), tank @ Vector((0, 0.05, 1.60)), 0.012, 10)
    m.cylinder("steel", 0.040, 0.026, gauge, 28, 0.004)
    m.cylinder("white", 0.034, 0.003, gauge @ place(0, 0, 0.014), 28, 0)
    m.box("red", (0.003, 0.026, 0.001), gauge @ place(-0.006, 0.008, 0.0165) @ turn_z(0.7), 0)


def plant_rack(m):
    spot = inn(deg(143), ROOM, 0)
    w, y0, y1 = 0.96, 0.10, 0.52
    middle, depth = (y0 + y1) / 2, y1 - y0
    for x in (-w / 2, w / 2):
        for y in (y0 + 0.02, y1):
            m.box("upright", (0.036, 0.036, 2.00), spot @ place(x, y, 1.00), 0.007)
        for z in (0.24, 0.86, 1.80):
            m.box("wood", (0.028, depth, 0.05), spot @ place(x, middle, z), 0.006)
    levels = (0.27, 0.89, 1.83)
    for n, z in enumerate(levels):
        m.box("wood", (w - 0.02, depth + 0.01, 0.024), spot @ place(0, middle, z), 0.006)
        if n < 2:
            top = levels[n + 1] - 0.012
            m.box("grey", (w - 0.12, 0.12, 0.026), spot @ place(0, middle, top - 0.013), 0.006)
            m.box("grow", (w - 0.16, 0.075, 0.008), spot @ place(0, middle, top - 0.029), 0.002, 1)
    # Unten Salat in einer Wanne
    m.frame("white", w - 0.08, depth - 0.02, 0.018, 0.12, 0.03, spot @ place(0, middle, 0.283) @ FACE_UP)
    m.box("soil", (w - 0.11, depth - 0.05, 0.02), spot @ place(0, middle, 0.375), 0.004, 1)
    for i in range(4):
        for j in range(2):
            if j == 0 and i in (0, 3):
                continue
            lettuce(m, spot @ place(-0.32 + 0.213 * i + 0.05 * j, middle - 0.08 + 0.17 * j, 0.385), 0.135 + 0.02 * ((i * 3 + j) % 3) / 2, i * 2 + j, "salad" if (i + j) % 3 else "leaf")
    # In der Mitte Tomaten an Schnüren
    for i in range(3):
        x = -0.31 + 0.31 * i
        pot = spot @ place(x, middle, 0.902)
        m.lathe("orange", [(0.075, 0), (0.082, 0.006), (0.105, 0.135), (0.110, 0.145), (0.100, 0.146), (0.094, 0.125), (0, 0.125)], 28, pot)
        m.lathe("soil", [(0.095, 0.128), (0, 0.130)], 20, pot)
        rng = random.Random(20 + i)
        stem = [Vector((0.02 * math.sin(s * 1.4 + i), 0.02 * math.cos(s * 1.7 + i), 0.12 + 0.105 * s)) for s in range(7)]
        m.tube("leaf", [pot @ p for p in stem], 0.0055, 6, 3)
        m.strut("cream", pot @ Vector((0, 0, 0.13)), pot @ Vector((0, 0, 0.87)), 0.0018, 4, 0)
        for s in range(9):
            p = stem[1 + s * 5 // 8]
            a = s * 2.4 + i
            reach = rng.uniform(0.11, 0.155)
            tip = p + Vector((reach * math.sin(a), min(reach * math.cos(a), 0.15), rng.uniform(0.0, 0.05)))
            m.strut("leaf", pot @ p, pot @ tip, 0.0024, 4, 0)
            way = -math.atan2((tip - p).x, (tip - p).y)
            for q, turn, size in ((1.0, 0, 1.0), (0.80, 0.95, 0.8), (0.80, -0.95, 0.8), (0.5, 1.1, 0.6), (0.5, -1.1, 0.6)):
                leaf(m, "herb" if s % 3 else "leaf", pot @ place(*p.lerp(tip, q)) @ turn_z(way + turn) @ Matrix.Rotation(rng.uniform(-1.0, -0.3), 4, "X"), 0.105 * size, 0.070 * size, 0.2, 2, 3)
        for s in range(6):
            a, z = s * 2.1 + i * 0.7, 0.26 + 0.085 * s
            front = Vector((0.062 * math.sin(a), 0.035 + 0.04 * abs(math.cos(a)), z))
            m.strut("leaf", pot @ (front + Vector((0, -0.02, 0.05))), pot @ (front + Vector((0, 0, 0.02))), 0.002, 4, 0)
            tomato(m, pot @ place(*front), rng.uniform(0.023, 0.030), "tomato" if s < 4 else "unripe")
    # Oben Kräuter, die herunterhängen
    for i in range(3):
        potted(m, spot @ place(-0.32 + 0.30 * i, middle + 0.02, 1.842), 1.05, 40 + i, ("teal", "cream", "ochre")[i], ("herb", "leaf", "herb")[i])
    rng = random.Random(9)
    for i in range(4):
        x = -0.36 + 0.24 * i + rng.uniform(-0.03, 0.03)
        points = [Vector((x, y1 - 0.06, 1.95)), Vector((x + 0.01, y1 + 0.03, 1.94)), Vector((x + 0.02, y1 + 0.05, 1.82)), Vector((x - 0.01, y1 + 0.045, 1.70 - 0.07 * (i % 2)))]
        m.tube("herb", [spot @ p for p in points], 0.0022, 4, 4)
        for n in range(8):
            t = 0.8 + 2.2 * n / 7
            p = points[int(min(t, 2.99))].lerp(points[int(min(t, 2.99)) + 1], min(t, 2.99) % 1)
            leaf(m, "herb", spot @ place(*p) @ turn_z(1.3 if n % 2 else -1.3) @ Matrix.Rotation(-0.6, 4, "X"), 0.055, 0.040, 0.2, 2, 3)
    m.plate("white", 0.26, 0.055, 0.004, 0.006, spot @ place(0, y1 + 0.018, 0.862), 0.001)
    m.text("print", "GARTEN", 0.036, spot @ place(0, y1 + 0.022, 0.861), depth=0.001)
    m.box("dark", (0.07, 0.03, 0.10), spot @ place(-w / 2 + 0.0, y1 + 0.032, 1.30), 0.006)
    m.box("led_green", (0.035, 0.004, 0.010), spot @ place(-w / 2, y1 + 0.048, 1.325), 0.001, 1)
    m.box("led_blue", (0.010, 0.004, 0.010), spot @ place(-w / 2, y1 + 0.048, 1.30), 0.001, 1)


def dining(m):
    spot = inn(math.pi, ROOM, 0)
    m.plate("top", 0.84, 0.74, 0.034, 0.07, spot @ place(0, 0.45, 0.70) @ FACE_UP, 0.010)
    for x in (-0.34, 0.34):
        for y in (0.16, 0.74):
            m.strut("upright", spot @ Vector((x, y, 0.70)), spot @ Vector((x * 1.10, 0.45 + (y - 0.45) * 1.10, 0.0)), 0.021, 14)
    m.box("wood", (0.70, 0.024, 0.06), spot @ place(0, 0.70, 0.665), 0.005)
    m.box("wood", (0.70, 0.024, 0.06), spot @ place(0, 0.20, 0.665), 0.005)
    for side in (-1, 1):
        chair(m, spot @ place(0.70 * side, 0.50, 0) @ turn_z(math.pi / 2 * side + 0.10))
    # Gedeckter Tisch
    z = 0.735
    for x in (-0.25, 0.25):
        p = spot @ place(x, 0.47, z)
        m.lathe("white", [(0, 0), (0.07, 0), (0.115, 0.014), (0.118, 0.017), (0.112, 0.018), (0.068, 0.007), (0, 0.006)], 36, p)
        m.lathe("teal", [(0.111, 0.0182), (0.118, 0.0175)], 36, p)
        mug(m, spot @ place(x * 1.05, 0.30, z) @ turn_z(x * 5), "orange" if x > 0 else "blue")
        m.box("steel", (0.012, 0.15, 0.003), spot @ place(x - 0.145 if x > 0 else x + 0.145, 0.47, z + 0.002), 0.001, 1)
    bowl = spot @ place(0.0, 0.32, z)
    m.lathe("upright", [(0, 0), (0.05, 0), (0.095, 0.035), (0.108, 0.065), (0.102, 0.066), (0.085, 0.036), (0, 0.02)], 36, bowl)
    for x, y, h in ((0.035, 0.02, 0.05), (-0.035, 0.025, 0.05), (0.0, -0.04, 0.05), (0.005, 0.005, 0.082)):
        tomato(m, bowl @ place(x, y, h), 0.030)
    vase = spot @ place(0.02, 0.17, z)
    m.lathe("teal", [(0, 0), (0.035, 0), (0.046, 0.04), (0.038, 0.085), (0.018, 0.11), (0.022, 0.125), (0.017, 0.125), (0, 0.10)], 28, vase)
    for i in range(5):
        a = i * 2.5
        tip = Vector((0.06 * math.sin(a), 0.05 * math.cos(a), 0.24 + 0.03 * (i % 3)))
        m.strut("leaf", vase @ Vector((0, 0, 0.11)), vase @ tip, 0.002, 5, 0)
        for n in range(6):
            leaf(m, "ochre", vase @ place(*tip) @ turn_z(math.tau * n / 6), 0.028, 0.017, 0.35, 1, 2)
        m.sphere("dark", 0.007, vase @ place(*tip) @ place(0, 0, 0.004), 8)
        leaf(m, "herb", vase @ place(*(tip * 0.7)) @ turn_z(-a), 0.05, 0.022, 0.4, 1, 3)
    # Offenes Notizbuch
    book = spot @ place(0.16, 0.68, z + 0.002) @ turn_z(0.25)
    for s in (-1, 1):
        m.box("white", (0.095, 0.14, 0.010), book @ place(0.049 * s, 0, 0.006) @ Matrix.Rotation(-0.07 * s, 4, "Y"), 0.002, 1)
        for i in range(6):
            m.box("print", (0.065, 0.0015, 0.0005), book @ place(0.049 * s, 0.045 - 0.017 * i, 0.0116) @ Matrix.Rotation(-0.07 * s, 4, "Y"), 0, 1)
    m.strut("orange", book @ Vector((0.02, 0.085, 0.006)), book @ Vector((0.14, 0.095, 0.006)), 0.004, 8)
    # Wand dahinter: Plakat, Uhr
    poster = inn(math.pi, 2.60, 1.50) @ Matrix.Rotation(-0.03, 4, "X")
    m.frame("upright", 0.58, 0.76, 0.026, 0.022, 0.006, poster, 2)
    m.box("night", (0.54, 0.008, 0.72), poster @ place(0, 0.006, 0), 0, 1)
    disc = [(0.17 * math.cos(math.tau * i / 40), 0.17 * math.sin(math.tau * i / 40)) for i in range(40)]
    m.extrude("orange", disc, 0.001, poster @ place(0, 0.010, 0.05), 0)
    for cx, cz, r in ((0.05, 0.06, 0.036), (-0.07, -0.04, 0.024), (-0.03, 0.09, 0.015), (0.09, -0.05, 0.018)):
        m.extrude("red", [(cx + r * math.cos(math.tau * i / 18), cz + r * math.sin(math.tau * i / 18)) for i in range(18)], 0.001, poster @ place(0, 0.0112, 0.05), 0)
    for r in (0.205, 0.235):
        m.ring("ochre", r, 0.0014, poster @ place(0, 0.0105, 0.05) @ LYING, 48, 4)
    m.sphere("cream", 0.012, poster @ place(0.145, 0.012, 0.195), 10)
    m.sphere("cream", 0.008, poster @ place(-0.23, 0.012, 0.00), 10)
    m.text("cream", "ZUHAUSE", 0.066, poster @ place(0, 0.0105, -0.222))
    m.text("ochre", "SEIT SOL 1", 0.034, poster @ place(0, 0.0105, -0.295))


def chair(m, spot):
    """Lehne bei -y, man sitzt mit Blick nach +y."""
    m.plate("wood", 0.40, 0.39, 0.026, 0.07, spot @ place(0, 0, 0.43) @ FACE_UP, 0.008)
    cushion(m, "red", (0.37, 0.36, 0.06), spot @ place(0, 0.005, 0.478), 0.45, 4, 0.006, 20, 7)
    for x in (-0.165, 0.165):
        m.strut("upright", spot @ Vector((x, 0.15, 0.435)), spot @ Vector((x * 1.12, 0.185, 0.0)), 0.017, 12)
        m.tube("upright", [spot @ Vector((x, -0.21, 0.0)), spot @ Vector((x, -0.175, 0.43)), spot @ Vector((x * 0.98, -0.20, 0.70)), spot @ Vector((x * 0.96, -0.235, 0.90))], 0.017, 12, 4)
        m.strut("upright", spot @ Vector((x * 1.05, 0.165, 0.20)), spot @ Vector((x, -0.195, 0.20)), 0.010, 8)
    for z, y in ((0.62, -0.192), (0.74, -0.207), (0.86, -0.228)):
        m.tube("wood", [spot @ Vector((x, y - 0.022 * (1 - (x / 0.165) ** 2), z)) for x in (-0.165, -0.08, 0, 0.08, 0.165)], 0.020, 8, 3)


def oxygen(m):
    spot = inn(deg(-147), ROOM, 0)
    m.box("dark", (0.54, 0.40, 0.08), spot @ place(0, 0.29, 0.04), 0.008)
    m.box("panel", (0.60, 0.44, 1.18), spot @ place(0, 0.29, 0.67), 0.030, 3)
    m.plate("white", 0.50, 0.42, 0.014, 0.04, spot @ place(0, 0.508, 0.98), 0.005)
    m.text("print", "SAUERSTOFF", 0.050, spot @ place(0, 0.5225, 1.145), depth=0.001)
    screen = spot @ place(-0.10, 0.521, 0.98)
    m.frame("dark", 0.23, 0.17, 0.014, 0.010, 0.012, screen)
    m.plate("night", 0.21, 0.15, 0.003, 0.005, screen, 0)
    m.text("led_green", "21 %", 0.052, screen @ place(0, 0.004, 0.022), depth=0.0005)
    for i in range(9):
        m.box("led_green", (0.011, 0.001, 0.016 + 0.006 * abs(math.sin(i * 0.8))), screen @ place(-0.072 + 0.018 * i, 0.004, -0.040), 0, 1)
    dial = spot @ place(0.13, 0.523, 1.00) @ LYING
    m.cylinder("steel", 0.062, 0.022, dial, 32, 0.004)
    m.cylinder("white", 0.053, 0.003, dial @ place(0, 0, 0.012), 32, 0)
    for i in range(7):
        a = -2.0 + 4.0 * i / 6
        m.box("print", (0.003, 0.012, 0.001), dial @ turn_z(-a) @ place(0, 0.042, 0.0142), 0, 1)
    m.box("red", (0.004, 0.044, 0.001), dial @ turn_z(-0.7) @ place(0, 0.014, 0.0152), 0, 1)
    for i, name in enumerate(("led_green", "led_green", "led_amber")):
        m.cylinder(name, 0.008, 0.010, spot @ place(0.17 - 0.04 * i, 0.525, 0.86) @ LYING, 12, 0.003)
    for i in range(10):
        m.box("dark", (0.42, 0.010, 0.015), spot @ place(0, 0.510, 0.20 + 0.032 * i), 0.002, 1)
    m.box("orange", (0.602, 0.442, 0.03), spot @ place(0, 0.29, 0.665), 0.004)
    for x in (-0.14, 0.14):
        bottle = spot @ place(x, 0.28, 1.27)
        m.lathe("tank", [(0, 0), (0.085, 0), (0.092, 0.01), (0.092, 0.34), (0.075, 0.39), (0.03, 0.415), (0.026, 0.44), (0, 0.44)], 32, bottle)
        m.lathe("steel", [(0.093, 0.16), (0.098, 0.163), (0.098, 0.197), (0.093, 0.20)], 32, bottle)
        m.text("white", "O2", 0.075, bottle @ place(0, 0, 0.09), radius=0.0925, depth=0.001)
        m.cylinder("steel", 0.020, 0.05, bottle @ place(0, 0, 0.455), 14)
        m.cylinder("orange", 0.030, 0.014, bottle @ place(0, 0, 0.49), 18, 0.004)
    m.tube("dark", [spot @ Vector(p) for p in ((-0.14, 0.28, 1.725), (-0.05, 0.27, 1.78), (0.05, 0.27, 1.78), (0.14, 0.28, 1.725))], 0.009, 8, 5)
    m.tube("grey", [spot @ Vector(p) for p in ((-0.22, 0.14, 1.24), (-0.23, 0.13, 1.60), (-0.22, 0.14, 2.0), (-0.20, 0.22, 2.33), (-0.17, 0.40, 2.52))], 0.036, 14, 7)
    flat = spot @ place(-0.165, 0.435, 2.56)
    m.cylinder("grey", 0.075, 0.05, flat @ Matrix.Rotation(-0.7, 4, "X"), 28)


def crate(m, spot, size, name, text=None):
    w, d, h = size
    m.box(name, size, spot @ place(0, 0, h / 2), 0.022, 3)
    m.box("dark", (w + 0.006, d + 0.006, 0.012), spot @ place(0, 0, h * 0.74), 0.003, 1)
    for x in (-w * 0.32, w * 0.32):
        m.box("steel", (0.040, 0.014, 0.065), spot @ place(x, d / 2 + 0.004, h * 0.74), 0.004)
        m.box("dark", (0.045, d * 0.9, 0.012), spot @ place(x, 0, 0.0), 0.003, 1)
    m.tube("dark", [spot @ Vector((x, d / 2 + y, h * 0.52)) for x, y in ((-0.06, 0), (-0.055, 0.022), (0.055, 0.022), (0.06, 0))], 0.007, 7, 3)
    if text:
        m.plate("cream", 0.20, 0.060, 0.003, 0.005, spot @ place(0, d / 2 - 0.0005, h * 0.27), 0.001)
        m.text("print", text, 0.036, spot @ place(0, d / 2 + 0.0026, h * 0.268), depth=0.0008)


def under_windows(m):
    # Rechts Kisten
    crate(m, inn(deg(24.0), 2.40, 0.0), (0.56, 0.38, 0.36), "tank", "WERKZEUG")
    crate(m, inn(deg(37.4), 2.40, 0.0), (0.52, 0.38, 0.36), "green", "SAATGUT")
    crate(m, inn(deg(26.5), 2.42, 0.362) @ turn_z(0.06), (0.50, 0.34, 0.28), "orange", "FOTOS")
    m.lathe("basket", [(0, 0), (0.12, 0), (0.135, 0.01), (0.165, 0.20), (0.172, 0.21), (0.160, 0.21), (0.13, 0.05), (0, 0.05)], 32, inn(deg(39), 2.40, 0.362))
    for i, name in enumerate(("cream", "knit", "teal")):  # Wollknäuel
        m.sphere(name, 0.062, inn(deg(39), 2.40, 0.362) @ place(0.055 * math.sin(i * 2.1), 0.055 * math.cos(i * 2.1), 0.175), 18)
    # Links Fensterbank mit Kissen
    lo, hi = deg(-45.5), deg(-15.5)
    slab(m, "wood", 2.17, 2.66, lo, hi, 0.40, 0.035, 0.007, 16)
    for a in (lo + 0.01, (lo + hi) / 2, hi - 0.01):
        m.box("wood", (0.030, 0.45, 0.40), inn(a, 2.42, 0.20), 0.005)
    rows = []
    for t in range(11):
        r = 2.19 + 0.42 * t / 10
        rise = 0.085 * (1 - abs(2 * t / 10 - 1) ** 4) ** 0.5
        row = []
        for c in range(33):
            s = c / 32
            a = lo + 0.02 + (hi - lo - 0.04) * s
            tuft = 0.75 + 0.25 * abs(math.sin(s * math.pi * 4)) ** 0.5
            row.append(at(a, r, 0.437 + rise * (1 - abs(2 * s - 1) ** 14) * tuft))
        rows.append(row)
    grid(m, "sage", rows, away=at((lo + hi) / 2, 2.4, 0.0))
    cushion(m, "knit", (0.36, 0.13, 0.34), inn(deg(-41.5), 2.50, 0.675) @ turn_z(-0.35) @ Matrix.Rotation(0.30, 4, "X"), 0.40, 9, 0.010, 24, 12)
    for a, name in ((-23.0, "basket"), (-38.0, "basket")):
        m.box(name, (0.46, 0.34, 0.26), inn(deg(a), 2.41, 0.135), 0.035, 3)
        m.box("upright", (0.12, 0.010, 0.022), inn(deg(a), 2.238, 0.205), 0.004)
    m.box("teal", (0.21, 0.15, 0.024), inn(deg(-22), 2.38, 0.527) @ turn_z(0.5), 0.003, 1)
    m.box("ochre", (0.19, 0.14, 0.020), inn(deg(-22), 2.38, 0.549) @ turn_z(0.2), 0.003, 1)
    potted(m, place(*at(deg(-24), 2.56, LOW - 0.087)), 0.75, 61, "cream", "leaf")
    potted(m, place(*at(deg(37), 2.56, LOW - 0.087)), 0.75, 62, "teal", "herb")


def furnish():
    m = Slim()
    room_shell(m)
    for side in (-1, 1):
        room_window(m, side)
    exit_door(m)
    bed(m)
    nightstand(m)
    kitchen(m)
    water_tank(m)
    plant_rack(m)
    dining(m)
    oxygen(m)
    under_windows(m)
    return m


def light_room(paints, night, sun):
    """Schaltet zwischen Tag mit allen Lampen und Nacht mit Bettlampe um."""
    on = GLOW_NIGHT if night else GLOW_DAY
    for name in GLOW_DAY:
        strength = paints[name].power * (3.5 if night and name == "shade" else 1.0) if name in on else 0.0
        paints[name].shader.inputs["Emission Strength"].default_value = strength
    sun.hide_render = night
    if night:
        add_world((0.10, 0.17, 0.42), 0.16)
    else:
        add_world((0.75, 0.50, 0.33), 3.6)


def denoise(array, albedo, normal):
    """Entrauscht ein Bild mit dem Entrauscher von Blender, wie in interior.py."""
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
    scene.render.filepath = os.path.join(bpy.app.tempdir or "/tmp", "habitat_clean.exr")
    bpy.ops.render.render(write_still=True, scene=scene.name)
    result = bpy.data.images.load(scene.render.filepath, check_existing=False)
    result.colorspace_settings.name = "Non-Color"
    data = np.empty(size * size * 4, dtype=np.float32)
    result.pixels.foreach_get(data)
    bpy.data.scenes.remove(scene)
    return data.reshape(size, size, 4)[..., :3]


def bake_room(room, paints, sun, models):
    small, large = (512, 1024) if QUICK else (2048, 4096)
    path = os.path.join(models, "habitat_interior")

    def show(what):
        for paint in paints.values():
            paint.show(what)

    show("color")
    color = k.bake(room, "EMIT", large, 2)
    show("rough")
    rough = k.bake(room, "EMIT", small, 1)[..., :1]
    show("metal")
    metal = k.bake(room, "EMIT", small, 1)[..., :1]
    show(None)
    facing = k.bake(room, "NORMAL", small, 1, normal_space="OBJECT") * 2.0 - 1.0
    factor = large // small
    shine = np.clip((1.0 - rough) * (0.25 + 0.75 * metal), 0, 1)
    coarse = color.reshape(small, factor, small, factor, 3).mean(axis=(1, 3))
    colors = {name: paint.color for name, paint in paints.items()}
    for night in (False, True):
        light_room(paints, night, sun)
        lit = denoise(k.bake(room, "DIFFUSE", small, 24 if QUICK else 48, pass_filter={"DIRECT", "INDIRECT"}), coarse, facing)
        for name, paint in paints.items():
            paint.color = colors[name] if name in (GLOW_NIGHT if night else GLOW_DAY) else 0.0
        show("color")
        size = small if night else large
        glow = k.bake(room, "EMIT", size, 1)
        for name, paint in paints.items():
            paint.color = colors[name]
        show(None)
        if night:
            total, alpha, top = coarse * lit + glow * 0.8, shine, NIGHT_RANGE
        else:
            total, alpha, top = color * k.enlarge(lit, factor) + glow * 1.6, k.enlarge(shine, factor), RANGE
        print("Helligkeit", "Nacht" if night else "Tag", "Mittel", total.mean().round(3), "99 %", np.percentile(total, 99).round(2))
        k.save(np.concatenate((k.to_srgb(total / top), 0.1 + 0.9 * alpha), axis=2), path + ("_night.png" if night else "_light.png"))


def room_eyes():
    """Von hier aus wird der Raum gesehen: beim Herumlaufen, im Sitzen und vom Bett aus."""
    eyes = [at(math.tau * (i + 0.5 * j) / 12, r, z) for i in range(12) for j, (r, z) in enumerate(((1.45, 1.68), (1.45, 1.0), (0.8, 1.9), (0.7, 1.3)))]
    head = inn(BED, ROOM, 0)
    eyes += [Vector((0, 0, 1.68))] + [head @ Vector((x, y, z)) for x in (-0.7, -0.3) for y in (0.5, 0.8) for z in (0.80, 1.05, 1.4)]
    return eyes


def inside(models):
    scene = k.reset()
    paints = inside_materials()
    room = furnish().join("HabRoom", paints)
    print("gesamt", sum(len(p.vertices) - 2 for p in room.data.polygons), "Dreiecke")
    sun = add_sun(9.0, 0.012, (1.0, 0.84, 0.64))
    add_ground(-FLOOR - 0.35)
    # Hülle außen: Licht kommt nur durch die Fenster
    m = Slim()
    for angle in range(0, 360, 5):
        a, b = deg(angle - 180), deg(angle - 175)
        for z0, z1 in ((-0.4, LOW - 0.05), (LOW - 0.05, HIGH + 0.05), (HIGH + 0.05, 3.1)):
            if abs(abs((a + b) / 2) - WINDOW) < HALF + 0.02 and z0 == LOW - 0.05:
                continue
            grid(m, "gap", [[at(a, 3.0, z0), at(b, 3.0, z0)], [at(a, 3.0, z1), at(b, 3.0, z1)]])
    m.lathe("gap", [(3.01, 3.1), (0, 3.12)], 48)
    m.join("Blocker", paints)
    for paint in paints.values():  # Metall spiegelt erst im Spiel, hier zählt nur das matte Licht
        for link in list(paint.shader.inputs["Metallic"].links):
            paint.links.remove(link)
        paint.shader.inputs["Metallic"].default_value = 0.0
    scene.cycles.max_bounces = scene.cycles.diffuse_bounces = 3 if "--look" in sys.argv else 5
    scene.cycles.sample_clamp_indirect = 4.0
    if "--count" in sys.argv:
        count(split_hidden(room, room_eyes())[0])
        return
    if "--look" in sys.argv:
        night = "--night" in sys.argv
        light_room(paints, night, sun)
        scene.view_settings.exposure = math.log2(0.55) + (1.0 if night else 0.0)
        shots = [((0, -1.0, 1.68), (0, 1.5, 1.45)), ((0.6, 0.3, 1.68), (-2, -0.2, 1.05)), ((-0.6, 0.0, 1.68), (2, 0.35, 1.25)), ((0.2, 0.9, 1.68), (0.35, -2, 1.15)),
                 ((0.5, 0.6, 1.68), (-1.3, -1.6, 1.25)), ((-0.6, 0.6, 1.68), (1.5, -1.6, 1.15)), ((0.3, -1.2, 1.5), (0, 0.4, 2.6))]
        for i, (spot, target) in enumerate(shots):
            if f"--only{i}" in sys.argv or not any(s.startswith("--only") for s in sys.argv):
                frame_camera(scene, spot, target, 70, 760, 560, os.path.join(PREVIEW, f"in_{i}{'n' if night else ''}.png"), 12)
        return
    room, hidden = split_hidden(room, room_eyes())
    count(room)
    # Verdeckte Teile bleiben als Schattenwerfer, etwas eingerückt gibt es keine doppelten Flächen
    bm = bmesh.new()
    bm.from_mesh(hidden.data)
    known = {tuple(round(c, 5) for c in p.center) for p in room.data.polygons}
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if tuple(round(c, 5) for c in f.calc_center_median()) in known], context="FACES")
    bm.to_mesh(hidden.data)
    bm.free()
    k.finish(room, 0.0010)
    k.export([room], os.path.join(models, "habitat_interior.glb"))
    bake_room(room, paints, sun, models)


if __name__ == "__main__":
    target = os.path.join(PROJECT, "models") if not (QUICK or "--look" in sys.argv) else os.path.abspath(PREVIEW)
    os.makedirs(target, exist_ok=True)
    if "--inside" not in sys.argv:
        outside(target)
    if "--outside" not in sys.argv:
        inside(target)
