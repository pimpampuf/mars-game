extends Node
# Bilder vom Verkaufsfenster ohne Wartezeit: --test=theke --out=<Ordner> [--teil=1|2|3]
var m; var n := 0
func _ready() -> void: m = get_parent(); run()
func w(x: float) -> void: await get_tree().create_timer(x).timeout
func frames(k: int) -> void: for i in k: await get_tree().process_frame
func pic(t: String) -> void: await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_jpg("%s/t%s_%d_%s.jpg" % [m.autotest.out, m.autotest.get("teil", "1"), n, t], 0.88); n += 1
func cust(i: int, want: Array, odd := "", t := 1.0) -> Dictionary:
	var s: Sim = m.s; var v: Veh = s.truck_of(m.me.team); s._spawn_cust(v); var k: Dictionary = s.cust[-1]; k.p = s._queue(v, i); k.y = v.yaw + PI / 2; k.st = 1; k.q = i; k.t = t; k.want = want; k.odd = odd; k.wants = [want, ["zitrone", 0, false]] if odd == "fress" else []; return k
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
			v.cups = 99; v.waffles = 99; set_process(false); m.set_physics_process(false); var d := City.dist_at(v.pos); var T: int = m.me.team; s.pop[d][T] = 60.0
			for q in [["richtig schnell", "", 1.0, "schoko", 1, true, 20, D.POP_OK], ["richtig langsam", "", 20.0, "schoko", 1, true, 12, D.POP_OK], ["falsche Sorte", "", 1.0, "zitrone", 1, true, 2, maxf(-10.0, D.POP_BAD)], ["falscher Becher", "", 1.0, "schoko", 0, true, 2, maxf(-10.0, D.POP_BAD)], ["Promi ohne Streusel", "promi", 1.0, "schoko", 1, true, 20, D.POP_OK], ["Eilig", "eilig", 1.0, "schoko", 1, true, 44, D.POP_OK], ["Kontrolleur zufrieden", "kontrolle", 1.0, "schoko", 1, true, 20, 14.0], ["Kontrolleur falsch", "kontrolle", 1.0, "vanille", 1, true, 2, -10.0], ["Spion bedient", "spion", 1.0, "schoko", 1, true, 20, D.POP_OK], ["Vielfraß erstes Eis", "fress", 1.0, "schoko", 1, true, 20, 0.0]]:
				s.cust = []; m.me.cool = 0; s.pop[d][T] = 60.0; var k := cust(0, ["schoko", 1, false], q[1], q[2]); var g: int = s.money[T]; s.serve(m.me, q[3], q[4], false, k.id); var dp: float = s.pop[d][T] - 60.0
				print("ok     " if s.money[T] - g == q[6] and absf(dp - q[7]) < 0.01 else "FEHLER ", "%s: %d $ (soll %d), Beliebtheit %.0f (soll %.0f), Zustand %d" % [q[0], s.money[T] - g, q[6], dp, q[7], k.st])
			s.cust = []; m.me.cool = 0; s.pop[d][T] = 60.0; var k := cust(0, ["schoko", 1, false]); var g: int = s.money[T]; s.send_away(m.me, k.id); print("ok     " if s.money[T] == g and is_equal_approx(s.pop[d][T], 60.0 + D.POP_AWAY) and k.st == 4 else "FEHLER ", "Wegschicken")
			# Spion: verrät den Wagen erst, wenn er weg ist, und nur einem Team
			s.cust = []; s.tips = {}; m.me.cool = 0; k = cust(0, ["schoko", 1, false], "spion"); s.serve(m.me, "schoko", 1, false, k.id); for i in 20: s._customers(0.1)
			var vor: bool = s.tips.is_empty(); for i in 15: s._customers(0.1)
			print("ok     " if vor and s.tips.size() == 1 and s.tips.values()[0].v == v.id and not s.tips.has(T) else "FEHLER ", "Spion verrät: ", s.tips)
			# Spione gehen reihum, Art getrennt, ausgeschiedene Teams zählen nicht
			s.cust = []; s.tips = {}
			for kind in ["spion", "team"]:
				s.spied[kind] = {}; var folge := []; var fehler := false
				for i in 200:
					var mk := i % D.N; var l: Array = s.spy_fams(kind, mk)
					if l.is_empty(): fehler = fehler or s.spied[kind].size() != D.N - 1 or s.spied[kind].has(mk); continue
					var f: int = l[s.rng.randi() % l.size()]; fehler = fehler or f == mk or (s.spied[kind].has(f) and s.spied[kind].size() < D.N); s.spy_done(kind, f); folge.append(f)
				var runden := true
				for i in range(0, folge.size() - D.N, D.N): var r := folge.slice(i, i + D.N); r.sort(); runden = runden and r == range(D.N)
				print("ok     " if runden and not fehler and folge.size() > 100 else "FEHLER ", "Reihum ", kind, ": ", folge.slice(0, 12))
			s.spied = {"spion": {}, "team": {}}; s.out[(T + 1) % D.N] = true; for i in range(2, D.N): s.spy_done("spion", (T + i) % D.N)
			print("ok     " if s.spy_fams("spion", T).is_empty() and s._pick_odd(v) != "spion" else "FEHLER ", "Nur noch das eigene Team übrig: kein Spion"); s.out[(T + 1) % D.N] = false; s.spied = {"spion": {}, "team": {}}
			var za := {"spion": 0, "team": 0}; for i in 20000: var o: String = s._pick_odd(v); if o.begins_with("team"): za.team += 1
			for i in 20000: if s._pick_odd(v) == "spion": za.spion += 1
			print("Anteil an den besonderen Kunden in %: Spion ", za.spion / 200.0, ", Team-Spion ", za.team / 200.0)
			# Je Halt ein oder zwei verrückte Kunden, nie zweimal derselbe
			var alt: Dictionary = v.sell; var je := {}; var gut := true
			for i in 300:
				v.sell = {}; v.vel = Vector2.ZERO; s.stops = []; s.cust = []; s.music(m.me); if v.sell.is_empty(): gut = false; break
				for j in D.CUSTOMERS: s._spawn_cust(v)
				var od := s.cust.map(func(q): return "team" if q.odd.begins_with("team") else q.odd).filter(func(q): return q != ""); je[od.size()] = je.get(od.size(), 0) + 1; gut = gut and od.size() in [1, 2] and (od.size() < 2 or od[0] != od[1]) and s.cust.size() == 5
			print("ok     " if gut else "FEHLER ", "Verrückte je Halt: ", je); v.sell = alt; s.cust = []; s.stops = []; s.gaeste.war = {}
			# Kontrolleur wartet zu lange
			s.cust = []; s.pop[d][T] = 60.0; k = cust(0, ["schoko", 1, false], "kontrolle", 15.5); s._customers(0.1); print("ok     " if k.st == 4 and s.pop[d][T] == 50.0 else "FEHLER ", "Kontrolleur zu lange, Beliebtheit ", s.pop[d][T])
			# Dieb: entwischt, oder wird zu Fuß mit Vorsprung eingeholt (Sprint 9 m/s, erst nach 3 Sekunden)
			for jagd in [0, 1, 2]:
				s.cust = []; m.me.cool = 0; if m.me.veh < 0: s.enter(m.me, v, 1)
				v.tubs = [{"f": "schoko", "n": 4}, {"f": "vanille", "n": 3}]; v.sig = "chili"; k = cust(0, ["schoko", 1, false], "dieb"); var g2: int = s.money[T]; var b2: float = s.pop[d][T]; var p0: Vector3 = k.p; var tt := 0.0; var weit := 0.0
				for i in 26: s._customers(0.1)
				var weg: bool = k.st == 5 and v.tubs.size() == 1; if jagd: s.leave(m.me); m.me.pos = p0
				if jagd == 2: s.hurt_cust(k.id, 99.0, m.me)
				while s.cust.has(k) and k.st == 5 and tt < 30.0:
					s._customers(0.05); tt += 0.05; weit = maxf(weit, k.p.distance_to(p0))
					if jagd and tt > 3.0: m.me.pos = m.me.pos.move_toward(k.p, 9.0 * 0.05)
				ok(weg and v.tubs.size() == (2 if jagd else 1) and s.money[T] == g2 and s.pop[d][T] == b2 and (not jagd or v.tubs.all(func(q): return q.n == (4 if q.f == "schoko" else 3))), "Dieb %s: nach %.1f s, %.0f m weit, Kübel %s" % [["entwischt", "eingeholt", "erschossen"][jagd], tt, weit, v.tubs])
			s.leave(m.me); s.enter(m.me, v, 1); m.me.cool = 0; v.tubs = [{"f": "schoko", "n": 40}]; s.cust = []; s.pop[d][T] = 90.0; k = cust(0, ["schoko", 1, true], "kontrolle"); s.serve(m.me, "schoko", 1, false, k.id); ok(s.pop[d][T] == 55.0 and k.st == 2, "Kontrolleur ohne Streusel: 90 auf %.0f" % s.pop[d][T])
			v.tubs = [{"f": "schoko", "n": 40}, {"f": "zitrone", "n": 40}, {"f": "vanille", "n": 40}]
			# Warten am Platz: Der Unentschlossene ändert die Bestellung, ein normaler Kunde geht nach 26 Sekunden
			s.cust = []; k = cust(0, ["schoko", 1, false], "wankel", 2.9); s._customers(0.2); print("ok     " if k.want[0] != "schoko" else "FEHLER ", "Unentschlossener will jetzt ", k.want[0]); s.leave(m.me); s.enter(m.me, v, 1); m.me.cool = 0; g = s.money[T]; s.serve(m.me, "schoko", 1, false, k.id); ok(s.money[T] - g > 5, "Altes Eis zählt noch 0,5 s: %+d $" % (s.money[T] - g))
			s.cust = []; k = cust(0, ["schoko", 1, false], "", 25.0); s._customers(0.1); var da: bool = k.st == 1; k.t = 26.1; s._customers(0.1); print("ok     " if da and k.st == 4 else "FEHLER ", "Kunde geht, wenn es zu lange dauert")
			# Eiliger wartet nur kurz
			s.cust = []; v.spr = 5; var we := Sim.patience({"odd": "eilig"}); print("ok     " if we == 4.0 else "FEHLER ", "Eiliger wartet %.0f s" % we); s.cust = []; if m.me.veh < 0: s.enter(m.me, v, 1)
			m.me.cool = 0; s.pop[d][T] = 60.0; k = cust(0, ["schoko", 1, true], "promi"); var g3: int = s.money[T]; s.serve(m.me, "schoko", 1, true, k.id); ok(s.money[T] - g3 == 84 and is_equal_approx(s.pop[d][T], 60.0 + D.POP_SPR), "Promi mit Streuseln: %d $, Beliebtheit %.0f" % [s.money[T] - g3, s.pop[d][T]])
			s.cust = []; m.me.cool = 0; s.pop[d][T] = 60.0; k = cust(0, ["schoko", 1, true], "promi"); s.serve(m.me, "zitrone", 1, true, k.id); ok(is_equal_approx(s.pop[d][T], 50.0) or s.pop[d][T] == 44.0, "Promi falsches Eis, Beliebtheit %.0f" % s.pop[d][T])
			var zahl := {}; v.seats[1] = m.me.id; for i in 400: v.sell = {"left": 3, "next": 1e9, "stop": v.pos, "slots": [0]}; s.cust = []; s._spawn_cust(v); var od: String = s.cust[0].odd; zahl[od] = zahl.get(od, 0) + 1
			print("Verteilung: ", zahl)
		"5": await neue(v, City.dist_at(v.pos), m.me.team)
		"6":
			var ks: Array = []; var od := ["oma", "influ", "suff", "team%d" % ((m.me.team + 1) % 4)]
			for i in 4: ks.append(cust(i, ["zitrone", i % 2, true], od[i], 2.0)); ks[i].p = v.to_world(Vector3(3.2, 0, -2.6 + i * 1.7)); ks[i].y = v.yaw
			set_physics_process(false); m.set_physics_process(false); m.set_process(false); await frames(1)
			for t in ["vorn", "zaehlt"]:
				for i in 14: m.view.update(0.05, 1.0)
				m.cam.global_transform = Transform3D(Basis.IDENTITY, v.to_world(Vector3(-0.8, 1.7, 0))).looking_at(v.to_world(Vector3(3.2, 0.95, 0))); m.cam.fov = 58; m.hud.visible = false; m.view.vv[v.id].visible = false; m.vm.visible = false; await pic(t); ks[0].odd = "oma2"
			m.set_process(true); m.hud.visible = true; m.view.vv[v.id].visible = true; ks[0].st = 4; ks[1].st = 4; ks[3].st = 4; ks[2].p = v.to_world(Vector3(2.6, 0, -0.4)); await frames(4); look(ks[2].p + Vector3(0, 1.6, 0)); await frames(3); await pic("blase"); ks[2].odd = "fress"; ks[2].wants = [["zitrone", 0, true], ["schoko", 1, false], ["erdbeere", 0, false]]; await frames(3); await pic("blase2"); ks[2].odd = "suff2"; await frames(8); await pic("schlaeft"); ks[2].odd = "dieb2"; await frames(8); await pic("greift"); ks[2].st = 5; m.view.event(["thief", m.me.team, ks[2].id, "schoko"]); await frames(6); await pic("kuebel")
	get_tree().quit()

