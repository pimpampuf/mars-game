extends Node
# Sachen kaufen, finden, aufheben, benutzen, so wie ein Spieler es tut: --test=item, dazu --role=host|client für zwei Spiele übers Netz.
# Allein und als Mitspieler läuft derselbe Ablauf. Der Gastgeber stellt nur Geld, Angebot und Fundorte bereit.
var m; var err := 0; var role := ""; var out := ""
func _ready() -> void: m = get_parent(); role = m.autotest.get("role", "allein"); out = m.autotest.get("out", ""); m.my_name = role; m.my_team = 0; Tasten.reset(); run()
func w(x: float) -> void: await get_tree().create_timer(x).timeout
func ok(b: bool, t: String) -> void: print(role, " ", "ok     " if b else "FEHLER ", t); err += 0 if b else 1
func until(f: Callable, sec: float) -> bool:
	for i in int(sec * 20):
		if f.call(): return true
		await w(0.05)
	return f.call()
func shot(n: String) -> void:
	if out == "": return
	DirAccess.make_dir_recursive_absolute(out); await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_jpg("%s/%s_%s.jpg" % [out, role, n], 0.9)
func quiet(s: Sim) -> void:   # Bots halten still, damit nichts dazwischenkommt
	s.time = 10.0; s.money[0] = 5000
	for c in s.chrs: if c.peer == 0 and c.alive: c.pos = Vector3(150, 0, 150) + Vector3(c.id, 0, 0)
	for i in s.city.shops.size(): if s.city.shops[i].kind == "dealer": s.dealer[i] = ["ammo", "smg", "defi", "pick", "medkit"]
	for i in s.loot.size(): s.loot[i] = ["defi", "medkit", "pills", "pick"][i % 4]
func run() -> void:
	await w(0.3)
	if role == "bild": await bilder(); get_tree().quit(); return
	if role == "host":
		ok(m.net.host(), "Port offen"); ok(await until(func(): return m.net.peers.size() == 1, 15), "Mitspieler da"); m.play(true)
		var c: Chr = m.s.chrs[m.net.peers.values()[0].chr]; var p := c.pos; var gold := Vector3.ZERO
		while c.pos.distance_to(FERTIG) > 4 and not m.net.peers.is_empty():
			quiet(m.s); if c.pos.distance_to(p) > 5 and c.pos.distance_to(HIER) > 12: c.items = []
			if c.hp >= 100 and c.act.is_empty() and c.pos.distance_to(HIER) < 4: c.hp = 40
			p = c.pos; await w(0.05)
		await leben(m.me, c); await until(func(): return m.net.peers.is_empty(), 20)
	else:
		if role == "client": await w(0.6); m.net.join("127.0.0.1"); ok(await until(func(): return m.mode == "game", 14), "im Spiel")
		else: m.play()
		await w(0.5); await kaufen("markt", ["pills", "medkit", "repair"]); await kaufen("dealer", ["defi", "pick", "medkit"]); await finden(); await benutzen(); await wagen()
		if role == "client": await mitleben()
		else: await leben(m.me, m.s.chrs.filter(func(q): return q.team == 0 and q != m.me)[0])
	print(role, " FERTIG Fehler: ", err); m.to_menu(); await w(0.3); get_tree().quit()
const HIER := Vector3(-168, 0, 60); const FERTIG := Vector3(-160, 0, -60)
func steh(p: Vector3) -> void: m.me.pos = p; m.me.roof = -1; m.me.vel = Vector3.ZERO
func leer() -> void:
	# benutzt nur, was Spieler auch können: Taschen über den Gastgeber leeren
	if m.s.host: quiet(m.s); m.me.items = []
func kaufen(kind: String, l: Array) -> void:
	var s: Sim = m.s; var i := -1
	for j in s.city.shops.size(): if s.city.shops[j].kind == kind: i = j; break
	for k in l:
		leer(); steh(s.city.shops[i].pos); await w(0.4); var n0: int = m.me.items.size(); var g0: float = s.money[0]
		var o: Array = s.options(m.me).map(func(q): return q.k); m.press(KEY_E); await w(0.4)
		ok(m.hud.panel != null, "%s offen, Angebot %s" % [kind, o])
		if m.hud.panel == null: continue
		m.press(KEY_1 + s.stock(i).find(k)); await w(0.6); await shot(kind + "_" + k); m.press(KEY_E); await w(0.3)
		ok(m.me.items.size() == mini(4, n0 + 1) and m.me.items.has(k), "%s gekauft, Taschen %s, Geld %s -> %s, Meldung %s" % [k, m.me.items, g0, s.money[0], m.hud.lm]); await shot(kind + "_" + k + "_hand")
