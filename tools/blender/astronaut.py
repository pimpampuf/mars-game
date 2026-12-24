"""Baut den Astronauten: NASA-Marsanzug Z2 mit Skelett, rötlichem Staub und eigenem Abzeichen.

Quelle: "Z2 Spacesuit" aus https://github.com/nasa/NASA-3D-Resources (frei, ohne
Urheberrecht). Die Datei dort ist Draco-gepackt und muss vorher entpackt werden, z. B.
mit gltf-transform.
Aufruf: python astronaut.py <z2.glb entpackt> <Projektordner> [Testbild-Ordner]
"""
import math
import os
import sys

import bpy  # muss zuerst geladen werden, die anderen Blender-Module gibt es erst danach

import addon_utils
import bmesh
import numpy as np
from mathutils import Euler, Matrix, Vector

SOURCE, PROJECT = sys.argv[1], sys.argv[2]
PREVIEW = sys.argv[3] if len(sys.argv) > 3 else None
OUT = os.path.join(PROJECT, "models")
SIZE = 2048
SCALE = 1.86 / 1.93

# Gelenke der linken Seite (+x) in Metern, Blick nach -Y, wie in der Quelle.
HIP, KNEE, ANKLE, TOE = (0.135, -0.02, 0.93), (0.175, -0.035, 0.51), (0.205, 0.0, 0.20), (0.21, -0.2, 0.04)
SHOULDER, ELBOW, WRIST, FINGERS = (0.235, -0.03, 1.50), (0.31, -0.225, 1.37), (0.29, -0.43, 1.20), (0.28, -0.6, 1.06)


def image_array(image):
    data = np.empty(image.size[0] * image.size[1] * 4, dtype=np.float32)
    image.pixels.foreach_get(data)
    return data.reshape(image.size[1], image.size[0], 4)


def new_image(name, array=None, size=SIZE, data=False):
    image = bpy.data.images.new(name, size, size, alpha=False, float_buffer=False, is_data=data)
    if array is not None:
        rgba = np.ones((size, size, 4), dtype=np.float32)
        rgba[..., :3] = array
        image.pixels.foreach_set(rgba.ravel())
    return image


def shrink(array, size):
    step = array.shape[0] // size
    return array.reshape(size, step, size, step, -1).mean(axis=(1, 3))


