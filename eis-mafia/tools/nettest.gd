extends Node
# Zwei Spiele über das Netz: --test=net --role=host | client. Prüft, ob beide dasselbe sehen.
var m; var role := ""; var err := 0; var t0 := 0
func _ready() -> void: m = get_parent(); role = m.autotest.role; m.my_name = role; m.my_team = 0; Tasten.reset(); run()
func w(x: float) -> void: await get_tree().create_timer(x).timeout
func ok(b: bool, t: String) -> void: print(role, " ", "ok     " if b else "FEHLER ", t); err += 0 if b else 1
func until(f: Callable, sec: float) -> bool:
	for i in int(sec * 20):
		if f.call(): return true
		await w(0.05)
	return f.call()
func run() -> void:
	await w(0.3)
	if role == "host":
		ok(m.net.host(), "Port offen"); ok(Net.decode(m.net.code) == Net.local_ip(), "Code %s <-> %s" % [m.net.code, Net.local_ip()]); ok(await until(func(): return m.net.peers.size() == 1, 10), "Mitspieler da"); m.fill = not OS.has_environment("NURWIR"); m.play(true)
		var c: Chr = m.s.chrs[m.net.peers.values()[0].chr]; ok(c.name == "client" and c.team == 0, "Platz im gleichen Team"); var p0 := c.pos
		ok(await until(func(): return c.pos.distance_to(p0) > 3, 6), "sieht Mitspieler laufen"); ok(await until(func(): return c.mag < 10, 6), "Schuss kommt an")
		if m.autotest.has("kampf"):
			ok(await until(func(): return c.bombs == 0, 20), "Bombe kommt an"); var sm := [0.0, 0]; var zahl := func(): sm[1] += int(c.melee_t > sm[0]); sm[0] = c.melee_t; return m.net.peers.is_empty() or c.weapon == "smg"
			for i in 400:
				if zahl.call() or c.mag == 8: break
				await w(0.02)
			ok(sm[1] >= 2, "Schläge kommen an: %d" % sm[1]); await until(func(): return c.mag == 8, 10); await w(2.0); c.weapon = "smg"; c.mag = 32; c.res.smg = 64
			await until(func(): return m.net.peers.is_empty(), 30); print(role, " FERTIG Fehler: ", err); get_tree().quit(); return
		c.pos = m.s.truck_of(0).pos; ok(await until(func(): return c.veh >= 0 and c.seat == 0, 14), "Mitspieler steigt ein")
		var v: Veh = m.s.truck_of(0); m.s.swap_seat(c, 0); var q := v.pos; ok(await until(func(): return v.pos.distance_to(q) > 6, 8), "Mitspieler fährt den Wagen %.1f" % v.pos.distance_to(q))
		m.s.hurt(c, 30, m.s.chrs[4], "x") ; m.s.time = 200.0; m.s.hurt(c, 30, m.s.chrs[4], "x"); await w(0.5); m.s.die(c, m.s.chrs[4], "x"); await w(1.0); c.alive = true; c.hp = 50; m.s.ev(["revive", c.id, -1]); m.s.ev(["pos", c.id, c.pos, -1, Vector3.ZERO, Vector3.ZERO]); m.s._police(0)
		ok(await until(func(): return m.net.peers.is_empty(), 20), "Abmeldung"); ok(c.peer == 0, "Bot übernimmt"); await w(1.0); ok(m.s.winner < 0, "Runde läuft weiter")
	else:
		await w(0.6); m.net.join(OS.get_environment("IP") if OS.has_environment("IP") else "127.0.0.1"); ok(await until(func(): return m.mode == "game", 14), "im Spiel"); await w(0.5); ok(m.me.name == "client", "eigene Figur")
		if m.autotest.has("news"): ok(m.s.news == m.autotest.news, "Schlagzeile kommt an: " + m.s.news); ok(m.autotest.news != "gold" or (m.s.gold >= 0 and m.s.vehs[m.s.gold].gold and m.s.vehs[m.s.gold].kind == "truck"), "goldener Wagen kommt an"); ok(m.autotest.news != "kopf" or m.s.jagdteam >= 0, "Kopfgeld kommt an")
		m.yaw = PI
		if m.autotest.has("kampf"): await kampf(); print(role, " FERTIG Fehler: ", err); m.to_menu(); await w(0.3); get_tree().quit(); return
		m.set_meta("bot_in", {"f": 1.0, "sprint": true}); await w(1.2); m.set_meta("bot_in", {"fire": true, "aim": true}); await w(0.8); ok(m.me.mag < 10, "Munition vom Gastgeber: %d" % m.me.mag); m.set_meta("bot_in", {}); await w(0.4)
		var v: Veh = m.s.truck_of(0)
		for i in 6:
			if m.me.inside(): break
			m.me.pos = v.to_world(Vector3(0.12, 0, v.door_end() + 0.9)); m.me.pos.y = 0; m.me.roof = -1; m.me.vel = Vector3.ZERO; m.yaw = v.yaw; m.set_meta("bot_in", {"f": 1.0}); await until(func(): return m.me.inside() and m.me.lp.z < 2.4, 1.5); m.set_meta("bot_in", {}); await w(0.2)
		ok(m.me.inside() and m.ego == v.id, "hinten im Wagen, Ich-Sicht"); await w(0.3); var z0: float = m.me.lp.z; m.yaw = v.yaw; m.set_meta("bot_in", {"f": 1.0}); await w(0.6); m.set_meta("bot_in", {}); ok(m.me.lp.z < z0 - 0.8, "läuft im Wagen %.1f -> %.1f" % [z0, m.me.lp.z]); await w(0.3)
		m.cmd(["seat", 1]); ok(await until(func(): return m.me.seat == 1, 2), "am Fenster"); m.cmd(["act", "back", null]); ok(await until(func(): return m.me.inside(), 2), "vom Fenster weg"); await w(0.2); m.cmd(["seat", 0]); await w(0.3)
		for i in 40:
			if m.me.veh >= 0: break
			m.me.pos = v.to_world(Vector3(-2.0, 0, -1.15)); m.me.roof = -1; m.me.vel = Vector3.ZERO; await w(0.12); for o in m.s.options(m.me): if o.k == "enter": m.cmd(["act", "enter", o.a])
		ok(m.me.veh == v.id, "eingestiegen"); await until(func(): return m.me.seat == 0, 3); ok(m.me.seat == 0, "am Steuer"); m.set_meta("bot_in", {"f": 1.0, "r": 0.3}); var top := 0.0; var died := false
		for i in 30: await w(0.1); top = maxf(top, v.vel.length()); died = died or not m.me.alive
		ok(top > 3, "Tempo höchstens %.1f" % top); m.set_meta("bot_in", {}); 
		ok(died or await until(func(): return not m.me.alive, 8), "Tod kommt an"); ok(await until(func(): return m.me.alive, 6), "Wiederbelebt"); ok(await until(func(): return m.s.chrs.size() > 12, 5), "Polizei-Figuren da"); var s0: float = m.s.time; await w(1.0); ok(m.s.time > s0 + 0.5, "Uhr läuft"); print("Netz-Ereignisse ok, Wagen ", m.s.vehs.size()); m.to_menu(); await w(0.5); ok(m.mode == "menu", "Menü")
	print(role, " FERTIG Fehler: ", err); get_tree().quit()
