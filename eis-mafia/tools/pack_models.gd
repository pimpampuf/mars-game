extends SceneTree
# Macht aus models.bin/json fertige Godot-Netze: godot --headless --path . -s tools/pack_models.gd -- <Ordner>
func _init() -> void:
	var dir: String = OS.get_cmdline_user_args()[0]
	var man: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir + "/models.json"))
	var f := FileAccess.open(dir + "/models.bin", FileAccess.READ)
	var mats: Array = man.mats
	var img := Image.create_empty(mats.size(), 6, false, Image.FORMAT_RGBAF)
	for i in mats.size():
		var m: Dictionary = mats[i]
		img.set_pixel(i, 0, Color(m.c[0], m.c[1], m.c[2], m.r))
		img.set_pixel(i, 1, Color(m.c2[0], m.c2[1], m.c2[2], m.p))
		img.set_pixel(i, 2, Color(m.k, m.n, 0, 0))
		img.set_pixel(i, 3, Color(m.shirt[0], m.shirt[1], m.shirt[2]))
		img.set_pixel(i, 4, Color(m.tie[0], m.tie[1], m.tie[2]))
		img.set_pixel(i, 5, Color(m.lap[0], m.lap[1], m.lap[2]))
	ResourceSaver.save(ImageTexture.create_from_image(img), "res://assets/mats.res", ResourceSaver.FLAG_COMPRESS)
	var toy := ShaderMaterial.new(); toy.shader = load("res://shaders/toy.gdshader"); toy.set_shader_parameter("mats", load("res://assets/mats.res"))
	ResourceSaver.save(toy, "res://assets/toy.tres")
	var gl := ShaderMaterial.new(); gl.shader = load("res://shaders/glass.gdshader"); ResourceSaver.save(gl, "res://assets/glass.tres")
	toy = load("res://assets/toy.tres"); gl = load("res://assets/glass.tres")
	var lib := {}
	for name in man.models:
		var im := ImporterMesh.new()
		for s in man.models[name]:
			f.seek(int(s.off))
			var nv := int(s.nv); var v := f.get_buffer(nv * 36).to_float32_array(); var ix := f.get_buffer(int(s.ni) * 4).to_int32_array()
			var P := PackedVector3Array(); var N := PackedVector3Array(); var U := PackedVector2Array(); var U2 := PackedVector2Array()
			P.resize(nv); N.resize(nv); U.resize(nv); U2.resize(nv)
			for i in nv:
				var o := i * 9
				P[i] = Vector3(v[o], v[o + 1], v[o + 2]); N[i] = Vector3(v[o + 3], v[o + 4], v[o + 5]); U[i] = Vector2(v[o + 6], v[o + 7]); U2[i] = Vector2(v[o + 8], 0)
			var a := []; a.resize(Mesh.ARRAY_MAX); a[0] = P; a[1] = N; a[Mesh.ARRAY_TEX_UV] = U; a[Mesh.ARRAY_TEX_UV2] = U2; a[Mesh.ARRAY_INDEX] = ix
			im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, gl if s.glass else toy)
		im.generate_lods(25, 60, [])
		lib[name] = im.get_mesh()
	var r := Resource.new(); r.set_meta("m", lib)
	ResourceSaver.save(r, "res://assets/models.res", ResourceSaver.FLAG_COMPRESS)
	print("Modelle: ", lib.size(), " Tabelle ", mats.size())
	quit()
