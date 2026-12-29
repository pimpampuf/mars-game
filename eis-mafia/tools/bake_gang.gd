extends SceneTree
# Rechnet die KayKit-Animationen in assets/gang.res um: godot --headless --path . -s tools/bake_gang.gd
const C := ["Idle_A", "Walking_A", "Running_A", "Running_Strafe_Left", "Running_Strafe_Right", "Walking_Backwards", "Ranged_1H_Aiming", "Sneaking", "Crouching", "Jump_Idle"]
func _init() -> void: _go()
func _go() -> void:
	var k: Kay = load("res://tools/stil/kay.gd").new(); root.add_child(k); await process_frame; var g := Gang.new()
	for c in C:
		var d := PackedFloat32Array()
		for i in Gang.N:
			var p := k.pose(c, float(i) / Gang.N); var q := (p.b as Basis).get_rotation_quaternion(); var h := (p.head as Basis).get_rotation_quaternion(); d.append_array([q.x, q.y, q.z, q.w, h.x, h.y, h.z, h.w, p.y])
			for s in 2: d.append(((p.fr[s] as Basis) * Vector3.FORWARD).y)
			for l in [p.f, p.h, p.pole]: for s in 2: d.append_array([l[s].x, l[s].y, l[s].z])
		g.clips[c] = d; print(c, " ", d.size())
	print(ResourceSaver.save(g, "res://assets/gang.res", ResourceSaver.FLAG_COMPRESS)); quit()
