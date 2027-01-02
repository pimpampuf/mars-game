class_name Dev
# Entwicklermodus zum Testen, wie ein Kreativmodus. Schaltet der Gastgeber ihn ein, dürfen ihn alle im Spiel benutzen (Taste K).
# LIST: Seite -> [[Knopf, Befehl, Zusatz], ...]. Alles läuft beim Gastgeber, deshalb geht es auch für Mitspieler.
static func pages(s: Sim, me: Chr) -> Dictionary:
	var an := func(b: bool) -> String: return "  AN" if b else "  AUS"
	var o := {"Ich": [["Unverwundbar" + an.call(me.dv & 1), "flag", 1], ["Fliegen, auch durch Wände" + an.call(me.dv & 2), "flag", 2], ["Endlos Munition" + an.call(me.dv & 4), "flag", 4], ["Volles Leben", "heil"], ["Team wiederbeleben", "team"], ["+ 500 $", "geld", 500], ["Viertel dazu (ein Leben)", "extra"], ["Vorteil aussuchen dürfen", "vorteil"]]}
	var l: Array = []
	for k in D.WEAPONS: if k != "pistol": l.append([D.WEAPONS[k].name, "gib", k])
	for k in ["ammo", "bomb"] + D.ITEMS.keys(): l.append([D.nice(k), "gib", k])
	o["Sachen"] = l
	l = [["Wagen herholen", "wagen"], ["Reparieren", "heile"], ["Vorräte voll", "voll"]]
	for k in D.PARTS: l.append([D.PARTS[k].name + " dran", "teil", k])
	o["Wagen"] = l + [["Alle Teile weg", "nackt"], ["Auto hinstellen", "fahr", "car"], ["Moped hinstellen", "fahr", "moped"], ["Wagen in die Luft jagen", "bumm"]]
	l = [["Euer Lager", "geh", "lager"], ["Euer Wagen", "geh", "wagen"], ["Supermarkt", "geh", "markt"], ["Schwarzmarkt", "geh", "dealer"], ["Werkstatt", "geh", "werkstatt"]]
	for d in 9: l.append([D.DIST[d], "geh", d])
	o["Reisen"] = l
	o["Welt"] = [["Bots stehen still" + an.call(s.still), "still"], ["3 Minuten vorspulen", "zeit"], ["Dieses Viertel nehmen", "viertel"], ["Dieses Viertel freigeben", "frei"], ["Gegner herholen", "gegner"], ["Gegnerwagen herholen", "gwagen"], ["Gegner in der Nähe umhauen", "weg"], ["Polizei rufen", "polizei"]]
	l = [["Gewöhnlich", "kunde", "-"]]
	for k in D.ODD_PICK: l.append([{"team": "Team-Spion", "spion": "Spion", "dieb": "Dieb", "kontrolle": "Kontrolleur", "wankel": "Unentschlossener", "falsch": "Falschgeld", "killer": "Killer"}.get(k, D.ODDS[k].get("name", k)), "kunde", k])
	o["Kunden"] = l
	l = [["Keine" + an.call(s.news == ""), "news", ""]]
	for k in News.LIST: l.append([News.LIST[k].name + an.call(s.news == k), "news", k])
	o["Schlagzeile"] = l
	return o
static func _ort(s: Sim, c: Chr, p: Vector3) -> void:
	if c.veh >= 0: s.leave(c)
	c.roof = -1; c.climb = 0.0; c.vel = Vector3.ZERO; c.act = {}; c.pos = s.free_spot(Vector3(p.x, 0, p.z), 0.4, c); s.ev(["pos", c.id, c.pos, -1, Vector3.ZERO, Vector3.ZERO])
static func _stell(s: Sim, v: Veh, c: Chr) -> bool:
	# freie Stelle für einen Wagen: am Straßenrand in der Nähe
	if v.seats[0] >= 0 and s.chrs[v.seats[0]].peer != 0: return false
	var best := Vector3.INF; var by := 0.0; var bd := 1e9
	for q in s.city.spots:
		var d: float = q.p.distance_to(c.pos); if d < bd and d > 3.0 and not s.parked_at(q.p, v): bd = d; best = q.p; by = q.yaw
	if best == Vector3.INF: return false
	v.pos = best; v.yaw = by; v.vel = Vector2.ZERO; v.wake = 1.0; v.sell = {}; s.ev(["devpos", v.id, best, by]); return true
