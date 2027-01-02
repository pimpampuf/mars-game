class_name Sim
extends RefCounted
# Die Spielwelt. Beim Gastgeber (host) laufen hier alle Regeln, beim Mitspieler nur die eigene Figur und der Wagen, den er lenkt.
var host := true
var city: City
var rng := RandomNumberGenerator.new()
var time := 0.0
var chrs: Array = []
var vehs: Array = []
var money: Array = range(D.N + 1).map(func(i): return 150 if i < D.N else 0)
var out: Array = range(D.N).map(func(_i): return false)
var owner: Array = []
var pop: Array = []            # pop[viertel][team]
var attack: Array = []         # wann zuletzt ein Fremder dort verkauft hat [zeit, team]
var stops: Array = []          # [{p, until}] leere Plätze
var gaeste: Gaeste = null
var cust: Array = []           # Kunden
var ground: Array = []         # Sachen am Boden [{id, k, n, pos}]
var shots: Array = []          # fliegende Kugeln
var loot: Array = []           # je Fundort "" oder Inhalt
var dealer: Array = []         # Angebot je Händler (Index in city.shops)
var lager: Array = []          # {tubs, open, by, taken, trap, cd, rest, alarm}
var wipe: Array = D.nul()
var lastby := {}               # Team -> wer zuletzt jemanden daraus erwischt hat
var perks: Array = range(D.N).map(func(_i): return [])   # ausgesuchte Vorteile je Team
var perk_n: Array = range(D.N).map(func(_i): return 0)    # so viele darf es noch aussuchen
var vorrat: Array = []         # Kübel je Laden, nur Supermärkte
var jagd := false              # Kühllaster-Jagd hat begonnen
var news := ""                 # Schlagzeile der Runde, siehe news.gd
var gold := -1
var jagdteam := -1
var safe_sig: Array = range(D.N).map(func(_i): return true)
var spotted := {}              # figur -> Zeit, bis zu der sie auf der Karte steht
var police := false
var dev := false                 # Entwicklermodus: siehe dev.gd
var dev_odd := ""               # Entwicklermodus: dieser Kunde kommt als Nächstes
var still := false               # Entwicklermodus: Bots stehen still
var duel := false               # nur noch zwei Familien übrig
var votes := {}
var winner := -1
var events: Array = []
var bots: Bots
var skill := 1
var fill := true
var _id := 1000
var t10 := 0.0; var t1 := 0.0; var t60 := 0.0; var t300 := 0.0
var my_peer := 1
var cool_back := 0.0
var send_fn: Callable          # Mitspieler: schickt Meldungen an den Gastgeber
var stats := {"kills": 0, "take": 0, "served": 0, "boom": 0, "steal": 0, "revive": 0, "loot": 0, "buy": 0, "raid": 0, "board": 0}

func start(seed_: int, players: Array, skill_: int, fill_ := true) -> void:
	# players: [{peer, name, team}]. Ohne fill_ bleiben Teams mit Menschen so klein, wie sie sind
	fill = fill_
	rng.seed = seed_; skill = skill_; city = City.get_city()
	for d in 9:
		var p := D.nul()
		if D.DSTART[d] >= 0: p[D.DSTART[d]] = 80.0
		owner.append(D.DSTART[d]); pop.append(p); attack.append([-999.0, -1])
	for t in D.N:
		lager.append({"tubs": [{"f": D.NORMAL[t % 4], "n": D.TUB_N}, {"f": D.NORMAL[(t + 1) % 4], "n": D.TUB_N}], "open": false, "by": -1, "taken": 0, "trap": 0.0, "cd": 0.0, "rest": 0.0, "alarm": 0.0, "since": 0.0})
		var v := _veh("truck", t, city.lager[t].park, city.lager[t].yaw - PI / 2); v.tubs = [{"f": D.NORMAL[(t + 2) % 4], "n": D.TUB_N}, {"f": D.NORMAL[(t + 3) % 4], "n": D.TUB_N}]; v.sig = D.FAMS[t]; v.waffles = D.BASE_START; v.cups = D.BASE_START; v.spr = 3
	for sp in city.spares:
		var v := _veh("truck", -1, sp.pos, sp.yaw); v.look = sp.d + 1; v.waffles = 4; v.cups = 4; v.maxhp = 850; v.hp = 850
	for q in city.parked: var v := _veh(q.kind, -1, q.pos, q.yaw); v.look = rng.randi() % 100
	_veh("cool", -1, city.start_cool.pos, city.start_cool.yaw)
	for t in D.N:
		var mine: Array = players.filter(func(p): return p.team == t)
		for i in (D.size if fill or mine.is_empty() else mini(D.size, mine.size())):
			var c := add_chr(t, i)
			if i < mine.size(): c.peer = mine[i].peer; c.name = mine[i].name
			c.pos = city.lloc(t, LagerPlan.POINTS.door + Vector3(-1.5 + i * 1.6, 0, -1.5)); c.yaw = city.lager[t].yaw
	for i in city.loot.size(): loot.append(_roll_loot(city.loot[i].rich) if rng.randf() < 0.55 else "")
	for t in D.N:
		# In jedem Startviertel liegt genau eine sichere Schrotflinte, ähnlich weit vom Lager weg
		var l := range(city.loot.size()).filter(func(i): return D.DSTART[City.dist_at(city.loot[i].pos)] == t and city.loot[i].rich)
		var g := l.filter(func(i): return city.loot[i].get("gar", false)); if g.size(): l = g
		l.sort_custom(func(a, b): return absf(city.loot[a].pos.distance_to(city.lager[t].pos) - 45) < absf(city.loot[b].pos.distance_to(city.lager[t].pos) - 45))
		if l.size(): loot[l[rng.randi() % mini(2, l.size())]] = "shotgun"
	for i in city.shops.size(): dealer.append([]); vorrat.append(D.MARKT_TUBS if city.shops[i].kind == "markt" else 0)
	_restock()
	bots = Bots.new(); bots.setup(self); gaeste = Gaeste.new(); gaeste.s = self
func add_chr(t: int, i: int) -> Chr: var c := Chr.new(); c.id = chrs.size(); c.team = t; c.slot = i; c.name = D.NAMES[t][i]; chrs.append(c); return c
func _veh(k: String, t: int, p: Vector3, y: float) -> Veh:
	var v := Veh.new(); v.setup(k); v.id = vehs.size(); v.team = t; v.pos = p; v.yaw = y; v.home = p; v.home_yaw = y; vehs.append(v); return v
func ev(a: Array) -> void:
	events.append(a)
	if host and bots: bots.kopf.hear(a)   # Bots hören mit
func nid() -> int: _id += 1; return _id
func owns_veh(v: Veh) -> bool: return v.driver_peer == my_peer or (host and v.driver_peer == 0)
func owns_chr(c: Chr) -> bool: return c.peer == my_peer or (host and c.peer == 0)
func truck_of(t: int) -> Veh:
	# der Wagen, den das Team gerade benutzt
	var best: Veh = null
	for v in vehs:
		if v.kind == "truck" and v.team == t and not v.dead: best = v; break
	return best
func alive_n(t: int) -> int:
	var n := 0
	for c in chrs: if c.team == t and c.alive: n += 1
	return n
func districts(t: int) -> int: return owner.count(t)
func teams_left() -> int: return out.count(false)
func hunger() -> float: return 1.0 + D.HUNGER * clampi(D.N - teams_left(), 0, D.N - 2)   # weniger Eiswagen, mehr Hunger
func income(t: int) -> int:
	var x := 0.0; for d in 9: if owner[d] == t: x += D.INCOME * pop[d][t] / 100.0
	return roundi(x)
func has_perk(t: int, k: String) -> bool: return t >= 0 and t < D.N and perks[t].has(k)
func reload_t(c: Chr) -> float: return D.WEAPONS[c.weapon].reload * (D.PERKS.kampf.k if has_perk(c.team, "kampf") else 1.0)
func revive_t(c: Chr) -> float: return D.REVIVE_DEFI if c.items.has("defi") else D.REVIVE_PERK if has_perk(c.team, "team") else D.REVIVE
func perk(t: int, k: String) -> void:
	if t < 0 or t >= D.N or perk_n[t] <= 0 or not D.PERKS.has(k) or perks[t].has(k): return
	perks[t].append(k); perk_n[t] -= 1; ev(["perk", t, k])
# Kampf bringt kein neues Geld, sondern klaut es dem Gegnerteam
func rob(by: Chr, t: int, cut: float) -> void:
	if by == null or by.team >= D.N or by.team < 0 or t < 0 or t >= D.N or by.team == t: return
	var n := int(money[t] * cut); money[t] -= n; money[by.team] += n; if n > 0: ev(["beute", by.id, n])
func is_safe(c: Chr) -> bool: return time < D.SAFE and c.team < D.N and D.DSTART[City.dist_at(c.pos)] == c.team

# ================================================================ Takt
func tick(dt: float) -> void:
	time += dt
	if host:
		if still:
			for c in chrs: if c.peer == 0: c.mv = Vector3.ZERO; c.jump = false; c.fire = false; c.thr = 0.0; c.steer = 0.0; c.hb = true; c.nitro = false
			for v in vehs: v.nthr = 0.0
		else: bots.tick(dt); gaeste.tick(dt)
	for c in chrs:
		if owns_chr(c): c.step(dt, self)
		elif host: c.cool = maxf(0, c.cool - dt); c.melee_t = maxf(0, c.melee_t - dt)   # Mitspieler laufen bei sich, ihre Abklingzeit zählt trotzdem hier
		if c.veh >= 0:
			var v: Veh = vehs[c.veh]; c.pos = v.to_world(seat_pos(v, c.seat)); c.roof = -1; c.vel = v.vel3(); c.grounded = true
		elif c.roof >= 0 and not owns_chr(c): c.pos = vehs[c.roof].to_world(c.lp)
		if not c.alive:
			if c.held_by >= 0: c.pos = chrs[c.held_by].pos
			elif c.in_veh >= 0: c.pos = vehs[c.in_veh].to_world(Vector3(-0.05, 0.8, 2.3))
	var movers: Array = []
	for v in vehs:
		v.dead_t = v.dead_t + dt if v.dead else 0.0
		if v.seats[0] >= 0 or v.vel != Vector2.ZERO or v.wake > 0.0: movers.append(v)
	for i in loot.size(): city.on[city.loot[i].box] = 1 if loot[i] != "" else 0
	for v in vehs:
		if not owns_veh(v): continue
		if v.wake <= 0.0: for m in movers: if absf(m.pos.x - v.pos.x) < 9 and absf(m.pos.z - v.pos.z) < 9 and m.vel != Vector2.ZERO: v.wake = 0.3; break
		var d: int = v.seats[0]
		if d >= 0: var c: Chr = chrs[d]; v.step(dt, c.thr, c.steer, c.hb, c.nitro, self)
		else: v.step(dt, v.nthr, v.nsteer, false, false, self)
	_doors()
	if not host: return
	for c in chrs: _chr_rules(c, dt)
	for v in vehs: _veh_rules(v, dt)
	_customers(dt); _shots(dt)
	t1 += dt; t10 += dt; t300 += dt
	if t1 >= 1.0:
		t1 -= 1.0; _second()
		# Hält ein Wagen auf einem Verletzten, liegt der danach daneben. Sonst käme niemand mehr an ihn heran
		for c in chrs:
			if not c.alive and c.held_by < 0 and c.in_veh < 0 and c.veh < 0 and not c.inside() and c.pos.y < 0.5 and vehs.any(func(v): return v.solid() and v.speed() < 1.0 and v.push_out(v.to_local(c.pos), 0.2)):
				c.pos = free_spot(c.pos, 0.3); ev(["pos", c.id, c.pos, -1, Vector3.ZERO, Vector3.ZERO])
	if t10 >= 10.0:
		t10 -= 10.0
		for t in D.N: money[t] += income(t)
		for i in 2:
			var k := rng.randi() % loot.size()
			if loot[k] == "": loot[k] = _roll_loot(city.loot[k].rich)
	if t300 >= 300.0: t300 = 0; _restock()
	t60 += dt
	if t60 >= D.MARKT_T:
		t60 -= D.MARKT_T
		liefern()
	if not jagd and time >= D.JAGD: jagd = true; ev(["jagd"])
# Hecktüren gehen auf, sobald jemand dagegen läuft. Das rechnet jeder Rechner selbst aus den Orten aus
func _doors() -> void:
	for c in chrs:
		if c.peer == 0 or not c.alive or c.veh >= 0: continue
		if c.inside():
			var v: Veh = vehs[c.roof]; var w: float = (c.vel - v.vel3()).rotated(Vector3.UP, -v.yaw).z
			if c.lp.z > 3.0 or (c.lp.z > 2.35 and w > 0.6 and absf(c.lp.x - 0.12) < 0.6): v.door = maxf(v.door, time + 0.3); if absf(w) > 0.4: v.swing = 1.0 if w > 0 else -1.0
		elif c.pos.y < 0.9:
			for v in vehs:
				if not v.opens_for(c.team) or v.speed() > 5.0 or v.pos.distance_squared_to(c.pos) > 30.0: continue
				var l: Vector3 = v.to_local(c.pos)
				if l.z > v.hl and l.z < v.door_end() + 0.7 and l.x > -0.5 and l.x < 0.75 and c.vel.rotated(Vector3.UP, -v.yaw).z < -0.8: v.door = maxf(v.door, time + 0.3); v.swing = -1.0
# Ist hinter der Hecktür Platz zum Aussteigen?
func door_free(v: Veh, l: Vector3, who: Chr) -> bool:
	var p := v.to_world(l); var q := city.push(p, 0.34, 0.0, 1.8, 0.3)
	if absf(q.x - p.x) + absf(q.z - p.z) > 0.02: return false
	for o in vehs: if o != v and o.solid() and absf(o.pos.x - p.x) < 6 and absf(o.pos.z - p.z) < 6 and o.push_out(o.to_local(p), 0.34): return false
	return true
func seat_pos(v: Veh, i: int) -> Vector3:
	if v.kind == "truck": return [Vector3(-0.54, 0.62, -1.15), Vector3(0.44, 0.78, 0.6 if sellers(v) < 2 else 0.12), Vector3(0, 3.12, 0.25), Vector3(0.44, 0.78, 1.18), Vector3(0.76, 0.84, -1.22)][i]
	if v.kind == "moped": return [Vector3(0, 0.42, 0.3), Vector3(0, 0.45, 0.75)][i]
	if v.kind == "cool": return Vector3(-0.5, 0.5, -1.6)
	return [Vector3(-0.42, 0.1, 0.1), Vector3(0.42, 0.1, 0.1), Vector3(0, 0.1, 0.8)][i]
func _roll_loot(rich: bool) -> String:
	var r := rng.randf()
	if r < (0.55 if rich else 0.8): return "sprinkles"
	return ["pills", "ammo", "bomb", "cash", "pills", "ammo", "pick", "defi", "medkit", "smg", "shotgun"][rng.randi() % (11 if rich else 6)]
func _restock() -> void:
	for i in city.shops.size():
		if city.shops[i].kind != "dealer": continue
		var a := ["shotgun", "smg", "rifle", "launcher"]; var b := ["bomb", "defi", "pick", "medkit"]; a.shuffle(); b.shuffle()
		dealer[i] = ["ammo", a[0], a[1], b[0]]

func _second() -> void:
	News.second(self)
	if int(time) == 8: ev(["flinte"])
	for d in 9:
		for t in D.N:
			if pop[d][t] > D.POP_FLOOR and owner[d] == t: pop[d][t] = maxf(D.POP_FLOOR, pop[d][t] - D.POP_FALL[0])
			elif owner[d] != t and time - attack[d][0] > 120 and pop[d][t] > 0: pop[d][t] = maxf(0, pop[d][t] - D.POP_FALL[1])
	stops = stops.filter(func(q): return q.until > time)
	# Welcher fremde Wagen war zuletzt in der Nähe? Das weiß die Oma
	for v in vehs:
		if v.kind == "truck" and not v.dead and v.team >= 0 and v.team < D.N: var o := _nearest(v); if o and o.pos.distance_to(v.pos) < D.ODDS.oma.near: v.seen = o.id
	for t in tips.keys(): if tips[t].until < time or vehs[tips[t].v].dead or vehs[tips[t].v].team == t: tips.erase(t)
	# Anwohner petzen
	if int(time) % 9 == 0:
		for c in chrs:
			if c.alive and c.team < D.N:
				var o: int = owner[City.dist_at(c.pos)]
				if o >= 0 and o != c.team: spotted[c.id] = time + 3.0
	for t in D.N:
		var L: Dictionary = lager[t]
		if L.trap > 0 and time > L.trap: L.trap = 0.0; _gate(t, true)
		# Niemand bleibt eingesperrt: Mit Fremden drin geht das Tor nicht von selbst zu, und ein geschlossenes nach 45 s wieder auf
		var fremd: bool = (not L.open or L.by >= 0) and chrs.any(func(c): return c.alive and c.team != t and c.veh < 0 and city.in_lager(c.pos) == t)
		if fremd and not L.open and L.trap <= 0: L.trap = time + 45
		if L.open and L.by >= 0 and time - L.since > 60 and not fremd: _gate(t, false); L.by = -1; L.rest = time + 300; L.taken = 0
		if perk_n[t] > 0 and not chrs.any(func(c): return c.team == t and c.peer != 0):
			for k in [["kampf", "wagen", "team"], ["wagen", "team", "kampf"], ["team", "kampf", "wagen"]][t % 3]: if not perks[t].has(k): perk(t, k); break
		if not out[t] and alive_n(t) == 0:
			# Alle gleichzeitig tot: Viertel sind Leben. Das Team kommt zurück und verliert sein schwächstes Viertel, die Angreifer sind dort schon halb beliebt. Ohne Viertel ist es raus.
			if wipe[t] <= 0:
				var worst := -1
				for d in 9: if owner[d] == t and (worst < 0 or pop[d][t] < pop[worst][t]): worst = d
				if worst < 0: out[t] = true; ev(["out", t])
				else:
					wipe[t] = 15.0; owner[worst] = -1; pop[worst][t] = 0.0; var by: int = lastby.get(t, -1)
					if by >= 0 and not out[by]: pop[worst][by] = maxf(pop[worst][by], D.ERBE); attack[worst] = [time, by]; ev(["erbe", worst, by])
					ev(["wipe", t, worst])
				lastby.erase(t)
			else:
				wipe[t] -= 1.0
				if wipe[t] <= 0: _comeback(t)
	var left: Array = []
	for t in D.N: if not out[t]: left.append(t)
	if winner < 0:
		if left.size() == 1: winner = left[0]; ev(["win", winner])
		elif left.is_empty(): winner = D.POL; ev(["win", D.POL])
		for t in D.N: if winner < 0 and districts(t) == 9: winner = t; ev(["win", t])
	if left.size() == 2:
		# Duell: Beide sehen sich auf der Karte, damit niemand suchen muss
		if not duel: duel = true; ev(["duel"])
		for c in chrs: if c.alive and c.team < D.N: spotted[c.id] = time + 2.5
	# Polizei
	if not police:
		var hum := {}
		for c in chrs: if c.peer != 0 and not out[c.team]: hum[c.team] = true
		var all_ := not hum.is_empty()
		for t in hum: if not votes.has(t): all_ = false
		if time > D.POLICE_AUTO or (time > D.POLICE_VOTE and all_): police = true; ev(["police"]); _police(0); _police(1)
	elif int(time) % 75 == 0:
		var n := 0
		for c in chrs: if c.team == D.POL and c.alive: n += 1
		if n < 4: _police(rng.randi() % 4)
	if cool_back > 0 and time > cool_back:
		cool_back = 0; for v in vehs: if v.kind == "cool": v.dead = false; v.hp = v.maxhp; v.pos = v.home; v.yaw = v.home_yaw; v.vel = Vector2.ZERO; v.stolen = 0
	if cust.size() > 80: cust = cust.slice(-80)
