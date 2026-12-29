extends SceneTree
# Prüft, ob irgendjemand irgendwo durchkommt. Maßstab sind die sichtbaren Modelle, nicht die Kollisionsformen.
# godot --headless --path . -s tools/kollisionstest.gd -- <Teil> [Startzahl] [Minuten]
# Teile: formen (Modelle gegen Kästen), laufen (Figuren gegen alles), fahren (Wagen gegen alles), wagen (Figur, Wagen, Figur), runde (Bots beobachten)
const BODY := 0.22          # so nah darf keine Modellfläche an die Körpermitte
var s: Sim; var c: City; var cache := {}
var hash_ := {}             # Raster 1 m -> [Punkt, Name]
func _init() -> void:
	var a := OS.get_cmdline_user_args(); var what: String = a[0] if a.size() else "formen"; var sd := int(a[1]) if a.size() > 1 else 1; var mins := float(a[2]) if a.size() > 2 else 4.0
	seed(sd); s = Sim.new(); s.start(sd, [], 1); c = s.city; _truth()
	match what:
		"formen": _formen()
		"laufen": _laufen()
		"fahren": _fahren()
		"wagen": _wagen()
		"runde": _runde(mins)
	quit()

func _nix(_a) -> void: pass
# ---- Schnitte durch die Modelle in Beinhöhe bis Kopfhöhe
func cut(n: String, sc: float, off := 0.0) -> PackedVector3Array:
	var k := "%s %.2f %.1f" % [n, sc, off]
	if cache.has(k): return cache[k]
	var o := PackedVector3Array(); var m := D.mesh(n)
	for si in m.get_surface_count():
		var ar := m.surface_get_arrays(si); var V: PackedVector3Array = ar[0]; var I: PackedInt32Array = ar[Mesh.ARRAY_INDEX]
		for t in range(0, I.size(), 3):
			var q := [V[I[t]] * sc, V[I[t + 1]] * sc, V[I[t + 2]] * sc]
			for h0 in [0.5, 0.9, 1.2, 1.6]:
				var h: float = h0 - off; var e := []
				for i in 3:
					var x: Vector3 = q[i]; var y: Vector3 = q[(i + 1) % 3]
					if (x.y < h) != (y.y < h): e.append(x.lerp(y, (h - x.y) / (y.y - x.y)))
				if e.size() == 2:
					var g := maxi(1, int(ceilf(e[0].distance_to(e[1]) / 0.15)))
					for i in g + 1: o.append(e[0].lerp(e[1], float(i) / g))
	cache[k] = o; return o
func _things() -> Array:
	var l: Array = c.props.filter(func(p): return p[1].length() < City.R + 9 and p[0] != "b_rad_rad").map(func(p): return [p[0], p[1], p[2], p[4]])
	for t in D.N: l.append(["b_lager_in", c.lager[t].pos, c.lager[t].yaw, 1.0])
	for i in c.loot.size(): l.append(["i_lootbox" if c.loot[i].rich else "i_crate", c.loot[i].pos, i * 1.7, 1.25])
	return l
func _truth() -> void:
	for p in _things():
		var seen := {}
		for v in cut(p[0], p[3]):
			var w: Vector3 = p[1] + v.rotated(Vector3.UP, p[2]); w.y = v.y; var k := Vector2i(int(floorf(w.x)), int(floorf(w.z))); var f := Vector2i(int(w.x * 14), int(w.z * 14))
			if seen.has(f): continue
			seen[f] = 1
			if not hash_.has(k): hash_[k] = []
			hash_[k].append([w, p[0]])
func _loot_there(p: Vector3) -> bool:
	for i in c.loot.size(): if absf(c.loot[i].pos.x - p.x) < 1.2 and absf(c.loot[i].pos.z - p.z) < 1.2: return s.loot[i] != ""
	return true