func finden() -> void:
	var s: Sim = m.s
	for i in 4:
		leer(); steh(s.city.loot[i].pos); await w(0.4); var n0: int = m.me.items.size(); var was: String = s.loot[i]; var o: Array = s.options(m.me).map(func(q): return q.k); m.press(KEY_E); await w(2.2)
		ok(m.me.items.size() == mini(4, n0 + 1), "Fundort %d (%s), Angebot %s, Taschen %s, Meldung %s" % [i, was, o, m.me.items, m.hud.lm])
func tempo(d: Dictionary) -> float:   # Meter je Sekunde beim Laufen mit gedrückter Umschalttaste
	m.set_meta("bot_in", d); await w(0.4); var p: Vector3 = m.me.pos; var t: float = Time.get_ticks_msec(); await w(0.6); var v: float = m.me.pos.distance_to(p) / (Time.get_ticks_msec() - t) * 1000.0; m.set_meta("bot_in", {}); return v
func benutzen() -> void:
	var s: Sim = m.s; var lauf := {"f": 1.0, "sprint": true}; var i := 0
	for j in s.city.shops.size(): if s.city.shops[j].kind == "markt": i = j; break
	leer(); steh(s.city.shops[i].pos); await w(0.3)
	for x in 6: m.cmd(["buy", i, "pills"]); await w(0.25)
	ok(m.me.pockets() == [["pills", 5], ["pills", 1]], "6 Schmerzmittel: %s, Meldung %s" % [m.me.pockets(), m.hud.lm]); await shot("stapel")
	var n: int = m.me.items.size(); m.yaw = 0.0
	if s.host: m.me.hp = 40.0
	else: steh(HIER); ok(await until(func(): return m.me.hp < 60, 5), "verletzt, Leben %.0f" % m.me.hp)
	await w(0.3)
	m.press(KEY_1); await until(func(): return m.me.held == "pills", 2); m.press(KEY_E); await until(func(): return not m.me.act.is_empty(), 1); ok(m.me.act.get("k", "") == "pills", "Schmerzmittel in der Hand"); var v := await tempo(lauf); ok(v > 6.0, "rennt mit Schmerzmittel in der Hand: %.1f m/s" % v)
	await w(1.5); ok(m.me.hp >= 64 and m.me.items.size() == n - 1, "Schmerzmittel wirkt: Leben %.0f, Taschen %s" % [m.me.hp, m.me.items])
	var strasse: Vector3 = s.city.spots[0].p; m.yaw = s.city.spots[0].yaw; steh(strasse); await w(0.4)
	var v0 := await tempo(lauf); steh(s.city.shops[i].pos); await w(0.3); m.cmd(["buy", i, "tub:vanille"]); await w(0.5); ok(m.me.carry.get("k", "") == "tub", "Kübel in der Hand")
	steh(strasse); m.yaw = s.city.spots[0].yaw; await w(0.4); var v1 := await tempo({"f": 1.0}); steh(strasse); await w(0.2); var v2 := await tempo(lauf); ok(v2 > v1 + 2.0, "rennt mit Kübel: %.1f statt %.1f m/s, ohne Kübel %.1f" % [v2, v1, v0]); await shot("kuebel")
	m.press(KEY_G); await w(0.4); ok(m.me.carry.is_empty(), "Kübel abgelegt")
# Was E im Eiswagen anbietet: Diese Angebote fehlten bis 3.1.2
func wagen() -> void:
	var s: Sim = m.s; var v: Veh = s.truck_of(0); var foe: Veh = s.truck_of(3); var alt := foe.team
	var an := func(w_: Veh, k: String) -> Array: var p0: Vector3 = Veh.STATIONS[k]; m.me.roof = w_.id; m.me.lp = p0 + Vector3(0, -p0.y + 0.62, 0); return s.options(m.me).map(func(q): return q.k)
	var p1: Vector3 = m.me.pos; m.me.yaw = v.yaw
	ok(an.call(v, "counter").has("seat"), "Theke im eigenen Wagen: %s" % [an.call(v, "counter")]); ok(an.call(v, "fridge").has("truckmenu"), "Kühlschrank im eigenen Wagen")
	ok(an.call(foe, "fridge").has("robtub"), "Kübel klauen im fremden Wagen"); ok(an.call(foe, "counter").has("robsig"), "Signature klauen"); steh(p1); await w(0.2)
	var war := foe.seats.duplicate(); foe.seats[0] = -1; m.me.pos = foe.to_world(Vector3(-2.0, 0, -1.2)); m.me.roof = -1; var o: Array = s.options(m.me).map(func(q): return q.k); ok(o.has("steal"), "Wagen klauen am Fahrerhaus: %s" % [o]); foe.seats = war; steh(p1)
