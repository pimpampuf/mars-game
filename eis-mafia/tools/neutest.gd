extends Node
# Einsteigen, Klettern, Sachen in der Hand, Schüsse gegen Wracks und Entwicklermodus: --test=neu, dazu --role=host|client übers Netz.
# Allein und als Mitspieler läuft derselbe Ablauf mit echten Tasten. --out macht Bilder.
var m; var err := 0; var role := ""; var out := ""; var teil := ""
func _ready() -> void: m = get_parent(); role = m.autotest.get("role", "allein"); out = m.autotest.get("out", ""); teil = m.autotest.get("teil", ""); m.my_name = role; m.my_team = 0; m.devon = true; m.fp = false; Tasten.reset(); run()
func w(x: float) -> void: await get_tree().create_timer(x).timeout
func ok(b: bool, t: String) -> void: print(role, " ", "ok     " if b else "FEHLER ", t); err += 0 if b else 1
func until(f: Callable, sec: float) -> bool:
	for i in int(sec * 20):
		if f.call(): return true
		await w(0.05)
	return f.call()
func shot(n: String) -> void:
	if out == "": return
	DirAccess.make_dir_recursive_absolute(out); get_viewport().disable_3d = false
	for i in 2: await get_tree().process_frame
	await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_jpg("%s/%s.jpg" % [out, n], 0.9); get_viewport().disable_3d = true
func inp(d := {}) -> void: m.set_meta("bot_in", d)
func cd(a: Array) -> void: m.cmd(["dev"] + a); await w(0.35)
func steh(p: Vector3, yaw: float) -> void: m.me.pos = p; m.me.roof = -1; m.me.vel = Vector3.ZERO; m.me.climb = 0.0; m.yaw = yaw; m.me.yaw = yaw; await w(0.25)
func opts() -> Array: return m.s.options(m.me).filter(func(o): return not o.get("hide", false)).map(func(o): return o.label)
func lok(v: Veh) -> Vector3: return v.to_local(m.me.pos)
func run() -> void:
	if out != "": get_viewport().disable_3d = true
	await w(0.3)
	if role == "host": await gast(); return
	if role == "client": await w(0.6); m.net.join("127.0.0.1"); ok(await until(func(): return m.mode == "game", 14), "im Spiel")
	else: m.play()
	await w(0.6); ok(m.s.dev, "Entwicklermodus ist an")
	if not m.s.still: await cd(["still"])
	ok(m.s.still, "Bots stehen still"); await cd(["zeit"])
	for t in ["wagen", "dach", "klettern", "sachen", "waffen", "wrack", "dev", "bilder", "vorn"]:
		if teil == "" or t in teil.split(","): print("--- ", t); await call(t)
	print(role, " FERTIG Fehler: ", err); m.to_menu(); await w(0.3); get_tree().quit()
# Gastgeber: tut fast nichts, setzt sich auf Zuruf ans Steuer und hält den Mitspieler verletzt
func gast() -> void:
	ok(m.net.host(), "Port offen"); ok(await until(func(): return m.net.peers.size() == 1, 15), "Mitspieler da"); m.play(true); var c: Chr = m.s.chrs[m.net.peers.values()[0].chr]
	while not m.net.peers.is_empty():
		var v: Veh = m.s.truck_of(0)
		if c.dv & 4 and m.me.veh < 0 and v and v.seats[0] < 0: m.s.take_seat(m.me, v, 0)
		if not (c.dv & 4) and m.me.veh >= 0: m.s.leave(m.me)
		if c.held != "" and c.hp >= 100 and c.act.is_empty(): c.hp = 40
		await w(0.05)
	print(role, " FERTIG Fehler: ", err); get_tree().quit()
func fahrer(an: bool) -> void:   # ein anderer Mensch sitzt am Steuer
	if role == "client": await cd(["flag", 4]); await w(0.4)
	else:
		var q: Chr = m.s.chrs.filter(func(z): return z.team == 0 and z != m.me)[0]; q.peer = 99 if an else 0
		if an: m.s.take_seat(q, m.s.truck_of(0), 0)
		else: m.s.leave(q)
		await w(0.2)