# steckt ein Körper am Boden in einem Modell? Gibt den Namen zurück
func inside(p: Vector3, r := BODY) -> String:
	if p.y > 0.25: return ""
	var gx := int(floorf(p.x)); var gz := int(floorf(p.z))
	for x in range(gx - 1, gx + 2):
		for z in range(gz - 1, gz + 2):
			for q in hash_.get(Vector2i(x, z), []):
				var dx: float = q[0].x - p.x; var dz: float = q[0].z - p.z
				if dx * dx + dz * dz < r * r and (not q[1].begins_with("i_") or _loot_there(p)): return q[1]
	return ""
func veh_inside(v: Veh, m := 0.25) -> String:
	var ex := v.hl + 1.0
	for x in range(int(floorf(v.pos.x - ex)), int(floorf(v.pos.x + ex)) + 1):
		for z in range(int(floorf(v.pos.z - ex)), int(floorf(v.pos.z + ex)) + 1):
			for q in hash_.get(Vector2i(x, z), []):
				var l := v.to_local(q[0])
				if absf(l.x) < v.hw - m and absf(l.z) < v.hl - m and (not q[1].begins_with("i_") or _loot_there(q[0])): return q[1]
	return ""
func in_rect(v: Veh, p: Vector3, m: float) -> bool: var l := v.to_local(p); return absf(l.x) < v.hw - m and absf(l.z) < v.hl - m
func overlap(a: Veh, b: Veh, m: float) -> bool:
	for sw in 2:
		var u := a if sw == 0 else b; var w := b if sw == 0 else a
		for x in [-1.0, 0.0, 1.0]: for z in [-1.0, -0.5, 0.0, 0.5, 1.0]:
			if in_rect(w, u.to_world(Vector3(x * (u.hw - m), 0, z * (u.hl - m))), m): return true
	return false
func _dump(t: String, d: Dictionary) -> void:
	var k := d.keys(); k.sort_custom(func(x, y): return d[x] > d[y]); print(t, " ", ", ".join(k.slice(0, 25).map(func(x): return "%s %s" % [x, d[x]])) if k.size() else " nichts")

# ================================================================ 1 Formen
func _formen() -> void:
	var by := {}; var n := {}
	for p in _things():
		var worst := 0.0; n[p[0]] = n.get(p[0], 0) + 1
		for v in cut(p[0], p[3]):
			var w: Vector3 = p[1] + v.rotated(Vector3.UP, p[2]); if w.length() > City.R - 0.4: continue
			var bd := 9.0
			for i in c._near(w, 1.5):
				if c.y1[i] <= 0.45 or c.y0[i] >= 1.8: continue
				var dx := w.x - c.bx[i]; var dz := w.z - c.bz[i]; var lx := absf(dx * c.bc[i] - dz * c.bs[i]) - c.hx[i]; var lz := absf(dx * c.bs[i] + dz * c.bc[i]) - c.hz[i]
				bd = minf(bd, Vector2(maxf(lx, 0), maxf(lz, 0)).length())
			worst = maxf(worst, bd)
		if worst > 0.18: by[p[0]] = maxf(by.get(p[0], 0.0), snappedf(worst, 0.01))
	print("FORMEN: %d Dinge, %d Sorten" % [_things().size(), n.size()]); _dump("Steht mehr als 18 cm aus der Kollisionsform heraus (Meter):", by)
	# unsichtbare Wände: Kastenrand ohne Modell in der Nähe
	var ghost := {}
	for i in c.bx.size():
		if not c.on[i] or c.y0[i] > 1.5 or c.y1[i] < 0.5: continue
		var far := 0; var tot := 0
		for x in [-1.0, -0.5, 0.0, 0.5, 1.0]: for z in [-1.0, 1.0]:
			for sw in 2:
				var q := City.loc(Vector3(c.bx[i], 0, c.bz[i]), atan2(c.bs[i], c.bc[i]), c.hx[i] * (x if sw else z), c.hz[i] * (z if sw else x)); tot += 1
				if q.length() < City.R and inside(q, 0.75) == "": far += 1
		if far > tot * 0.5: var nm := "%.1fx%.1f" % [c.hx[i] * 2, c.hz[i] * 2]; ghost[nm] = ghost.get(nm, 0) + 1
	_dump("Kästen ohne sichtbares Modell am Rand:", ghost)