static func run(s: Sim, c: Chr, a: Array) -> void:
	if not s.dev or a.size() < 2: return
	var x = a[2] if a.size() > 2 else null; var T := c.team; var v := s.truck_of(T); var say := ""
	if not c.alive and not a[1] in ["team", "extra", "zeit", "still", "news"]: s.ev(["msg", c.id, "Erst wiederbeleben (Team wiederbeleben)."]); return
	match a[1]:
		"flag": if x is int and x in [1, 2, 4]: c.dv ^= x
		"heil": c.hp = 100; s.ev(["heal", c.id])
		"team":
			for q in s.chrs:
				if q.team != T or q.alive: continue
				if q.held_by >= 0: s.chrs[q.held_by].carry = {}; q.held_by = -1
				if q.in_veh >= 0: s.vehs[q.in_veh].corpses.erase(q.id); q.in_veh = -1
				q.alive = true; q.hp = 100; q.hit_t = 9.0; q.roof = -1; q.mag = 10; q.items = ["pills"]; s.ev(["revive", q.id, -1]); _ort(s, q, q.pos)
			s.wipe[T] = 0.0
		"extra":
			s.out[T] = false
			for d in 9: if s.owner[d] < 0: s.owner[d] = T; s.pop[d] = D.nul(); s.pop[d][T] = 100.0; break
		"vorteil": if s.perks[T].size() + s.perk_n[T] < D.PERKS.size(): s.perk_n[T] += 1
		"geld": s.money[T] += 500
		"gib":
			if D.WEAPONS.has(x):
				if c.weapon != "pistol": c.weapon = "pistol"
				s._give(c, x, D.WEAPONS[x].mag + D.RESERVE[x] * 2, c.pos)
			elif D.ITEMS.has(x) and not c.can_hold(x): say = "Deine Taschen sind voll."
			elif D.ITEMS.has(x) or x in ["ammo", "bomb"]: s._give(c, x, D.STACK.get(x, 1), c.pos)
		"wagen":
			if v == null: v = s._veh("truck", T, Vector3.ZERO, 0.0); v.sig = D.FAMS[T]; v.waffles = D.BASE_MAX; v.cups = D.BASE_MAX; v.spr = 5; s.ev(["veh+", v.id])
			if not _stell(s, v, c): say = "Gerade fährt jemand damit."
		"heile", "voll", "teil", "nackt", "bumm":
			if v == null: say = "Euer Team hat keinen Wagen."
			elif a[1] == "heile": v.hp = v.maxhp; s.ev(["repaired", v.id])
			elif a[1] == "nackt": v.parts = []
			elif a[1] == "bumm": s.boom(v, null); v.hurt = s.time
			elif a[1] == "teil":
				if D.PARTS.has(x) and v.count(x) < D.PARTS[x].max: s._mount(v, x)
			else:
				v.waffles = D.BASE_MAX; v.cups = D.BASE_MAX; v.spr = 9; v.sig = D.FAMS[T]; v.tubs = []
				for i in v.cap(): v.tubs.append({"f": D.NORMAL[i % 4], "n": D.TUB_N})
		"fahr":
			if s.vehs.size() < 100 and x in ["car", "moped"]:
				var w := s._veh(x, -1, Vector3.ZERO, 0.0); w.look = randi() % 100; s.ev(["veh+", w.id]); _stell(s, w, c); w.home = w.pos; w.home_yaw = w.yaw
		"geh":
			if x is int and x >= 0 and x < 9: _ort(s, c, s.city.road_near(City.center(x)))
			elif x == "lager": _ort(s, c, s.city.lager[T].door)
			elif x == "wagen":
				if v: _ort(s, c, v.to_world(Vector3(-2.2, 0, -1.2)))
			else:
				var bd := 1e9; var p := Vector3.INF
				for q in s.city.shops: if q.kind == x and q.pos.distance_to(c.pos) < bd: bd = q.pos.distance_to(c.pos); p = q.pos
				if p != Vector3.INF: _ort(s, c, p)
		"still": s.still = not s.still
		"zeit": s.time += 180.0
		"news": if x is String and (x == "" or News.LIST.has(x)): News.begin(s, x)
		"viertel": var d := City.dist_at(c.pos); s.pop[d] = D.nul(); s.pop[d][T] = 100.0; s.owner[d] = T; s.ev(["take", d, T, -1])
		"frei": var d := City.dist_at(c.pos); s.pop[d] = D.nul(); s.owner[d] = -1
		"gegner":
			var best: Chr = null; var bd := 1e9
			for q in s.chrs: if q.alive and q.peer == 0 and q.team != T and q.team < D.N and q.guest == "" and q.pos.distance_to(c.pos) > 25 and q.pos.distance_to(c.pos) < bd: bd = q.pos.distance_to(c.pos); best = q
			if best: _ort(s, best, c.pos + D.fwd(c.yaw) * 10.0); s.ev(["poof", best.pos])
			else: say = "Kein Gegner mehr übrig."
		"gwagen":
			var w: Veh = null; for q in s.vehs: if q.kind == "truck" and not q.dead and q.team >= 0 and q.team < D.N and q.team != T and q.pos.distance_to(c.pos) > 25: w = q; break
			if w == null or not _stell(s, w, c): say = "Kein Gegnerwagen gefunden."
		"weg":
			for q in s.chrs: if q.alive and q.peer == 0 and not D.mates(q.team, T) and q.pos.distance_to(c.pos) < 40: s.die(q, null, "boom")
		"polizei": if not s.police: s.police = true; s.ev(["police"]); s._police(0); s._police(1)
		"kunde":
			if v == null or v.sell.is_empty(): say = "Erst Musik anmachen und verkaufen, dann kommt der Kunde."
			elif x == "-" or D.ODDS.has(x):
				var f := range(D.N).filter(func(i): return i != T and not s.out[i]); s.dev_odd = x if x != "team" else "team%d" % f[randi() % f.size()] if f.size() else "-"
				if x != "dieb" or v.tubs.size(): s._spawn_cust(v)
				s.dev_odd = ""
	if say != "": s.ev(["msg", c.id, say])