func _comeback(t: int) -> void:
	var i := 0
	for q in chrs:
		if q.team != t: continue
		if q.held_by >= 0: chrs[q.held_by].carry = {}; q.held_by = -1
		if q.in_veh >= 0: vehs[q.in_veh].corpses.erase(q.id); q.in_veh = -1
		q.alive = true; q.hp = 60; q.hit_t = 5; q.pos = city.lager[t].in + Vector3(-1.5 + 1.5 * i, 0, 2); q.vel = Vector3.ZERO; q.roof = -1; q.mag = 10; q.items = ["pills"]; q.bombs = 1; i += 1
		ev(["revive", q.id, -1]); ev(["pos", q.id, q.pos, -1, Vector3.ZERO, Vector3.ZERO])
	_gate(t, false); lager[t].by = -1; money[t] = maxi(money[t], 100)
func _police(corner: int) -> void:
	if vehs.size() > 70: return
	var st: Dictionary = city.start_police[corner]; var v := _veh("police", D.POL, st.pos, st.yaw); ev(["veh+", v.id])
	for i in 2:
		var c := Chr.new(); c.id = chrs.size(); c.team = D.POL; c.slot = i; c.name = "Wachtmeister %d" % (chrs.filter(func(x): return x.team == D.POL).size() + 1); c.weapon = "smg"; c.mag = 32; c.res.smg = 999; chrs.append(c); c.veh = v.id; c.seat = i; v.seats[i] = c.id
		ev(["chr+", c.id])
	v.driver_peer = 0

# ================================================================ Freie Stellen
# Passt hier jemand hin? Prüft Stadt, Wagen und mit who auch andere Figuren
func is_free(p: Vector3, r: float, who: Chr = null, skip := -1) -> bool:
	if p.x * p.x + p.z * p.z > (City.R - r) * (City.R - r) or not city.clear(p, r): return false
	for v in vehs: if v.id != skip and absf(v.pos.x - p.x) < 6 and absf(v.pos.z - p.z) < 6 and v.solid() and v.push_out(v.to_local(p), r): return false
	if who: for c in chrs: if c != who and c.alive and c.veh < 0 and not c.inside() and absf(c.pos.x - p.x) < 0.55 and absf(c.pos.z - p.z) < 0.55 and absf(c.pos.y - p.y) < 1.5: return false
	return true
# nächste freie Stelle um p, ohne dabei durch eine Wand zu geraten (from: von hier aus muss man hinsehen können)
func free_spot(p: Vector3, r: float, who: Chr = null, from := Vector3.INF) -> Vector3:
	if from == Vector3.INF: from = p
	from.y = 1.0
	for walls in [true, false]:
		for i in 16:
			var n := 1 if i == 0 else 8 + i
			for j in n:
				var q := p + Vector3(cos(j * TAU / n + i), 0, sin(j * TAU / n + i)) * i * 0.5; q.y = 0.0
				if is_free(q, r, who) and (not walls or city.sees(from, Vector3(q.x, 1.0, q.z))): return q
	return city.push(p, r, 0, 1.8)
# Kreis aus allen Wagen herausschieben
func shove(p: Vector3, r: float) -> Vector3:
	for v in vehs:
		if absf(v.pos.x - p.x) < 6 and absf(v.pos.z - p.z) < 6 and v.solid() and v.push_out(v.to_local(p), r): var w: Vector3 = v.to_world(v.out); p.x = w.x; p.z = w.z
	return p
# Wegpunkte weglassen, auf denen gerade ein Wagen steht
func tidy(P: PackedVector3Array) -> PackedVector3Array:
	if P.is_empty(): return P
	var m := P[P.size() / 2]; var l := 8.0 + m.distance_to(P[0]) + m.distance_to(P[-1]); var vs := vehs.filter(func(v): return v.solid() and v.speed() < 1.0 and v.pos.distance_squared_to(m) < l * l)
	if vs.is_empty(): return P
	var o := PackedVector3Array()
	for p in P: if not vs.any(func(v): return v.push_out(v.to_local(p), 0.45)): o.append(p)
	return o
# Steht am Platz p schon ein anderer Wagen?
func parked_at(p: Vector3, me: Veh) -> bool:
	for v in vehs: if v != me and v.solid() and absf(v.pos.x - p.x) < 5.5 and absf(v.pos.z - p.z) < 5.5: return true
	return false
# Weg auf feinem Raster um Wagen und Figuren herum, wenn der normale Weg versperrt ist
var _fine := AStarGrid2D.new()
func detour(p: Vector3, goal: Vector3, r := 0.42) -> PackedVector3Array:
	var N := 30; var o := Vector3(p.x - 7.5, 0, p.z - 7.5)
	if _fine.region.size.x != N: _fine.region = Rect2i(0, 0, N, N); _fine.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES; _fine.update()
	_fine.fill_solid_region(_fine.region, false)
	var vs := vehs.filter(func(v): return absf(v.pos.x - p.x) < 13 and absf(v.pos.z - p.z) < 13 and v.solid()); var cs := chrs.filter(func(c): return c.alive and c.veh < 0 and not c.inside() and c.pos.distance_squared_to(p) > 0.3 and c.pos.distance_squared_to(p) < 60 and c.vel.length() < 1.0)
	var best := Vector2i(15, 15); var bd := 1e9
	for x in N:
		for z in N:
			var q := o + Vector3(x * 0.5, 0, z * 0.5); var bad := not city.clear(q, r)
			if not bad: for v in vs: if v.push_out(v.to_local(q), r): bad = true; break
			if not bad: for c in cs: if Vector2(c.pos.x - q.x, c.pos.z - q.z).length() < 0.6: bad = true; break
			if bad: _fine.set_point_solid(Vector2i(x, z))
			else: var d := q.distance_squared_to(goal); if d < bd: bd = d; best = Vector2i(x, z)
	var from := Vector2i(15, 15)
	if _fine.is_point_solid(from):
		var fd := 1e9
		for x in range(12, 19): for z in range(12, 19):
			var i := Vector2i(x, z); var d := Vector2(x - 15, z - 15).length_squared()
			if not _fine.is_point_solid(i) and d < fd: fd = d; from = i
	var out_ := PackedVector3Array()
	for i in _fine.get_id_path(from, best, true): out_.append(o + Vector3(i.x * 0.5, 0, i.y * 0.5))
	return out_
var notkunde := 0              # Kunden, die nicht bis zum Fenster kamen
var notfall := 0               # wie oft ein Bot versetzt werden musste (für tools/kollisionstest.gd)

# ================================================================ Figuren
func _chr_rules(c: Chr, dt: float) -> void:
	c.hit_t += dt
	if not c.alive: c.drin = -1; return
	if c.peer != 0:
		var i := box_of(c) if c.veh < 0 else -1; if i >= 0 and (vehs[i].team < 0 or vehs[i].team == c.team): i = -1
		if i >= 0 and i != c.drin: var v: Veh = vehs[i]; v.hurt = time; stats.board += 1; if v.team < D.N: ev(["warnt", v.team, "%s ist hinten in eurem Wagen!" % c.name])
		c.drin = i
	if c.held != "" and (not c.items.has(c.held) or not c.carry.is_empty() or c.veh >= 0): c.held = ""
	if c.dv & 4: c.mag = D.WEAPONS[c.weapon].mag; c.bombs = maxi(c.bombs, 2)
	for k in c.boost.keys():
		c.boost[k] -= dt
		if c.boost[k] <= 0: c.boost.erase(k)
	var o: int = owner[City.dist_at(c.pos)]
	if c.hp < 50 and c.hit_t > (D.REGEN_WAIT * (0.6 if o == c.team else 1.0)): c.hp = minf(50, c.hp + 4.0 * dt)
	if c.reload_t > 0:
		c.reload_t -= dt
		if c.reload_t <= 0:
			var w: Dictionary = D.WEAPONS[c.weapon]
			if c.weapon == "pistol": c.mag = w.mag
			else: var n := mini(w.mag - c.mag, c.res[c.weapon]); c.mag += n; c.res[c.weapon] -= n
	elif c.mag <= 0 and (c.weapon == "pistol" or c.res[c.weapon] > 0): reload(c)
	if not c.act.is_empty():
		c.act.t += dt
		if c.act.k in ["board", "kick", "steal"] and c.roof < 0 and c.act.d > 1.0 and floorf(c.act.t / 0.8) != floorf((c.act.t - dt) / 0.8) and vehs[c.act.a].team >= 0 and vehs[c.act.a].team != c.team: ev(["knack", c.act.a, c.id, false])
		if not _act_ok(c): ev(["act-", c.id]); c.act = {}
		elif c.act.t >= c.act.d: var a := c.act; c.act = {}; _act_done(c, a)
func reload(c: Chr) -> void:
	var w: Dictionary = D.WEAPONS[c.weapon]
	if c.reload_t > 0 or c.mag >= w.mag or (c.weapon != "pistol" and c.res[c.weapon] <= 0) or not c.alive: return
	c.held = ""; c.reload_t = reload_t(c); ev(["reload", c.id])
func can_fire(c: Chr) -> bool: return c.alive and c.cool <= 0 and c.reload_t <= 0 and c.mag > 0 and c.act.is_empty() and c.carry.is_empty() and c.roll <= 0 and not (c.veh >= 0 and c.seat != 2 and vehs[c.veh].kind in ["truck", "cool"]) and not (c.veh >= 0 and c.seat == 0)
func gunner(c: Chr) -> bool: return c.alive and c.veh >= 0 and c.seat == 2 and vehs[c.veh].kind == "truck" and vehs[c.veh].count("cannon") > 0
func muzzle(c: Chr) -> Vector3:
	var a := c.aimdir()
	if gunner(c): return vehs[c.veh].to_world(Vector3(0, 3.75, -0.65)) + a * 1.6
	if box_of(c) >= 0: return c.eye() + a * 0.6
	return c.pos + Vector3(0, 0.88 if c.duck else 1.32, 0) + D.right(c.yaw) * 0.26 + a * 0.75
# o, dir: Blickstrahl der Kamera oder des Bots
func fire(c: Chr, dir: Vector3, spreadk := 1.0) -> void:
	if c.held != "" and c.act.is_empty(): c.held = ""
	if gunner(c):
		if c.cool > 0: return
		var v: Veh = vehs[c.veh]; c.cool = D.CANNON.rate / (1.0 + 0.6 * (v.count("cannon") - 1))
		var dd := (dir + Vector3(rng.randfn(), rng.randfn(), rng.randfn()) * 0.006).normalized()
		_shot("cannon", muzzle(c), dd * D.CANNON.speed + v.vel3() * 0.5, c); ev(["cannon", c.id, dd]); return
	if not can_fire(c): return
	var w: Dictionary = D.WEAPONS[c.weapon]; c.cool = w.rate; c.mag -= 1
	var o := muzzle(c)
	if w.has("speed"): var dd := (dir + Vector3(0, 0.05, 0)).normalized(); _shot("ball", o, dd * w.speed + (vehs[c.veh].vel3() * 0.6 if c.veh >= 0 else Vector3.ZERO), c); ev(["shot", c.id, c.weapon, [o + dd]]); return
	var ends: Array = []; var hits := {}; var ck := {}
	var sp: float = deg_to_rad(w.spread) * spreadk * (0.55 if c.aim else 1.0) * (0.7 if c.duck else 1.0) * (1.6 if not c.grounded else 1.0)
	for i in w.get("pellets", 1):
		var dd := (dir + Vector3(rng.randfn(), rng.randfn(), rng.randfn()) * sp * 0.6).normalized(); var h := trace(o - c.aimdir() * 0.6, dd, w.range, c)
		if c.peer != 0:
			var kc := _ray_cust(o, dd, h.d - (0.6 if h.d > 0.6 else 0.0))
			if not kc.is_empty(): ends.append(o + dd * kc.d); ck[kc.k.id] = ck.get(kc.k.id, 0.0) + w.dmg; continue
		ends.append(h.p)
		var fall := clampf(1.0 - (h.d - w.fall) / maxf(1.0, w.range - w.fall) * 0.6, 0.4, 1.0) if h.d > w.fall else 1.0
		if h.has("c"): var kk := [h.c, h.get("head", false)]; hits[kk] = hits.get(kk, 0.0) + w.dmg * fall * (w.get("head", 1.35) if kk[1] else 1.0)
		elif h.has("v"): hurt_veh(vehs[h.v], w.dmg * w.truck, c, h.l)
	ev(["shot", c.id, c.weapon, ends])
	for kk in hits: hurt(chrs[kk[0]], hits[kk], c, c.weapon, kk[1])
	for i in ck: hurt_cust(i, ck[i], c)
	scare(o, 14.0, c.team)
func _shot(k: String, p: Vector3, v: Vector3, c: Chr, fuse := 4.0) -> void:
	if box_of(c) < 0 and c.veh < 0:
		# steckt die Mündung schon in einer Wand, bleibt das Geschoss davor
		var a := c.eye(); var w := p - a; var l := w.length(); var f := city.ray(a, w / l, l)
		if f < l - 0.01: p = a + w / l * maxf(0.0, f - 0.12)
	if box_of(c) >= 0:
		# im Wagen geworfen und kein Loch in der Richtung: geht drinnen hoch
		var b: Veh = vehs[box_of(c)]; var lo := b.to_local(c.eye()); var ld := v.normalized().rotated(Vector3.UP, -b.yaw); var ex := _exit(lo, ld)
		if not b.hole(lo + ld * ex, b.door > time): p = b.to_world(lo + ld * ex * 0.8); fuse = 0.03
	var q := {"id": nid(), "k": k, "p": p, "v": v, "by": c.id, "t": fuse, "veh": c.veh if c.veh >= 0 else c.roof}; shots.append(q); ev(["proj", q.id, k, p, v, D.FAMS[c.team] if c.team < D.N else ""])
# Erster Treffer: Stadt, Fahrzeuge, Figuren
func trace(o: Vector3, d: Vector3, maxd: float, by: Chr) -> Dictionary:
	var best := city.ray(o, d, maxd); var r := {}; var into := {}
	var own := by.veh if by.veh >= 0 else by.roof; var ib := box_of(by)
	if ib >= 0:
		# von innen: nur durch Fenster und offene Türen hinaus
		var v: Veh = vehs[ib]; var lo := v.to_local(o); var ld := d.rotated(Vector3.UP, -v.yaw); var t := _exit(lo, ld); into[ib] = true
		if t < best and not v.hole(lo + ld * t, v.door > time): best = t
	for v in vehs:
		if v.id == own or not v.solid(): continue
		var rel: Vector3 = v.pos - o; var along := rel.dot(d)
		if along < -5 or along > best + 5 or (rel - d * along).length_squared() > 30: continue
		if v.dead:
			# Wracks halten Schüsse auf, solange man sie sieht
			var w := _wrack(v, o, d); if w < best: best = w; r = {"v": v.id, "l": v.to_local(o + d * w)}
			continue
		var lo: Vector3 = v.to_local(o); var ld := d.rotated(Vector3.UP, -v.yaw); var t := _slab(lo, ld, Vector3(-v.hw, 0.25, -v.hl), Vector3(v.hw, v.top, v.hl))
		if t < best:
			var l := lo + ld * t
			if v.kind == "truck" and v.hole(l, v.door > time):
				into[v.id] = true; var t2 := _exit(l + ld * 0.02, ld)
				if not v.hole(l + ld * t2, v.door > time): best = t + t2; r = {"v": v.id, "l": l}
				continue
			best = t; r = {"v": v.id, "l": l}
			if v.kind == "truck":
				var vorn: int = v.seats[0 if l.x < 0.0 else Veh.BEI] if v.seats.size() > Veh.BEI else v.seats[0]
				if vorn >= 0 and l.z < -1.0 and l.y > 1.75 and l.y < 2.85 and (absf(l.x) > v.hw - 0.1 or l.z < -v.hl + 0.1): r = {"c": vorn}
			elif v.kind != "cool" and l.y > 1.05:
				for q in v.seats: if q >= 0: r = {"c": q}; break
	for c in chrs:
		if c == by or not c.alive: continue
		var cb := box_of(c)
		if cb >= 0:
			if not into.has(cb): continue
		elif c.veh >= 0 and (c.seat != 2 or vehs[c.veh].kind != "truck") and vehs[c.veh].kind != "moped": continue
		if D.mates(c.team, by.team): continue
		var rel: Vector3 = c.pos + Vector3(0, 0.95, 0) - o; var along := rel.dot(d)
		if along < 0 or along > best + 0.5: continue
		var q: Vector3 = o + d * along - c.pos; var hd := Vector2(q.x, q.z).length()
		if c.duck: q.y *= 1.42; if hd < 0.5 and q.y > 1.5: hd *= 0.9
		if q.y > 1.5 and q.y < 2.12 and hd < 0.36: best = along; r = {"c": c.id, "head": true}
		elif q.y > 0 and q.y <= 1.5 and hd < 0.5: best = along; r = {"c": c.id}
	if r.has("c") and D.mates(chrs[r.c].team, by.team): r = {}
	r.d = best; r.p = o + d * best; return r
