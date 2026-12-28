class_name CapsuleInterior
extends Room
## Innenraum der Landekapsel. Der Boden ist bei y = 0, die Luke zeigt nach -Z.
## Raum und Licht kommen aus tools/blender/interior.py, dort stehen dieselben Maße.
## Die Fenster sind echte Öffnungen: Dahinter sieht man das Gelände. Das gilt auch für das Loch in der Wand.

const RADIUS := 2.0
## Fenster links und rechts der Luke, Winkel ab -Z.
const WINDOW_ANGLE := deg_to_rad(35.0)
const WINDOW_HALF := deg_to_rad(15.0)
const WINDOW_LOW := 1.2
const WINDOW_HIGH := 2.05

## Loch und Reparaturkasten, wie in tools/blender/leak.py: Radius der Wandplatten, Winkel ab der Luke
## (rechts positiv) und Höhe der Mitte.
const WALL_RADIUS := 1.985
const HOLE_ANGLE := -1.088
const HOLE_HEIGHT := 1.43
const CASE_ANGLE := deg_to_rad(118.0)
const CASE_HEIGHT := 1.40

const MODEL := preload("res://models/interior.glb")
const LIGHT := preload("res://models/interior_light.png")
const ALARM := preload("res://models/interior_alarm.png")
const SHADER := preload("res://shaders/interior.gdshader")
const HOLE_SHADER := preload("res://shaders/interior_hole.gdshader")
const HOLE_MAP := preload("res://models/hole.png")
const LEAK_MODEL := preload("res://models/leak.glb")
const LEAK_LIGHT := preload("res://models/leak_light.png")
const LEAK_ALARM := preload("res://models/leak_alarm.png")
const LEAK_SHADE := preload("res://models/leak_shade.png")
const SHADE_SHADER := preload("res://shaders/leak_shade.gdshader")
const SCREEN_SHADER := preload("res://shaders/screen.gdshader")

const CYAN := Color(0.35, 0.9, 1.0)
const AMBER := Color(1.0, 0.65, 0.25)

var alarm := CabinAlarm.new()


func _init() -> void:
	walk_radius = 1.2
	start = Vector3(0, 0, 0.9)


func _ready() -> void:
	var wall := _make_material(HOLE_SHADER, LIGHT, ALARM)
	wall.set_shader_parameter("hole_map", HOLE_MAP)
	wall.set_shader_parameter("hole_place", Vector3(HOLE_ANGLE, HOLE_HEIGHT, WALL_RADIUS))
	_add_model(MODEL, {"Room": _make_material(SHADER, LIGHT, ALARM), "Wall": wall})
	var shade := ShaderMaterial.new()
	shade.shader = SHADE_SHADER
	shade.set_shader_parameter("shade_map", LEAK_SHADE)
	_add_model(LEAK_MODEL, {"Leak": _make_material(SHADER, LEAK_LIGHT, LEAK_ALARM), "Shade": shade})
	add_child(alarm)
	var materials: Array[ShaderMaterial] = []
	var gauge: MeshInstance3D
	for side: float in [-1.0, 1.0]:
		for k in 2:
			var screen := _add_screen(side, k)
			materials.append((screen.mesh as QuadMesh).material)
			if side < 0.0 and k == 1:
				gauge = screen
	alarm.use_screens(materials, gauge)


## Lage an der Wand im Raum gemessen: x zeigt nach rechts, y nach oben, z in den Raum.
static func at_wall(angle: float, height: float, radius: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, -angle), Vector3(radius * sin(angle), height, -radius * cos(angle)))


func _add_model(scene: PackedScene, materials: Dictionary[String, ShaderMaterial]) -> void:
	var model := scene.instantiate()
	add_child(model)
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = materials[String(mesh.name)]


func _make_material(shader: Shader, light: Texture2D, alarm_light: Texture2D) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter("light_map", light)
	material.set_shader_parameter("alarm_map", alarm_light)
	material.set_shader_parameter("room_radius", RADIUS)
	material.set_shader_parameter("window", Vector4(WINDOW_ANGLE, WINDOW_HALF, WINDOW_LOW, WINDOW_HIGH))
	return material


## Ein Bildschirm auf den Pulten unter den Fenstern. Links zeigt einer den Druck, der andere ist kaputt.
func _add_screen(side: float, k: int) -> MeshInstance3D:
	var turn := Basis(Vector3.UP, -WINDOW_ANGLE * side)
	var tilt := turn * Basis(Vector3.RIGHT, 0.45)
	var screen := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(0.42, 0.24)
	var material := ShaderMaterial.new()
	material.shader = SCREEN_SHADER
	material.set_shader_parameter("mode", 3 - k if side < 0.0 else 1 - k)
	material.set_shader_parameter("tint", CYAN if k == 0 else AMBER)
	quad.material = material
	screen.mesh = quad
	screen.transform = Transform3D(tilt * Basis(Vector3.RIGHT, -PI / 2.0),
			turn * Vector3(0, 0.93, -1.70) + tilt * Vector3(-0.24 + 0.48 * k, 0.028, -0.06))
	add_child(screen)
	return screen
