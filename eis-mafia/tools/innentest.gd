extends Node3D
# Bilder vom Innenleben: xvfb-run godot --path . res://tools/innentest.tscn -- <Ordner> [Anfang der Namen]
const L0 := Vector3(0, 0, 0); const T0 := Vector3(60, 0, 0)
func _ready() -> void:
	var a := OS.get_cmdline_user_args(); var out: String = a[0]; DirAccess.make_dir_recursive_absolute(out); var only: String = a[1] if a.size() > 1 else ""
	var sun := DirectionalLight3D.new(); sun.rotation = Vector3(-0.72, 0.75, 0); sun.light_color = Color("ffe2b4"); sun.light_energy = 1.55; sun.shadow_enabled = true; sun.directional_shadow_max_distance = 60; add_child(sun)
	var env := Environment.new(); env.background_mode = Environment.BG_COLOR; env.background_color = Color("8fc8f0"); env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color("c9d6ff"); env.ambient_light_energy = 0.85; env.tonemap_mode = Environment.TONE_MAPPER_AGX; env.tonemap_white = 5.0; env.tonemap_exposure = 1.12; env.adjustment_enabled = true; env.adjustment_saturation = 1.22; env.adjustment_contrast = 1.06; env.glow_enabled = true; env.glow_intensity = 0.5; env.glow_bloom = 0.04; env.glow_hdr_threshold = 1.3
	var we := WorldEnvironment.new(); we.environment = env; add_child(we)
	var g := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(300, 300); g.mesh = pm; var fm := StandardMaterial3D.new(); fm.albedo_color = Color("8a8078"); g.material_override = fm; add_child(g)
	for n in ["b_lager", "b_lager_in"]:
		if only == "kasten" and n == "b_lager": continue
		D.tint(D.mi(n, self, L0), [Color(D.COL[0]).lightened(0.35) if n == "b_lager" else D.COL[0], D.COLD[0]])
	for p in LagerPlan.LAMPS: _lamp(L0 + p, 11.0, 2.4)
	var i := 0
	for p in LagerPlan.TUBS: D.mi("i_tub_" + D.NORMAL[i % 4], self, L0 + p); i += 1
	if only == "kasten":
		for b in LagerPlan.BOXES: var m := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(b[2], b[4], b[3]); m.mesh = bm; m.position = Vector3(b[0], b[5] + b[4] / 2.0, b[1]); var mm := StandardMaterial3D.new(); mm.albedo_color = Color(1, 0, 1, 0.35); mm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.material_override = mm; add_child(m)
	var t := Node3D.new(); t.position = T0; add_child(t)
	for n in ["t_body", "t_inside", "t_horns"]: D.tint(D.mi(n, t), [D.COL[0], D.COLD[0]])
	var dl := D.mi("t_door_l", t, Vector3(-0.42, 0.78, 3.36)); dl.rotation.y = 0.0; var dr := D.mi("t_door_r", t, Vector3(0.66, 0.78, 3.36)); D.tint(dl, [D.COL[0]]); D.tint(dr, [D.COL[0]])
	if only.begins_with("w_offen"): dl.rotation.y = -1.9; dr.rotation.y = 1.9
	var st := D.mi("t_steer", t, Vector3(-0.54, 1.70, -1.84)); st.rotation.x = 1.1
	for w in [Vector3(1.18, 0.53, -2.1), Vector3(-1.18, 0.53, -2.1), Vector3(1.18, 0.53, 2.1), Vector3(-1.18, 0.53, 2.1)]: D.mi("t_wheel", t, w)
	D.mi("t_cone_chili", t, Vector3(-0.35, 3.1, 1.95)); _lamp(T0 + Vector3(0, 2.6, 1.2), 4.5, 1.6)
	for k in 6: var m := D.mi("i_tub_" + (D.NORMAL + ["chili", "ink"])[k], t, Vector3(0.94, 1.43, -0.30 + k * 0.30)); m.scale = Vector3.ONE * 0.52
	for k in 5: var m := D.mi("i_tub_" + D.NORMAL[k % 4], t, Vector3(0.87, [0.92, 1.42, 1.92][k / 2], 2.0 + (k % 2) * 0.33)); m.scale = Vector3.ONE * 0.55
	var ws := ["shotgun", "smg", "rifle", "launcher"]
	for k in 4: var m := D.mi("w_" + ws[k], t, Vector3(-0.90, 1.32, 0.03 + k * 0.22)); m.scale = Vector3.ONE * 0.58; m.rotation = Vector3(PI / 2, 0, 0)
	if only == "teile" or only == "w_teile":
		for k in D.SLOTS: for q in D.SLOTS[k]: var m := D.mi("u_cannon_base" if k == "cannon" else "u_" + k, t, q[0], deg_to_rad(q[1])); m.scale = Vector3.ONE * (0.75 if k == "motor" else 1.0)
	if only.begins_with("h"):
		var x := 0.0
		for n in ["h_0", "h_s1", "h_s2", "h_3", "h_4", "b_supermarkt"]: D.tint(D.mi(n, self, Vector3(200 + x, 0, 0)), [Color("ff9e80"), Color("d8553a"), Color("3f7f8f")]); x += 10.5 if n != "h_4" else 14.0
		x = 0.0
		for n in ["d_lamp", "b_stand", "d_tree", "d_palm", "v_cool", "v_car", "d_bench"]: D.tint(D.mi(n, self, Vector3(203 + x, 0, -8)), [Color("38a6d8")]); x += 6.0
	var S := {"h_strasse": [Vector3(208, 2.6, -17), Vector3(214, 3, 0)], "h_weit": [Vector3(196, 5, -24), Vector3(226, 3, 0)],"l_halle": [Vector3(-2, 2.4, -7.6), Vector3(1, 2.2, 5)], "l_werkbank": [Vector3(2.5, 2.2, -4.5), Vector3(9, 1.6, 0.5)], "l_rechts": [Vector3(3, 2.4, 1), Vector3(-8, 1.5, -5)], "l_vorn": [Vector3(-4, 2.6, 3), Vector3(5, 1.5, -8.5)], "l_kuehl": [Vector3(3.6, 2.0, 4.6), Vector3(6, 1.2, 8)], "l_buero": [Vector3(-3.4, 2.1, 4.5), Vector3(-7.4, 1.2, 7.4)], "l_buero2": [Vector3(-8.8, 2.1, 4.8), Vector3(-2.5, 1.3, 7.4)], "l_galerie": [Vector3(-1.5, 4.9, 4.5), Vector3(5.5, 3.6, 7.8)], "l_galerie2": [Vector3(0.5, 5.0, 4.6), Vector3(-5, 3.7, 7.2)], "l_oben": [Vector3(-8.9, 5.0, 4.9), Vector3(3, 1.5, -6)], "l_aussen": [Vector3(-13, 5, -24), Vector3(0, 3.5, 0)],
		"w_vorn": [Vector3(-0.54, 2.3, -1.15), Vector3(-0.54, 2.05, -4)], "w_zurueck": [Vector3(-0.35, 2.3, -1.3), Vector3(0.15, 1.75, 3)], "w_theke": [Vector3(-0.15, 2.33, 0.6), Vector3(1.6, 1.6, 0.6)], "w_schrank": [Vector3(0.45, 2.3, 0.75), Vector3(-1, 1.6, 0.8)], "w_kuehl": [Vector3(-0.4, 2.3, 1.2), Vector3(0.9, 1.5, 2.5)], "w_hecktuer": [Vector3(0.1, 2.3, -0.4), Vector3(0.1, 1.7, 3.3)], "w_nachvorn": [Vector3(0.1, 2.3, 2.9), Vector3(0.05, 1.7, -1)], "w_aussen": [Vector3(5, 2.6, 3.5), Vector3(0, 1.6, 0)], "w_offen": [Vector3(-2.2, 2.6, 8), Vector3(0.1, 1.6, 2)], "w_teile": [Vector3(4.5, 4.4, 6.5), Vector3(0, 1.9, 0)], "w_links": [Vector3(-5.5, 2.4, -4), Vector3(0, 1.6, 0)]}
	if only == "kasten": S = {"kasten1": [Vector3(-2, 16, -14), Vector3(0, 0, 0)], "kasten2": [Vector3(0, 2.4, -7), Vector3(0, 2, 5)]}
	var c := Camera3D.new(); c.fov = 72; c.near = 0.05; add_child(c); c.make_current()
	for k in S:
		if only != "" and not k.begins_with(only): continue
		var o := T0 if k.begins_with("w_") else L0; c.look_at_from_position(o + S[k][0], o + S[k][1]); c.fov = 72 if not k in ["w_vorn", "w_zurueck", "w_theke", "w_schrank", "w_kuehl"] else 80
		for q in 2: await get_tree().process_frame
		await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_jpg("%s/%s.jpg" % [out, k], 0.9)
	print("FERTIG"); get_tree().quit()
func _lamp(p: Vector3, r: float, e: float) -> void: var l := OmniLight3D.new(); l.position = p; l.omni_range = r; l.light_energy = e; l.light_color = Color("ffe0b0"); add_child(l)