# ================================================================ 2 Figuren gegen alles
func _samples(per: int) -> Array:
	var n := {}; var o := []; var l := _things(); l.shuffle()
	for p in l:
		if p[1].length() > City.R - 3 or p[0] == "b_lager_in": continue
		n[p[0]] = n.get(p[0], 0) + 1
		if n[p[0]] <= per: o.append(p)
	return o
func _laufen() -> void:
	s.vehs.clear(); for i in s.loot.size(): s.loot[i] = "cash"
	s.cust.clear(); var t: Chr = s.chrs[0]; s.chrs = [t]; s.host = false; t.peer = 1; s.tick(0.001)
	for dt: float in [1 / 60.0, 1 / 30.0]:
		for mode in ["gehen", "rennen", "rollen", "springen", "geschleudert"]:
			var tests := 0; var bad := {}; var tick_ := 0; var jump_ := {}
			for p in _samples(5):
				var ext := 0.0; for v in cut(p[0], p[3]): ext = maxf(ext, Vector2(v.x, v.z).length())
				for k in 12:
					var a := k * TAU / 12 + 0.13; var from: Vector3 = p[1] + Vector3(cos(a), 0, sin(a)) * (ext + 3.0); from.y = 0
					if from.length() > City.R - 1 or not c.clear(from, 0.45) or inside(from, 0.4) != "": continue
					tests += 1; t.pos = from; t.vel = Vector3.ZERO; t.roof = -1; t.grounded = true; t.climb = 0; t.roll = 0; t.boost = {"speed": 9.0}; t.sprint = mode != "gehen"; t.alive = true; t.veh = -1; t.jump = false
					var d: Vector3 = (p[1] - from).normalized(); t.mv = d; t.yaw = D.yaw_of(d); var hit := false
					if mode == "geschleudert": t.vel = d * 28 + Vector3(0, 6, 0); t.grounded = false
					for i in int(2.2 / dt):
						if mode == "rollen" and t.roll <= 0: t.dodge()
						if mode == "springen" and t.grounded: t.jump = true
						var o := t.pos; t.step(dt, s)
						if o.distance_to(t.pos) > t.vel.length() * dt + 0.75: jump_[p[0]] = jump_.get(p[0], 0) + 1
						var w := inside(t.pos)
						if w != "" and not hit and OS.has_environment("WO"): print("   WO ", w, " ", p[0], " Ziel lokal ", (t.pos - p[1]).rotated(Vector3.UP, -p[2]).snapped(Vector3.ONE * 0.01), " y ", t.pos.y)
						if w != "": tick_ += 1; if not hit: hit = true; bad[w] = bad.get(w, 0) + 1
			print("LAUFEN %s %d/s: %d Anläufe, %d eingedrungen, %d Takte" % [mode, roundi(1 / dt), tests, bad.values().reduce(func(x, y): return x + y, 0), tick_]); if bad.size(): _dump("   in", bad)
			if jump_.size(): _dump("   Sprünge der Position bei", jump_)

