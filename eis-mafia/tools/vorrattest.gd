extends SceneTree
# Vorräte und Taschen nachrechnen: godot --headless --path . -s tools/vorrattest.gd
var err := 0
func ok(b: bool, t: String) -> void: print("ok     " if b else "FEHLER ", t); err += 0 if b else 1
func _init() -> void:
	seed(1); var s := Sim.new(); s.start(1, [], 1); var c: Chr = s.chrs[0]; var v: Veh = s.truck_of(0); var mk := 0
	for i in s.city.shops.size(): if s.city.shops[i].kind == "markt": mk = i; break
	ok(v.waffles == 8 and v.cups == 8 and v.tubs.all(func(q): return q.n == 6), "Start: %d Waffeln, %d Becher, Kübel %s" % [v.waffles, v.cups, v.tubs])
	# Einkaufen
	c.pos = s.city.shops[mk].pos; v.pos = c.pos; s.money[0] = 1000
	for i in 3: s.buy(c, mk, "waffles")
	ok(v.waffles == D.BASE_MAX and s.money[0] == 1000 - 2 * s.cost(0, mk, "waffles"), "Waffeln höchstens %d, dritte Packung nicht bezahlt: %d $" % [v.waffles, s.money[0]])
	s.buy(c, mk, "tub:vanille"); ok(v.tubs[-1].n == 6, "gekaufter Kübel hat 6")
	# Verkaufen leert Kübel, die eigene Signature nicht
	s.enter(c, v, 1); v.sell = {"left": 0, "next": 1e9, "stop": v.pos}; var f: String = v.tubs[0].f; v.tubs = [{"f": f, "n": D.TUB_N}]; v.cups = 20
	var sv := func(x: String, cupp: int) -> void: s.cust = [{"id": 900, "veh": v.id, "st": 1, "t": 0.0, "want": [x, cupp, false], "odd": "", "more": 0, "p": c.pos, "q": 0}]; c.cool = 0; s.serve(c, x, cupp, false)
	for i in 5: sv.call(f, 1)
	ok(v.tubs.size() == 1 and v.tubs[0].n == 1, "nach 5 Kugeln noch %s" % [v.tubs]); sv.call(f, 1); ok(v.tubs.is_empty(), "nach 6 leer")
	for i in 14: sv.call(v.sig, 1)
	ok(v.sig == D.FAMS[0] and v.cups == 0, "eigene Signature bleibt, Becher %d" % v.cups); ok(s.events.any(func(e): return e[0] == "msgt" and "Becher sind alle" in e[2]) and s.events.any(func(e): return e[0] == "msgt" and "Nur noch 3 Becher" in e[2]), "Warnungen kommen")
	v.waffles = 0; s.time = 200.0; s.stops = []; ok("Waffeln und Becher" in s.sell_block(v), "ohne Waffeln und Becher: " + s.sell_block(v)); v.waffles = 10
	# Fremde Signature wird leer
	v.sig = D.FAMS[3]; s._foreign_sig(v); ok(v.sig == "" and v.tubs[-1] == {"f": D.FAMS[3], "n": 6}, "fremde Signature ist ein normaler Kübel"); v.tubs = []
	c.carry = {"k": "tub", "a": D.FAMS[3], "n": 6}; s._act_done(c, {"k": "loadtub", "a": v.id}); ok(v.sig == "" and v.tubs.size() == 1, "geklaute Signature eingeladen: %s" % [v.tubs])
	for i in 6: sv.call(D.FAMS[3], 0)
	ok(v.tubs.is_empty(), "geklaute Signature nach 6 leer")
	c.carry = {"k": "tub", "a": D.FAMS[0], "n": 6}; s._act_done(c, {"k": "loadtub", "a": v.id}); ok(v.sig == D.FAMS[0], "eigene kommt zurück an ihren Platz")
	# Taschen
	c.items = []; s._give(c, "medkit", 1, c.pos); s._give(c, "pills", 7, c.pos); s._give(c, "defi", 1, c.pos)
	ok(c.pockets() == [["medkit", 1], ["pills", 5], ["pills", 2], ["defi", 1]], "Stapel %s" % [c.pockets()]); ok(c.can_hold("pills") and not c.can_hold("medkit"), "voll, nur noch Schmerzmittel passen")
	var g0 := s.ground.size(); s._give(c, "pills", 5, c.pos); ok(c.pockets()[2][1] == 5 and s.ground.size() == g0 + 1 and s.ground[-1].n == 2, "Rest liegt am Boden: %s" % s.take_name(s.ground[-1])); ok(not c.can_hold("pills"), "Taschen ganz voll")
	s.leave(c); c.hp = 30; s.use_item(c, 1); ok(c.act.get("k") == "pills", "Taste 2 nimmt Schmerzmittel"); s._act_done(c, c.act); c.act = {}; ok(c.hp == 55 and c.pockets()[1] == ["pills", 5] and c.pockets()[2] == ["pills", 4], "eins weg, Leben %d: %s" % [c.hp, c.pockets()])
	s.ground = []; c.weapon = "pistol"; c.bombs = 0; s.die(c, null, "x"); ok(s.ground.map(func(g): return [g.k, g.n]) == [["medkit", 1], ["pills", 5], ["pills", 4], ["defi", 1]], "beim Tod liegen die Stapel da"); ok(c.items.is_empty(), "Taschen leer")
	print("FERTIG Fehler: ", err); quit(1 if err else 0)
