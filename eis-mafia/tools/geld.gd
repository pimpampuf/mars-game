extends SceneTree
# Woher kommt das Geld, wohin geht es, je 2 Minuten
func _init() -> void:
	var sd := int(OS.get_cmdline_user_args()[0]); seed(sd); var s := Sim.new(); s.start(sd, [], 1); News.begin(s, OS.get_environment("SCHLAGZEILE")); var dt := 1.0 / 30.0; var w := {}
	while s.time < 40 * 60 and s.winner < 0:
		var alt := s.money.duplicate(); var o10 := s.t10; s.tick(dt); var b := int(s.time / 240)
		if not w.has(b): w[b] = {"kunden": 0, "viertel": 0, "kills": 0, "wagen": 0, "sonst": 0, "aus": 0, "rest": 0, "n": 0}
		var kinds := s.events.map(func(e): return e[0])
		for t in D.N:
			if s.out[t]: continue
			var d: int = s.money[t] - alt[t]
			if s.t10 < o10: var i := s.districts(t) * D.INCOME; w[b].viertel += i; d -= i
			if d < 0: w[b].aus -= d
			elif d > 0:
				if kinds.has("boom"): w[b].wagen += d
				elif kinds.has("die"): w[b].kills += d
				elif kinds.has("serve") or kinds.has("omapay"): w[b].kunden += d
				else: w[b].sonst += d
		if int(s.time) != int(s.time - dt):
			for t in D.N: if not s.out[t]: w[b].rest += s.money[t]; w[b].n += 1
		s.events.clear()
	for b in w: print("G %d %d %s" % [sd, b, JSON.stringify(w[b])])
	quit()
