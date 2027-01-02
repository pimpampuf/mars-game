extends SceneTree
# Misst Bot-Runden: Verkäufe, Geldquellen, Bezirke, Tote je 2-Minuten-Fenster
func _init() -> void:
	var sd := int(OS.get_cmdline_user_args()[0]); seed(sd); var s := Sim.new(); s.start(sd, [], 1); News.begin(s, OS.get_environment("SCHLAGZEILE")); var dt := 1.0 / 30.0
	var w := {}; var outs := []; var how := ""; var wt := {}; var last := -1
	while s.time < 45 * 60 and s.winner < 0:
		s.tick(dt); var b := int(s.time / 120)
		if not w.has(b): w[b] = {"serve": 0, "die": 0, "take": 0, "lost": 0, "buy": 0, "sellt": 0.0, "wagt": 0.0}
		for e in s.events:
			if w[b].has(e[0]): w[b][e[0]] += 1
			if e[0] == "out": outs.append([snappedf(s.time / 60, 0.1), e[1], "bezirke", s.districts(e[1])])
			if e[0] == "win": how = "9 Viertel" if s.districts(e[1]) == 9 else "letzter uebrig"
		for v in s.vehs:
			if v.kind == "truck" and v.team >= 0 and v.team < D.N and not v.dead and not s.out[v.team]:
				w[b].wagt += dt; if not v.sell.is_empty(): w[b].sellt += dt
		s.events.clear()
	print("RUNDE %d ende %.1f sieger %d %s viertel %d geld %d alle_owner %s money %s" % [sd, s.time / 60, s.winner, how, s.districts(s.winner) if s.winner >= 0 and s.winner < 8 else -1, s.money[s.winner], s.owner, s.money])
	print("  raus ", outs)
	for b in w: print("  %2d-%2d min verkauft %d tot %d uebernommen %d verloren %d gekauft %d verkaufszeit %.0f%%" % [b * 2, b * 2 + 2, w[b].serve, w[b].die, w[b].take, w[b].lost, w[b].buy, 100.0 * w[b].sellt / maxf(1, w[b].wagt)])
	quit()
