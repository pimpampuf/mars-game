"""Gewölbte Schalen für den Raumanzug: Körperformen aus Querschnitten und Bleche, die ihnen folgen.

Vorn ist +Y, rechts +X, oben +Z. Winkel zählen von vorn (0) nach rechts (90 Grad).
"""
import math
import os

import bpy

import bmesh
import numpy as np
from kit import Kit
from mathutils import Matrix, Vector, noise


class Form:
    """Querschnitte entlang z: (z, Mitte x, Mitte y, Breite, Tiefe vorn, Tiefe hinten, Kantigkeit)."""

    def __init__(self, keys):
        keys = np.array(sorted(keys), dtype=float)
        self.z, self.values = keys[:, 0], keys[:, 1:]
        step = np.diff(self.z)
        rise = np.diff(self.values, axis=0) / step[:, None]
        slope = np.zeros_like(self.values)
        slope[1:-1] = (rise[:-1] * step[1:, None] + rise[1:] * step[:-1, None]) / (step[1:] + step[:-1])[:, None]
        # An Umkehrpunkten waagerecht, sonst schwingt die Kurve über.
        slope[1:-1][rise[:-1] * rise[1:] <= 0] = 0.0
        slope[0], slope[-1] = rise[0], rise[-1]
        self.slope = slope

    def section(self, z):
        i = int(np.clip(np.searchsorted(self.z, z) - 1, 0, len(self.z) - 2))
        h = self.z[i + 1] - self.z[i]
        t = min(max((z - self.z[i]) / h, 0.0), 1.0)
        return ((2 * t ** 3 - 3 * t ** 2 + 1) * self.values[i] + (t ** 3 - 2 * t ** 2 + t) * h * self.slope[i]
                + (3 * t ** 2 - 2 * t ** 3) * self.values[i + 1] + (t ** 3 - t ** 2) * h * self.slope[i + 1])

    def point(self, z, a):
        x, y, wide, front, back, power = self.section(z)
        s, c = math.sin(a), math.cos(a)
        e = 2.0 / power
        return Vector((x + wide * math.copysign(abs(s) ** e, s),
                       y + (front if c >= 0 else back) * math.copysign(abs(c) ** e, c), z))

    def at(self, z, a, lift):
        """Punkt auf der Form, um `lift` nach außen verschoben."""
        d = 0.004
        low, high = max(z - d, self.z[0]), min(z + d, self.z[-1])
        along = self.point(high, a) - self.point(low, a)
        around = self.point(z, a + 0.03) - self.point(z, a - 0.03)
        out = along.cross(around)
        if out.length < 1e-9:
            out = Vector((0, 0, 1 if z > (self.z[0] + self.z[-1]) / 2 else -1))
        return self.point(z, a) + out.normalized() * lift

    def radius(self, z):
        _, _, wide, front, back, _ = self.section(z)
        return (wide * 2 + front + back) / 4