func wagen() -> void:
	var v: Veh = m.s.truck_of(0); await cd(["wagen"]); await w(0.4); var me: Chr = m.me
	await steh(v.to_world(Vector3(-1.95, 0, -1.2)), v.yaw - PI / 2); print(opts()); ok("Einsteigen" in opts(), "Fahrertür bietet Einsteigen"); await shot("1_tuer")
	m.press(KEY_E); ok(await until(func(): return me.veh == v.id and me.seat == 0, 2), "Fahrertür: am Steuer (Platz %d)" % me.seat); await w(0.3); await shot("2_steuer"); print(opts())
	m.press(KEY_SPACE); ok(await until(func(): return me.veh < 0 and me.roof == v.id, 2), "Leertaste: aufgestanden, noch im Wagen"); await w(0.2); ok(m.ego == v.id, "Ich-Sicht bleibt"); await shot("3_auf"); print(me.lp, opts())
	m.yaw = v.yaw + PI; inp({"f": 1.0}); await w(0.55); await shot("4_nachhinten"); ok(await until(func(): return me.roof < 0, 3), "durch die Hecktür hinaus gelaufen, zuletzt %s" % me.lp); await w(0.3); inp(); ok(lok(v).z > v.hl + 0.4 and me.pos.y < 0.1, "steht dahinter %s" % lok(v)); await w(0.5)
	await steh(v.to_world(Vector3(0.3, 0, 6.2)), v.yaw); await shot("5_hinten"); print(opts()); inp({"f": 1.0}); await w(0.36); await shot("6_tuerauf"); ok(await until(func(): return me.inside() and me.lp.z < 2.4, 3), "durch die Hecktür hinein gelaufen %s" % me.lp); inp(); await w(0.4); ok(me.inside() and me.lp.z < 3.0, "bleibt drin %s" % me.lp); await shot("7_drin")
	for x in [-0.6, 0.9]:
		await steh(v.to_world(Vector3(x, 0, 5.4)), v.yaw); inp({"f": 1.0}); await until(func(): return me.inside() and me.lp.z < 2.6, 3); inp(); ok(me.inside(), "auch etwas daneben (%.1f) klappt %s" % [x, me.lp if me.inside() else lok(v)]); await w(0.1)
	await steh(v.to_world(Vector3(0.12, 0, 5.4)), v.yaw); inp({"f": 1.0}); await w(1.6); inp(); print("geradeaus nach vorn ", me.lp, opts())
	m.press(KEY_E); await w(0.4); ok(me.seat == 0, "von innen ans Steuer (%d)" % me.seat); m.press(KEY_E); await w(0.4); ok(me.veh < 0 and me.roof < 0 and lok(v).x < -1.5 and absf(lok(v).z + 1.15) < 0.7, "Aussteigen: neben der Fahrertür %s" % lok(v)); await shot("8_ausgestiegen")
	await fahrer(true); await steh(v.to_world(Vector3(1.95, 0, -1.2)), v.yaw + PI / 2); m.press(KEY_E); ok(await until(func(): return me.seat == Veh.BEI, 2), "Steuer besetzt: Beifahrer (%d)" % me.seat); await w(0.4); await shot("9_beifahrer"); print(opts())
	m.press(KEY_E); await w(0.4); ok(me.veh < 0 and me.roof < 0 and lok(v).x > 1.5 and absf(lok(v).z + 1.15) < 0.7, "Aussteigen: neben der Beifahrertür %s" % lok(v))
	await steh(v.to_world(Vector3(-1.95, 0, -1.2)), v.yaw - PI / 2); m.press(KEY_E); await w(0.4); ok(me.seat == Veh.BEI, "an der Fahrertür, Steuer besetzt: Beifahrer (%d)" % me.seat); m.press(KEY_SPACE); await w(0.4); ok(me.inside(), "Beifahrer steht auf %s" % me.lp); await fahrer(false)
	await steh(v.to_world(Vector3(-1.95, 0, 1.6)), v.yaw - PI / 2); ok(not "Einsteigen" in opts(), "an der Seite hinten kein Einsteigen %s" % [opts()])
