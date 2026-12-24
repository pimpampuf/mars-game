"""Bausteine für die Kapsel-Modelle: Formen, Materialien und das Backen der Texturen.

In Blender ist oben +Z und die Luke zeigt nach +Y. Im Spiel wird daraus oben +Y, Luke -Z.
"""
import math
import os
import time

import bpy  # muss zuerst geladen werden, die anderen Blender-Module gibt es erst danach

import addon_utils
import bmesh
import numpy as np
from mathutils import Matrix, Vector

DUST = (0.47, 0.16, 0.06)


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    addon_utils.enable("cycles")
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    return scene


def turn_z(angle):
    return Matrix.Rotation(angle, 4, "Z")


def place(x=0.0, y=0.0, z=0.0):
    return Matrix.Translation((x, y, z))


def along(a, b):
    """Matrix, deren Z-Achse von a nach b zeigt, mit Ursprung in der Mitte."""
    a, b = Vector(a), Vector(b)
    return Matrix.Translation((a + b) / 2) @ (b - a).to_track_quat("Z", "Y").to_matrix().to_4x4()


class Kit:
    """Sammelt Teile. Jedes Teil ist ein bmesh mit einem Material."""

    font = None  # Schriftdatei, sonst Blenders Standardschrift

    def __init__(self):
        self.parts = []
        self.at = Matrix.Identity(4)  # Lage, die für alle neuen Teile gilt

    def add(self, material, bm, xform=None):
        bm.transform(self.at @ (xform or Matrix.Identity(4)))
        self.parts.append((material, bm))

    def box(self, material, size, xform=None, bevel=0.01, segments=2):
        bm = bmesh.new()
        bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Diagonal((*size, 1.0)))
        self._bevel(bm, bevel, segments)
        self.add(material, bm, xform)

    def plate(self, material, width, height, depth, corner, xform=None, bevel=0.006, steps=6):
        """Rechteck mit runden Ecken in der XZ-Ebene, Vorderseite nach +Y."""
        self.extrude(material, rounded(width, height, corner, steps), depth, xform, bevel)

    def frame(self, material, width, height, border, depth, corner, xform=None, steps=6):
        """Rahmen mit offener Mitte in der XZ-Ebene."""
        outer = rounded(width, height, corner, steps)
        inner = rounded(width - 2 * border, height - 2 * border, max(corner - border * 0.6, 0.005), steps)
        bm = bmesh.new()
        rings = []
        lip = min(0.006, border * 0.25)
        for points, y, inset in ((outer, 0.0, 0), (outer, depth - lip, 0), (outer, depth, lip), (inner, depth, -lip),
                                 (inner, depth - lip, 0), (inner, 0.0, 0)):
            scale_x = 1.0 - 2.0 * inset / width
            scale_z = 1.0 - 2.0 * inset / height
            rings.append([bm.verts.new((x * scale_x, y, z * scale_z)) for x, z in points])
        for a, b in zip(rings, rings[1:]):
            for i in range(len(a)):
                j = (i + 1) % len(a)
                bm.faces.new((a[i], a[j], b[j], b[i]))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        self.add(material, bm, xform)

    def extrude(self, material, outline, depth, xform=None, bevel=0.006):
        bm = bmesh.new()
        back = [bm.verts.new((x, 0.0, z)) for x, z in outline]
        front = [bm.verts.new((x, depth, z)) for x, z in outline]
        bm.faces.new(back)
        top = bm.faces.new(front[::-1])
        for i in range(len(back)):
            j = (i + 1) % len(back)
            bm.faces.new((back[j], back[i], front[i], front[j]))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        if bevel > 0:
            bmesh.ops.bevel(bm, geom=list(top.edges), offset=bevel, segments=2, profile=0.5, affect="EDGES")
        self.add(material, bm, xform)

    def lathe(self, material, profile, segments=48, xform=None, start=0.0, sweep=math.tau):
        """Dreht ein Profil aus (Radius, Höhe) um die Z-Achse. Von innen unten nach außen oben."""
        bm = bmesh.new()
        closed = sweep > math.tau - 1e-6
        count = segments if closed else segments + 1
        rings = []
        for radius, z in profile:
            if radius < 1e-6:
                rings.append([bm.verts.new((0, 0, z))] * count)
            else:
                rings.append([bm.verts.new((radius * math.sin(start + sweep * i / segments),
                                            radius * math.cos(start + sweep * i / segments), z)) for i in range(count)])
        for a, b in zip(rings, rings[1:]):
            for i in range(segments):
                j = (i + 1) % count
                corners = []
                for v in (a[i], a[j], b[j], b[i]):
                    if v not in corners:
                        corners.append(v)
                if len(corners) > 2:
                    bm.faces.new(corners)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        self.add(material, bm, xform)

    def cylinder(self, material, radius, height, xform=None, segments=24, bevel=0.006, top=None):
        top = radius if top is None else top
        b = min(bevel, height * 0.3, radius * 0.4)
        h = height / 2
        self.lathe(material, [(0, -h), (radius - b, -h), (radius, -h + b), (top, h - b), (top - b, h), (0, h)], segments, xform)

    def strut(self, material, a, b, radius, segments=14, bevel=0.004):
        self.cylinder(material, radius, (Vector(b) - Vector(a)).length, along(a, b), segments, bevel)

    def sphere(self, material, radius, xform=None, segments=32, squash=1.0):
        rows = segments // 2
        self.lathe(material, [(radius * math.sin(math.pi * i / rows), -radius * math.cos(math.pi * i / rows) * squash)
                              for i in range(rows + 1)], segments, xform)

    def ring(self, material, radius, thickness, xform=None, segments=48, sides=12):
        self.lathe(material, [(radius + thickness * math.cos(math.tau * i / sides), thickness * math.sin(math.tau * i / sides))
                              for i in range(sides + 1)], segments, xform)

    def tube(self, material, points, radius, sides=10, smooth=5):
        """Rohr entlang von Punkten, Ecken werden abgerundet (Catmull-Rom)."""
        pts = [Vector(p) for p in points]
        if smooth > 1 and len(pts) > 2:
            fine = []
            for i in range(len(pts) - 1):
                p0, p1, p2, p3 = pts[max(i - 1, 0)], pts[i], pts[i + 1], pts[min(i + 2, len(pts) - 1)]
                for k in range(smooth):
                    t = k / smooth
                    fine.append(0.5 * ((2 * p1) + (p2 - p0) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t
                                       + (3 * p1 - p0 - 3 * p2 + p3) * t ** 3))
            pts = fine + [pts[-1]]
        bm = bmesh.new()
        rings = []
        side = None
        for i, p in enumerate(pts):
            direction = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
            if side is None:
                side = direction.orthogonal().normalized()
            side = (side - direction * side.dot(direction)).normalized()
            up = direction.cross(side)
            rings.append([bm.verts.new(p + (side * math.cos(math.tau * k / sides) + up * math.sin(math.tau * k / sides)) * radius)
                          for k in range(sides)])
        for a, b in zip(rings, rings[1:]):
            for k in range(sides):
                bm.faces.new((a[k], a[(k + 1) % sides], b[(k + 1) % sides], b[k]))
        bm.faces.new(rings[0][::-1])
        bm.faces.new(rings[-1])
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        self.add(material, bm)

    def bolt(self, material, xform, radius=0.014, height=0.008):
        """Schraubenkopf, zeigt nach +Y."""
        lay = Matrix.Rotation(-math.pi / 2, 4, "X")
        self.lathe(material, [(radius, 0), (radius * 0.85, height), (0, height)], 6, xform @ lay)

    def curved_plate(self, material, radius, z_low, z_high, a_low, a_high, depth=0.02, top_radius=None, bevel=0.008,
                     columns=8, inward=False):
        """Gebogenes Blech auf einem Zylinder oder Kegel, Winkel ab +Y. Außenkante leicht gefast.
        Mit `inward` steht es nach innen vor statt nach außen."""
        sign = -1.0 if inward else 1.0
        top_radius = radius if top_radius is None else top_radius
        bm = bmesh.new()

        def point(a, z, out):
            t = (z - z_low) / (z_high - z_low)
            r = radius + (top_radius - radius) * t + out * sign
            return bm.verts.new((r * math.sin(a), r * math.cos(a), z))

        da = bevel / radius
        rows = [(z_low, 0.0, 0.0), (z_low, depth - bevel, 0.0), (z_low + bevel, depth, da), (z_high - bevel, depth, da),
                (z_high, depth - bevel, 0.0), (z_high, 0.0, 0.0)]
        grid = []
        for z, out, inset in rows:
            row = [point(a_low, z, 0.0), point(a_low, z, max(out - (bevel if inset else 0), 0.0))] if inset else \
                  [point(a_low, z, 0.0), point(a_low, z, out)]
            for c in range(columns + 1):
                a = a_low + inset + (a_high - a_low - 2 * inset) * c / columns
                row.append(point(a, z, out))
            row += [point(a_high, z, max(out - (bevel if inset else 0), 0.0)), point(a_high, z, 0.0)] if inset else \
                   [point(a_high, z, out), point(a_high, z, 0.0)]
            grid.append(row)
        for a, b in zip(grid, grid[1:]):
            for i in range(len(a) - 1):
                bm.faces.new((a[i], a[i + 1], b[i + 1], b[i]))
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        # Ob die Vorderseite richtig herum ist, zeigt die Summe über alle Flächen. Einzelne Flächen
        # täuschen: Bei schmalen Blechen sind die Seitenkanten am größten.
        facing = 0.0
        for f in bm.faces:
            f.normal_update()
            middle = f.calc_center_median()
            facing += (f.normal.x * middle.x + f.normal.y * middle.y) * f.calc_area()
        if facing * sign < 0:
            bmesh.ops.reverse_faces(bm, faces=bm.faces)
        self.add(material, bm)

    def foil(self, material, width, height, xform, columns, rows, depth=0.02, seed=0, puff=0.02):
        """Zerknitterte Folie in der XZ-Ebene, nach außen gewölbt, Ränder liegen an."""
        from mathutils import noise
        bm = bmesh.new()
        grid = []
        for r in range(rows + 1):
            line = []
            for c in range(columns + 1):
                u, v = c / columns, r / rows
                edge = min(min(u, 1 - u) * width, min(v, 1 - v) * height)
                hold = min(edge / 0.07, 1.0)
                p = Vector((u * width * 5 + seed * 7.3, v * height * 5, seed * 3.1))
                wrinkle = noise.noise(p) * 0.5 + abs(noise.noise(p * 2.7)) * 0.5 - 0.15
                line.append(bm.verts.new(((u - 0.5) * width, hold * (puff + depth * wrinkle * 2.0), (v - 0.5) * height)))
            grid.append(line)
        for a, b in zip(grid, grid[1:]):
            for c in range(columns):
                bm.faces.new((a[c + 1], a[c], b[c], b[c + 1]))
        self.add(material, bm, xform)

    def text(self, material, body, size, xform=None, radius=None, depth=0.003):
        """Aufschrift in der XZ-Ebene, lesbar von +Y aus. Mit `radius` um einen Zylinder gebogen."""
        curve = bpy.data.curves.new("text", "FONT")
        curve.body = body
        curve.size = size
        curve.align_x, curve.align_y = "CENTER", "CENTER"
        curve.resolution_u = 3
        if self.font:
            curve.font = bpy.data.fonts.load(self.font, check_existing=True)
            curve.offset = size * 0.018  # etwas fetter
        holder = bpy.data.objects.new("text", curve)
        bpy.context.collection.objects.link(holder)
        bpy.context.view_layer.update()
        mesh = bpy.data.meshes.new_from_object(holder.evaluated_get(bpy.context.evaluated_depsgraph_get()))
        bm = bmesh.new()
        bm.from_mesh(mesh)
        bpy.data.objects.remove(holder)
        for v in bm.verts:
            x, z = -v.co.x, v.co.y
            v.co = (radius * math.sin(x / radius), radius * math.cos(x / radius) + depth, z) if radius else (x, depth, z)
        self.add(material, bm, xform)

    @staticmethod
    def _bevel(bm, offset, segments):
        if offset > 0:
            bmesh.ops.bevel(bm, geom=list(bm.edges), offset=offset, segments=segments, profile=0.5, affect="EDGES")

    def join(self, name, materials, angle=35.0):
        """Fügt alles zu einem Objekt zusammen, mit weichen Kanten und eigener Textur-Abwicklung."""
        mesh = bpy.data.meshes.new(name)
        slots = []
        whole = bmesh.new()
        whole.verts.layers.deform.verify()
        for material, bm in self.parts:
            if material not in slots:
                slots.append(material)
            for f in bm.faces:
                f.material_index = slots.index(material)
                f.smooth = True
            part = bpy.data.meshes.new("part")
            bm.to_mesh(part)
            bm.free()
            whole.from_mesh(part)
            bpy.data.meshes.remove(part)
        whole.to_mesh(mesh)
        whole.free()
        for slot in slots:
            mesh.materials.append(materials[slot].material)
        mesh.set_sharp_from_angle(angle=math.radians(angle))
        obj = bpy.data.objects.new(name, mesh)
        bpy.context.collection.objects.link(obj)
        self.parts = []
        return obj