class Suit(Kit):
    """Baukasten, der sich zu jedem Teil merkt, an welchem Knochen es hängt."""

    font = os.path.join(bpy.utils.resource_path("LOCAL"), "datafiles", "fonts", "Inter.woff2")

    def __init__(self, bones):
        super().__init__()
        self.index = {name: i for i, name in enumerate(bones)}
        self.bone = bones[0]  # Name oder Funktion: Lage -> {Knochen: Anteil}

    def add(self, material, bm, xform=None):
        super().add(material, bm, xform)
        if (self.at @ (xform or Matrix.Identity(4))).determinant() < 0:
            bmesh.ops.reverse_faces(bm, faces=bm.faces)  # gespiegelt
        layer = bm.verts.layers.deform.verify()
        for v in bm.verts:
            share = {self.bone: 1.0} if isinstance(self.bone, str) else self.bone(v.co)
            for name, weight in share.items():
                if weight > 0.003:
                    v[layer][self.index[name]] = weight

    def surface(self, material, rows, closed=True, caps=False):
        """Fläche aus Reihen von Punkten. `closed` schließt jede Reihe zum Ring."""
        bm = bmesh.new()
        grid = [[bm.verts.new(p) for p in row] for row in rows]
        count = len(grid[0])
        for a, b in zip(grid, grid[1:]):
            for i in range(count if closed else count - 1):
                j = (i + 1) % count
                bm.faces.new((a[j], a[i], b[i], b[j]))
        if caps:
            bm.faces.new(grid[0])
            bm.faces.new(grid[-1][::-1])
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-6)
        self.add(material, bm)

    def sleeve(self, material, form, low, high, lift, depth, bevel=0.004, segments=32, rows=6, tuck=0.006):
        """Geschlossene Röhre um die Form. low/high dürfen vom Winkel abhängen."""
        low_at = low if callable(low) else lambda a: low
        high_at = high if callable(high) else lambda a: high
        top = lift + depth
        steps = [(0.0, 0.0, lift - tuck), (0.0, 0.0, top - bevel), (0.0, 0.35 * bevel, top - 0.25 * bevel), (0.0, bevel, top)]
        steps += [(k / rows, 0.0, top) for k in range(1, rows)]
        steps += [(1.0, -bevel, top), (1.0, -0.35 * bevel, top - 0.25 * bevel), (1.0, 0.0, top - bevel), (1.0, 0.0, lift - tuck)]
        angles = [math.tau * i / segments for i in range(segments)]
        self.surface(material, [[form.at(low_at(a) + (high_at(a) - low_at(a)) * t + move, a, out) for a in angles]
                                for t, move, out in steps])

    def cloth(self, material, form, low, high, lift=0.0, folds=0.003, rows=24, segments=32, seed=0.0, caps=False):
        """Stoff mit weichen Falten, die vor allem quer laufen."""
        def out(a, z):
            p = Vector((math.sin(a) * 0.9, math.cos(a) * 0.9 + seed, z * 22.0))
            return lift + folds * (noise.noise(p) + 0.5 * noise.noise(p * 2.3))
        self.surface(material, [[form.at(low + (high - low) * r / rows, math.tau * i / segments,
                                         out(math.tau * i / segments, low + (high - low) * r / rows))
                                 for i in range(segments)] for r in range(rows + 1)], caps=caps)

    def bellows(self, material, form, low, high, lift, bulge, count, segments=32, steps=4):
        """Faltenbalg: runde Wülste mit engen Kerben, wie an den Gelenken echter Raumanzüge."""
        rows = []
        for r in range(count * steps + 1):
            t = (r % steps) / steps
            out = lift + bulge * math.sqrt(max(1.0 - (2.0 * t - 1.0) ** 2, 0.0))
            z = low + (high - low) * r / (count * steps)
            rows.append([form.at(z, math.tau * i / segments, out) for i in range(segments)])
        self.surface(material, rows)

    def outline(self, form, angle, low, high, width_low, width_high, corner, inset=0.0, steps=4, across=8, up=4):
        """Rand eines gewölbten Rechtecks mit runden Ecken als Reihen aus (z, Winkel) von unten nach oben."""
        low, high = low + inset, high - inset
        corner = max(corner - inset, 0.001)
        heights = [corner * (1 - math.cos(math.pi / 2 * k / steps)) for k in range(steps + 1)]
        middle = [corner + (high - low - 2 * corner) * k / up for k in range(1, up)]
        levels = heights + middle + [high - low - h for h in reversed(heights)]
        rows = []
        for level in levels:
            z = low + level
            half = (width_low + (width_high - width_low) * level / (high - low)) / 2 - inset
            edge = min(level, high - low - level)
            if edge < corner:
                half -= corner - math.sqrt(max(corner ** 2 - (corner - edge) ** 2, 0.0))
            half /= max(form.radius(z), 0.01)
            rows.append([(z, angle + half * (2 * c / across - 1)) for c in range(across + 1)])
        return rows

    def plate(self, material, form, angle, low, high, width, lift, depth, corner=0.015, bevel=0.003, crown=0.0,
              width_top=None, across=None, up=None, steps=None, tuck=0.006):
        """Blech, das der Form folgt: runde Ecken, gefaste Kante, auf Wunsch leicht gewölbt."""
        top = width if width_top is None else width_top
        # Kleine Teile brauchen weniger Dreiecke.
        args = dict(across=across or min(max(round(max(width, top) / 0.014), 1), 10), up=up or min(max(round((high - low) / 0.03), 1), 5),
                    steps=steps or (1 if corner < 0.004 else 2 if corner < 0.012 else 4))
        inner = self.outline(form, angle, low, high, width, top, corner, bevel, **args)
        outer = self.outline(form, angle, low, high, width, top, corner, 0.0, **args)
        rows, columns = len(inner), len(inner[0])
        bm = bmesh.new()

        def vert(z, a, out):
            return bm.verts.new(form.at(z, a, out))

        face = []
        for r, row in enumerate(inner):
            v = 1 - (2 * r / (rows - 1) - 1) ** 2
            face.append([vert(z, a, lift + depth + crown * v * (1 - (2 * c / (columns - 1) - 1) ** 2))
                         for c, (z, a) in enumerate(row)])
        for a, b in zip(face, face[1:]):
            for c in range(columns - 1):
                bm.faces.new((a[c + 1], a[c], b[c], b[c + 1]))

        def loop(grid):
            return (grid[0] + [row[-1] for row in grid[1:-1]] + grid[-1][::-1] + [row[0] for row in grid[-2:0:-1]])

        rings = [loop(face), [vert(z, a, lift + depth - bevel) for z, a in loop(outer)],
                 [vert(z, a, lift - tuck) for z, a in loop(outer)]]
        for a, b in zip(rings, rings[1:]):
            for i in range(len(a)):
                j = (i + 1) % len(a)
                bm.faces.new((a[i], a[j], b[j], b[i]))
        self.add(material, bm)

    def panel(self, material, width, height, depth, corner, xform):
        """Ebenes Blech, Vorderseite nach +Y."""
        super().plate(material, width, height, depth, corner, xform, bevel=min(0.003, depth * 0.6), steps=5)

    def rim(self, material, form, angle, low, high, width, corner, border, lift, depth, bevel=0.003, across=16, up=8, steps=8):
        """Rahmen um ein gewölbtes Fenster."""
        def loop(inset, out):
            grid = self.outline(form, angle, low, high, width, width, corner, inset, across=across, up=up, steps=steps)
            points = grid[0] + [row[-1] for row in grid[1:-1]] + grid[-1][::-1] + [row[0] for row in grid[-2:0:-1]]
            return [form.at(z, a, out) for z, a in points]

        self.surface(material, [loop(border, lift - 0.006), loop(border, lift + depth - bevel), loop(border - bevel, lift + depth),
                                loop(bevel, lift + depth), loop(0.0, lift + depth - bevel), loop(0.0, lift - 0.006)])

    def patch(self, material, body, size, form, angle, z, lift, depth=0.0015):
        """Aufschrift, die der Form folgt."""
        self.text(material, body, size)
        _, bm = self.parts[-1]
        around = form.radius(z)
        for v in bm.verts:
            v.co = form.at(z + v.co.z, angle + v.co.x / around, lift + max(v.co.y, 0.0) + depth)

    def join(self, name, materials, angle=35.0):
        obj = super().join(name, materials, angle)
        for bone in self.index:
            obj.vertex_groups.new(name=bone)
        return obj


def smooth(low, high, x):
    t = min(max((x - low) / (high - low), 0.0), 1.0)
    return t * t * (3.0 - 2.0 * t)
