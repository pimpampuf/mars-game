class_name Footprints
extends MultiMeshInstance3D
## Fußspuren im Staub. Es gibt immer nur die letzten paar hundert, die ältesten verblassen.

const SHADER := preload("res://shaders/footprint.gdshader")
const RELIEF := preload("res://terrain/footprint.res")
const COUNT := 300
## Maße des Bilds in Metern und wie weit seine Mitte hinter dem Fußballen liegt.
const SIZE := Vector2(0.22, 0.44)
const BEHIND_BALL := 0.05
## Ist der Fuß weiter vom Gelände weg, steht er auf einem Stein.
const MAX_GAP := 0.03

@export var model: AstronautModel
@export var terrain: Terrain

var _material := ShaderMaterial.new()
var _steps := 0


func _ready() -> void:
	_material.shader = SHADER
	_material.set_shader_parameter("relief_map", RELIEF)
	_material.set_shader_parameter("size", SIZE)
	_material.set_shader_parameter("kept", COUNT)
	terrain.describe_ground(_material)
	var plane := PlaneMesh.new()
	plane.size = SIZE
	plane.subdivide_depth = 1
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = plane
	multimesh.instance_count = COUNT
	# Einen Abdruck ohne Größe gleich zu Beginn zeichnen, sonst ruckelt es beim ersten echten.
	multimesh.set_instance_transform(0, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
	multimesh.visible_instance_count = 1
	material_override = _material
	custom_aabb = AABB(Vector3(-600, -200, -600), Vector3(1200, 400, 1200))
	model.motion.stepped.connect(_on_stepped)


func get_shadow_materials() -> Array[ShaderMaterial]:
	return [_material]


func _on_stepped(place: Vector3, yaw: float, side: float, strength: float) -> void:
	if place.y > terrain.get_height(place.x, place.z) + MAX_GAP:
		return
	var turn := Basis(Vector3.UP, yaw)
	var spot := Transform3D(turn * Basis.from_scale(Vector3(side, 1.0, 1.0)), place + turn.z * BEHIND_BALL)
	var k := _steps % COUNT
	_steps += 1
	multimesh.set_instance_transform(k, spot)
	multimesh.set_instance_custom_data(k, Color(_steps, clampf(0.7 + strength * 0.2, 0.0, 1.0), 0.0))
	multimesh.visible_instance_count = mini(_steps, COUNT)
	_material.set_shader_parameter("newest", _steps)