# Viertel sind Leben: Mates können immer wiederbeleben, sind alle tot, kostet die Rückkehr ein Viertel
func leben(ich: Chr, mate: Chr) -> void:
	var s: Sim = m.s; var team: Array = s.chrs.filter(func(q): return q.team == 0); s.time = 200.0; var bots: Bots = s.bots; Engine.time_scale = 4.0
	for q in s.chrs: q.boost = {}; q.act = {}; q.carry = {}
	for q in s.chrs: if q.team != 0: q.cool = 1e6; q.melee_t = 1e6; q.bombs = 0   # Gegner sollen hier nicht dazwischenfunken
	for runde in 2:
		s.die(mate, null, "x"); await w(1.0); ok(not mate.alive and s.wipe[0] <= 0, "einer liegt, Team lebt"); mate.pos = s.city.spots[1].p; ich.items = []; ich.veh = -1; ich.roof = -1
		ich.pos = mate.pos + Vector3(1, 0, 0); s.act(ich, "revive", mate.id); ok(ich.act.get("k", "") == "revive", "Mate belebt wieder"); ok(await until(func(): return mate.alive, 40), "steht wieder auf, Viertel %d" % s.districts(0))
		ok(s.districts(0) == 1 - runde, "Viertel unverändert"); await w(0.3); await shot("leben%d" % runde); var d: int = s.districts(0)
		for q in team: if q.alive: s.die(q, null, "x")
		await w(2.0); await shot("tot%d" % runde)
		if runde == 0: ok(not s.out[0], "alle tot: nicht raus"); ok(s.districts(0) == maxi(0, d - 1), "ein Viertel weniger"); ok(await until(func(): return s.alive_n(0) == team.size(), 80), "alle zurück am Lager"); await w(1.0)
		else: ok(s.out[0], "zweites Mal alle tot: raus"); await w(20.0); ok(s.alive_n(0) == 0, "niemand kommt zurück")
	Engine.time_scale = 1.0
func mitleben() -> void:
	var s: Sim = m.s; steh(FERTIG); ok(await until(func(): return not m.me.alive, 10), "umgekippt"); ok(s.districts(0) == 1, "sieht ein Viertel"); ok(await until(func(): return m.me.alive, 15), "von Mate wiederbelebt")
	ok(await until(func(): return s.districts(0) == 0, 10), "sieht: Viertel weg"); await shot("tot"); ok(await until(func(): return m.me.alive, 15), "zurück am Lager"); ok(await until(func(): return s.out[0], 30), "sieht: Team ist raus"); await w(1.0); await shot("raus")
# Nur Bilder der Anzeigen: --role=bild --out=<Ordner>
func bilder() -> void:
	get_viewport().disable_3d = true; m.play(); await w(0.5); var s: Sim = m.s; var i := 0; var a := func(n: String) -> void: get_viewport().disable_3d = false; await w(0.2); await shot(n); get_viewport().disable_3d = true
	quiet(s); var v: Veh = s.truck_of(0)
	for j in s.city.shops.size(): if s.city.shops[j].kind == "markt": i = j; break
	steh(s.city.shops[i].pos); m.hud.open_panel("markt", i); s.vorrat[i] = 1; m.hud.open_panel("markt", i); await a.call("laden"); m.hud.close_panel()
	var we := i; for j in s.city.shops.size(): if s.city.shops[j].kind == "werkstatt": we = j
	steh(s.city.shops[we].pos); v.pos = s.city.shops[we].pos + Vector3(3, 0, 0); v.parts = []; s.money[0] = 1200; m.hud.open_panel("werkstatt", we); await w(0.2)
	for k in [2, 2, 3, 0]: m.hud.panel_key(k); await w(0.15)
	await a.call("werkstatt"); m.hud.panel_key(7); await w(0.6); ok(v.parts.size() == 4 and m.hud.cart.is_empty(), "vier Teile auf einmal: %d" % v.parts.size()); m.hud.close_panel()
	s.perk_n[0] = 1; m.hud.perk_panel(); await a.call("vorteil"); m.hud.panel_key(1); await w(0.3); ok(s.perks[0] == ["wagen"], "Vorteil gewählt"); s.perk_n[0] = 1; await a.call("leben"); s.perk_n[0] = 0
	s.enter(m.me, v, 0); await w(0.5); await a.call("steuer"); v.cups = 2; await a.call("steuer_knapp"); s.leave(m.me); await w(0.3)
	steh(s.city.spots[0].p); m.me.items = []; for k in ["pills", "defi", "medkit"]: s._give(m.me, k, 4 if k == "pills" else 1, m.me.pos)
	m.me.carry = {"k": "tub", "a": "vanille", "n": 10}; m.set_meta("bot_in", {"f": 1.0, "sprint": true}); await w(0.5); await a.call("kuebel"); m.set_meta("bot_in", {}); m.me.carry = {}
	for q in s.chrs: if q.team == 0: s.die(q, null, "x")
	await w(1.5); await a.call("tot"); s.wipe[0] = 0.0; s.out[0] = true; await w(0.3); await a.call("raus")
