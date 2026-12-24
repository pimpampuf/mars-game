class_name CapsuleInterior
extends Node3D
## Innenraum der Landekapsel. Der Boden ist bei y = 0, die Luke zeigt nach -Z.
## Raum und Licht kommen aus tools/blender/interior.py, dort stehen dieselben Maße.
## Die Fenster sind echte Öffnungen: Dahinter sieht man das Gelände.

const RADIUS := 2.0
## Fenster links und rechts der Luke, Winkel ab -Z.
const WINDOW_ANGLE := deg_to_rad(35.0)
const WINDOW_HALF := deg_to_rad(15.0)
const WINDOW_LOW := 1.2
const WINDOW_HIGH := 2.05
## So weit kann man sich von der Mitte entfernen, ohne in Möbeln zu stehen.
const WALK_RADIUS := 1.2
## Hier steht man nach dem Einsteigen, mit Blick zu Luke und Fenstern.
const START := Vector3(0, 0, 0.9)

const MODEL := preload("res://models/interior.glb")
const LIGHT := preload("res://models/interior_light.png")
const SHADER := preload("res://shaders/interior.gdshader")
const SCREEN_SHADER := preload("res://shaders/screen.gdshader")

const CYAN := Color(0.35, 0.9, 1.0)
const AMBER := Color(1.0, 0.65, 0.25)


func _ready() -> void:
	var model := MODEL.instantiate()
	add_child(model)
	var material := ShaderMaterial.new()
	material.shader = SHADER
	material.set_shader_parameter("light_map", LIGHT)
	material.set_shader_parameter("room_radius", RADIUS)
	material.set_shader_parameter("window", Vector4(WINDOW_ANGLE, WINDOW_HALF, WINDOW_LOW, WINDOW_HIGH))
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = material
	for side: float in [-1.0, 1.0]:
		_add_screens(side)


## Die bewegten Bildschirme auf den Pulten unter den Fenstern.
func _add_screens(side: float) -> void:
	var turn := Basis(Vector3.UP, -WINDOW_ANGLE * side)
	var tilt := turn * Basis(Vector3.RIGHT, 0.45)
	for k in 2:
		var screen := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2(0.42, 0.24)
		var material := ShaderMaterial.new()
		material.shader = SCREEN_SHADER
		material.set_shader_parameter("mode", k if side < 0.0 else 1 - k)
		material.set_shader_parameter("tint", CYAN if k == 0 else AMBER)
		quad.material = material
		screen.mesh = quad
		screen.transform = Transform3D(tilt * Basis(Vector3.RIGHT, -PI / 2.0),
				turn * Vector3(0, 0.93, -1.70) + tilt * Vector3(-0.24 + 0.48 * k, 0.028, -0.06))
		add_child(screen)
