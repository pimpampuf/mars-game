extends Node
# Eis selbst machen und verkaufen, nur mit Hinschauen und echten Tasten: --test=verkauf [--bilder=<Ordner>] [--odd=promi|fress|eilig|wankel|spion|dieb|kontrolle]
# Mit --role=host und --role=client gleichzeitig: Der Mitspieler verkauft. Mit --zwei bei beiden: Der Gastgeber steht daneben am Fenster
var m; var err := 0; var dir := ""; var n := 0
func _ready() -> void: m = get_parent(); m.my_team = int(m.autotest.get("team", "0")); m.fill = m.autotest.has("voll"); dir = m.autotest.get("bilder", ""); run()
func w(x: float) -> void: await get_tree().create_timer(x).timeout
func ok(b: bool, t: String) -> void: print("ok     " if b else "FEHLER ", t); err += 0 if b else 1
func until(f: Callable, sec: float) -> bool:
	for i in int(sec * 20):
		if f.call(): return true
		await w(0.05)
	return f.call()
func key(k: Key) -> void:
	for d in [true, false]: var e := InputEventKey.new(); e.physical_keycode = k; e.keycode = k; e.pressed = d; Input.parse_input_event(e); await w(0.06)
func click(b: MouseButton) -> void:
	for d in [true, false]: var e := InputEventMouseButton.new(); e.button_index = b; e.pressed = d; e.position = Vector2(400, 300); Input.parse_input_event(e); await w(0.06)
func pic(t: String) -> void:
	if dir == "": return
	n += 1; await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_jpg("%s/%d_%s.jpg" % [dir, n, t], 0.85)
# Gastgeber schaut nur zu und macht die ersten beiden Kunden zu besonderen
var od_ids := []
func _gast() -> bool:
	if m.s == null: return true
	for q in m.s.cust:
		if m.autotest.has("odd") and m.s.vehs[q.veh].team == m.me.team and q.st == 0 and (od_ids.size() < 2 or od_ids.has(q.id)):
			if not od_ids.has(q.id): od_ids.append(q.id); q.odd = m.autotest.odd; q.wants = []; if q.odd == "fress": m.s._mehr(q, m.s.vehs[q.veh]); print("Gastgeber: Kunde ", q.id, " ", q.odd, " ", q.wants)
	return m.net.peers.is_empty()
func opts() -> Array: return m.s.options(m.me).map(func(o): return o.label)
func run() -> void:
	Tasten.reset(); await w(0.5); var role: String = m.autotest.get("role", "")
	if role == "host":
		m.net.host(); await until(func(): return m.net.peers.size() > 0, 20); m.play(true); if not m.autotest.has("zwei"): await until(_gast, 200); get_tree().quit(); return
		var hs: Sim = m.s; var hv: Veh = hs.truck_of(m.me.team); await until(func(): return hv.seats[1] >= 0 and hs.chrs[hv.seats[1]].peer > 1 and not hv.sell.is_empty(), 60); if not hv.sell.is_empty(): hv.sell.slots = []
		m.me.pos = hv.to_world(Vector3(0, 0, 4.6)); hs.go_in(m.me, hv); await w(0.5); await key(KEY_Q); ok(await until(func(): return m.me.seat == 3, 3), "Gastgeber steht daneben am Fenster, Platz %d" % m.me.seat)
		var got := await sell(hs, hv, 9, 45.0); ok(got > 0, "Gastgeber hat %d verkauft" % got); print("host FERTIG Fehler: ", err); await until(func(): return m.net.peers.is_empty(), 60); get_tree().quit(); return
	if role == "client": await w(1.0); m.menu._join("127.0.0.1"); await until(func(): return m.mode == "game", 25)
	else: m.play()
	await w(1.0); var s: Sim = m.s; var v: Veh = s.truck_of(m.me.team); await pic("start")
	m.me.pos = v.to_world(Vector3(0.12, 0, v.door_end() + 1.0)); m.me.pos.y = 0; m.yaw = v.yaw; m.set_meta("bot_in", {"f": 1.0}); await until(func(): return m.me.inside() and m.me.lp.z < 2.4, 3); m.set_meta("bot_in", {}); await w(0.2); ok(m.me.inside(), "hinten im Wagen"); await w(0.4); await pic("hinten")
	await key(KEY_Q); ok(await until(func(): return m.me.seat == 1, 2), "Q von hinten: am Fenster"); await w(0.4); await pic("fenster_ohne_musik")
	await key(KEY_Q); ok(await until(func(): return m.me.seat == 0, 2), "Q vom Fenster: am Steuer")
	await key(KEY_SPACE); ok(await until(func(): return m.me.inside(), 2), "Leertaste am Steuer: aufgestanden, hinten bei z %.1f" % m.me.lp.z); await w(0.3); await pic("aufgestanden")
	await key(KEY_Q); await until(func(): return m.me.seat == 1, 2); await key(KEY_Q); await until(func(): return m.me.seat == 0, 2)
	await until(func(): return v.speed() < 1.0, 6)
	print("Steuer? Platz ", m.me.seat, " Plätze ", v.seats, " Verkauf ", v.sell, " Tempo ", v.speed(), " ", s.options(m.me).map(func(o): return o.k), " ", m.me.act)
	if v.sell.is_empty(): await key(KEY_F)
	ok(await until(func(): return not v.sell.is_empty(), 2), "Musik an (%s)" % s.sell_block(v)); if s.host: v.sell.slots = []
	await w(0.5)
	if m.me.seat == 0: await key(KEY_SPACE); await w(0.4); await pic("musik_hinten"); await key(KEY_Q)
	ok(await until(func(): return m.me.seat == 1, 2), "am Fenster"); await w(0.3); var g0: int = s.money[m.me.team]
	if m.autotest.has("weg") and s.host:
		await until(func(): return not s.front_cust(v).is_empty(), 30); var p0: float = s.pop[City.dist_at(v.pos)][m.me.team]; var t0 := s.time; await w(0.3); await key(KEY_R)
		ok(await until(func(): return s.front_cust(v).is_empty(), 1), "weggeschickt, Beliebtheit %.1f -> %.1f" % [p0, s.pop[City.dist_at(v.pos)][m.me.team]]); await w(0.4); await pic("weg"); await until(func(): return not s.front_cust(v).is_empty(), 30); ok(s.time - t0 > 7.5, "nächster nach %.1f s" % (s.time - t0))
	var sold := await sell(s, v, int(m.autotest.get("kunden", "5")), 100.0)
	ok(sold >= (1 if m.autotest.has("zwei") else 2), "%d verkauft, Geld %d -> %d" % [sold, g0, s.money[m.me.team]]); print(role, " FERTIG Fehler: ", err); get_tree().quit()