# Entfernung bis zu einem Fahrzeug als fester Klotz, beim Eiswagen vorn mit niedriger Haube
func _wrack(v: Veh, o: Vector3, d: Vector3) -> float:
	var lo: Vector3 = v.to_local(o); var ld := d.rotated(Vector3.UP, -v.yaw); var tief := 0.2 if v.dead else 0.0
	if v.kind != "truck": return _slab(lo, ld, Vector3(-v.hw, 0.15, -v.hl), Vector3(v.hw, v.top - tief, v.hl))
	return minf(_slab(lo, ld, Vector3(-v.hw, 0.15, -2.0), Vector3(v.hw, v.top - tief, v.hl)), _slab(lo, ld, Vector3(-v.hw, 0.15, -v.hl), Vector3(v.hw, 1.75 - tief, -2.0)))
# Freie Sicht zwischen zwei Stellen, ohne Haus und ohne Wagen dazwischen? skip: diese Wagen zählen nicht
func free_line(a: Vector3, b: Vector3, skip: Array) -> bool:
	if not city.sees(a, b): return false
	var d := b - a; var l := d.length()
	if l < 0.2: return true
	d /= l
	for v in vehs:
		if skip.has(v.id) or not v.solid() or absf(v.pos.x - a.x) > 12 or absf(v.pos.z - a.z) > 12: continue
		# hin und zurück messen: nur wenn der Strahl wirklich durch den Wagen geht, nicht bloß an der Oberfläche beginnt
		var t := _wrack(v, a, d); if t < l and _wrack(v, b, -d) < l - t - 0.4: return false
	return true
# In welchem Eiswagen steckt die Figur drin? (-1 = draußen oder auf dem Dach)
func box_of(c: Chr) -> int:
	if c.veh >= 0: return c.veh if c.seat != 2 and vehs[c.veh].kind == "truck" else -1
	return c.roof if c.inside() and c.lp.z < 3.45 else -1   # auf der Stufe hinter der Tür steht man schon draußen
func _exit(o: Vector3, d: Vector3) -> float:
	var f := 1e9; var a := Vector3(-1.14, 0.78, -2.5); var b := Vector3(1.14, 2.86, 3.3)
	for i in 3: if absf(d[i]) > 1e-6: f = minf(f, maxf((a[i] - o[i]) / d[i], (b[i] - o[i]) / d[i]))
	return maxf(f, 0.0)
func _slab(o: Vector3, d: Vector3, a: Vector3, b: Vector3) -> float:
	var n := 0.0; var f := 1e9
	for i in 3:
		if absf(d[i]) < 1e-6:
			if o[i] < a[i] or o[i] > b[i]: return 1e9
			continue
		var t1 := (a[i] - o[i]) / d[i]; var t2 := (b[i] - o[i]) / d[i]
		n = maxf(n, minf(t1, t2)); f = minf(f, maxf(t1, t2))
	return n if f >= n else 1e9
func melee(c: Chr) -> void:
	if c.melee_t > 0 or not c.alive or c.veh >= 0 or not c.carry.is_empty() or c.roll > 0: return
	if not c.act.is_empty(): return
	c.held = ""; c.melee_t = D.MELEE.rate; ev(["melee", c.id]); var f := D.fwd(c.yaw)
	for o in chrs:
		if D.mates(o.team, c.team) or not o.alive or box_of(o) != box_of(c) or (o.veh >= 0 and box_of(o) < 0 and not (o.seat == 2 and vehs[o.veh].kind == "truck")): continue
		var d: Vector3 = o.pos - c.pos; var dy := absf(d.y); d.y = 0
		if d.length() < D.MELEE.reach and dy < 1.6 and d.normalized().dot(f) > 0.25 and (box_of(c) >= 0 or free_line(c.eye(), o.body(), [c.roof, o.roof, o.veh])):
			hurt(o, D.MELEE.dmg, c, "scoop"); knock(o, f * D.MELEE.push + Vector3(0, 4.5, 0)); return
	if c.peer != 0: for k in cust: if k.st != 6 and k.p.distance_to(c.pos) < D.MELEE.reach and (k.p - c.pos).normalized().dot(f) > 0.4: hurt_cust(k.id, D.MELEE.dmg, c); return
	for v in vehs:
		if v.dead or v.id == c.roof: continue
		var l: Vector3 = v.to_local(c.pos + f * 1.2)
		if absf(l.x) < v.hw + 0.3 and absf(l.z) < v.hl + 0.3: hurt_veh(v, 12, c, l); return
func knock(o: Chr, v: Vector3) -> void:
	if not o.alive: return
	if box_of(o) >= 0 and o.veh >= 0:
		if o.seat in [0, Veh.BEI]: return
		go_in(o, vehs[o.veh], Vector3(0.2, 0, 0.6))
	if o.veh >= 0: leave(o)
	ev(["knock", o.id, v]); apply_knock(o, v)
func apply_knock(o: Chr, v: Vector3) -> void:
	if not owns_chr(o): return
	if o.inside(): o.lp = Veh.room(o.lp + (Vector3(v.x, 0, v.z) * 0.08).rotated(Vector3.UP, -vehs[o.roof].yaw)); return
	if o.roof >= 0: o.vel = vehs[o.roof].vel3(); o.roof = -1
	o.climb = 0; o.grounded = false; o.vel += v
func bomb(c: Chr, dir: Vector3) -> void:
	if c.bombs <= 0 or not c.alive or (c.veh >= 0 and c.seat != 2) or not c.carry.is_empty() or c.cool > 0: return
	c.held = ""; c.bombs -= 1; c.cool = 0.6; _shot("bomb", c.pos + Vector3(0, 1.7, 0) + dir * 0.6, dir * 15.0 + Vector3(0, 4.5, 0) + c.vel * 0.5, c, D.BOMB.fuse); ev(["throw", c.id])

func hurt(c: Chr, dmg: float, by: Chr, how: String, head := false) -> void:
	if not c.alive or winner >= 0 or c.dv & 1: return
	if by and D.mates(by.team, c.team): return
	if is_safe(c):
		if by: ev(["safe", by.id])
		return
	if c.boost.has("armor"): dmg *= 0.65
	if c.roll > 0: dmg *= 0.5
	if owner[City.dist_at(c.pos)] == c.team: dmg *= 0.88
	if c.veh >= 0 and c.seat != 2: dmg *= 0.7
	c.hp -= dmg; c.hit_t = 0.0
	ev(["hit", c.id, by.id if by else -1, dmg, head])
	if c.hp <= 0: die(c, by, how)
func die(c: Chr, by: Chr, how: String) -> void:
	if c.veh >= 0: leave(c)
	c.alive = false; c.hp = 0; c.deaths += 1; c.act = {}; stats.kills += 1
	if by: by.kills += 1; rob(by, c.team, D.KILL_CUT); News.kill(self, c, by); if by.team >= 0 and by.team < D.N and by.team != c.team: lastby[c.team] = by.team
	if c.guest != "": gaeste.tot(c)
	var at := c.pos
	if c.inside():
		# im Wagen: bleibt dort liegen
		var v: Veh = vehs[c.roof]; c.roof = -1; c.in_veh = v.id; v.corpses.append(c.id); at = v.to_world(Vector3(0.12, 0, v.hl + 1.2)); at.y = 0; c.pos = v.to_world(Vector3(0, 0.8, 2.3))
	elif c.roof >= 0:
		# Leichen rutschen vom Dach neben den Wagen
		var v: Veh = vehs[c.roof]; c.roof = -1; var p := v.to_world(Vector3((v.hw + 0.9) * (1.0 if c.lp.x >= 0 else -1.0), 0, clampf(c.lp.z, -v.hl, v.hl))); p.y = 0; c.pos = free_spot(p, 0.4, c)
	if c.in_veh < 0: c.pos.y = city.floor_y(c.pos); at = c.pos
	c.vel = Vector3.ZERO
	if c.guest == "" and c.weapon != "pistol": drop(c.weapon, at, c.mag + c.res[c.weapon])
	for q in c.pockets(): drop(q[0], at, q[1])
	if c.bombs > 0: drop("bomb", at, c.bombs)
	_drop_carry(c); c.held = ""; c.items = []; c.bombs = 0; c.weapon = "pistol"; c.mag = 10; c.reload_t = 0; c.res = {"shotgun": 0, "smg": 0, "rifle": 0, "launcher": 0}
	ev(["die", c.id, by.id if by else -1, how])
func drop(k: String, p: Vector3, n := 1, spread := 1.0) -> void:
	var q := p + Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)) * spread; q.y = p.y; q = city.push(q, 0.3, p.y, 1); q.y = city.floor_y(q); ground.append({"id": nid(), "k": k, "n": n, "pos": q, "t": time})
	if ground.size() > 90: ground.pop_front()
func _drop_carry(c: Chr) -> void:
	if c.carry.is_empty(): return
	if c.carry.k == "corpse":
		var o: Chr = chrs[c.carry.a]; o.held_by = -1; o.roof = -1
		if c.inside() or c.in_veh >= 0: var w: Veh = vehs[c.roof if c.inside() else c.in_veh]; o.in_veh = w.id; w.corpses.append(o.id); o.pos = w.to_world(Vector3(0, 0.8, 2.3))
		else: o.pos = city.push(c.pos + D.fwd(c.yaw) * 0.6, 0.35, c.pos.y, 1.2); o.pos.y = city.floor_y(o.pos)
	else: drop("tub:" + c.carry.a, (c.pos + D.fwd(c.yaw) * 0.8) if not c.inside() and c.in_veh < 0 else vehs[c.roof if c.inside() else c.in_veh].to_world(Vector3(0.12, 0, 4.7)), c.carry.n, 0.2)
	c.carry = {}

# ================================================================ Fahrzeuge
func hurt_veh(v: Veh, dmg: float, by: Chr, l := Vector3.ZERO) -> void:
	if v.dead or winner >= 0: return
	if by and D.mates(v.team, by.team): return
	if by and by.guest != "": dmg *= D.SPY.veh
	if time < D.SAFE and v.team >= 0 and v.team < D.N and D.DSTART[City.dist_at(v.pos)] == v.team:
		if by: ev(["safe", by.id])
		return
	if v.kind == "cool" and not jagd: return   # erst ab der Jagd kann man ihn überfallen
	v.hurt = time
	if v.kind == "truck" and by:
		for p in v.parts:
			var sp: Vector3 = D.SLOTS[p.t][p.s][0]
			if sp.distance_to(l) < (1.1 if p.t == "plate" else 0.75):
				p.hp -= dmg
				if p.hp <= 0: v.parts.erase(p); drop("part:" + p.t, v.to_world(Vector3(signf(l.x) * 2, 0, l.z)), 1); ev(["partoff", v.id, p.t, p.s])
				ev(["vhit", v.id, v.to_world(l), true]); return
	if v.kind == "truck" and has_perk(v.team, "wagen"): dmg /= D.PERKS.wagen.k
	v.hp -= dmg; ev(["vhit", v.id, v.to_world(l) if l != Vector3.ZERO else v.pos + Vector3(0, 1.5, 0), false])
	if not v.sell.is_empty() and by: scare(v.pos, 9.0, by.team)
	if v.kind == "cool" and v.hp < v.maxhp * 0.45 and v.stolen < 6:
		for i in 6: drop("tub:" + D.NORMAL[rng.randi() % 4], v.pos, D.TUB_N, 3.0)
		v.stolen = 6; ev(["coolrob", v.pos, by.team if by else -1]); cool_back = time + 180
	if v.hp <= 0: boom(v, by)
func boom(v: Veh, by: Chr) -> void:
	v.dead = true; v.vel = Vector2.ZERO; stats.boom += 1; ev(["boom", v.id, by.id if by else -1])
	for i in v.seats.duplicate(): if i >= 0: var c: Chr = chrs[i]; leave(c); hurt(c, 70, by, "boom"); knock(c, Vector3(rng.randf_range(-5, 5), 9, rng.randf_range(-5, 5)))
	for c in chrs: if c.alive and c.roof == v.id and c.inside(): go_out(c)
	for c in chrs: if c.alive and (c.roof == v.id or c.pos.distance_to(v.to_world(Vector3(0, 0, v.hl + 1))) < 1.5): hurt(c, 50, by if by and by.team != c.team else null, "boom"); knock(c, Vector3(rng.randf_range(-5, 5), 10, rng.randf_range(-5, 5)))
	for o in v.corpses: chrs[o].in_veh = -1; chrs[o].pos = free_spot(v.pos + Vector3(rng.randf_range(-3, 3), 0, rng.randf_range(-3, 3)), 0.4, null, v.pos)
	v.corpses = []; v.sell = {}
	if v.kind == "truck":
		for t in v.tubs.slice(0, 3): drop("tub:" + t.f, v.pos, t.n, 3.0)
		if v.spr > 0: drop("sprinkles", v.pos, v.spr, 3.0)
		for w in v.arms: drop(w.k, v.pos, w.n, 3.0)
		rob(by, v.team, D.BOOM_CUT)
		if v.team >= 0 and v.team < D.N: safe_sig[v.team] = true
		v.tubs = []; v.arms = []; v.parts = []; v.sig = ""
	_explode(v.pos + Vector3(0, 1, 0), 5.0, 30, 60, by, v.id)
func _veh_rules(v: Veh, dt: float) -> void:
	v.driver_peer = chrs[v.seats[0]].peer if v.seats[0] >= 0 else 0
	if v.freeze > 0: v.freeze -= dt
	if v.dead:
		if v.kind in ["car", "moped"] and time - v.hurt > 90 and _far(v.home, 40) and not parked_at(v.home, v): v.dead = false; v.hp = v.maxhp; v.pos = v.home; v.yaw = v.home_yaw; v.team = -1; v.vel = Vector2.ZERO; v.wake = 1.0
		if v.kind == "truck" and time - v.hurt > 150 and _far(v.home, 25) and not parked_at(v.home, v):
			v.dead = false; v.setup("truck"); v.pos = v.home; v.yaw = v.home_yaw; v.team = -1; v.vel = Vector2.ZERO; v.wake = 1.0; v.waffles = 4; v.cups = 4; v.spr = 0; v.sig = ""; v.maxhp = 850; v.hp = 850; ev(["respawn", v.id])
		return
	if v.sig == "" and v.sig_t > 0 and time > v.sig_t and v.team >= 0 and v.team < D.N: v.sig = D.FAMS[v.team]; v.sig_t = 0; ev(["sigback", v.team])
	# Überfahren
	var sp := v.speed()
	if sp > 6.5:
		var dteam: int = chrs[v.seats[0]].team if v.seats[0] >= 0 else -9
		for c in chrs:
			if not c.alive or c.veh >= 0 or c.roof >= 0 or c.team == dteam or c.hit_t < 0.5 or c.pos.y > 1.0: continue
			var l: Vector3 = v.to_local(c.pos)
			if absf(l.x) < v.hw + 0.55 and absf(l.z) < v.hl + 0.7 and city.sees(v.pos + Vector3(0, 1.1, 0), c.pos + Vector3(0, 1.1, 0)):
				hurt(c, sp * 2.6, chrs[v.seats[0]] if v.seats[0] >= 0 else null, "car"); knock(c, v.vel3() * 0.7 + Vector3(0, 6, 0))
	# Verkaufen
	if not v.sell.is_empty():
		if v.speed() > 1.5 or v.pos.distance_to(v.sell.stop) > 5: stop_sell(v)
		elif v.sell.left > 0 and time > v.sell.next:
			var waiting := cust.filter(func(k): return k.veh == v.id and k.st < 2).size()
			if waiting <= sellers(v) + int(news == "hitze"): _spawn_cust(v); v.sell.left -= 1; v.sell.next = time + rng.randf_range(8, 11) * pow(0.72, v.count("waffle")) * (0.6 if sellers(v) > 1 else 1.0) * (News.EILE if news == "hitze" else 1.0)
			else: v.sell.next = time + 1.0
		elif v.sell.left <= 0 and cust.filter(func(k): return k.veh == v.id and k.st < 2).is_empty():
			stops.append({"p": v.sell.stop, "until": time + D.STOP_COOLDOWN}); ev(["stopdone", v.id]); v.sell = {}
func _far(p: Vector3, r: float) -> bool:
	for c in chrs: if c.alive and c.pos.distance_to(p) < r: return false
	return true
func crash(v: Veh, sp: float, p: Vector3) -> void:
	if not host: send_fn.call(["crash", v.id, sp, p]); return
	if v.ram_cd > 0: return
	v.ram_cd = 0.5; ev(["crash", v.id, sp, p])
	if sp > 11 and v.team != -1: v.hp = maxf(1, v.hp - (sp - 11) * 4)