# Alles, was ein Mitspieler im Kampf tut, und zwar mehrmals hintereinander: --kampf auf beiden Seiten
func kampf() -> void:
	var c: Chr = m.me; m.set_meta("bot_in", {"f": 1.0, "sprint": true}); await w(1.0); m.set_meta("bot_in", {})
	for i in 3:
		m.set_meta("bot_in", {"fire": true}); await w(0.1); m.set_meta("bot_in", {}); await w(0.6)
	ok(c.mag == 7, "3 Schüsse nacheinander, Magazin %d" % c.mag)
	m.press(KEY_R); ok(await until(func(): return c.mag == 10, 4), "Nachladen, Magazin %d" % c.mag); await w(0.3)
	m.pitch = 0.3; m.press(KEY_5); ok(await until(func(): return c.bombs == 0, 2), "Bombe geworfen, übrig %d" % c.bombs); await w(1.0)
	for i in 2: m.press(KEY_Q); await w(1.0)
	ok(c.alive, "lebt noch")
	for i in 2:
		m.set_meta("bot_in", {"fire": true}); await w(0.1); m.set_meta("bot_in", {}); await w(0.6)
	ok(c.mag == 8, "Schießen nach Bombe und Schlag, Magazin %d" % c.mag)
	ok(await until(func(): return c.weapon == "smg" and c.mag == 32, 5), "MP in der Hand"); m.set_meta("bot_in", {"fire": true}); await w(1.5); m.set_meta("bot_in", {}); await w(0.2); ok(c.mag < 22, "Dauerfeuer, Magazin %d" % c.mag)
