class_name Terrain
extends Node3D
## Baut das Mars-Gelände aus den vorberechneten Daten in res://terrain/ auf.
## Kacheln nahe der Kamera sind fein, weiter weg werden sie gröber.

const SHADER := preload("res://shaders/terrain.gdshader")
const DETAIL := preload("res://terrain/detail.png")
const INNER: TerrainData = preload("res://terrain/inner.res")
const INNER_SURFACE := preload("res://terrain/inner_surface.png")
const ROCK_SHADOWS := preload("res://terrain/rock_shadows.png")
const OUTER: TerrainData = preload("res://terrain/outer.res")
const OUTER_SURFACE := preload("res://terrain/outer_surface.png")

## Bis zu dieser Entfernung (m) gilt die jeweilige Feinheit, danach die nächste.
const LOD_DISTANCES: Array[float] = [80.0, 200.0, 420.0]
## Zellen pro Kachelseite je Feinheit: 1, 2, 4 und 8 m pro Zelle.
const LOD_CELLS: Array[int] = [64, 32, 16, 8]
const UPDATE_STEP := 4.0

var _heights: PackedFloat32Array
var _lod_meshes: Array[ArrayMesh] = []
var _chunks: Array[MeshInstance3D] = []
var _chunk_lods: PackedInt32Array
var _last_update := Vector3.INF
var _inner_material: ShaderMaterial


func _ready() -> void:
	_heights = INNER.heights.get_data().to_float32_array()
	for cells in LOD_CELLS:
		_lod_meshes.append(_make_grid(INNER.chunk_size, cells, 6.0))
	_chunks = _add_chunks(INNER, INNER_SURFACE, _lod_meshes[-1], 6.0, false)
	_inner_material = _chunks[0].material_override
	_inner_material.set_shader_parameter("rock_shadow_map", ROCK_SHADOWS)
	_chunk_lods.resize(_chunks.size())
	_chunk_lods.fill(LOD_CELLS.size() - 1)
	var outer_mesh := _make_grid(OUTER.chunk_size, roundi(OUTER.chunk_size / OUTER.spacing), 30.0)
	_add_chunks(OUTER, OUTER_SURFACE, outer_mesh, 30.0, true)
	_add_collision()


func _process(_delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera and camera.global_position.distance_to(_last_update) > UPDATE_STEP:
		_last_update = camera.global_position
		_update_lods(_last_update)


## Bodenhöhe an einer Stelle der 1 x 1 km großen Karte.
func get_height(x: float, z: float) -> float:
	var n := INNER.heights.get_width()
	var fx := clampf((x + INNER.half_extent()) / INNER.spacing, 0.0, n - 1.001)
	var fz := clampf((z + INNER.half_extent()) / INNER.spacing, 0.0, n - 1.001)
	var i := int(fx)
	var j := int(fz)
	var u := fx - i
	var v := fz - j
	# Gleiche Dreiecke wie Gitter und Kollision, sonst schwebt man bis zu 13 cm daneben.
	var right := _heights[j * n + i + 1]
	var below := _heights[(j + 1) * n + i]
	if u + v < 1.0:
		var near := _heights[j * n + i]
		return near + (right - near) * u + (below - near) * v
	var far := _heights[(j + 1) * n + i + 1]
	return far + (below - far) * (1.0 - u) + (right - far) * (1.0 - v)


## Richtung senkrecht zum Boden, über gut einen halben Meter gemittelt.
func get_normal(x: float, z: float) -> Vector3:
	return Vector3(get_height(x - 0.3, z) - get_height(x + 0.3, z), 0.6,
			get_height(x, z - 0.3) - get_height(x, z + 0.3)).normalized()


func get_shadow_materials() -> Array[ShaderMaterial]:
	return [_inner_material]


func _update_lods(eye: Vector3) -> void:
	for k in _chunks.size():
		var chunk := _chunks[k]
		var box := chunk.custom_aabb
		box.position += chunk.position
		var distance := eye.distance_to(eye.clamp(box.position, box.end))
		var lod := LOD_DISTANCES.size()
		for level in LOD_DISTANCES.size():
			if distance < LOD_DISTANCES[level]:
				lod = level
				break
		if lod != _chunk_lods[k]:
			_chunk_lods[k] = lod
			chunk.mesh = _lod_meshes[lod]


func _add_collision() -> void:
	var shape := HeightMapShape3D.new()
	shape.map_width = INNER.heights.get_width()
	shape.map_depth = INNER.heights.get_width()
	shape.map_data = _heights
	var collider := CollisionShape3D.new()
	collider.shape = shape
	var body := StaticBody3D.new()
	body.add_child(collider)
	add_child(body)


func _add_chunks(data: TerrainData, surface: Texture2D, mesh: ArrayMesh, skirt: float,
		skip_center: bool) -> Array[MeshInstance3D]:
	var half := data.half_extent()
	var material := ShaderMaterial.new()
	material.shader = SHADER
	material.set_shader_parameter("height_map", ImageTexture.create_from_image(data.heights))
	material.set_shader_parameter("surface_map", surface)
	material.set_shader_parameter("detail_map", DETAIL)
	material.set_shader_parameter("half_extent", half)
	material.set_shader_parameter("spacing", data.spacing)
	material.set_shader_parameter("surface_spacing", half * 2.0 / (surface.get_width() - 1))

	var result: Array[MeshInstance3D] = []
	var count := data.chunks_per_side()
	for j in count:
		for i in count:
			if skip_center and i == count / 2 and j == count / 2:
				continue
			var bounds := data.chunk_bounds[j * count + i]
			var chunk := MeshInstance3D.new()
			chunk.mesh = mesh
			chunk.material_override = material
			chunk.position = Vector3(i * data.chunk_size - half, 0.0, j * data.chunk_size - half)
			# Die Höhe entsteht erst im Shader, also muss Godot sie hier erfahren.
			chunk.custom_aabb = AABB(Vector3(0.0, bounds.x - skirt, 0.0),
					Vector3(data.chunk_size, bounds.y - bounds.x + skirt, data.chunk_size))
			add_child(chunk)
			result.append(chunk)
	return result


## Flaches Gitter mit einer nach unten hängenden Schürze am Rand.
func _make_grid(size: float, cells: int, skirt: float) -> ArrayMesh:
	var side := cells + 3
	var step := size / cells
	var vertices := PackedVector3Array()
	var indices := PackedInt32Array()
	for j in side:
		for i in side:
			var ci := clampi(i - 1, 0, cells)
			var cj := clampi(j - 1, 0, cells)
			var on_skirt := i == 0 or j == 0 or i == side - 1 or j == side - 1
			vertices.append(Vector3(ci * step, -skirt if on_skirt else 0.0, cj * step))
	for j in side - 1:
		for i in side - 1:
			var a := j * side + i
			indices.append_array([a, a + 1, a + side, a + 1, a + side + 1, a + side])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
