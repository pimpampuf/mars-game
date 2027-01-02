extends SceneTree
# Helfen die eigenen Bots einem Menschen? Schmerzmittel geben, wiederbeleben, rufen. Und: Bleiben fremde Bots ohne Sicht ahnungslos?
func _init() -> void:
	seed(5); var s := Sim.new(); s.start(5, [{"peer": 1, "name": "A", "team": 0}], 1); var dt := 1.0 / 30; var me: Chr = s.chrs[0]; var say := {}; var gabe := 0; var rev := 0; var tot := -1.0; var dauer := []; var wut := 0.0
	while s.time < 240:
		if me.alive:
			me.mv = Vector3(sin(s.time * 0.2), 0, cos(s.time * 0.2)) if fmod(s.time, 20) < 8 else Vector3.ZERO
			if int(s.time) % 40 == 20 and me.hp > 40: me.items = []; me.hp = 30; me.hit_t = 5
			if int(s.time) % 60 == 55: s.die(me, null, "car"); tot = s.time
		s.tick(dt)
		for e in s.events:
			if e[0] == "say": say[e[2]] = say.get(e[2], 0) + 1
			if e[0] == "drop" and e[2] == "pills": gabe += 1
			if e[0] == "revive" and e[1] == me.id: rev += 1; dauer.append(snappedf(s.time - tot, 0.1))
			if e[0] == "drop" and e[2] == "pills" and me.alive: wut = s.ground[-1].pos.distance_to(me.pos)
		s.events.clear()
	print("MATE gaben %d (Abstand %.1f) wiederbelebt %d nach %s Rufe %s" % [gabe, wut, rev, dauer, say])
	# Ein Mensch steht still hinter einem Bot, 14 m weg: Der darf ihn nicht bemerken. Davor schon
	var ok := [0, 0]
	for v in 2:
		for k in 12:
			var z := Sim.new(); z.start(20 + k, [{"peer": 1, "name": "A", "team": 0}], 1, false); z.time = 300.0; z.t10 = 0
			var p: Vector3 = Vector3.INF; var q := Vector3.INF
			var nr: int = k
			for sp in z.city.spots:
				if z.city.node_dist(sp.p) < 20 or z.vehs.any(func(u): return u.pos.distance_to(sp.p) < 30): continue
				q = sp.p + D.fwd(sp.yaw) * 14.0
				if z.city.sees(sp.p + Vector3.UP, q + Vector3.UP) and z.is_free(q, 0.5): p = sp.p; nr -= 1
				if nr < 0: break
			var c: Chr = z.chrs[5]; var h: Chr = z.chrs[0]; c.pos = p; h.pos = q; c.yaw = D.yaw_of(q - p) + (PI if v == 0 else 0.0); var b := Bots.B.new(); z.bots.kopf.charakter(c, b); b.neu = false; c.bot = b
			for i in 8: z.time += 0.3; z.bots._look(c, b); if v == 0: c.yaw = D.yaw_of(q - p) + PI
			ok[v] += int(b.tgt == h.id)
	print("BLICK bemerkt von hinten %d von 12, von vorn %d von 12" % ok); quit()