func dach() -> void:
	var v: Veh = m.s.truck_of(0); await cd(["wagen"]); await w(0.3); var me: Chr = m.me; await steh(v.to_world(Vector3(0.12, 0, 5.4)), v.yaw); inp({"f": 1.0}); await until(func(): return me.inside() and me.lp.z < 1.8, 3); inp(); await w(0.2); ok(me.inside(), "drin"); await shot("d1_unten")
	m.press(KEY_SPACE); await w(0.15); await shot("d2_luke"); ok(await until(func(): return me.roof == v.id and me.lp.y > 3.0 and me.climb <= 0, 2), "Leertaste: auf dem Dach %s" % me.lp); await w(0.3); await shot("d3_dach"); print(opts())
	m.press(KEY_SPACE); ok(await until(func(): return me.inside(), 2), "Leertaste auf der Luke: wieder drin"); await w(0.3); m.press(KEY_SPACE); await until(func(): return me.lp.y > 3.0 and me.climb <= 0, 2); await w(0.2)
	await cd(["teil", "cannon"]); ok(me.veh < 0, "mit Kanone: oben frei"); m.yaw = v.yaw; inp({"f": 1.0}); await w(0.25); inp(); ok(me.veh < 0 and me.lp.z < 0.6, "läuft frei auf dem Dach %s" % me.lp); print(opts()); m.press(KEY_E); ok(await until(func(): return me.seat == 2, 2), "E: an der Kanone"); await w(0.2); m.press(KEY_E); ok(await until(func(): return me.veh < 0 and me.lp.y > 3, 2), "E: Kanone losgelassen, steht frei oben"); await w(0.2); m.cmd(["dev", "nackt"]); await w(0.3); print(opts())
	m.press(KEY_E); await w(0.4); ok(me.inside(), "E: wieder drin %s" % me.lp)
	await steh(v.to_world(Vector3(-1.9, 0, 1.0)), v.yaw - PI / 2); m.press(KEY_SPACE); ok(await until(func(): return me.roof == v.id and me.climb <= 0, 2), "von außen aufs Dach geklettert")
func klettern() -> void:
	var C: City = m.s.city; var me: Chr = m.me
	for q in [["d_container", 1.2, 2.5], ["b_garage", 2.6, 3.1], ["b_huette", 1.35, 3.0], ["b_stand", 1.4, 2.4]]:
		var n := 0; var up := 0; var pic := false
		for p in C.props:
			if not p[0].begins_with(q[0]) or p[1].y > 0.1 or n >= 6: continue
			for sd in [0, 1, 2, 3]:
				var a: float = p[2] + sd * PI / 2; var half: float = {"d_container": [1.2, 3.0], "b_garage": [2.6, 2.3], "b_huette": [1.35, 1.35], "b_stand": [0.9, 1.4]}[q[0]][sd % 2]
				var at: Vector3 = p[1] - D.fwd(a) * (half + 0.62)
				if not m.s.is_free(at, 0.4) or C.ceil_y(at, 1.8) < 90: continue
				if absf(C.floor_y(Vector3(p[1].x, 9, p[1].z) - D.fwd(a) * (half - 0.4), 0.0) - q[2]) > 0.2: continue   # da steht noch etwas drauf
				n += 1; await steh(at, a); inp({"f": 1.0}); m.press(KEY_SPACE); await w(0.05)
				if not pic: await w(0.3); await shot("k_%s_a" % q[0]); await w(0.3); await shot("k_%s_b" % q[0])
				await until(func(): return me.climb <= 0, 2); inp(); await w(0.35)
				if absf(me.pos.y - q[2]) < 0.15: up += 1
				else: print("   nicht hoch: ", q[0], " ", at, " -> ", me.pos)
				if not pic: await shot("k_%s_c" % q[0]); pic = true
				break
		ok(n > 0 and up == n, "%s: %d von %d geschafft" % [q[0], up, n])
	var bad := 0; var nn := 0
	for p in C.props:
		if not p[0] in ["d_tree", "d_tree2", "d_lamp", "d_palm"] or nn > 12: continue
		nn += 1; var at: Vector3 = p[1] + Vector3(0.9, 0, 0); if not m.s.is_free(at, 0.4): continue
		await steh(at, PI / 2); inp({"f": 1.0}); m.press(KEY_SPACE); await w(0.5); if me.climb > 0 and me.climb_to.y > 2: bad += 1
		inp(); await w(0.2)
	ok(bad == 0, "auf Bäume und Laternen geht es nicht (%d)" % bad)