def smoothstep(a, b, x):
    t = np.clip((x - a) / (b - a), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def load():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    addon_utils.enable("cycles")
    bpy.ops.import_scene.gltf(filepath=SOURCE)
    suit = next(o for o in bpy.data.objects if o.type == "MESH")
    bpy.context.view_layer.objects.active = suit
    suit.select_set(True)
    suit.parent = None
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    bm = bmesh.new()
    bm.from_mesh(suit.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    # Flagge weg, sie ist ein eigenes Stück Textur.
    uv = bm.loops.layers.uv.active
    flag = [f for f in bm.faces if all(0.028 < l[uv].uv.x < 0.068 and 0.316 < l[uv].uv.y < 0.364 for l in f.loops)]
    print("Flagge:", len(flag), "Flächen")
    bmesh.ops.delete(bm, geom=flag, context="FACES")
    bm.to_mesh(suit.data)
    bm.free()
    for polygon in suit.data.polygons:
        polygon.use_smooth = True
    suit.name = "Suit"
    return suit


def islands(mesh):
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bm.verts.ensure_lookup_table()
    seen, result = set(), []
    for start in bm.verts:
        if start.index in seen:
            continue
        stack, island = [start], []
        seen.add(start.index)
        while stack:
            vert = stack.pop()
            island.append(vert.index)
            for edge in vert.link_edges:
                other = edge.other_vert(vert)
                if other.index not in seen:
                    seen.add(other.index)
                    stack.append(other)
        result.append(island)
    bm.free()
    return result


def build_skeleton():
    armature = bpy.data.objects.new("Skeleton", bpy.data.armatures.new("Skeleton"))
    bpy.context.collection.objects.link(armature)
    bpy.context.view_layer.objects.active = armature
    bpy.ops.object.mode_set(mode="EDIT")
    bones = armature.data.edit_bones

    def bone(name, head, tail, parent=None):
        b = bones.new(name)
        b.head, b.tail = head, tail
        b.roll = 0.0
        if parent:
            b.parent = bones[parent]

    bone("hips", (0, 0, 0.96), (0, 0, 1.08))
    bone("chest", (0, 0, 1.08), (0, 0, 1.7), "hips")
    for name, side in (("l", 1), ("r", -1)):
        def at(p, side=side):
            return (p[0] * side, p[1], p[2])
        bone("thigh_" + name, at(HIP), at(KNEE), "hips")
        bone("shin_" + name, at(KNEE), at(ANKLE), "thigh_" + name)
        bone("foot_" + name, at(ANKLE), at(TOE), "shin_" + name)
        bone("arm_" + name, at(SHOULDER), at(ELBOW), "chest")
        bone("forearm_" + name, at(ELBOW), at(WRIST), "arm_" + name)
        bone("hand_" + name, at(WRIST), at(FINGERS), "forearm_" + name)
    bpy.ops.object.mode_set(mode="OBJECT")
    return armature


def skin(suit, armature):
    """Gewichte nach Lage der Punkte, in weichen Übergängen um die Gelenke."""
    mesh = suit.data
    pos = np.empty(len(mesh.vertices) * 3, dtype=np.float32)
    mesh.vertices.foreach_get("co", pos)
    pos = pos.reshape(-1, 3)
    weights = {b.name: np.zeros(len(pos)) for b in armature.data.bones}
    x, z = np.abs(pos[:, 0]), pos[:, 2]
    left = pos[:, 0] > 0

    # Beine: von oben nach unten
    thigh = 1.0 - smoothstep(0.80, 1.0, z)
    shin = 1.0 - smoothstep(0.43, 0.60, z)
    foot = 1.0 - smoothstep(0.16, 0.24, z)
    legs = z < 1.02
    # Arme: entlang der Kette Schulter, Ellbogen, Handgelenk
    mirrored = pos.copy()
    mirrored[:, 0] = x
    shoulder, elbow, wrist = map(np.array, (SHOULDER, ELBOW, WRIST))

    def along(a, b):
        d = (b - a) / np.linalg.norm(b - a)
        return (mirrored - a) @ d

    outward = smoothstep(0.155, 0.255, x + 0.25 * np.maximum(-pos[:, 1] - 0.08, 0.0))
    arm = smoothstep(-0.07, 0.07, along(shoulder, elbow) + 0.5 * (x - 0.23)) * outward
    forearm = smoothstep(-0.055, 0.055, along(elbow, wrist))
    hand = smoothstep(-0.03, 0.03, along(wrist, np.array(FINGERS)))

    is_arm = np.zeros(len(pos), dtype=bool)
    is_rigid = np.zeros(len(pos), dtype=bool)
    for island in islands(mesh):
        p = pos[island]
        low, high = p.min(axis=0), p.max(axis=0)
        center = (low + high) / 2
        if low[2] > 1.0 and abs(center[0]) > 0.2 and high[1] < 0.0:
            is_arm[island] = True
        elif len(island) == 1582:
            is_arm[island] = p[:, 2] > 1.2
        elif low[2] > 0.95:
            is_rigid[island] = True

    for name, side in (("l", left), ("r", ~left)):
        s = side.astype(float)
        w_leg = np.where(legs & ~is_arm & ~is_rigid, thigh, 0.0) * s
        weights["thigh_" + name] = w_leg * (1 - shin)
        weights["shin_" + name] = w_leg * shin * (1 - foot)
        weights["foot_" + name] = w_leg * foot
        w_arm = np.where(is_arm, arm, 0.0) * s
        weights["arm_" + name] = w_arm * (1 - forearm)
        weights["forearm_" + name] = w_arm * forearm * (1 - hand)
        weights["hand_" + name] = w_arm * forearm * hand
    rest = 1.0 - sum(weights.values())
    upper = smoothstep(1.0, 1.12, z)
    upper[is_rigid | is_arm] = 1.0
    weights["chest"] = rest * upper
    weights["hips"] = rest * (1 - upper)
    for name, w in weights.items():
        group = suit.vertex_groups.new(name=name)
        for index in np.nonzero(w > 0.004)[0]:
            group.add([int(index)], float(w[index]), "REPLACE")
    modifier = suit.modifiers.new("Skeleton", "ARMATURE")
    modifier.object = armature
    suit.parent = armature


def emblem(size):
    """Rundes Abzeichen: der Mars mit einer aufgehenden Umlaufbahn."""
    y, x = np.mgrid[0:size, 0:size] / (size - 1) * 2.0 - 1.0
    r = np.hypot(x, y)
    img = np.zeros((size, size, 3))
    img[:] = (0.10, 0.17, 0.30)
    planet = np.hypot(x + 0.05, y + 0.1) < 0.52
    light = np.clip(0.55 + 0.75 * (x * 0.6 + y * 0.6) + 0.12 * np.sin(9 * y + 3 * np.sin(5 * x)), 0.15, 1.0)
    img[planet] = (np.array((0.98, 0.46, 0.20)) * light[..., None])[planet]
    u, v = x * 0.9 + y * 0.44, -x * 0.44 + y * 0.9
    orbit = np.abs(np.hypot(u / 0.86, v / 0.26) - 1.0) < 0.07
    img[orbit & ~(planet & (v > 0))] = (0.9, 0.88, 0.82)
    img[(r > 0.88)] = (0.85, 0.36, 0.10)
    return img


def paint(suit):
    """Farbe: schwarzer Schmutz wird rostroter Marsstaub, Abzeichen werden ersetzt."""
    source = next(i for i in bpy.data.images if "Color" in i.name and i.size[0] == 4096)
    color = image_array(source)[..., :3].copy()
    height, width = color.shape[:2]
    lum = color @ np.array((0.3, 0.59, 0.11), dtype=np.float32)
    chroma = color.max(axis=2) - color.min(axis=2)
    cloth = 1.0 - smoothstep(0.16, 0.30, chroma)
    stops = np.array((0.0, 0.08, 0.22, 0.45, 0.70, 0.90, 1.0))
    ramp = np.array(((0.080, 0.068, 0.064), (0.19, 0.125, 0.10), (0.44, 0.27, 0.19), (0.67, 0.50, 0.395),
                     (0.83, 0.76, 0.69), (0.91, 0.89, 0.85), (0.94, 0.93, 0.90)))
    dusty = np.stack([np.interp(lum, stops, ramp[:, k]) for k in range(3)], axis=2)
    color = color * (1 - cloth[..., None]) + dusty * cloth[..., None]
    # Kräftiges Blau und Rot etwas abtönen, wie ausgeblichener Stoff
    color = color * 0.9 + color.mean(axis=2, keepdims=True) * 0.1
    # (Mitte u, Mitte v von oben, Radius) der beiden runden Abzeichen
    for u, v, radius in ((0.0325, 0.878, 0.0215), (0.0685, 0.860, 0.0195)):
        size = int(radius * 2 * width)
        left, bottom = int((u - radius) * width), int((1.0 - v - radius) * height)
        color[bottom : bottom + size, left : left + size] = emblem(size)
    # Weißer Stoff schluckt in der Sonne sonst alle Zeichnung
    return color * 0.8


def bake(suit, kind, name, material_setup, samples):
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = samples
    scene.render.bake.margin = 12
    image = new_image(name, data=True)
    material = bpy.data.materials.new(name)
    material.use_nodes = True
    nodes = material.node_tree.nodes
    material_setup(material.node_tree)
    target = nodes.new("ShaderNodeTexImage")
    target.image = image
    nodes.active = target
    suit.data.materials.clear()
    suit.data.materials.append(material)
    bpy.context.view_layer.objects.active = suit
    bpy.ops.object.select_all(action="DESELECT")
    suit.select_set(True)
    bpy.ops.object.bake(type=kind)
    return image_array(image)[..., :3].copy()


def flat_color(tree):
    """Nur die Farbe ausgeben. So füllt Blender die Ränder der Texturflächen sauber auf."""
    texture = tree.nodes.new("ShaderNodeTexImage")
    texture.image = bpy.data.images["painted"]
    emission = tree.nodes.new("ShaderNodeEmission")
    output = next(n for n in tree.nodes if n.type == "OUTPUT_MATERIAL")
    tree.links.new(texture.outputs["Color"], emission.inputs["Color"])
    tree.links.new(emission.outputs["Emission"], output.inputs["Surface"])


def cloth_folds(tree):
    """Gewebe aus der Quelle plus weiche Falten, die um die Gliedmaßen laufen."""
    nodes, links = tree.nodes, tree.links
    weave = nodes.new("ShaderNodeTexImage")
    weave.image = next(i for i in bpy.data.images if "Bump" in i.name and i.size[0] == 4096)
    weave.image.colorspace_settings.name = "Non-Color"
    position = nodes.new("ShaderNodeNewGeometry")
    mapping = nodes.new("ShaderNodeMapping")
    mapping.inputs["Scale"].default_value = (5.0, 5.0, 24.0)
    folds = nodes.new("ShaderNodeTexNoise")
    folds.inputs["Detail"].default_value = 3.0
    folds.inputs["Distortion"].default_value = 0.9
    folds.inputs["Scale"].default_value = 1.0
    links.new(position.outputs["Position"], mapping.inputs["Vector"])
    links.new(mapping.outputs["Vector"], folds.inputs["Vector"])
    # Nur Stoff bekommt Falten: Schuhe, Visier und Metall sind in der Quelle schwarz oder glatt.
    is_cloth = nodes.new("ShaderNodeTexImage")
    is_cloth.image = bpy.data.images["cloth_mask"]
    is_cloth.image.colorspace_settings.name = "Non-Color"
    bump_a = nodes.new("ShaderNodeBump")
    bump_a.inputs["Distance"].default_value = 0.02
    links.new(is_cloth.outputs["Color"], bump_a.inputs["Strength"])
    links.new(folds.outputs[0], bump_a.inputs["Height"])
    bump_b = nodes.new("ShaderNodeBump")
    bump_b.inputs["Distance"].default_value = 0.0022
    links.new(is_cloth.outputs["Color"], bump_b.inputs["Strength"])
    links.new(weave.outputs["Color"], bump_b.inputs["Height"])
    links.new(bump_a.outputs["Normal"], bump_b.inputs["Normal"])
    shader = next(n for n in nodes if n.type == "BSDF_PRINCIPLED")
    links.new(bump_b.outputs["Normal"], shader.inputs["Normal"])


def save(array, name, quality):
    image = new_image(name + "_out", np.clip(array, 0, 1), array.shape[0], data=True)
    image.filepath_raw = os.path.join(OUT, name + ".png")
    image.file_format = "PNG"
    image.save()


def main():
    os.makedirs(OUT, exist_ok=True)
    suit = load()
    source = next(i for i in bpy.data.images if "Color" in i.name and i.size[0] == 4096)
    lum = shrink(image_array(source)[..., :3], SIZE) @ np.array((0.3, 0.59, 0.11))
    weave = shrink(image_array(next(i for i in bpy.data.images if "Bump" in i.name and i.size[0] == 4096))[..., :3], SIZE)[..., 0]
    cloth = smoothstep(0.35, 0.45, weave) * (1 - smoothstep(0.6, 0.66, weave))
    new_image("cloth_mask", np.repeat(cloth[..., None], 3, axis=2), data=True)

    new_image("painted", paint(suit), 4096, data=True)
    color = bake(suit, "EMIT", "color", flat_color, 4)
    shade = bake(suit, "AO", "ao", lambda tree: None, 48)[..., 0]
    normal = bake(suit, "NORMAL", "normal", cloth_folds, 4)

    # Visier: dunkel mit goldenem Schimmer. Es ist die große glatte Fläche ohne Gewebe.
    visor = visor_mask(suit)
    color = color * (1 - visor[..., None]) + np.array((0.80, 0.62, 0.36)) * visor[..., None]
    smooth = 1.0 - cloth
    roughness = 0.92 * cloth + smooth * 0.55
    roughness = roughness * (1 - visor) + 0.06 * visor
    save(color, "astronaut_color", 90)
    save(normal, "astronaut_normal", 90)
    save(np.stack((shade, roughness, visor), axis=2), "astronaut_orm", 90)

    armature = build_skeleton()
    skin(suit, armature)
    if PREVIEW:
        preview(suit, armature)
    export(suit, armature)


def visor_mask(suit):
    """Texturfläche der großen kugeligen Scheibe vor dem Gesicht."""
    mesh = suit.data
    marker = mesh.attributes.new("visor", "FLOAT", "POINT")
    for island in islands(mesh):
        p = np.array([mesh.vertices[i].co for i in island])
        low, high = p.min(axis=0), p.max(axis=0)
        if high[0] - low[0] > 0.3 and low[2] > 1.54 and low[1] < -0.24 and high[1] < -0.05:
            print("Visier:", len(island), "Punkte")
            for index in island:
                marker.data[index].value = 1.0

    def setup(tree):
        attribute = tree.nodes.new("ShaderNodeAttribute")
        attribute.attribute_name = "visor"
        emission = tree.nodes.new("ShaderNodeEmission")
        output = next(n for n in tree.nodes if n.type == "OUTPUT_MATERIAL")
        tree.links.new(attribute.outputs["Fac"], emission.inputs["Color"])
        tree.links.new(emission.outputs["Emission"], output.inputs["Surface"])

    mask = bake(suit, "EMIT", "visor", setup, 4)[..., 0]
    mesh.attributes.remove(mesh.attributes["visor"])
    return mask


POSES = {
    "stand": {},
    "walk": {"thigh_l": 28, "shin_l": -12, "thigh_r": -14, "shin_r": -30, "foot_r": 12, "arm_l": -28, "arm_r": 18},
}


def preview(suit, armature):
    sys.path.insert(0, PREVIEW)
    import rlib
    scene, camera = rlib.setup((500, 700), 20)
    material = bpy.data.materials.new("preview")
    material.use_nodes = True
    nodes, links = material.node_tree.nodes, material.node_tree.links
    shader = next(n for n in nodes if n.type == "BSDF_PRINCIPLED")
    for name, socket, space in (("astronaut_color", "Base Color", "sRGB"), ("astronaut_normal", None, "Non-Color"),
                                ("astronaut_orm", None, "Non-Color")):
        texture = nodes.new("ShaderNodeTexImage")
        texture.image = bpy.data.images.load(os.path.join(OUT, name + ".png"))
        texture.image.colorspace_settings.name = space
        if socket:
            links.new(texture.outputs["Color"], shader.inputs[socket])
        elif "normal" in name:
            normal = nodes.new("ShaderNodeNormalMap")
            links.new(texture.outputs["Color"], normal.inputs["Color"])
            links.new(normal.outputs["Normal"], shader.inputs["Normal"])
        else:
            split = nodes.new("ShaderNodeSeparateColor")
            links.new(texture.outputs["Color"], split.inputs["Color"])
            links.new(split.outputs[1], shader.inputs["Roughness"])
            links.new(split.outputs[2], shader.inputs["Metallic"])
    suit.data.materials.clear()
    suit.data.materials.append(material)
    shots = [("stand", (0, -5, 1)), ("stand", (3.5, 3.5, 1.6)), ("walk", (5, 0, 1)), ("walk", (-3.4, -3.6, 1.4))]
    for index, (pose, place) in enumerate(shots):
        apply_pose(armature, POSES[pose])
        rlib.shot(scene, camera, place, (0, 0, 0.97), f"{PREVIEW}/astro_{index}.png", ortho=2.1)
    apply_pose(armature, {})


def apply_pose(armature, pose):
    """Dreht Knochen um die Querachse des Körpers, positiv = nach vorn."""
    for bone in armature.pose.bones:
        bone.rotation_mode = "QUATERNION"
        rest = bone.bone.matrix_local.to_3x3()
        turn = Matrix.Rotation(math.radians(pose.get(bone.name, 0)), 3, "X").inverted()
        bone.rotation_quaternion = (rest.inverted() @ turn @ rest).to_quaternion()
    bpy.context.view_layer.update()


def export(suit, armature):
    # Im Spiel ist -Z vorn, also hier +Y.
    armature.rotation_euler = Euler((0, 0, math.pi))
    armature.scale = (SCALE,) * 3
    bpy.ops.object.select_all(action="DESELECT")
    armature.select_set(True)
    suit.select_set(True)
    bpy.context.view_layer.objects.active = armature
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    suit.data.materials.clear()
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "astronaut.glb"), use_selection=True, export_materials="NONE",
                              export_tangents=True, export_animations=False, export_skins=True)
    print("FERTIG", os.path.getsize(os.path.join(OUT, "astronaut.glb")) // 1024, "KB")


main()