def rounded(width, height, corner, steps):
    points = []
    for k, (sx, sz) in enumerate(((1, 1), (-1, 1), (-1, -1), (1, -1))):
        for i in range(steps + 1):
            a = math.pi / 2 * (k + i / steps)
            points.append((sx * (width / 2 - corner) + corner * math.cos(a), sz * (height / 2 - corner) + corner * math.sin(a)))
    return points


def select(obj):
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj


def finish(obj, margin=0.002):
    """Glatte Übergänge an gefasten Kanten und überlappungsfreie Textur-Abwicklung."""
    select(obj)
    weighted = obj.modifiers.new("weighted", "WEIGHTED_NORMAL")
    weighted.keep_sharp = True
    bpy.ops.object.modifier_apply(modifier="weighted")
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(60), island_margin=margin, area_weight=0.0, correct_aspect=True,
                             scale_to_bounds=False)
    bpy.ops.uv.select_all(action="SELECT")
    bpy.ops.uv.average_islands_scale()
    bpy.ops.uv.pack_islands(rotate=True, margin_method="FRACTION", margin=margin)
    bpy.ops.object.mode_set(mode="OBJECT")
    print(obj.name, sum(len(p.vertices) - 2 for p in obj.data.polygons), "Dreiecke")


class Paint:
    """Material aus Rechenmustern. Farbe, Rauheit und Metall lassen sich einzeln ausgeben."""

    def __init__(self, name, color, roughness, metal=0.0, dust=1.0, grime=0.0, crinkle=0.0, grain=0.0, streaks=0.0,
                 variation=0.0, emission=0.0, studs=0.0, weave=0.0, fineness=1.0, dusty_below=1.7):
        self.fineness = fineness  # größer = feinere Muster, für kleine Dinge wie den Anzug
        self.material = bpy.data.materials.new(name)
        self.material.use_nodes = True
        tree = self.material.node_tree
        self.nodes, self.links = tree.nodes, tree.links
        self.shader = next(n for n in self.nodes if n.type == "BSDF_PRINCIPLED")
        self.output = next(n for n in self.nodes if n.type == "OUTPUT_MATERIAL")
        self.place = self.nodes.new("ShaderNodeNewGeometry")
        spots = self.noise(3.0, 5.0)
        base = self.value_color(color)
        if variation:
            base = self.mix(self.ramp(self.noise(1.7, 3.0), 0.35, 0.7), base, tuple(c * (1 - variation) for c in color))
        if streaks:
            lines = self.noise(1.0, 4.0, stretch=(9.0, 9.0, 0.7))
            base = self.mix(self.math("MULTIPLY", self.ramp(lines, 0.52, 0.78), streaks), base, (0.16, 0.09, 0.055))
        if grime:
            hidden = self.nodes.new("ShaderNodeAmbientOcclusion")
            hidden.inputs["Distance"].default_value = 0.12 / fineness
            hidden.samples = 4
            corner = self.math("MULTIPLY", self.ramp(hidden.outputs["AO"], 0.95, 0.35), self.math("ADD", spots, 0.35))
            base = self.mix(self.math("MULTIPLY", corner, grime), base, (0.13, 0.07, 0.045))
        rough = self.math("ADD", self.math("MULTIPLY", self.math("SUBTRACT", self.noise(6.0, 4.0), 0.5), 0.25), roughness)
        shine = metal
        if dust:
            up = self.nodes.new("ShaderNodeSeparateXYZ")
            self.links.new(self.place.outputs["Normal"], up.inputs[0])
            height = self.nodes.new("ShaderNodeSeparateXYZ")
            self.links.new(self.place.outputs["Position"], height.inputs[0])
            low = self.ramp(height.outputs["Z"], dusty_below, 0.1)
            lying = self.math("MULTIPLY", self.ramp(up.outputs["Z"], 0.35, 0.95), 0.55)
            amount = self.math("ADD", self.math("MULTIPLY", low, 0.75), lying)
            amount = self.math("MULTIPLY", amount, self.ramp(self.noise(4.5, 6.0), 0.28, 0.62))
            amount = self.math("MULTIPLY", self.math("ADD", amount, self.math("MULTIPLY", self.ramp(spots, 0.5, 0.8), 0.10)), dust)
            base = self.mix(amount, base, DUST)
            rough = self.mix_value(amount, rough, 0.95)
            shine = self.mix_value(amount, metal, 0.0)
        self.color, self.rough, self.metal = base, rough, shine
        self.connect(base, "Base Color")
        self.connect(rough, "Roughness")
        self.connect(shine, "Metallic")
        if emission:
            self.shader.inputs["Emission Color"].default_value = (*color, 1)
            self.shader.inputs["Emission Strength"].default_value = emission
        if crinkle or grain or studs or weave:
            normal = None
            if studs:  # Noppen wie auf einer Gummimatte
                dots = self.nodes.new("ShaderNodeTexVoronoi")
                dots.inputs["Scale"].default_value = 17.0
                dots.inputs["Randomness"].default_value = 0.0
                self.links.new(self.place.outputs["Position"], dots.inputs["Vector"])
                normal = self.bump(self.ramp(dots.outputs["Distance"], 0.42, 0.30), studs, normal)
            if weave:  # Stoff: feine Noppen und weiche Beulen
                normal = self.bump(self.noise(7.0, 2.0), weave * 6.0, normal)
                normal = self.bump(self.noise(180.0, 1.0), weave, normal)
            if crinkle:
                bend = self.noise(2.5, 2.0, output=1)
                facets = self.nodes.new("ShaderNodeTexVoronoi")
                facets.distance = "MANHATTAN"
                facets.inputs["Scale"].default_value = 8.0
                facets.inputs["Randomness"].default_value = 1.0
                mixed = self.nodes.new("ShaderNodeVectorMath")
                mixed.operation = "MULTIPLY_ADD"
                mixed.inputs[1].default_value = (0.45,) * 3
                self.links.new(bend, mixed.inputs[0])
                self.links.new(self.place.outputs["Position"], mixed.inputs[2])
                self.links.new(mixed.outputs[0], facets.inputs["Vector"])
                normal = self.bump(facets.outputs["Distance"], crinkle, normal)
                # Knicke: Rauschen, an der Mitte gespiegelt, ergibt scharfe Grate.
                for scale, share in ((7.0, 0.8), (19.0, 0.32)):
                    ridge = self.math("ABSOLUTE", self.math("SUBTRACT", self.noise(scale, 2.0), 0.5), 0.0)
                    normal = self.bump(ridge, crinkle * share, normal)
            if grain:
                normal = self.bump(self.noise(60.0, 4.0), grain, normal)
            self.links.new(normal, self.shader.inputs["Normal"])

    def connect(self, value, socket):
        if isinstance(value, (int, float)):
            self.shader.inputs[socket].default_value = value
        else:
            self.links.new(value, self.shader.inputs[socket])

    def value_color(self, color):
        node = self.nodes.new("ShaderNodeRGB")
        node.outputs[0].default_value = (*color, 1)
        return node.outputs[0]

    def noise(self, scale, detail, stretch=None, output=0):
        node = self.nodes.new("ShaderNodeTexNoise")
        node.inputs["Scale"].default_value = scale * self.fineness
        node.inputs["Detail"].default_value = detail
        source = self.place.outputs["Position"]
        if stretch:
            mapping = self.nodes.new("ShaderNodeMapping")
            mapping.inputs["Scale"].default_value = stretch
            self.links.new(source, mapping.inputs["Vector"])
            source = mapping.outputs["Vector"]
        self.links.new(source, node.inputs["Vector"])
        return node.outputs[output]

    def ramp(self, value, low, high):
        node = self.nodes.new("ShaderNodeMapRange")
        node.interpolation_type = "SMOOTHSTEP"
        node.inputs["From Min"].default_value = low
        node.inputs["From Max"].default_value = high
        self.links.new(value, node.inputs["Value"])
        return node.outputs["Result"]

    def math(self, operation, a, b):
        node = self.nodes.new("ShaderNodeMath")
        node.operation = operation
        node.use_clamp = operation == "ADD"
        for k, v in enumerate((a, b)):
            if isinstance(v, (int, float)):
                node.inputs[k].default_value = v
            else:
                self.links.new(v, node.inputs[k])
        return node.outputs[0]

    def mix(self, factor, a, b):
        node = self.nodes.new("ShaderNodeMix")
        node.data_type = "RGBA"
        self.links.new(factor, node.inputs["Factor"])
        for name, v in (("A", a), ("B", b)):
            socket = next(s for s in node.inputs if s.name == name and s.type == "RGBA")
            if isinstance(v, tuple):
                socket.default_value = (*v, 1)
            else:
                self.links.new(v, socket)
        return next(s for s in node.outputs if s.type == "RGBA")

    def mix_value(self, factor, a, b):
        node = self.nodes.new("ShaderNodeMix")
        node.data_type = "FLOAT"
        for socket, v in ((node.inputs[0], factor), (node.inputs[2], a), (node.inputs[3], b)):
            if isinstance(v, (int, float)):
                socket.default_value = v
            else:
                self.links.new(v, socket)
        return node.outputs[0]

    def bump(self, height, distance, normal):
        node = self.nodes.new("ShaderNodeBump")
        node.inputs["Strength"].default_value = 1.0
        node.inputs["Distance"].default_value = distance
        self.links.new(height, node.inputs["Height"])
        if normal:
            self.links.new(normal, node.inputs["Normal"])
        return node.outputs["Normal"]

    def show(self, what):
        """Gibt nur einen Wert als Leuchten aus, None stellt das normale Material her."""
        if what is None:
            self.links.new(self.shader.outputs[0], self.output.inputs["Surface"])
            return
        value = getattr(self, what)
        emission = self.nodes.get("only") or self.nodes.new("ShaderNodeEmission")
        emission.name = "only"
        for link in list(emission.inputs["Color"].links):
            self.links.remove(link)
        if isinstance(value, (int, float)):
            emission.inputs["Color"].default_value = (value, value, value, 1)
        else:
            self.links.new(value, emission.inputs["Color"])
        self.links.new(emission.outputs[0], self.output.inputs["Surface"])