func hold(on: bool) -> void: var e := InputEventKey.new(); e.physical_keycode = KEY_E; e.keycode = KEY_E; e.pressed = on; Input.parse_input_event(e)
func look(p: Vector3) -> void: var d: Vector3 = (p - m.cam.global_position).normalized(); m.yaw = D.yaw_of(d); m.pitch = asin(d.y)
func at(l: Vector3) -> Vector3: return m.view.vv[m.me.veh].frame() * l
# hinschauen und E halten, bis die Bedingung stimmt
func use(p: Vector3, f: Callable, sec: float, foto := "") -> bool:
	look(p); await w(0.1); hold(true); if foto != "": await w(0.45); await pic(foto)
	var r := await until(f, sec); hold(false); await w(0.08); return r
func sell(s: Sim, v: Veh, n_: int, sec: float) -> int:
	var th: Theke = m.theke; var sold := 0; var end := s.time + sec; var i := 0; var mine := func() -> Dictionary:
		var l := s.at_front(v); if l.is_empty(): return {}
		return l[-1] if m.me.seat == 3 else l[0]
	while i < n_ and s.time < end:
		if s.host and m.autotest.has("odd"): for q in s.cust: if q.st == 0 and q.odd == "" and i < 2: q.odd = m.autotest.odd; q.wants = []; if q.odd == "fress": s._mehr(q, v)
		if v.sell.is_empty(): print("Halt zu Ende"); break
		if mine.call().is_empty(): await w(0.1); continue
		await w(0.3); var k: Dictionary = mine.call(); if k.is_empty(): continue
		look(k.p + Vector3(0, 1.1, 0)); await w(0.1); await pic("kunde"); var fl: Array = m.flavs().map(func(x): return x[0]); var idx: int = fl.find(k.want[0]); var c0: int = m.me.served; var t0 := s.time
		if idx < 0: print("Sorte fehlt, weg damit: ", k.want); await key(KEY_R); await w(1.0); i += 1; continue
		var want: Array = k.want.duplicate()
		if not await use(at((Theke.CUPS if want[1] else Theke.CONES) + Vector3(0, 0.2, 0)), func(): return th.base == want[1], 1): ok(false, "Waffel oder Becher genommen"); await key(KEY_G); continue
		if not await use(at(Theke.tub_at(idx)), func(): return th.f == want[0], 2, "kugeln"): ok(not m.flavs().any(func(x): return x[0] == want[0]), "Kugel %s (Kübel geklaut?)" % want[0]); await key(KEY_G); continue
		if want[2] and v.spr > 0: ok(await use(at(Theke.SHAKER + Vector3(0, 0.2, 0)), func(): return th.spr, 1.5), "Streusel drauf")
		await pic("fertig"); if not s.at_front(v).has(k): print("Kunde weg"); await key(KEY_G); continue
		var good := await use(k.p + Vector3(0, 1.35, 0), func(): return not th.ready(), 2); sold += 1 if m.me.served > c0 else 0
		if not good and m.autotest.has("zwei") and not s.at_front(v).has(k): print("der andere war schneller, Eis bleibt in der Hand"); await key(KEY_G); continue
		if not good and k.odd.begins_with("dieb"): print("Dieb will kein Eis"); await key(KEY_G); i += 1; continue
		ok(good, "%s%s: Kunde %d in %.1f s, Geld %d" % [k.odd, " (anderes gewollt)" if k.want != want else "", i, s.time - t0, s.money[m.me.team]]); await w(0.25); await pic("bedient"); await w(0.5); await pic("danach"); i += 1
	return sold
