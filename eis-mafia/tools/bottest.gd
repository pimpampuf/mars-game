extends SceneTree
# Misst, wie menschlich sich Bots verhalten: godot --headless --path . -s tools/bottest.gd -- <seed> <minuten>
# Schaut nur auf das, was man im Spiel sieht, deshalb lässt sich alt gegen neu vergleichen.
func _init() -> void:
	var a := OS.get_cmdline_user_args(); var sd := int(a[0]); var mins := float(a[1]) if a.size() > 1 else 30.0; seed(sd); var s := Sim.new(); s.start(sd, [], int(a[2]) if a.size() > 2 else 1); News.begin(s, OS.get_environment("SCHLAGZEILE")); var dt := 1.0 / 30.0; var n := 0
	var w := {"ziele": 0, "durch_wagen": 0, "im_ruecken": 0, "schuesse": 0, "treffer": 0, "kampf_s": 0.0, "steht_s": 0.0, "rolle": 0, "sprung": 0, "ducken_s": 0.0, "drehung_max": 0.0, "verkauft_ab4": 0, "haengt": 0, "allein_tot": 0, "tot": 0, "beraubt": 0, "blind_schuss": 0}
	var tg := {}; var yw := {}; var noise := {}; var quit_ := []; var lost := {}; var st := {}; var roll := {}; var jmp := {}; var rt := {}; var react := []; var still := {}; var outs := []; var per := {}; var cnt := {}; var maxus := 0; var wo := {}; var ziel := {}; var zl := {}; var t0 := Time.get_ticks_msec()
	while s.time < mins * 60 and s.winner < 0:
		var u := Time.get_ticks_usec(); s.tick(dt); maxus = maxi(maxus, Time.get_ticks_usec() - u); n += 1
		for e in s.events:
			cnt[e[0]] = cnt.get(e[0], 0) + 1
			match e[0]:
				"shot":
					w.schuesse += 1; noise[e[1]] = s.time; per[e[1]] = per.get(e[1], [0, 0]); per[e[1]][0] += 1
					if rt.has(e[1]): react.append(s.time - rt[e[1]]); rt.erase(e[1])
				"hit": if e[2] >= 0: noise[e[2]] = s.time; per[e[2]] = per.get(e[2], [0, 0]); per[e[2]][1] += 1; w.treffer += 1
				"die":
					var c: Chr = s.chrs[e[1]]
					if c.team < D.N:
						w.tot += 1
						if not s.chrs.any(func(m): return m.team == c.team and m != c and m.alive and m.pos.distance_to(c.pos) < 40): w.allein_tot += 1
				"serve": if s.time > 240: w.verkauft_ab4 += 1
				"grab", "boarded": w.beraubt += 1
				"out": outs.append(snappedf(s.time / 60, 0.1))
		for t in D.N: var g: String = s.bots.teams[t].goal; if g != zl.get(t, ""): zl[t] = g; ziel[g] = ziel.get(g, 0) + 1
		s.events.clear()
		for c in s.chrs:
			if c.team >= D.N or not c.alive or c.bot == null: continue
			var b = c.bot; var old: int = tg.get(c.id, -1)
			if b.tgt != old:
				if b.tgt >= 0:
					var e: Chr = s.chrs[b.tgt]; w.ziele += 1; rt[c.id] = s.time
					if c.veh < 0 and s.box_of(c) < 0 and s.box_of(e) < 0 and not s.free_line(c.eye(), e.body(), [c.roof, e.roof, e.veh]): w.durch_wagen += 1
					if c.veh < 0 and absf(angle_difference(yw.get(c.id, c.yaw), D.yaw_of(e.pos - c.pos))) > 1.75 and s.time - noise.get(e.id, -99.0) > 4 and c.hit_t > 4 and e.pos.distance_to(c.pos) > 9: w.im_ruecken += 1
				tg[c.id] = b.tgt
			var tu := absf(angle_difference(yw.get(c.id, c.yaw), c.yaw)) / dt
			if c.veh < 0: w.drehung_max = maxf(w.drehung_max, tu)
			yw[c.id] = c.yaw
			if c.veh < 0 and b.tgt >= 0:
				w.kampf_s += dt; if c.vel.length() < 0.6: w.steht_s += dt
				if c.duck: w.ducken_s += dt
			if c.roll > 0 and not roll.get(c.id, false): w.rolle += 1
			if c.vel.y > 4 and not jmp.get(c.id, false): w.sprung += 1
			jmp[c.id] = c.vel.y > 4; roll[c.id] = c.roll > 0
			var q: Array = still.get(c.id, [c.pos, 0.0])
			if c.pos.distance_to(q[0]) < 1.0 and c.veh < 0 and c.act.is_empty() and b.tgt < 0: q[1] += dt
			else: q = [c.pos, 0.0]
			if q[1] > 12.0: w.haengt += 1; q[1] = 0.0; var hk := "%s/%s ziel %s%s" % [b.mode, b.job, s.bots.teams[c.team].goal, "" if c.roof < 0 else " im Wagen" if c.inside() else " Dach"]; wo[hk] = wo.get(hk, 0) + 1
			still[c.id] = q
	react.sort(); var rates := []
	for k in per: if per[k][0] >= 25: rates.append(snappedf(float(per[k][1]) / per[k][0], 0.01))
	rates.sort()
	for k in w: if w[k] is float: w[k] = snappedf(w[k], 0.1)
	print("B %d ende %.1f raus %s notfall %d ms %.2f max %.0f | %s" % [sd, s.time / 60, outs, s.notfall, float(Time.get_ticks_msec() - t0) / n, maxus / 1000.0, JSON.stringify(w)])
	if react.size(): print("  reaktion 10/50/90 %% %.2f %.2f %.2f  trefferquoten %s  %s" % [react[react.size() / 10], react[react.size() / 2], react[react.size() * 9 / 10], rates, {"stats": s.stats}])
	print("  haengt ", wo, "\n  ziele ", ziel, " gebrochen ", cnt.get("broken", 0), " alarm ", cnt.get("alarm", 0)); quit()
