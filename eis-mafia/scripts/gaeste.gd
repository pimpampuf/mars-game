class_name Gaeste
extends RefCounted
# Kunden, die zu richtigen Figuren werden: der Spion eines Teams auf der Flucht, seine zwei Angreifer und der Killer.
# Sie haben eigene Teamnummern (D.GAST + Familie, D.KILLER), damit sie bei keiner Familie mitzählen. c.guest sagt, wie sie aussehen,
# "-" heißt: gerade nicht im Spiel, der Platz wird wieder benutzt. Läuft nur beim Gastgeber.
var s: Sim
var war := {}                  # Teams, bei denen der Killer schon war, höchstens einmal je Runde
var wege := {}                 # Figur -> Bots.T, Weg beim Fahren
func spawn(kind: String, team: int, p: Vector3, yaw: float, mark: int, guest: String, hp: float) -> Chr:
	var c: Chr = null
	for q in s.chrs: if q.guest == "-": c = q; break
	if c == null: c = Chr.new(); c.id = s.chrs.size(); s.chrs.append(c); s.ev(["chr+", c.id])
	c.team = team; c.slot = 0; c.peer = 0; c.name = {"spion": "Spion", "helfer": "Handlanger", "killer": "Killer"}[kind]; c.guest = guest; c.gk = kind; c.mark = mark; c.gt = 0.0
	c.alive = true; c.hp = hp; c.hit_t = 9.0; c.veh = -1; c.seat = -1; c.roof = -1; c.in_veh = -1; c.held_by = -1; c.act = {}; c.carry = {}; c.boost = {}; c.items = []; c.bombs = 0; c.weapon = "pistol"; c.mag = 10; c.reload_t = 0.0; c.cool = 0.5; c.roll = 0.0; c.climb = 0.0
	c.first = -1; c.bot = null; c.pos = p; c.vel = Vector3.ZERO; c.yaw = yaw; c.pitch = 0.0; c.grounded = true; wege.erase(c.id); s.ev(["pos", c.id, p, -1, Vector3.ZERO, Vector3.ZERO]); return c
func weg(c: Chr) -> void:
	if c.veh >= 0: s.leave(c)
	c.guest = "-"; c.gk = ""; c.alive = false; c.hp = 0; c.held_by = -1; c.in_veh = -1; c.roof = -1
func fam(c: Chr) -> int: return c.team - D.GAST
# Der Spion merkt etwas und rennt
func flieht(k: Dictionary) -> Chr:
	var f := int(k.odd.substr(4)); var v: Veh = s.vehs[k.veh]
	var c := spawn("spion", D.GAST + f, k.p, k.y, v.team, "spion|%d|%d" % [k.look, f], clampf(k.get("hp", D.CUST_HP) / D.CUST_HP, 0.2, 1.0) * D.SPY.hp); s.cust.erase(k); s.ev(["spyrun", v.team, f]); return c
# Er ist entkommen: zwei Angreifer seines Teams kommen
func angriff(f: int, mark: int) -> void:
	var v := s.truck_of(mark); if v == null or s.out[f] or s.out[mark]: return
	s.spy_done("team", f)
	for i in 2:
		var p := Vector3.INF
		for j in 30:
			var a := s.rng.randf() * TAU; var q := v.pos + Vector3(cos(a), 0, sin(a)) * s.rng.randf_range(24, 36)
			if s.is_free(q, 0.5) and s.city.walk_path(q, v.pos).size() > 1: p = q; if not s.city.sees(q + Vector3(0, 1.5, 0), v.pos + Vector3(0, 2, 0)): break
		if p == Vector3.INF: p = s.free_spot(v.pos + Vector3(20, 0, 0), 0.4)
		spawn("helfer", D.GAST + f, p, D.yaw_of(v.pos - p), mark, "helfer|%d" % f, 100.0)
	s.tips[f] = {"v": v.id, "until": s.time + D.SPY.stay, "m": true}; s.ev(["strike", mark, f])
func tot(c: Chr) -> void:
	var good: int = c.mark
	if c.gk == "helfer" or good < 0 or good >= D.N: return
	if c.gk == "killer": s.money[good] += D.KILL.reward; s.drop(D.KILL.item[s.rng.randi() % D.KILL.item.size()], c.pos, 1, 0.5); s.ev(["guestdead", good, c.gk, -1, D.KILL.reward]); return
	s.money[good] += D.SPY.reward; s.popular(City.dist_at(c.pos), good, D.POP_OK); s.ev(["guestdead", good, c.gk, fam(c), D.SPY.reward])
func near(c: Chr) -> float:
	var d := 1e9
	for e in s.chrs: if e.alive and e.team == c.mark: d = minf(d, e.pos.distance_to(c.pos))
	return d
