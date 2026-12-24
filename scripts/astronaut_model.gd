class_name AstronautModel
extends Node3D
## Platzhalter-Astronaut aus einfachen Formen. Blickrichtung ist -Z, die Füße sind bei y = 0.

const SHADER := preload("res://shaders/mars_object.gdshader")
const SURFACE := preload("res://terrain/inner_surface.png")
const ROCK_SHADOWS := preload("res://terrain/rock_shadows.png")

const RENDER_LAYER := 2

const SUIT := Color(0.86, 0.84, 0.80)
const JOINT := Color(0.34, 0.34, 0.36)
const ACCENT := Color(0.85, 0.36, 0.10)
const VISOR := Color(0.30, 0.19, 0.07)

var _phase := 0.0
var _stride := 0.0
var _air := 0.0
var _materials := {}
var _legs: Array[Node3D] = []
var _knees: Array[Node3D] = []
var _arms: Array[Node3D] = []
var _elbows: Array[Node3D] = []
var _body: Node3D


func _ready() -> void:
	_body = _joint(self, Vector3.ZERO)
	_capsule(_body, 0.25, 0.78, Vector3(0, 1.2, 0), SUIT, Vector3(1, 1, 0.82))
	_box(_body, Vector3(0.44, 0.62, 0.22), Vector3(0, 1.28, 0.29), SUIT)
	_box(_body, Vector3(0.30, 0.10, 0.03), Vector3(0, 1.46, 0.405), ACCENT)
	_box(_body, Vector3(0.24, 0.16, 0.08), Vector3(0, 1.24, -0.22), JOINT)
	_capsule(_body, 0.17, 0.36, Vector3(0, 1.50, 0), JOINT)
	_sphere(_body, 0.205, Vector3(0, 1.69, 0), SUIT)
	_sphere(_body, 0.175, Vector3(0, 1.69, -0.055), VISOR, 0.9)
	for side: float in [-1.0, 1.0]:
		var leg := _joint(_body, Vector3(0.13 * side, 0.92, 0))
		_capsule(leg, 0.115, 0.52, Vector3(0, -0.2, 0), SUIT)
		var knee := _joint(leg, Vector3(0, -0.43, 0))
		_sphere(knee, 0.105, Vector3.ZERO, JOINT)
		_capsule(knee, 0.105, 0.44, Vector3(0, -0.2, 0), SUIT)
		_box(knee, Vector3(0.17, 0.13, 0.30), Vector3(0, -0.425, -0.04), JOINT)
		_legs.append(leg)
		_knees.append(knee)

		var arm := _joint(_body, Vector3(0.295 * side, 1.44, 0))
		_capsule(arm, 0.09, 0.40, Vector3(0, -0.13, 0), SUIT)
		_capsule(arm, 0.097, 0.21, Vector3(0, -0.13, 0), ACCENT)
		var elbow := _joint(arm, Vector3(0, -0.3, 0))
		_capsule(elbow, 0.082, 0.36, Vector3(0, -0.12, 0), SUIT)
		_sphere(elbow, 0.085, Vector3(0, -0.33, 0), JOINT)
		_arms.append(arm)
		_elbows.append(elbow)


func get_shadow_materials() -> Array[ShaderMaterial]:
	var result: Array[ShaderMaterial] = []
	result.assign(_materials.values())
	return result


## Der Boden unter der Figur, damit Schatten auch im Sprung an der richtigen Stelle liegen.
func set_ground_height(height: float) -> void:
	for material: ShaderMaterial in _materials.values():
		material.set_shader_parameter("ground_height", height)


func animate(speed: float, on_floor: bool, delta: float) -> void:
	var blend := 1.0 - exp(-10.0 * delta)
	_air = lerpf(_air, 0.0 if on_floor else 1.0, blend * 0.6)
	_stride = lerpf(_stride, clampf(speed / Player.SPRINT_SPEED, 0.0, 1.0), blend)
	if on_floor:
		# Größere, langsamere Schritte als auf der Erde.
		_phase = wrapf(_phase + (2.6 + speed * 0.85) * delta * minf(speed, 1.0), 0.0, TAU)
	var ground := 1.0 - _air
	var swing := minf(_stride * 2.2, 1.0) * lerpf(0.5, 0.85, _stride)
	for k in 2:
		var p := _phase + PI * k
		_legs[k].rotation.x = sin(p) * swing * ground + (0.45 - 0.25 * k) * _air
		_knees[k].rotation.x = -(maxf(cos(p), 0.0) * swing * 1.3 + 0.06) * ground - (0.75 - 0.3 * k) * _air
		_arms[k].rotation.x = -sin(p) * swing * 0.8 * ground + 0.35 * _air
		_arms[k].rotation.z = (0.12 + 0.5 * _air) * (1.0 if k == 1 else -1.0)
		_elbows[k].rotation.x = 0.25 + 0.8 * _stride * ground + 0.3 * _air
	_body.rotation.x = -0.16 * _stride * ground
	_body.position.y = absf(cos(_phase)) * 0.09 * _stride * ground - 0.02 * _stride


func _joint(parent: Node3D, pos: Vector3) -> Node3D:
	var node := Node3D.new()
	node.position = pos
	parent.add_child(node)
	return node


func _capsule(parent: Node3D, radius: float, height: float, pos: Vector3, color: Color,
		stretch := Vector3.ONE) -> void:
	var mesh := CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = height
	mesh.radial_segments = 20
	mesh.rings = 5
	_add(parent, mesh, pos, color, 0.0).scale = stretch


func _sphere(parent: Node3D, radius: float, pos: Vector3, color: Color, gloss := 0.0) -> void:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 24
	mesh.rings = 14
	_add(parent, mesh, pos, color, gloss)


func _box(parent: Node3D, size: Vector3, pos: Vector3, color: Color) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	_add(parent, mesh, pos, color, 0.0)


func _add(parent: Node3D, mesh: Mesh, pos: Vector3, color: Color, gloss: float) -> MeshInstance3D:
	if not _materials.has(color):
		var material := ShaderMaterial.new()
		material.shader = SHADER
		material.set_shader_parameter("surface_map", SURFACE)
		material.set_shader_parameter("rock_shadow_map", ROCK_SHADOWS)
		material.set_shader_parameter("to_sun", Sun.direction())
		material.set_shader_parameter("albedo", color)
		material.set_shader_parameter("gloss", gloss)
		_materials[color] = material
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = _materials[color]
	instance.position = pos
	instance.layers = RENDER_LAYER
	parent.add_child(instance)
	return instance