def bake(obj, kind, size, samples, **options):
    """Backt eine Eigenschaft in ein neues Bild und gibt die Werte zurück (linear)."""
    scene = bpy.context.scene
    scene.cycles.samples = samples
    started = time.time()
    image = bpy.data.images.new("bake", size, size, alpha=False, float_buffer=True, is_data=True)
    for material in obj.data.materials:
        nodes = material.node_tree.nodes
        target = nodes.get("target") or nodes.new("ShaderNodeTexImage")
        target.name = "target"
        target.image = image
        nodes.active = target
    select(obj)
    bpy.ops.object.bake(type=kind, margin=10, **options)
    data = np.empty(size * size * 4, dtype=np.float32)
    image.pixels.foreach_get(data)
    bpy.data.images.remove(image)
    print(f"{obj.name} {kind} {size}: {time.time() - started:.0f} s", flush=True)
    return data.reshape(size, size, 4)[..., :3]


def enlarge(array, factor):
    """Vergrößert weich, für Werte wie Umgebungsschatten, die wenig Auflösung brauchen."""
    size = array.shape[0]
    at = (np.arange(size * factor) + 0.5) / factor - 0.5
    low = np.clip(np.floor(at).astype(int), 0, size - 1)
    high = np.minimum(low + 1, size - 1)
    t = np.clip(at - low, 0.0, 1.0)
    rows = array[low] * (1 - t)[:, None, None] + array[high] * t[:, None, None]
    return rows[:, low] * (1 - t)[None, :, None] + rows[:, high] * t[None, :, None]