func rammed(a: Veh, b: Veh, sp: float, p: Vector3) -> void:
	if not host: send_fn.call(["ram", a.id, b.id, sp, p]); return
	if a.ram_cd > 0: return
	a.ram_cd = 0.6; b.ram_cd = 0.6; ev(["crash", a.id, sp, p]); ev(["crash", b.id, sp, p])
	var ca: Chr = chrs[a.seats[0]] if a.seats[0] >= 0 else null; var cb: Chr = chrs[b.seats[0]] if b.seats[0] >= 0 else null
	if sp < 6 or (ca and cb and ca.team == cb.team): return
	var ab := a.vel.dot(Vector2(b.pos.x - a.pos.x, b.pos.z - a.pos.z).normalized()) >= -b.vel.dot(Vector2(b.pos.x - a.pos.x, b.pos.z - a.pos.z).normalized()); var hit := b if ab else a; var agr := a if ab else b; var dr := ca if ab else cb
	var d: float = (sp - 4) * 6.0 * Veh.KIND[agr.kind].m; var ram := agr.count("ram") > 0
	if dr: hurt_veh(hit, d * (2.0 if ram else 1.0), dr, hit.to_local(p)); agr.hp = maxf(1, agr.hp - d * (0.12 if ram else 0.4))
	for c in chrs: if c.alive and c.roof == hit.id and sp > 11: knock(c, Vector3(0, 5, 0) + (hit.pos - agr.pos).normalized() * 5)
func go_in(c: Chr, v: Veh, l := Veh.REAR) -> void:
	if c.veh >= 0: vehs[c.veh].seats[c.seat] = -1
	c.veh = -1; c.seat = -1; c.act = {}; c.roof = v.id; c.climb = 0; c.lp = Veh.room(l); c.pos = v.to_world(c.lp); c.vel = v.vel3(); c.grounded = true
	ev(["pos", c.id, c.pos, c.roof, c.lp, c.vel])
func go_out(c: Chr) -> void:
	var v: Veh = vehs[c.roof]; c.roof = -1; v.door = maxf(v.door, time + 1.6); c.act = {}
	var done := false; var back := v.hl + v.tail + 0.75
	for s in [Vector3(0.12, 0, back), Vector3(v.hw + 0.7, 0, 2.2), Vector3(-v.hw - 0.7, 0, 2.2)]:
		var p: Vector3 = v.to_world(s); p.y = 0
		if is_free(p, 0.4, c) and city.sees(v.pos + Vector3(0, 1, 0), p + Vector3(0, 1, 0)): c.pos = p; done = true; break
	if not done: var p := v.to_world(Vector3(0.12, 0, back)); p.y = 0; c.pos = free_spot(p, 0.4, c, v.pos)
	c.vel = v.vel3() * 0.6; c.grounded = true; ev(["pos", c.id, c.pos, -1, c.lp, c.vel])
# Platz nehmen; sitzt dort ein Bot aus dem Team, rückt er weiter
func take_seat(c: Chr, v: Veh, s: int) -> void:
	var o: int = v.seats[s]
	if o >= 0:
		var q: Chr = chrs[o]
		if q.peer != 0 or q.team != c.team: ev(["msg", c.id, "Da ist schon %s." % q.name]); return
		var n: int = Veh.BEI if s == 0 and v.kind == "truck" and v.seats[Veh.BEI] < 0 else v.free_seat()
		if n >= 0: v.seats[s] = -1; q.seat = n; v.seats[n] = o; ev(["enter", o, v.id, n])
		else: go_in(q, v, Vector3(0, 0, 1.5))
	enter(c, v, s)
# Wo man aussteigt: neben der eigenen Tür, ist dort kein Platz, ein Stück davor oder dahinter, erst zuletzt woanders
func _aus(v: Veh, seat: int) -> Array:
	var sx := 1.0 if (seat == Veh.BEI if v.kind == "truck" else seat == 1) else -1.0; var z: float = {"truck": -1.15, "cool": -1.6, "moped": 0.2}.get(v.kind, 0.1 if seat < 2 else 0.9); var o: Array = []
	if v.kind == "truck" and seat in [1, 3]: sx = 1.0; z = 0.6
	for x in [0.6, 0.45]: for dz in [0.0, 0.5, -0.5, 1.0, -1.0, 1.6]: o.append(Vector3(sx * (v.hw + x), 0, z + dz))
	return o + [Vector3(-sx * (v.hw + 0.7), 0, z), Vector3(0, 0, v.hl + v.tail + 0.8), Vector3(0, 0, -v.hl - v.nose - 0.8)]
# Vorne einsteigen: ans Steuer, sitzt da schon ein Mensch, auf den Beifahrersitz
func front(c: Chr, v: Veh) -> void:
	for i in [0, Veh.BEI]:
		if v.seats[i] < 0 or (chrs[v.seats[i]].peer == 0 and chrs[v.seats[i]].team == c.team): take_seat(c, v, i); return
	ev(["msg", c.id, "Vorne ist kein Platz mehr. Geh hinten rein."])
# Durch die Luke aufs Dach und wieder hinein
func hatch(c: Chr) -> void:
	var v: Veh = vehs[c.roof]
	var p := v.to_world(LUKE)
	if city.ceil_y(p, v.top + 0.2) < v.top + 1.8: ev(["msg", c.id, "Über dem Wagen ist kein Platz."]); return
	c.act = {}; ev(["pos", c.id, p, v.id, Vector3(LUKE.x, v.top - 1.0, LUKE.z), v.vel3()]); ev(["luke", c.id, v.id]); up_hatch(c, v)
func up_hatch(c: Chr, v: Veh) -> void: c.roof = v.id; c.lp = Vector3(LUKE.x, v.top - 1.0, LUKE.z); c.pos = v.to_world(c.lp); c.climb = 0.32; c.climb_to = LUKE; c.vel = v.vel3(); c.grounded = false
const LUKE := Vector3(0, 3.12, 0.9)
func leave(c: Chr) -> void:
	if c.veh < 0: return
	var v: Veh = vehs[c.veh]; v.seats[c.seat] = -1; var seat := c.seat; var up := c.seat == 2 and v.kind == "truck"
	c.veh = -1; c.seat = -1
	if up: c.roof = v.id; c.lp = Vector3(0, v.top, 0.9); c.pos = v.to_world(c.lp)
	else:
		var done := false; c.roof = -1
		for s in _aus(v, seat):
			var p: Vector3 = v.to_world(s); p.y = 0
			if is_free(p, 0.4, c) and city.sees(v.pos + Vector3(0, 1, 0), p + Vector3(0, 1, 0)): c.pos = p; done = true; break
		if not done: var p := v.to_world(Vector3(-v.hw - 0.7, 0, 0)); p.y = 0; c.pos = free_spot(p, 0.4, c, v.pos)
		c.vel = v.vel3() * 0.6; c.grounded = true
	c.act = {}; ev(["pos", c.id, c.pos, c.roof, c.lp, c.vel])
func enter(c: Chr, v: Veh, s: int) -> void:
	if v.dead or not c.alive or v.seats[s] >= 0 or not c.carry.is_empty(): return
	if c.veh >= 0: vehs[c.veh].seats[c.seat] = -1
	c.veh = v.id; c.seat = s; c.roof = -1; v.seats[s] = c.id; c.act = {}; ev(["enter", c.id, v.id, s])
	if v.team < 0 and v.kind != "cool":
		if v.kind == "truck":
			var old := truck_of(c.team); v.team = c.team
			if old: old.team = -1 if old != v else c.team
			_foreign_sig(v)
			if v.sig == "": v.sig_t = time + D.SIG_BACK
			ev(["newtruck", c.team, v.id])
		else: v.team = c.team
	elif v.kind == "truck" and v.team != c.team and s == 0:
		# Gegnerwagen geklaut: gehört jetzt uns
		var lost := v.team; ev(["steal", c.team, lost, v.id]); stats.steal += 1; var old := truck_of(c.team); v.team = c.team
		if old: old.team = -1; old.sell = {}; ev(["swap", old.id])
		for i in v.seats.size(): if v.seats[i] >= 0 and chrs[v.seats[i]].team != c.team: leave(chrs[v.seats[i]])
		if lost >= 0 and lost < D.N: safe_sig[lost] = true
		_foreign_sig(v)
		if v.sig == "": v.sig_t = time + D.SIG_BACK
# Fremde Signature geht leer wie jede andere Sorte, nur die eigene nicht
func _foreign_sig(v: Veh) -> void:
	if v.sig != "" and v.sig != D.FAMS[v.team]: v.tubs.append({"f": v.sig, "n": D.TUB_N}); v.sig = ""
func swap_seat(c: Chr, s := -1) -> void:
	# Steht ein Mitspieler schon am Fenster, stellt man sich daneben
	var tv: Veh = vehs[c.roof] if c.inside() else vehs[c.veh] if c.veh >= 0 else null
	if s == 1 and tv and tv.kind == "truck" and tv.seats[1] >= 0 and tv.seats[1] != c.id and chrs[tv.seats[1]].peer != 0 and chrs[tv.seats[1]].team == c.team: s = 3
	if c.inside():
		var w: Veh = vehs[c.roof]
		if w.team == c.team: take_seat(c, w, clampi(s, 0, 4) if s >= 0 else maxi(0, w.free_seat()))
		return
	if c.veh < 0: return
	var v: Veh = vehs[c.veh]
	if s < 0:
		for i in range(1, v.seats.size()):
			var q := (c.seat + i) % v.seats.size()
			if v.seats[q] < 0: s = q; break
	if s < 0 or s >= v.seats.size(): return
	var o: int = v.seats[s]
	if o >= 0:
		if chrs[o].peer != 0: return
		chrs[o].seat = c.seat; v.seats[c.seat] = o   # Bot tauscht den Platz
	else: v.seats[c.seat] = -1
	c.seat = s; v.seats[s] = c.id; ev(["enter", c.id, v.id, s])

# ================================================================ Eis verkaufen
func music(c: Chr) -> void:
	if c.veh < 0 or vehs[c.veh].kind != "truck": return
	var v: Veh = vehs[c.veh]
	if not v.sell.is_empty(): stop_sell(v); return
	var why := sell_block(v)
	if why != "": ev(["msg", c.id, why]); return
	v.sell = {"left": News.kunden(self), "next": time + 2.5, "stop": v.pos, "n": 0, "slots": [], "typen": []}; ev(["music", v.id])
	# der wievielte Kunde verrückt ist
	var an: int = D.ODD_N[rng.randi() % D.ODD_N.size()]
	while v.sell.slots.size() < an:
		var p := rng.randi() % News.kunden(self)
		if not v.sell.slots.has(p): v.sell.slots.append(p)
	if c.peer != 0 and c.seat in [0, Veh.BEI] and v.seats[1] < 0: swap_seat(c, 1)   # hinten ist niemand: gleich selbst ans Fenster
	var d := City.dist_at(v.pos); var o: int = owner[d]
	if o >= 0 and o != v.team: attack[d] = [time, v.team]; ev(["attack", o, d, v.team])
func sell_block(v: Veh) -> String:
	if v.speed() > 1.5: return "Erst anhalten, dann verkaufen."
	var d := City.dist_at(v.pos)
	if time < D.SAFE and D.DSTART[d] >= 0 and D.DSTART[d] != v.team: return "In den ersten %d Sekunden sind Startviertel sicher." % int(D.SAFE)
	for q in stops: if q.p.distance_to(v.pos) < D.STOP_RADIUS: return "Hier hat gerade keiner Lust auf Eis. Fahrt ein Stück weiter."
	if not city.clear(queue_pos(v, 0), 0.3): return "Vor dem Verkaufsfenster ist kein Platz. Stellt den Wagen etwas anders hin."
	if v.tubs.is_empty() and v.sig == "": return "Ihr habt kein Eis. Holt Kübel im Supermarkt oder Lager."
	if v.waffles + v.cups <= 0: return "Ihr habt keine Waffeln und Becher mehr. Gibt es im Supermarkt."
	return ""
func stop_sell(v: Veh) -> void:
	if v.sell.is_empty(): return
	if v.sell.left < News.kunden(self): stops.append({"p": v.sell.stop, "until": time + D.STOP_COOLDOWN * (0.35 if v.sell.left > 0 else 1.0)})
	v.sell = {}; ev(["musicoff", v.id])
	for k in cust: if k.veh == v.id and k.st < 2: k.st = 3; k.t = 0.0
func _spawn_cust(v: Veh) -> void:
	var p := Vector3.ZERO
	# nur dort loslaufen, von wo aus man auch wirklich zum Fenster kommt
	var at := _queue(v, 0); var way := PackedVector3Array(); var fall := Vector3.INF
	for i in 24:
		var a := rng.randf() * TAU; p = v.pos + Vector3(cos(a), 0, sin(a)) * rng.randf_range(11, 18)
		if not is_free(p, 0.6) or (i < 12 and not city.sees(p + Vector3(0, 1, 0), v.to_world(Vector3(3, 1, 0.6)))): continue
		way = city.walk_path(p, at); var l := City._len(way)
		if way.size() < 2 or way[-1].distance_to(at) > 2.3: continue
		if l < 34.0: fall = p; break
		if fall == Vector3.INF: fall = p
	p = fall if fall != Vector3.INF else free_spot(at, 0.4)
	var d := City.dist_at(v.pos); var f: String = D.NORMAL[rng.randi() % 4]
	if rng.randf() < 0.22: f = D.DLIKE[d]
	var o: int = owner[d]
	if o >= 0 and rng.randf() < 0.3: f = D.FAMS[o]
	elif v.sig != "" and rng.randf() < 0.2: f = v.sig
	# meistens will man etwas, das es hier auch gibt
	var have: Array = v.tubs.map(func(t): return t.f)
	if v.sig != "" and news != "hitze": have.append(v.sig)   # bei Hitze schmilzt die Signature nicht, sie soll kein Freifahrtschein sein
	if not have.has(f) and rng.randf() < 0.75 and have.size(): f = have[rng.randi() % have.size()]
	# ein oder zwei verrückte Kunden je Halt, nie zweimal derselbe. nach: einer kam nicht durch, dafür kommt ein anderer
	var odd := ""; var nr: int = v.sell.get("n", 0); v.sell.n = nr + 1
	if v.sell.get("slots", []).has(nr) or v.sell.get("nach", false):
		if not v.sell.slots.has(nr): v.sell.nach = false
		odd = _pick_odd(v); v.sell.get_or_add("typen", []).append("team" if odd.begins_with("team") else odd)
	if dev_odd != "": odd = dev_odd if dev_odd != "-" else ""
	if odd == "killer": gaeste.war[v.team] = true
	var sp := -1; if odd == "spion": var sl := spy_fams("spion", v.team); sp = sl[rng.randi() % sl.size()] if sl.size() else posmod(v.team + 1, D.N)
	if odd in ["eilig", "fress", "suff"] and have.size() and not have.has(f): f = have[rng.randi() % have.size()]
	cust.append({"id": nid(), "p": city.push(p, 0.4, 0, 1.5), "st": 0, "want": [f, rng.randi() % 2, true if odd == "promi" else v.spr > 0 if odd == "eilig" else rng.randf() < 0.3], "look": rng.randi(), "t": 0.0, "veh": v.id, "y": 0.0, "q": -1, "odd": odd, "wants": []})
	if odd == "fress": _mehr(cust[-1], v)
	if sp >= 0: cust[-1].sp = sp; ev(["spysent", sp, false])
	elif odd.begins_with("team"): ev(["spysent", int(odd.substr(4)), true])
# Wie viele gerade am Fenster stehen, mindestens einer
# Der Vielfraß will zwei oder drei verschiedene Eis auf einmal
func _mehr(k: Dictionary, v: Veh) -> void:
	var l: Array = v.tubs.map(func(t): return t.f); if v.sig != "": l.append(v.sig)
	k.wants = [k.want]; var n := rng.randi_range(D.ODDS.fress.min, D.ODDS.fress.max)
	for i in 30:
		if k.wants.size() >= n or l.is_empty(): break
		var w := [l[rng.randi() % l.size()], rng.randi() % 2, rng.randf() < 0.3]
		if k.wants.all(func(x): return x[0] != w[0] or (i > 15 and x[1] != w[1])): k.wants.append(w)
# Welche seiner Bestellungen passt zu diesem Eis? Sonst die erste
static func want_for(k: Dictionary, f: String, cup: int) -> Array:
	for w in k.get("wants", []): if w[0] == f and w[1] == cup: return w
	return k.want
func sellers(v: Veh) -> int: return 2 if v.seats.size() > 3 and v.seats[1] >= 0 and v.seats[3] >= 0 else 1
static func patience(k: Dictionary) -> float: return D.ODDS.get(k.get("odd", ""), {}).get("wait", D.PATIENCE)
func queue_pos(v: Veh, i: int) -> Vector3: return v.to_world(Vector3(2.5 + i * 0.15, 0, 0.6 + i * 1.25))
# Plätze der Schlange vor dem Fenster. Steht dort eine Laterne oder ein Auto, rückt der Platz daneben
var _queues := {}
func _queue(v: Veh, i: int) -> Vector3:
	var q: Dictionary = _queues.get(v.id, {})
	var two := sellers(v) > 1
	if q.is_empty() or q.stop.distance_to(v.pos) > 0.3 or q.two != two:
		q = {"stop": v.pos, "l": [], "two": two}; _queues[v.id] = q
		for n in 4:
			var best := queue_pos(v, n) if not two else v.to_world(Vector3(2.5 + maxi(0, n - 1) * 0.15, 0, [0.0, 1.2, 2.45, 3.7][n])); var found := false
			for x: float in [0.0, 0.5, 1.0, -0.3]:
				for z: float in [0.0, 0.5, -0.5, 1.0, -1.0, -1.6, -2.4, -3.2]:
					var p := best + v.to_world(Vector3(x, 0, z)) - v.pos
					if is_free(p, 0.4) and q.l.all(func(o): return o.distance_to(p) > 0.95): best = p; found = true; break
				if found: break
			q.l.append(best if found else free_spot(best, 0.4))
	return q.l[mini(i, 3)]
