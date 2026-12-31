extends Node
# Automatischer Spieltest: spielt als Mensch und macht Bilder. xvfb-run godot --path . -- --test=<Ablauf> --out=<Ordner>
var m; var t := 0.0; var n := 0; var out := "/tmp/shots"; var step := 0
func _ready() -> void: m = get_parent(); out = m.autotest.get("out", out); DirAccess.make_dir_recursive_absolute(out); run()
# Zwischen den Bildern wird kein 3D gezeichnet, das spart in der Cloud viel Zeit (braucht --fixed-fps 60)
func shot(nm: String) -> void:
	get_viewport().disable_3d = false; for i in 2: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	_save(nm); get_viewport().disable_3d = true
func _save(nm: String) -> void: print(nm, " ", Time.get_ticks_msec(), "  Aufrufe ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), " Dreiecke ", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)); get_viewport().get_texture().get_image().save_jpg("%s/%02d_%s.jpg" % [out, n, nm], 0.88); n += 1
func w(x: float) -> void: await get_tree().create_timer(x).timeout
func inp(d: Dictionary) -> void: m.set_meta("bot_in", d)
func skip(sec: float) -> void:   # Zeit vorspulen
	for i in int(sec * 30): m.s.tick(1 / 30.0); m.s.events.clear()
	m.view.before_tick()
func run() -> void:
	get_viewport().disable_3d = true; await w(1.0); var k: String = m.autotest.test
	if k == "menu": await shot("menue"); m.menu.open("help"); await w(0.3); await shot("hilfe"); m.menu.open("settings"); await w(0.3); await shot("einst"); m.menu.open("join"); await w(0.3); await shot("join")
	# Orte an einer Straße: x Meter in Fahrtrichtung, z Meter nach rechts vom rechten Fahrstreifen, Blick relativ zur Straße
	var Q: Dictionary = City.get_city().spots.filter(func(z): return z.d == 1 and City.get_city().node_dist(z.p) > 24)[0]
	var O := func(x: float, z: float) -> Vector3: return Q.p + D.fwd(Q.yaw) * x + D.right(Q.yaw) * z
	var Y := func(y: float) -> float: return y + Q.yaw + PI / 2
	if k == "look":
		m.play(); await w(1.0); await shot("start"); inp({"f": 1.0, "sprint": true}); m.yaw = 0.8; await w(0.7); await shot("rennen"); inp({"aim": true, "fire": true}); await w(0.6); await shot("schuss"); inp({})
		var v = m.s.truck_of(m.my_team); m.me.pos = v.pos + Vector3(0, 0, 2.2); await w(0.4); await shot("amwagen"); m.cmd(["act", "enter", v.id]); await w(0.3)
		if m.me.veh < 0: print("FEHLER nicht eingestiegen ", m.s.options(m.me))
		inp({"f": 1.0}); await w(1.6); await shot("fahren"); inp({"f": 1.0, "r": 1.0}); await w(1.0); await shot("kurve"); inp({}); m.hud.bigmap = true; await w(0.4); await shot("karte"); m.hud.bigmap = false
		v.pos = O.call(0, 0); v.yaw = Q.yaw; v.vel = Vector2.ZERO; m.s.swap_seat(m.me, 0); await w(0.5); m.press(KEY_F); m.s.swap_seat(m.me, 1); await w(9.0); await shot("verkauf"); m.serve(0); await w(0.25); await shot("verkauf2")
	var S; var v; var me
	if k == "was":
		# was kostet wie viel: jede Gruppe einmal ausblenden
		RenderingServer.render_loop_enabled = true; m.get_viewport().disable_3d = false
		m.play(); await w(0.6); S = m.s; S.time = 200; var c = S.chrs[3]; m.me.pos = c.pos + Vector3(4, 0, 4); m.yaw = 1.7; await w(0.2)
		var grp := {}
		for n in m.find_children("*", "GeometryInstance3D", true, false):
			if n is Label3D or not n.visible: continue
			var key := "?"
			if n is MeshInstance3D and n.mesh: key = n.mesh.resource_name if n.mesh.resource_name != "" else n.mesh.get_class()
			for z in D._lib: if n is MeshInstance3D and D._lib[z] == n.mesh: key = z
			var q = n; while q and q != m.view.city and q.get_parent() != m.view: q = q.get_parent()
			if q != m.view.city: key = q.get_class() + (q.get_script().resource_path.get_file() if q and q.get_script() else "")
			key = key.left(3) if key[1] == "_" else key
			if not grp.has(key): grp[key] = []
			grp[key].append(n)
		var ms := func(): return [Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000]
		for i in 6: await RenderingServer.frame_post_draw
		var b0: Array = ms.call(); print("WAS alles ", b0); var out := []
		for key in grp:
			for n in grp[key]: n.layers = 0
			for i in 2: await RenderingServer.frame_post_draw
			var b1: Array = ms.call(); out.append([b0[1] - b1[1], b0[0] - b1[0], key, grp[key].size()]); print("WAS %dk %d aufrufe %s x%d" % out[-1])
			for n in grp[key]: n.layers = 1
		m.get_tree().quit(); return
	if k.begins_with("stadt"):
		# stadt0: von oben, stadt1 bis stadt4: Blicke aus Augenhöhe
		m.play(); await w(0.6); S = m.s; m.hud.visible = false; m.set_process(false); var C: Camera3D = m.cam; C.fov = 62
		var views: Array = {"stadt0": [[Vector3(0, 330, 1), Vector3.ZERO], [Vector3(60, 75, 215), Vector3(0, 0, 60)], [Vector3(-190, 45, -120), Vector3(-60, 0, -50)]],
			"stadt1": [["r", 4, 0], ["r", 1, 3], ["r", 2, 20], ["l", 0]], "stadt2": [["r", 3, 8], ["r", 5, 30], ["r", 0, 12], ["r", 6, 5]], "stadt3": [["r", 7, 2], ["r", 8, 10], ["b", 5], ["b", 2], ["p"]], "stadt5": [[Vector3(70, 60, 130), Vector3(72, 0, 72)], [Vector3(70, 130, 170), Vector3(72, 0, 72)], [Vector3(75, 60, -20), Vector3(85, 0, -75)], [Vector3(-60, 60, -20), Vector3(-90, 0, -60)]], "stadt4": [["l", 1], ["i", 0], ["w"], ["r", 4, 21], ["r", 6, 40]]}[k]
		for q in views:
			var a = q[0]; var b
			if a is String:
				if a == "r": var l: Array = S.city.spots.filter(func(z): return z.d == q[1]); var z: Dictionary = l[q[2] % l.size()]; a = z.p + Vector3(0, 2.6, 0); b = a + D.fwd(z.yaw) * 10 + D.right(z.yaw) * 2
				elif a == "l": a = S.city.lloc(q[1], Vector3(7, 3.0, -24)); b = S.city.lager[q[1]].pos + Vector3(0, 2, 0)
				elif a == "i": S._gate(q[1], true); a = S.city.lloc(q[1], Vector3(3, 2.4, -7.5)); b = S.city.lloc(q[1], Vector3(-1.5, 1.5, 5))
				elif a == "b": var an: float = City.SEC[q[1]] * PI / 4; a = City.at(an - 0.12, 183) + Vector3(0, 2.6, 0); b = City.at(an + 0.1, 190)
				elif a == "p": b = S.city.pond.pos; a = b + Vector3(13, 4, 9)
				elif a == "w": var h: Dictionary = S.city.shops.filter(func(z): return z.kind == "werkstatt")[0]; a = h.pos + D.fwd(h.yaw) * 13 + D.right(h.yaw) * 6 + Vector3(0, 3, 0); b = h.pos
			else: b = q[1]
			C.look_at_from_position(a, b, Vector3.UP if absf((b - a).normalized().y) < 0.98 else Vector3.FORWARD); m.view.update(0.016, 1.0); await w(0.15); m.view.update(0.016, 1.0); await shot("bild")
	if k in ["kampf", "wagen", "laden", "rest", "kampf2", "wagen2", "laden2", "rest2"] or k.begins_with("innen"): m.play(); S = m.s; S.time = 200.0; v = S.truck_of(m.my_team); me = m.me; await w(0.5)
	if k == "kampf":
		var foes: Array = S.chrs.filter(func(c): return c.team == 1); me.pos = O.call(-8, -2); m.yaw = Q.yaw; var i := 0
		for f in foes: f.pos = O.call(1 + i * 2.0, -3.5 + i * 1.5); f.veh = -1; i += 1
		for vv in S.vehs: vv.seats = vv.seats.map(func(x): return -1 if x >= 0 and S.chrs[x].veh < 0 else x)
		S._give(me, "smg", 90, me.pos); inp({"aim": true, "fire": true}); await w(0.7); await shot("mp"); S._give(me, "shotgun", 9, me.pos); await w(0.8); await shot("schrot"); inp({}); me.hp = 100; S.die(foes[0], me, "smg"); await w(0.25); await shot("tot1"); await w(0.7); await shot("tot2")
	if k == "kampf2":
		var foes: Array = S.chrs.filter(func(c): return c.team == 1); foes[0].veh = -1; foes[0].pos = O.call(-6, -3); me.pos = O.call(-8, -2); m.yaw = Q.yaw; S.die(foes[0], me, "smg"); await w(0.6)
		me.pos = foes[0].pos + Vector3(-1.2, 0, 0); await w(0.2); S.act(me, "grab", foes[0].id); await w(0.9); inp({"f": 1.0}); await w(0.5); await shot("tragen"); inp({}); S.drop_held(me)
		var mate: Chr = S.chrs.filter(func(c): return c.team == 0 and c != me)[0]; S.leave(mate); mate.pos = me.pos + Vector3(1.3, 0, 0.4); S.die(mate, foes[1], "x")
		for f in foes: f.alive = false; f.pos = Vector3(-100, 0, 100)
		await w(0.8); S.act(me, "revive", mate.id); await w(0.7); await shot("spritze"); S._explode(me.pos + Vector3(7, 0.5, -2), 5.0, 1, 0, me); await w(0.08); await shot("bombe"); await w(6.6); await shot("aufspringen")
	if k == "wagen":
		for p in ["cannon", "ram", "plate", "plate", "plate", "plate", "motor", "motor", "turbo", "waffle", "freezer", "cannon"]: S._mount(v, p)
		var ts: Array = []; for t in 4: ts.append(S.truck_of(t))
		var i := 0
		for q in ts: q.pos = O.call(-8 + i * 7.5, 0); q.yaw = Y.call(PI / 2 + 0.5); q.seats = [-1, -1, -1, -1, -1]; i += 1
		for c in S.chrs: c.veh = -1; c.pos = Vector3(100, 0, 100 + c.id)
		me.pos = O.call(3, -7.2); m.yaw = Y.call(PI); m.pitch = -0.12; await w(0.7); await shot("alle"); me.pos = O.call(-11, 4); m.yaw = Y.call(0.6); await w(0.4); await shot("teile"); S.enter(me, v, 2); await w(0.3); m.yaw = -1.4; m.pitch = -0.1; inp({"fire": true}); await w(0.5); await shot("kanone"); inp({}); S.leave(me); await w(0.4); await shot("dach"); me.jump = true; inp({"f": 1.0}); await w(0.35); await shot("sprung"); inp({})
	if k.begins_with("innen"):
		for p in ["cannon", "plate", "motor"]: S._mount(v, p)
		v.arms = [{"k": "smg", "n": 60}, {"k": "rifle", "n": 9}, {"k": "shotgun", "n": 8}]; v.pos = O.call(0, 0); v.yaw = Q.yaw; v.vel = Vector2.ZERO; v.seats = [-1, -1, -1, -1, -1]
		for c in S.chrs: c.veh = -1; c.roof = -1; c.pos = Vector3(100, 0, 100 + c.id); if c != me: c.peer = 99
		await w(0.3)
	if k == "innen":
		me.pos = v.to_world(Vector3(2.4, 0, 5.4)); me.pos.y = 0; m.yaw = v.yaw + 0.5; await w(0.5); await shot("hinten"); me.pos = v.to_world(Vector3(0.1, 0, 4.9)); me.pos.y = 0; m.yaw = v.yaw; m.set_meta("bot_in", {"f": 1.0}); await w(0.5); m.set_meta("bot_in", {}); print("OPT ", S.options(me).map(func(o): return o.label)); m.press(KEY_E); await w(0.35); print("IN ", me.inside(), me.lp, " ", S.options(me).map(func(o): return o.label)); await shot("drin")
		inp({"f": 1.0}); await w(0.8); inp({}); print("LP ", me.lp, S.options(me).map(func(o): return o.label)); await shot("vorne"); m.yaw = v.yaw + PI / 2; m.pitch = -0.35; await w(0.2); await shot("schrank"); print("OPT ", S.options(me).map(func(o): return o.label)); m.yaw = v.yaw + PI; m.pitch = -0.1; await w(0.2); await shot("zurueck"); m.yaw = v.yaw - PI / 2 - 0.9; m.pitch = -0.3; await w(0.2); await shot("kuehlschrank")
	if k == "innen2":
		S.enter(me, v, 0); await w(0.5); await shot("steuer"); inp({"f": 1.0, "r": 0.6}); await w(1.6); await shot("fahrt"); m.set_meta("bot_back", 1); inp({"f": 1.0}); await w(0.4); await shot("blickhinten"); m.remove_meta("bot_back"); inp({}); await w(0.3); m.outview = true; await w(0.3); await shot("aussen"); m.outview = false; await w(0.2); m.yaw = v.yaw + 1.3; m.look_t = -5; await w(0.1); await shot("seite")
	if k == "innen3":
		S.enter(me, v, 0); await w(0.3); S.music(me); S.swap_seat(me, 1); await w(9.5); await shot("fenster"); var kk = S.front_cust(v); print("KUNDE ", kk); if kk.size(): S.serve(me, kk.want[0], kk.want[1], kk.want[2]); await w(0.2); await shot("geben"); inp({"f": -1.0}); await w(0.5); inp({}); print("WEG ", me.veh, me.inside()); await shot("weg")
	if k == "innen4":
		var f: Array = S.chrs.filter(func(c): return c.team == 1); v.team = 1; v.sig = "ink"; for q in f: q.peer = 99
		v.seats[0] = f[0].id; f[0].veh = v.id; f[0].seat = 0; v.seats[1] = f[1].id; f[1].veh = v.id; f[1].seat = 1; me.pos = v.to_world(Vector3(0.1, 0, 4.4)); m.yaw = v.yaw; await w(0.4); print("OPT ", S.options(me).map(func(o): return o.label)); m.press(KEY_E); await w(0.8); await shot("aufreissen"); await w(1.0); await shot("ueberfall"); print("IN ", me.inside(), S.options(me).map(func(o): return o.label)); inp({"fire": true}); m.yaw = v.yaw - 0.2; await w(0.25); await shot("schuss"); inp({}); m.press(KEY_V); await w(0.12); await shot("loeffel"); S.go_in(f[2], v, Vector3(0, 0, 0)); await w(0.2); m.yaw = v.yaw; await w(0.2); print("TRACE ", S.trace(m.cam.global_position, -m.cam.global_basis.z, 20, me)); await shot("gegner"); S.die(f[2], me, "smg"); await w(0.6); await shot("leiche"); S.command(me, ["act", "robsig", v.id]); print("ACT ", me.act)
	if k == "wagen2":
		v.pos = O.call(0, 0); v.yaw = Q.yaw; v.vel = Vector2.ZERO; v.seats = [-1, -1, -1, -1, -1]; for c in S.chrs: c.veh = -1; c.pos = Vector3(100, 0, 100 + c.id)
		me.pos = O.call(-9, 1.5); me.roof = -1; m.yaw = Y.call(-1.75); v.team = 1; v.hp = 10; await w(0.3); S.hurt_veh(v, 50, me); await w(0.06); await shot("boom1"); await w(0.15); await shot("boom2"); await w(2.0); await shot("wrack")
	if k == "laden":
		S.money[0] = 700; var mk = S.city.shops.filter(func(q): return q.kind == "markt")[0]; me.pos = mk.pos; m.yaw = mk.yaw + PI; await w(0.4); await shot("markt"); m.yaw = mk.yaw; m.press(KEY_E); await w(0.3); await shot("marktmenue"); m.hud.close_panel(); var de = S.city.shops.filter(func(q): return q.kind == "dealer")[0]; me.pos = de.pos + D.fwd(de.yaw) * 0.5; m.yaw = de.yaw + PI; await w(0.4); await shot("haendler"); m.press(KEY_E); await w(0.3); await shot("haendlermenue"); m.hud.close_panel()
	if k == "laden2":
		S.money[0] = 700
		var wk: Dictionary = {}; var wi := 0
		for i in S.city.shops.size(): if S.city.shops[i].kind == "werkstatt": wk = S.city.shops[i]; wi = i; break
		v.pos = wk.pos; v.yaw = wk.yaw; v.vel = Vector2.ZERO; v.seats = [-1, -1, -1, -1, -1]
		for c in S.chrs: if c.team == 0: c.veh = -1; c.pos = City.loc(wk.pos, wk.yaw, 6, -4.0 - c.id)
		await w(0.2); S.enter(me, v, 0); m.yaw = wk.yaw + 0.5; m.look_t = -5; await w(0.4); await shot("werkstatt"); m.press(KEY_F); await w(0.3); await shot("werkstattmenue"); m.hud.close_panel(); S.leave(me); var l: Dictionary = S.city.lager[0]; S._gate(0, true); me.pos = l.door + D.fwd(l.yaw); m.yaw = l.yaw + PI; await w(0.6); await shot("tor"); me.pos = l.in; await w(0.4); await shot("lager")
	if k == "rest":
		me.pos = City.at(PI / 2, 184); m.yaw = -0.4; m.pitch = -0.05; await w(0.4); await shot("strand"); me.pos = S.city.pond.pos + Vector3(14, 0, 6); m.yaw = 1.1; await w(0.4); await shot("park"); me.pos = Vector3(10, 0, 12); m.yaw = 2.6; await w(0.4); await shot("marktplatz"); me.pos = S.city.spots.filter(func(z): return z.d == 8)[9].p; m.yaw = S.city.spots.filter(func(z): return z.d == 8)[9].yaw; await w(0.4); await shot("industrie"); me.pos = S.city.spots.filter(func(z): return z.d == 6)[9].p; m.yaw = S.city.spots.filter(func(z): return z.d == 6)[9].yaw; await w(0.4); await shot("villen")
	if k == "rest2":
		me.pos = O.call(0, -2); m.yaw = Q.yaw; S._police(0); S.chrs[-1].pos = me.pos; var pv: Veh = S.vehs[-1]; pv.pos = O.call(12, -4); await w(0.5); await shot("polizei"); me.hp = 20; S.hurt(me, 15, S.chrs[4], "x"); await w(0.15); await shot("treffer"); S.die(me, S.chrs[4], "x"); await w(1.2); await shot("zuschauen"); S.winner = 0; await w(1.0); await shot("sieg"); await w(3.5); await shot("ende")
	print("FERTIG ", Time.get_ticks_msec()); get_tree().quit()
