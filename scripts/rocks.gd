class_name Rocks
extends Node3D
## Zeigt die vorberechneten Felsen an und macht mittlere und große fest.

const FIELD: RockField = preload("res://terrain/rocks.res")
const SHADER := preload("res://shaders/rock.gdshader")
const DETAIL := preload("res://terrain/detail.png")
const SURFACE := preload("res://terrain/inner_surface.png")

## Sichtweite je Größenklasse in Metern, 0 = unbegrenzt.
const VIEW_DISTANCE: Array[float] = [110.0, 420.0, 0.0]
## Niedrigere Felsen halten einen nicht auf.
const MIN_SOLID_HEIGHT := 0.4
## Feste Körper entstehen erst, wenn die Figur in die Nähe kommt.
const SOLID_DISTANCE := 60.0

@export var player: Node3D

var _materials: Array[ShaderMaterial] = []
var _waiting: Array[int] = []  # Gruppen, die noch keine festen Körper haben
var _hulls: Array[PackedVector3Array] = []


func _ready() -> void:
	for distance in VIEW_DISTANCE:
		var material := ShaderMaterial.new()
		material.shader = SHADER
		material.set_shader_parameter("detail_map", DETAIL)
		material.set_shader_parameter("surface_map", SURFACE)
		material.set_shader_parameter("view_distance", distance)
		_materials.append(material)
	for mesh in FIELD.meshes:
		_hulls.append(_hull_points(mesh))
	for k in FIELD.group_mesh.size():
		_add_group(k)
		if FIELD.group_size[k] != RockField.Size.SMALL:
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


func _add_group(k: int) -> void:
	var size := FIELD.group_size[k]
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = FIELD.meshes[FIELD.group_mesh[k]]
	multi.instance_count = FIELD.group_buffer[k].size() / 12
	multi.buffer = FIELD.group_buffer[k]
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = multi
	instance.material_override = _materials[size]
	instance.custom_aabb = FIELD.group_bounds[k]
	if VIEW_DISTANCE[size] > 0.0:
		# Godot misst zur Mitte des Quadrats, der Shader zu jedem einzelnen Fels.
		instance.visibility_range_end = VIEW_DISTANCE[size] + FIELD.group_bounds[k].size.length() * 0.5
	add_child(instance)


func _make_solid(k: int) -> void:
	var body := StaticBody3D.new()
	var hull := _hulls[FIELD.group_mesh[k]]
	var b := FIELD.group_buffer[k]
	for i in range(0, b.size(), 12):
		var xform := Transform3D(
				Vector3(b[i], b[i + 4], b[i + 8]), Vector3(b[i + 1], b[i + 5], b[i + 9]),
				Vector3(b[i + 2], b[i + 6], b[i + 10]), Vector3(b[i + 3], b[i + 7], b[i + 11]))
		if xform.basis.y.length() < MIN_SOLID_HEIGHT:
			continue
		var shape := ConvexPolygonShape3D.new()
		shape.points = Transform3D(xform.basis, Vector3.ZERO) * hull  # Körper selbst nicht skalieren
		var collider := CollisionShape3D.new()
		collider.shape = shape
		collider.position = xform.origin
		body.add_child(collider)
	add_child(body)


## Wenige Punkte der Form reichen für die Kollision.
func _hull_points(mesh: ArrayMesh) -> PackedVector3Array:
	var vertices: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var result := PackedVector3Array()
	for n in 40:
		var y := 1.0 - 2.0 * (n + 0.5) / 40.0
		var angle := n * 2.39996
		var direction := Vector3(cos(angle) * sqrt(1.0 - y * y), y, sin(angle) * sqrt(1.0 - y * y))
		var best := vertices[0]
		for v in vertices:
			if v.dot(direction) > best.dot(direction):
				best = v
		if not result.has(best):
			result.append(best)
	return result