# Ein Kunde geht: auf dem Wegenetz, um Wagen herum, nie durch etwas hindurch
func _cust_walk(k: Dictionary, goal: Vector3, sp: float, dt: float) -> void:
	k.re = k.get("re", 0.0) - dt; var old: Vector3 = k.p
	if k.re <= 0.0 or not k.has("path"): k.path = tidy(city.walk_path(k.p, goal)); k.pi = 0; k.re = 4.0; k.fine = false
	var P: PackedVector3Array = k.path
	while k.pi < P.size() - 1 and Vector2(P[k.pi].x - k.p.x, P[k.pi].z - k.p.z).length() < (0.35 if k.fine else 0.9): k.pi += 1
	var q := goal if P.is_empty() or (k.pi >= P.size() - 1 and not k.fine) or k.p.distance_to(goal) < 0.6 else P[k.pi]
	if k.fine and k.pi >= P.size() - 1 and k.p.distance_to(P[-1]) < 0.4: k.re = 0.0
	if not k.fine: q = bots.around(k.p, q)
	var d: Vector3 = q - k.p; d.y = 0; var l := d.length()
	if l > 0.02:
		k.p += d / l * minf(sp * dt, l); k.y = lerp_angle(k.y, D.yaw_of(d), 1 - exp(-10 * dt))
	_cust_push(k, old)
	# kommt nicht vom Fleck: feiner Weg um das Hindernis
	if not k.has("mark") or k.p.distance_to(k.mark) > 0.7: k.mark = k.p; k.slow = 0.0
	k.slow += dt
	if k.slow > 1.2: k.slow = 0.0; k.mark = k.p; k.path = detour(k.p, goal); k.pi = 0; k.re = 3.0; k.fine = k.path.size() > 1
func _cust_push(k: Dictionary, old: Vector3) -> void:
	var p: Vector3 = k.p
	for o in chrs:
		var dx: float = p.x - o.pos.x; if dx > 0.6 or dx < -0.6 or not o.alive or o.veh >= 0 or o.roof >= 0 or o.pos.y > 1.2: continue
		var dz: float = p.z - o.pos.z; var l := sqrt(dx * dx + dz * dz)
		if l < 0.6 and l > 0.01: p.x += (dx - dz * 0.4) / l * (0.6 - l); p.z += (dz + dx * 0.4) / l * (0.6 - l)
	for o in cust:
		if o.id == k.id: continue
		var dx: float = p.x - o.p.x; if dx > 0.6 or dx < -0.6: continue
		var dz: float = p.z - o.p.z; var l := sqrt(dx * dx + dz * dz)
		if l < 0.6 and l > 0.01: var w := 0.0 if k.st == 1 else (0.5 if o.st != 1 else 1.0); p.x += (dx - dz * 0.5) / l * (0.6 - l) * w; p.z += (dz + dx * 0.5) / l * (0.6 - l) * w
	p = city.push(p, 0.35, 0, 1.6)
	if city.push(p, 0.35, 0, 1.6).distance_to(p) > 0.02 and city.push(old, 0.35, 0, 1.6).distance_to(old) < 0.03: p = old
	var q := shove(p, 0.35)
	if q != p:
		p = city.push(q, 0.35, 0, 1.6)
		if p != q and shove(p, 0.3) != p: p = free_spot(p, 0.36)
	k.p = p
func _customers(dt: float) -> void:
	# Plätze am Fenster: Wer schon bestellt hat, behält seinen. Nach dem Wegschicken bleibt es kurz leer
	var idx := {}
	for k in cust:
		if k.st >= 2: continue
		if not idx.has(k.veh): idx[k.veh] = {}
		if k.st == 1 and k.q >= 0 and k.q < sellers(vehs[k.veh]) and not idx[k.veh].has(k.q): idx[k.veh][k.q] = k.id
	for k in cust.duplicate():
		k.t += dt; var sp := 3.2; var goal: Vector3 = k.p
		if k.st == 6:
			if k.t > 7.0: cust.erase(k)
			continue
		if k.odd.begins_with("team") and _alarm(k, dt): gaeste.flieht(k); continue
		if k.st < 2:
			var v: Veh = vehs[k.veh]
			if v.dead or v.sell.is_empty(): k.st = 3; k.t = 0.0; continue
			var i := 0; var used: Dictionary = idx[k.veh]; var n := sellers(v)
			var voll: bool = k.st == 0 and cust.any(func(o): return o.veh == k.veh and o.st == 1 and o.odd == "fress")   # der Vielfraß versperrt das ganze Fenster
			if k.st == 1 and used.get(k.q, -1) == k.id: i = k.q
			else:
				i = 2 if voll else n if time < v.sell.get("pause", 0.0) else 0
				while used.has(i): i += 1
				used[i] = k.id
			if k.st == 1 and k.odd == "wankel" and k.t > D.ODDS.wankel.change:
				# sieht etwas Besseres in der Auslage
				if k.has("alt") or rng.randf() >= D.ODDS.wankel.twice: k.odd = "wankel2"   # selten überlegt er es sich zweimal
				var l: Array = v.tubs.map(func(t): return t.f).filter(func(f): return f != k.want[0]); if v.sig != "" and v.sig != k.want[0]: l.append(v.sig)
				if l.size(): k.alt = [k.want, time]; k.want = [l[rng.randi() % l.size()], k.want[1], k.want[2]]; k.t = 0.0; ev(["change", k.id])
			if k.st == 1 and k.odd == "dieb" and k.t > D.ODDS.dieb.look: k.odd = "dieb2"; k.t = 0.0; ev(["reach", v.team, k.id])
			if k.st == 1 and k.odd == "dieb2" and k.t > D.ODDS.dieb.grab: _klau(k, v); continue
			if k.st == 1 and k.odd == "suff" and k.t > D.ODDS.suff.after and not k.has("wach"):
				k.wach = k.t
				if rng.randf() < D.ODDS.suff.sleep: k.odd = "suff2"; k.t = 0.0; ev(["sleep", k.id])
			if k.st == 1 and k.t > patience(k):
				k.st = 4; k.t = 0.0; ev(["impatient", k.id])
				if k.odd in ["kontrolle", "influ"]: _inspect(k, v, false)
				continue
			if k.st == 1 and k.odd == "oma2" and k.t > D.ODDS.oma.count: _oma(k, v); continue
			k.q = i; goal = _queue(v, i); var reach := k.p.distance_to(goal) as float
			if reach < 0.35 or (reach < 1.1 and k.get("slow", 0.0) > 0.7):
				if k.st == 0 and i < n: k.st = 1; k.t = 0.0; k.war = true; ev(["order", k.id])
				k.y = lerp_angle(k.y, v.yaw + PI / 2, 1 - exp(-10 * dt)); k.wait = 0.0; _cust_push(k, k.p)
				if reach < 0.35: continue
			elif k.st == 1 and i >= n: k.st = 0
			# Weg ganz versperrt: Kunde gibt auf, dafür kommt ein anderer
			k.wait = k.get("wait", 0.0) + dt
			if k.st == 0 and k.wait > 20.0: k.st = 3; k.t = 0.0; notkunde += 1; if v.sell.get("neu", 0) < 2: v.sell.neu = v.sell.get("neu", 0) + 1; v.sell.left += 1; v.sell.next = maxf(v.sell.next, time + 2.0); v.sell.nach = v.sell.get("nach", false) or k.odd != ""
		else:
			sp = 3.4 if k.st in [2, 4] and k.odd.begins_with("team") else 2.4 if k.st == 2 else 2.9 if k.st == 4 else D.ODDS.dieb.speed if k.st == 5 else 5.5
			if k.odd == "spion" and k.st != 3 and k.t > D.ODDS.spion.after and not k.has("told"): k.told = true; _betray(vehs[k.veh], k.get("sp", -1))
			if k.st == 5 and _catch(k): continue
			if k.odd == "falsch" and k.st == 2 and k.t > D.ODDS.falsch.after and k.has("fake"): var ft: int = vehs[k.veh].team; if ft >= 0 and ft < D.N: var n := mini(k.fake, money[ft]); money[ft] -= n; ev(["fake", ft, n, k.id]); k.erase("fake"); k.odd = "falsch2"; k.erase("away")   # bummelt danach noch in der Nähe herum
			if k.odd == "killer" and k.st == 2 and k.t > D.KILL.draw and alive_n(vehs[k.veh].team) > 1:
				var kc := gaeste.spawn("killer", D.KILLER, k.p, k.y, vehs[k.veh].team, "killer|%d" % k.look, D.KILL.hp); kc.first = k.get("by", -1); kc.cool = 0.1; kc.yaw = vehs[k.veh].yaw + PI / 2
				cust.erase(k); ev(["killer", vehs[k.veh].team]); continue
			if k.t < (1.0 if k.st == 2 else 0.8 if k.st == 4 else 0.0): k.y = lerp_angle(k.y, vehs[k.veh].yaw + PI / 2, 1 - exp(-10 * dt)); _cust_push(k, k.p); continue   # kurz stehen: nehmen und kosten, oder schimpfen
			if k.t > (D.ODDS.dieb.dur if k.st == 5 else D.SPY.leave if k.odd.begins_with("team") and k.has("war") else 16.0 if k.has("bonk") else D.ODDS.falsch.after + D.ODDS.falsch.stay if k.odd == "falsch2" else 8.0) or (k.odd.begins_with("team") and k.has("war") and k.t > 8.0 and _weit(k)):
				# Der Spion eines Teams ist unerkannt weg. War er noch gar nicht am Fenster, weiß er auch nichts
				if k.odd.begins_with("team") and k.has("war"): var m: int = vehs[k.veh].team; ev(["spyaway", m, int(k.odd.substr(4))]); gaeste.angriff(int(k.odd.substr(4)), m)
				if k.st == 5: ev(["escaped", vehs[k.veh].team, k.tub.f])
				cust.erase(k); continue
			if k.has("bonk") and k.bonk != Vector3.INF:
				if not k.has("au") and k.p.distance_to(k.bonk) < 0.95: k.au = time; ev(["bonk", k.id, k.bonk])
				if k.has("au"):
					if time - k.au < 1.4: _cust_push(k, k.p); continue
					k.bonk = Vector3.INF; k.erase("away")
			if (k.st == 5 or k.odd == "falsch2" or k.odd.begins_with("team")) and k.has("away") and k.p.distance_to(k.away) < 2.0: k.erase("away")
			if not k.has("away"):
				# weg vom Wagen, irgendwohin, wo man auch hinkommt
				var a: Vector3 = k.p - vehs[k.veh].pos; a.y = 0; a = a.normalized(); k.away = k.p; k.re = 0.0
				if k.odd.begins_with("team") and k.st != 3:
					# der Spion geht ganz weg, zurück zu seinem Team
					for i in 20:
						var g: Vector3 = city.spots[rng.randi() % city.spots.size()].p; var gl: float = g.distance_to(vehs[k.veh].pos)
						if gl > D.SPY.away + 10 and gl < 190 and City._len(city.walk_path(k.p, g)) < gl * 1.6: k.away = g; break
					goal = k.away; _cust_walk(k, goal, sp, dt); continue
				if k.odd == "falsch2" and k.st == 2:
					for i in 8:
						var g := city.push(vehs[k.veh].pos + Vector3.FORWARD.rotated(Vector3.UP, rng.randf() * TAU) * rng.randf_range(8, 18), 0.5, 0, 1.6)
						if city.clear(g, 0.45) and City._len(city.walk_path(k.p, g)) < 40.0: k.away = g; break
					goal = k.away; _cust_walk(k, goal, sp, dt); continue
				if k.odd == "suff" and k.st == 2 and not k.has("bonk"):
					# läuft geradewegs gegen die nächste Laterne
					var ld: float = D.ODDS.suff.lamp; k.bonk = Vector3.INF
					for q in city.lamps: if q.distance_to(k.p) < ld and q.distance_to(k.p) > 3.0 and City._len(city.walk_path(k.p, q)) < q.distance_to(k.p) * 1.4 + 1.0: ld = q.distance_to(k.p); k.bonk = q
					if k.bonk != Vector3.INF: k.away = k.bonk + (k.p - k.bonk).normalized() * 0.55; goal = k.away; _cust_walk(k, goal, sp, dt); continue
				for i in 8:
					var g := city.push(k.p + a.rotated(Vector3.UP, 0.4 * sin(k.id) + (i / 2) * 0.55 * (1.0 if i % 2 else -1.0)) * (sp * 7.0 - i), 0.5, 0, 1.6)
					if city.clear(g, 0.45) and City._len(city.walk_path(k.p, g)) < sp * 11.0: k.away = g; break
			goal = k.away
		if k.odd.begins_with("oma"): sp *= D.ODDS.oma.sp
		_cust_walk(k, goal, sp, dt)
func front_cust(v: Veh) -> Dictionary:
	for k in cust: if k.veh == v.id and k.st == 1 and k.odd != "oma2": return k
	return {}
func at_front(v: Veh) -> Array: return cust.filter(func(k): return k.veh == v.id and k.st == 1 and k.odd != "oma2")
# Spion: Ein zufälliges Gegnerteam sieht den Wagen eine Weile auf der Karte. Das verratene Team erfährt nichts
var tips := {}                 # Team -> {v, until}
var spied := {"spion": {}, "team": {}}   # welche Teams schon einen erfolgreichen Spion hatten, getrennt nach Art
# Welche Teams jetzt einen Spion zum Wagen von mark schicken können: Erst wenn alle noch lebenden einen hatten, geht es von vorne los
func spy_fams(kind: String, mark: int) -> Array:
	var da := range(D.N).filter(func(t): return not out[t]); var l := da.filter(func(t): return not spied[kind].has(t))
	if l.is_empty(): l = da
	return l.filter(func(t): return t != mark and not cust.any(func(k): return k.get("sp", -1) == t if kind == "spion" else k.odd == "team%d" % t) and not (kind == "team" and chrs.any(func(c): return c.gk == "spion" and c.alive and c.team == D.GAST + t)))
func spy_done(kind: String, t: int) -> void:
	if range(D.N).all(func(x): return out[x] or spied[kind].has(x)): spied[kind].clear()
	spied[kind][t] = true
func _betray(v: Veh, best: int) -> void:
	if v.dead or v.team < 0 or v.team == best: return
	if best < 0:
		var l := spy_fams("spion", v.team)
		if l.is_empty(): return
		best = l[rng.randi() % l.size()]
	if out[best]: return
	spy_done("spion", best); tips[best] = {"v": v.id, "until": time + D.ODDS.spion.dur}; ev(["spy", v.team, best, v.id])
# Dieb: Wer vom bestohlenen Team nah genug herankommt, hat ihn
func _catch(k: Dictionary) -> bool:
	if k.t < 1.5: return false      # kleiner Vorsprung
	var tm: int = vehs[k.veh].team
	for c in chrs:
		if c.team != tm or not c.alive or c.veh >= 0 or c.pos.distance_to(k.p) > 1.7: continue
		k.st = 4; k.t = 0.0; ev(["caught", tm, k.id, k.tub.f]); _zurueck(k); return true
	return false
# Der Dieb nimmt einen zufälligen Kübel, die Signature nur ganz selten
func _klau(k: Dictionary, v: Veh) -> void:
	if v.sig == D.FAMS[v.team] and rng.randf() < D.ODDS.dieb.sig: k.tub = {"f": v.sig, "n": D.TUB_N, "sig": true}; v.sig = ""; v.sig_t = time + D.SIG_BACK
	elif v.tubs.size(): k.tub = v.tubs.pop_at(rng.randi() % v.tubs.size())
	else: k.st = 4; k.t = 0.0; return
	k.st = 5; k.t = 0.0; ev(["thief", v.team, k.id, k.tub.f])
# Dieb erwischt: Der Kübel steht mit allem, was drin war, wieder im Wagen
func _zurueck(k: Dictionary) -> void:
	var v: Veh = vehs[k.veh]; if not k.has("tub") or v.dead: return
	if k.tub.has("sig"):
		if v.sig == "": v.sig = k.tub.f; v.sig_t = 0.0
	else: v.tubs.append(k.tub)
	k.erase("tub")
# Den eingeschlafenen Kunden anstupsen
func wake(c: Chr, kid: int) -> void:
	if not c.at_window(): return
	for k in cust: if k.id == kid and k.veh == c.veh and k.odd == "suff2" and k.st == 1: k.odd = "suff"; k.t = k.wach; ev(["wake", k.id, k.t]); return
func _inspect(k: Dictionary, v: Veh, good: bool, bad := 0.0) -> void:
	ev(["inspect", v.team, k.id, good, k.odd])
	if not good: popular(City.dist_at(v.pos), v.team, bad if bad < 0 else D.ODDS[k.odd].bad)
func _pick_odd(v: Veh) -> String:
	var leute: bool = time > D.LEUTE_AB and chrs.any(func(c): return c.team == v.team and c.peer != 0); var fams := spy_fams("team", v.team)
	var l := D.ODD_PICK.filter(func(o): return not v.sell.get("typen", []).has(o) and (leute or not D.ODDS[o].get("leute", false)) and (o != "team" or fams.size() > 0) and (o != "dieb" or v.tubs.size() > 0) and (o != "spion" or spy_fams("spion", v.team).size() > 0) and (o != "killer" or (not gaeste.war.has(v.team) and alive_n(v.team) > 1))); var sum := 0.0
	for o in l: sum += D.ODDS[o].get("w", 1.0)
	var x := rng.randf() * sum
	for o in l:
		x -= D.ODDS[o].get("w", 1.0)
		if x <= 0: return "team%d" % fams[rng.randi() % fams.size()] if o == "team" else o
	return "promi"
