extends Node3D
# Alle Familien nebeneinander, von vorn und schräg hinten: godot res://tools/famtest.tscn -- <Ziel.png>
func _ready() -> void:
	var L := DirectionalLight3D.new(); L.rotation = Vector3(-0.8, 0.5, 0); L.shadow_enabled = true; L.light_energy = 1.3; add_child(L)
	var W := WorldEnvironment.new(); var en := Environment.new(); en.background_mode = Environment.BG_COLOR; en.background_color = Color("f3c98a"); en.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; en.ambient_light_color = Color("dfe8ff"); en.ambient_light_energy = 0.6; en.tonemap_mode = Environment.TONE_MAPPER_FILMIC; W.environment = en; add_child(W)
	var F := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(60, 60); F.mesh = pm; var fm := StandardMaterial3D.new(); fm.albedo_color = Color("e8b878"); F.material_override = fm; add_child(F)
	for i in 18:
		var k: String = (D.FAMS + ["police"])[i % 9]; var p := Puppet.new(); add_child(p); p.setup(k); p.st.pos = Vector3((i % 9 - 4) * 1.35, 0, 0 if i < 9 else -2.6); p.st.yaw = PI - 0.15 if i < 9 else -0.5; p.st.weapon = "pistol"
		for q in 40: p.update(1 / 60.0)
		if i < 8 and OS.get_cmdline_user_args().size() < 2: D.mi("t_cone_" + k, self, Vector3((i - 4) * 1.35, 0.2, 2.0), 0.0); D.mi("i_tub_" + k, self, Vector3((i - 4) * 1.35 + 0.6, 0, 2.4), 0.0)
	var c := Camera3D.new(); c.position = Vector3(0, 3.6, 8.6); c.rotation.x = -0.32; c.fov = 48; add_child(c); c.make_current()
	for i in 6: await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(OS.get_cmdline_user_args()[0]); get_tree().quit()
