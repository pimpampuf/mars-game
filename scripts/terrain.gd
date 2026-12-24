class_name Terrain
extends Node3D
## Baut das Mars-Gelände aus den vorberechneten Daten in res://terrain/ auf.
## Kacheln nahe der Kamera sind fein, weiter weg werden sie gröber.

const SHADER := preload("res://shaders/terrain.gdshader")
const OUTER_SHADER := preload("res://shaders/terrain_outer.gdshader")
const HORIZON_SHADER := preload("res://shaders/horizon.gdshader")
const INNER: TerrainData = preload("res://terrain/inner.res")
const OUTER: OuterTerrain = preload("res://terrain/outer.res")
const GROUND_COLOR := preload("res://terrain/ground_color.res")
const GROUND_LIGHT := preload("res://terrain/ground_light.res")
const GROUND_INFO := preload("res://terrain/ground_info.res")
const ROCK_SHADOWS := preload("res://terrain/rock_shadows.res")
const GROUND_MID := preload("res://terrain/ground_mid.res")
const GROUND_FAR := preload("res://terrain/ground_far.res")
const HORIZON := preload("res://terrain/horizon.res")
const CLOUDS := preload("res://terrain/clouds.res")
## Nahaufnahmen des Bodens, siehe shaders/ground_detail.gdshaderinc.
const DETAIL := {
	"gravel_map": preload("res://terrain/gravel.res"),
	"sand_map": preload("res://terrain/sand.res"),
	"bedrock_map": preload("res://terrain/bedrock.res"),
	"patch_map": preload("res://terrain/patches.res"),
}
## Etwas innerhalb des Umlands, damit dessen Rand den Übergang verdeckt.
const HORIZON_RADIUS := 5985.0

## Kacheln (64 m) werden mit der Entfernung gröber: 1, 2 und 4 m pro Zelle.
const CHUNK_CELLS: Array[int] = [64, 32, 16]
const CHUNK_DISTANCES: Array[float] = [80.0, 200.0]
## Noch weiter weg fasst ein Block (128 m) vier Kacheln zusammen: 4 und 8 m pro Zelle.
const BLOCK := 2
const BLOCK_CELLS: Array[int] = [32, 16]
const BLOCK_DISTANCE := 200.0
const COARSE_DISTANCE := 420.0
const SKIRT := 6.0
const UPDATE_STEP := 4.0

var _heights: PackedFloat32Array
var _chunk_meshes: Array[ArrayMesh] = []
var _block_meshes: Array[ArrayMesh] = []
var _blocks: Array[MeshInstance3D] = []
var _chunks: Array = []  # je Block seine vier Kacheln
var _last_update := Vector3.INF
var _inner_material: ShaderMaterial
var _height_map: ImageTexture


func _ready() -> void:
	_heights = INNER.heights.get_data().to_float32_array()
	for cells in CHUNK_CELLS:
		_chunk_meshes.append(_make_grid(INNER.chunk_size, cells))
	for cells in BLOCK_CELLS:
		_block_meshes.append(_make_grid(INNER.chunk_size * BLOCK, cells))
	_height_map = ImageTexture.create_from_image(INNER.heights)
	_inner_material = _make_material(SHADER, {}, false)
	describe_ground(_inner_material)
	_add_blocks()
	_add_outer()
	_add_horizon()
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


## Tiefste und höchste Stelle der Kachel, in der dieser Punkt liegt, außerhalb der nächsten.
func get_height_range(x: float, z: float) -> Vector2:
	var last := INNER.chunks_per_side() - 1
	var i := clampi(int((x + INNER.half_extent()) / INNER.chunk_size), 0, last)
	var j := clampi(int((z + INNER.half_extent()) / INNER.chunk_size), 0, last)
	return INNER.chunk_bounds[j * INNER.chunks_per_side() + i]


## Richtung senkrecht zum Boden, über gut einen halben Meter gemittelt.
func get_normal(x: float, z: float) -> Vector3:
	return Vector3(get_height(x - 0.3, z) - get_height(x + 0.3, z), 0.6,
			get_height(x, z - 0.3) - get_height(x, z + 0.3)).normalized()


## Gibt einem Shader alle Karten vom Boden: Höhe, Farbe, Licht, Bodenart, Felsschatten.
func describe_ground(material: ShaderMaterial) -> void:
	material.set_shader_parameter("height_map", _height_map)
	material.set_shader_parameter("color_map", GROUND_COLOR)
	material.set_shader_parameter("light_map", GROUND_LIGHT)
	material.set_shader_parameter("info_map", GROUND_INFO)
	material.set_shader_parameter("rock_shadow_map", ROCK_SHADOWS)
	for key: String in DETAIL:
		material.set_shader_parameter(key, DETAIL[key])