# Oma hat fertig gezählt: Sie zahlt und erzählt, wen sie gesehen hat
func _oma(k: Dictionary, v: Veh) -> void:
	money[v.team] += k.pay[0]; popular(City.dist_at(v.pos), v.team, k.pay[2]); k.st = 2; k.t = 0.9; ev(["omapay", v.team, k.id, k.pay[0], k.pay[1]]); var o: Veh = vehs[v.seen] if v.seen >= 0 else null
	if o == null or o.dead or o.team < 0 or o.team == v.team: ev(["oma", v.team, -1, 0]); return
	tips[v.team] = {"v": o.id, "until": time + 20.0, "m": true}; ev(["oma", v.team, o.team, City.dist_at(o.pos)])
func _nearest(v: Veh) -> Veh:
	var best: Veh = null; var bd := 1e9
	for o in vehs:
		if o.kind != "truck" or o.dead or o.team < 0 or o.team >= D.N or o.team == v.team or out[o.team]: continue
		var l: float = o.pos.distance_to(v.pos)
		if l < bd: bd = l; best = o
	return best
# Ist der Spion weit genug von allen aus dem Wagen weg?
func _weit(k: Dictionary) -> bool:
	for c in chrs: if c.alive and c.team == vehs[k.veh].team and c.pos.distance_to(k.p) < D.SPY.away: return false
	return true
# Merkt der Spion, dass jemand auf ihn zielt?
func _alarm(k: Dictionary, dt: float) -> bool:
	var tm: int = vehs[k.veh].team; var hit := false; var m: Vector3 = k.p + Vector3(0, 1.1, 0)
	if k.get("sus", 0.0) < 5.0:
		for c in chrs:
			if c.peer == 0 or c.team != tm or not c.alive or not (c.aim or c.fire) or not c.carry.is_empty() or (c.veh >= 0 and c.seat != 2) or c.inside(): continue
			var d: Vector3 = m - c.eye(); var l := d.length()
			if l < 45 and c.aimdir().angle_to(d) < atan(0.7 / maxf(l, 0.5)) + 0.05 and city.sees(c.eye(), m): hit = true; break
	k.sus = k.get("sus", 0.0) + dt if hit or k.get("sus", 0.0) >= 5.0 else maxf(0.0, k.get("sus", 0.0) - dt)
	return k.sus > 0.3
func _ray_cust(o: Vector3, d: Vector3, maxd: float) -> Dictionary:
	var r := {}
	for k in cust:
		if k.st == 6: continue
		var along: float = (k.p + Vector3(0, 0.95, 0) - o).dot(d); if along < 0 or along > maxd: continue
		var q: Vector3 = o + d * along - k.p
		if q.y > 0 and q.y < 2.1 and Vector2(q.x, q.z).length() < (0.75 if k.odd == "fress" else 0.48): maxd = along; r = {"k": k, "d": along}
	return r
# Kunden kann man verletzen. Trifft es einen harmlosen, kostet das Beliebtheit
func hurt_cust(id: int, dmg: float, by: Chr) -> void:
	for k in cust:
		if k.id != id or k.st == 6: continue
		k.hp = k.get("hp", D.CUST_HP) - dmg; ev(["chit", k.id, by.id, dmg]); var tm: int = by.team
		if k.hp > 0:
			if k.odd.begins_with("team"): k.sus = 9.0
			elif k.st < 5: k.st = 3; k.t = 0.0
			return
		var war: int = k.st; k.st = 6; k.t = 0.0; ev(["cdie", k.id, by.id]); var d := City.dist_at(k.p)
		if k.odd == "dieb2": ev(["caught", tm, k.id, k.tub.f if k.has("tub") else ""]); _zurueck(k)
		elif k.odd.begins_with("team"): money[tm] += D.SPY.reward; popular(d, tm, D.POP_OK); ev(["guestdead", tm, "spion", int(k.odd.substr(4)), D.SPY.reward])
		elif k.odd in ["spion", "falsch2", "killer", "dieb"]: ev(["guilty", tm, k.odd])
		else: popular(d, tm, D.POP_KILL); ev(["murder", tm]); scare(k.p, 14.0, -1)
		return
# Kunden wegschicken: kein Geld, etwas weniger beliebt, zählt als bedient. Der Nächste kommt erst im normalen Abstand
func send_away(c: Chr, kid := -1) -> void:
	if not c.at_window() or vehs[c.veh].kind != "truck" or c.cool > 0: return
	var v: Veh = vehs[c.veh]
	# Passt schon, Oma: kein Geld, kein Tipp, dafür ist das Fenster sofort frei
	for k in cust: if k.veh == v.id and k.st == 1 and k.odd == "oma2" and (k.id == kid or at_front(v).is_empty()): c.cool = 0.5; k.st = 2; k.t = 0.9; ev(["omaweg", v.team, k.id]); return
	for k in at_front(v):
		if kid >= 0 and k.id != kid: continue
		c.cool = 0.5; k.st = 4; k.t = 0.0; v.sell.pause = time + D.AWAY_WAIT; v.sell.next = maxf(v.sell.next, time + D.AWAY_WAIT - 3.0)
		popular(City.dist_at(v.pos), v.team, D.POP_AWAY * D.ODDS.get(k.odd, {}).get("away", 1.0)); ev(["away", c.id, k.id]); return
func serve(c: Chr, f: String, cupp: int, spr: bool, kid := -1) -> void:
	if not c.at_window() or vehs[c.veh].kind != "truck" or c.cool > 0: return
	var v: Veh = vehs[c.veh]; var k := front_cust(v)
	if kid >= 0: k = {}; for q in at_front(v): if q.id == kid: k = q
	if k.is_empty(): return
	if k.odd == "suff2": wake(c, k.id); return
	if k.odd == "dieb2": return   # greift gerade nach dem Kübel
	if k.odd == "dieb": k.t = 9.0; return
	var tub := {}
	for t in v.tubs: if t.f == f: tub = t; break
	if tub.is_empty() and v.sig != f: ev(["msg", c.id, "%s habt ihr nicht im Wagen." % D.FLAV[f]]); return
	if (v.cups if cupp else v.waffles) <= 0: ev(["msg", c.id, "Keine %s mehr. Gibt es im Supermarkt." % ("Becher" if cupp else "Waffeln")]); return
	if spr and v.spr <= 0: spr = false
	if cupp: v.cups -= 1
	else: v.waffles -= 1
	if spr: v.spr -= 1
	var rest := v.cups if cupp else v.waffles; var bn := "Becher" if cupp else "Waffeln"
	if rest == 0: ev(["msgt", v.team, "%s sind alle. Gibt es im Supermarkt." % bn])
	elif rest == D.LOW: ev(["msgt", v.team, "Nur noch %d %s. Bald einkaufen!" % [rest, bn]])
	if v.sig != f or D.FAMS[v.team] != f:
		if not tub.is_empty(): tub.n -= 1; if tub.n <= 0: v.tubs.erase(tub); ev(["msgt", v.team, "Kübel %s ist leer." % D.FLAV[f]])
	c.cool = 0.5
	var want := want_for(k, f, cupp)
	if k.has("alt") and time - k.alt[1] < D.ODDS.wankel.old and f == k.alt[0][0] and cupp == k.alt[0][1]: want = k.alt[0]
	var right: bool = f == want[0] and cupp == want[1]; var d := City.dist_at(v.pos); var tm := v.team
	if right:
		var o: Dictionary = D.ODDS.get(k.odd, {}) if k.odd != "promi" or (spr and want[2]) else {}; var tip := roundi(D.TIP * clampf((D.TIP_END - k.t) / (D.TIP_END - D.TIP_FULL), 0, 1) * o.get("tip", 1.0) * o.get("pay", 1.0))
		if o.has("tips"): tip = rng.randi_range(0, o.tips[0]) if rng.randf() >= o.tips[2] else rng.randi_range(o.tips[0] + 1, o.tips[1])   # greift blind in die Tasche
		if v.gold: o = o.duplicate(); o.pay = o.get("pay", 1.0) * 2.0; tip *= 2
		tip = roundi(tip * hunger())
		var pay := roundi((D.PRICE_ICE + (8 if spr and want[2] else 0) + (4 if f in D.FAMS else 0)) * o.get("pay", 1.0) * hunger()) + tip; money[tm] += pay
		var p := D.POP_SPR if spr and want[2] else (0.0 if want[2] else D.POP_OK)
		p *= hunger()
		if owner[d] >= 0 and owner[d] != tm and f == D.FAMS[owner[d]]: p *= 2.0
		if k.odd == "influ": p *= o.good; _inspect(k, v, true)
		if k.odd == "kontrolle":
			if want[2] and not spr: p = 0.0; _inspect(k, v, false, D.ODDS.kontrolle.spr)
			else: p = o.pop * hunger(); _inspect(k, v, true)
		if k.odd == "oma":
			# zählt erst ewig ihr Kleingeld
			money[tm] -= pay; k.odd = "oma2"; k.t = 0.0; k.pay = [pay, tip, p]; c.served += 1; stats.served += 1; ev(["serve", c.id, k.id, f, cupp, spr, 0, true, 0, false]); return
		if k.odd == "falsch": k.fake = pay
		if k.odd == "killer": k.by = c.id
		if k.odd == "fress" and k.wants.size() > 1:
			# Vielfraß: schlingt es runter, die Uhr läuft weiter, bis er alles hat
			k.wants.erase(want); k.want = k.wants[0]; ev(["serve", c.id, k.id, f, cupp, spr, pay, true, tip, true]); return
		k.st = 2; k.t = 0.0; c.served += 1; stats.served += 1; ev(["serve", c.id, k.id, f, cupp, spr, pay, true, tip, false]); popular(d, tm, p)
	else:
		money[tm] += 2; k.st = 4; k.t = 0.0; ev(["serve", c.id, k.id, f, cupp, spr, 2, false, 0, false])
		if k.odd in ["kontrolle", "influ"]: _inspect(k, v, false)
		else: popular(d, tm, D.POP_BAD * (D.ODDS.promi.bad if k.odd == "promi" else 1.0))
func popular(d: int, t: int, p: float) -> void:
	var o: int = owner[d]
	if p <= 0: pop[d][t] = maxf(D.POP_FLOOR if o == t else 0.0, pop[d][t] + p); return
	if o >= 0 and o != t:
		attack[d] = [time, t]
		var r := minf(pop[d][o], p); pop[d][o] -= r; p -= r
		if pop[d][o] <= 0.5: owner[d] = -1; pop[d][o] = 0.0; ev(["lost", d, o, t])
	if p <= 0: return
	pop[d][t] = minf(100, pop[d][t] + p)
	if pop[d][t] >= 100 and owner[d] != t:
		owner[d] = t; stats.take += 1; money[t] += 40
		if D.DSTART[d] != t and perks[t].size() + perk_n[t] < D.PERKS.size(): perk_n[t] += 1
		ev(["take", d, t, o])
		for q in D.N: if q != t: pop[d][q] = 0.0
func scare(p: Vector3, r: float, by_team: int) -> void:
	for k in cust:
		if k.st < 2 and k.p.distance_to(p) < r and vehs[k.veh].team != by_team: k.st = 3; k.t = 0.0
		if k.st < 5 and k.odd.begins_with("team") and k.p.distance_to(p) < r and vehs[k.veh].team == by_team: k.sus = 9.0

# ================================================================ Geschosse
func _shots(dt: float) -> void:
	for q in shots.duplicate():
		q.t -= dt; var by: Chr = chrs[q.by]
		if q.k != "cannon": q.v.y -= (9.0 if q.k == "ball" else 18.0) * dt
		else: q.v.y -= 4.0 * dt
		var st: Vector3 = q.v * dt; var l := st.length(); var h := trace(q.p, st / l, l, by) if l > 0.001 else {"d": 0.0, "p": q.p}
		if h.d < l - 0.0001 or q.p.y < 0:
			if q.k == "bomb":
				if h.has("c") or h.has("v"): q.v *= -0.2
				elif q.p.y < 0.3 or h.p.y < 0.1: q.p.y = maxf(q.p.y, 0.12); q.v = Vector3(q.v.x * 0.5, absf(q.v.y) * 0.35, q.v.z * 0.5)
				else: q.v = Vector3(-q.v.x * 0.3, q.v.y, -q.v.z * 0.3)
			else:
				shots.erase(q); var p: Vector3 = h.p
				if h.has("v"): hurt_veh(vehs[h.v], (D.CANNON.dmg if q.k == "cannon" else D.WEAPONS.launcher.dmg * D.WEAPONS.launcher.truck * 0.6), by, h.l)
				if q.k == "cannon": _explode(p, D.CANNON.splash, D.CANNON.dmg * D.CANNON.human, 0, by, -1, q.id)
				else: _explode(p, D.WEAPONS.launcher.splash, D.WEAPONS.launcher.dmg, 0, by, -1, q.id)
				continue
		else: q.p += st
		if q.t <= 0:
			shots.erase(q)
			if q.k == "ball" and fuse_in(q): _explode(q.p, D.WEAPONS.launcher.splash, D.WEAPONS.launcher.dmg, 0, by, -1, q.id)
			elif q.k == "bomb": _explode(q.p, D.BOMB.splash, D.BOMB.dmg, D.BOMB.truck, by, -1, q.id)
			else: ev(["proj-", q.id])
func fuse_in(q: Dictionary) -> bool: return q.veh >= 0 and vehs[q.veh].in_box(vehs[q.veh].to_local(q.p))
func _explode(p: Vector3, r: float, dmg: float, tdmg: float, by: Chr, skip := -1, pid := -1) -> void:
	ev(["boomp", p, r, pid])
	for c in chrs:
		if not c.alive or (box_of(c) >= 0 and not vehs[box_of(c)].in_box(vehs[box_of(c)].to_local(p))): continue
		var d: float = (c.pos + Vector3(0, 0.9, 0)).distance_to(p)
		if d < r + 0.4 and (box_of(c) >= 0 or free_line(p + Vector3(0, 0.3, 0), c.pos + Vector3(0, 1, 0), [skip, c.roof, c.veh])):
			if by and D.mates(c.team, by.team): continue
			hurt(c, dmg * clampf(1.25 - d / r * 0.8, 0.3, 1.0), by, "boom")
			if r > 2: knock(c, (c.pos - p).normalized() * 6 + Vector3(0, 5, 0))
	if tdmg > 0:
		for v in vehs: if v.id != skip and not v.dead and v.pos.distance_to(p) < r + 2.5: hurt_veh(v, tdmg * clampf(1.4 - v.pos.distance_to(p) / (r + 2.5), 0.3, 1), by)
	if by and by.peer != 0: for k in cust.duplicate(): if k.st != 6 and k.p.distance_to(p) < r and city.sees(p + Vector3(0, 0.3, 0), k.p + Vector3(0, 1, 0)): hurt_cust(k.id, dmg, by)
	if by: scare(p, r + 8, by.team)

# ================================================================ Benutzen
func near_veh(c: Chr, kind := "") -> Veh:
	var best: Veh = null; var bd := 1.9
	if c.roof >= 0: return vehs[c.roof]
	for v in vehs:
		if v.dead or (kind != "" and v.kind != kind): continue
		var l: Vector3 = v.to_local(c.pos); var d := Vector2(maxf(absf(l.x) - v.hw, 0), maxf(absf(l.z) - v.hl, 0)).length()
		if d < bd: bd = d; best = v
	return best
func near_shop(p: Vector3, r := 3.2) -> int:
	for i in city.shops.size(): if city.shops[i].pos.distance_to(p) < (r if city.shops[i].kind != "werkstatt" else 8.5): return i
	return -1