# ================================================================ 3 Wagen gegen alles
func _fahren() -> void:
	for i in s.loot.size(): s.loot[i] = "cash"
	s.cust.clear(); s.chrs.clear(); s.vehs.clear(); s.host = false; s.send_fn = _nix; s.tick(0.001)
	for kind in ["truck", "car", "moped", "cool"]:
		s.vehs.clear(); var v := Veh.new(); v.setup(kind); v.driver_peer = 1; s.vehs.append(v); if kind == "truck": v.parts = [{"t": "turbo", "s": 0, "hp": 9}, {"t": "motor", "s": 0, "hp": 9}, {"t": "motor", "s": 1, "hp": 9}]
		for sp: float in [8.0, 22.0, 38.0]:
			var tests := 0; var bad := {}; var tick_ := 0; var thr := {}
			for p in _samples(4):
				var ext := 0.0; for q in cut(p[0], p[3]): ext = maxf(ext, Vector2(q.x, q.z).length())
				for k in 10:
					var a := k * TAU / 10 + 0.21; var d := Vector3(cos(a), 0, sin(a)); v.pos = p[1] + d * (ext + v.hl + 2.0); v.pos.y = 0; v.yaw = D.yaw_of(-d)
					if v.pos.length() > City.R - 4 or not c.roomy(v.pos, v.yaw, v.hw + 0.1, v.hl + 0.1) or veh_inside(v, -0.1) != "": continue
					tests += 1; v.vel = Vector2(-d.x, -d.z) * sp; v.st = 0; v.nitro = 2; v.wake = 1.0; var hit := false; var beyond := false
					for i in 45:
						v.step(1 / 30.0, 1.0, 0.0, false, true, s); var w := veh_inside(v)
						if w != "": tick_ += 1; if not hit: hit = true; bad[w] = bad.get(w, 0) + 1
			print("FAHREN %s mit %d m/s: %d Anläufe, %d eingedrungen, %d Takte" % [kind, sp, tests, bad.values().reduce(func(x, y): return x + y, 0), tick_]); if bad.size(): _dump("   in", bad)

