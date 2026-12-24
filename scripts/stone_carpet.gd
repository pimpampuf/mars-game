class_name StoneCarpet
extends Node3D
## Kleine Steine rund um die Kamera, viel zu viele, um sie einzeln zu speichern. Sie kommen aus
## wenigen Mustern, die sich über die Karte wiederholen, je Feld anders gedreht. Es gibt immer nur
## die Felder in Sichtweite, sie wandern mit der Kamera mit.

var _terrain: Terrain
var _cell := 0.0
var _range := 0
var _stones: Array[MultiMeshInstance3D] = []
var _shadows: Array[MultiMeshInstance3D] = []
var _stone_patterns: Array[MultiMesh] = []
var _shadow_patterns: Array[MultiMesh] = []
var _middle := Vector2i.MAX


func _process(_delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var eye := camera.global_position
	var middle := Vector2i(floori(eye.x / _cell), floori(eye.z / _cell))
	if middle != _middle:
		_middle = middle
		_lay_out()


## `cell` ist die Kantenlänge eines Musters. Danach die Sichtweite von Steinen und Schatten.
func build(terrain: Terrain, cell: float, stone_patterns: Array[MultiMesh], shadow_patterns: Array[MultiMesh],
		stone_material: Material, shadow_material: Material, view: float, shadow_view: float) -> void:
	_terrain = terrain
	_cell = cell
	_stone_patterns = stone_patterns
	_shadow_patterns = shadow_patterns
	_range = ceili(view / cell)
	for n in (_range * 2 + 1) ** 2:
		_stones.append(_add_field(stone_material, view))
		_shadows.append(_add_field(shadow_material, shadow_view))


func _add_field(material: Material, view: float) -> MultiMeshInstance3D:
	var field := MultiMeshInstance3D.new()
	field.material_override = material
	# Godot misst zur Mitte des Felds, der Shader zu jedem einzelnen Stein.
	field.visibility_range_end = view + _cell * 0.5 * sqrt(2.0)
	add_child(field)
	return field


func _lay_out() -> void:
	var n := 0
	var half := _cell * 0.5
	for j in range(_middle.y - _range, _middle.y + _range + 1):
		for i in range(_middle.x - _range, _middle.x + _range + 1):
			var place := Vector3(i + 0.5, 0.0, j + 0.5) * _cell
			var heights := _terrain.get_height_range(place.x, place.z)
			var box := AABB(Vector3(-half, heights.x, -half), Vector3(_cell, heights.y - heights.x + 0.5, _cell))
			var turn := Basis(Vector3.UP, posmod(i * 7 + j * 3, 4) * PI * 0.5)
			var pattern := posmod(i * 5 + j * 3 + i * j, _stone_patterns.size())
			_put(_stones[n], _stone_patterns[pattern], turn, place, box)
			_put(_shadows[n], _shadow_patterns[pattern], turn, place, box)
			n += 1


func _put(field: MultiMeshInstance3D, pattern: MultiMesh, turn: Basis, place: Vector3, box: AABB) -> void:
	field.multimesh = pattern
	field.custom_aabb = box
	field.transform = Transform3D(turn, place)
