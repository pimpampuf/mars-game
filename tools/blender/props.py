"""Baut die Gegenstände für draußen (Fracht, Geräte, Trümmer), backt ihre Texturen und schreibt sie nach models/.

Aufruf: python props.py <Projektordner> [Testbild-Ordner] [Schalter]
  --look           nur Testbilder, keine Texturen
  --only=A,B       nur diese Teile (nur zusammen mit --look)
  --shape          nur Formen neu, Texturen bleiben (nur wenn sich die Form nicht geändert hat)
Alle Teile teilen sich einen Satz Texturen (props_color, _normal, _orm). Alpha der dritten ist 0,1, wo etwas
leuchtet, sonst 1. Vorn ist +Y (im Spiel -Z), der Ursprung liegt unten in der Mitte, Ausnahmen stehen am Teil.
Beim Backen stehen die Teile weit auseinander in einer Reihe, erst danach rückt jedes an den Ursprung.
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit as k  # noqa: E402
from kit import Kit, Paint, along, bpy, place, rounded, turn_z  # noqa: E402

import bmesh  # noqa: E402
import numpy as np  # noqa: E402
from mathutils import Matrix, Vector, noise  # noqa: E402
from mathutils.bvhtree import BVHTree  # noqa: E402

PROJECT = os.path.abspath(sys.argv[1])
PREVIEW = sys.argv[2] if len(sys.argv) > 2 and not sys.argv[2].startswith("--") else None
SIZE = int(os.environ.get("SIZE", 2048))

# Name: (Texturdichte im Vergleich, Höhe beim Backen, steht auf dem Boden). Wer angehoben gebacken wird, bekommt
# unten weniger Staub ab.
PROPS = {
    "Crate": (0.80, 0.0, True),
    "CrateLid": (0.75, 0.8, False),
    "Chute": (0.36, 0.0, True),
    "PanelFolded": (1.15, 0.2, False),
    "PanelOpen": (0.85, 0.0, True),
    "Battery": (1.45, 0.1, True),
    "Oxygen": (1.25, 0.1, True),
    "Oven": (1.20, 0.1, True),
    "Canister": (1.35, 0.2, False),
    "HabPack": (0.95, 0.15, False),
    "Stake": (0.95, 0.0, True),
    "WreckHull": (0.62, 0.0, True),
    "WreckTank": (0.75, 0.0, True),
    "WreckStrut": (0.85, 0.0, True),
    "Radio": (2.60, 3.0, True),
    "Cable": (0.80, 3.0, False),
}
SPACING = 14.0
SPOT = {name: Vector(((i - (len(PROPS) - 1) / 2) * SPACING, 0.0, PROPS[name][1])) for i, name in enumerate(PROPS)}
GLOWING = ("led_green", "led_cyan", "led_amber", "ember", "screen_green", "screen_amber", "led_green_s", "led_amber_s")

FRONT, BACK = Matrix.Identity(4), turn_z(math.pi)
RIGHT, LEFT = turn_z(-math.pi / 2), turn_z(math.pi / 2)  # Vorderseite nach +X / -X
UP, DOWN = Matrix.Rotation(math.pi / 2, 4, "X"), Matrix.Rotation(-math.pi / 2, 4, "X")  # Vorderseite nach oben / unten
ACROSS = Matrix.Rotation(math.pi / 2, 4, "Y")  # Drehachse liegt entlang x
FORWARD = DOWN  # Drehachse zeigt nach +Y

# Aufgeklapptes Solarfeld: 40 Grad geneigt, Unterkante 0,45 m hoch
WING = (2.6, 1.5)
WING_FRAME = place(0, 0, 0.45 + WING[1] / 2 * math.sin(math.radians(40))) @ Matrix.Rotation(math.radians(50), 4, "X")


class Worn(Paint):
    """Material mit zusätzlichen Spuren: Ruß, abgestoßene Kanten, Solarzellen."""

    def over(self, mask, color, rough, metal):
        self.color = self.mix(mask, self.color, color)
        self.rough = self.mix_value(mask, self.rough, rough)
        self.metal = self.mix_value(mask, self.metal, metal)
        self.connect(self.color, "Base Color")
        self.connect(self.rough, "Roughness")
        self.connect(self.metal, "Metallic")
        return self

    def vector(self, operation, a, b):
        node = self.nodes.new("ShaderNodeVectorMath")
        node.operation = operation
        for socket, value in zip(node.inputs, (a, b)):
            if hasattr(value, "links"):
                self.links.new(value, socket)
            else:
                socket.default_value = value
        return node.outputs["Value"] if operation in ("DOT_PRODUCT", "DISTANCE") else node.outputs[0]

    def burn(self, prop, *spots):
        """Ruß um Punkte (x, y, z, Radius) in den Maßen des Teils, ausgefranst durch Rauschen."""
        total = None
        ragged = self.math("SUBTRACT", self.noise(2.2, 6.0), 0.5)
        for x, y, z, radius in spots:
            away = self.vector("DISTANCE", self.place.outputs["Position"], tuple(SPOT[prop] + Vector((x, y, z))))
            away = self.math("SUBTRACT", self.math("DIVIDE", away, radius), self.math("MULTIPLY", ragged, 1.6))
            mask = self.ramp(away, 1.0, 0.25)
            total = mask if total is None else self.math("MAXIMUM", total, mask)
        self.over(self.math("MULTIPLY", total, 0.55), (0.10, 0.055, 0.035), 0.9, 0.0)
        return self.over(self.math("MULTIPLY", self.math("POWER", total, 2.5), 0.9), (0.014, 0.012, 0.011), 0.92, 0.0)

    def wear(self, radius=0.006, amount=0.9, color=(0.42, 0.41, 0.40), metal=0.9):
        """An den Kanten ist der Lack ab."""
        soft = self.nodes.new("ShaderNodeBevel")
        soft.samples = 6
        soft.inputs["Radius"].default_value = radius
        bend = self.math("SUBTRACT", 1.0, self.vector("DOT_PRODUCT", soft.outputs[0], self.place.outputs["Normal"]))
        chips = self.ramp(self.noise(16.0, 5.0), 0.50, 0.58)
        return self.over(self.math("MULTIPLY", self.math("MULTIPLY", self.ramp(bend, 0.03, 0.12), chips), amount), color, 0.38, metal)

    def soil(self, amount):
        """Feiner Staubschleier."""
        return self.over(self.math("MULTIPLY", self.ramp(self.noise(1.6, 6.0), 0.30, 0.75), amount), k.DUST, 0.8, 0.0)

    def grid(self, frame, cell, start):
        """Solarzellen: Fugen, abgeschrägte Ecken, feine Leiterbahnen. `frame` ist die Lage der Fläche."""
        def coordinate(axis, size, first):
            axis = (frame.to_3x3() @ Vector(axis)) / size
            shift = axis.dot(frame.translation) + first / size
            return self.math("SUBTRACT", self.vector("DOT_PRODUCT", self.place.outputs["Position"], tuple(axis)), shift)

        u, v = coordinate((1, 0, 0), cell[0], start[0]), coordinate((0, 0, 1), cell[1], start[1])
        du, dv = (self.math("ABSOLUTE", self.math("SUBTRACT", self.math("FRACT", c, 0.0), 0.5), 0.0) for c in (u, v))
        number = self.nodes.new("ShaderNodeCombineXYZ")
        for socket, c in zip(number.inputs, (u, v)):
            self.links.new(self.math("FLOOR", c, 0.0), socket)
        chance = self.nodes.new("ShaderNodeTexWhiteNoise")
        chance.noise_dimensions = "2D"
        self.links.new(number.outputs[0], chance.inputs["Vector"])
        self.over(self.math("MULTIPLY", chance.outputs["Value"], 0.75), (0.018, 0.045, 0.125), 0.16, 0.25)
        bars = self.math("ABSOLUTE", self.math("SUBTRACT", self.math("FRACT", self.math("MULTIPLY", u, 3.0), 0.0), 0.5), 0.0)
        self.over(self.math("MULTIPLY", self.math("LESS_THAN", bars, 0.035), 0.42), (0.42, 0.44, 0.48), 0.35, 0.8)
        half = 0.0032
        gap = self.math("MAXIMUM", self.math("GREATER_THAN", du, 0.5 - half / cell[0]), self.math("GREATER_THAN", dv, 0.5 - half / cell[1]))
        corner = self.math("GREATER_THAN", self.math("SUBTRACT", du, self.math("MULTIPLY", dv, -1.0)), 0.905)
        return self.over(self.math("MAXIMUM", gap, corner), (0.40, 0.41, 0.42), 0.45, 0.3)


def materials():
    def paint(name, color, roughness, metal=0.0, **options):
        options = {"fineness": 2.5, "dusty_below": 0.42, **options}
        return Worn(name, color, roughness, metal, **options)

    white, orange = (0.62, 0.605, 0.575), (0.72, 0.17, 0.025)
    p = {
        "white": paint("white", white, 0.50, dust=0.75, grime=0.75, streaks=0.25, grain=0.0005, variation=0.07).wear(0.004, 0.5),
        "orange": paint("orange", orange, 0.45, dust=0.6, grime=0.6, streaks=0.2, grain=0.0004).wear(0.005, 0.85),
        "grey": paint("grey", (0.30, 0.30, 0.31), 0.42, 0.75, dust=0.7, grime=0.6, grain=0.0004),
        "steel": paint("steel", (0.58, 0.57, 0.55), 0.25, 1.0, dust=0.45, grime=0.4),
        "dark": paint("dark", (0.035, 0.035, 0.04), 0.55, dust=0.5),
        "gap": paint("gap", (0.012, 0.012, 0.014), 0.9, dust=0.15),
        "rubber": paint("rubber", (0.045, 0.045, 0.05), 0.8, dust=0.8, grain=0.0006),
        "print": paint("print", (0.05, 0.05, 0.06), 0.6, dust=0.3),
        "foam": paint("foam", (0.17, 0.18, 0.20), 0.95, dust=0.6, grime=0.5, grain=0.0010, variation=0.2),
        "foil": paint("foil", (0.92, 0.38, 0.06), 0.30, 1.0, dust=0.3, crinkle=0.008, variation=0.2),
        "silver": paint("silver", (0.72, 0.70, 0.66), 0.32, 1.0, dust=0.3, crinkle=0.006, variation=0.12),
        "tank": paint("tank", (0.22, 0.32, 0.40), 0.35, 0.35, dust=0.6, grime=0.6, streaks=0.2, variation=0.1),
        "plastic": paint("plastic", (0.27, 0.49, 0.64), 0.42, dust=0.55, grime=0.5, grain=0.0004, variation=0.10),
        "water": paint("water", (0.07, 0.20, 0.32), 0.16, dust=0.2),
        "sand": paint("sand", (0.40, 0.14, 0.055), 0.95, dust=1.0, grain=0.004, variation=0.3),
        "copper": paint("copper", (0.70, 0.34, 0.18), 0.30, 1.0, dust=0.4, grime=0.7, variation=0.2),
        "glass": paint("glass", (0.012, 0.014, 0.018), 0.08, dust=0.15),
        "fabric": paint("fabric", (0.66, 0.65, 0.61), 0.85, dust=0.65, grime=0.8, weave=0.0008, variation=0.08),
        "strap": paint("strap", (0.70, 0.16, 0.02), 0.75, dust=0.6, grime=0.6, weave=0.0005),
        "cloth_white": paint("cloth_white", (0.70, 0.68, 0.64), 0.85, dust=0.6, grime=0.7, weave=0.0010, fineness=2.2, variation=0.06),
        "cloth_orange": paint("cloth_orange", (0.74, 0.17, 0.02), 0.80, dust=0.75, grime=0.7, weave=0.0010, fineness=2.2, variation=0.12),
        "line": paint("line", (0.55, 0.52, 0.46), 0.85, dust=0.6),
        # Fracht und Trümmer: Lack mit Ruß, eigene Materialien, weil die Lage der Flecken fest ist
        "crate_white": paint("crate_white", white, 0.50, dust=0.95, grime=0.85, streaks=0.5, grain=0.0006, variation=0.10)
        .wear(0.006, 0.8).burn("Crate", (0.72, 0.30, 0.10, 0.52), (-0.45, 0.5, 0.80, 0.24), (-0.30, -0.5, 0.05, 0.48)),
        "crate_orange": paint("crate_orange", orange, 0.48, dust=0.8, grime=0.7, streaks=0.4, grain=0.0006, variation=0.1)
        .wear(0.008, 1.0).burn("Crate", (0.72, 0.42, 0.05, 0.42), (-0.45, 0.5, 0.80, 0.22), (-0.30, -0.5, 0.05, 0.40)),
        "lid_white": paint("lid_white", white, 0.50, dust=0.75, grime=0.85, streaks=0.2, grain=0.0006, variation=0.10)
        .wear(0.006, 0.8).burn("CrateLid", (0.62, 0.86, 0.05, 0.42), (-0.62, 0.15, 0.05, 0.24)),
        "char": paint("char", (0.10, 0.075, 0.062), 0.85, dust=0.55, grime=0.5, grain=0.004, variation=0.5, streaks=0.3),
        "bare": paint("bare", (0.50, 0.48, 0.45), 0.36, 0.95, dust=0.7, grime=0.7, grain=0.0006, variation=0.25, streaks=0.4)
        .burn("WreckHull", (0.75, 0.0, 0.55, 0.42), (-0.65, 0.1, 0.0, 0.40)),
        "ball": paint("ball", (0.66, 0.65, 0.62), 0.27, 1.0, dust=0.7, grime=0.6, streaks=0.3, variation=0.15)
        .burn("WreckTank", (0.28, 0.12, 0.52, 0.27), (-0.25, -0.2, 0.2, 0.3)),
        "leg": paint("leg", white, 0.50, dust=0.8, grime=0.8, streaks=0.3, grain=0.0005, variation=0.08)
        .wear(0.006, 0.8).burn("WreckStrut", (-0.78, 0.0, 0.1, 0.34), (0.2, 0.0, 0.2, 0.14)),
        # Funkgerät steht drinnen: sauber
        "in_white": paint("in_white", (0.60, 0.59, 0.56), 0.5, dust=0.0, grime=0.5, grain=0.0003, variation=0.05).wear(0.0025, 0.5),
        "in_grey": paint("in_grey", (0.16, 0.165, 0.175), 0.45, 0.4, dust=0.0, grime=0.4, grain=0.0003),
        "in_dark": paint("in_dark", (0.03, 0.03, 0.034), 0.5, dust=0.0, grain=0.0002),
        "in_steel": paint("in_steel", (0.55, 0.55, 0.54), 0.25, 1.0, dust=0.0, grime=0.3),
        "in_orange": paint("in_orange", orange, 0.45, dust=0.0, grime=0.4),
        "in_print": paint("in_print", (0.55, 0.54, 0.51), 0.6, dust=0.0),
        "led_green": paint("led_green", (0.10, 0.90, 0.28), 0.35, dust=0.0, emission=1.5),
        "led_cyan": paint("led_cyan", (0.08, 0.72, 0.95), 0.35, dust=0.0, emission=1.5),
        "led_amber": paint("led_amber", (1.0, 0.42, 0.05), 0.35, dust=0.0, emission=1.5),
        "ember": paint("ember", (1.0, 0.27, 0.03), 0.3, dust=0.0, emission=1.5, variation=0.45, fineness=9.0),
        "screen_green": paint("screen_green", (0.015, 0.16, 0.06), 0.2, dust=0.0, emission=0.8),
        "screen_amber": paint("screen_amber", (0.26, 0.085, 0.008), 0.2, dust=0.0, emission=0.8),
    }
    p["print_s"] = paint("print_s", (0.05, 0.05, 0.06), 0.6, dust=0.3)
    p["in_print_s"] = paint("in_print_s", (0.55, 0.54, 0.51), 0.6, dust=0.0)
    p["led_green_s"] = paint("led_green_s", (0.10, 0.90, 0.28), 0.35, dust=0.0, emission=1.5)
    p["led_amber_s"] = paint("led_amber_s", (1.0, 0.42, 0.05), 0.35, dust=0.0, emission=1.5)
    cells = (0.008, 0.014, 0.042)
    p["cells_open"] = paint("cells_open", cells, 0.14, 0.2, dust=0.0).grid(place(*SPOT["PanelOpen"]) @ WING_FRAME, CELL, (0.0, 0.0)).soil(0.16)
    p["cells_fold"] = paint("cells_fold", cells, 0.14, 0.2, dust=0.0).grid(place(*SPOT["PanelFolded"]) @ FOLD_FRAME, CELL, (0.0, 0.0)).soil(0.12)
    return p


CELL = (0.1385, 0.1385)
FOLD_FRAME = place(0, 0.08, 0.305)


class Props(Kit):
    font = os.path.join(bpy.utils.resource_path("LOCAL"), "datafiles", "fonts", "Inter.woff2")

    def sheet(self, material, point, columns, rows, thick=0.0, inside=None, edge=None):
        """Fläche aus point(u, v), Vorderseite in Richtung du x dv. Mit `thick` als Platte mit Rückseite."""
        front = [[Vector(point(c / columns, r / rows)) for c in range(columns + 1)] for r in range(rows + 1)]

        def surface(name, rows_):
            bm = bmesh.new()
            grid = [[bm.verts.new(p) for p in row] for row in rows_]
            for a, b in zip(grid, grid[1:]):
                for c in range(len(a) - 1):
                    if (a[c].co - b[c + 1].co).length > 1e-7 and (a[c + 1].co - b[c].co).length > 1e-7:
                        bm.faces.new((a[c], a[c + 1], b[c + 1], b[c]))
            bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-6)
            self.add(name, bm)

        surface(material, front)
        if thick:
            behind = []
            for r, row in enumerate(front):
                line = []
                for c, p in enumerate(row):
                    du = row[min(c + 1, columns)] - row[max(c - 1, 0)]
                    dv = front[min(r + 1, rows)][c] - front[max(r - 1, 0)][c]
                    line.append(p - du.cross(dv).normalized() * thick)
                behind.append(line)
            surface(inside or material, [row[::-1] for row in behind])

            def border(grid):
                return grid[0] + [row[-1] for row in grid[1:]] + grid[-1][-2::-1] + [row[0] for row in grid[-2::-1]]
            surface(edge or material, [border(behind), border(front)])

    def text(self, material, body, size, *args, **options):
        """Kleine Schrift nimmt eigene Materialien (Endung _s), unwrap gibt ihr mehr Platz in der Textur."""
        super().text(material + "_s" if size < 0.055 else material, body, size, *args, **options)

    def disc(self, material, radius, height, at, segments=20, bevel=0.003, top=None):
        """Zylinder, der auf einer Fläche steht: `at` zeigt mit +Y nach vorn."""
        self.cylinder(material, radius, height, at @ FORWARD @ place(0, 0, height / 2), segments, bevel, top)

    def grip(self, material, a, b, out, radius=0.009, sides=8, smooth=3):
        a, b, out = Vector(a), Vector(b), Vector(out)
        side = (b - a).normalized() * out.length * 0.35
        self.tube(material, [a, a + out * 0.75, a + out + side, b + out - side, b + out * 0.75, b], radius, sides, smooth)

    def slab(self, material, size, at, bevel=0.006):
        self.box(material, size, at, bevel, 1)

    def screw(self, at, radius=0.007, material="steel"):
        self.bolt(material, at, radius, radius * 0.55)

    def stripes(self, width, height, at, count, material="print", depth=0.001):
        """Schräge Warnstreifen auf einer Fläche, an den Enden gerade abgeschnitten."""
        pitch = width / count
        for i in range(-1, count):
            x = -width / 2 + pitch * i
            shape = [(x, -height / 2), (x + pitch / 2, -height / 2), (x + pitch / 2 + height, height / 2), (x + height, height / 2)]
            left, right = -width / 2, width / 2
            for limit, keep in ((left, 1), (right, -1)):
                cut = []
                for p, q in zip(shape, shape[1:] + shape[:1]):
                    if (p[0] - limit) * keep >= 0:
                        cut.append(p)
                    if (p[0] - limit) * (q[0] - limit) < 0:
                        t = (limit - p[0]) / (q[0] - p[0])
                        cut.append((limit, p[1] + (q[1] - p[1]) * t))
                shape = cut
                if len(shape) < 3:
                    break
            if len(shape) >= 3:
                self.flat(material, shape, at @ place(0, depth, 0))

    def flat(self, material, outline, at):
        """Aufkleber: eine Fläche in der XZ-Ebene, sichtbar von +Y."""
        bm = bmesh.new()
        face = bm.faces.new([bm.verts.new((x, 0, z)) for x, z in outline])
        face.normal_update()
        if face.normal.y < 0:
            face.normal_flip()
        self.add(material, bm, at)

    def arrow(self, material, size, at):
        s = size
        self.flat(material, [(-0.13 * s, -0.5 * s), (0.13 * s, -0.5 * s), (0.13 * s, 0.05 * s), (0.38 * s, 0.05 * s), (0, 0.5 * s),
                             (-0.38 * s, 0.05 * s), (-0.13 * s, 0.05 * s)], at)

    def shift(self, change):
        """Verformt das zuletzt gebaute Teil, `change` rechnet in den Maßen des Teils."""
        back = self.at.inverted()
        for v in self.parts[-1][1].verts:
            v.co = self.at @ Vector(change(back @ v.co))


def dents(p, spots):
    """Tiefe der Beulen an einem Punkt, spots = (Ort, Radius, Tiefe)."""
    total = 0.0
    for spot, radius, depth in spots:
        t = min((Vector(p) - Vector(spot)).length / radius, 1.0)
        total += depth * (1 - t * t) ** 2
    return total


def rib(x, middle, half, soft=0.012):
    return min(max((half - abs(x - middle)) / soft, 0.0), 1.0)


# --- Fracht ---------------------------------------------------------------------------------------------------------

BOX = (1.30, 0.90, 0.75)


def eggs(m, width, height, at, seed=0):
    """Noppenschaum, Vorderseite +Y."""
    columns, rows = 2 * max(round(width / 0.096), 2), 2 * max(round(height / 0.096), 2)

    def point(u, v):
        x, z = (0.5 - u) * width, (v - 0.5) * height
        c, r = round(u * columns), round(v * rows)
        bump = 0.034 if c % 2 and r % 2 else 0.0
        return at @ Vector((x, bump + 0.004 * noise.noise((x * 9, z * 9, seed)), z))
    m.sheet("foam", point, columns, rows)


def crate(m):
    w, d, h = BOX[0] / 2, BOX[1] / 2, BOX[2]
    # Eckbeschläge mit Löchern, wie bei Seecontainern
    size, inset = Vector((0.115, 0.105, 0.095)), 0.008
    for sx in (-1, 1):
        for sy in (-1, 1):
            m.slab("grey", (0.066, 0.066, h - 0.12), place(sx * (w - 0.040), sy * (d - 0.040), h / 2), 0.010)
            for z in (size.z / 2, h - size.z / 2):
                c = Vector((sx * (w - size.x / 2), sy * (d - size.y / 2), z))
                m.box("crate_orange", size, place(*c), 0.012, 2)
                for face, along_, reach in ((FRONT if sy > 0 else BACK, size.x, size.y / 2), (RIGHT if sx > 0 else LEFT, size.y, size.x / 2)):
                    m.frame("steel", along_ * 0.60, 0.056, 0.007, 0.004, 0.020, place(*c) @ face @ place(0, reach - 0.001, 0), 2)
                    m.flat("gap", rounded(along_ * 0.58, 0.054, 0.019, 2), place(*c) @ face @ place(0, reach + 0.0007, 0))
    # Holme und Kufen
    for z in (0.052, h - 0.036):
        for sy in (-1, 1):
            m.slab("grey", (2 * w - 0.21, 0.058, 0.058), place(0, sy * (d - 0.038), z), 0.009)
        for sx in (-1, 1):
            m.slab("grey", (0.058, 2 * d - 0.19, 0.058), place(sx * (w - 0.038), 0, z), 0.009)
    for x in (-0.33, 0.0, 0.33):
        m.slab("dark", (0.10, 2 * d - 0.06, 0.05), place(x, 0, 0.027), 0.008)
    # Wände mit Sicken und Beulen
    beaten = {"front": [((-0.40, 0.46, 0.57), 0.20, 0.042), ((0.47, 0.46, 0.22), 0.16, 0.032)],
              "right": [((0.66, 0.20, 0.27), 0.30, 0.040), ((0.66, -0.2, 0.55), 0.15, 0.02)],
              "back": [((0.15, -0.46, 0.38), 0.34, 0.050)], "left": [((-0.66, -0.12, 0.5), 0.2, 0.026)]}
    for name, face, half, reach in (("front", FRONT, w, d), ("back", BACK, w, d), ("right", RIGHT, d, w), ("left", LEFT, d, w)):
        wide = half - 0.066
        ribs = [0.36, 0.45, 0.54] if half == w else [0.245, 0.325]
        breaks = sorted({s * v for s in (-1, 1) for r in ribs for v in (r - 0.033, r - 0.022, r + 0.022, r + 0.033)}
                        | {s * wide * t for s in (-1, 1) for t in (0.0, 0.13, 0.27, 0.40)} | {-wide, wide})
        breaks = [b for b in breaks if abs(b) <= wide]

        def point(u, v, face=face, reach=reach, breaks=breaks, ribs=ribs, name=name):
            x, z = breaks[len(breaks) - 1 - round(u * (len(breaks) - 1))], 0.075 + (h - 0.145) * v
            out = -0.016 * max(rib(abs(x), r, 0.033) for r in ribs) * (0.0 if v in (0.0, 1.0) else 1.0)
            p = face @ Vector((x, reach - 0.026 + out, z))
            back = dents(p, beaten[name])
            return p - (face.to_3x3() @ Vector((0, back + 0.003 * noise.noise(p * 9), 0)))
        m.sheet("crate_white", point, len(breaks) - 1, 11)
    # Rand mit Dichtung
    m.frame("crate_orange", BOX[0] - 0.02, BOX[1] - 0.02, 0.066, 0.016, 0.030, place(0, 0, h - 0.014) @ UP, 3)
    m.frame("rubber", BOX[0] - 0.080, BOX[1] - 0.080, 0.014, 0.008, 0.026, place(0, 0, h) @ UP, 3)
    # Innen: Noppenschaum, am Boden die leeren Formen für die Fracht
    low, thick = 0.115, 0.088
    for face, half, reach in ((FRONT, w, d), (BACK, w, d), (RIGHT, d, w), (LEFT, d, w)):
        eggs(m, 2 * half - 2 * thick, h - low - 0.012, place(0, 0, (h + low) / 2 - 0.004) @ face @ place(0, -reach + thick, 0), reach)
        m.slab("foam", (2 * half - 2 * thick + 0.02, 0.040, 0.026), place(0, 0, h - 0.020) @ face @ place(0, reach - thick - 0.004, 0), 0.006)
    floor = place(0, 0, low) @ UP
    for x, wide in ((-0.29, 0.56), (0.29, 0.56)):
        m.frame("foam", wide, 0.75, 0.075, 0.075, 0.03, place(x, 0, low - 0.01) @ UP, 3)
        m.flat("dark", rounded(wide - 0.14, 0.62, 0.02, 2), place(x, 0, 0.004) @ floor)
    for y in (-0.16, 0.16):
        m.slab("foam", (0.44, 0.045, 0.05), place(-0.29, y, low + 0.025), 0.008)
    m.disc("foam", 0.11, 0.045, place(0.29, 0.05, low) @ UP, 20, 0.012)
    m.disc("gap", 0.06, 0.002, place(0.29, 0.05, low + 0.045) @ UP, 16, 0.0005)
    # Loser Spanngurt hängt über die Kante
    def belt(u, v):
        path = [(0.34, 0.30, 0.145), (0.345, 0.352, 0.30), (0.35, 0.360, 0.60), (0.355, 0.385, 0.775), (0.36, 0.44, 0.790), (0.365, 0.478, 0.74),
                (0.37, 0.482, 0.60), (0.38, 0.480, 0.48), (0.395, 0.475, 0.40)]
        t = v * (len(path) - 1)
        i = min(int(t), len(path) - 2)
        p = Vector(path[i]).lerp(Vector(path[i + 1]), t - i)
        return p + Vector((0.5 - u, 0, 0)) * 0.042
    m.sheet("strap", belt, 1, 16, 0.003)
    m.slab("steel", (0.056, 0.012, 0.034), place(0.398, 0.476, 0.392), 0.004)
    # Beschläge vorn und hinten
    for x in (-0.49, 0.49):
        at = place(x, d - 0.010, h - 0.10)
        m.plate("steel", 0.062, 0.110, 0.010, 0.010, at, 0.002, 2)
        m.slab("steel", (0.036, 0.020, 0.052), at @ place(0, 0.016, 0.020), 0.005)
        m.strut("steel", Vector((x - 0.026, d + 0.008, h - 0.062)), Vector((x + 0.026, d + 0.008, h - 0.062)), 0.006, 8, 0.001)
    for x in (-0.44, 0.44):
        m.cylinder("steel", 0.013, 0.10, place(x, -d + 0.002, h + 0.004) @ ACROSS, 12, 0.002)
        m.slab("steel", (0.10, 0.008, 0.065), place(x, -d + 0.004, h - 0.036), 0.002)
    # Aufschriften
    flat = d - 0.0245
    m.flat("crate_orange", rounded(0.62, 0.052, 0.006, 2), place(0, flat + 0.0035, 0.165))
    m.stripes(0.62, 0.052, place(0, flat + 0.0035, 0.165), 9)
    m.text("print", "FRACHT", 0.165, place(-0.02, flat, 0.40), depth=0.0055)
    m.text("print", "MARS 01  ·  KISTE 1", 0.036, place(-0.02, flat, 0.285), depth=0.0055)
    m.text("print", "FRACHT", 0.165, BACK @ place(0, flat - 0.012, 0.42), depth=0.010)
    m.shift(lambda p: (p.x, p.y + dents((p.x, -0.46, p.z), beaten["back"]) - 0.012, p.z))
    for face in (RIGHT, LEFT):
        at = face @ place(0, w - 0.024, 0.36)
        # Klappgriff in einer Mulde
        m.frame("steel", 0.30, 0.145, 0.014, 0.012, 0.022, at @ place(0, -0.004, 0.11), 3)
        m.flat("dark", rounded(0.28, 0.125, 0.018, 2), at @ place(0, 0.002, 0.11))
        a, b = at @ Vector((-0.105, 0.002, 0.13)), at @ Vector((0.105, 0.002, 0.13))
        m.grip("crate_orange", a, b, at.to_3x3() @ Vector((0, 0.030, -0.040)), 0.011, 8, 3)
        for x in (-0.145, 0.145):
            m.arrow("print", 0.085, at @ place(x, 0.006, -0.10))
        m.text("print", "OBEN", 0.062, at @ place(0, 0, -0.10), depth=0.006)
    for face, half, reach in ((FRONT, w, d), (BACK, w, d), (RIGHT, d, w), (LEFT, d, w)):
        for z in (0.052, h - 0.036):
            for x in (-0.62, -0.31, 0.31, 0.62):
                m.screw(face @ place(x * (half - 0.05) * 1.25, reach - 0.009, z), 0.009)


def crate_lid(m):
    """Ursprung an der Scharnierachse hinten, der Deckel zeigt nach vorn (+Y)."""
    w, d = BOX[0], BOX[1]
    t = 0.062
    at = place(0, d / 2, 0) @ UP
    m.frame("crate_orange_lid", w, d, 0.060, t, 0.032, at, 3)
    spots = [((0.40, 0.62, t), 0.26, 0.026), ((-0.25, 0.30, t), 0.18, 0.014)]
    lines = [-0.592, -0.5, -0.36, -0.349, -0.311, -0.30, -0.2, -0.1, 0.0, 0.1, 0.2, 0.30, 0.311, 0.349, 0.36, 0.42, 0.5, 0.592]

    def point(u, v):
        x, y = lines[round(u * (len(lines) - 1))], 0.058 + (d - 0.116) * v
        out = 0.012 * rib(abs(x), 0.33, 0.030) * (0.0 if v in (0.0, 1.0) else 1.0)
        z = t - 0.014 + out
        return (x, y, z - dents((x, y, t), spots) + 0.002 * noise.noise((x * 9, y * 9, 0)))
    m.sheet("lid_white", point, len(lines) - 1, 14)
    # Unterseite: Blech und Noppenschaum, sichtbar bei offenem Deckel
    under = place(0, d / 2, 0) @ DOWN
    m.plate("lid_white", w - 0.10, d - 0.10, 0.006, 0.02, under @ place(0, -0.012, 0), 0.002, 2)
    eggs(m, w - 0.26, d - 0.26, under @ place(0, 0.004, 0), 7)
    m.frame("foam", w - 0.22, d - 0.22, 0.024, 0.018, 0.02, under @ place(0, -0.008, 0), 2)
    # Eckbeschläge, Verschlüsse, Griff, Scharniere
    for sx in (-1, 1):
        for y in (0.055, d - 0.055):
            m.box("crate_orange_lid", (0.118, 0.112, t + 0.012), place(sx * (w / 2 - 0.057), y, t / 2 + 0.004), 0.012, 2)
            m.frame("steel", 0.066, 0.052, 0.007, 0.004, 0.018, place(sx * (w / 2 - 0.057), y, t + 0.009) @ UP, 2)
            m.flat("gap", rounded(0.062, 0.048, 0.017, 2), place(sx * (w / 2 - 0.057), y, t + 0.0108) @ UP)
        m.plate("steel", 0.058, 0.050, 0.009, 0.008, place(sx * 0.49, d - 0.002, t / 2), 0.002, 2)
        m.strut("steel", (sx * 0.49 - 0.024, d + 0.012, t * 0.36), (sx * 0.49 + 0.024, d + 0.012, t * 0.36), 0.005, 8, 0.001)
        for x in (sx * 0.44 - 0.085, sx * 0.44 + 0.085):
            m.cylinder("steel", 0.013, 0.064, place(x, 0.002, 0.004) @ ACROSS, 12, 0.002)
            m.slab("steel", (0.064, 0.008, 0.045), place(x, -0.002, 0.030), 0.002)
    m.grip("steel", (-0.10, d - 0.002, t / 2), (0.10, d - 0.002, t / 2), (0, 0.038, 0), 0.009)
    for x in (-0.13, 0.13):
        m.plate("steel", 0.045, 0.040, 0.005, 0.008, place(x * 0.77, d - 0.002, t / 2), 0.0015, 2)
    top = place(0, d / 2, t - 0.014) @ UP
    m.text("print", "FRACHT", 0.135, top @ place(0, 0, 0.12), depth=0.004)
    m.shift(lambda p: (p.x, p.y, p.z - dents((p.x, p.y, t), spots)))
    m.flat("crate_orange_lid", rounded(0.50, 0.046, 0.006, 2), top @ place(0, 0.004, -0.20))
    m.stripes(0.50, 0.046, top @ place(0, 0.004, -0.20), 7)
    for x in (-0.5, -0.25, 0.0, 0.25, 0.5):
        for y in (0.030, d - 0.030):
            m.screw(place(x, y, t) @ UP, 0.009)
    for y in (0.25, 0.45, 0.65):
        for x in (-w / 2 + 0.030, w / 2 - 0.030):
            m.screw(place(x, y, t) @ UP, 0.009)


def chute(m):
    """Fallschirm nach der Landung. Die Leinen laufen nach +X zusammen."""
    gores, across, rows = 13, 8, 42
    rng = random.Random(4)
    share = [rng.uniform(0.75, 1.3) for _ in range(gores)]
    stops = np.cumsum([0.0] + share) / sum(share)
    lift = [rng.uniform(0.6, 1.4) for _ in range(gores)]

    def spread(u):
        """Breite entlang der Kappe: am Scheitel eng, dann bauchig, am Saum leicht gerafft."""
        return 0.16 + 3.85 * math.sin(min(u / 0.62, 1.0) * math.pi / 2) ** 0.75 * (1.0 - 0.20 * max(u - 0.62, 0.0) / 0.38)

    def cloth(u, s, billow):
        """u vom Scheitel zum Saum, s quer von 0 bis 1."""
        side = 2 * s - 1
        x = -2.95 + 4.35 * u - 0.75 * side * side * u ** 1.5 + 0.42 * noise.noise((s * 5.3, 1.0, 3.0)) * u * u + 0.07 * noise.noise((s * 14, u * 3, 3.0)) * u
        y = side * spread(u) / 2 + (0.42 * noise.noise((u * 2.6, s * 2.1, 8.0)) + 0.035 * noise.noise((u * 7.0, s * 9.0, 4.0))) * min(u * 1.6, 1.0)
        broad = noise.noise((x * 0.75 + 4.0, y * 0.95, 1.7)) * 0.5 + 0.5
        fold = 1.0 - abs(noise.noise((x * 0.9, y * 2.6 + 2.0, 5.0))) * 2.0   # lange Grate in Richtung der Leinen
        cross = 1.0 - abs(noise.noise((x * 2.3 + y * 0.8, y * 0.9, 9.0))) * 2.2
        z = 0.01 + 0.17 * broad ** 2 + 0.13 * max(fold, 0.0) ** 1.8 + 0.030 * max(cross, 0.0) ** 1.5 + billow
        # Am Rand liegt der Stoff auf und verschwindet im Sand.
        rim = min(1.0 - abs(side), (1.0 - u) * 1.6, u * 2.2 + 0.12)
        hold = min(max(rim / 0.24, 0.0), 1.0)
        hold = hold * hold * (3 - 2 * hold)
        return Vector((x, y, -0.05 + (z + 0.05) * (hold * 0.93 + 0.07 * min(rim / 0.03, 1.0))))

    for g in range(gores):
        def point(u, v, g=g):
            swell = 0.052 * lift[g] * math.sin(math.pi * u) ** 0.4 * abs(math.sin(math.pi * (1 - v))) ** 0.8
            swell *= 0.7 + 0.8 * abs(noise.noise((v * 9, g * 3.1, 2.0)))
            u = 0.0 + v * 1.0, u  # Reihen laufen entlang der Bahn
            along_, a = u
            s = stops[g] + (stops[g + 1] - stops[g]) * a
            swell = 0.060 * lift[g] * math.sin(math.pi * a) ** 0.7 * min(along_ * 4, 1.0) * (0.6 + 0.8 * abs(noise.noise((along_ * 7, g * 3.1, 2.0))))
            return cloth(along_, s, swell)
        m.sheet("cloth_orange" if g % 2 == 0 else "cloth_white", lambda u, v, p=point: p(1 - u, v), across, rows)
    # Scheitelring und Leinen
    m.ring("steel", 0.075, 0.010, place(-2.93, 0.0, 0.035) @ Matrix.Rotation(0.25, 4, "Y"), 20, 6)
    knot = Vector((2.78, 0.22, 0.06))
    for g in range(gores + 1):
        start = cloth(0.985, min(max(stops[g], 0.03), 0.97), 0.0) + Vector((-0.03, 0, 0.02))
        points = []
        for i in range(9):
            t = i / 8
            p = start.lerp(knot, t)
            loose = math.sin(math.pi * t)
            p.y += loose * 0.24 * noise.noise((g * 2.7, t * 2.2, 0.5)) + math.copysign(0.10, start.y) * loose
            p.x += loose * 0.12 * noise.noise((g * 1.9, t * 2.2, 7.5))
            p.z = 0.010 + 0.035 * loose * abs(noise.noise((g * 3.3, t * 3.0, 4.0))) + (start.z - 0.01) * (1 - t) ** 6 + (knot.z - 0.01) * t ** 5
            points.append(p)
        m.tube("line", points, 0.0065, 4, 2)
    m.cylinder("grey", 0.040, 0.10, along(knot - Vector((0.05, 0, 0)), knot + Vector((0.05, 0.01, -0.005))), 14, 0.008)
    m.ring("steel", 0.040, 0.011, place(knot.x + 0.10, knot.y + 0.01, 0.040) @ Matrix.Rotation(0.5, 4, "X"), 18, 6)

    def riser(u, v):
        x = 2.915 + 0.42 * v * 0.55
        return (x, 0.235 + 0.06 * math.sin(v * 4) + (u - 0.5) * 0.05, 0.045 - 0.028 * v + 0.012 * math.sin(v * 9))
    m.sheet("strap", riser, 1, 8, 0.005)


# --- Strom ----------------------------------------------------------------------------------------------------------

def panel_folded(m):
    w, h, d = 0.95, 0.565, 0.16
    middle = 0.022 + h / 2
    # Sechs Lagen, vorn die oberste mit Zellen
    for i in range(6):
        y = -d / 2 + 0.030 + i * 0.0205
        m.slab("white" if i % 2 else "grey", (w - 0.055, 0.0145, h - 0.012), place(0, y, middle), 0.004)
    face = d / 2 - 0.004
    m.frame("orange", w - 0.045, h, 0.026, 0.020, 0.022, place(0, face - 0.016, middle), 3)
    m.flat("cells_fold", rounded(w - 0.085, h - 0.042, 0.004, 1), place(0, face - 0.004, middle))
    m.slab("grey", (0.016, 0.006, h - 0.05), place(0, face - 0.002, middle), 0.002)
    # Seitenwangen mit Scharnieren und Griffen
    for s in (-1, 1):
        x = s * (w / 2 - 0.013)
        for z in (0.105, middle, h - 0.060):
            m.slab("steel", (0.026, d - 0.026, 0.050), place(x, 0, z), 0.005)
            for y in (-0.045, 0.0, 0.045):
                m.cylinder("grey", 0.0085, 0.058, place(x + s * 0.010, y, z), 10, 0.002)
        # Bügel rundum als Stoßschutz
        for y in (-d / 2 + 0.012, d / 2 - 0.012):
            m.slab("dark", (0.050, 0.022, h + 0.010), place(x - s * 0.014, y, middle), 0.006)
        m.slab("rubber", (0.075, d - 0.004, 0.026), place(s * 0.33, 0, 0.013), 0.007)
    # Tragegriffe oben und seitlich
    for x in (-0.24, 0.24):
        m.grip("orange", (x - 0.072, 0, h + 0.010), (x + 0.072, 0, h + 0.010), (0, 0, 0.034), 0.011, 10, 4)
        for e in (-0.072, 0.072):
            m.disc("grey", 0.018, 0.012, place(x + e, 0, h + 0.012) @ UP, 12, 0.003)
    m.slab("grey", (w - 0.10, d - 0.035, 0.012), place(0, 0, h + 0.014), 0.004)
    # Spanngurte mit Schnallen
    for x in (-0.395, 0.395):
        loop = rounded(d + 0.006, h + 0.020, 0.012, 2)
        bm = bmesh.new()
        rings = [[bm.verts.new((x + dx, y * g, middle + 0.004 + z * g)) for y, z in loop] for dx, g in ((-0.021, 0.97), (-0.021, 1.0), (0.021, 1.0), (0.021, 0.97))]
        for a, b in zip(rings, rings[1:]):
            for i in range(len(a)):
                j = (i + 1) % len(a)
                bm.faces.new((a[i], a[j], b[j], b[i]))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        m.add("strap", bm)
        at = place(x, d / 2 + 0.002, 0.430)
        m.frame("steel", 0.060, 0.052, 0.009, 0.009, 0.008, at, 2)
        m.slab("steel", (0.044, 0.008, 0.010), at @ place(0, 0.004, 0), 0.002)
        m.slab("strap", (0.036, 0.006, 0.085), at @ place(0, 0.003, -0.058), 0.002)
    # Rückseite: eingeklapptes Gestell und Anschluss
    back = BACK @ place(0, d / 2 - 0.022, middle)
    m.flat("white", rounded(w - 0.12, h - 0.06, 0.01, 1), back)
    for x in (-0.30, 0.30):
        m.strut("steel", back @ Vector((x, 0.007, -0.24)), back @ Vector((x, 0.007, 0.24)), 0.0095, 10)
    for z in (-0.18, 0.18):
        m.strut("steel", back @ Vector((-0.30, 0.007, z)), back @ Vector((0.30, 0.007, z)), 0.0075, 8)
    m.plate("grey", 0.17, 0.12, 0.018, 0.014, back, 0.004, 3)
    m.disc("orange", 0.026, 0.006, back @ place(-0.036, 0.016, 0), 16, 0.002)
    m.disc("dark", 0.018, 0.009, back @ place(-0.036, 0.016, 0), 14, 0.002)
    m.text("print", "SOLAR", 0.032, back @ place(0.028, 0.018, 0.0), depth=0.001)
    # Schild vorn
    plate = place(0, face + 0.002, 0.022 + 0.052)
    m.plate("white", 0.235, 0.062, 0.006, 0.010, plate, 0.002, 3)
    m.text("print", "SOLAR", 0.044, plate @ place(0, 0.006, 0), depth=0.001)


def panel_open(m):
    base = m.at
    across, up = WING
    m.at = base @ WING_FRAME  # ab hier: Fläche in XZ, Vorderseite +Y
    m.slab("grey", (across - 0.03, 0.016, up - 0.03), place(0, -0.012, 0), 0.004)
    # Zellen liegen in sechs Feldern, dazwischen Scharnierleisten
    m.flat("cells_open", [(-across / 2 + 0.03, -up / 2 + 0.03), (across / 2 - 0.03, -up / 2 + 0.03), (across / 2 - 0.03, up / 2 - 0.03),
                          (-across / 2 + 0.03, up / 2 - 0.03)], place(0, 0.002, 0))
    for x in (-across / 6 - 0.0, across / 6):
        m.slab("white", (0.030, 0.014, up - 0.03), place(x, 0.0, 0), 0.004)
        for z in (-0.58, -0.17, 0.17, 0.58):
            m.cylinder("steel", 0.009, 0.10, place(x, 0.009, z), 10, 0.002)
    m.slab("white", (across - 0.03, 0.014, 0.030), place(0, 0.0, 0), 0.004)
    # Orangener Rand mit Eckstücken
    for s in (-1, 1):
        m.slab("orange", (across - 0.06, 0.036, 0.034), place(0, -0.006, s * (up / 2 - 0.017)), 0.006)
        m.slab("orange", (0.034, 0.036, up - 0.06), place(s * (across / 2 - 0.017), -0.006, 0), 0.006)
        for z in (-1, 1):
            m.slab("grey", (0.080, 0.044, 0.080), place(s * (across / 2 - 0.038), -0.006, z * (up / 2 - 0.038)), 0.008)
            m.screw(place(s * (across / 2 - 0.038), 0.016, z * (up / 2 - 0.038)), 0.011)
    # Rückseite: weiße Felder mit Verstrebung
    for i in (-1, 0, 1):
        for z in (-1, 1):
            m.plate("white", across / 3 - 0.09, up / 2 - 0.09, 0.008, 0.03, BACK @ place(i * across / 3, 0.019, z * up / 4), 0.003, 2)
    for x in (-0.72, 0.72):
        m.slab("grey", (0.045, 0.045, up - 0.10), place(x, -0.050, 0), 0.007)
    for z in (-0.52, 0.0, 0.52):
        m.slab("grey", (1.90, 0.032, 0.038), place(0, -0.043, z), 0.006)
    box = BACK @ place(0, 0.062, -0.16)
    m.box("white", (0.24, 0.085, 0.17), box @ place(0, 0.020, 0), 0.014, 2)
    m.text("print", "STROM", 0.040, box @ place(0, 0.062, 0.03), depth=0.0015)
    for x, z in ((-0.098, 0.063), (0.098, 0.063), (-0.098, -0.063), (0.098, -0.063)):
        m.screw(box @ place(x, 0.0625, z), 0.006)
    m.slab("led_green", (0.055, 0.006, 0.012), box @ place(0, 0.063, -0.030), 0.002)
    for s in (-1, 1):
        m.tube("dark", [box @ Vector((s * 0.10, 0.02, 0.04)), box @ Vector((s * 0.22, -0.005, 0.07)), box @ Vector((s * 0.45, -0.018, 0.28)),
                        box @ Vector((s * 0.62, -0.030, 0.33))], 0.009, 6, 4)
    m.at = base
    socket = WING_FRAME @ box @ Vector((0, 0.03, -0.085))
    # Gestell: zwei klappbare Böcke mit Fußtellern
    turn = WING_FRAME.copy()
    for s in (-1, 1):
        x = s * 0.72
        low, high = turn @ Vector((x, -0.075, -0.50)), turn @ Vector((x, -0.075, 0.46))
        foot_front, foot_back = Vector((s * 0.86, 0.60, 0.035)), Vector((s * 0.86, -0.72, 0.035))
        m.strut("white", low, foot_front, 0.019, 12)
        m.strut("white", high, high.lerp(foot_back, 0.55), 0.024, 12)
        m.strut("steel", high.lerp(foot_back, 0.50), foot_back, 0.016, 12)
        m.strut("orange", high.lerp(foot_back, 0.52), high.lerp(foot_back, 0.565), 0.031, 12)
        m.strut("steel", low + Vector((0, 0, -0.02)), high.lerp(foot_back, 0.62), 0.011, 8)
        for p in (low, high):
            m.cylinder("grey", 0.036, 0.075, place(*p) @ ACROSS, 14, 0.005)
            m.cylinder("steel", 0.016, 0.092, place(*p) @ ACROSS, 8, 0.003)
        for p in (foot_front, foot_back):
            m.sphere("steel", 0.030, place(*p), 12)
            m.lathe("grey", [(0, -0.004), (0.085, -0.004), (0.105, 0.006), (0.108, 0.018), (0.098, 0.018), (0.075, 0.010), (0.034, 0.014), (0.030, 0.030), (0, 0.032)],
                    20, place(p.x, p.y, 0.0))
            for i in range(3):
                a = math.tau * i / 3 + 0.5
                m.cylinder("steel", 0.008, 0.016, place(p.x + 0.065 * math.sin(a), p.y + 0.065 * math.cos(a), 0.018), 6, 0.002)
    m.strut("steel", (-0.86, -0.72, 0.060), (0.86, -0.72, 0.060), 0.010, 8)
    # Kabel zum Boden, Stecker liegt hinten
    m.tube("dark", [socket, socket + Vector((0.0, -0.05, -0.10)), Vector((0.03, -0.42, 0.34)), Vector((0.05, -0.60, 0.07)), Vector((0.02, -0.78, 0.024)),
                    Vector((0.0, -0.90, 0.026))], 0.018, 8, 5)
    m.strut("grey", socket + Vector((0, 0.01, 0.015)), socket + Vector((0, -0.028, -0.055)), 0.027, 12)
    m.strut("orange", (0, -0.86, 0.030), (0, -0.98, 0.030), 0.030, 14)
    m.strut("steel", (0, -0.98, 0.030), (0, -1.0, 0.030), 0.024, 14)


def socket(m, at, radius=0.030, cap="orange"):
    """Steckdose für dicke Kabel."""
    m.disc("grey", radius, 0.010, at, 18, 0.002)
    m.disc(cap, radius * 0.80, 0.018, at, 18, 0.003)
    m.disc("gap", radius * 0.55, 0.0186, at, 14, 0.0005)


def battery(m):
    w, d, h = 0.50, 0.40, 0.42
    m.box("white", (w - 0.02, d - 0.03, h - 0.085), place(0, 0, h / 2 + 0.006), 0.022, 2)
    m.box("dark", (w, d - 0.008, 0.060), place(0, 0, 0.045), 0.012, 1)
    m.box("dark", (w, d - 0.008, 0.045), place(0, 0, h - 0.038), 0.012, 1)
    for sx in (-1, 1):
        for sy in (-1, 1):
            m.box("rubber", (0.062, 0.062, 0.072), place(sx * (w / 2 - 0.027), sy * (d / 2 - 0.031), 0.036), 0.012, 2)
            m.box("orange", (0.062, 0.062, 0.062), place(sx * (w / 2 - 0.027), sy * (d / 2 - 0.031), h - 0.036), 0.012, 2)
    # Kühlrippen oben
    for i in range(11):
        m.slab("grey", (0.34, 0.010, 0.030), place(0, -0.125 + i * 0.025, h - 0.014), 0.002)
    # Bedienfeld
    face = place(0, d / 2 - 0.016, 0)
    m.plate("grey", 0.395, 0.150, 0.010, 0.014, face @ place(0, 0, 0.265), 0.003, 3)
    m.plate("glass", 0.145, 0.088, 0.004, 0.006, face @ place(0.110, 0.010, 0.272), 0.001, 2)
    screen = face @ place(0.110, 0.0142, 0.272)
    m.flat("screen_green", rounded(0.132, 0.076, 0.004, 1), screen)
    for i, level in enumerate((0.35, 0.5, 0.42, 0.7, 0.85, 0.78, 0.95)):
        m.flat("led_green", [(0.050 - i * 0.012, -0.030), (0.042 - i * 0.012, -0.030), (0.042 - i * 0.012, -0.030 + 0.040 * level), (0.050 - i * 0.012, -0.030 + 0.040 * level)],
               screen @ place(0, 0.0006, 0))
    m.text("led_green", "87 %", 0.021, screen @ place(0.018, 0, 0.024), depth=0.0006)
    m.text("led_green", "28 V", 0.012, screen @ place(-0.043, 0, 0.024), depth=0.0006)
    m.plate("dark", 0.190, 0.034, 0.004, 0.006, face @ place(-0.080, 0.010, 0.300), 0.001, 2)
    for i in range(6):
        m.slab("led_green" if i < 5 else "in_dark", (0.024, 0.006, 0.018), face @ place(-0.006 - i * 0.0295, 0.0145, 0.300), 0.002)
    m.disc("orange", 0.016, 0.012, face @ place(-0.150, 0.010, 0.240), 18, 0.003)
    for i in range(3):
        m.disc("steel", 0.008, 0.014, face @ place(-0.030 - i * 0.032, 0.010, 0.240), 10, 0.002)
        m.slab("steel", (0.004, 0.022, 0.004), face @ place(-0.030 - i * 0.032, 0.022, 0.243), 0.001)
    for x in (-0.185, 0.185):
        for z in (-0.063, 0.063):
            m.screw(face @ place(x, 0.010, 0.265 + z), 0.0055)
    # Aufschrift mit Blitz, darunter die Anschlüsse
    m.text("print", "STROM", 0.066, face @ place(0.082, 0.0005, 0.142), depth=0.0015)
    m.flat("orange", rounded(0.066, 0.060, 0.008, 2), face @ place(-0.045, 0.0015, 0.142))
    z = 0.045
    m.flat("print", [(0.012, z / 2), (-0.004, z / 2), (-0.013, -0.004), (-0.002, -0.004), (-0.008, -z / 2), (0.014, 0.004), (0.002, 0.004)],
           face @ place(-0.045, 0.0022, 0.142))
    for x in (-0.115, -0.180):
        socket(m, face @ place(x, 0.0, 0.142), 0.028)
    # Griffe an den Seiten
    for face_, s in ((RIGHT, 1), (LEFT, -1)):
        side = face_ @ place(0, w / 2 - 0.012, 0.250)
        m.plate("grey", 0.230, 0.090, 0.008, 0.012, side, 0.002, 2)
        rot = side.to_3x3()
        m.grip("orange", side @ Vector((-0.085, 0.004, 0.010)), side @ Vector((0.085, 0.004, 0.010)), rot @ Vector((0, 0.033, 0)), 0.0105, 10, 4)
        for x in (-0.085, 0.085):
            m.disc("steel", 0.018, 0.010, side @ place(x, 0.004, 0.010), 12, 0.003)
    # Rückseite: große Anschlüsse und Lüftung
    back = BACK @ place(0, d / 2 - 0.016, 0)
    for x in (-0.14, -0.05):
        socket(m, back @ place(x, 0, 0.16), 0.036, "dark")
    for i in range(6):
        m.plate("gap", 0.17, 0.010, 0.001, 0.004, back @ place(0.09, 0, 0.13 + i * 0.020), 0.0, 1)
    m.text("print", "MARS 01", 0.042, back @ place(0, 0, 0.30), depth=0.0015)


# --- Luft und Wasser ------------------------------------------------------------------------------------------------

def gauge(m, at, radius=0.036, turn=0.7):
    m.disc("steel", radius, 0.018, at, 24, 0.004)
    m.disc("cloth_white", radius * 0.80, 0.0186, at, 20, 0.0004)
    face = at @ place(0, 0.0192, 0)
    for i in range(7):
        a = math.radians(-120 + 40 * i)
        m.flat("print", [(-0.0012, radius * 0.55), (0.0012, radius * 0.55), (0.0012, radius * 0.72), (-0.0012, radius * 0.72)], face @ Matrix.Rotation(a, 4, "Y"))
    m.flat("orange", [(-0.0022, -radius * 0.18), (0.0022, -radius * 0.18), (0.0007, radius * 0.62), (-0.0007, radius * 0.62)],
           face @ place(0, 0.0008, 0) @ Matrix.Rotation(turn, 4, "Y"))
    m.disc("dark", radius * 0.12, 0.0025, face, 10, 0.0005)


def oxygen(m):
    w, d, h = 0.62, 0.48, 0.62
    # Rohrrahmen
    for sx in (-1, 1):
        for sy in (-1, 1):
            x, y = sx * (w / 2 - 0.018), sy * (d / 2 - 0.018)
            m.strut("grey", (x, y, 0.020), (x, y, h - 0.018), 0.0135, 10)
            m.box("rubber", (0.042, 0.042, 0.030), place(sx * (w / 2 - 0.021), sy * (d / 2 - 0.021), 0.015), 0.007, 1)
            for z in (0.045, h - 0.018):
                m.sphere("grey", 0.018, place(x, y, z), 10)
    for z in (0.045, h - 0.018):
        for sy in (-1, 1):
            m.strut("orange" if z > 0.3 else "grey", (-w / 2 + 0.018, sy * (d / 2 - 0.018), z), (w / 2 - 0.018, sy * (d / 2 - 0.018), z), 0.0135, 10)
        for sx in (-1, 1):
            m.strut("orange" if z > 0.3 else "grey", (sx * (w / 2 - 0.018), -d / 2 + 0.018, z), (sx * (w / 2 - 0.018), d / 2 - 0.018, z), 0.0135, 10)
    # Gehäuse, von vorn gesehen rechts (-X)
    bw, bx = 0.365, -0.090
    m.box("white", (bw, d - 0.075, 0.475), place(bx, 0.004, 0.300), 0.022, 2)
    m.box("dark", (bw - 0.02, d - 0.09, 0.03), place(bx, 0.004, 0.056), 0.004, 1)
    face = place(bx, 0.004 + (d - 0.075) / 2, 0)
    # Lüfter mit Gitter
    fan = face @ place(0.030, 0, 0.205)
    r = 0.112
    m.plate("grey", 0.262, 0.250, 0.008, 0.022, fan, 0.003, 3)
    m.disc("gap", r, 0.0095, fan, 28, 0.001)
    for i in range(7):
        a = math.tau * i / 7
        blade = fan @ place(0, 0.010, 0) @ Matrix.Rotation(a, 4, "Y") @ place(0, 0, 0.066) @ Matrix.Rotation(0.55, 4, "Z")
        m.flat("grey", [(-0.020, -0.045), (0.020, -0.045), (0.032, 0.036), (0.0, 0.044), (-0.030, 0.034)], blade)
    m.disc("grey", 0.026, 0.020, fan, 14, 0.004)
    lay = fan @ FORWARD @ place(0, 0, 0.024)
    m.ring("steel", r, 0.006, lay, 28, 6)
    for q in (0.040, 0.064, 0.088):
        m.ring("steel", q, 0.0024, lay, 24, 4)
    for i in range(6):
        a = math.tau * i / 6
        m.strut("steel", lay @ Vector((0.024 * math.sin(a), 0.024 * math.cos(a), 0)), lay @ Vector((r * math.sin(a), r * math.cos(a), 0)), 0.0032, 5, 0.0005)
    for x in (-0.115, 0.115):
        for z in (-0.109, 0.109):
            m.screw(fan @ place(x, 0.008, z), 0.006)
    # Leuchtstreifen und Aufschrift
    m.text("print", "O2", 0.120, face @ place(0.075, 0, 0.440), depth=0.0015)
    gauge(m, face @ place(-0.075, -0.003, 0.440), 0.044)
    m.plate("dark", 0.300, 0.026, 0.006, 0.006, face @ place(0.0, -0.002, 0.360), 0.001, 2)
    m.slab("led_cyan", (0.200, 0.006, 0.010), face @ place(0.040, 0.005, 0.360), 0.002)
    for i in range(3):
        m.slab(("led_cyan", "led_cyan", "led_amber")[i], (0.014, 0.006, 0.010), face @ place(-0.085 - i * 0.022, 0.005, 0.360), 0.002)
    # Tank, von vorn gesehen links (+X)
    tx, ty, r = 0.200, 0.055, 0.083
    m.lathe("tank", [(0, 0.075), (0.040, 0.080), (0.068, 0.096), (r, 0.128), (r, 0.440), (0.068, 0.474), (0.040, 0.490), (0, 0.494)], 28, place(tx, ty, 0))
    for z in (0.165, 0.395):
        m.lathe("strap", [(r + 0.001, z - 0.013), (r + 0.004, z - 0.012), (r + 0.004, z + 0.012), (r + 0.001, z + 0.013)], 28, place(tx, ty, 0))
        m.slab("steel", (0.030, 0.012, 0.034), place(tx, ty + r + 0.005, z), 0.003)
    m.lathe("grey", [(0.074, 0.030), (0.080, 0.032), (0.080, 0.110), (0.074, 0.112)], 24, place(tx, ty, 0))
    m.cylinder("steel", 0.026, 0.040, place(tx, ty, 0.506), 14, 0.004)
    m.cylinder("orange", 0.034, 0.016, place(tx, ty, 0.534), 8, 0.004)
    m.text("in_print", "O2", 0.070, place(tx, ty, 0.280), radius=r, depth=0.0015)
    # Schläuche und Rohre
    m.tube("dark", [(tx - 0.005, ty - 0.018, 0.506), (tx - 0.02, ty - 0.07, 0.530), (tx - 0.10, ty - 0.09, 0.575), (tx - 0.19, ty - 0.08, 0.570), (tx - 0.21, ty - 0.08, 0.525)], 0.013, 8, 4)
    m.cylinder("steel", 0.020, 0.022, place(tx - 0.21, ty - 0.08, 0.545), 12, 0.003)
    m.tube("dark", [(tx - 0.03, ty + r - 0.02, 0.118), (tx - 0.03, ty + r + 0.045, 0.110), (0.085, d / 2 - 0.022, 0.100), (0.060, d / 2 - 0.04, 0.105)], 0.011, 8, 4)
    m.tube("steel", [(tx, ty - 0.075, 0.45), (tx, ty - 0.13, 0.44), (tx - 0.01, ty - 0.14, 0.30), (tx - 0.06, ty - 0.14, 0.26), (tx - 0.12, ty - 0.14, 0.26)], 0.009, 8, 4)
    # Oben: Deckel mit Lamellen und Griff
    m.plate("grey", 0.27, 0.24, 0.008, 0.018, place(bx, -0.015, 0.535) @ UP, 0.003, 2)
    for i in range(7):
        m.slab("gap", (0.20, 0.012, 0.004), place(bx, -0.090 + i * 0.024, 0.544), 0.001)
    # Rückseite: Filterklappe, Anschluss
    back = BACK @ place(-bx, d / 2 - 0.042, 0)
    m.plate("grey", 0.27, 0.22, 0.010, 0.016, back @ place(0, 0, 0.38), 0.003, 2)
    for i in range(7):
        m.slab("dark", (0.21, 0.005, 0.012), back @ place(0, 0.011, 0.315 + i * 0.022), 0.001)
    socket(m, back @ place(-0.08, 0, 0.16), 0.032)
    socket(m, back @ place(0.02, 0, 0.16), 0.032, "dark")


def oven(m):
    """Backt Wasser aus dem Sand. Trommel liegt entlang y, Fenster vorn."""
    r, cz, cx = 0.170, 0.300, 0.045
    y0, y1 = -0.205, 0.165
    drum = place(cx, 0, cz) @ FORWARD  # z der Drehform zeigt nach vorn
    m.lathe("silver", [(0, y0), (r - 0.03, y0), (r, y0 + 0.022), (r, y1), (0, y1)], 32, drum)
    for y in (-0.150, -0.020, 0.110):
        m.lathe("orange" if y == -0.020 else "steel", [(r + 0.0005, y - 0.013), (r + 0.005, y - 0.011), (r + 0.005, y + 0.011), (r + 0.0005, y + 0.013)], 32, drum)
        m.slab("steel", (0.020, 0.030, 0.026), place(cx + r * math.sin(0.9), y, cz + r * math.cos(0.9)) @ Matrix.Rotation(0.9, 4, "Y"), 0.003)
    # Frontplatte mit Fenster
    face = place(cx, y1 - 0.006, cz)
    m.plate("white", 0.400, 0.370, 0.036, 0.055, face, 0.008, 4)
    window = face @ place(0, 0.036, 0.045)
    rw = 0.088
    lay = window @ FORWARD
    m.lathe("grey", [(rw + 0.030, -0.002), (rw + 0.030, 0.008), (rw + 0.026, 0.012), (rw + 0.002, 0.012), (rw - 0.004, 0.008), (rw - 0.004, -0.010)], 32, lay)
    m.lathe("ember", [(rw - 0.002, 0.000), (rw * 0.5, 0.004), (0, 0.006)], 24, lay)
    for i in range(8):
        a = math.tau * (i + 0.5) / 8
        m.screw(window @ Matrix.Rotation(a, 4, "Y") @ place(0, 0.011, rw + 0.014), 0.007)
    for i in (-1, 0, 1):  # Schutzgitter
        x = i * 0.044
        z = math.sqrt(rw ** 2 - x ** 2)
        m.strut("dark", window @ Vector((x, 0.014, -z)), window @ Vector((x, 0.014, z)), 0.0042, 6, 0.001)
    m.text("print", "WASSER", 0.064, face @ place(0, 0.036, -0.125), depth=0.0015)
    for x in (-0.172, 0.172):
        for z in (-0.157, 0.157):
            m.screw(face @ place(x, 0.036, z), 0.008)
    m.slab("steel", (0.014, 0.020, 0.080), face @ place(0.140, 0.044, 0.045), 0.004)
    # Beine mit Tellern
    for sx in (-1, 1):
        for y in (y0 + 0.050, y1 - 0.035):
            top = Vector((cx + sx * 0.120, y, cz - 0.110))
            foot = Vector((cx + sx * 0.205, y + (0.035 if y > 0 else -0.025), 0.020))
            m.strut("grey", top, foot, 0.015, 10)
            m.strut("orange", top.lerp(foot, 0.42), top.lerp(foot, 0.56), 0.019, 10)
            m.lathe("rubber", [(0, 0), (0.034, 0), (0.038, 0.006), (0.036, 0.014), (0.018, 0.022), (0, 0.024)], 14, place(foot.x, foot.y, 0))
        m.strut("grey", (cx + sx * 0.170, y0 + 0.040, 0.095), (cx + sx * 0.170, y1 - 0.015, 0.095), 0.009, 8)
    # Trichter mit Sand
    corner = turn_z(math.pi / 4)
    q = math.sqrt(2)
    hop = place(cx, -0.030, 0)
    m.lathe("white", [(0.060 * q, 0.440), (0.060 * q, 0.480), (0.148 * q, 0.575), (0.148 * q, 0.606), (0.156 * q, 0.610), (0.156 * q, 0.620), (0.140 * q, 0.620),
                      (0.140 * q, 0.578), (0.060 * q, 0.490)], 4, hop @ corner)
    m.lathe("grey", [(0.070 * q, 0.450), (0.076 * q, 0.452), (0.076 * q, 0.482), (0.062 * q, 0.486)], 4, hop @ corner)

    def heap(u, v):
        x, y = (u - 0.5) * 0.282, (v - 0.5) * 0.282
        hill = max(1 - math.hypot(x + 0.02, y) / 0.15, 0.0)
        return hop @ Vector((x, y, 0.578 + 0.030 * hill + 0.012 * noise.noise((x * 22, y * 22, 1))))
    m.sheet("sand", heap, 9, 9)
    for s in (-1, 1):
        m.strut("steel", hop @ Vector((s * 0.148, 0, 0.560)), Vector((cx + s * 0.155, -0.030, 0.385)), 0.007, 8)
    # Steuerkasten an der Seite (-X), darunter Kupferrohr mit Hahn
    side = place(-0.205, -0.030, 0.345)
    m.box("white", (0.120, 0.190, 0.180), side, 0.014, 2)
    front = side @ place(0, 0.095, 0)
    m.plate("grey", 0.096, 0.150, 0.006, 0.010, front @ place(0, -0.002, 0), 0.002, 2)
    m.disc("dark", 0.024, 0.016, front @ place(0, 0.003, 0.034), 16, 0.004)
    m.slab("orange", (0.005, 0.006, 0.022), front @ place(0, 0.018, 0.042), 0.001)
    for i, name in enumerate(("led_amber", "led_amber", "in_dark")):
        m.slab(name, (0.014, 0.006, 0.010), front @ place(0.024 - i * 0.024, 0.005, -0.012), 0.002)
    m.disc("orange", 0.012, 0.012, front @ place(0, 0.003, -0.044), 14, 0.003)
    m.tube("copper", [(-0.205, -0.05, 0.260), (-0.205, -0.05, 0.205), (-0.205, 0.0, 0.190), (-0.205, 0.10, 0.190), (-0.205, 0.165, 0.190), (-0.205, 0.195, 0.172), (-0.205, 0.198, 0.130)],
           0.013, 10, 4)
    m.tube("copper", [(cx - 0.16, -0.130, 0.24), (-0.150, -0.130, 0.215), (-0.205, -0.130, 0.215), (-0.235, -0.130, 0.250), (-0.235, -0.130, 0.285)], 0.010, 8, 4)
    m.strut("steel", (-0.205, 0.198, 0.150), (-0.205, 0.198, 0.112), 0.018, 12)
    m.strut("steel", (-0.205, 0.145, 0.190), (-0.205, 0.145, 0.222), 0.008, 8)
    m.slab("plastic", (0.060, 0.014, 0.010), place(-0.205, 0.145, 0.226), 0.003)
    # Rückseite
    back = place(cx, y0, cz) @ BACK
    m.disc("grey", 0.090, 0.012, back, 24, 0.004)
    socket(m, back @ place(0, 0.010, 0), 0.034)
    for i in range(6):
        a = math.tau * i / 6
        m.screw(back @ Matrix.Rotation(a, 4, "Y") @ place(0, 0.011, 0.072), 0.007)


def canister(m):
    w, d, h = 0.34, 0.22, 0.44
    # Umriss mit Schultern: links die Öffnung, in der Mitte der Griff
    top = 0.355
    points = []
    for x, z, r in ((-w / 2, 0.0, 0.035), (w / 2, 0.0, 0.035), (w / 2, top, 0.036), (0.120, top + 0.030, 0.02), (-0.120, top + 0.030, 0.02), (-w / 2, top, 0.036)):
        points.append((Vector((x, 0, z)), r))
    outline = []
    for i, (p, r) in enumerate(points):
        a, b = (points[i - 1][0] - p).normalized(), (points[(i + 1) % len(points)][0] - p).normalized()
        for t in (0.0, 0.25, 0.5, 0.75, 1.0):
            q = (p + a * r) * (1 - t) ** 2 + 2 * p * t * (1 - t) + (p + b * r) * t * t
            outline.append((q.x, q.z))
    # Gewölbter Körper aus Ringen
    bm = bmesh.new()
    centre = Vector((0, 0, h * 0.44))
    rings = []
    for y, inset in ((-1.0, 0.060), (-1.0, 0.034), (-0.965, 0.016), (-0.88, 0.005), (-0.75, 0.0), (0.75, 0.0), (0.88, 0.005), (0.965, 0.016), (1.0, 0.034), (1.0, 0.060)):
        ring = []
        for x, z in outline:
            sx, sz = 1 - inset / (w / 2), 1 - inset / (h * 0.44)
            ring.append(bm.verts.new((x * sx, y * d / 2, centre.z + (z - centre.z) * sz)))
        rings.append(ring)
    for a, b in zip(rings, rings[1:]):
        for i in range(len(a)):
            j = (i + 1) % len(a)
            bm.faces.new((a[i], a[j], b[j], b[i]))
    for ring, y in ((rings[0], -d / 2), (rings[-1], d / 2)):
        middle = bm.verts.new((0, y, centre.z))
        for i in range(len(ring)):
            bm.faces.new((ring[i], ring[(i + 1) % len(ring)], middle))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    m.add("plastic", bm)
    for face in (FRONT, BACK):
        at = face @ place(0, d / 2, 0.175)
        m.frame("plastic", 0.250, 0.215, 0.012, 0.0045, 0.030, at @ place(0, -0.001, 0), 3)
        m.text("in_print" if face is None else "print", "H2O", 0.088, at @ place(0, 0, 0.022), depth=0.0015)
        m.text("print", "TRINKWASSER", 0.0205, at @ place(0, 0, -0.045), depth=0.0015)
        m.flat("orange", rounded(0.165, 0.009, 0.002, 1), at @ place(0, 0.0015, -0.070))
    # Sichtstreifen an der Seite
    m.frame("plastic", 0.050, 0.240, 0.009, 0.006, 0.014, RIGHT @ place(0, w / 2 - 0.001, 0.185), 3)
    m.flat("water", rounded(0.036, 0.226, 0.010, 2), RIGHT @ place(0, w / 2 + 0.0012, 0.185))
    for i in range(5):
        m.flat("print", rounded(0.016 if i % 2 else 0.024, 0.003, 0.001, 1), RIGHT @ place(0, w / 2 + 0.0018, 0.100 + i * 0.042))
    # Griff, Deckel, Entlüftung
    m.grip("plastic", (0.098, 0, top + 0.024), (-0.062, 0, top + 0.024), (0, 0, 0.052), 0.0145, 10, 4)
    m.cylinder("plastic", 0.036, 0.020, place(-0.118, 0, top + 0.022), 20, 0.004)
    m.lathe("orange", [(0, 0.0), (0.041, 0.0), (0.043, 0.004), (0.043, 0.032), (0.038, 0.038), (0, 0.038)], 20, place(-0.118, 0, top + 0.030))
    for i in range(10):
        m.slab("orange", (0.006, 0.006, 0.026), place(-0.118, 0, top + 0.047) @ turn_z(math.tau * i / 10) @ place(0, 0.043, 0), 0.002)
    m.tube("dark", [(-0.092, 0.03, top + 0.024), (-0.07, 0.045, top + 0.034), (-0.045, 0.040, top + 0.032)], 0.003, 5, 3)
    for x in (-0.115, 0.115):  # Rippen unten, darauf steht er
        m.slab("plastic", (0.040, d - 0.030, 0.008), place(x, 0, 0.003), 0.003)


def hab_pack(m):
    length, r = 0.95, 0.243
    belts = (-0.300, 0.0, 0.300)

    def body(x, a):
        """a = Winkel ab vorn (+Y) nach oben."""
        pinch = sum(math.exp(-((x - b) / 0.055) ** 2) for b in belts)
        end = max(abs(x) / (length / 2) - 0.90, 0.0) / 0.10
        fold = abs(noise.noise((x * 9.0, math.sin(a) * 1.6, math.cos(a) * 1.6 + 4))) * (0.5 + abs(pinch - 0.5))
        long_ = noise.noise((x * 2.2, math.sin(a) * 4.5, math.cos(a) * 4.5))
        q = r - 0.014 * min(pinch, 1.0) - 0.030 * fold + 0.007 * long_ + 0.004 - 0.030 * end ** 2
        y, z = q * math.cos(a), q * math.sin(a)
        return Vector((x, y, max(z + 0.25, 0.004 + 0.012 * (1 - abs(y) / r))))

    around, along_ = 29, 25
    m.sheet("fabric", lambda u, v: body((0.5 - u) * length, math.tau * v), along_, around)
    # Loses Ende der Bahn vorn oben
    m.sheet("fabric", lambda u, v: body((u - 0.5) * (length - 0.05), 1.95 - 0.34 * v) + Vector((0, math.cos(1.95 - 0.34 * v), math.sin(1.95 - 0.34 * v))) * (0.010 + 0.004 * noise.noise((u * 9, v, 0))),
            30, 3, 0.006)
    # Stirnseiten: aufgerollter Stoff
    for s in (-1, 1):
        def coil(u, v, s=s):
            a, q = math.tau * u * s, 1.0 - v
            turns = (q * 5.0 + u * -1.0) % 1.0
            ridge = 1.0 - abs(turns * 2 - 1) ** 2.5
            edge = body(s * length / 2, a)
            p = Vector((0, 0, 0.25)).lerp(Vector((0, edge.y, edge.z)), q)
            return Vector((s * (length / 2 - (0.0 if v == 0 else 0.030 - 0.026 * ridge) + 0.0), p.y, p.z))
        m.sheet("fabric", coil, 18, 12)
    # Gurte mit Schnallen
    for x in belts:
        for lift, half in ((0.006, 0.024),):
            m.sheet("strap", lambda u, v, x=x: body(x, math.tau * v) + (body(x, math.tau * v) - Vector((x, 0, 0.25))).normalized() * lift + Vector(((0.5 - u) * 2 * half, 0, 0)), 1, 36, 0.010)
        at = place(x, 0, 0.25) @ Matrix.Rotation(1.02, 4, "X") @ place(0, r - 0.008, 0)
        m.frame("steel", 0.068, 0.056, 0.010, 0.013, 0.010, at, 2)
        m.slab("steel", (0.050, 0.010, 0.012), at @ place(0, 0.009, 0), 0.003)
        tail = at @ place(0, 0.004, -0.070)
        m.slab("strap", (0.040, 0.007, 0.100), tail, 0.002)
    # Tragegriffe oben
    for x in (-0.15, 0.15):
        m.grip("strap", (x - 0.075, 0, 0.482), (x + 0.075, 0, 0.482), (0, 0, 0.030), 0.011, 8, 4)
    # Ventil an der Stirnseite (+X) und Aufschrift
    valve = RIGHT @ place(0, length / 2 - 0.012, 0.25)
    m.disc("grey", 0.066, 0.020, valve, 24, 0.005)
    m.disc("steel", 0.044, 0.030, valve, 20, 0.004)
    m.disc("orange", 0.031, 0.040, valve, 8, 0.004)
    for i in range(6):
        m.screw(valve @ Matrix.Rotation(math.tau * i / 6, 4, "Y") @ place(0, 0.019, 0.055), 0.005)
    # Schild mit Aufschrift auf dem Stoff, folgt der Rolle
    lift = 0.012
    lean = math.radians(20)

    def bent(p, extra=0.0):
        a = lean + p.z / r
        q = r + 0.002 + p.y + extra
        return (p.x, q * math.cos(a), 0.25 + q * math.sin(a))
    m.sheet("orange", lambda u, v: bent(Vector(((0.5 - u) * 0.250 - 0.150, lift - 0.004, (v - 0.5) * 0.115))), 4, 5, 0.006)
    m.text("in_print", "MODUL 1", 0.053, place(-0.150, 0, 0), depth=0.0095)
    m.shift(bent)
    m.sheet("white", lambda u, v: bent(Vector(((0.5 - u) * 0.150 + 0.150, lift - 0.004, (v - 0.5) * 0.090))), 3, 4, 0.006)
    m.text("print", "WOHNEN", 0.030, place(0.150, 0, 0.012), depth=0.0095)
    m.shift(bent)
    m.text("print", "MARS 01", 0.020, place(0.150, 0, -0.024), depth=0.0095)
    m.shift(bent)


def stake(m):
    top = 1.045
    for i in range(6):
        a, b = 0.0 + i * top / 6 if i else -0.12, (i + 1) * top / 6
        m.cylinder("white" if i % 2 else "orange", 0.0125, b - a, place(0, 0, (a + b) / 2), 10, 0.0005)
    m.lathe("grey", [(0, 0.0), (0.050, 0.0), (0.054, 0.006), (0.046, 0.012), (0.018, 0.020), (0.016, 0.050), (0.012, 0.052)], 16)

    def cloth(u, v):
        x = 0.013 + 0.215 * u
        z = 0.905 + (v - 0.5) * 0.140 * (1 - 0.04 * u) - 0.022 * u * u
        return (x, 0.020 * math.sin(u * 5.5 + v * 0.8) * u ** 0.6 + 0.008 * math.sin(u * 12 + v * 2) * u, z)
    m.sheet("cloth_orange", lambda u, v: cloth(1 - u, v), 14, 5, 0.0025)
    m.slab("steel", (0.032, 0.032, 0.014), place(0, 0, 0.982), 0.003)
    m.slab("steel", (0.032, 0.032, 0.014), place(0, 0, 0.828), 0.003)
    # Lampe
    m.lathe("grey", [(0.013, top - 0.050), (0.024, top - 0.044), (0.027, top - 0.034), (0.027, top - 0.006), (0.023, top), (0, top)], 16)
    m.lathe("led_amber", [(0.0195, top - 0.002), (0.0205, top + 0.012), (0.0190, top + 0.030), (0.012, top + 0.042), (0, top + 0.046)], 14)
    for i in range(3):
        a = math.tau * i / 3
        m.tube("steel", [(0.025 * math.sin(a), 0.025 * math.cos(a), top - 0.005), (0.027 * math.sin(a), 0.027 * math.cos(a), top + 0.024),
                         (0.014 * math.sin(a), 0.014 * math.cos(a), top + 0.049), (0, 0, top + 0.053)], 0.0026, 5, 3)


# --- Trümmer --------------------------------------------------------------------------------------------------------

def wreck_hull(m):
    """Stück vom Hitzeschild: hinten verkohlt, vorn blanke Innenseite mit Spanten. Steckt schräg im Sand."""
    lean = place(0.0, -0.05, 0.19) @ Matrix.Rotation(math.radians(-6), 4, "Y") @ Matrix.Rotation(math.radians(38), 4, "X")

    def ragged(t, seed):
        return 0.075 * noise.noise((t * 5.0, seed, 0.3)) + 0.055 * abs(noise.noise((t * 17.0, seed, 5.3))) - 0.02

    def spot(x, z, out=0.0):
        """Punkt auf dem gewölbten, verbogenen Blech, x quer, z hoch. Innenseite zeigt nach +Y."""
        bow = -0.24 * (x / 0.9) ** 2 * -1.0 + 0.10 * (z / 0.6) ** 2
        curl = max(x - 0.42, 0.0)
        bow += 0.95 * curl ** 2 * (0.5 + z) + 0.35 * max(z - 0.30, 0.0) ** 2 * 2.0
        bow += 0.035 * noise.noise((x * 2.3, z * 2.3, 2.0)) - dents((x, 0, z), [((-0.35, 0, 0.12), 0.28, 0.075)])
        return lean @ Vector((x, bow + out, z))

    def point(u, v):
        x, z = (u - 0.5) * 1.78, (v - 0.5) * 1.16
        x += ragged(v, 1.0) * max(1 - u / 0.14, 0.0) - ragged(v, 2.0) * max(1 - (1 - u) / 0.14, 0.0)
        z += ragged(u * 1.5, 3.0) * max(1 - v / 0.16, 0.0) - 1.7 * ragged(u * 1.5, 4.0) * max(1 - (1 - v) / 0.22, 0.0)
        return spot(x, z)
    m.sheet("bare", lambda u, v: point(1 - u, v), 34, 24, 0.034, "char", "foam")
    # Kacheln des Hitzeschilds hinten, einige fehlen
    rng = random.Random(9)
    for i in range(7):
        for j in range(4):
            if rng.random() < 0.22:
                continue
            x, z = (i - 3) * 0.225 + (0.055 if j % 2 else -0.055), (j - 1.5) * 0.225
            size, thick = 0.106, rng.uniform(0.012, 0.022)
            if abs(x) > 0.74 or abs(z) > 0.44:
                continue
            bm = bmesh.new()
            rings = []
            for out, grow in ((-0.030, 1.0), (-0.034 - thick, 1.0), (-0.034 - thick - 0.006, 0.93)):
                rings.append([bm.verts.new(spot(x + a * size * grow, z + b * size * grow, out)) for a, b in
                              ((-1, -1), (0, -1), (1, -1), (1, 0), (1, 1), (0, 1), (-1, 1), (-1, 0))])
            for a, b in zip(rings, rings[1:]):
                for c in range(8):
                    bm.faces.new((a[c], a[(c + 1) % 8], b[(c + 1) % 8], b[c]))
            middle = bm.verts.new(spot(x, z, -0.040 - thick))
            for c in range(8):
                bm.faces.new((rings[-1][c], rings[-1][(c + 1) % 8], middle))
            bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
            m.add("char", bm)
    # Spanten innen, am Ende abgerissen
    def beam(path, wide, high, material):
        rows = []
        for i, (x, z, sx, sz) in enumerate(path):
            rows.append([spot(x + sx * a * wide, z + sz * a * wide, b) for a, b in ((-1, -0.002), (-1, high), (-0.35, high + 0.003), (0.35, high + 0.003), (1, high), (1, -0.002))])
        bm = bmesh.new()
        grid = [[bm.verts.new(p) for p in row] for row in rows]
        for a, b in zip(grid, grid[1:]):
            for c in range(6):
                bm.faces.new((a[c], a[(c + 1) % 6], b[(c + 1) % 6], b[c]))
        bm.faces.new(grid[0])
        bm.faces.new(grid[-1])
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        m.add(material, bm)
    for x, low, high in ((-0.58, -0.50, 0.36), (-0.10, -0.54, 0.47), (0.38, -0.54, 0.62)):
        beam([(x, low + (high - low) * i / 9, 1, 0) for i in range(10)], 0.026, 0.050, "grey")
        for i in range(6):
            z = low + 0.08 + (high - low - 0.16) * i / 5
            for s in (-1, 1):
                p, q = spot(x + s * 0.042, z, 0.0), spot(x + s * 0.042, z, 0.01)
                m.screw(along(p, q) @ UP @ place(0, -0.006, 0), 0.008)
    for z, low, high in ((-0.24, -0.78, 0.66), (0.20, -0.74, 0.94)):
        beam([(low + (high - low) * i / 13, z, 0, 1) for i in range(14)], 0.018, 0.032, "orange" if z > 0 else "grey")
    # Isolierfolie in Fetzen
    def shred(x, z, wide, high, seed, twist=0.0):
        def cloth(u, v):
            a = x + (u - 0.5) * wide * (1 - 0.45 * v) + twist * v
            ripple = noise.noise((u * 4 + seed, v * 4, seed)) * 0.05 + noise.noise((u * 11, v * 9, seed)) * 0.016
            jag = 0.05 * noise.noise((u * 9, seed, 2.0)) * v
            p = spot(a, z - v * high * 0.55 + jag, 0.018 + 0.05 * math.sin(v * 2.4) + ripple * (0.3 + v))
            p.z -= 0.42 * high * v * v
            return p
        m.sheet("foil", lambda u, v: cloth(u, v), 10, 9, 0.0025)
    shred(0.14, 0.48, 0.34, 0.42, 1.0, 0.05)
    shred(-0.36, 0.38, 0.30, 0.34, 6.0, -0.06)
    shred(0.62, 0.12, 0.26, 0.34, 3.4, 0.04)
    # Abgerissene Kabel
    for i, (x, z, dx) in enumerate(((-0.10, 0.02, 0.16), (-0.06, 0.05, 0.22), (0.38, -0.05, -0.20))):
        points = [spot(x, z, 0.045), spot(x + dx * 0.4, z + 0.03, 0.11), spot(x + dx * 0.8, z - 0.10, 0.15), spot(x + dx, z - 0.24, 0.17 + 0.02 * i)]
        m.tube(("dark", "orange", "dark")[i], points, 0.009, 6, 4)
        m.strut("copper", points[-1], points[-1] + (points[-1] - points[-2]).normalized() * 0.03, 0.005, 5, 0.001)


def wreck_tank(m):
    r, centre = 0.35, Vector((0, 0, 0.285))
    spots = [(Vector((-0.20, 0.27, 0.12)), 0.27, 0.095), (Vector((0.27, 0.10, 0.20)), 0.20, 0.060), (Vector((0.02, -0.30, 0.18)), 0.24, 0.07),
             (Vector((0.10, 0.33, -0.08)), 0.13, 0.03)]
    tilt = place(*centre) @ Matrix.Rotation(0.5, 4, "X") @ Matrix.Rotation(-0.45, 4, "Y")

    def ball(a, b, lift=0.0):
        n = Vector((math.cos(b) * math.sin(a), math.cos(b) * math.cos(a), math.sin(b)))
        p = n * r
        depth = 0.0
        for spot, size, deep in spots:
            t = (p - spot.normalized() * r).length / size
            if t < 1:
                depth = max(depth, deep * min((1 - t * t) * 1.5, 1.0))  # flacher Grund, deutliche Kante
        return tilt @ (n * (r + lift - depth + 0.003 * noise.noise(n * 6)))
    m.sheet("ball", lambda u, v: ball(-math.tau * u, (v - 0.5) * math.pi), 44, 26)

    def band(b, half, lift, material):
        rows = ((-half, 0.0), (-half * 0.7, lift), (half * 0.7, lift), (half, 0.0))
        m.sheet(material, lambda u, v: ball(-math.tau * u, b + rows[round(v * 3)][0] / r, rows[round(v * 3)][1]), 44, 3)
    band(0.0, 0.020, 0.010, "grey")
    band(0.62, 0.006, 0.0035, "ball")
    band(-0.62, 0.006, 0.0035, "ball")
    for i in range(20):
        a = math.tau * i / 20
        n = (ball(a, 0.0, 0.02) - ball(a, 0.0, 0.0)).normalized()
        p = ball(a, 0.0, 0.009)
        m.screw(along(p, p + n * 0.01) @ UP @ place(0, -0.005, 0), 0.008)
    # Stutzen oben
    m.at = m.at @ tilt
    m.lathe("steel", [(0.074, r - 0.018), (0.078, r - 0.004), (0.078, r + 0.010), (0.050, r + 0.014), (0.036, r + 0.020), (0.036, r + 0.050), (0.046, r + 0.052), (0.046, r + 0.064),
                      (0.030, r + 0.066), (0.026, r + 0.040), (0, r + 0.040)], 22)
    for i in range(6):
        m.screw(turn_z(math.tau * i / 6) @ place(0, 0.062, r + 0.011) @ UP, 0.007)
    # Halterungen am Gürtel, Streben abgebrochen und verbogen
    rng = random.Random(3)
    for i, a in enumerate((0.75, 2.2, 3.6, 5.2)):
        side = turn_z(-a)
        m.slab("grey", (0.085, 0.050, 0.070), side @ place(0, r + 0.010, 0), 0.008)
        m.cylinder("steel", 0.018, 0.100, side @ place(0, r + 0.034, 0) @ ACROSS, 10, 0.003)
        for s in (-1, 1):
            reach = rng.uniform(0.16, 0.36)
            points = [Vector((s * 0.03, r + 0.034, 0)), Vector((s * (0.05 + reach * 0.25), r + 0.06, 0.05 + reach * 0.3)),
                      Vector((s * (0.06 + reach * 0.5), r + 0.10 + rng.uniform(-0.03, 0.05), 0.04 + reach * 0.7))]
            m.tube("white" if i % 2 else "grey", [side @ p for p in points], 0.0135, 9, 4)
            end = side @ points[-1]
            way = (end - side @ points[-2]).normalized()
            torn(m, end - way * 0.004, way, 0.0135, 0.035, rng)
    m.at = place(*SPOT["WreckTank"])
    # Rohr hängt vom Stutzen herab
    top = tilt @ Vector((0, 0, r + 0.055))
    m.tube("copper", [top, top + Vector((0.02, -0.03, 0.05)), top + Vector((0.10, -0.12, 0.04)), top + Vector((0.18, -0.20, -0.06)), top + Vector((0.17, -0.24, -0.16))], 0.009, 8, 4)
    # Folienrest
    def shred(u, v):
        a, b = 3.1 + (u - 0.5) * 0.9, 0.75 - v * 0.75
        p = ball(a, b, 0.012 + 0.030 * abs(noise.noise((u * 5, v * 5, 3))) + 0.05 * v * v)
        return p + Vector((0, 0, 0.02 * noise.noise((u * 8, v * 2, 9))))
    m.sheet("foil", lambda u, v: shred(u, 1 - v), 10, 8, 0.0025)


def torn(m, at, way, radius, length, rng, material="bare", teeth=6):
    """Zackiges Ende eines abgerissenen Rohrs, von beiden Seiten sichtbar."""
    frame = place(*at) @ Vector(way).to_track_quat("Z", "Y").to_matrix().to_4x4()
    bm = bmesh.new()
    base = [[bm.verts.new(frame @ Vector((radius * s * math.sin(math.tau * i / teeth), radius * s * math.cos(math.tau * i / teeth), 0))) for i in range(teeth)] for s in (1.0, 0.94)]
    for i in range(teeth):
        a = math.tau * (i + 0.5 + rng.uniform(-0.2, 0.2)) / teeth
        bend = rng.uniform(0.7, 1.45)
        tip = frame @ Vector((radius * bend * math.sin(a), radius * bend * math.cos(a), length * rng.uniform(0.35, 1.0)))
        j = (i + 1) % teeth
        bm.faces.new((base[0][j], base[0][i], bm.verts.new(tip)))
        bm.faces.new((base[1][i], base[1][j], bm.verts.new(tip)))
    m.add(material, bm)


def wreck_strut(m):
    """Abgebrochenes Landebein, liegt entlang x."""
    rng = random.Random(12)
    r = 0.066
    path = [Vector(p) for p in ((-0.78, 0.035, 0.150), (-0.52, 0.020, 0.105), (-0.25, 0.000, 0.066), (-0.08, -0.004, 0.066), (0.04, 0.006, 0.076), (0.14, 0.045, 0.092))]

    def pipe(u, v, lift=0.0, low=0.0, high=1.0):
        t = (low + (high - low) * v) * (len(path) - 1)
        i = min(int(t), len(path) - 2)
        f = t - i
        p0, p1, p2, p3 = path[max(i - 1, 0)], path[i], path[i + 1], path[min(i + 2, len(path) - 1)]
        c = 0.5 * ((2 * p1) + (p2 - p0) * f + (2 * p0 - 5 * p1 + 4 * p2 - p3) * f * f + (3 * p1 - p0 - 3 * p2 + p3) * f ** 3)
        way = (0.5 * ((p2 - p0) + 2 * (2 * p0 - 5 * p1 + 4 * p2 - p3) * f + 3 * (3 * p1 - p0 - 3 * p2 + p3) * f * f)).normalized()
        side = way.cross(Vector((0, 0, 1))).normalized()
        up = side.cross(way)
        a = math.tau * u
        # Am Knick ist das Rohr eingedrückt.
        crush = dents(c, [(Vector((-0.27, 0, 0.066)), 0.17, 1.0)])
        q = (r + lift) * (1 - 0.42 * crush * max(math.sin(a), 0.0) ** 1.5) * (1 + 0.10 * crush * abs(math.cos(a)))
        return c + side * q * math.cos(a) + up * q * math.sin(a)
    m.sheet("leg", lambda u, v: pipe(-u, v), 22, 26)
    for low, high, lift, name in ((0.905, 0.985, 0.012, "grey"), (0.56, 0.61, 0.007, "orange"), (0.655, 0.675, 0.007, "orange"), (0.12, 0.16, 0.009, "grey")):
        steps = ((0.0, -0.002), (0.0, lift - 0.003), (0.12, lift), (0.88, lift), (1.0, lift - 0.003), (1.0, -0.002))
        m.sheet(name, lambda u, v: pipe(-u, steps[round(v * 5)][0], steps[round(v * 5)][1], low, high), 22, 5)
    start, way = path[0], (path[0] - path[1]).normalized()
    torn(m, start - way * 0.003, way, r, 0.085, rng, teeth=11)
    m.cylinder("gap", r * 0.93, 0.004, place(*(start - way * 0.02)) @ way.to_track_quat("Z", "Y").to_matrix().to_4x4(), 16, 0.001)
    # Kolben, Gelenk und Rest vom Teller
    end = path[-1]
    out = (path[-1] - path[-2]).normalized()
    tip = end + out * 0.50
    tip.z = 0.112
    m.strut("steel", end - out * 0.03, tip, 0.041, 20)
    m.strut("dark", end - out * 0.002, end + out * 0.016, 0.052, 20)
    m.strut("grey", tip - out * 0.045, tip + out * 0.005, 0.056, 18, 0.008)
    m.sphere("steel", 0.058, place(*(tip + out * 0.035)), 18)
    plate = place(*(tip + out * 0.075 + Vector((0, 0, 0.02)))) @ out.to_track_quat("Y", "Z").to_matrix().to_4x4() @ Matrix.Rotation(0.35, 4, "X") @ DOWN

    def dish(u, v):
        a, q = -2.2 + 4.6 * u, 0.02 + (0.205 + 0.02 * noise.noise((u * 9, 1, 1))) * v
        return plate @ Vector((q * math.sin(a), q * math.cos(a), 0.9 * q * q + 0.03 * v * noise.noise((u * 4, v, 6)) - (0.03 if v == 1 else 0.0)))
    m.sheet("grey", dish, 18, 6, 0.008, None, "bare")
    # Halterung mit gerissenen Kabeln
    clamp = pipe(0.25, 0.80, 0.004)
    m.slab("grey", (0.090, 0.060, 0.034), place(*clamp), 0.007)
    for x in (-0.028, 0.028):
        m.screw(place(clamp.x + x, clamp.y, clamp.z + 0.016) @ UP, 0.009)
    for i, (dx, dy, name) in enumerate(((-0.30, 0.20, "dark"), (-0.22, 0.27, "orange"), (-0.36, 0.13, "dark"))):
        q = clamp + Vector((-0.02, 0.028, 0.0))
        points = [clamp, q, q + Vector((dx * 0.3, dy * 0.45, -0.02)), Vector((q.x + dx * 0.62, q.y + dy * 0.8, 0.030)), Vector((q.x + dx, q.y + dy, 0.012 + 0.018 * i))]
        m.tube(name, points, 0.0085, 7, 4)
        for n in range(3):
            w = (points[-1] - points[-2]).normalized() * 0.035 + Vector((0, 0.010 * (n - 1), 0.008 * (n % 2)))
            m.strut("copper", points[-1], points[-1] + w, 0.0022, 4, 0.0004)
    # Seitenstrebe, abgeknickt
    joint = pipe(0.42, 0.45, -0.004)
    m.slab("grey", (0.075, 0.050, 0.050), place(*joint), 0.008)
    arm = [joint, joint + Vector((0.10, -0.10, 0.02)), joint + Vector((0.24, -0.22, 0.0)), joint + Vector((0.33, -0.25, -0.035))]
    m.tube("grey", arm, 0.021, 12, 4)
    torn(m, arm[-1], arm[-1] - arm[-2], 0.021, 0.05, rng, teeth=7)
    m.text("print", "MARS 01", 0.062, None, depth=0.0)
    middle = 0.36

    def on_pipe(p):
        a = 0.09 + p.z / r / math.tau
        return pipe(a, middle - p.x / 1.02 * 1.0, 0.0015)
    m.shift(on_pipe)


# --- Drinnen und Kabel ----------------------------------------------------------------------------------------------

def radio(m):
    w, d, h = 0.34, 0.16, 0.12
    # Gehäuse mit schräger Front
    side = [(-d / 2, 0.008), (d / 2, 0.008), (d / 2, 0.034), (d / 2 - 0.040, h), (-d / 2, h)]
    turn = Matrix(((0, 1, 0, 0), (1, 0, 0, 0), (0, 0, 1, 0), (0, 0, 0, 1)))  # Umriss in YZ, Tiefe entlang x
    bm = bmesh.new()
    left = [bm.verts.new(turn @ Vector((y, -w / 2, z))) for y, z in side]
    right = [bm.verts.new(turn @ Vector((y, w / 2, z))) for y, z in side]
    bm.faces.new(left)
    bm.faces.new(right[::-1])
    for i in range(5):
        j = (i + 1) % 5
        bm.faces.new((left[i], left[j], right[j], right[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bmesh.ops.bevel(bm, geom=list(bm.edges), offset=0.006, segments=2, profile=0.5, affect="EDGES")
    m.add("in_white", bm)
    for x in (-0.135, 0.135):
        for y in (-0.055, 0.055):
            m.cylinder("in_dark", 0.011, 0.010, place(x, y, 0.005), 10, 0.002)
    slope = math.atan2(0.040, h - 0.034)
    face = place(0, d / 2 - 0.020, (h + 0.034) / 2) @ Matrix.Rotation(slope, 4, "X")
    # Von vorn gesehen: links Hörer (+X), rechts Bedienfeld
    panel = face @ place(-0.055, 0, 0)
    m.plate("in_grey", 0.208, 0.076, 0.004, 0.006, panel @ place(0, -0.001, 0), 0.0015, 2)
    m.plate("in_dark", 0.098, 0.040, 0.004, 0.004, panel @ place(0.046, 0.002, 0.011), 0.001, 2)
    screen = panel @ place(0.046, 0.0063, 0.011)
    m.flat("screen_amber", rounded(0.090, 0.032, 0.002, 1), screen)
    m.text("led_amber", "145.80", 0.0175, screen @ place(0.010, 0, 0.004), depth=0.0004)
    for i in range(9):
        z = 0.0025 + 0.0045 * abs(math.sin(i * 1.7))
        m.flat("led_amber", rounded(0.0028, z, 0.0004, 1), screen @ place(0.036 - i * 0.0062, 0.0004, -0.0105))
    m.text("led_amber", "RX", 0.0085, screen @ place(-0.034, 0, 0.0055), depth=0.0004)
    for x, z, r in ((-0.030, 0.012, 0.0135), (-0.068, 0.012, 0.0175)):
        m.disc("in_dark", r + 0.003, 0.003, panel @ place(x - 0.004, 0.002, z), 18, 0.0008)
        m.disc("in_steel", r, 0.014, panel @ place(x - 0.004, 0.003, z), 18, 0.002, top=r * 0.88)
        m.flat("in_orange", rounded(0.002, r * 0.7, 0.0005, 1), panel @ place(x - 0.004, 0.0174, z) @ Matrix.Rotation(0.6, 4, "Y") @ place(0, 0, r * 0.45))
    for i in range(6):
        m.slab("in_orange" if i == 5 else "in_white", (0.0135, 0.006, 0.0095), panel @ place(0.086 - i * 0.0175, 0.004, -0.0225), 0.0015)
    m.text("in_print", "FUNK", 0.0125, panel @ place(-0.060, 0.003, -0.0225), depth=0.0006)
    m.disc("led_amber", 0.0028, 0.004, panel @ place(-0.088, 0.003, -0.0225), 8, 0.0008)
    for x in (-0.0985, 0.0985):
        for z in (-0.032, 0.032):
            m.screw(panel @ place(x, 0.003, z), 0.003, "in_steel")
    # Lautsprecher oben, Tragebügel hinten
    top = place(-0.055, -0.026, h - 0.0005) @ UP
    m.plate("in_grey", 0.150, 0.070, 0.002, 0.008, top, 0.0008, 2)
    for i in range(7):
        m.flat("gap", rounded(0.120, 0.0042, 0.002, 2), top @ place(0, 0.0024, -0.025 + i * 0.0083))
    # Hörer in der Halterung
    cx = 0.118
    cradle = place(cx, 0.004, 0)
    for y in (-0.050, 0.044):
        m.slab("in_grey", (0.052, 0.018, 0.016), cradle @ place(0, y - 0.008, h + 0.003), 0.004)
    grip = [Vector((cx, y, z)) for y, z in ((-0.066, h + 0.022), (-0.045, h + 0.034), (0.0, h + 0.040), (0.045, h + 0.034), (0.064, h + 0.022))]
    m.tube("in_dark", grip, 0.0125, 12, 4)
    for y, tilt in ((-0.062, 0.35), (0.060, -0.35)):
        ear = place(cx, y, h + 0.016) @ Matrix.Rotation(tilt, 4, "X")
        m.lathe("in_dark", [(0, -0.013), (0.019, -0.013), (0.0235, -0.008), (0.0235, 0.004), (0.018, 0.013), (0, 0.016)], 20, ear)
        m.ring("in_orange", 0.0236, 0.0016, ear @ place(0, 0, -0.003), 20, 5)
    m.slab("in_orange", (0.010, 0.026, 0.006), place(cx + 0.0125, 0.0, h + 0.040), 0.002)
    # Spiralkabel vom Hörer zur Seite des Geräts
    points = []
    path = [Vector(p) for p in ((cx + 0.010, 0.073, h + 0.010), (cx + 0.030, 0.094, 0.090), (cx + 0.030, 0.100, 0.045), (cx + 0.012, 0.094, 0.022), (cx - 0.012, 0.082, 0.021))]
    turns = 11
    for i in range(turns * 7 + 1):
        t = i / (turns * 7) * (len(path) - 1)
        n = min(int(t), len(path) - 2)
        p = path[n].lerp(path[n + 1], t - n)
        way = (path[n + 1] - path[n]).normalized()
        a, b = way.orthogonal().normalized(), None
        a = (Vector((1, 0, 0)) - way * way.x).normalized()
        b = way.cross(a)
        turn_ = math.tau * i / 7
        points.append(p + (a * math.cos(turn_) + b * math.sin(turn_)) * 0.0062)
    m.tube("in_dark", points, 0.0019, 4, 1)
    m.slab("in_grey", (0.020, 0.010, 0.014), place(cx - 0.014, d / 2 + 0.001, 0.021), 0.002)
    # Rückseite und Antenne
    back = BACK @ place(0, d / 2, 0.062)
    m.plate("in_grey", 0.26, 0.070, 0.003, 0.006, back @ place(0, -0.001, 0), 0.001, 2)
    for i in range(3):
        m.disc("in_steel", 0.009, 0.012, back @ place(-0.09 + i * 0.03, 0.001, -0.012), 12, 0.002)
    m.strut("in_steel", (-0.150, -0.066, h - 0.002), (-0.150, -0.066, h + 0.016), 0.006, 10, 0.001)
    m.strut("in_dark", (-0.150, -0.066, h + 0.012), (-0.156, -0.070, h + 0.190), 0.0026, 6, 0.0005)
    m.sphere("in_orange", 0.0045, place(-0.156, -0.070, h + 0.190), 8)


def cable(m):
    """1 m entlang +Y, Ursprung am Anfang. Das Spiel zieht es in die Länge, deshalb läuft der Streifen längs."""
    sides, steps, r = 12, 12, 0.022
    for name, first, count in (("rubber_clean", 2, 10), ("in_orange", 0, 2)):
        m.sheet(name, lambda u, v: (r * math.cos(math.tau * (first + count * u) / sides + math.pi / 3), 1.0 - v, r * math.sin(math.tau * (first + count * u) / sides + math.pi / 3)),
                count, steps)


BUILDERS = {"Crate": crate, "CrateLid": crate_lid, "Chute": chute, "PanelFolded": panel_folded, "PanelOpen": panel_open, "Battery": battery,
            "Oxygen": oxygen, "Oven": oven, "Canister": canister, "HabPack": hab_pack, "Stake": stake, "WreckHull": wreck_hull,
            "WreckTank": wreck_tank, "WreckStrut": wreck_strut, "Radio": radio, "Cable": cable}


# --- Zusammenbauen, Backen, Bilder ----------------------------------------------------------------------------------

def uncover(obj, name):
    """Löscht Flächen, die man von nirgends sehen kann, weil sie in anderen Teilen stecken. Spart Platz in der Textur."""
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    tree = BVHTree.FromBMesh(bm)
    rays = []
    for i in range(40):  # gleichmäßig über die Kugel verteilt
        z = 1 - (2 * i + 1) / 40
        a = i * 2.399963
        rays.append(Vector((math.sqrt(1 - z * z) * math.cos(a), math.sqrt(1 - z * z) * math.sin(a), z)))
    floor = SPOT[name].z - 0.02 if PROPS[name][2] else None
    pieces = {f: [] for f in bm.faces}
    for corners in bm.calc_loop_triangles():  # unebene Vierecke: auf den echten Dreiecken messen
        pieces[corners[0].face].append([c.vert.co for c in corners])
    hidden = []
    for f in bm.faces:
        area = f.calc_area()
        steps = 3 if area < 0.002 else 6 if area < 0.03 else 14
        points = []
        for a, b, c in pieces[f]:
            n = (b - a).cross(c - a)
            if n.length < 1e-12:
                continue
            n.normalize()
            for i in range(steps):
                for j in range(steps - i):
                    u, v = (i + 0.25) / steps, (j + 0.25) / steps
                    points.append((a * (1 - u - v) + b * u + c * v, n))
        seen = False
        for p, n in points:
            for ray in rays:
                if ray.dot(n) < 0.03:
                    continue
                start = p + n * 0.0002 + ray * 0.0001
                if tree.ray_cast(start, ray)[0] is None and (floor is None or ray.z > 0 or start.z > floor + 0.6):
                    seen = True
                    break
                if floor is not None and ray.z < 0 and start.z + ray.z * 0.6 > floor and tree.ray_cast(start, ray, 0.6)[0] is None:
                    seen = True
                    break
            if seen:
                break
        if not seen:
            hidden.append(f)
    before = len(bm.faces)
    bmesh.ops.delete(bm, geom=hidden, context="FACES")
    bm.to_mesh(obj.data)
    bm.free()
    print(f"{name}: {len(hidden)} von {before} Flächen sind verdeckt", flush=True)


def build(name, paints):
    m = Props()
    m.at = place(*SPOT[name])
    BUILDERS[name](m)
    m.at = Matrix.Identity(4)
    obj = m.join(name, paints)
    uncover(obj, name)
    corners = np.array([v.co - SPOT[name] for v in obj.data.vertices])
    low, high = corners.min(0), corners.max(0)
    print(f"{name}: {sum(len(p.vertices) - 2 for p in obj.data.polygons)} Dreiecke, x {low[0]:.3f}..{high[0]:.3f}, "
          f"y {low[1]:.3f}..{high[1]:.3f}, z {low[2]:.3f}..{high[2]:.3f}", flush=True)
    return obj


def unwrap(obj):
    """Wie kit.finish, aber jedes Teil bekommt seine eigene Texturdichte."""
    k.select(obj)
    weighted = obj.modifiers.new("weighted", "WEIGHTED_NORMAL")
    weighted.keep_sharp = True
    bpy.ops.object.modifier_apply(modifier="weighted")
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(66), island_margin=0.0, area_weight=0.0, correct_aspect=True, scale_to_bounds=False)
    bpy.ops.uv.select_all(action="SELECT")
    bpy.ops.uv.average_islands_scale()
    bpy.ops.object.mode_set(mode="OBJECT")
    names = list(PROPS)
    layer = obj.data.uv_layers.active.data
    cells = {i for i, s in enumerate(obj.data.materials) if s.name.startswith("cells")}
    small = {i for i, s in enumerate(obj.data.materials) if s.name.endswith("_s")}
    for f in obj.data.polygons:
        i = round(f.center.x / SPACING + (len(names) - 1) / 2)
        dense = PROPS[names[i]][0] * (1.45 if f.material_index in cells else 3.5 if f.material_index in small else 1.0)
        for corner in f.loop_indices:
            layer[corner].uv = layer[corner].uv * dense
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.uv.select_all(action="SELECT")
    bpy.ops.uv.pack_islands(rotate=True, margin_method="FRACTION", margin=0.0012, shape_method="CONCAVE")
    bpy.ops.object.mode_set(mode="OBJECT")
    mesh = obj.data
    uv = np.empty(len(mesh.loops) * 2)
    mesh.uv_layers.active.data.foreach_get("uv", uv)
    uv = uv.reshape(-1, 2)
    mesh.calc_loop_triangles()
    tri = uv[np.array([t.loops[:] for t in mesh.loop_triangles])]
    a, b = tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0]
    used = np.abs(a[:, 0] * b[:, 1] - a[:, 1] * b[:, 0]).sum() / 2
    print(f"zusammen {len(mesh.loop_triangles)} Dreiecke, Textur zu {used * 100:.0f} % gefüllt", flush=True)


def grounds():
    """Boden unter den stehenden Teilen, nur für die Umgebungsschatten."""
    for name, (_, _, stands) in PROPS.items():
        if stands:
            bpy.ops.mesh.primitive_plane_add(size=10, location=SPOT[name])


def bake(obj, paints):
    used = {s.name for s in obj.data.materials}
    r = {}
    for what in ("color", "rough", "metal"):
        for paint in paints.values():
            paint.show(what)
        r[what] = k.bake(obj, "EMIT", SIZE, 4)
    for name, paint in paints.items():
        paint.glow = 1.0 if name in GLOWING and name in used else 0.0
        paint.show("glow")
    glow = k.bake(obj, "EMIT", SIZE, 1)[..., 0]
    for paint in paints.values():
        paint.show(None)
    r["normal"] = k.bake(obj, "NORMAL", SIZE, 4)
    grounds()
    world = bpy.data.worlds.new("world")
    bpy.context.scene.world = world
    world.light_settings.distance = 2.5  # reicht nicht bis zum Nachbarn
    shade = k.bake(obj, "AO", SIZE, 40)[..., 0]
    path = os.path.join(PROJECT, "models", "props")
    k.save(k.to_srgb(r["color"]), path + "_color.png")
    k.save(r["normal"], path + "_normal.png")
    k.save(np.stack((shade, r["rough"][..., 0], r["metal"][..., 0], 1.0 - 0.9 * np.clip(glow, 0, 1)), axis=2), path + "_orm.png")


def split(obj):
    """Trennt das große Objekt wieder in die einzelnen Teile, jedes am Ursprung und mit nur einem Material."""
    mesh = obj.data
    mesh.materials.clear()
    names = list(PROPS)
    owner = np.empty(len(mesh.polygons) * 3)
    mesh.polygons.foreach_get("center", owner)
    owner = np.round(owner.reshape(-1, 3)[:, 0] / SPACING + (len(names) - 1) / 2).astype(int)
    mesh.polygons.foreach_set("material_index", np.zeros(len(owner), dtype=np.int32))
    parts = []
    for i, name in enumerate(names):
        part = obj.copy()
        part.data = mesh.copy()
        bpy.context.collection.objects.link(part)
        bm = bmesh.new()
        bm.from_mesh(part.data)
        bm.faces.ensure_lookup_table()
        bmesh.ops.delete(bm, geom=[bm.faces[f] for f in np.flatnonzero(owner != i)], context="FACES")
        bm.to_mesh(part.data)
        bm.free()
        part.data.transform(place(*-SPOT[name]))
        part.data.update()
        parts.append(part)
    bpy.data.objects.remove(obj)
    bpy.data.orphans_purge()  # sonst sind die Namen noch vergeben
    for part, name in zip(parts, names):
        part.name = part.data.name = name
    return parts


SHOTS = {  # Abstand der Kamera, Mitte, Seiten (Winkel ab vorn, Höhe über dem Horizont)
    "Crate": (2.7, (0, 0, 0.35), ((28, 38), (160, 22))), "CrateLid": (2.5, (0, 0.45, 0), ((25, 42), (200, -35))),
    "Chute": (6.8, (0, 0, 0), ((35, 26), (-60, 18))), "PanelFolded": (1.9, (0, 0, 0.3), ((28, 14), (205, 18))),
    "PanelOpen": (4.7, (0, 0, 0.75), ((28, 12), (205, 10))), "Battery": (1.25, (0, 0, 0.2), ((25, 24), (205, 24))),
    "Oxygen": (1.6, (0, 0, 0.31), ((22, 18), (215, 24))), "Oven": (1.6, (0, 0, 0.31), ((-25, 20), (205, 24))),
    "Canister": (1.15, (0, 0, 0.21), ((28, 18), (140, 24))), "HabPack": (1.9, (0, 0, 0.25), ((28, 20), (150, 24))),
    "Stake": (2.4, (0, 0, 0.55), ((20, 8), (200, 8))), "WreckHull": (3.4, (0, 0, 0.3), ((25, 18), (200, 18))),
    "WreckTank": (1.9, (0, 0, 0.3), ((20, 20), (200, 20))), "WreckStrut": (2.9, (0.05, 0, 0.05), ((25, 28), (200, 28))),
    "Radio": (0.78, (0, 0, 0.09), ((14, 26), (150, 30))), "Cable": (1.7, (0, 0.5, 0), ((60, 25), (240, 25))),
}


def look(names, spots, file, size=420, samples=24):
    """Bilder aller Teile von vorn und hinten, zusammen auf einem Bogen."""
    scene = bpy.context.scene
    for name in names:
        bpy.ops.mesh.primitive_plane_add(size=13, location=spots[name])
        ground = bpy.context.object
        ground.data.materials.append(soil())
        if not PROPS[name][2]:
            ground.location.z -= 3.0 if name in ("CrateLid", "Cable") else 0.0
    world = bpy.data.worlds.new("sky")
    scene.world = world
    world.use_nodes = True
    background = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
    background.inputs[0].default_value = (0.62, 0.42, 0.28, 1)
    background.inputs[1].default_value = 0.75
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    sun.data.energy, sun.data.angle = 3.2, 0.01
    sun.rotation_euler = Vector((0.55, 0.65, 0.55)).to_track_quat("Z", "Y").to_euler()
    bpy.context.collection.objects.link(sun)
    camera = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    bpy.context.collection.objects.link(camera)
    scene.camera = camera
    camera.data.lens = 52
    scene.render.resolution_x, scene.render.resolution_y = size, size
    scene.cycles.samples, scene.cycles.use_denoising = samples, True
    pictures = []
    for name in names:
        reach, middle, views = SHOTS[name]
        for angle, high in views:
            a, b = math.radians(angle), math.radians(high)
            target = spots[name] + Vector(middle)
            camera.location = target + Vector((math.sin(a) * math.cos(b), math.cos(a) * math.cos(b), math.sin(b))) * reach
            camera.rotation_euler = (target - camera.location).to_track_quat("-Z", "Y").to_euler()
            scene.render.filepath = os.path.join(PREVIEW, "part.png")
            bpy.ops.render.render(write_still=True)
            pictures.append(k.load(scene.render.filepath)[..., :3])
    columns = 4 if len(pictures) <= 12 else 8
    while len(pictures) % columns:
        pictures.append(np.zeros_like(pictures[0]))
    rows = [np.concatenate(pictures[i:i + columns], axis=1) for i in range(0, len(pictures), columns)]
    k.save(np.concatenate(rows[::-1], axis=0), os.path.join(PREVIEW, file))


def soil():
    material = bpy.data.materials.get("soil")
    if not material:
        material = bpy.data.materials.new("soil")
        material.use_nodes = True
        shader = next(n for n in material.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
        shader.inputs["Base Color"].default_value = (0.35, 0.13, 0.05, 1)
        shader.inputs["Roughness"].default_value = 0.95
    return material


def baked_material():
    """Material aus den fertigen Texturen, wie im Spiel."""
    material = bpy.data.materials.new("baked")
    material.use_nodes = True
    nodes, links = material.node_tree.nodes, material.node_tree.links
    shader = next(n for n in nodes if n.type == "BSDF_PRINCIPLED")
    pictures = {}
    for what in ("color", "normal", "orm"):
        node = nodes.new("ShaderNodeTexImage")
        node.image = bpy.data.images.load(os.path.join(PROJECT, "models", f"props_{what}.png"))
        node.image.alpha_mode = "CHANNEL_PACKED"
        if what != "color":
            node.image.colorspace_settings.name = "Non-Color"
        pictures[what] = node
    parts = nodes.new("ShaderNodeSeparateColor")
    links.new(pictures["orm"].outputs["Color"], parts.inputs[0])
    shaded = nodes.new("ShaderNodeMix")
    shaded.data_type, shaded.blend_type = "RGBA", "MULTIPLY"
    shaded.inputs[0].default_value = 0.5
    rgba = [s for s in shaded.inputs if s.type == "RGBA"]
    links.new(pictures["color"].outputs[0], rgba[0])
    links.new(parts.outputs[0], rgba[1])
    links.new(next(s for s in shaded.outputs if s.type == "RGBA"), shader.inputs["Base Color"])
    links.new(parts.outputs[1], shader.inputs["Roughness"])
    links.new(parts.outputs[2], shader.inputs["Metallic"])
    bump = nodes.new("ShaderNodeNormalMap")
    links.new(pictures["normal"].outputs[0], bump.inputs["Color"])
    links.new(bump.outputs[0], shader.inputs["Normal"])
    shine = nodes.new("ShaderNodeMapRange")
    shine.inputs["From Min"].default_value, shine.inputs["From Max"].default_value = 1.0, 0.1
    shine.inputs["To Max"].default_value = 1.6
    links.new(pictures["orm"].outputs["Alpha"], shine.inputs["Value"])
    links.new(pictures["color"].outputs[0], shader.inputs["Emission Color"])
    links.new(shine.outputs[0], shader.inputs["Emission Strength"])
    return material


def main():
    k.reset()
    paints = materials()
    # Staubfreie und verschobene Varianten, die nur ein Teil braucht
    paints["crate_orange_lid"] = Worn("crate_orange_lid", (0.72, 0.17, 0.025), 0.48, dust=0.6, grime=0.7, grain=0.0006, variation=0.1, fineness=2.5,
                                      dusty_below=0.42).wear(0.008, 1.0).burn("CrateLid", (0.62, 0.86, 0.05, 0.34), (-0.62, 0.15, 0.05, 0.2))
    paints["rubber_clean"] = Worn("rubber_clean", (0.035, 0.035, 0.04), 0.7, dust=0.35, grain=0.0004, fineness=2.5)
    only = next((a[7:].split(",") for a in sys.argv if a.startswith("--only=")), None)
    names = only or list(PROPS)
    objects = [build(name, paints) for name in names]
    if "--look" in sys.argv:
        for obj in objects:
            k.select(obj)
        look(names, SPOT, os.environ.get("FILE", "look.png"), int(os.environ.get("PX", 420)))
        return
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objects:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    bpy.ops.object.join()
    whole = bpy.context.object
    unwrap(whole)
    if "--shape" not in sys.argv:
        bake(whole, paints)
    parts = split(whole)
    k.export(parts, os.path.join(PROJECT, "models", "props.glb"))
    if PREVIEW:
        for obj in [o for o in bpy.data.objects if o not in parts]:
            bpy.data.objects.remove(obj)
        skin = baked_material()
        for obj, name in zip(parts, names):
            obj.data.materials.append(skin)
            obj.location = SPOT[name]
        look(names, SPOT, "final.png", int(os.environ.get("PX", 420)), 32)


main()