func get_shadow_materials() -> Array[ShaderMaterial]:
	return [_inner_material]


func _update_lods(eye: Vector3) -> void:
	for k in _blocks.size():
		var block := _blocks[k]
		var distance := _distance_to(eye, block)
		block.visible = distance >= BLOCK_DISTANCE
		block.mesh = _block_meshes[0 if distance < COARSE_DISTANCE else 1]
		for chunk: MeshInstance3D in _chunks[k]:
			chunk.visible = not block.visible
			if chunk.visible:
				var near := _distance_to(eye, chunk)
				chunk.mesh = _chunk_meshes[0 if near < CHUNK_DISTANCES[0] else 1 if near < CHUNK_DISTANCES[1] else 2]


func _distance_to(eye: Vector3, part: MeshInstance3D) -> float:
	var from := part.position + part.custom_aabb.position
	return eye.distance_to(eye.clamp(from, from + part.custom_aabb.size))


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


func _make_material(shader: Shader, parameters: Dictionary, with_detail: bool) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = shader
	if with_detail:
		parameters.merge(DETAIL)
	for key: String in parameters:
		material.set_shader_parameter(key, parameters[key])
	return material


func _add_blocks() -> void:
	var count := INNER.chunks_per_side() / BLOCK
	for j in count:
		for i in count:
			_blocks.append(_add_part(i * BLOCK, j * BLOCK, BLOCK))
			var chunks: Array[MeshInstance3D] = []
			for n in BLOCK * BLOCK:
				chunks.append(_add_part(i * BLOCK + n % BLOCK, j * BLOCK + n / BLOCK, 1))
			_chunks.append(chunks)


## Ein Stück Gelände aus `wide` mal `wide` Kacheln ab Kachel (i, j).
func _add_part(i: int, j: int, wide: int) -> MeshInstance3D:
	var low := INF
	var high := -INF
	for n in wide * wide:
		var bounds := INNER.chunk_bounds[(j + n / wide) * INNER.chunks_per_side() + i + n % wide]
		low = minf(low, bounds.x)
		high = maxf(high, bounds.y)
	var size := INNER.chunk_size * wide
	var part := MeshInstance3D.new()
	part.material_override = _inner_material
	part.position = Vector3(i * INNER.chunk_size, 0.0, j * INNER.chunk_size) - Vector3(1, 0, 1) * INNER.half_extent()
	# Die Höhe entsteht erst im Shader, also muss Godot sie hier erfahren.
	part.custom_aabb = AABB(Vector3(0.0, low - SKIRT, 0.0), Vector3(size, high - low + SKIRT, size))
	add_child(part)
	return part


func _add_outer() -> void:
	var maps := {"mid_map": GROUND_MID, "far_map": GROUND_FAR}
	var near := _make_material(OUTER_SHADER, maps.merged({"with_detail": true}), true)
	var far := _make_material(OUTER_SHADER, maps, false)
	for k in OUTER.meshes.size():
		var part := MeshInstance3D.new()
		part.mesh = OUTER.meshes[k]
		part.material_override = near if k < OUTER.near_count else far
		add_child(part)


## Zylinder mit dem Panorama von allem, was weiter weg ist.
func _add_horizon() -> void:
	const SIDES := 96
	var vertices := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	for k in SIDES + 1:
		var angle := TAU * k / SIDES - PI
		var foot := Vector3(sin(angle), 0.0, -cos(angle)) * HORIZON_RADIUS
		vertices.append(foot + Vector3.UP * OUTER.horizon_high)
		vertices.append(foot + Vector3.UP * OUTER.horizon_low)
		uvs.append(Vector2(float(k) / SIDES, 0.0))
		uvs.append(Vector2(float(k) / SIDES, 1.0))
	for k in SIDES:
		var a := k * 2
		indices.append_array([a, a + 1, a + 2, a + 2, a + 1, a + 3])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var wall := MeshInstance3D.new()
	wall.mesh = mesh
	wall.material_override = _make_material(HORIZON_SHADER, {"horizon_map": HORIZON, "cloud_map": CLOUDS}, false)
	add_child(wall)


## Flaches Gitter mit einer nach unten hängenden Schürze am Rand, sie verdeckt Ritzen zum Nachbarn.
func _make_grid(size: float, cells: int) -> ArrayMesh:
	var side := cells + 3
	var step := size / cells
	var vertices := PackedVector3Array()
	var indices := PackedInt32Array()
	for j in side:
		for i in side:
			var ci := clampi(i - 1, 0, cells)
			var cj := clampi(j - 1, 0, cells)
			var on_skirt := i == 0 or j == 0 or i == side - 1 or j == side - 1
			vertices.append(Vector3(ci * step, -SKIRT if on_skirt else 0.0, cj * step))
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
