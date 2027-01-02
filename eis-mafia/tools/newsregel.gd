extends SceneTree
# Prüft die Regeln der Schlagzeilen ohne Bild: godot --headless --path . -s tools/newsregel.gd
var err := 0
func ok(b: bool, t: String) -> void: print("ok     " if b else "FEHLER ", t); err += 0 if b else 1
func neu(n: String) -> Sim: var s := Sim.new(); s.start(5, [], 1); s.still = true; News.begin(s, n); return s
func _init() -> void:
	seed(5); var last := ""; var dop := false; var da := {}
	for i in 200: var n := News.pick("zufall", last); dop = dop or n == last; last = n; da[n] = true
	ok(not dop and da.size() == 5, "nie zweimal dieselbe, alle fünf kommen vor"); ok(News.pick("aus", "gold") == "" and News.pick("gold", "gold") == "gold", "aus und feste Wahl")
	var s := neu("hitze"); var v: Veh = s.truck_of(0); v.tubs = [{"f": "vanille", "n": 6}, {"f": "schoko", "n": 2}]; s.chrs[0].carry = {"k": "tub", "a": "vanille", "n": 1}; s.drop("tub:vanille", v.pos, 1, 0.0); var lg: int = s.lager[0].tubs.size()
	for i in 30 * 21: s.tick(1 / 30.0)
	ok(v.tubs.size() == 1 and v.tubs[0].n == 4, "nach 20 s fehlen zwei Kugeln %s" % [v.tubs]); ok(s.chrs[0].carry.is_empty() and not s.ground.any(func(g): return g.k == "tub:vanille" and g.n <= 0), "getragener und liegender Kübel geschmolzen")
	for i in 30 * 41: s.tick(1 / 30.0)
	ok(v.tubs.is_empty() and lg > 0 and s.lager[0].tubs.is_empty() and v.sig != "", "nach 1 Minute alles leer, Signature bleibt"); var mk := s.city.shops.map(func(q): return q.kind).find("markt"); ok(s.cost(0, mk, "tub:vanille") <= D.price("tub:vanille") * 0.75, "Kübel billiger: %d $" % s.cost(0, mk, "tub:vanille"))
	s = neu("gold"); var g: Veh = s.vehs[s.gold]; ok(g.gold and g.kind == "truck" and g.team < 0 and News.gold_team(s) == -1 and s.vehs.filter(func(x): return x.gold).size() == 1, "genau ein goldener Ersatzwagen"); g.team = 3; ok(News.gold_team(s) == 3, "Besitzer sichtbar")
	s = neu("kopf"); s.time = 100.0; var h := s.jagdteam; var o := (h + 1) % 8; var a: Chr = s.chrs.filter(func(c): return c.team == o)[0]; var l := s.chrs.filter(func(c): return c.team == h)
	s.money[h] = 0; var m0: int = s.money[o]; s.die(l[0], a, "x"); ok(s.money[o] - m0 >= News.PRAEMIE, "Kopfgeld gezahlt: %d $" % (s.money[o] - m0))
	var b: Chr = s.chrs.filter(func(c): return c.team == (h + 2) % 8)[0]; s.money[b.team] = 0; m0 = s.money[o]; s.die(b, a, "x"); var norm: int = s.money[o] - m0; ok(norm < News.PRAEMIE + D.KILL_CUT * 100, "andere Teams ohne Kopfgeld: %d $" % norm)
	var w := (h + 3) % 8; for d in 9: if s.owner[d] < 0: s.owner[d] = w
	News.second(s); ok(s.jagdteam == w, "Kopfgeld wandert zum Team mit den meisten Vierteln")
	# Bremsweg und Kurve im Schnee gegen normal
	var weg := []
	for n in ["", "schnee"]:
		s = neu(n); v = s.truck_of(0); var c: Chr = s.chrs[0]; c.veh = v.id; c.seat = 0; v.seats[0] = c.id; c.bot = null if c.bot else c.bot; var q: Dictionary = s.city.spots.filter(func(z): return s.city.node_dist(z.p) > 30)[0]; v.pos = q.p; v.yaw = q.yaw; v.vel = Vector2(-sin(q.yaw), -cos(q.yaw)) * 14.0
		var p := v.pos; for i in 90: c.thr = -1.0 if v.vel.dot(Vector2(-sin(v.yaw), -cos(v.yaw))) > 0.5 else 0.0; s.tick(1 / 30.0)
		weg.append(v.pos.distance_to(p))
	ok(weg[1] > weg[0] * 1.4, "Bremsweg im Schnee länger: %.1f m statt %.1f m" % [weg[1], weg[0]]); print("Fehler: ", err); quit()