func sachen() -> void:
	var me: Chr = m.me; await steh(m.s.city.road_near(City.center(1)), 0.3)
	for i in 6: if me.items.size(): m.press(KEY_1); await w(0.2); if me.held != "": m.press(KEY_G); await w(0.25)
	ok(me.items.is_empty(), "Taschen leer geworfen %s" % [me.items]); await steh(m.s.city.road_near(City.center(2)), 0.3)
	await cd(["gib", "pills"]); ok(me.items.count("pills") == 5, "5 Schmerzmittel %s" % [me.items]); m.press(KEY_1); ok(await until(func(): return me.held == "pills", 2), "1: in der Hand"); if role == "allein": me.hp = 40
	await w(0.4); print(opts()); await shot("s1_hand"); m.fp = true; await w(0.3); await shot("s2_hand_ego"); m.press(KEY_E); await until(func(): return not me.act.is_empty(), 2); await w(0.9); await shot("s3_nehmen_ego"); m.fp = false; await w(0.2); await shot("s4_nehmen"); await w(1.3); ok(me.items.count("pills") == 4 and me.hp > 60, "E: genommen, noch %d, Leben %d" % [me.items.count("pills"), me.hp]); ok(me.held == "pills", "Rest bleibt in der Hand")
	var g0: int = m.s.ground.size(); m.press(KEY_G); await w(0.4); ok(me.items.count("pills") == 3 and m.s.ground.size() == g0 + 1, "X: eins fallen gelassen, noch %d, am Boden %d" % [me.items.count("pills"), m.s.ground.size() - g0]); await shot("s5_fallen")
	m.press(KEY_1); await w(0.3); ok(me.held == "", "noch mal 1: eingesteckt"); var o := opts(); print(o); m.press(KEY_E); await w(0.8); ok(me.items.count("pills") == 4, "wieder aufgehoben %s" % [me.items])
	m.press(KEY_1); await w(0.3); inp({"fire": true}); await w(0.3); inp(); await w(0.3); ok(me.held == "" and me.mag < 10, "Schießen steckt es weg, Magazin %d" % me.mag)
	for k in ["medkit", "repair", "defi", "pick"]:
		await cd(["gib", k]); 
	for i in 4: m.press(KEY_1 + i); await w(0.3); var h: String = me.held; await shot("s6_%d_%s" % [i, h]); ok(h != "", "Tasche %d: %s" % [i + 1, h])
	m.press(KEY_G); await w(0.4)
func waffen() -> void:
	var me: Chr = m.me; await steh(m.s.city.road_near(City.center(3)), 0.8); m.pitch = 0.0
	for k in ["pistol", "shotgun", "smg", "rifle", "launcher"]:
		if k != "pistol": await cd(["gib", k])
		m.fp = true; await w(0.3); if k == "rifle": m.fp = true
		inp({"aim": true}); await w(0.7); await shot("w_%s_ziel" % k); inp({"fire": true, "aim": true}); await w(0.3); inp(); await w(0.6); var mg: int = me.mag; ok(mg < D.WEAPONS[k].mag, "%s: geschossen, %d" % [k, mg]); m.press(KEY_R); await until(func(): return m.vm.rel < 1, 2)
		var d: float = D.WEAPONS[k].reload
		if out == "": await w(d * 0.5)
		else:
			var tk := [0.12, 0.3, 0.45, 0.58, 0.72, 0.85]
			for i in tk.size(): await until(func(): return m.vm.rel >= tk[i], 3); m.fp = i % 2 == 0 or i == 3; await shot("w_%s_%d" % [k, i])
		m.fp = true; ok(await until(func(): return me.mag == D.WEAPONS[k].mag, 4), "%s nachgeladen" % k); await w(0.3)
	m.fp = false
