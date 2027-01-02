extends SceneTree
# Neue gegen alte Bots in derselben Runde: godot --headless --path . -s tools/turnier.gd -- <seed> <minuten> [Schwierigkeit]
# Braucht die alte Fassung als scripts/bots_alt.gd (class_name BotsAlt, mit var nur wie in bots.gd)
func _init() -> void:
	var a := OS.get_cmdline_user_args(); var sd := int(a[0]); seed(sd); var s := Sim.new(); s.start(sd, [], int(a[2]) if a.size() > 2 else 1); News.begin(s, OS.get_environment("SCHLAGZEILE")); var dt := 1.0 / 30.0
	var neu: Array = range(D.N).filter(func(t): return (t / 2 + t + sd) % 2 == 0); var alt: Array = range(D.N).filter(func(t): return not neu.has(t)); s.bots.nur = neu
	var b := BotsAlt.new(); b.s = s; b.nur = alt; var k := [0, 0]; var raus := []
	while s.time < float(a[1]) * 60 and s.winner < 0:
		b.tick(dt); s.tick(dt)
		for e in s.events:
			if e[0] == "die" and e[2] >= 0 and s.chrs[e[2]].team < D.N and s.chrs[e[1]].team < D.N: var n: bool = neu.has(s.chrs[e[2]].team); if n != neu.has(s.chrs[e[1]].team): k[0 if n else 1] += 1
			if e[0] == "out": raus.append("neu" if neu.has(e[1]) else "alt")
		s.events.clear()
	print("T %d %.1f min  Sieger %s  Abschüsse neu:alt %d:%d  raus %s" % [sd, s.time / 60, "neu" if neu.has(s.winner) else "alt" if s.winner >= 0 else "-", k[0], k[1], raus]); quit()
