extends Node3D
# Kontaktbogen der Haltungen: xvfb-run godot --path . res://tools/posetest.tscn -- <Ziel.png>
func _ready() -> void:
	var L := DirectionalLight3D.new(); L.rotation = Vector3(-0.9, 0.6, 0); L.shadow_enabled = true; L.light_energy = 1.3; add_child(L)
	var W := WorldEnvironment.new(); var en := Environment.new(); en.background_mode = Environment.BG_COLOR; en.background_color = Color("f3c98a"); en.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; en.ambient_light_color = Color("dfe8ff"); en.ambient_light_energy = 0.6; en.tonemap_mode = Environment.TONE_MAPPER_AGX; W.environment = en; add_child(W)
	var F := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(60, 60); F.mesh = pm; var fm := StandardMaterial3D.new(); fm.albedo_color = Color("e8b878"); F.material_override = fm; add_child(F)
	var tests := [["idle", {}], ["pistole", {"weapon": "pistol"}], ["zielen", {"weapon": "pistol", "aim": true}], ["zwei", {"weapon": "smg", "two": true, "aim": true, "pitch": 0.3}], ["gewehr locker", {"weapon": "rifle", "two": true}], ["gehen", {"vel": 4.0}], ["rennen1", {"vel": 8.0, "t": 0.55}], ["rennen2", {"vel": 8.0, "t": 0.66}], ["rennen3", {"vel": 8.0, "weapon": "shotgun", "two": true, "t": 0.77}], ["sprung", {"grounded": false, "vy": 5.0}], ["fallen", {"grounded": false, "vy": -8.0}],
		["rolle", {"roll": 0.36, "vel": 8.0}], ["schlag1", {"melee": 0.12}], ["schlag2", {"melee": 0.2}], ["tragen", {"carry": "schoko", "vel": 3.0}], ["spritze1", {"act": "revive", "actp": 0.3, "t": 0.52}], ["spritze2", {"act": "revive", "actp": 0.3, "t": 0.85}], ["pillen", {"act": "pills", "actp": 0.5}], ["pruegeln", {"act": "repair", "actp": 0.5, "t": 0.8}], ["wuehlen", {"act": "loot"}], ["fahren", {"sit": "drive", "steer": 0.6}], ["tot", {"dead": true, "t": 1.0}], ["bombe", {"thr": 0.1}], ["hoch", {"up": 0.3}]]
	var ks := ["chili", "ink", "cheese", "atom", "civf", "police"]; var ps: Array = []
	for i in tests.size():
		var p := Puppet.new(); add_child(p); p.setup(ks[i % 6] if tests[i][0] != "x" else "chili", [Color("4aa3d8"), Color("30406a"), Color("e8b890"), Color("4a2a18")]); var o: Dictionary = tests[i][1]; var s := p.st; s.pos = Vector3((i % 8 - 3.5) * 2.1, 0, (i / 8 - 1) * 3.2); s.yaw = PI + 0.75
		for k in ["weapon", "two", "aim", "pitch", "grounded", "roll", "carry", "act", "actp", "sit", "steer"]: if o.has(k): s.set(k, o[k])
		if o.has("vel"): s.vel = D.fwd(s.yaw) * o.vel
		if o.has("vy"): s.vel.y = o.vy
		var T: float = o.get("t", 0.6); var n := int(T * 60)
		for q in n:
			if o.has("melee") and q == n - int(o.melee * 60): p.on_melee()
			if o.has("thr") and q == n - int(o.thr * 60): p.on_throw()
			if o.has("up") and q == n - int(o.up * 60): p.on_revive()
			if o.has("dead") and q == 5: s.dead = true; p.on_die(Vector3.ZERO)
			if o.has("roll"): s.roll = 0.36
			p.update(1 / 60.0)
	var c := Camera3D.new(); c.position = Vector3(0, 7.5, 13); c.rotation.x = -0.5; c.fov = 48; add_child(c); c.make_current()
	for i in 6: await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(OS.get_cmdline_user_args()[0]); get_tree().quit()
