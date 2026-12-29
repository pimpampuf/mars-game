extends SceneTree
# Fügt einzelne neu gebaute Modelle in assets/models.res ein, ohne alles neu zu bauen:
# python export.py <Ordner> <Namensanfang ...>, dann godot --headless --path . -s tools/add_models.gd -- <Ordner>
func _init() -> void:
	var dir: String = OS.get_cmdline_user_args()[0]; var man: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir + "/models_part.json")); var f := FileAccess.open(dir + "/models.bin", FileAccess.READ)
	var old: Image = (load("res://assets/mats.res") as ImageTexture).get_image(); var alt := load("res://assets/models.res") as Resource; var lib: Dictionary = alt.get_meta("m"); var figs: Dictionary = alt.get_meta("f", {}); for n in man.get("figs", {}): figs[n] = man.figs[n]
	if man.has("figs"):
		# alte Teile der Kunden, die keiner mehr benutzt, fliegen raus
		var gut := {}; for q in figs.values(): for w in q.values(): if w is String: gut[w] = true
		for n in lib.keys(): if (n.begins_with("l_") or n.begins_with("f_") or n.begins_with("p_civ") or n in ["i_koffer", "i_tasche", "i_handy", "i_flasche"]) and not gut.has(n): lib.erase(n)
	var toy = load("res://assets/toy.tres"); var gl = load("res://assets/glass.tres")
	# gleiche Materialien wiederverwenden, neue hinten anhängen
	var cols: Array = []; for i in old.get_width(): cols.append(range(6).map(func(y): return old.get_pixel(i, y)))
	var ids: Array = []
	for m in man.mats:
		var c := [Color(m.c[0], m.c[1], m.c[2], m.r), Color(m.c2[0], m.c2[1], m.c2[2], m.p), Color(m.k, m.n, m.get("ta", 0), m.get("tb", 0)), Color(m.shirt[0], m.shirt[1], m.shirt[2]), Color(m.tie[0], m.tie[1], m.tie[2]), Color(m.lap[0], m.lap[1], m.lap[2])]
		var at := -1; for i in cols.size(): if range(6).all(func(y): return cols[i][y].is_equal_approx(c[y])): at = i; break
		if at < 0: at = cols.size(); cols.append(c)
		ids.append(at)
	var img := Image.create_empty(cols.size(), 6, false, Image.FORMAT_RGBAF); for i in cols.size(): for y in 6: img.set_pixel(i, y, cols[i][y])
	for name in man.models:
		var im := ImporterMesh.new()
		for s in man.models[name]:
			f.seek(int(s.off)); var nv := int(s.nv); var v := f.get_buffer(nv * 36).to_float32_array(); var ix := f.get_buffer(int(s.ni) * 4).to_int32_array(); var P := PackedVector3Array(); var N := PackedVector3Array(); var U := PackedVector2Array(); var U2 := PackedVector2Array()
			for i in nv: var o := i * 9; P.append(Vector3(v[o], v[o + 1], v[o + 2])); N.append(Vector3(v[o + 3], v[o + 4], v[o + 5])); U.append(Vector2(v[o + 6], v[o + 7])); U2.append(Vector2(ids[int(v[o + 8])] + 0.5, 0))
			var a := []; a.resize(Mesh.ARRAY_MAX); a[0] = P; a[1] = N; a[Mesh.ARRAY_TEX_UV] = U; a[Mesh.ARRAY_TEX_UV2] = U2; a[Mesh.ARRAY_INDEX] = ix; im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, gl if s.glass else toy)
		im.generate_lods(25, 60, []); lib[name] = im.get_mesh(); print(name)
	ResourceSaver.save(ImageTexture.create_from_image(img), "res://assets/mats.res", ResourceSaver.FLAG_COMPRESS)
	var r := Resource.new(); r.set_meta("m", lib); r.set_meta("f", figs); ResourceSaver.save(r, "res://assets/models.res", ResourceSaver.FLAG_COMPRESS)
	print("Modelle: ", lib.size(), " Tabelle ", old.get_width(), " -> ", cols.size()); quit()
