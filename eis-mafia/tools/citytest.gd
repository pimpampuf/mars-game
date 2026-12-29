extends SceneTree
# Prüft die Stadt: godot --headless --path . -s tools/citytest.gd
func _init() -> void:
	var t0 := Time.get_ticks_msec(); var c := City.new(); print("Aufbau %d ms, Kästen %d, Häuser %d, Teile %d, Straßen %d (%.0f m), Fundorte %d, Läden %d" % [Time.get_ticks_msec() - t0, c.bx.size(), c.houses.size(), c.props.size(), c.roads.size(), c.roads.reduce(func(a, r): return a + r.len, 0.0), c.loot.size(), c.shops.size()])
	var bad := 0
	for h in c.houses:
		for x in [-1, 0, 1]: for z in [-1, 0, 1]: if c.road_dist(City.loc(h[0], h[1], x * h[2].x, z * h[2].y)) < 7.5: bad += 1
	print("Häuser auf Straßen: ", bad); var o := City.center(4)
	for q in c.shops: var w := c.walk_path(o, q.pos); if w.is_empty() or w[-1].distance_to(q.pos) > 2.5: print("FEHLER Laden nicht erreichbar ", q)
	for t in D.N:
		var L: Dictionary = c.lager[t]; var w := c.walk_path(o, L.door); if w.is_empty() or w[-1].distance_to(L.door) > 2.5: print("FEHLER Lagertür ", t)
		c.set_gate(t, true); for k in ["fridge", "safe", "rack", "in", "bench"]: w = c.walk_path(L.door, L[k]); if w.is_empty() or w[-1].distance_to(L[k]) > 2.4: print("FEHLER Lager ", t, " ", k, " ", w[-1].distance_to(L[k]) if w.size() else -1)
		c.set_gate(t, false); w = c.walk_path(o, L.in); if w.size() and c.in_lager(w[-1]) >= 0: print("FEHLER Lager offen ", t)
	for e in c.roads:
		for i in range(1, e.pts.size()): for off in [-2.6, 0.0, 2.6]:
			var d: Vector3 = (e.pts[i] - e.pts[i - 1]).normalized(); var p: Vector3 = e.pts[i] + Vector3(-d.z, 0, d.x) * off
			for z in [-2.2, 0.0, 2.2]: var q: Vector3 = p + d * z; if c.push(q, 1.28, 0, 2, 0.6).distance_to(q) > 0.01: print("FEHLER Straße eng ", q)
	print("Plätze je Viertel ", range(9).map(func(d): return c.spots.filter(func(q): return q.d == d).size()), " Fundorte ", range(9).map(func(d): return c.loot.filter(func(q): return City.dist_at(q.pos) == d).size()), " Häuser ", range(9).map(func(d): return c.houses.filter(func(q): return City.dist_at(q[0]) == d).size()))
	print("Ersatzwagen ", c.spares.size(), " Autos ", c.parked.size(), " Mitte ", range(9).map(func(d): return City.dist_at(City.center(d)))); t0 = Time.get_ticks_usec()
	for i in 300: var a: Dictionary = c.spots[(i * 37) % c.spots.size()]; var b: Dictionary = c.spots[(i * 91) % c.spots.size()]; var w := c.road_path(a.p, b.p); if w[0].distance_to(a.p) > 6 or w[-1].distance_to(b.p) > 6: print("FEHLER Weg ", a.p, b.p)
	print("Weg %.2f ms" % ((Time.get_ticks_usec() - t0) / 300000.0)); quit()