# Was die Figur hier tun kann: [{k, a, label, d}], d = Dauer zum Halten
func options(c: Chr) -> Array:
	var o: Array = []
	if not c.alive or winner >= 0: return o
	if c.veh >= 0:
		var v: Veh = vehs[c.veh]
		if v.kind == "truck" and c.at_window() and c.peer != 0:
			# Eis macht man mit Hinschauen und Maustaste (theke.gd). „hide“ zeigt keinen Knopf an, W A S D führt vom Fenster weg
			o.append({"k": "back", "label": "Vom Fenster weg", "d": 0.0, "hide": not v.sell.is_empty()}); o.append({"k": "back", "label": "Vom Fenster weg", "d": 0.0, "key": "jump", "hide": true})
			if v.sell.is_empty(): o.append({"k": "music", "label": "Musik an, Eis verkaufen", "d": 0.0})
			return o
		o.append({"k": "leave", "label": "Aussteigen" if c.seat != 2 or v.kind != "truck" else "Kanone loslassen", "d": 0.0})
		if v.kind == "truck":
			if c.peer != 0:
				if c.seat != 0 or v.speed() < 1.5: o.append({"k": "back", "label": "Aufstehen, nach hinten" if c.seat != 2 else "Runter in den Wagen", "d": 0.0, "key": "jump"})
				if not v.sell.is_empty() and not c.at_window() and (v.seats[1] < 0 or v.seats[3] < 0): o.append({"k": "window", "label": "Ans Fenster, Eis verkaufen", "d": 0.0})
				if c.seat == Veh.BEI and (v.seats[0] < 0 or chrs[v.seats[0]].peer == 0): o.append({"k": "seat", "a": 0, "label": "Ans Steuer rutschen", "d": 0.0})
			var sh := near_shop(v.pos, 6.0)
			if sh >= 0 and city.shops[sh].kind == "werkstatt": o.append({"k": "shop", "a": sh, "label": "Werkstatt", "d": 0.0})
			else: o.append({"k": "music", "label": "Verkauf beenden" if not v.sell.is_empty() else "Musik an, Eis verkaufen", "d": 0.0})
			if c.peer == 0: o.append({"k": "back", "label": "", "d": 0.0, "hide": true})
		return o
	var held: String = c.carry.get("k", "")
	# Was man in der Hand hat, kommt immer zuerst
	if c.held != "" and D.ITEMS[c.held].t > 0: o.append({"k": "use", "label": {"pills": "Schmerzmittel schlucken", "medkit": "Verarzten", "repair": "Wagen reparieren"}[c.held], "d": 0.0})
	if c.inside(): _inside_opts(c, vehs[c.roof], o, held); return o
	if held == "corpse" and chrs[c.carry.a].team == c.team: o.append({"k": "revive", "a": c.carry.a, "label": "%s wiederbeleben" % chrs[c.carry.a].name, "d": revive_t(c)})
	if held == "":
		# eigene Leute zuerst
		for q in chrs.filter(func(x): return x.team == c.team) + chrs.filter(func(x): return x.team != c.team):
			if q.alive or q.held_by >= 0 or q.team >= D.POL: continue
			var near: bool = q.pos.distance_to(c.pos) < 2.4 or (q.in_veh >= 0 and near_veh(c) == vehs[q.in_veh])
			if not near: continue
			if q.team == c.team: o.append({"k": "revive", "a": q.id, "label": "%s wiederbeleben" % q.name, "d": revive_t(c)})
			o.append({"k": "grab", "a": q.id, "label": ("%s tragen" if q.team == c.team else "Leiche von %s klauen") % q.name, "d": 0.6}); break
		for g in ground:
			if g.pos.distance_to(c.pos) < 1.9 and can_take(c, g): o.append({"k": "take", "a": g.id, "label": "%s nehmen" % take_name(g), "d": 0.25}); break
		for i in loot.size():
			if loot[i] != "" and city.loot[i].pos.distance_to(c.pos) < 2.3: o.append({"k": "loot", "a": i, "label": "Durchsuchen", "d": 1.6}); break
	var s := near_shop(c.pos)
	if s >= 0 and held == "":
		if city.shops[s].kind != "werkstatt": o.append({"k": "shop", "a": s, "label": "Einkaufen" if city.shops[s].kind == "markt" else "Schwarzmarkt", "d": 0.0})
	_lager_opts(c, o, held)
	var v := near_veh(c)
	if v:
		if held == "tub":
			if v.kind == "truck" and v.team in [c.team, -1]: o.push_front({"k": "loadtub", "a": v.id, "label": "Kübel einladen", "d": 0.3})
		elif held == "corpse":
			if v.kind in ["truck", "car"] and v.team in [c.team, -1]: o.append({"k": "loadcorpse", "a": v.id, "label": "Leiche in den Wagen legen", "d": 0.5})
		else:
			var enemy: bool = v.team >= 0 and v.team != c.team and v.kind == "truck"; var drv: int = v.seats[0]; var ll := v.to_local(c.pos); var rear: bool = v.kind == "truck" and c.roof < 0 and ll.z > v.hl - 0.35; var cab: bool = ll.z < -0.5 or c.roof >= 0
			if v.kind == "cool":
				if v.speed() < 2: o.append({"k": "coolbuy", "a": v.id, "label": "Kübel kaufen (%d $)" % D.COOL_PRICE, "d": 0.4})
			elif enemy:
				if rear:
					if v.speed() < 5: o.append({"k": "board", "a": v.id, "label": "Hecktür aufbrechen" if v.door <= time else "Rein da!", "d": (2.0 if c.items.has("pick") else 4.0) if v.door <= time else 0.15, "hide": c.peer != 0 and v.door > time})
				elif cab and drv >= 0 and chrs[drv].team != c.team: o.append({"k": "kick", "a": v.id, "label": "Tür aufbrechen, Fahrer rauswerfen", "d": 2.5})
				elif cab and drv < 0: o.append({"k": "steal", "a": v.id, "label": "Tür aufbrechen, Wagen klauen", "d": 4.0})
			else:
				# Menschen steigen vorne an den Türen ein, hinten laufen sie einfach durch die Tür. Bots dürfen von überall
				var vorn: bool = v.kind != "truck" or c.peer == 0 or (c.roof < 0 and absf(ll.x) > v.hw - 0.25 and ll.z > -2.7 and ll.z < 0.0)
				if c.roof >= 0 and v.kind == "truck" and c.peer != 0:
					if v.team == c.team and v.count("cannon") and v.seats[2] < 0: o.append({"k": "gun", "a": v.id, "label": "An die Kanone", "d": 0.0})
					o.append({"k": "down", "a": v.id, "label": "Runter in den Wagen", "d": 0.0})
					# auf der Luke geht es mit derselben Taste hinunter, mit der man hochkam
					if Vector2(c.lp.x - LUKE.x, c.lp.z - LUKE.z).length() < 0.5 and c.mv.length() < 0.1 and c.climb <= 0: o.append({"k": "down", "a": v.id, "label": "Runter in den Wagen", "d": 0.0, "key": "jump", "hide": true})
				if vorn and v.seats.has(-1) and not (drv >= 0 and chrs[drv].team != c.team): o.append({"k": "enter", "a": v.id, "label": "Einsteigen" if v.team == c.team or v.kind != "truck" else "Ersatzwagen nehmen", "d": 0.0 if v.team == c.team else 0.8})
	return o
# Im Eiswagen: was man anschaut und erreicht
func _inside_opts(c: Chr, v: Veh, o: Array, held: String) -> void:
	var foe: bool = v.team >= 0 and v.team != c.team; var drv: int = v.seats[0]; var l: Array = []; var f := D.fwd(c.yaw - v.yaw)
	for k in Veh.STATIONS:
		var d: Vector3 = Veh.STATIONS[k] - c.lp; d.y = 0; var w := d.normalized().dot(f)
		if c.peer == 0 or (d.length() < 1.45 and (w > 0.62 or d.length() < 0.4)): l.append([w - d.length() * 0.12, k])
	l.sort_custom(func(a, b): return a[0] > b[0])
	if held == "corpse": o.append({"k": "loadcorpse", "a": v.id, "label": "Hier ablegen", "d": 0.4})
	if held == "":
		# eigene Leute zuerst, sonst verdeckt eine fremde Leiche den Mitspieler
		for id in v.corpses.filter(func(x): return chrs[x].team == c.team) + v.corpses.filter(func(x): return chrs[x].team != c.team):
			var q: Chr = chrs[id]
			if c.lp.z < 1.4 and c.peer != 0: continue
			if q.team == c.team: o.append({"k": "revive", "a": id, "label": "%s wiederbeleben" % q.name, "d": revive_t(c)})
			o.append({"k": "grab", "a": id, "label": "%s mitnehmen" % q.name, "d": 0.6}); break
	for x in l:
		match x[1]:
			"door": if c.peer == 0 or not door_free(v, Vector3(0.12, 0, v.door_end()), c): o.append({"k": "exit", "label": "An der Seite raus, hinten ist zu wenig Platz" if c.peer != 0 else "", "d": 0.0})
			"fridge":
				if held == "tub":
					if not foe: o.push_front({"k": "loadtub", "a": v.id, "label": "Kübel reinstellen", "d": 0.3})
				elif held == "" and foe:
					if v.tubs.size(): o.append({"k": "robtub", "a": v.id, "label": "Kübel klauen (%s)" % D.FLAV[v.tubs[0].f], "d": 1.4})
				elif held == "": o.append({"k": "truckmenu", "a": v.id, "label": "Kühlschrank", "d": 0.0})
			"counter":
				if held == "tub" and not foe: o.push_front({"k": "loadtub", "a": v.id, "label": "Kübel reinstellen", "d": 0.3})
				elif foe:
					if held == "" and v.sig != "": o.append({"k": "robsig", "a": v.id, "label": "SIGNATURE KLAUEN (%s)" % D.FLAV[v.sig], "d": 2.0})
				elif held == "" and v.team == c.team: o.append({"k": "seat", "a": 1, "label": "Eis verkaufen", "d": 0.0})
			"arms":
				if held != "": continue
				if not foe: o.append({"k": "truckmenu", "a": v.id, "label": "Waffenschrank", "d": 0.0})
				elif v.arms.size(): o.append({"k": "robarm", "a": v.id, "label": "%s klauen" % D.nice(v.arms[0].k), "d": 1.2})
			"shelf": if foe and held == "" and v.spr + v.waffles + v.cups > 0: o.append({"k": "robspr", "a": v.id, "label": "Vorräte klauen", "d": 1.4})
			"cab":
				if held != "": continue
				if drv >= 0 and chrs[drv].team != c.team: o.append({"k": "kick", "a": v.id, "label": "Fahrer rauswerfen", "d": 1.4})
				elif foe: o.append({"k": "steal", "a": v.id, "label": "Wagen klauen", "d": 2.0})
				else:
					if drv < 0 or chrs[drv].peer == 0: o.append({"k": "seat", "a": 0, "label": "Ans Steuer", "d": 0.0})
					if v.team == c.team and (v.seats[Veh.BEI] < 0 or chrs[v.seats[Veh.BEI]].peer == 0): o.append({"k": "seat", "a": Veh.BEI, "label": "Auf den Beifahrersitz", "d": 0.0})
	if held == "" and c.peer != 0 and c.lp.z < 3.2: o.append({"k": "hatch", "label": "Aufs Dach", "d": 0.0, "key": "jump"})
func _lager_opts(c: Chr, o: Array, held: String) -> void:
	for t in D.N:
		var L: Dictionary = lager[t]; var P: Dictionary = city.lager[t]
		if P.pos.distance_to(c.pos) > 11: continue
		if t == c.team:
			if (P.door.distance_to(c.pos) < 2.6 or P.door.distance_to(c.pos + Vector3(0, 0, 3)) < 2.6) and L.trap <= 0: o.append({"k": "gate", "a": t, "label": "Tor schließen" if L.open else "Tor öffnen", "d": 0.0})
			if P.fridge.distance_to(c.pos) < 2.4:
				if held == "tub" and L.tubs.size() < 8: o.push_front({"k": "store", "a": t, "label": "Kübel ins Kühlfach", "d": 0.3})
				elif held == "" and L.tubs.size(): o.append({"k": "fetch", "a": t, "label": "Kübel holen (%s)" % D.FLAV[L.tubs[0].f], "d": 0.3})
			if P.safe.distance_to(c.pos) < 2.4 and held == "":
				var v := truck_of(t)
				if safe_sig[t] and v and v.sig != D.FAMS[t]: o.append({"k": "safesig", "a": t, "label": "Signature aus dem Safe holen", "d": 1.0})
		else:
			if P.door.distance_to(c.pos) < 2.6 and not L.open and L.trap <= 0 and held == "" and time > L.rest and time > D.SAFE and not out[t]: o.append({"k": "break", "a": t, "label": "Tor mit Dietrich öffnen" if c.items.has("pick") else "Tor laut aufbrechen", "d": 12.0 if c.items.has("pick") else 25.0})
			if P.fridge.distance_to(c.pos) < 2.4 and held == "" and L.tubs.size() and L.taken < 2: o.append({"k": "raid", "a": t, "label": "Kübel klauen (%s)" % D.FLAV[L.tubs[0].f], "d": 1.0})
func take_name(g: Dictionary) -> String: return D.nice(g.k.substr(5)) if g.k.begins_with("part:") else D.nice(g.k) + (" x%d" % g.n if D.STACK.has(g.k) and g.n > 1 else "") if g.k != "cash" else "Geld"
func can_take(c: Chr, g: Dictionary) -> bool:
	if D.ITEMS.has(g.k): return c.can_hold(g.k)
	return true
# Mitspieler und Bots rufen das auf
func act(c: Chr, k: String, a = null) -> void:
	if not c.alive or not c.act.is_empty() or c.roll > 0: return
	for q in options(c):
		if q.k == k and (a == null or q.get("a") == a):
			if q.d <= 0.0: _act_done(c, {"k": k, "a": q.get("a")})
			else:
				c.act = {"k": k, "a": q.get("a"), "t": 0.0, "d": q.d, "p": c.pos if c.roof < 0 else c.lp}; ev(["act", c.id, k, q.d])
				if k == "break": var L: Dictionary = lager[c.act.a]; L.alarm = time + 3; ev(["alarm", c.act.a, c.team, not c.items.has("pick")])
				# Türen gegnerischer Wagen sind abgeschlossen: Wer aufbricht, den hören alle im Wagen
				if k in ["board", "kick", "steal"] and c.roof < 0 and q.d > 1.0 and vehs[q.a].team >= 0 and vehs[q.a].team != c.team: ev(["knack", q.a, c.id, true])
			return
func cancel(c: Chr) -> void:
	if not c.act.is_empty() and not D.ITEMS.has(c.act.k): c.act = {}; ev(["act-", c.id])
func _act_ok(c: Chr) -> bool:
	var a := c.act
	if D.ITEMS.has(a.k): return true
	if (c.pos if c.roof < 0 else c.lp).distance_to(a.p) > 1.3: return false
	match a.k:
		"revive": return not chrs[a.a].alive and (chrs[a.a].held_by < 0 or chrs[a.a].held_by == c.id)
		"grab": return not chrs[a.a].alive and chrs[a.a].held_by < 0
		"loot": return loot[a.a] != ""
		"robtub": return vehs[a.a].tubs.size() > 0
		"robsig": return vehs[a.a].sig != ""
		"board": return near_veh(c) == vehs[a.a] and vehs[a.a].speed() < 8
		"take": return ground.any(func(g): return g.id == a.a)
		"kick": return vehs[a.a].seats[0] >= 0 and near_veh(c) == vehs[a.a]
		"steal", "enter": return vehs[a.a].seats.has(-1) and near_veh(c) == vehs[a.a]
	return true
func _act_done(c: Chr, a: Dictionary) -> void:
	match a.k:
		"leave": leave(c)
		"window": swap_seat(c, 1)
		"back": go_in(c, vehs[c.veh], Vector3(0.0, 0, -0.4) if c.seat == 0 else Vector3(0.25, 0, -0.4) if c.seat == Veh.BEI else Vector3(0.2, 0, 0.6))
		"hatch": hatch(c)
		"use": use_item(c, _pidx(c, c.held))
		"down": go_in(c, vehs[a.a], Vector3(0.1, 0, 0.9))
		"gun": take_seat(c, vehs[a.a], 2)
		"exit": var id := c.roof; go_out(c); ev(["door", id, c.pos])
		"seat": if c.veh >= 0: swap_seat(c, a.a)
		else: take_seat(c, vehs[c.roof], a.a)
		"board":
			var v: Veh = vehs[a.a]
			if c.peer != 0:   # Tür steht jetzt offen, hinein läuft man selbst
				v.door = time + 8.0; v.swing = 1.0; v.hurt = time; ev(["door", v.id, c.pos]); if v.team >= 0 and v.team < D.N: ev(["boarded", v.id, c.id])
				return
			v.door = time + (6.0 if v.team >= 0 and v.team != c.team else 1.6); go_in(c, v); ev(["door", v.id, c.pos])
			if v.team >= 0 and v.team < D.N and v.team != c.team: v.hurt = time; ev(["warnt", v.team, "%s ist hinten in eurem Wagen!" % c.name]); ev(["boarded", v.id, c.id]); stats.board += 1
		"robsig":
			var v: Veh = vehs[a.a]; if v.sig == "": return
			c.carry = {"k": "tub", "a": v.sig, "n": D.TUB_N}; v.sig = ""; v.sig_t = time + D.SIG_BACK; stats.steal += 1; ev(["warnt", v.team, "%s haben eure Signature geklaut!" % D.TEAM[c.team]]); ev(["grab", c.id])
		"robarm":
			var v: Veh = vehs[a.a]; if v.arms.is_empty(): return
			var w: Dictionary = v.arms.pop_front(); if c.weapon != "pistol": v.arms.append({"k": c.weapon, "n": c.mag + c.res[c.weapon]}); c.weapon = "pistol"
			_give(c, w.k, w.n, c.pos); ev(["got", c.id, D.nice(w.k)])
		"robspr":
			var v: Veh = vehs[a.a]; var m := truck_of(c.team); var n := mini(3, v.spr); var wf := mini(6, v.waffles); var cu := mini(6, v.cups); v.spr -= n; v.waffles -= wf; v.cups -= cu
			if m: m.spr += n; m.waffles = mini(D.BASE_MAX, m.waffles + wf); m.cups = mini(D.BASE_MAX, m.cups + cu)
			ev(["got", c.id, "%d Streusel, %d Waffeln, %d Becher" % [n, wf, cu]])
		"music": music(c)
		"shop", "truckmenu": ev(["open", c.id, a.k, a.a])
		"pills": c.hp = minf(100, c.hp + 25); c.use_up("pills"); ev(["heal", c.id])
		"medkit": c.hp = 100; c.use_up("medkit"); ev(["heal", c.id])
		"repair":
			var v := near_veh(c)
			if v: v.hp = minf(v.maxhp, v.hp + v.maxhp * 0.5); c.use_up("repair"); ev(["repaired", v.id])
		"revive":
			var q: Chr = chrs[a.a]
			if c.items.has("defi"): c.use_up("defi")
			if q.in_veh >= 0: vehs[q.in_veh].corpses.erase(q.id); q.in_veh = -1; q.pos = c.pos
			if q.held_by >= 0: chrs[q.held_by].carry = {}; q.held_by = -1; q.pos = c.pos + D.fwd(c.yaw) * 0.8
			q.pos = city.push(Vector3(q.pos.x, c.pos.y, q.pos.z), 0.4, c.pos.y, 1.6); if c.pos.y < 0.3 and not is_free(q.pos, 0.39): q.pos = free_spot(q.pos, 0.4, q, c.pos)
			q.roof = -1; q.alive = true; q.hp = D.REVIVE_HP; q.hit_t = 8.0; q.vel = Vector3.ZERO; q.mag = 10; q.weapon = "pistol"; q.carry = {}; c.revives += 1; stats.revive += 1; ev(["revive", q.id, c.id]); ev(["pos", q.id, q.pos, -1, Vector3.ZERO, Vector3.ZERO])
		"grab":
			var q: Chr = chrs[a.a]
			if q.in_veh >= 0: vehs[q.in_veh].corpses.erase(q.id); q.in_veh = -1
			q.held_by = c.id; q.roof = -1; c.carry = {"k": "corpse", "a": q.id, "n": 1}; ev(["grab", c.id])
			if q.team != c.team: ev(["warnt", q.team, "%s klauen die Leiche von %s!" % [D.TEAM[c.team], q.name]])
		"take":
			for g in ground:
				if g.id != a.a: continue
				ground.erase(g); _give(c, g.k, g.n, g.pos)
				if D.ITEMS.has(g.k): ev(["got", c.id, _pocket(c, g.k)])
				break
		"loot":
			var k: String = loot[a.a]; loot[a.a] = ""; stats.loot += 1
			if k == "sprinkles":
				var v := truck_of(c.team); if v: v.spr += 3
				ev(["got", c.id, "3 Streusel"])
			elif k == "cash": var n := rng.randi_range(20, 60); money[c.team] += n; ev(["got", c.id, "%d $" % n])
			elif D.ITEMS.has(k) and not c.can_hold(k): drop(k, c.pos); ev(["got", c.id, "%s, aber deine Taschen sind voll" % D.nice(k)])
			else: _give(c, k, D.RESERVE.get(k, 1), c.pos); ev(["got", c.id, _pocket(c, k) if D.ITEMS.has(k) else D.nice(k)])
		"loadtub":
			var v: Veh = vehs[a.a]; var f: String = c.carry.a
			if f == D.FAMS[c.team] and v.sig == "": v.sig = f; v.sig_t = 0.0; c.carry = {}
			elif v.tubs.size() < v.cap(): v.tubs.append({"f": f, "n": c.carry.n}); c.carry = {}
			else: ev(["msg", c.id, "Der Wagen ist voll."]); return
			ev(["loaded", v.id])
		"loadcorpse": var v: Veh = vehs[a.a]; var q: Chr = chrs[c.carry.a]; q.held_by = -1; q.in_veh = v.id; v.corpses.append(q.id); c.carry = {}; ev(["loaded", v.id])
		"coolbuy":
			if money[c.team] < D.COOL_PRICE: ev(["msg", c.id, "Nicht genug Geld."]); return
			money[c.team] -= D.COOL_PRICE; c.carry = {"k": "tub", "a": D.NORMAL[rng.randi() % 4], "n": D.TUB_N}; ev(["buy", c.id])
		"kick":
			var v: Veh = vehs[a.a]; if v.seats[0] < 0: return
			var q: Chr = chrs[v.seats[0]]; leave(q); knock(q, (q.pos - v.pos).normalized() * 6 + Vector3(0, 4, 0)); hurt(q, 10, c, "scoop"); ev(["kick", c.id, q.id])
		"steal": enter(c, vehs[a.a], 0)
		"robtub":
			var v: Veh = vehs[a.a]; stats.steal += 1
			if v.tubs.size(): var t: Dictionary = v.tubs.pop_front(); c.carry = {"k": "tub", "a": t.f, "n": t.n}
			ev(["grab", c.id])
		"enter":
			var v: Veh = vehs[a.a]
			if c.peer != 0 and v.kind == "truck": front(c, v); return
			enter(c, v, v.free_seat())
			# Menschen dürfen ans Steuer, der Bot rutscht weiter
			if c.peer != 0 and c.veh == v.id and c.seat != 0 and v.seats[0] >= 0 and chrs[v.seats[0]].peer == 0: swap_seat(c, 0)
		"gate": _gate(a.a, not lager[a.a].open); lager[a.a].by = -1
		"store": lager[a.a].tubs.append({"f": c.carry.a, "n": c.carry.n}); c.carry = {}; ev(["loaded", -1])
		"fetch", "raid":
			var L: Dictionary = lager[a.a]; if L.tubs.is_empty(): return
			var t: Dictionary = L.tubs.pop_front(); c.carry = {"k": "tub", "a": t.f, "n": t.n}; ev(["grab", c.id])
			if a.k == "raid": L.taken += 1; stats.raid += 1; ev(["warnt", a.a, "Aus eurem Lager fehlt ein Kübel!"])
		"safesig": var v := truck_of(a.a); if v: safe_sig[a.a] = false; c.carry = {"k": "tub", "a": D.FAMS[a.a], "n": D.TUB_N}; ev(["grab", c.id])
		"break":
			if c.items.has("pick"): c.use_up("pick")
			var L: Dictionary = lager[a.a]; _gate(a.a, true); L.by = c.team; L.since = time; L.taken = 0; ev(["broken", a.a, c.team])
