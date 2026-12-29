extends SceneTree
# Prüft Klettern, Ducken, Rolle: godot --headless --path . -s tools/bewegtest.gd -- [Startzahl]
func _init() -> void:
	var a := OS.get_cmdline_user_args(); var sd := int(a[0]) if a.size() else 1; seed(sd); var s := Sim.new(); s.start(sd, [], 1); s.my_peer = 0; var c := s.city; var bad := 0; var ups := {}; var tries := 0; var lagin := 0; var inwall := 0; var high := 0; var t0 := Time.get_ticks_usec(); var steps := 0
	var ch := Chr.new(); ch.id = 0; ch.team = 0; ch.name = "T"; s.chrs[0].alive = false; s.chrs[0] = ch
	for i in range(1, s.chrs.size()): s.chrs[i].alive = false; s.chrs[i].pos = Vector3(180, 0, 180)
	for n in 2500:
		var i := randi() % c.bx.size()
		if not c.on[i] or c.y1[i] < 0.55 or c.y1[i] > 2.6 or c.y0[i] > 0.5: continue
		var ang := randf() * TAU; var from := Vector3(c.bx[i], 0, c.bz[i]) + Vector3(cos(ang), 0, sin(ang)) * (maxf(c.hx[i], c.hz[i]) + 1.4)
		if c.push(from, 0.4, 0, 1.8).distance_to(from) > 0.01 or c.in_lager(from) >= 0 or from.length() > City.R - 2: continue
		tries += 1; ch.pos = from; ch.vel = Vector3.ZERO; ch.roof = -1; ch.climb = 0; ch.grounded = true; ch.mv = (Vector3(c.bx[i], 0, c.bz[i]) - from).normalized(); ch.yaw = D.yaw_of(ch.mv); ch.sprint = randf() < 0.5; ch.duck = false; ch.air = 0; var did := false; var was := from
		for f in 90:
			ch.jump = f % 12 == 5; ch.step(1 / 60.0, s); steps += 1
			if ch.climb > 0: did = true
			if ch.pos.distance_to(was) > 0.6: bad += 1; print("SPRUNG ", was, ch.pos)
			was = ch.pos
			if ch.climb <= 0:
				var w := c.push(ch.pos, 0.3, ch.pos.y, 1.8, 0.5)
				if w.distance_to(ch.pos) > 0.12: inwall += 1; if inwall < 6: print("IN WAND ", ch.pos, " ", w, " Kasten ", i, " h ", c.y1[i])
			if c.in_lager(ch.pos) >= 0: lagin += 1; print("IM LAGER ", ch.pos); break
			if ch.pos.y > 3.4: high += 1
		if did: var k := snappedf(c.y1[i], 0.2); ups[k] = ups.get(k, 0) + 1
	print("Versuche ", tries, " geklettert nach Höhe ", ups, " Sprünge ", bad, " in Wand ", inwall, " ins Lager ", lagin, " sehr hoch ", high, " µs je Schritt %.1f" % (float(Time.get_ticks_usec() - t0) / maxi(1, steps)))
	# Ducken macht kleiner
	var h := Chr.new(); h.id = 1; h.team = 1; s.chrs[1] = h; var o := Vector3(0, 0, 0); for q in c.spots: if c.push(q.p, 3.0, 0, 2).distance_to(q.p) < 0.01: o = q.p; break
	h.pos = o; ch.pos = o + Vector3(2.0, 0, 0); ch.veh = -1; ch.roof = -1; var r := []
	for d in [false, true]: h.duck = d; for y in [0.7, 1.25, 1.75]: r.append(s.trace(ch.pos + Vector3(0, y, 0), Vector3(-1, 0, 0), 4.0, ch).has("c"))
	print("Treffer stehend/geduckt ", r, " erwartet [true, true, true, true, true, false]"); quit()
