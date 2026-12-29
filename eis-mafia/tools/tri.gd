extends SceneTree
func _init():
	var c = load("res://scripts/city.gd").new(); var D_ = load("res://scripts/data.gd"); var n := {}; var tot := 0; var t0 = Time.get_ticks_msec()
	for p in c.props: n[p[0]] = n.get(p[0], 0) + 1
	var l := []
	for k in n:
		var m = D_.mesh(k); var t := 0
		for i in m.get_surface_count(): t += m.surface_get_array_index_len(i) / 3
		l.append([t * n[k], k, n[k], t]); tot += t * n[k]
	l.sort(); l.reverse(); print(tot, " props ", c.props.size()); print(l.slice(0, 30))
	for k in ["t_body", "v_car", "v_cool", "b_lager", "p_chili_torso", "p_chili_head", "p_chili_hat", "p_chili_farm", "t_wheel"]: var m = D_.mesh(k); print(k, " ", m.surface_get_array_index_len(0) / 3, " ", m.get_aabb())
	quit()
