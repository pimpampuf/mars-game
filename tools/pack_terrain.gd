extends SceneTree
## Packt die Ergebnisse aus tools/mars/ in Godot-Dateien unter res://terrain/.
## Aufruf: godot --headless --path . -s tools/pack_terrain.gd -- <Datenordner>/work [Teil ...]
## Teile: heights, outer, rocks und die Namen der Bilder, ohne Angabe alles.

const CHUNK := 64
## Diese Bilder werden weniger stark verdichtet, weil man sie aus der Nähe sieht.
const FINE: Array[String] = ["ground_color", "rock_look"]
const IMAGES: Array[String] = ["ground_color", "ground_light", "ground_mid", "ground_far", "ground_info", "horizon",
		"gravel", "sand", "bedrock", "patches", "clouds", "footprint", "rock_look", "rock_shadows"]
## Klein und glatt, die bleiben unverdichtet.
const PLAIN: Array[String] = ["patches", "footprint"]


func _init() -> void:
	var parts := OS.get_cmdline_user_args()
	var folder := parts[0]
	parts.remove_at(0)
	for part in parts if parts else PackedStringArray(["heights", "outer", "rocks"] + IMAGES):
		match part:
			"heights": _pack_heights(folder.path_join("heights.bin"))
			"outer": _pack_outer(folder)
			"rocks": _pack_rocks(folder.path_join("rocks.bin"))
			_: _pack_image(folder, part)
	print("PACK_OK")
	quit()


## ASTC mit 8x8-Blöcken braucht nur 2 Bit je Bildpunkt (mit 4x4-Blöcken 8 Bit), und das iPad liest es direkt. Als PNG
## oder WebP lägen die großen Bilder mit je rund 90 MB im Grafikspeicher.
func _pack_image(folder: String, part: String) -> void:
	var image := Image.load_from_file(folder.path_join(part + ".png"))
	image.generate_mipmaps()
	if part not in PLAIN:
		image.convert(Image.FORMAT_RGBA8)
		image.compress(Image.COMPRESS_ASTC, Image.COMPRESS_SOURCE_GENERIC,
				Image.ASTC_FORMAT_4x4 if part in FINE else Image.ASTC_FORMAT_8x8)
	_save(ImageTexture.create_from_image(image), "res://terrain/%s.res" % part)


func _pack_heights(path: String) -> void:
	var bytes := FileAccess.get_file_as_bytes(path)
	var h := bytes.to_float32_array()
	var n := roundi(sqrt(h.size()))
	var chunks := (n - 1) / CHUNK
	var bounds := PackedVector2Array()
	for cj in chunks:
		for ci in chunks:
			var lo := INF
			var hi := -INF
			for j in range(cj * CHUNK, (cj + 1) * CHUNK + 1):
				for i in range(ci * CHUNK, (ci + 1) * CHUNK + 1):
					lo = minf(lo, h[j * n + i])
					hi = maxf(hi, h[j * n + i])
			bounds.append(Vector2(lo, hi))
	var data := TerrainData.new()
	data.heights = Image.create_from_data(n, n, false, Image.FORMAT_RF, bytes)
	data.spacing = 1.0
	data.chunk_size = CHUNK
	data.chunk_bounds = bounds
	_save(data, "res://terrain/inner.res")


func _pack_outer(folder: String) -> void:
	var data := OuterTerrain.new()
	var file := FileAccess.open(folder.path_join("outer.bin"), FileAccess.READ)
	var count := file.get_32()
	for k in count:
		var is_near := file.get_32()
		var points := file.get_32()
		var indices := file.get_32()
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = file.get_buffer(points * 12).to_vector3_array()
		arrays[Mesh.ARRAY_COLOR] = file.get_buffer(points * 16).to_color_array()
		arrays[Mesh.ARRAY_INDEX] = file.get_buffer(indices * 4).to_int32_array()
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		data.meshes.append(mesh)
		data.near_count += is_near
	var size := FileAccess.get_file_as_string(folder.path_join("horizon.txt")).split_floats("\n")
	data.horizon_low = size[0]
	data.horizon_high = size[1]
	_save(data, "res://terrain/outer.res")


func _pack_rocks(path: String) -> void:
	var field := RockField.new()
	var file := FileAccess.open(path, FileAccess.READ)
	var shapes := file.get_32()
	var levels := file.get_32()
	assert(levels == RockField.DETAIL_LEVELS)
	for shape in shapes:
		for level in levels:
			var points := file.get_32()
			var indices := file.get_32()
			var arrays := []
			arrays.resize(Mesh.ARRAY_MAX)
			arrays[Mesh.ARRAY_VERTEX] = file.get_buffer(points * 12).to_vector3_array()
			arrays[Mesh.ARRAY_INDEX] = file.get_buffer(indices * 4).to_int32_array()
			# Welche Form es ist, steht in jeder Ecke: die Lage im gemeinsamen Bild.
			var corner := PackedVector2Array()
			corner.resize(points)
			corner.fill(Vector2(shape % 4 / 4.0, floorf(shape / 4.0) / 2.0))
			arrays[Mesh.ARRAY_TEX_UV] = corner
			var mesh := ArrayMesh.new()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			field.meshes.append(mesh)
	for patterns: Array[PackedFloat32Array] in [field.small_patterns, field.pebble_patterns]:
		for shape in shapes:
			patterns.append(file.get_buffer(file.get_32() * 48).to_float32_array())
	for k in file.get_32():
		field.group_shape.append(file.get_32())
		field.group_size.append(file.get_32())
		var count := file.get_32()
		var box := file.get_buffer(24).to_float32_array()
		field.group_bounds.append(AABB(Vector3(box[0], box[1], box[2]), Vector3(box[3], box[4], box[5])))
		field.group_buffer.append(file.get_buffer(count * 48).to_float32_array())
		field.group_height.append(file.get_buffer(count * 4).to_float32_array())
	_save(field, "res://terrain/rocks.res")


func _save(data: Resource, path: String) -> void:
	var err := ResourceSaver.save(data, path, ResourceSaver.FLAG_COMPRESS)
	assert(err == OK)
	print(path)