def to_srgb(linear):
    linear = np.clip(linear, 0.0, 1.0)
    return np.where(linear <= 0.0031308, linear * 12.92, 1.055 * linear ** (1 / 2.4) - 0.055)


def save(array, path):
    height, width = array.shape[:2]
    has_alpha = array.shape[2] == 4
    image = bpy.data.images.new("out", width, height, alpha=has_alpha, is_data=True)
    if has_alpha:
        image.alpha_mode = "CHANNEL_PACKED"
    rgba = np.ones((height, width, 4), dtype=np.float32)
    rgba[..., : array.shape[2]] = np.clip(array, 0.0, 1.0)
    image.pixels.foreach_set(rgba.ravel())
    image.filepath_raw = path
    image.file_format = "PNG"
    image.save()
    bpy.data.images.remove(image)
    print(os.path.basename(path), os.path.getsize(path) // 1024, "KB")


def load(path):
    image = bpy.data.images.load(path)
    image.colorspace_settings.name = "Non-Color"
    image.alpha_mode = "CHANNEL_PACKED"
    data = np.empty(image.size[0] * image.size[1] * 4, dtype=np.float32)
    image.pixels.foreach_get(data)
    return data.reshape(image.size[1], image.size[0], 4)


def export(objects, path):
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objects:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    bpy.ops.export_scene.gltf(filepath=path, use_selection=True, export_materials="NONE", export_tangents=False,
                              export_animations=False)
    print(os.path.basename(path), os.path.getsize(path) // 1024, "KB")
