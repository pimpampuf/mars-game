class_name StepDust
extends MultiMeshInstance3D
## Staub, den die Schritte aufwirbeln: beim Gehen kaum, beim Rennen und Landen deutlich.
## Hier entstehen die Wölkchen nur, ihre Bewegung rechnet shaders/step_dust.gdshader.

const SHADER := preload("res://shaders/step_dust.gdshader")
const COUNT := 96
const LIFE := 2.2

@export var model: AstronautModel
@export var terrain: Terrain

var _material := ShaderMaterial.new()
var _next := 0
var _now := 0.0
var _last_puff := 0.0  # gleich zu Beginn unsichtbar zeichnen, sonst ruckelt es beim ersten Wölkchen


func _ready() -> void:
	_material.shader = SHADER
	terrain.describe_ground(_material)
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = QuadMesh.new()
	multimesh.instance_count = COUNT
	for k in COUNT:
		multimesh.set_instance_custom_data(k, Color(-LIFE * 2.0, LIFE, 0.0, 0.0))
	material_override = _material
	custom_aabb = AABB(Vector3(-600, -200, -600), Vector3(1200, 400, 1200))
	model.motion.stepped.connect(_on_stepped)


func _process(delta: float) -> void:
	_now += delta
	visible = _now - _last_puff < LIFE
	if visible:
		_material.set_shader_parameter("now", _now)


func _on_stepped(place: Vector3, yaw: float, _side: float, strength: float) -> void:
	if strength < 0.5 or place.y > terrain.get_height(place.x, place.z) + Footprints.MAX_GAP:
		return
	var back := Basis(Vector3.UP, yaw).z
	for n in int(2.0 + strength * 2.5):
		var way := Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * randf_range(0.1, 0.35) + back * 0.25
		var speed := (way + Vector3.UP * randf_range(0.15, 0.4)) * (0.6 + strength * 0.45)
		var start := place + way * 0.25 + Vector3.UP * 0.02
		var size := randf_range(0.25, 0.45) * (0.8 + strength * 0.25)
		multimesh.set_instance_transform(_next, Transform3D(Basis(speed, Vector3.UP, Vector3.BACK), start))
		multimesh.set_instance_custom_data(_next, Color(_now, randf_range(0.6, 1.0) * LIFE, size, minf(0.2 + strength * 0.3, 1.0)))
		_next = (_next + 1) % COUNT
	_last_puff = _now