# ================================================================ 4 Figur gegen Wagen, Wagen gegen Wagen, Figur gegen Figur
func _wagen() -> void:
	# freie Fläche suchen: breiteste Kreuzung
	var O := Vector3.ZERO; var bd := 0.0
	for n in c.nodes:
		var r := 4.0; while r < 16 and c.clear(n, r): r += 0.5
		if r > bd: bd = r; O = n
	var chrs := s.chrs.duplicate(); s.chrs.clear(); s.vehs.clear(); s.cust.clear(); s.host = false; s.send_fn = _nix; var t: Chr = chrs[0]; t.peer = 1; s.chrs = [t]
	print("freie Fläche ", O.snapped(Vector3.ONE), " Radius ", bd)
	for kind in ["truck", "car", "police", "cool", "moped"]:
		for state in ["steht", "faehrt", "wrack"]:
			var v := Veh.new(); v.setup(kind); v.driver_peer = 9; s.vehs = [v]; var n := 0; var bad := 0; var tick_ := 0
			for k in 24:
				for mode in 3:
					v.dead = state == "wrack"; v.pos = O; v.yaw = 0.7; v.vel = Vector2.ZERO; var a := k * TAU / 24; var d := Vector3(cos(a), 0, sin(a)); t.pos = O + d * 6.0; t.vel = Vector3.ZERO; t.roof = -1; t.roll = 0; t.climb = 0; t.grounded = true; t.sprint = mode > 0; t.mv = -d; t.boost = {"speed": 5.0}; n += 1; var hit := false
					if state == "faehrt": v.pos = O - D.fwd(v.yaw) * 7; v.vel = v.fwd2() * 6.0
					for i in 70:
						if state == "faehrt": v.pos += v.vel3() / 30.0
						if mode == 2: t.dodge()
						t.step(1 / 30.0, s)
						if t.roof < 0 and t.pos.y < v.top - 0.3 and in_rect(v, t.pos, 0.1): tick_ += 1; if not hit: hit = true; bad += 1
			print("FIGUR gegen %s (%s): %d Anläufe, %d eingedrungen, %d Takte" % [kind, state, n, bad, tick_])
	# Wagen gegen Wagen
	t.pos = Vector3(0, 0, 100)
	for ka in ["truck", "car"]:
		for kb in ["truck", "car", "moped", "cool"]:
			for sp: float in [6.0, 20.0, 34.0]:
				var n := 0; var tick_ := 0; var through := 0
				for k in 12:
					for off: float in [-1.0, 0.0, 1.0]:
						for wr in [false, true]:
							var a := Veh.new(); a.setup(ka); a.id = 0; a.driver_peer = 1; var b := Veh.new(); b.setup(kb); b.id = 1; b.driver_peer = 1; b.pos = O; b.yaw = 0.4; b.dead = wr; s.vehs = [a, b]; var w := k * TAU / 12; var d := Vector3(cos(w), 0, sin(w)); a.pos = O + d * 9.0 + Vector3(-d.z, 0, d.x) * off; a.yaw = D.yaw_of(-d); a.vel = Vector2(-d.x, -d.z) * sp; n += 1; var ov := 0
							for i in 40:
								a.step(1 / 30.0, 1.0, 0, false, false, s); b.wake = 1.0; b.step(1 / 30.0, 0, 0, false, false, s)
								if overlap(a, b, 0.25): ov += 1
							tick_ += ov
							if (a.pos - b.pos).dot(d) < -1.0 and ov > 0 and wr: through += 1
				print("WAGEN %s gegen %s mit %d m/s: %d Stöße, %.1f %% der Takte ineinander, %d durchs Wrack" % [ka, kb, sp, n, tick_ * 100.0 / (n * 40), through])
	# Figur gegen Figur: aufeinander zu laufen
	s.vehs.clear(); var u: Chr = chrs[1]; var e: Chr = chrs[8]
	for pr in [[t, u, "Mensch und eigener Bot"], [t, e, "Gegner"]]:
		var mn := 9.0; var past := 0; t.peer = 1; pr[1].peer = 0
		for k in 12:
			var d := Vector3(cos(k), 0, sin(k)); s.chrs = [pr[0], pr[1]]; var i := 0
			for q in s.chrs: q.pos = O + d * (4.0 if i == 0 else -4.0); q.vel = Vector3.ZERO; q.mv = -d if i == 0 else d; q.sprint = true; q.roof = -1; q.veh = -1; q.grounded = true; q.alive = true; q.boost = {}; q.roll = 0; i += 1
			for j in 90: for q in s.chrs: q.step(1 / 60.0, s); mn = minf(mn, pr[0].pos.distance_to(pr[1].pos))
			if (pr[0].pos - pr[1].pos).dot(d) < 0: past += 1
		print("FIGUREN %s: engster Abstand %.2f m, %d von 12 kamen aneinander vorbei" % [pr[2], mn, past])
	# im Eiswagen aneinander vorbei
	var v := Veh.new(); v.setup("truck"); v.pos = O; v.id = 0; v.team = 0; s.vehs = [v]; s.chrs = [t, u]; t.id = 0; u.id = 1; var ok := 0; var mn2 := 9.0; var stuff := 0
	for k in 10:
		t.roof = 0; u.roof = 0; t.veh = -1; u.veh = -1; t.climb = 0; u.climb = 0; t.lp = Veh.room(Vector3(randf_range(-0.3, 0.3), 0, -0.4)); u.lp = Veh.room(Vector3(randf_range(-0.3, 0.3), 0, 2.9)); t.pos = v.to_world(t.lp); u.pos = v.to_world(u.lp); t.mv = Vector3(0, 0, 1); u.mv = Vector3(0, 0, -1)
		for i in 180:
			t.step(1 / 60.0, s); u.step(1 / 60.0, s); mn2 = minf(mn2, t.lp.distance_to(u.lp))
			for q in [t, u]: for b in Veh.STUFF: if q.lp.x > b[0] - 0.1 and q.lp.x < b[1] + 0.1 and q.lp.z > b[2] - 0.1 and q.lp.z < b[3] + 0.1: stuff += 1; break
		if t.lp.z > 2.0 and u.lp.z < 0.4: ok += 1
	print("IM EISWAGEN: %d von 10 kamen aneinander vorbei, engster Abstand %.2f m, %d Takte in Möbeln" % [ok, mn2, stuff])

