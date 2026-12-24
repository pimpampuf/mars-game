"""Loch in der Kapselwand und Reparaturkasten für die Startszene. Gehört zu interior.py und wird von dort benutzt.

Das Loch ist eine Karte (models/hole.png): Der Shader der Wand lässt aus, was innerhalb des Umrisses liegt.
u läuft an der Wand entlang nach rechts, v nach oben, in Metern ab der Mitte des Lochs.
Lage von Loch und Kasten stehen auch in scripts/capsule_interior.gd, beide müssen gleich sein.
"""
import math

import kit as k
from kit import bmesh, bpy, place, turn_z
import numpy as np
from mathutils import Matrix, Vector

FACE = 1.985  # Vorderseite der Wandplatten
ANGLE, HEIGHT = -1.088, 1.43
MAP = (0.90, 0.56)  # Ausschnitt der Karte
PIXELS = (900, 560)
CASE_ANGLE, CASE_HEIGHT = math.radians(118.0), 1.40
CASE = (0.40, 0.34, 0.085)  # Breite, Höhe, Tiefe ohne Aufschrift

# Umriss in Zentimetern, danach in der Mitte verbreitert
CORNERS = ((19, 7.5), (14.5, 7.2), (13, 8.8), (9.5, 7.0), (7.2, 8.6), (4.5, 6.2), (1.5, 7.4), (-1.0, 4.6), (-4.2, 5.6),
           (-6.0, 2.6), (-9.5, 2.8), (-11, 0.2), (-14.5, -1.0), (-20, -6.0), (-14.0, -4.6), (-12.2, -6.6), (-9.0, -4.8),
           (-7.0, -7.2), (-3.8, -5.0), (-1.2, -6.4), (1.0, -3.2), (4.0, -3.9), (6.0, -0.9), (9.2, -1.4), (10.8, 1.8),
           (13.8, 2.6), (15.2, 5.2))
# Haarrisse: Ecke, Richtung, Breite in Millimetern, Zahl der Knicke, ob er sich teilt
CRACKS = (((19, 7.5), (10, 4), 3.4, 7, True), ((-20, -6), (-12, -5.5), 3.4, 7, True), ((7.2, 8.6), (2.5, 9), 2.6, 6, True),
          ((-7, -7.2), (-3, -9), 2.6, 6, True), ((13.8, 2.6), (10, -7), 2.0, 6, False), ((-11, 0.2), (-10, 7), 2.0, 6, False),
          ((-4.2, 5.6), (-3.5, 8), 1.6, 5, False), ((4, -3.9), (5, -8), 1.8, 5, False))


def widened(points):
    axis = np.array([math.cos(0.33), math.sin(0.33)])
    across = np.array([-axis[1], axis[0]])
    points = np.asarray(points) / 100
    return np.outer(points @ axis, axis) * 1.12 + np.outer(points @ across - 0.002, across) * 1.75


