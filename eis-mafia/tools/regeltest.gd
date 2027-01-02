extends SceneTree
# Rechnet die Regeln für Viertel, Geld, Kübel und Kühllaster nach: godot --headless --path . -s tools/regeltest.gd
var bad := 0
func ok(b: bool, t: String) -> void: print("ok   " if b else "FEHLER ", t); if not b: bad += 1
func lauf(s: Sim, sek: float) -> void:
	for i in int(sek * 30): s.tick(1.0 / 30.0)
func _init() -> void:
	var s := Sim.new(); s.start(5, [{"peer": 1, "name": "Ich", "team": 0}], 1); s.still = true; var T := 0; var G := 1
	var ich: Chr = s.chrs[0]; var geg: Array = s.chrs.filter(func(c): return c.team == G)
	for t in D.N: ok(range(s.loot.size()).any(func(i): return s.loot[i] == "shotgun" and D.DSTART[City.dist_at(s.city.loot[i].pos)] == t), "Schrotflinte im Startviertel von %s" % D.TEAM[t])
	ok(s.income(T) == 3, "80 %% beliebt: %d $ je 10 s" % s.income(T)); var d0 := s.owner.find(T); s.pop[d0][T] = 50.0; ok(s.income(T) == 2, "50 %: halb so viel"); s.pop[d0][T] = 100.0; ok(s.income(T) == 4, "100 %: volle 24 $ je Minute")
	# Kämpfen klaut Geld
	s.time = 40.0; s.money[T] = 100; s.money[G] = 200; var dg := s.owner.find(G); s.die(geg[0], ich, "x"); ok(s.money[T] == 120 and s.money[G] == 180, "Abschuss klaut 10 %%: %s" % [s.money.slice(0, 2)])
	var gv := s.truck_of(G); s.boom(gv, ich); ok(s.money[T] >= 165 and s.money[G] <= 135, "Wagen klaut 25 %%: %s" % [s.money.slice(0, 2)])
	# Viertel sind Leben
	for q in geg: if q.alive: s.die(q, ich, "x")
	s._second(); ok(s.owner[dg] == -1 and s.pop[dg][T] == 50.0 and not s.out[G] and s.wipe[G] > 0, "alle tot: Viertel weg, Angreifer hat 50 %"); lauf(s, 17); ok(s.alive_n(G) == 3, "Team ist zurück")
	for q in geg: if q.alive: s.die(q, ich, "x")
	s._second(); ok(s.out[G], "ohne Viertel raus"); ok(is_equal_approx(s.hunger(), 1.1), "ein Team raus: 10 % mehr")
	# Vorteile
	s.popular(dg, T, 60.0); ok(s.owner[dg] == T and s.perk_n[T] == 1, "erobertes Viertel: ein Vorteil zum Aussuchen"); s.command(ich, ["perk", "team"]); s.command(ich, ["perk", "kampf"]); ok(s.perks[T] == ["team"] and s.perk_n[T] == 0, "genau einer"); ok(s.revive_t(ich) == 6.0, "Wiederbeleben 6 s")
	s.owner[d0] = -1; s.popular(d0, T, 100.0); ok(s.perk_n[T] == 0, "Startviertel zurückgeholt gibt keinen Vorteil"); s.perks[T] = ["kampf", "wagen"]; ok(is_equal_approx(s.reload_t(ich), D.WEAPONS[ich.weapon].reload * 0.8), "schneller nachladen")
	var v := s.truck_of(T); v.parts = []; var hp := v.hp; s.hurt_veh(v, 115, null); ok(absf(hp - v.hp - 100) < 0.1, "Wagen hält 15 % mehr aus")
	# Werkstatt: alles auf einmal, jedes Teil 20 % teurer, kein Schrauben
	var w := -1; var m := -1
	for i in s.city.shops.size(): if s.city.shops[i].kind == "werkstatt": w = i
	for i in s.city.shops.size(): if s.city.shops[i].kind == "markt": m = i
	for i in [w, m]: s.owner[s.city.shops[i].d] = -1
	v.pos = s.city.shops[w].pos; ich.veh = -1; ich.roof = -1; ich.pos = v.pos + Vector3(2, 0, 0); s.money[T] = 1000
	ok(s.cost(T, w, "plate", 5) == int(70 * pow(1.2, 5)), "sechste Platte %d $" % s.cost(T, w, "plate", 5)); var soll := s.cost(T, w, "plate") + s.cost(T, w, "motor", 1) + s.cost(T, w, "plate", 2); s.command(ich, ["buyall", w, ["plate", "motor", "plate"]])
	ok(v.parts.size() == 3 and s.money[T] == 1000 - soll and v.freeze <= 0, "drei Teile sofort dran für %d $" % soll)
	# Supermarkt
	v.pos = s.city.shops[m].pos; ich.pos = v.pos + Vector3(2, 0, 0); v.tubs = []; s.money[T] = 1000
	for i in 4: s.command(ich, ["buy", m, "tub:vanille"])
	ok(v.tubs.size() == 3 and s.money[T] == 1000 - 3 * 40 and s.vorrat[m] == 0, "nur 3 Kübel, je 40 $"); ok(s.cost(T, m, "waffles") == 8, "Waffeln gleich teuer")
	# Kühllaster
	var k: Veh = s.vehs.filter(func(x): return x.kind == "cool")[0]; s.jagd = false; s.time = 60.0; hp = k.hp; s.hurt_veh(k, 400, ich); ok(k.hp == hp, "vor der Jagd unverwundbar"); s.still = false
	lauf(s, 75); print("   Kühllaster ", k.pos, " Marktplatz ", City.center(4), " in ", D.DIST[City.dist_at(k.pos)]); ok(s.jagd and k.pos.distance_to(s.city.start_cool.pos) < 15, "Kühllaster steht am Marktplatz (%d m weg bei %d s)" % [k.pos.distance_to(s.city.start_cool.pos), s.time]); k.hp = k.maxhp; s.hurt_veh(k, 400, ich); ok(s.ground.filter(func(g): return g.k.begins_with("tub:")).size() >= 6, "6 Kübel fallen raus")
	ok(s.vorrat[m] >= 1, "Supermarkt füllt nach: %d" % s.vorrat[m])
	print("FERTIG, Fehler: ", bad); quit(1 if bad else 0)