func wrack() -> void:
	if role != "allein": return
	var s: Sim = m.s; var v: Veh = s.truck_of(1); var me: Chr = m.me; var q: Dictionary = s.city.spots.filter(func(z): return z.d == 2)[3]; for i in v.seats: if i >= 0: s.leave(s.chrs[i])
	v.pos = q.p; v.yaw = q.yaw; v.vel = Vector2.ZERO; var f: Chr = s.chrs.filter(func(c): return c.team == 1)[0]; var on := func() -> bool: f.hp = 100; me.mag = 10; me.cool = 0; me.reload_t = 0; var h := s.trace(me.eye(), (f.body() - me.eye()).normalized(), 60, me); return h.get("c", -1) == f.id
	me.pos = v.to_world(Vector3(-3.5, 0, 0)); f.pos = v.to_world(Vector3(3.5, 0, 0)); me.roof = -1; f.roof = -1; ok(not on.call(), "ganzer Wagen hält Schüsse auf"); s.boom(v, null); v.hurt = s.time; f.alive = true; me.alive = true; me.hp = 100; await w(0.2)
	me.pos = v.to_world(Vector3(-3.5, 0, 0)); f.pos = v.to_world(Vector3(3.5, 0, 0)); ok(v.dead and not on.call(), "Wrack hält Schüsse auf"); f.hp = 100; s._explode(v.to_world(Vector3(-2.0, 0.3, 0)), 5.0, 85, 0, me); ok(f.hp == 100, "Explosion hinter dem Wrack trifft nicht (%d)" % f.hp); f.alive = true
	f.pos = v.to_world(Vector3(-5.5, 0, 0)); ok(on.call(), "ohne Hindernis trifft es"); f.hp = 100; s._explode(v.to_world(Vector3(-4.0, 0.3, 0)), 5.0, 30, 0, me); ok(f.hp < 100, "Explosion ohne Hindernis trifft (%d)" % f.hp)
	# Waffe in die Wand gedrückt: Kugeln und Geschosse dürfen nicht hindurch
	var h: Array = s.city.houses.filter(func(z): return z[3] > 5 and z[2].x < 6)[2]; var n := D.fwd(h[1]); var a: Vector3 = h[0] + n * (h[2].y + 0.41); var bd := 0
	for y in [0.0, 0.3, -0.3]:
		me.pos = a; me.pos.y = 0; me.yaw = D.yaw_of(-n) + y; me.pitch = 0; f.pos = h[0] - n * (h[2].y + 0.8); f.hp = 100; f.alive = true; me.weapon = "launcher"; me.mag = 4; me.cool = 0; s.fire(me, me.aimdir()); var p: Vector3 = s.shots[-1].p; if (p - a).dot(n) < -0.4: bd += 1
		me.weapon = "pistol"; me.mag = 10; me.cool = 0; s.fire(me, me.aimdir()); if f.hp < 100: bd += 1
	ok(bd == 0, "keine Schüsse durch die Hauswand (%d)" % bd)
# Anzeigen: Bildschirm im Alltag, große Karte, Menüs, gegnerischer Wagen
func bilder() -> void:
	if m.autotest.has("kurz"): await feind(); return
	var s: Sim = m.s; var me: Chr = m.me; await steh(s.city.road_near(City.center(0)), 0.4); await w(4.0); await shot("b1_zufuss"); m.press(KEY_M); await w(0.3); await shot("b2_karte"); m.press(KEY_M)
	m.hud.event(["attack", me.team, 3, 5]); m.hud.event(["msg", me.id, "Nicht genug Geld."]); await w(0.4); await shot("b3_meldung")
	await cd(["wagen"]); var v: Veh = s.truck_of(me.team); await steh(v.to_world(Vector3(-1.95, 0, -1.2)), v.yaw - PI / 2); m.press(KEY_E); await w(5.0); await shot("b4_fahrer"); m.press(KEY_F); await w(0.5); m.press(KEY_Q); await w(6.0); await shot("b5_fenster"); m.press(KEY_Q); await w(0.3); m.press(KEY_E); await w(0.3)
	for p in ["settings", "keys", "help"]: m.menu.open(p); await w(0.3); await shot("b6_" + p)
	m.menu.open("keys"); await w(0.1); m.menu._wait("aim2", m.menu.wait_b if m.menu.wait_b != null and is_instance_valid(m.menu.wait_b) else Button.new()); var e := InputEventKey.new(); e.pressed = true; e.physical_keycode = KEY_Y; m.menu._input(e); await w(0.2); ok(Tasten.code("aim2") == KEY_Y, "Taste geändert"); Tasten.reset(); m.save_cfg(); m.menu.close(); m.capture(true)
	if me.seat == 1: m.press(KEY_Q); await w(0.6)   # vom Fenster geht es erst zurück ans Steuer
	if me.veh >= 0: m.cmd(["act", "leave", null]); await w(0.4)
	await feind()