func ok(b: bool, t: String) -> void: print("ok     " if b else "FEHLER ", t)
var evs: Array = []
func neue(v: Veh, d: int, T: int) -> void:
	# ohne Bilder: Oma, Influencer, Betrunkener, Falschgeld, Killer, Team-Spion, harmlose Opfer
	v.cups = 99; v.waffles = 99; set_process(false); m.set_physics_process(false); var s: Sim = m.s; s.time = 300.0; var F := (T + 1) % D.N; s.out.fill(false)
	for c in s.chrs: if c != m.me: c.bot = null
	var neu := func(odd: String) -> Dictionary:
		s.cust = []; s.tips = {}; m.me.cool = 0; s.pop[d][T] = 60.0; s.money[T] = 500; m.me.aim = false; m.me.fire = false
		m.me.alive = true; m.me.hp = 100; v.cups = 99; v.tubs = [{"f": "schoko", "n": 40}, {"f": "zitrone", "n": 40}]
		if v.seats[1] >= 0 and v.seats[1] != m.me.id: s.leave(s.chrs[v.seats[1]])
		if m.me.veh < 0: s.enter(m.me, v, 1)
		v.sell = {"left": 3, "next": 1e9, "stop": v.pos, "odd": true}; var kn := cust(0, ["schoko", 1, false], odd); kn.war = true; return kn
	var k: Dictionary = neu.call("oma"); s.serve(m.me, "schoko", 1, false, k.id); var g0: int = s.money[T]; v.seen = 5; for i in 60: s._customers(0.1)
	var blockt: bool = k.st == 1 and s.money[T] == 500 and g0 == 500; for i in 15: s._customers(0.1)
	ok(blockt and k.st == 2 and s.money[T] > 500 and s.tips.has(T), "Oma zahlt nach dem Zählen %d $, Hinweis %s" % [s.money[T] - 500, s.tips])
	k = neu.call("oma"); s.serve(m.me, "schoko", 1, false, k.id); s._customers(0.1); m.me.cool = 0; s.send_away(m.me, k.id); ok(k.st == 2 and s.money[T] == 500 and s.tips.is_empty(), "Passt schon, Oma")
	k = neu.call("fress"); k.wants = [["schoko", 1, false], ["vanille", 0, false], ["zitrone", 1, false]]; k.t = 5.0
	for q0 in [["vanille", 0], ["schoko", 1], ["zitrone", 1]]: v.waffles = 9; v.tubs = [{"f": q0[0], "n": 9}]; m.me.cool = 0; s.serve(m.me, q0[0], q0[1], false, k.id); print("  Vielfraß ", k.wants.size(), " Zustand ", k.st, " Uhr ", k.t, " Geld ", s.money[T], " Beliebtheit ", s.pop[d][T])
	ok(k.st == 2 and is_equal_approx(s.pop[d][T], 60.0 + D.POP_OK), "Vielfraß bekommt drei in beliebiger Reihenfolge")
	for r in [true, false]: k = neu.call("influ"); s.serve(m.me, "schoko" if r else "zitrone", 1, false, k.id); ok(is_equal_approx(s.pop[d][T], 60.0 + 2.0 * D.POP_OK) if r else (s.pop[d][T] < 60), "Influencer %s: Beliebtheit %.0f" % ["richtig" if r else "falsch", s.pop[d][T]])
	k = neu.call("influ"); s.pop[d][T] = 90.0; m.me.cool = 0; s.send_away(m.me, k.id); ok(is_equal_approx(s.pop[d][T], 90.0 + 3.0 * D.POP_AWAY) and s.money[T] == 500, "Influencer weggeschickt: Beliebtheit 80 auf %.0f" % s.pop[d][T])
	k = neu.call("suff"); s.serve(m.me, "schoko", 1, false, k.id); ok(s.money[T] >= 512, "Betrunkener zahlt %d $, Blase: %s" % [s.money[T] - 500, Hud._lall("Stracciatella", 5)])
	seed(5); var sl := 0; var bo := 0
	for i in 20:
		k = neu.call("suff"); k.t = 2.95; s._customers(0.1)
		if k.odd == "suff2":
			sl += 1; var gs: int = s.money[T]; m.me.cool = 0; s.serve(m.me, "schoko", 1, false, k.id); if k.odd != "suff" or s.money[T] != gs or k.st != 1: print("FEHLER Wecken")
		m.me.cool = 0; s.events.clear(); s.serve(m.me, "schoko", 1, false, k.id)
		for q in 170: s._customers(0.1)
		if s.events.any(func(e): return e[0] == "bonk"): bo += 1
		if s.cust.size(): print("FEHLER Betrunkener noch da ", k.st, " ", k.t)
	ok(sl > 2 and sl < 15, "Betrunkener schläft %d von 20 Mal ein, gegen die Laterne %d Mal" % [sl, bo])
	for t0 in [0, 1]:
		k = neu.call("falsch"); s.serve(m.me, "schoko", 1, false, k.id); var g1: int = s.money[T]; var p1: float = s.pop[d][T]
		for i in (60 if t0 else 30): s._customers(0.1)
		s.hurt_cust(k.id, 50, m.me)
		ok(g1 > 500 and s.money[T] == (500 if t0 else g1) and (s.pop[d][T] == p1) == (t0 == 1), "Falschgeld %s: Geld %d, dann %d, Beliebtheit %.0f auf %.0f" % ["aufgeflogen und erschossen" if t0 else "zu früh erschossen", g1, s.money[T], p1, s.pop[d][T]])
	k = neu.call("falsch"); s.serve(m.me, "schoko", 1, false, k.id); var fw := 0.0
	for i in 330: s._customers(0.1); fw = maxf(fw, k.p.distance_to(v.pos))
	var noch: bool = s.cust.has(k); for i in 30: s._customers(0.1)
	ok(noch and not s.cust.has(k), "Falschgeld-Typ bummelt 30 s herum, höchstens %.0f m weg" % fw)
	k = neu.call(""); s.hurt_cust(k.id, 50, m.me); ok(k.st == 6 and s.pop[d][T] < 60, "Harmloser getötet, Beliebtheit %.0f" % s.pop[d][T]); for i in 75: s._customers(0.1)
	ok(s.cust.is_empty(), "Leiche des Kunden verschwindet")
	var q: Chr = null; var mate: Chr = null
	for c in s.chrs: if c.team == T and c != m.me: mate = c
	if mate == null: mate = s.add_chr(T, 1)
	mate.alive = true; mate.pos = Vector3(0, 0, 0); mate.peer = 7
	var still := s.chrs.filter(func(c): return c.peer == 0)
	for c in still: c.peer = 7; c.fire = false; c.mv = Vector3.ZERO   # die anderen halten still, sonst mischen sie mit
	for wo in ["am Fenster", "auf der Straße"]:
		var zt: Array = []
		for lauf in 12:
			v.hp = v.maxhp; mate.alive = true; mate.hp = 100; k = neu.call("killer"); s.serve(m.me, "schoko", 1, false, k.id)
			if wo != "am Fenster": s.leave(m.me); m.me.pos = k.p + v.to_world(Vector3(0, 0, 7)) - v.pos
			var t0 := 0.0
			while t0 < 1.0 and s.cust.has(k): s._customers(0.05); t0 += 0.05
			for c in s.chrs: if c.gk == "killer": q = c
			if q == null: ok(false, "Killer kommt nicht"); break
			while m.me.alive and q.gk == "killer" and q.alive and t0 < 24.0:
				s.tick(1 / 60.0); t0 += 1 / 60.0
			zt.append(snappedf(t0, 0.1) if not m.me.alive else 99.0); m.me.alive = true; m.me.hp = 100
			for c in s.chrs: if c.gk == "killer": s.gaeste.weg(c)
		zt.sort(); print("ok     Killer ", wo, ", tot nach (99 = überlebt): ", zt)
	k = neu.call("killer"); s.serve(m.me, "schoko", 1, false, k.id); for i in 14: s._customers(0.05)
	for c in s.chrs: if c.gk == "killer": q = c
	var gr := s.ground.size(); var g2: int = s.money[T]; s.hurt(q, 500, m.me, "pistol", false); ok(not q.alive and s.ground.size() == gr + 1, "Killer ausgeschaltet, Geld %+d, lässt fallen: %s" % [s.money[T] - g2, s.ground[-1].k]); mate.peer = 0
	for c in still: c.peer = 0
	# Spion merkt das Zielen und flieht
	m.me.alive = true; m.me.hp = 100
	k = neu.call("team%d" % F); s.leave(m.me); m.me.hp = 100; m.me.pos = k.p + v.to_world(Vector3(0, 0, 5)) - v.pos; var a: Vector3 = (k.p + Vector3(0, 1.1, 0) - m.me.eye()).normalized(); m.me.yaw = D.yaw_of(a); m.me.pitch = asin(a.y)
	for i in 10: s._customers(0.1)
	var ruhig: bool = s.cust.has(k); m.me.aim = true
	for i in 6: a = (k.p + Vector3(0, 1.1, 0) - m.me.eye()).normalized(); m.me.yaw = D.yaw_of(a); m.me.pitch = asin(a.y); s._customers(0.1)
	q = null
	for c in s.chrs: if c.gk == "spion": q = c
	ok(ruhig and q != null and not s.cust.has(k), "Spion flieht erst, wenn jemand zielt"); m.me.aim = false
	if q:
		var p0 := q.pos; var t := 0.0; var fuhr := false
		while q.gk == "spion" and t < 70: s.tick(1 / 60.0); t += 1 / 60.0; fuhr = fuhr or q.veh >= 0; stirbt(s, q); if q.gk == "spion": evs = [q.pos.distance_to(p0)]; m.me.alive = true; m.me.pos = p0; m.me.hp = 100
		var h := s.chrs.filter(func(c): return c.gk == "helfer"); ok(h.size() == 2, "Spion entkommt nach %.0f s, %.0f m, gefahren: %s, Handlanger: %d" % [t, evs[0], fuhr, h.size()])
		t = 0.0; var nah := 1e9; var weg := 0.0; var vh: float = v.hp; var hv: float = v.hp
		while s.chrs.any(func(c): return c.gk == "helfer") and t < 60:
			s.tick(1 / 60.0); t += 1 / 60.0; m.me.hp = 100; m.me.alive = true; weg += maxf(0, vh - v.hp); v.hp = 1000.0; vh = v.hp
			for c in h: if c.gk == "helfer": nah = minf(nah, c.pos.distance_to(v.pos))
		ok(t > 40 and t < 53, "Handlanger weg nach %.0f s, kamen bis %.0f m, Schaden am Wagen %.0f" % [t, nah, weg])
	# unerkannt
	k = neu.call("team%d" % F); s.serve(m.me, "schoko", 1, false, k.id); var ut := 0.0; var uw := 0.0
	while s.cust.has(k) and ut < 70: s._customers(0.1); ut += 0.1; uw = maxf(uw, k.p.distance_to(v.pos))
	print("Unerkannt weg nach %.0f s, %.0f m" % [ut, uw])
	ok(s.chrs.filter(func(c): return c.gk == "helfer").size() == 2, "Unerkannter Spion bringt zwei Handlanger")
	var n0 := s.chrs.size(); for c in s.chrs: if c.guest != "" and c.guest != "-": s.gaeste.weg(c)
	s.gaeste.angriff(F, T); ok(s.chrs.size() == n0, "Plätze werden wieder benutzt"); print("Figuren gesamt ", n0)
func stirbt(s: Sim, q: Chr) -> void:
	for e in s.events: if e[0] == "die" and e[1] == q.id: print("  Spion stirbt: ", e, " Platz ", q.pos, " durch ", s.chrs[e[2]].name if e[2] >= 0 else "-")
	s.events.clear()
