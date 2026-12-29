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
	s.enter(m.me, v, 1) if m.me.veh < 0 else s.swap_seat(m.me, 1); v.sell = {"left": 3, "next": 1e9, "stop": v.pos, "odd": true}; v.spr = 5; v.tubs = [{"f": "erdbeere", "n": 9}, {"f": "zitrone", "n": 10}, {"f": "schoko", "n": 40}, {"f": "vanille", "n": 7}]
	await frames(3); var fr := func(l: Vector3) -> Vector3: return m.view.vv[v.id].frame() * l
	match m.autotest.get("teil", "1"):
		"1":
			var k := cust(0, ["zitrone", 0, true]); await frames(4); await pic("leer")
			look(fr.call(Theke.CONES + Vector3(0, 0.22, 0))); await frames(2); await pic("waffeln")
			var e := InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_LEFT; e.pressed = true; e.position = Vector2(400, 300); Input.parse_input_event(e); await frames(3); print("ok     " if th.base == 0 else "FEHLER ", "Waffel mit echter Maustaste genommen, Maus gefangen: ", Input.mouse_mode == Input.MOUSE_MODE_CAPTURED); e = e.duplicate(); e.pressed = false; Input.parse_input_event(e); th.base = 0
			look(fr.call(Theke.tub_at(1))); m.set_meta("bot_press", true); th.armed = true
			for q in [0.3, 0.55, 0.8]: th.k = q; th.kf = "zitrone"; await frames(1); th.k = q; await pic("kugel%d" % int(q * 100))
			m.remove_meta("bot_press"); th.base = 0; th.f = "zitrone"; th.k = 0; look(fr.call(Theke.SHAKER + Vector3(0, 0.2, 0))); await frames(2); th.armed = true; m.set_meta("bot_press", true); th.sk = 0.3; await frames(1); th.sk = 0.3; await pic("streusel"); m.remove_meta("bot_press"); th.spr = true
			look(k.p + Vector3(0, 1.35, 0)); await frames(2); await pic("fertig")
			s.serve(m.me, "zitrone", 0, true, k.id); for i in 4: await frames(1); await pic("geben%d" % i)
		"2":
			# von außen: alle Launen nebeneinander
			var ks: Array = []; for i in 4: ks.append(cust(i, ["zitrone", i % 2, true], ["", "promi", "fress", "eilig"][i], 20.0))
			for i in 4: ks[i].p = v.to_world(Vector3(3.2, 0, -2.6 + i * 1.7)); ks[i].st = 1; ks[i].y = v.yaw + PI / 2
			m.set_process(false); await frames(1); var foto := func(t: String, k: int) -> void:
				for i in k: m.view.update(0.05, 1.0)
				m.cam.global_transform = Transform3D(Basis.IDENTITY, v.to_world(Vector3(-0.8, 1.7, 0))).looking_at(v.to_world(Vector3(3.2, 0.95, 0))); m.cam.fov = 58; m.hud.visible = false; m.view.vv[v.id].visible = false; m.vm.visible = false; await pic(t)
			set_physics_process(false); m.set_physics_process(false); await foto.call("warten", 12); for i in 4: ks[i].y -= PI / 2
			await foto.call("warten2", 14)
			for i in 4: m.view.event(["serve", m.me.id, ks[i].id, ["zitrone", "schoko", "erdbeere", "chili"][i], i % 2, true, 20, i != 3, 5, i == 2]); if i != 2: ks[i].st = 2 if i != 3 else 4; ks[i].t = 0.0
			await foto.call("nehmen", 3); await foto.call("nehmen2", 5); await foto.call("schlecken", 7); await foto.call("schlecken2", 12)
		"3":
			m.me.peer = 1; var c: Chr = s.chrs.filter(func(x): return x.team == m.me.team and x != m.me)[0] if s.chrs.filter(func(x): return x.team == m.me.team and x != m.me).size() else null
			if c: if c.veh >= 0: s.leave(c)
			if c: c.bot = null; c.peer = 2; s.enter(c, v, 3)
			var a := cust(0, ["schoko", 1, false], "promi"); var b := cust(1, ["chili", 0, true], "", 16.0); await frames(5); await pic("zwei"); th.base = 1; th.f = "schoko"; look(a.p + Vector3(0, 1.35, 0)); await frames(3); await pic("zwei_fertig")
		"4":
			# ohne Bilder: Geld und Beliebtheit für jeden Fall
			set_process(false); m.set_physics_process(false); var d := City.dist_at(v.pos); var T: int = m.me.team; s.pop[d][T] = 60.0
			for q in [["richtig schnell", "", 1.0, "schoko", 1, true, 20, 20.0], ["richtig langsam", "", 20.0, "schoko", 1, true, 12, 20.0], ["falsche Sorte", "", 1.0, "zitrone", 1, true, 2, -8.0], ["falscher Becher", "", 1.0, "schoko", 0, true, 2, -8.0], ["Promi", "promi", 1.0, "schoko", 1, true, 60, 20.0], ["Eilig", "eilig", 1.0, "schoko", 1, true, 44, 20.0], ["Kontrolleur zufrieden", "kontrolle", 1.0, "schoko", 1, true, 20, 30.0], ["Kontrolleur falsch", "kontrolle", 1.0, "vanille", 1, true, 2, -10.0], ["Spion bedient", "spion", 1.0, "schoko", 1, true, 20, 20.0], ["Dieb", "dieb", 1.0, "schoko", 1, true, 0, 0.0], ["Vielfraß erstes Eis", "fress", 1.0, "schoko", 1, true, 20, 0.0]]:
				s.cust = []; m.me.cool = 0; s.pop[d][T] = 60.0; var k := cust(0, ["schoko", 1, false], q[1], q[2]); var g: int = s.money[T]; s.serve(m.me, q[3], q[4], false, k.id); var dp: float = s.pop[d][T] - 60.0
				print("ok     " if s.money[T] - g == q[6] and absf(dp - q[7]) < 0.01 else "FEHLER ", "%s: %d $ (soll %d), Beliebtheit %.0f (soll %.0f), Zustand %d" % [q[0], s.money[T] - g, q[6], dp, q[7], k.st])
			s.cust = []; m.me.cool = 0; s.pop[d][T] = 60.0; var k := cust(0, ["schoko", 1, false]); var g: int = s.money[T]; s.send_away(m.me, k.id); print("ok     " if s.money[T] == g and is_equal_approx(s.pop[d][T], 57.0) and k.st == 4 else "FEHLER ", "Wegschicken")
			# Spion: verrät den Wagen erst, wenn er weg ist, und nur einem Team
			s.cust = []; s.tips = {}; m.me.cool = 0; k = cust(0, ["schoko", 1, false], "spion"); s.serve(m.me, "schoko", 1, false, k.id); for i in 20: s._customers(0.1)
			var vor: bool = s.tips.is_empty(); for i in 15: s._customers(0.1)
			print("ok     " if vor and s.tips.size() == 1 and s.tips.values()[0].v == v.id and not s.tips.has(T) else "FEHLER ", "Spion verrät: ", s.tips)
			# Kontrolleur wartet zu lange
			s.cust = []; s.pop[d][T] = 60.0; k = cust(0, ["schoko", 1, false], "kontrolle", 27.0); s._customers(0.1); print("ok     " if k.st == 4 and s.pop[d][T] == 50.0 else "FEHLER ", "Kontrolleur zu lange, Beliebtheit ", s.pop[d][T])
			# Dieb: entwischt, oder wird zu Fuß mit Vorsprung eingeholt (Sprint 9 m/s, erst nach 3 Sekunden)
			for jagd in [false, true]:
				s.cust = []; m.me.cool = 0; if m.me.veh < 0: s.enter(m.me, v, 1)
				k = cust(0, ["schoko", 1, false], "dieb"); var g2: int = s.money[T]; s.serve(m.me, "schoko", 1, false, k.id); var p0: Vector3 = k.p; var tt := 0.0; var weit := 0.0
				if jagd: s.leave(m.me); m.me.pos = p0
				while s.cust.has(k) and k.st == 5 and tt < 30.0:
					s._customers(0.05); tt += 0.05; weit = maxf(weit, k.p.distance_to(p0))
					if jagd and tt > 3.0: m.me.pos = m.me.pos.move_toward(k.p, 9.0 * 0.05)
				print("ok     " if (s.money[T] - g2 == (30 if jagd else 0)) and weit > 20 else "FEHLER ", "Dieb ", "gejagt" if jagd else "läuft", ": nach %.1f s, %.0f m weit, Geld %+d" % [tt, weit, s.money[T] - g2])
			# Warten am Platz: Der Unentschlossene ändert die Bestellung, ein normaler Kunde geht nach 26 Sekunden
			s.cust = []; k = cust(0, ["schoko", 1, false], "wankel", 2.9); s._customers(0.2); print("ok     " if k.want[0] != "schoko" else "FEHLER ", "Unentschlossener will jetzt ", k.want[0])
			s.cust = []; k = cust(0, ["schoko", 1, false], "", 25.0); s._customers(0.1); var da: bool = k.st == 1; k.t = 26.1; s._customers(0.1); print("ok     " if da and k.st == 4 else "FEHLER ", "Kunde geht, wenn es zu lange dauert")
			# Eiliger wartet nur kurz
			s.cust = []; v.spr = 5; var we := Sim.patience({"odd": "eilig"}); print("ok     " if we == 6.0 else "FEHLER ", "Eiliger wartet %.0f s" % we)
			var zahl := {}; v.seats[1] = m.me.id; for i in 400: v.sell = {"left": 3, "next": 1e9, "stop": v.pos}; s.cust = []; s._spawn_cust(v); var od: String = s.cust[0].odd; zahl[od] = zahl.get(od, 0) + 1
			print("Verteilung: ", zahl)
	get_tree().quit()
