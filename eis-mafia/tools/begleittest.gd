extends SceneTree
# Ein Mensch läuft zu Fuß los, seine Bots sollen mitkommen. Danach: Team ohne Auffüllen
func _init() -> void:
	seed(3); var s := Sim.new(); s.start(3, [{"peer": 1, "name": "A", "team": 0}], 1); var dt := 1.0 / 30; var me: Chr = s.chrs[0]; var near := 0; var n := 0; var modes := {}; var i := 0
	var v := s.truck_of(0)
	while s.time < 110:
		if s.time < 8: me.mv = Vector3.ZERO
		else:
			var ziel: Vector3 = s.city.spots.filter(func(z): return z.d == 0)[int(s.time / 25) * 7 % 40].p; var w := s.city.walk_path(me.pos, ziel); me.mv = (w[mini(1, w.size() - 1)] - me.pos).normalized() if w.size() and me.pos.distance_to(ziel) > 3 else Vector3.ZERO
			if s.time > 14 and int(s.time * 30) % 15 == 0:
				for c in s.chrs: if c.team == 0 and c != me: n += 1; near += int(c.pos.distance_to(me.pos) < 22); var k: String = c.bot.job if c.veh < 0 else "sitzt %d" % c.seat; modes[k] = modes.get(k, 0) + 1
		me.alive = true; me.hp = 100; s.tick(dt); s.events.clear(); i += 1
	print("BEGLEITUNG nah %d von %d  %s" % [near, n, modes])
	s = Sim.new(); s.start(4, [{"peer": 1, "name": "A", "team": 2}, {"peer": 7, "name": "B", "team": 2}], 1, false); print("OHNE AUFFÜLLEN ", range(D.N).map(func(t): return s.alive_n(t)), " ", s.chrs.filter(func(c): return c.team == 2).map(func(c): return c.name))
	for k in 30 * 300: s.tick(dt); s.events.clear()
	print("läuft bis ", int(s.time), " raus ", s.out, " Wagen 2 ", s.truck_of(2).pos.snapped(Vector3.ONE) if s.truck_of(2) else null); quit()
