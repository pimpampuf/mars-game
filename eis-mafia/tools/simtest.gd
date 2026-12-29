extends SceneTree
# Spielt ganze Runden nur mit Bots: godot --headless --path . -s tools/simtest.gd -- <seed> <minuten>
func _init() -> void:
	var a := OS.get_cmdline_user_args(); var sd := int(a[0]) if a.size() else 1; var mins := float(a[1]) if a.size() > 1 else 5.0
	seed(sd); var s := Sim.new(); s.start(sd, [], 1); var dt := 1.0 / 30.0; var t0 := Time.get_ticks_msec(); var worst := 0
	var last := [[[], 0], [[], 0], [[], 0], [[], 0]]; var n := 0; var cnt := {}; var flap := {}
	while s.time < mins * 60 and s.winner < 0:
		var u := Time.get_ticks_usec(); s.tick(dt); worst = maxi(worst, Time.get_ticks_usec() - u); n += 1
		for e in s.events:
			cnt[e[0]] = cnt.get(e[0], 0) + 1
			if e[0] == "enter" and s.chrs[e[1]].team < 4 and s.chrs[e[1]].bot: var fk := "%s Platz %d Ziel %s" % [s.chrs[e[1]].bot.mode, e[3], s.bots.teams[s.chrs[e[1]].team].goal]; flap[fk] = flap.get(fk, 0) + 1; if a.size() > 2 and flap[fk] > 100 and flap[fk] < 108: print("FLAP ", s.time, " ", e, " ", fk, " tgt ", s.chrs[e[1]].bot.tgt, " sell ", s.vehs[e[2]].sell, " tot ", s.bots.dead_mates(s.chrs[e[1]].team).map(func(m): return [m.id, m.pos.snapped(Vector3.ONE), m.held_by, m.in_veh]), " ", s.vehs[e[2]].pos, " q ", s.bots.teams[s.chrs[e[1]].team].tgt)
			if e[0] in ["take", "out", "win", "steal", "police", "broken", "trap", "lost", "revive", "wipe"]: print("%5.1f min  " % (s.time / 60), e, " ", s.chrs[e[1]].pos.snapped(Vector3.ONE) if e[0] in ["die","revive"] else "", " ", s.bots.teams[s.chrs[e[1]].team].goal if e[0]=="die" and s.chrs[e[1]].team<4 else "")
		if n % 150 == 0:
			for t in 4:
				var v = s.truck_of(t); var k := [v.pos.snapped(Vector3.ONE * 3) if v else Vector3.ZERO, s.alive_n(t), v.sell.size() if v else 0]
				if not s.out[t] and k == last[t][0] and s.alive_n(t) > 0: last[t][1] += 5
				else: last[t] = [k, 0]
				if last[t][1] in [150, 151, 155] or last[t][1] % 300 == 200:
					print("HÄNGT %.1f min t%d " % [s.time / 60, t], s.bots.teams[t].goal, " tgt ", s.bots.teams[t].tgt, " wagen ", [v.id, v.pos.snapped(Vector3.ONE), v.hp, v.freeze, v.seats] if v else null)
					for c in s.chrs: if c.team == t: print("     ", c.id, " ", c.alive, c.pos.snapped(Vector3.ONE * 0.1), " veh ", c.veh, "/", c.seat, " roof ", c.roof, " ", c.bot.mode, " ziel ", c.bot.goal.snapped(Vector3.ONE * 0.1), c.bot.a, " act ", c.act.get("k", ""), " in ", c.in_veh, " held ", c.held_by, " carry ", c.carry, " tgt ", c.bot.tgt)
		s.events.clear()
		if n % int(300 / dt) == 0:
			print("%4.0f min owner %s money %s alive %s parts %s hp %s goals %s" % [s.time / 60, s.owner, s.money, range(4).map(func(t): return s.alive_n(t)), range(4).map(func(t): var v = s.truck_of(t); return v.parts.size() if v else -1), range(4).map(func(t): var v = s.truck_of(t); return int(v.hp) if v else -1), range(4).map(func(t): return s.bots.teams[t].goal)])
	if a.size() > 2:
		for c in s.chrs: if c.bot: print("  ", c.id, " t", c.team, " ", c.alive, " ", c.pos.snapped(Vector3.ONE), " veh ", c.veh, "/", c.seat, " roof ", c.roof, " ", c.bot.mode, " ziel ", c.bot.goal.snapped(Vector3.ONE), " ", c.bot.a, " act ", c.act.get("k", ""), " carry ", c.carry, " in ", c.in_veh, " held ", c.held_by, " tgt ", c.bot.tgt)
	print("ENDE %.1f min Sieger %d  %s  %s" % [s.time / 60, s.winner, s.stats, cnt]); print("Einsteigen: ", flap); print("Rechenzeit je Takt %.2f ms, schlimmster %.1f ms" % [float(Time.get_ticks_msec() - t0) / n, worst / 1000.0])
	quit()
