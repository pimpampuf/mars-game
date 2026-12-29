extends Node
# Bilder vom Verkaufsfenster ohne Wartezeit: --test=theke --out=<Ordner> [--teil=1|2|3]
var m; var n := 0
func _ready() -> void: m = get_parent(); run()
func w(x: float) -> void: await get_tree().create_timer(x).timeout
func frames(k: int) -> void: for i in k: await get_tree().process_frame
func pic(t: String) -> void: await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_jpg("%s/t%s_%d_%s.jpg" % [m.autotest.out, m.autotest.get("teil", "1"), n, t], 0.88); n += 1
func cust(i: int, want: Array, odd := "", t := 1.0) -> Dictionary:
	var s: Sim = m.s; var v: Veh = s.truck_of(m.me.team); s._spawn_cust(v); var k: Dictionary = s.cust[-1]; k.p = s._queue(v, i); k.y = v.yaw + PI / 2; k.st = 1; k.q = i; k.t = t; k.want = want; k.odd = odd; k.more = 1 if odd == "fress" else 0; return k
func look(p: Vector3) -> void: var d: Vector3 = (p - m.cam.global_position).normalized(); m.yaw = D.yaw_of(d); m.pitch = asin(d.y)
func run() -> void:
	m.fill = false; m.play(); m.fill = true; var s: Sim = m.s; var v: Veh = s.truck_of(m.me.team); var th: Theke = m.theke; await frames(2)
	for c in s.chrs: if c.team == m.me.team and c != m.me: c.pos = Vector3(0, 0, 0)
	s.enter(m.me, v, 1) if m.me.veh < 0 else s.swap_seat(m.me, 1); v.sell = {"left": 3, "next": 1e9, "stop": v.pos, "odd": true}; v.spr = 5; v.tubs = [{"f": "erdbeere", "n": 9}, {"f": "zitrone", "n": 10}, {"f": "schoko", "n": 4}, {"f": "vanille", "n": 7}]
	await frames(3); var fr := func(l: Vector3) -> Vector3: return m.view.vv[v.id].frame() * l
	match m.autotest.get("teil", "1"):
		"1":
			var k := cust(0, ["zitrone", 0, true]); await frames(4); await pic("leer")
			look(fr.call(Theke.CONES + Vector3(0, 0.22, 0))); await frames(2); await pic("waffeln"); th.base = 0
			look(fr.call(Theke.tub_at(1))); m.set_meta("bot_press", true); th.armed = true
			for q in [0.3, 0.55, 0.8]: th.k = q; th.kf = "zitrone"; await frames(1); th.k = q; await pic("kugel%d" % int(q * 100))
			m.remove_meta("bot_press"); th.base = 0; th.f = "zitrone"; th.k = 0; look(fr.call(Theke.SHAKER + Vector3(0, 0.2, 0))); await frames(2); th.armed = true; m.set_meta("bot_press", true); th.sk = 0.3; await frames(1); th.sk = 0.3; await pic("streusel"); m.remove_meta("bot_press"); th.spr = true
			look(k.p + Vector3(0, 1.35, 0)); await frames(2); await pic("fertig")
			s.serve(m.me, "zitrone", 0, true, k.id); for i in 4: await frames(1); await pic("geben%d" % i)
		"2":
			# von außen: alle Launen nebeneinander
			var ks: Array = []; for i in 4: ks.append(cust(i, ["zitrone", i % 2, true], ["", "promi", "fress", "eilig"][i], 20.0))
			for i in 4: ks[i].p = v.to_world(Vector3(3.2, 0, -2.0 + i * 1.3)); ks[i].st = 1; ks[i].y = v.yaw + PI / 2
			m.set_process(false); await frames(1); var foto := func(t: String, k: int) -> void:
				for i in k: m.view.update(0.05, 1.0)
				m.cam.global_transform = Transform3D(Basis.IDENTITY, v.to_world(Vector3(-0.8, 1.7, 0))).looking_at(v.to_world(Vector3(3.2, 0.95, 0))); m.cam.fov = 58; m.hud.visible = false; m.view.vv[v.id].visible = false; m.vm.visible = false; await pic(t)
			set_physics_process(false); m.set_physics_process(false); await foto.call("warten", 12); await foto.call("warten2", 5)
			for i in 4: m.view.event(["serve", m.me.id, ks[i].id, ["zitrone", "schoko", "erdbeere", "chili"][i], i % 2, true, 20, i != 3, 5, i == 2]); if i != 2: ks[i].st = 2 if i != 3 else 4; ks[i].t = 0.0
			await foto.call("nehmen", 3); await foto.call("nehmen2", 5); await foto.call("schlecken", 7); await foto.call("schlecken2", 12)
		"3":
			m.me.peer = 1; var c: Chr = s.chrs.filter(func(x): return x.team == m.me.team and x != m.me)[0] if s.chrs.filter(func(x): return x.team == m.me.team and x != m.me).size() else null
			if c: if c.veh >= 0: s.leave(c)
			if c: c.bot = null; c.peer = 2; s.enter(c, v, 3)
			var a := cust(0, ["schoko", 1, false], "promi"); var b := cust(1, ["chili", 0, true], "", 16.0); await frames(5); await pic("zwei"); th.base = 1; th.f = "schoko"; look(a.p + Vector3(0, 1.35, 0)); await frames(3); await pic("zwei_fertig")
	get_tree().quit()