func feind() -> void:
	var s: Sim = m.s; var me: Chr = m.me; await cd(["gwagen"]); var f: Veh = null; for q in s.vehs: if q.kind == "truck" and q.team > 0 and q.team < D.N and not q.dead and (f == null or q.pos.distance_to(me.pos) < f.pos.distance_to(me.pos)): f = q
	if role != "client":   # Der eigene Wagen aus dem Schritt davor darf nicht dahinter parken
		for q in s.vehs: if q != f and q.pos.distance_to(f.pos) < 14: q.pos += D.right(f.yaw) * 30.0
	await steh(f.to_world(Vector3(0.12, 0, 5.2)), f.yaw); inp({"f": 1.0}); await w(0.8); inp(); ok(not me.inside(), "gegnerische Hecktür ist zu"); print(opts(), " Team ", f.team, " drin in ", me.roof, " soll ", f.id, " ", f.pos, me.pos, f.seats); m.press(KEY_E); await w(1.0); await shot("b7_aufbrechen"); ok(f.door <= s.time, "noch zu nach 1 s"); await w(3.6); ok(f.door > s.time, "nach 4 s offen"); inp({"f": 1.0}); await until(func(): return me.inside(), 2); inp(); ok(me.inside(), "drin im Gegnerwagen"); await shot("b8_gegner")
func dev() -> void:
	var s: Sim = m.s; var me: Chr = m.me; await cd(["flag", 1]); ok(me.dv & 1, "unverwundbar"); if role == "allein": s.hurt(me, 50, s.chrs[5], "pistol"); ok(me.hp == 100, "kein Schaden")
	await cd(["flag", 1]); await cd(["flag", 2]); m.press(KEY_SPACE); await w(0.1); var p := me.pos; inp({"f": 1.0, "sprint": true}); await w(1.0); inp(); ok(me.pos.distance_to(p) > 10, "fliegt schnell (%.0f m)" % me.pos.distance_to(p)); await shot("v_fliegen"); await cd(["flag", 2])
	await steh(s.city.road_near(City.center(1)), 0.0)
	for a in [["geld"], ["gib", "defi"], ["wagen"], ["teil", D.PARTS.keys()[0]], ["voll"], ["heile"], ["viertel"], ["gegner"], ["gwagen"], ["fahr", "moped"], ["fahr", "car"], ["geh", 5], ["geh", "lager"], ["geh", "wagen"], ["team"], ["bumm"], ["wagen"], ["polizei"], ["weg"]]: await cd(a); print("   ", a, " Geld ", s.money[0], " Wagen ", s.vehs.size(), " Ort ", me.pos.round())
	var v: Veh = s.truck_of(0); ok(v != null and not v.dead, "neuer Wagen nach der Explosion")
	m.press(KEY_K); await w(0.3); await shot("v_menue"); ok(m.hud.panel != null, "Menü offen"); m.press(KEY_K); await w(0.2); ok(not m.hud.panel, "Menü zu")
	for k in Dev.pages(s, me).Kunden.map(func(q): return q[2]): await cd(["kunde", k])

# Figuren von vorn beim Nachladen und mit Sachen in der Hand
func vorn() -> void:
	var s: Sim = m.s; var me: Chr = m.me; await steh(s.city.road_near(City.center(3)), 0.8); m.fp = true; m.pitch = -0.1; m.hud.visible = false; var l: Array = s.chrs.filter(func(q): return q != me and q.team < 4).slice(0, 5); var ws := ["pistol", "shotgun", "smg", "rifle", "launcher"]
	for i in 5: var c: Chr = l[i]; if c.veh >= 0: s.leave(c)
	for i in 5: var c: Chr = l[i]; c.roof = -1; c.pos = me.pos + D.fwd(m.yaw) * 2.9 + D.right(m.yaw) * (i - 2) * 1.15; c.yaw = m.yaw + PI + 0.35; c.weapon = ws[i]; c.vel = Vector3.ZERO
	me.weapon = "pistol"
	for k in [0.3, 0.5, 0.62, 0.78]:
		for i in 5: var p: Puppet = m.view.pup[l[i].id]; p.on_reload(1000.0); p.rel = k; p.reld = 1e6
		await w(0.4); await shot("f_%d" % int(k * 100))
	for i in 5: m.view.pup[l[i].id].rel = 1.0; l[i].held = ["pills", "medkit", "repair", "defi", "pick"][i]
	await w(0.4); await shot("f_hand")
	for i in 3: l[i].act = {"k": ["pills", "medkit", "repair"][i], "t": 1.0, "d": 2.0, "a": 0, "p": l[i].pos}
	await w(0.3); await shot("f_nehmen"); m.hud.visible = true
