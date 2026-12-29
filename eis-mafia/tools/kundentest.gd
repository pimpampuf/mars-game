extends Node3D
# Alle Kundenfiguren im Spielaussehen: godot res://tools/kundentest.tscn -- <Ziel.png>
func _ready() -> void:
	var L := DirectionalLight3D.new(); L.rotation = Vector3(-0.8, 0.5, 0); L.shadow_enabled = true; L.light_energy = 1.3; add_child(L)
	var W := WorldEnvironment.new(); var en := Environment.new(); en.background_mode = Environment.BG_COLOR; en.background_color = Color("9db4c8"); en.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; en.ambient_light_color = Color("dfe8ff"); en.ambient_light_energy = 0.6; en.tonemap_mode = Environment.TONE_MAPPER_FILMIC; W.environment = en; add_child(W)
	var F := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(80, 80); F.mesh = pm; var fm := StandardMaterial3D.new(); fm.albedo_color = Color("8a98a8"); F.material_override = fm; add_child(F)
	var c := Camera3D.new(); c.position = Vector3(0, 2.6, 9.5); c.rotation.x = -0.15; c.fov = 30; add_child(c); c.make_current()
	var v := View.new(); var odds := ["promi", "eilig", "fress", "oma", "influ", "suff", "team", "", ""]
	for o in odds.size():
		var ps: Array = []; var n := 8 if o >= 6 else 5
		for i in n:
			var p := Puppet.new(); add_child(p); var look := (i << 15) if o < 6 else randi() & 0xfffff
			p.setup_kunde(D.gast("team%d" % i if o == 6 else odds[o], look)); v._dress(p, look); ps.append(p)
			p.st.pos = Vector3((i - (n - 1) / 2.0) * (1.1 if n == 8 else 1.75), 0, 0); p.st.yaw = PI - 0.25
			for q in 40: p.update(1 / 60.0)
		for i in 5: await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png("%s_%d.png" % [OS.get_cmdline_user_args()[0], o]); for p in ps: p.queue_free()
	v.free(); get_tree().quit()