# ================================================================ 5 Bots beobachten
func _runde(mins: float) -> void:
	var dt := 1 / 30.0; var n := 0; var cnt := {"Figur in Modell": 0, "Figur in Wagen": 0, "Figur in Figur": 0, "Kunde in Modell": 0, "Kunde in Wagen": 0, "Kunde in Figur": 0, "Wagen in Modell": 0, "Wagen in Wagen": 0, "Figur springt": 0}; var ft := 0; var kt := 0; var vt := 0; var what := {}; var last := {}; var wreck := {}; var t0 := 0
	while s.time < mins * 60 and s.winner < 0:
		var u := Time.get_ticks_usec(); s.tick(dt); t0 += Time.get_ticks_usec() - u; n += 1; var moved := {}
		for e in s.events: if e[0] in ["pos", "revive", "knock", "enter"]: moved[e[1]] = true
		s.events.clear()
		for v in s.vehs: wreck[v.id] = wreck.get(v.id, 0.0) + dt if v.dead else 0.0
		var solid := s.vehs.filter(func(v): return wreck[v.id] < 24.0)
		var foot := s.chrs.filter(func(q): return q.alive and q.veh < 0 and q.roof < 0)
		for q in foot:
			ft += 1
			if last.has(q.id) and not moved.has(q.id) and last[q.id].distance_to(q.pos) > 1.3: cnt["Figur springt"] += 1
			last[q.id] = q.pos
			var w := inside(q.pos); if w != "": cnt["Figur in Modell"] += 1; what["F:" + w] = what.get("F:" + w, 0) + 1
			for v in solid: if q.pos.y < v.top - 0.3 and in_rect(v, q.pos, 0.1): cnt["Figur in Wagen"] += 1; what["F:" + v.kind] = what.get("F:" + v.kind, 0) + 1; break
			for o in foot: if o.id > q.id and o.pos.distance_squared_to(q.pos) < 0.09: cnt["Figur in Figur"] += 1; break
		for q in s.chrs: if not foot.has(q): last.erase(q.id)
		for k in s.cust:
			kt += 1; var w := inside(k.p); if w != "": cnt["Kunde in Modell"] += 1; what["K:" + w] = what.get("K:" + w, 0) + 1
			for v in solid: if in_rect(v, k.p, 0.1): cnt["Kunde in Wagen"] += 1; what["K:" + v.kind] = what.get("K:" + v.kind, 0) + 1; break
			for o in foot: if o.pos.distance_squared_to(k.p) < 0.09: cnt["Kunde in Figur"] += 1; break
		if n % 3 == 0:
			for v in solid:
				if v.dead or v.vel.length() < 0.3: continue
				vt += 1; var w := veh_inside(v, 0.3); if w != "": cnt["Wagen in Modell"] += 1; what["W:" + w] = what.get("W:" + w, 0) + 1
				for o in solid: if o != v and absf(o.pos.x - v.pos.x) < 8 and absf(o.pos.z - v.pos.z) < 8 and overlap(v, o, 0.3): cnt["Wagen in Wagen"] += 1; what["W:" + v.kind + "+" + o.kind + ("(Wrack)" if o.dead else "")] = what.get("W:" + v.kind + "+" + o.kind + ("(Wrack)" if o.dead else ""), 0) + 1; break
	print("RUNDE %.1f min, Takte: Figuren zu Fuß %d, Kunden %d, fahrende Wagen %d, Rechenzeit %.2f ms" % [s.time / 60, ft, kt, vt, t0 / 1000.0 / n])
	for k in cnt: print("   %s: %d (%.2f %%)" % [k, cnt[k], 100.0 * cnt[k] / maxi(1, kt if k.begins_with("Kunde") else vt if k.begins_with("Wagen") else ft)])
	_dump("   wo:", what); print("   bedient %d, Bots versetzt %s, Kunden ohne Weg %s" % [s.stats.served, s.get("notfall"), s.get("notkunde")])