func tick(dt: float) -> void:
	for c in s.chrs:
		if c.guest == "" or c.guest == "-": continue
		c.gt += dt
		if not c.alive:
			if c.hit_t > 6.0: weg(c)
			continue
		match c.gk:
			"spion":
				if (near(c) > D.SPY.away and c.gt > D.SPY.min) or c.gt > D.SPY.max: var f := fam(c); var m: int = c.mark; weg(c); s.ev(["spyaway", m, f]); angriff(f, m)
				elif c.veh >= 0: _fahren(c, dt)
			"helfer": if c.gt > D.SPY.stay: s.ev(["poof", c.pos]); weg(c)
			"killer": if c.gt > D.KILL.time: s.ev(["poof", c.pos]); weg(c)
# Ziel möglichst weit weg von allen Verfolgern
func _fern(c: Chr) -> Vector3:
	var best := c.pos; var bs := -1e9
	for i in 14:
		var p: Vector3 = s.city.spots[s.rng.randi() % s.city.spots.size()].p; var d := 1e9
		for e in s.chrs: if e.alive and e.team == c.mark: d = minf(d, e.pos.distance_to(p) - e.pos.distance_to(c.pos))
		var sc := minf(d, 90.0) - p.distance_to(c.pos) * 0.25
		if p.distance_to(c.pos) > 40 and sc > bs: bs = sc; best = p
	return best
func _fahren(c: Chr, dt: float) -> void:
	var v: Veh = s.vehs[c.veh]; c.thr = 0; c.steer = 0; c.hb = false; c.nitro = false
	if not wege.has(c.id): wege[c.id] = Bots.T.new(); wege[c.id].goal = "flee"; wege[c.id].home = v.pos
	var q: Bots.T = wege[c.id]
	if q.path.is_empty() or q.pi >= q.path.size() - 2 or v.pos.distance_to(q.path[-1]) < 12: q.path = s.city.road_path(v.pos, _fern(c)); q.pi = 0
	if q.path.is_empty(): return
	s.bots.follow(c, v, q, dt)
	# steckt fest: aussteigen und zu Fuß weiter
	if v.pos.distance_to(q.home) > 4.0: q.home = v.pos; q.homet = 0.0
	else: q.homet += dt
	if q.homet > 6.0: q.homet = 0.0; if c.bot: c.bot.skip["v%d" % v.id] = s.time + 60; s.leave(c); wege.erase(c.id)
func brain(c: Chr, b: Bots.B) -> void:
	if c.gk == "spion":
		b.tgt = -1; b.tv = -1
		if c.veh >= 0: return
		# Ein Bürgerauto oder Motorrad in der Nähe? Eiswagen nimmt er nie
		var best: Veh = null; var bd := 45.0
		for v in s.vehs:
			if not v.kind in ["car", "moped"] or v.dead or v.hp < v.maxhp * 0.3 or v.speed() > 1.0 or v.seats.any(func(x): return x >= 0) or b.skip.get("v%d" % v.id, 0.0) > s.time: continue
			var d: float = v.pos.distance_to(c.pos)
			if d < bd: bd = d; best = v
		if best:
			var l := best.to_local(c.pos)
			if maxf(absf(l.x) - best.hw, 0) < 1.3 and maxf(absf(l.z) - best.hl, 0) < 1.3: s.enter(c, best, 0); best.driver_peer = 0; best.team = -1; b.goal = Vector3.INF; return
			if b.mode != "auto" or b.ja != best.id: b.jobt = s.time
			b.ja = best.id
			if s.time - b.jobt > 12.0: b.skip["v%d" % best.id] = s.time + 60
			s.bots._go(b, "auto", s.bots._side(best, c.pos), 0.5); return
		if b.goal == Vector3.INF or b.mode != "flucht" or c.pos.distance_to(b.goal) < 5.0: s.bots._go(b, "flucht", _fern(c), 3.0)
		return
	# Der Killer nimmt sich zuerst den vor, der ihn bedient hat
	if c.gk == "killer" and c.first >= 0:
		var e: Chr = s.chrs[c.first]
		if not e.alive: c.first = -1
		elif e.pos.distance_to(c.pos) < 5.0 or s.city.sees(c.eye(), e.body()): b.tgt = c.first; b.seen = maxf(b.seen, 1.0); b.react = 0.0
	if b.tgt >= 0: b.mode = "fight"; return
	if b.tv >= 0 and s.vehs[b.tv].pos.distance_to(c.pos) < 14.0: b.mode = "stehen"; b.goal = c.pos; b.until = 1.0; b.a = null; return
	var to: Chr = null; var td := 1e9
	for e in s.chrs: if e.alive and e.team == c.mark and e.pos.distance_to(c.pos) < td: td = e.pos.distance_to(c.pos); to = e
	if to: s.bots._go(b, "hunt", to.pos, 4.0)
