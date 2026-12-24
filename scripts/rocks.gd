class_name Rocks
extends Node3D
## Zeigt die vorberechneten Felsen samt ihrer Schatten an und macht hohe Felsen fest.

const FIELD: RockField = preload("res://terrain/rocks.res")
const SHADER := preload("res://shaders/rock.gdshader")
const SHADOW_SHADER := preload("res://shaders/rock_shadow.gdshader")
const LOOK := preload("res://terrain/rock_look.res")

## Feinheitsstufe und bis zu welcher Entfernung in Metern sie gilt, 0 = unbegrenzt.
const STAGES := {
	RockField.Size.MEDIUM: [[1, 30.0], [2, 100.0], [3, 340.0]],
	RockField.Size.LARGE: [[0, 60.0], [1, 200.0], [2, 0.0]],
}
## Kantenlängen wie PATTERNS in tools/mars/bake_rocks.py.
const SMALL_CELL := 32.0
const SMALL_VIEW := 64.0
const PEBBLE_CELL := 8.0
const PEBBLE_VIEW := 13.0
## Wie SHARP_SHADOWS in shaders/ground_look.gdshaderinc.
const SHADOW_DISTANCE := 52.0
## Niedrigere Felsen halten einen nicht auf.
const MIN_SOLID_HEIGHT := 0.4
## Feste Körper entstehen erst, wenn die Figur in die Nähe kommt.
const SOLID_DISTANCE := 60.0

@export var player: Node3D
@export var terrain: Terrain

var _materials: Array[ShaderMaterial] = []
var _waiting: Array[int] = []  # Gruppen, die noch keine festen Körper haben


func _ready() -> void:
	_add_carpet(FIELD.small_patterns, SMALL_CELL, 2, SMALL_VIEW, SHADOW_DISTANCE)
	_add_carpet(FIELD.pebble_patterns, PEBBLE_CELL, 3, PEBBLE_VIEW, PEBBLE_VIEW)
	var shadow := _make_material(SHADOW_SHADER, false, 0.0)
	var looks := {}
	for size: int in STAGES:
		looks[size] = _make_material(SHADER, false, STAGES[size][-1][1])
	for k in FIELD.group_shape.size():
		_add_group(k, looks[FIELD.group_size[k]], shadow)
		_waiting.append(k)


func _physics_process(_delta: float) -> void:
	for n in range(_waiting.size() - 1, -1, -1):
		var bounds := FIELD.group_bounds[_waiting[n]]
		var here := player.global_position
		if here.distance_to(here.clamp(bounds.position, bounds.end)) < SOLID_DISTANCE:
			_make_solid(_waiting[n])
			_waiting.remove_at(n)
			return  # höchstens eine Gruppe pro Schritt, damit nichts ruckelt


func get_shadow_materials() -> Array[ShaderMaterial]:
	return _materials


func _make_material(shader: Shader, scattered: bool, view: float) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter("scattered", scattered)
	material.set_shader_parameter("view_distance", view)
	terrain.describe_ground(material)
	if shader == SHADER:
		material.set_shader_parameter("look_map", LOOK)
		_materials.append(material)
	return material


func _add_carpet(patterns: Array[PackedFloat32Array], cell: float, detail: int, view: float, shadow_view: float) -> void:
	var stones: Array[MultiMesh] = []
	var shadows: Array[MultiMesh] = []
	for shape in patterns.size():
		stones.append(_make_multimesh(patterns[shape], shape, detail))
		shadows.append(_make_multimesh(patterns[shape], shape, RockField.DETAIL_LEVELS - 1))
	var carpet := StoneCarpet.new()
	add_child(carpet)
	carpet.build(terrain, cell, stones, shadows, _make_material(SHADER, true, view),
			_make_material(SHADOW_SHADER, true, view), view, shadow_view)


func _add_group(k: int, look: ShaderMaterial, shadow: ShaderMaterial) -> void:
	var shape := FIELD.group_shape[k]
	var box := FIELD.group_bounds[k]
	# Godot misst zur Mitte des Quadrats, der Shader zu jedem einzelnen Fels.
	var reach := box.size.length() * 0.5
	var begin := 0.0
	var stages: Array = STAGES[FIELD.group_size[k]]
	for stage: Array in stages:
		var end: float = stage[1] + reach if stage[1] > 0.0 else 0.0
		_show(_make_multimesh(FIELD.group_buffer[k], shape, stage[0]), look, box, begin, end)
		begin = end
	# Für den Umriss reicht eine Stufe gröber.
	var flat := _make_multimesh(FIELD.group_buffer[k], shape, stages[0][0] + 1)
	_show(flat, shadow, box, 0.0, SHADOW_DISTANCE + reach)


func _make_multimesh(buffer: PackedFloat32Array, shape: int, detail: int) -> MultiMesh:
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = FIELD.get_mesh(shape, detail)
	multi.instance_count = buffer.size() / 12
	multi.buffer = buffer
	return multi


func _show(multi: MultiMesh, material: ShaderMaterial, box: AABB, begin: float, end: float) -> void:
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = multi
	instance.material_override = material
	instance.custom_aabb = box
	instance.visibility_range_begin = begin
	instance.visibility_range_end = end
	add_child(instance)


func _make_solid(k: int) -> void:
	var body := StaticBody3D.new()
	var mesh := FIELD.get_mesh(FIELD.group_shape[k], 2)
	var hull: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var b := FIELD.group_buffer[k]
	for n in FIELD.group_height[k].size():
		if FIELD.group_height[k][n] < MIN_SOLID_HEIGHT:
			continue
		var i := n * 12
		var turn := Basis(Vector3(b[i], b[i + 4], b[i + 8]), Vector3(b[i + 1], b[i + 5], b[i + 9]),
				Vector3(b[i + 2], b[i + 6], b[i + 10]))
		var shape := ConvexPolygonShape3D.new()
		shape.points = Transform3D(turn, Vector3.ZERO) * hull  # Körper selbst nicht skalieren
		var collider := CollisionShape3D.new()
		collider.shape = shape
		collider.position = Vector3(b[i + 3], b[i + 7], b[i + 11])
		body.add_child(collider)
	add_child(body)