func _gate(t: int, open: bool) -> void: lager[t].open = open; city.set_gate(t, open); ev(["gate", t, open])
func trap(c: Chr) -> void:
	var L: Dictionary = lager[c.team]
	if time < L.cd: ev(["msg", c.id, "Die Falle lädt noch %d Sekunden." % int(L.cd - time)]); return
	if not L.open or L.by < 0: ev(["msg", c.id, "Gerade bricht niemand ein."]); return
	if time - L.since < 15: ev(["msg", c.id, "Das Tor braucht noch %d Sekunden." % int(15 - time + L.since)]); return
	_gate(c.team, false); L.trap = time + 45; L.cd = time + 360; ev(["trap", c.team])
func _give(c: Chr, k: String, n: int, p: Vector3) -> void:
	if k.begins_with("tub:"): c.carry = {"k": "tub", "a": k.substr(4), "n": n}; ev(["grab", c.id])
	elif k.begins_with("part:"):
		var v := truck_of(c.team); var pt := k.substr(5)
		if v and v.pos.distance_to(c.pos) < 14 and v.count(pt) < D.PARTS[pt].max: _mount(v, pt); ev(["got", c.id, D.nice(pt) + " angebaut"])
		else: drop(k, p, 1, 0.2); ev(["msg", c.id, "Euer Wagen muss in der Nähe stehen."])
	elif D.WEAPONS.has(k):
		if c.weapon != "pistol":
			if c.weapon == k: c.res[k] = mini(c.res[k] + n, D.RESERVE[k] * 2); ev(["pick", c.id]); return
			drop(c.weapon, c.pos, c.mag + c.res[c.weapon])
		c.weapon = k; c.mag = mini(n, D.WEAPONS[k].mag); c.res[k] = maxi(0, n - c.mag); c.reload_t = 0; ev(["pick", c.id])
	elif k == "ammo":
		if c.weapon != "pistol": c.res[c.weapon] = mini(c.res[c.weapon] + D.RESERVE[c.weapon], D.RESERVE[c.weapon] * 2)
		ev(["pick", c.id])
	elif k == "bomb": c.bombs = mini(4, c.bombs + n); ev(["pick", c.id])
	elif k == "sprinkles":
		var v := truck_of(c.team); if v: v.spr += n
	elif D.ITEMS.has(k):
		var left := n
		while left > 0 and c.can_hold(k): c.items.append(k); left -= 1
		if left < n: ev(["pick", c.id])
		if left > 0: drop(k, p, left, 0.3)
# Meldung, wo die Sache steckt und wie man sie benutzt
func _pocket(c: Chr, k: String) -> String:
	var l := c.pockets(); var i := l.size() - 1
	while i > 0 and l[i][0] != k: i -= 1
	return "%s eingesteckt%s, %s" % [D.nice(k), " (%d von %d)" % [l[i][1], D.STACK[k]] if D.STACK.has(k) else "", "mit %d in die Hand" % (i + 1) if D.ITEMS[k].t > 0 else "wirkt von selbst"]
func drop_held(c: Chr) -> void:
	if not c.alive or c.veh >= 0 or (c.inside() and c.carry.is_empty() and c.held == ""): return
	if not c.carry.is_empty(): var kk: String = ("tub:" + c.carry.a) if c.carry.k != "corpse" else "ammo"; _drop_carry(c); ev(["drop", c.id, kk])
	elif c.held != "":
		# eins fallen lassen, der Rest bleibt in der Hand
		if not c.act.is_empty(): c.act = {}; ev(["act-", c.id])
		c.use_up(c.held); drop(c.held, c.pos + D.fwd(c.yaw) * 1.1 if not c.inside() else vehs[c.roof].to_world(Vector3(0.12, 0, vehs[c.roof].door_end() + 0.6)), 1, 0.12); ev(["drop", c.id, c.held])
		if not c.items.has(c.held): c.held = ""
	elif c.weapon != "pistol": var kw := c.weapon; drop(c.weapon, c.pos + D.fwd(c.yaw), c.mag + c.res[c.weapon], 0.2); c.weapon = "pistol"; c.mag = 10; ev(["drop", c.id, kw])
func _pidx(c: Chr, k: String) -> int:
	var l := c.pockets()
	for i in range(l.size() - 1, -1, -1): if l[i][0] == k: return i
	return -1
# Zahlentaste: Sache in die Hand nehmen oder wieder einstecken. Im Fahrzeug wird sie gleich benutzt
func take_item(c: Chr, i: int) -> void:
	var l := c.pockets()
	if i < 0 or i >= l.size() or not c.alive or not c.act.is_empty(): return
	if c.veh >= 0: use_item(c, i); return
	if not c.carry.is_empty(): ev(["msg", c.id, "Leg erst ab, was du trägst."]); return
	c.held = "" if c.held == l[i][0] else l[i][0]; c.reload_t = 0.0; ev(["held", c.id, c.held])
func quick_heal(c: Chr) -> void:
	for k in ["pills", "medkit"]: if c.items.has(k): use_item(c, _pidx(c, k)); return
	ev(["msg", c.id, "Du hast nichts zum Heilen dabei."])
func use_item(c: Chr, i: int) -> void:
	var l := c.pockets()
	if i < 0 or i >= l.size() or not c.alive or not c.act.is_empty() or not c.carry.is_empty(): return
	var k: String = l[i][0]
	if k in ["pills", "medkit"]:
		if c.hp >= 100: ev(["msg", c.id, "Du bist schon gesund."]); return
		if c.veh >= 0 and c.seat == 0 and k == "medkit": ev(["msg", c.id, "Beim Fahren geht das nicht."]); return
	elif k == "repair":
		var v := near_veh(c)
		if c.veh >= 0 or v == null or v.hp >= v.maxhp: ev(["msg", c.id, "Stell dich neben einen kaputten Wagen."]); return
	else: ev(["msg", c.id, "%s: wird automatisch benutzt." % D.ITEMS[k].name]); return
	c.act = {"k": k, "a": i, "t": 0.0, "d": D.ITEMS[k].t}; ev(["act", c.id, k, D.ITEMS[k].t])
func eat(c: Chr, f: String) -> void:
	if c.veh < 0 or c.cool > 0: return
	var v: Veh = vehs[c.veh]
	for t in v.tubs:
		if t.f == f:
			t.n -= 1; c.cool = 0.8
			if t.n <= 0: v.tubs.erase(t)
			var b: String = {"zitrone": "speed", "erdbeere": "jump", "schoko": "armor"}.get(f, "")
			if b != "": c.boost[b] = 25.0
			ev(["eat", c.id, f]); return

# ================================================================ Kaufen
func stock(i: int) -> Array:
	match city.shops[i].kind:
		"markt": return ["tub:vanille", "tub:schoko", "tub:erdbeere", "tub:zitrone", "waffles", "cups", "pills", "medkit", "repair"]
		"dealer": return dealer[i]
	return D.PARTS.keys()
# dazu: so viele Teile liegen schon im Einkaufswagen
func cost(c_team: int, i: int, k: String, dazu := 0) -> int:
	var o: int = owner[city.shops[i].d]
	var p: float = D.price(k) * (1.5 if o >= 0 and o != c_team else 1.0)
	if news == "hitze" and k.begins_with("tub:"): p *= News.KUEBEL
	if D.PARTS.has(k): var v := truck_of(c_team); p *= pow(D.PART_UP, (v.parts.size() if v else 0) + dazu)
	return int(p)
func liefern() -> void:
	for i in vorrat.size(): if city.shops[i].kind == "markt": vorrat[i] = mini(D.MARKT_TUBS, vorrat[i] + 1)
# Ausverkaufte Kübel
func sold_out(i: int, k: String) -> bool: return k.begins_with("tub:") and vorrat[i] <= 0
func buy(c: Chr, i: int, k: String) -> void:
	if not c.alive or i < 0 or not stock(i).has(k): return
	var at: Vector3 = c.pos if c.veh < 0 else vehs[c.veh].pos
	if city.shops[i].pos.distance_to(at) > 12: return
	if sold_out(i, k): ev(["msg", c.id, "Hier gibt es gerade keine Kübel mehr."]); return
	var p := cost(c.team, i, k)
	if money[c.team] < p: ev(["msg", c.id, "Nicht genug Geld."]); return
	var v := truck_of(c.team); var near := v != null and v.pos.distance_to(at) < 32
	if D.PARTS.has(k):
		if not near or v.pos.distance_to(city.shops[i].pos) > 11: ev(["msg", c.id, "Fahrt den Wagen auf die gelbe Fläche."]); return
		if v.count(k) >= D.PARTS[k].max: ev(["msg", c.id, "Mehr davon passt nicht dran."]); return
		_mount(v, k); ev(["mount", v.id, k])
	elif k.begins_with("tub:"):
		if near and v.tubs.size() < v.cap(): v.tubs.append({"f": k.substr(4), "n": D.TUB_N})
		elif c.carry.is_empty() and c.veh < 0: c.carry = {"k": "tub", "a": k.substr(4), "n": D.TUB_N}
		else: ev(["msg", c.id, "Kein Platz für noch einen Kübel."]); return
		vorrat[i] -= 1
	elif k in ["waffles", "cups"]:
		if v == null: ev(["msg", c.id, "Ihr habt gerade keinen Wagen."]); return
		if v.get(k) >= D.BASE_MAX: ev(["msg", c.id, "Mehr als %d passen nicht in den Wagen." % D.BASE_MAX]); return
		v.set(k, mini(D.BASE_MAX, v.get(k) + D.BASE_PACK))
	elif D.WEAPONS.has(k):
		if c.weapon != "pistol" and near and v.arms.size() < 4: v.arms.append({"k": c.weapon, "n": c.mag + c.res[c.weapon]}); c.weapon = "pistol"
		_give(c, k, D.WEAPONS[k].mag + D.RESERVE[k], c.pos)
	elif k == "ammo" and c.weapon == "pistol": ev(["msg", c.id, "Die Pistole braucht keine Munition."]); return
	elif k == "bomb" and c.bombs >= 4: ev(["msg", c.id, "Mehr kannst du nicht tragen."]); return
	elif D.ITEMS.has(k) and not c.can_hold(k): ev(["msg", c.id, "Deine Taschen sind voll."]); return
	else:
		_give(c, k, 1, c.pos)
		if D.ITEMS.has(k): ev(["got", c.id, _pocket(c, k)])
	money[c.team] -= p; stats.buy += 1; ev(["buy", c.id])
func _mount(v: Veh, k: String) -> void:
	for i in D.SLOTS[k].size():
		if not v.parts.any(func(p): return p.t == k and p.s == i): v.parts.append({"t": k, "s": i, "hp": float(D.PARTS[k].hp)}); return
func truck_do(c: Chr, what: String, i: int) -> void:
	var v: Veh = vehs[c.veh] if c.veh >= 0 else near_veh(c)
	if v == null or v.kind != "truck" or v.team != c.team or not c.alive: return
	match what:
		"arm":
			if i < v.arms.size():
				var w: Dictionary = v.arms[i]; v.arms.remove_at(i)
				if c.weapon != "pistol": v.arms.append({"k": c.weapon, "n": c.mag + c.res[c.weapon]}); c.weapon = "pistol"
				_give(c, w.k, w.n, c.pos)
		"put": if c.weapon != "pistol" and v.arms.size() < 4: v.arms.append({"k": c.weapon, "n": c.mag + c.res[c.weapon]}); c.weapon = "pistol"; c.mag = 10; ev(["pick", c.id])
		"tub": if i < v.tubs.size() and c.carry.is_empty() and c.veh < 0: var t: Dictionary = v.tubs[i]; v.tubs.remove_at(i); c.carry = {"k": "tub", "a": t.f, "n": t.n}; ev(["grab", c.id])
# Befehle von Spielern: [name, ...]
func command(c: Chr, a: Array) -> void:
	if not a is Array or a.is_empty(): return
	match a[0]:
		"fire": if a[1] is Vector3: c.fire = true; fire(c, a[1].normalized())
		"reload": reload(c)
		"melee": melee(c)
		"bomb": if a[1] is Vector3: bomb(c, a[1].normalized())
		"act": act(c, str(a[1]), a[2])
		"cancel": cancel(c)
		"item": take_item(c, int(a[1]))
		"heal": quick_heal(c)
		"music": music(c)
		"dev": Dev.run(self, c, a)
		"seat": swap_seat(c, int(a[1]))
		"serve": if D.FLAV.has(a[1]): serve(c, a[1], int(a[2]), bool(a[3]), int(a[4]) if a.size() > 4 else -1)
		"away": send_away(c, int(a[1]))
		"wake": wake(c, int(a[1]))
		"eat": eat(c, str(a[1]))
		"buy": buy(c, int(a[1]), str(a[2]))
		"buyall": if a[2] is Array: for k in a[2].slice(0, 30): buy(c, int(a[1]), str(k))
		"perk": perk(c.team, str(a[1]))
		"truck": truck_do(c, str(a[1]), int(a[2]))
		"drop": drop_held(c)
		"trap": trap(c)
		"horn": if c.veh >= 0: vehs[c.veh].horn = 0.7; ev(["horn", c.veh])
		"vote": if time > D.POLICE_VOTE: votes[c.team] = true; ev(["msgt", c.team, "Ihr habt für die Polizei gestimmt."])
		"order": bots.order(c, str(a[1]))
		"crash": if c.veh == a[1]: crash(vehs[a[1]], clampf(a[2], 0, 40), a[3])
		"ram": if c.veh == a[1] and int(a[2]) < vehs.size(): rammed(vehs[a[1]], vehs[a[2]], clampf(a[3], 0, 45), a[4])