class Hole:
    """Umriss und Karte des Lochs. Alles kommt aus festen Zufallszahlen und wird immer gleich."""

    def __init__(self):
        self.rng = np.random.default_rng(7)
        self.outline = self._frayed(widened(CORNERS))
        width, height = PIXELS
        u = (np.arange(width) + 0.5) / width * MAP[0] - MAP[0] / 2
        v = (np.arange(height) + 0.5) / height * MAP[1] - MAP[1] / 2
        self.at = np.stack(np.meshgrid(u, v), -1)  # Zeile 0 ist unten, wie in Blender
        away = self._distance()
        self.cracks = np.zeros(away.shape)
        for start, way, size, bends, splits in CRACKS:
            begin = widened([start])[0] * 100
            self._crack(begin, begin + np.array(way), size, bends, splits)
        # Rot = Abstand zum Rand, Grün = Haarrisse, Blau = Flecken, Alpha = wie weit es den Flicken hineinzieht
        self.map = np.stack((np.clip(away / 0.10 + 0.5, 0, 1), self.cracks, self._stains(),
                             0.02 + 0.98 * blurred(np.clip(-away / 0.05, 0, 1) ** 0.6, 17)), -1)

    def _frayed(self, points):
        fine = []
        for p, q in zip(points, np.roll(points, -1, 0)):
            side = np.array([p[1] - q[1], q[0] - p[0]]) / np.linalg.norm(q - p)
            fine.append(p)
            fine += [p + (q - p) * t + side * self.rng.normal(0, 0.0016) for t in (0.3, 0.55, 0.8)]
        return np.array(fine)

    def _segment(self, p, q):
        way = q - p
        t = np.clip(((self.at - p) @ way) / (way @ way), 0, 1)
        return np.linalg.norm(self.at - p - t[..., None] * way, axis=-1), t

    def _distance(self):
        u, v = self.at[..., 0], self.at[..., 1]
        nearest, inside = np.full(u.shape, 9.0), np.zeros(u.shape, bool)
        for p, q in zip(self.outline, np.roll(self.outline, -1, 0)):
            nearest = np.minimum(nearest, self._segment(p, q)[0])
            inside ^= ((p[1] > v) != (q[1] > v)) & (u < (q[0] - p[0]) * (v - p[1]) / (q[1] - p[1] + 1e-12) + p[0])
        return np.where(inside, -nearest, nearest)

    def _crack(self, start, end, size, bends, splits):
        p, q = np.asarray(start) / 100, np.asarray(end) / 100
        side = np.array([p[1] - q[1], q[0] - p[0]])
        points = [p + (q - p) * t + side * self.rng.normal(0, 0.055) * (0 < t < 1) for t in np.linspace(0, 1, bends)]
        for i, (a, b) in enumerate(zip(points, points[1:])):
            near, t = self._segment(a, b)
            thick = size / 1000 * (1 - (i + t) / (len(points) - 1)) + 0.0004
            self.cracks = np.maximum(self.cracks, np.clip(1.5 - near / thick, 0, 1))
        if splits:
            middle = points[len(points) // 2]
            way = (points[-1] - middle) @ np.array([[0.6, 0.62], [-0.62, 0.6]])
            self._crack(middle * 100, middle * 100 + way * 45, size * 0.6, 5, False)

    def _stains(self):
        total = np.zeros(self.at.shape[:2])
        for step, power in ((70, 0.5), (28, 0.3), (9, 0.2)):
            coarse = self.rng.random((total.shape[0] // step + 3, total.shape[1] // step + 3))
            y, x = (np.arange(n) / step for n in total.shape)
            j, i = y.astype(int), x.astype(int)
            s, t = ((3 - 2 * f) * f * f for f in ((y - j)[:, None], (x - i)[None, :]))
            total += power * ((coarse[j][:, i] * (1 - t) + coarse[j][:, i + 1] * t) * (1 - s)
                              + (coarse[j + 1][:, i] * (1 - t) + coarse[j + 1][:, i + 1] * t) * s)
        return np.clip((total - total.mean()) / total.std() * 0.2 + 0.5, 0, 1)


def blurred(array, sigma):
    reach = np.arange(-3 * sigma, 3 * sigma + 1)
    kernel = np.exp(-0.5 * (reach / sigma) ** 2)
    kernel /= kernel.sum()
    for axis in (0, 1):
        array = np.apply_along_axis(lambda line: np.convolve(np.pad(line, 3 * sigma, "edge"), kernel, "valid"), axis, array)
    return array


def on_wall(u, v, radius):
    a = ANGLE + u / FACE
    return Vector((radius * math.sin(a), radius * math.cos(a), HEIGHT + v))


def rim(m, hole):
    """Schnittkante: Wandplatte, Dämmung, Hohlraum, Außenhaut und nach außen gebogene Blechzacken."""
    rng = np.random.default_rng(5)
    line = hole.outline
    count = len(line)
    ahead = np.roll(line, -1, 0) - np.roll(line, 1, 0)
    outward = np.stack((ahead[:, 1], -ahead[:, 0]), -1) / np.linalg.norm(ahead, axis=1)[:, None]
    x, y = line[:, 0], line[:, 1]
    if (x * np.roll(y, -1) - np.roll(x, -1) * y).sum() < 0:
        outward = -outward
    rough = rng.uniform(-1, 1, count)
    middle = on_wall(0, 0, 1.75)

    def face(bm, corners):
        f = bm.faces.new([bm.verts.new(c) for c in corners])
        f.normal_update()
        if f.normal.dot(middle - f.calc_center_median()) < 0:
            f.normal_flip()

    # Radius, Abstand vom Loch weg, davon zufällig, Material bis zur nächsten Zeile
    rings = ((1.9850, 0.0, 0.0, "bare"), (1.9885, 0.0, 0.0, "foam"), (1.9890, 0.006, 0.004, "foam"), (2.0250, 0.008, 0.007, "gap"),
             (2.0260, 0.022, 0.0, "gap"), (2.0560, 0.022, 0.0, "bare"), (2.0570, -0.002, 0.011, "bare"), (2.0615, -0.004, 0.011, "foil"),
             (2.0850, -0.006, 0.016, None))
    for (r0, far0, by0, name), (r1, far1, by1, _) in zip(rings, rings[1:]):
        bm = bmesh.new()
        near = line + outward * (far0 + rough * by0)[:, None]
        back = line + outward * (far1 + rough * by1)[:, None]
        for i in range(count):
            j = (i + 1) % count
            face(bm, (on_wall(*near[i], r0), on_wall(*near[j], r0), on_wall(*back[j], r1), on_wall(*back[i], r1)))
        m.add(name, bm)
    bm = bmesh.new()
    for i in range(0, count, 8):
        a, b = line[i] + outward[i] * 0.004, line[(i + 6) % count] + outward[(i + 6) % count] * 0.004
        inward = -(outward[i] + outward[(i + 6) % count])
        inward /= np.linalg.norm(inward)
        length, curl = rng.uniform(0.012, 0.028), rng.uniform(0.7, 1.4)
        tip = (a + b) / 2 + inward * length + (b - a) * rng.uniform(-0.25, 0.25)
        halfway = [p * 0.45 + tip * 0.55 for p in (a, b)]
        for sheet in (0.0, 0.0012):  # Vorder- und Rückseite
            base = 2.058 + sheet
            bend = base + length * curl * 0.4
            quad = [on_wall(*a, base), on_wall(*b, base), on_wall(*halfway[1], bend), on_wall(*halfway[0], bend)]
            point = [quad[3], quad[2], on_wall(*tip, base + length * curl)]
            for corners in (quad, point):
                face(bm, corners)
                if sheet:
                    bm.faces.ensure_lookup_table()
                    bm.faces[-1].normal_flip()
    m.add("bare", bm)


def case(m):
    """Offener Wandkasten. Der Flicken steckt im Spiel davor, siehe scripts/patch.gd."""
    spot = turn_z(-CASE_ANGLE) @ place(0, FACE, CASE_HEIGHT) @ turn_z(math.pi)  # +y zeigt in den Raum
    width, height, depth = CASE
    m.box("yellow", (width - 0.01, 0.014, height - 0.01), spot @ place(0, 0.016, 0), 0.003)
    m.box("dark", (width - 0.044, 0.006, height - 0.044), spot @ place(0, 0.025, 0), 0.002)
    m.frame("yellow", width, height, 0.022, depth, 0.020, spot @ place(0, 0.008, 0))
    # Aufschrift und Kontrolllampe
    head = spot @ place(0, 0.073, height / 2 + 0.038)
    m.plate("yellow", width, 0.074, 0.065, 0.014, head @ place(0, -0.065, 0), 0.005)
    m.text("print", "REPARATUR", 0.055, head @ place(0.018, 0, -0.001), depth=0.0006)
    m.box("dark", (0.030, 0.006, 0.030), head @ place(-0.172, 0.001, 0), 0.002)
    m.cylinder("led_green", 0.009, 0.008, head @ place(-0.172, 0.005, 0) @ Matrix.Rotation(-math.pi / 2, 4, "X"), 20, 0.003)
    # Warnstreifen auf der Lippe, die den Flicken hält
    lip = spot @ place(0, depth + 0.006, -height / 2 + 0.032)
    m.plate("yellow", width - 0.004, 0.058, 0.010, 0.010, lip, 0.003)
    for i in range(9):
        x = -0.186 + 0.0428 * i
        m.extrude("print", [(x, -0.029), (x + 0.0205, -0.029), (x + 0.0395, 0.029), (x + 0.019, 0.029)], 0.0108, lip, 0)
    for side in (-1, 1):
        m.box("steel", (0.026, 0.034, 0.012), spot @ place(0.105 * side, 0.062, height / 2 - 0.028), 0.003)
        m.box("steel", (0.026, 0.006, 0.044), spot @ place(0.105 * side, 0.077, height / 2 - 0.046), 0.002)
        for z in (-1, 1):
            m.bolt("steel", spot @ place((width / 2 - 0.036) * side, 0.028, (height / 2 - 0.040) * z), 0.008, 0.004)


def shade():
    """Gebogenes Blech vor der Wand rund um den Kasten. Darauf wird sein Schatten gemessen."""
    width, height, columns = 0.66, 0.68, 32
    mesh = bpy.data.meshes.new("Shade")
    points, faces, uvs = [], [], []
    for i in range(columns + 1):
        for j in range(2):
            a = CASE_ANGLE + (i / columns - 0.5) * width / FACE
            points.append(((FACE - 0.002) * math.sin(a), (FACE - 0.002) * math.cos(a), CASE_HEIGHT + 0.03 + (j - 0.5) * height))
            uvs.append((i / columns, j))
    for i in range(columns):
        faces.append((2 * i, 2 * i + 1, 2 * i + 3, 2 * i + 2))
    mesh.from_pydata(points, [], faces)
    layer = mesh.uv_layers.new(name="UVMap")
    for corner in mesh.loops:
        layer.data[corner.index].uv = uvs[corner.vertex_index]
    for polygon in mesh.polygons:
        polygon.use_smooth = True
    middle = mesh.polygons[0]
    if middle.normal.dot(middle.center) > 0:  # Vorderseite in den Raum
        mesh.flip_normals()
    plain = bpy.data.materials.new("plain")
    plain.use_nodes = True
    mesh.materials.append(plain)
    obj = bpy.data.objects.new("Shade", mesh)
    bpy.context.collection.objects.link(obj)
    return obj


def split_wall(room):
    """Trennt die beschädigte Wandplatte und das Stück Hülle dahinter vom Raum ab, Abwicklung und Licht
    bleiben gleich. Nur diese Flächen brauchen im Spiel den Shader mit dem Loch."""
    k.select(room)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="DESELECT")
    bpy.ops.object.mode_set(mode="OBJECT")
    reach = MAP[0] / 2 / FACE
    chosen = 0
    for f in room.data.polygons:
        x, y, z = f.center
        a, r = math.atan2(x, y), math.hypot(x, y)
        plate = 1.975 < r < 2.035 and math.radians(-84.2) < a < math.radians(-51.8) and 1.15 < z < 1.705
        shell = 2.035 < r < 2.05 and abs(a - ANGLE) < reach and 1.2 < z < 2.05
        f.select = plate or shell
        chosen += f.select
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.separate(type="SELECTED")
    bpy.ops.object.mode_set(mode="OBJECT")
    wall = next(o for o in bpy.context.selected_objects if o != room)
    wall.name = wall.data.name = "Wall"
    print("Wand mit Loch:", chosen, "Flächen")
    return wall


def perforate(wall, hole):
    """Macht die Wand auch in Blender am Loch durchsichtig, damit die Sonne auf die Schnittkante scheint."""
    image = bpy.data.images.new("hole", *PIXELS, alpha=True, float_buffer=True, is_data=True)
    image.pixels.foreach_set(hole.map.astype(np.float32).ravel())
    image.pack()
    for slot in wall.material_slots:
        slot.material = slot.material.copy()
        tree = slot.material.node_tree
        output = next(n for n in tree.nodes if n.type == "OUTPUT_MATERIAL")
        solid = output.inputs["Surface"].links[0].from_socket

        def math_node(operation, a, b):
            node = tree.nodes.new("ShaderNodeMath")
            node.operation = operation
            for socket, value in zip(node.inputs, (a, b)):
                if isinstance(value, (int, float)):
                    socket.default_value = value
                else:
                    tree.links.new(value, socket)
            return node.outputs[0]

        split = tree.nodes.new("ShaderNodeSeparateXYZ")
        tree.links.new(tree.nodes.new("ShaderNodeNewGeometry").outputs["Position"], split.inputs[0])
        across = math_node("SUBTRACT", math_node("ARCTAN2", split.outputs["X"], split.outputs["Y"]), ANGLE)
        up = math_node("SUBTRACT", split.outputs["Z"], HEIGHT)
        join = tree.nodes.new("ShaderNodeCombineXYZ")
        tree.links.new(math_node("ADD", math_node("MULTIPLY", across, FACE / MAP[0]), 0.5), join.inputs["X"])
        tree.links.new(math_node("ADD", math_node("DIVIDE", up, MAP[1]), 0.5), join.inputs["Y"])
        picture = tree.nodes.new("ShaderNodeTexImage")
        picture.image = image
        picture.extension = "EXTEND"
        tree.links.new(join.outputs[0], picture.inputs["Vector"])
        red = tree.nodes.new("ShaderNodeSeparateColor")
        tree.links.new(picture.outputs["Color"], red.inputs[0])
        mix = tree.nodes.new("ShaderNodeMixShader")
        tree.links.new(math_node("GREATER_THAN", red.outputs[0], 0.5), mix.inputs[0])
        tree.links.new(tree.nodes.new("ShaderNodeBsdfTransparent").outputs[0], mix.inputs[1])
        tree.links.new(solid, mix.inputs[2])
        tree.links.new(mix.outputs[0], output.inputs["Surface"])
