class_name Bots
extends RefCounted
# Computergegner und Mitspieler. Jedes Team hat einen Plan (T), jede Figur einen eigenen Kopf (B).
class T:
	var home := Vector3.ZERO; var homet := 0.0
	var goal := "start"; var pos := Vector3.ZERO; var path := PackedVector3Array(); var pi := 0; var t := 0.0; var until := 0.0; var tgt := -1; var d := -1
	var stuck := 0.0; var rev := 0.0; var rs := 1.0; var wait := 0.0; var order := ""; var heist_cd := 0.0; var hunt_cd := 0.0; var last := Vector3.ZERO; var think := 0.0; var trapped := false; var shop_cd := 0.0; var wish := ""; var seent := 0.0; var hup := 0.0; var holt := 0.0; var jagte := false; var goldig := false
class B:
	var mode := "ride"; var path := PackedVector3Array(); var pi := 0; var goal := Vector3.INF; var think := 0.0; var tgt := -1; var tv := -1; var seen := 0.0; var err := Vector2.ZERO; var errt := 0.0
	var strafe := 1.0; var st := 0.0; var a = null; var stuck := 0.0; var last := Vector3.ZERO; var react := 0.0; var until := 0.0; var repath := 0.0; var home := Vector3.ZERO; var homet := 0.0; var skip := {}; var since := 0.0; var job := ""; var jobt := 0.0; var jp := Vector3.ZERO; var ja := -1; var cover := Vector3.INF; var covt := 0.0; var fight := 0.0; var entt := 0.0; var carryt := 0.0; var fine := false
	# Charakter und Gedächtnis, siehe kopf.gd
	var neu := true; var zielk := 1.0; var reakk := 1.0; var mut := 0.5; var hopp := 0.5
	var mem := {}; var noti := {}; var lookt := 0.0; var boese := -1; var sicht := false          # mem: Figur -> zuletzt gesehen oder gehört
	var blick := Vector3.ZERO; var blicka := 0.0; var blickb := 0.0; var gl := 0.0; var glt := 0.0; var glz := 0.0   # kurz woanders hinschauen
	var plan := ""; var plant := 0.0; var raus := false; var raust := 0.0; var dk := 0.0; var flank := 1.0
	var maus := Vector2.ZERO; var pause := 0.0; var salve := 0; var rollt := 0.0
	var freu := 0.0; var freup := Vector3.ZERO; var ruht := 0.0
var s: Sim
var teams: Array = range(D.N).map(func(_i): return T.new())
var cool := T.new()
var cars := {}       # Streifenwagen -> T
const ERR := [6.6, 4.2, 2.1]
const REACT := [0.85, 0.42, 0.2]
const DREH := [5.5, 8.0, 11.0]      # so schnell drehen sie sich höchstens (rad/s)
var kopf: Kopf
var nur: Array = []      # nur für tools/turnier.gd: diese Teams steuern, leer heißt alle
func setup(sim: Sim) -> void: s = sim; kopf = Kopf.new(); kopf.s = sim; kopf.bots = self

func order(c: Chr, what: String) -> void:
	teams[c.team].order = what; teams[c.team].until = 0
	s.ev(["msgt", c.team, "%s: %s" % [c.name, "Folgt mir!" if what == "follow" else "Fahrt allein los!"]])
func tick(dt: float) -> void:
	kopf.tick(dt)
	for t in D.N: if not s.out[t] and (nur.is_empty() or nur.has(t)): _team(t, teams[t], dt)
	_coolcar(dt)
	for c in s.chrs:
		if c.peer != 0 or (not nur.is_empty() and c.team < D.N and not nur.has(c.team)): continue
		if c.bot == null: c.bot = B.new(); c.bot.think = s.rng.randf()
		if c.bot.neu: c.bot.neu = false; kopf.charakter(c, c.bot)
		c.mv = Vector3.ZERO; c.jump = false; c.fire = false; c.aim = false; c.sprint = false; c.duck = false
		if c.alive: _bot(c, c.bot, dt)
		else: c.bot.mode = "ride"; c.bot.goal = Vector3.INF
	for id in cars: _patrol(s.vehs[id], cars[id], dt)

# ================================================================ Team
func humans(t: int) -> Array: return s.chrs.filter(func(c): return c.team == t and c.peer != 0)
func dead_mates(t: int) -> Array: return s.chrs.filter(func(c): return c.team == t and not c.alive)
func _team(t: int, q: T, dt: float) -> void:
	q.think -= dt
	var v := s.truck_of(t)
	if q.think <= 0: q.think = 0.5; _plan(t, q, v)
	if v == null or v.dead: return
	# Fallen im eigenen Lager
	var L: Dictionary = s.lager[t]
	if L.open and L.by >= 0 and s.time - L.since > 15 and s.time > L.cd and not q.trapped:
		q.trapped = true
		if humans(t).is_empty() and s.rng.randf() < 0.25 + 0.2 * s.skill:
			for c in s.chrs: if c.team == t: s.trap(c); break
	if not L.open: q.trapped = false
	var di: int = v.seats[0]
	if di < 0 or s.chrs[di].peer != 0: return
	_drive(s.chrs[di], v, q, dt)
func _ready_to_go(t: int, v: Veh, q: T) -> bool:
	var all_ := true
	for c in s.chrs:
		if c.team != t or not c.alive or c.veh == v.id or c.roof == v.id: continue
		if c.peer != 0:
			if q.order != "go" and c.pos.distance_to(v.pos) < 70:
				# Wie ein ungeduldiger Mitspieler: einmal hupen, dann wieder Ruhe geben
				if q.wait > 5 and s.time > q.hup and v.sell.is_empty() and c.veh < 0: q.hup = s.time + 25.0; v.horn = 0.7; s.ev(["horn", v.id]); if v.seats[0] >= 0: kopf.say(s.chrs[v.seats[0]], "Kommst du?")
				return false
		elif c.pos.distance_to(v.pos) < 45: all_ = false
	return all_ or q.wait > 12
func _goal(q: T, g: String, p: Vector3, dur := 60.0) -> void: q.goal = g; q.pos = p; q.path = PackedVector3Array(); q.until = s.time + dur; q.stuck = 0; q.wait = 0
func _plan(t: int, q: T, v: Veh) -> void:
	if v == null or v.dead: q.goal = "none"; return
	var alarm: Dictionary = s.lager[t]
	if not s.duel and q.goal != "flee" and (v.hp < v.maxhp * 0.35 or s.alive_n(t) < 2) and _danger(t, v.pos, 40) > 0 and s.time - v.hurt < 5 and v.seats[0] >= 0 and s.chrs[v.seats[0]].peer == 0: s.stop_sell(v); _retreat(t, q, v, 16); return
	q.wait += 0.5
	# Überfall, den man nicht gewinnt: Vorsichtige Familien hauen ab, mutige kämpfen
	if not s.duel and q.goal != "flee" and s.time - v.hurt < 3 and _danger(t, v.pos, 32) >= 2 and v.seats[0] >= 0 and s.chrs[v.seats[0]].peer == 0 and humans(t).is_empty() and kopf.kraft(t, v.pos) < 0.95 - 0.7 * Kopf.fam(t).mut: s.stop_sell(v); _retreat(t, q, v, 18); return
	if q.goal == "sell" and not v.sell.is_empty() and s.time < q.until: return
	if q.goal == "shop" and s.time < q.until: _shopping(t, q, v); return
	if s.time < q.until and q.goal != "none" and q.goal != "start":
		if q.goal == "hunt":
			var e: Veh = s.vehs[q.tgt]
			if e.dead or e.team == t or e.team < 0 or (v.hp < v.maxhp * 0.3 and not s.duel): q.until = 0
			elif kopf.kennt(t, v, e): q.pos = e.pos; q.seent = s.time
			elif v.pos.distance_to(q.pos) < 24 or s.time - q.seent > 18: q.until = 0   # Spur verloren
		elif q.goal == "streife":
			var e := s.truck_of(q.tgt)
			if e == null or s.out[q.tgt] or v.pos.distance_to(q.pos) < 14: q.until = 0
			elif kopf.kennt(t, v, e): q.tgt = e.id; q.seent = s.time; _goal(q, "hunt", e.pos, 45)
		elif q.goal == "heist" and not _heist_ok(q.tgt): q.until = 0
		elif q.goal == "gold" and (s.vehs[q.tgt].team >= 0 or s.vehs[q.tgt].dead): q.until = 0
		elif q.goal == "kuehl":
			var k := _kuehl()
			if k: q.pos = k.pos
			elif not s.ground.any(func(g): return g.k.begins_with("tub:") and g.pos.distance_to(v.pos) < 30) or v.tubs.size() >= v.cap(): q.until = 0
		elif q.goal == "holen" and (s.lager[t].tubs.is_empty() or v.tubs.size() >= v.cap()) and not s.lager[t].open: q.until = 0
		elif q.goal == "revive":
			if s.chrs[q.tgt].alive: q.until = 0
			else: q.pos = s.chrs[q.tgt].pos
		if s.time < q.until: return
	# Tote zuerst
	for m in dead_mates(t):
		if m.in_veh == v.id: continue
		if _danger(t, m.pos, 34) > s.alive_n(t) - (1 if v.count("cannon") else 0) and fmod(s.time + t * 17, 60.0) < 38.0: _retreat(t, q, v, 14); return
		q.tgt = m.id; _goal(q, "revive", m.pos, 45); return
	# Duell der letzten zwei: nicht mehr verkaufen, sondern angreifen
	if s.duel:
		var o := -1; for k in D.N: if k != t and not s.out[k]: o = k
		if o >= 0:
			var ev_ := s.truck_of(o)
			if ev_: q.tgt = ev_.id; q.seent = s.time; _goal(q, "hunt", ev_.pos, 40); return
			for m in s.chrs: if m.team == o and m.alive: _goal(q, "jagd", m.pos, 12); return
	# Erst das eigene Lager leeren, das kostet nichts. Mit Menschen im Team entscheiden die, wohin es geht
	if v.tubs.size() < 2 and s.lager[t].tubs.size() and s.lager[t].trap <= 0 and humans(t).is_empty() and s.time > q.holt and v.pos.distance_to(s.city.lager[t].park) < 230: q.holt = s.time + 100.0; _goal(q, "holen", s.city.lager[t].park, 75); return
	# Der goldene Wagen gehört noch keinem: Gierige holen ihn sich
	if s.gold >= 0 and s.vehs[s.gold].team < 0 and not s.vehs[s.gold].dead and not q.goldig and s.time > 20.0 and humans(t).is_empty():
		q.goldig = true
		if s.rng.randf() < 0.15 + 0.6 * Kopf.fam(t).gier: q.tgt = s.gold; _goal(q, "gold", s.vehs[s.gold].pos, 70); return
	# Kühllaster-Jagd: Mutige und Gierige fahren zum Marktplatz, die anderen machen lieber in Ruhe Geschäfte
	if s.jagd and not q.jagte and v.hp > v.maxhp * 0.6 and s.alive_n(t) >= 2 and humans(t).is_empty():
		var k := _kuehl()
		if k and s.time < D.JAGD + D.JAGD_STAY + 15.0:
			q.jagte = true
			if s.rng.randf() < 0.2 + 0.5 * Kopf.fam(t).mut + 0.3 * Kopf.fam(t).gier: _goal(q, "kuehl", s.city.start_cool.pos, 70); return
	if v.tubs.size() < (1 if s.news == "hitze" else 2) or v.waffles <= D.LOW or v.cups <= D.LOW or (v.hp < v.maxhp * 0.45 and s.money[t] > 70):
		var mk := _shop(t, "markt", v.pos)   # nur hin, wenn das Geld dort auch für das reicht, was fehlt
		if s.money[t] >= s.cost(t, mk, "waffles" if v.tubs.size() >= 2 else "tub:vanille"): _goal(q, "shop", s.city.shops[mk].pos, 60); q.tgt = mk; return
	if (alarm.open and alarm.by >= 0) or alarm.alarm > s.time:
		if v.pos.distance_to(s.city.lager[t].pos) < 200: _goal(q, "defend", s.city.lager[t].door, 30); return
	var nparts := v.parts.size()
	q.wish = _wish(t, v)
	if q.wish != "" and s.time > q.shop_cd and s.money[t] > s.cost(t, _shop(t, "werkstatt", v.pos), q.wish) + 50: var m := _shop(t, "werkstatt", v.pos); _goal(q, "shop", s.city.shops[m].pos, 70); q.tgt = m; return
	if s.money[t] > 260 and s.time > q.shop_cd and s.rng.randf() < 0.35 and s.chrs.any(func(c): return c.team == t and c.alive and c.weapon == "pistol" and c.peer == 0): q.shop_cd = s.time + 60; var m := _shop(t, "dealer", v.pos); _goal(q, "shop", s.city.shops[m].pos, 60); q.tgt = m; return
	# Verteidigen und jagen
	var e := _hunt_target(t, v, q)
	if e >= 0: q.tgt = e; q.seent = s.time; q.hunt_cd = s.time + s.rng.randf_range(35, 80) * lerpf(1.0, 0.2, clampf((s.time - 480) / 420.0, 0, 1)); _goal(q, "hunt", kopf.wagen[t].get(e, [s.vehs[e].pos])[0], 45); return
	var f := Kopf.fam(t)
	# Rache: Wer uns zu oft geärgert hat, den suchen wir zu Hause auf
	if s.time > f.ruhe and s.time > q.hunt_cd and v.hp > v.maxhp * 0.6 and s.alive_n(t) >= 2 and s.districts(t) > 0:
		var w := -1; var gw := 3.2
		for o in D.N: if not s.out[o] and kopf.groll[t][o] * f.treu > gw: gw = kopf.groll[t][o] * f.treu; w = o
		if w >= 0:
			var hd := s.owner.find(w); var sp: Array = s.city.spots.filter(func(z): return z.d == hd); q.hunt_cd = s.time + 70.0; kopf.groll[t][w] *= 0.5
			if sp.size(): q.tgt = w; _goal(q, "streife", sp[s.rng.randi() % sp.size()].p, 55); return
	if s.time > 300 - 150 * f.gier and s.time > q.heist_cd and humans(t).is_empty() and s.rng.randf() < 0.05 + 0.3 * f.gier:
		var o: int = (t + 1 + s.rng.randi() % (D.N - 1)) % D.N; q.heist_cd = s.time + 240
		if not s.out[o] and s.lager[o].tubs.size() and s.time > s.lager[o].rest and v.tubs.size() < v.cap(): q.tgt = o; _goal(q, "heist", s.city.lager[o].door, 85); return
	_plan_sell(t, q, v)
func _kuehl() -> Veh:   # der Kühllaster, solange er noch etwas zu holen hat
	for v in s.vehs: if v.kind == "cool" and not v.dead and v.stolen < 6: return v
	return null
func _heist_ok(o: int) -> bool:
	var L: Dictionary = s.lager[o]; if L.tubs.is_empty() or L.trap > 0 or s.out[o]: return false
	return (L.taken < 2 and s.time - L.since < 20) if L.open else s.time > L.rest
func _danger(t: int, p: Vector3, r: float) -> int:
	var n := 0
	for e in s.chrs: if e.alive and not D.mates(e.team, t) and e.pos.distance_to(p) < r: n += 1
	return n
func _retreat(t: int, q: T, v: Veh, dur: float) -> void:
	var best := s.city.lager[t].park as Vector3; var bs := -1e9
	for i in 10:
		var p: Vector3 = s.city.spots[s.rng.randi() % s.city.spots.size()].p; var o: int = s.owner[City.dist_at(p)]
		var sc := -p.distance_to(v.pos) / 60.0 - _danger(t, p, 60) * 1.5 + (1.5 if o == t else 0.0)
		if p.distance_to(v.pos) > 60 and sc > bs: bs = sc; best = p
	_goal(q, "flee", best, dur)
func _hunt_target(t: int, v: Veh, q: T) -> int:
	var f := Kopf.fam(t)
	if s.time < D.SAFE * 0.9 or v.hp < v.maxhp * 0.55: return -1
	for d in 9:
		if s.owner[d] == t and s.time - s.attack[d][0] < 25 and s.attack[d][1] != t:
			var e := s.truck_of(s.attack[d][1])
			if e and City.dist_at(e.pos) == d and e.pos.distance_to(v.pos) < 230: return e.id
	# Ein Spion hat geplaudert
	if s.tips.has(t) and not s.tips[t].has("m"):
		var e: Veh = s.vehs[s.tips[t].v]
		if not e.dead and e.team >= 0 and e.team != t and e.pos.distance_to(v.pos) < 260: return e.id
	# Ohne eigenes Viertel erst wieder eins verkaufen. Und jede Familie hat ihre eigene Schonfrist am Anfang
	if s.time < q.hunt_cd or (not s.duel and (s.districts(t) == 0 or s.time < f.ruhe)): return -1
	var best := -1; var bs := 0.0; var end := clampf((s.time - 480) / 480.0, 0, 1)
	for e in s.vehs:
		if e.kind != "truck" or e.dead or e.team < 0 or e.team == t or e.team >= D.N or s.out[e.team] or not kopf.wo(t, e): continue
		var sc: float = kopf.groll[t][e.team] * 0.14 * f.treu + (0.4 if s.time - kopf.krach.get(e.id, -99.0) < 10.0 else 0.0) * (0.5 + f.gier) - 0.35 * (1.0 - f.mut) * (s.alive_n(e.team) - s.alive_n(t) + 1) + 1.0 - e.pos.distance_to(v.pos) / 220.0 + (0.4 if e.hp < e.maxhp * 0.5 else 0.0) + 0.15 * (v.parts.size() - e.parts.size()) + 0.12 * s.districts(e.team) + end * 0.6 + (0.3 if s.alive_n(e.team) < 3 else 0.0) + (0.35 if not e.sell.is_empty() else 0.0) + (0.5 if e.id == s.gold else 0.0) + (0.45 if e.team == s.jagdteam else 0.0)
		if sc > bs: bs = sc; best = e.id
	return best if s.rng.randf() < clampf(bs * (0.45 + 0.5 * end), 0, 0.95) * clampf((s.time - 120) / 240.0, 0.15, 1.0) * (0.55 + 0.9 * f.mut) else -1
func _shop(t: int, k: String, p: Vector3) -> int:
	var best := 0; var bd := 1e9
	for i in s.city.shops.size():
		if s.city.shops[i].kind != k: continue
		var o: int = s.owner[s.city.shops[i].d]; var d: float = s.city.shops[i].pos.distance_to(p) * (1.0 if o in [t, -1] else 1.7)
		if s.time < Kopf.fam(t).ruhe and D.DSTART[s.city.shops[i].d] not in [t, -1]: d *= 3
		if k == "markt" and s.vorrat[i] <= 0: d = d * 2.0 + 150.0
		if d < bd: bd = d; best = i
	return best
func _plan_sell(t: int, q: T, v: Veh) -> void:
	var best := -1; var bs := -1e9
	for d in 9:
		var o: int = s.owner[d]
		if s.time < D.SAFE and D.DSTART[d] >= 0 and D.DSTART[d] != t: continue
		var sc: float = -City.center(d).distance_to(v.pos) / 90.0 + s.rng.randf() * 1.2
		if o == t: sc += 2.4 if s.pop[d][t] < 62 else -1.5
		elif o < 0: sc += 3.0 + s.pop[d][t] * 0.025
		else: sc += 1.4 + (100 - s.pop[d][o]) * 0.022 + s.pop[d][t] * 0.02 + (2.0 if v.sig == D.FAMS[o] else 0.0) - s.districts(t) * 0.05 + s.districts(o) * 0.2
		if d == q.d and o != t: sc += 2.6   # dranbleiben, bis es kippt
		if s.time < 60.0 + Kopf.fam(t).ruhe * 0.6 and o == t: sc += 4.0
		for e in s.vehs: if e.kind == "truck" and e.team != t and e.team >= 0 and not e.dead and City.dist_at(e.pos) == d: sc -= 1.3
		if sc > bs: bs = sc; best = d
	q.d = best
	var pick := v.pos; var bd := 1e9; var l: Array = s.city.spots.filter(func(z): return z.d == best)
	for i in mini(22, l.size()):
		var p: Vector3 = l[s.rng.randi() % l.size()].p
		if s.stops.any(func(z): return z.p.distance_to(p) < D.STOP_RADIUS + 4): continue
		var dd := p.distance_to(v.pos) + s.rng.randf() * 40
		if dd < bd: bd = dd; pick = p
	_goal(q, "sell", pick, 50)
const WISH := [["cannon", "motor", "plate", "waffle", "plate", "turbo", "cannon", "plate", "motor", "ram"], ["motor", "cannon", "turbo", "plate", "plate", "waffle", "motor", "cannon", "plate"], ["plate", "cannon", "waffle", "plate", "motor", "plate", "ram", "plate", "motor", "cannon"], ["ram", "motor", "cannon", "plate", "motor", "turbo", "plate", "waffle", "cannon"]]
func _wish(t: int, v: Veh) -> String:
	var have := {}
	for k in WISH[t % 4]:
		have[k] = have.get(k, 0) + 1
		if v.count(k) < have[k]: return k
	return ""
func _shopping(t: int, q: T, v: Veh) -> void:
	if v.pos.distance_to(s.city.shops[q.tgt].pos) > 11 or v.speed() > 1: return
	var c: Chr = null
	for m in s.chrs: if m.team == t and m.alive and m.peer == 0 and m.veh == v.id: c = m; break
	if c == null: return
	var sh: Dictionary = s.city.shops[q.tgt]; q.until = s.time + 3
	var can := func(k): return s.money[t] >= s.cost(t, q.tgt, k)
	if sh.kind == "markt":
		if v.hp < v.maxhp * 0.6 and can.call("repair") and not c.items.has("repair"): s.buy(c, q.tgt, "repair"); return
		if c.items.has("repair") and v.hp < v.maxhp * 0.6: s.money[t] += 0; c.use_up("repair"); v.freeze = 6.0; v.hp = minf(v.maxhp, v.hp + v.maxhp * 0.5); q.until = s.time + 6; s.ev(["repaired", v.id]); return
		for k in ["waffles", "cups"]: if v.get(k) <= D.BASE_MAX - D.BASE_PACK and can.call(k): s.buy(c, q.tgt, k); return
		if v.tubs.size() < (2 if s.news == "hitze" else v.cap()) and can.call("tub:vanille"):   # bei Hitze schmilzt ein Vorrat nur weg
			for f in D.NORMAL:
				if not s.sold_out(q.tgt, "tub:" + f) and not v.tubs.any(func(x): return x.f == f): s.buy(c, q.tgt, "tub:" + f); return
		for m in s.chrs: if m.team == t and m.alive and m.peer == 0 and m.veh == v.id and not m.items.has("pills") and s.money[t] > 90: s.buy(m, q.tgt, "pills"); return
	elif sh.kind == "werkstatt":
		if v.freeze > 0: q.until = s.time + 2; return
		var k := _wish(t, v)
		if k != "" and can.call(k): s.buy(c, q.tgt, k); q.think = 1.1; return
		q.shop_cd = s.time + 45
	elif sh.kind == "dealer":
		for m in s.chrs:
			if m.team != t or m.peer != 0 or m.veh != v.id: continue
			for k in s.dealer[q.tgt]: if D.WEAPONS.has(k) and m.weapon == "pistol" and can.call(k): s.buy(m, q.tgt, k); return
	q.until = 0
# ---- Fahren
func _drive(c: Chr, v: Veh, q: T, dt: float) -> void:
	c.thr = 0; c.steer = 0; c.hb = false; c.nitro = false
	if not v.sell.is_empty() or v.freeze > 0: q.wait = 0; return
	if q.goal in ["none", "start"]: return
	if not _ready_to_go(c.team, v, q) and v.speed() < 3: return
	var d := v.pos.distance_to(q.pos); var near := {"sell": 5.0, "shop": 9.5, "revive": 9.0, "hunt": 13.0, "heist": 9.0, "defend": 12.0, "streife": 10.0, "kuehl": 16.0, "holen": 5.0, "gold": 9.0}.get(q.goal, 6.0) as float
	if q.goal == "shop" and s.city.shops[q.tgt].kind == "werkstatt": near = 8.5
	if q.goal == "hunt":
		var e: Veh = s.vehs[q.tgt]
		if d < 30 and e.speed() > 4 and s.city.sees(v.pos + Vector3(0, 1.5, 0), e.pos + Vector3(0, 1.5, 0)): steer_to(c, v, e.pos + e.vel3() * 0.6, 30.0, q, dt); c.nitro = true; return
		if v.count("ram") and d < 34 and e.speed() < 4 and s.city.sees(v.pos + Vector3(0, 1.5, 0), e.pos + Vector3(0, 1.5, 0)) and int(s.time / 7) % 2 == 0: steer_to(c, v, e.pos, 30.0, q, dt); c.nitro = true; return
	if d < near:
		if v.speed() > 0.6: c.thr = -1.0 if v.vel.dot(v.fwd2()) > 0.5 else 0.0; c.hb = true
		elif q.goal == "sell":
			var b := s.sell_block(v)
			if b == "": s.music(c); q.until = s.time + 110
			else: q.until = 0
		return
	if q.path.is_empty() or (q.goal == "hunt" and s.time - q.t > 2.5): q.path = s.city.road_path(v.pos, q.pos); q.path.append(q.pos if q.goal != "sell" else q.pos); q.pi = 0; q.t = s.time
	follow(c, v, q, dt)
	# Festgefahren: nach 20 Sekunden zurück auf die Straße setzen, sofern dort Platz ist
	if v.pos.distance_to(q.home) > 5.0: q.home = v.pos; q.homet = 0.0
	else: q.homet += dt
	if q.homet > 20.0:
		q.homet = 10.0; var P := s.city.road_path(v.pos, q.pos)
		for i in mini(6, P.size()):
			var p := P[i]; p.y = 0
			if p.distance_to(v.pos) < 25 and s.city.clear(p, 2.4) and not s.vehs.any(func(o): return o != v and o.pos.distance_to(p) < 6):
				v.pos = p; v.vel = Vector2.ZERO; if i + 1 < P.size(): v.yaw = D.yaw_of(P[i + 1] - P[i])
				q.path = PackedVector3Array(); q.rev = 0; q.homet = 0.0; break
func follow(c, v: Veh, q: T, dt: float) -> void:
	# weich dem Weg folgen: ein Stück voraus zielen, vor Kurven bremsen
	var P := q.path; var n := P.size(); var bd := v.pos.distance_squared_to(P[mini(q.pi, n - 1)])
	for i in range(q.pi + 1, mini(q.pi + 7, n)): var e := v.pos.distance_squared_to(P[i]); if e < bd: bd = e; q.pi = i
	if q.pi < n - 1 and bd < 9.0: q.pi += 1
	var sp := v.speed(); var i := mini(q.pi, n - 1); var left := 4.5 + sp * 0.42; var p := P[i]; var at := v.pos
	while true:
		var l := at.distance_to(P[i]); if l >= left: p = at.lerp(P[i], left / l); break
		left -= l; at = P[i]; p = at; if i >= n - 1: break
		i += 1
	# Kurve auf den nächsten Metern
	var turn := 0.0; var way := v.pos.distance_to(P[mini(q.pi, n - 1)]); var lim := 40.0; var j := mini(q.pi, n - 1)
	while j < n - 2 and way < 7.0 + sp * 1.5:
		var a := P[j + 1] - P[j]; var b := P[j + 2] - P[j + 1]; var l := a.length(); if l > 0.5 and b.length() > 0.5: turn = absf(angle_difference(D.yaw_of(a), D.yaw_of(b))) / maxf(l, 2.0)
		if turn > 0.05: lim = minf(lim, maxf(6.5, sqrt(7.0 / turn) + maxf(0, way - 5.0) * 0.45))
		way += l; j += 1
	if j >= n - 2: lim = minf(lim, maxf(4.0, (way + P[j].distance_to(P[n - 1])) * 0.8))
	steer_to(c, v, p, lim, q, dt)
func steer_to(c, v: Veh, p: Vector3, lim: float, q: T, dt: float) -> void:
	var l := v.to_local(p); var ang := atan2(l.x, -l.z); var sp := v.vel.dot(v.fwd2())
	# Hindernisse voraus
	var f := D.fwd(v.yaw); var look := clampf(sp * 0.9, 5, 16)
	for o in s.vehs:
		if o == v or not o.solid() or (o.kind == "moped" and o.seats[0] >= 0) or (q.goal == "hunt" and o.id == q.tgt): continue
		var ol: Vector3 = v.to_local(o.pos)
		if ol.z < -1 and ol.z > -look - 3 and absf(ol.x) < 2.4 + (0.8 if o.kind == "truck" else 0.0):
			ang += (-0.45 if ol.x > -0.3 else 0.45); lim = minf(lim, 9.0)
	var thr := 1.0; var st := clampf(ang * 1.9, -1, 1)
	if s.news == "schnee": lim = lim * 0.72 if lim < 30.0 else minf(lim, 15.0)   # glatt: früher bremsen
	if absf(ang) > 1.0: lim = minf(lim, 6.5)
	elif absf(ang) > 0.45: lim = minf(lim, 11.0)
	if sp > lim: thr = -1.0 if sp > lim + 2 else 0.0
	if v.pos.distance_to(q.last) < 0.6 * dt * 4: q.stuck += dt
	else: q.stuck = maxf(0, q.stuck - dt * 2)
	q.last = v.pos
	if q.stuck > 1.1 and q.rev <= 0: q.rev = s.rng.randf_range(0.9, 1.7); q.stuck = 0; q.rs = -1.0 if s.rng.randf() < 0.25 else 1.0
	if q.rev > 0:
		q.rev -= dt; thr = -1.0; st = -signf(ang) * q.rs
		if q.rev <= 0: q.path = PackedVector3Array() if q.goal != "cool" else q.path
	c.thr = thr; c.steer = st; c.nitro = absf(ang) < 0.15 and lim > 25 and q.goal in ["hunt", "revive", "defend", "flee", "streife"]
class Dummy:
	var thr := 0.0
	var steer := 0.0
	var nitro := false
	var hb := false
func _coolcar(dt: float) -> void:
	for v in s.vehs:
		if v.kind != "cool" or v.dead: continue
		v.nthr = 0; v.nsteer = 0
		if v.hp < v.maxhp * 0.45: return
		cool.goal = "cool"
		# Kühllaster-Jagd: einmal für alle zum Marktplatz, dort bleibt er stehen
		if s.jagd and not cool.trapped: cool.trapped = true; cool.path = s.city.road_path(v.pos, s.city.start_cool.pos); cool.pi = 0; cool.wait = 0.0; cool.until = -1.0
		if cool.until < 0 and cool.trapped and (cool.path.is_empty() or cool.pi >= cool.path.size() - 1 and v.pos.distance_to(cool.path[-1]) < 8): cool.until = s.time + D.JAGD_STAY; cool.path = PackedVector3Array()
		if cool.until > s.time: return
		if cool.path.is_empty() or cool.pi >= cool.path.size() - 1 and v.pos.distance_to(cool.path[-1]) < 8:
			var p: Vector3 = s.city.spots[s.rng.randi() % s.city.spots.size()].p; cool.path = s.city.road_path(v.pos, p); cool.pi = 0; cool.wait = 14.0; s.ev(["bell", v.id])
		if cool.wait > 0: cool.wait -= dt; return
		if cool.until >= 0: for c in s.chrs: if c.alive and c.veh < 0 and c.team < D.N and c.pos.distance_to(v.pos) < 7 and c.peer != 0: return
		var dm := Dummy.new(); follow(dm, v, cool, dt); v.nthr = dm.thr * 0.9; v.nsteer = dm.steer; return
func _patrol(v: Veh, q: T, dt: float) -> void:
	if v.dead or v.seats[0] < 0: return
	var c: Chr = s.chrs[v.seats[0]]
	if c.team != D.POL: return
	c.thr = 0; c.steer = 0; c.hb = false; q.think -= dt
	if q.think <= 0:
		q.think = 3.0; var bd := 1e9
		for e in s.chrs: if e.alive and e.team < D.N and e.pos.distance_to(v.pos) < bd: bd = e.pos.distance_to(v.pos); q.pos = e.pos
		q.path = s.city.road_path(v.pos, q.pos); q.path.append(q.pos); q.pi = 0
	if v.pos.distance_to(q.pos) < 18 and s.city.sees(v.pos + Vector3(0, 1.5, 0), q.pos + Vector3(0, 1.5, 0)):
		c.hb = true; c.thr = -1 if v.vel.dot(v.fwd2()) > 1 else 0
		if v.speed() < 3: for i in v.seats: if i >= 0: s.leave(s.chrs[i])
	elif q.path.size(): q.goal = "patrol"; follow(c, v, q, dt)

# ================================================================ Einzelne Figur
func _bot(c: Chr, b: B, dt: float) -> void:
	b.think -= dt; b.st -= dt; b.repath -= dt; b.react = maxf(0, b.react - dt)
	if c.veh >= 0: b.goal = Vector3.INF   # sonst steigt man nach dem Aussteigen sofort wieder ein
	if b.think <= 0: b.think = (0.35 if b.tgt < 0 or c.guest != "" else 0.2) + s.rng.randf() * 0.15; _look(c, b); _decide(c, b)
	var v: Veh = s.vehs[c.veh] if c.veh >= 0 else null
	if v:
		if c.seat == 0: return
		if v.kind == "truck" and c.seat == 1: _serve(c, b, v, dt); return
		if b.tgt >= 0 or b.tv >= 0: _shoot(c, b, dt)
		else: c.yaw = lerp_angle(c.yaw, v.yaw, 3 * dt); c.pitch = 0
		return
	if not c.act.is_empty():
		if c.act.k == "revive" and b.tgt >= 0 and c.hit_t < 1.0 and c.act.t < c.act.d * 0.6: s.cancel(c)
		if c.act.get("k") != "pills": return
	if b.mode == "fight" and b.tgt >= 0 and s.chrs[b.tgt].alive: _fight(c, b, dt); return
	if c.guest == "" and c.carry.is_empty() and _leerlauf(c, b, dt): return
	if b.mode == "inwalk": var iw := b.jp - c.pos; iw.y = 0; c.mv = iw.normalized() if iw.length() > 0.5 else Vector3.ZERO; return
	if b.goal == Vector3.INF: return
	var d := Vector2(b.goal.x - c.pos.x, b.goal.z - c.pos.z).length()
	if d > b.until: _walk(c, b, b.goal, dt)
	elif b.mode == "wache" and b.tgt < 0:
		var v2 := s.truck_of(c.team); var out_ := c.pos - (v2.pos if v2 else Vector3.ZERO)
		# Wache: in eine Richtung schauen, dann plötzlich in eine andere
		if s.time > b.glt: b.glt = s.time + s.rng.randf_range(0.9, 3.2); b.gl = s.rng.randf_range(-1.5, 1.5); b.dk = s.time + 2.0 if s.rng.randf() < 0.12 else 0.0
		_dreh(c, b, b.blick if s.time > b.blicka and s.time < b.blickb else c.pos + D.fwd(D.yaw_of(out_) + b.gl) * 9.0, dt); c.duck = s.time < b.dk
	elif b.a:
		# Liegen mehrere Sachen übereinander, bietet das Menü nur eine an. Bots greifen gezielt zu, sonst stehen sie ewig davor
		if b.a[0] == "take":
			if c.roll <= 0 and c.carry.is_empty(): s._act_done(c, {"k": "take", "a": b.a[1]})
			b.goal = Vector3.INF; b.think = 0.15; return
		s.act(c, b.a[0], b.a[1] if b.a.size() > 1 else null); b.think = minf(b.think, 0.1)
		if b.a[0] == "gate": b.a = null; b.goal = Vector3.INF; b.think = 0.1; return   # sonst geht das Tor auf und zu
		# Steht ein anderes Fahrzeug dichter dran, greift „Einsteigen“ ins Leere
		if b.a[0] == "enter" and c.veh < 0 and not c.inside() and c.act.is_empty():
			b.entt += dt
			if b.entt > 2.0: b.entt = 0.0; var ev_: Veh = s.vehs[b.a[1]]; if not ev_.dead and ev_.team in [-1, c.team] and ev_.seats.has(-1): s.enter(c, ev_, ev_.free_seat())
		else: b.entt = 0.0
	if (b.tgt >= 0 or (b.tv >= 0 and (c.guest != "" or s.vehs[b.tv].kind == "cool"))) and b.seen > 0.4 and c.carry.is_empty(): _shoot(c, b, dt)
# Freie Sicht, auch durch ein Wagenfenster. Wagen versperren sie, das Wegenetz kennt nur Häuser
func _frei(c: Chr, e: Chr) -> bool:
	if s.box_of(e) < 0 or s.box_of(e) == s.box_of(c): return s.free_line(c.eye(), e.body(), [c.roof, c.veh, e.roof, e.veh])
	var d := e.body() - c.eye(); var l := d.length(); return l > 0.5 and s.trace(c.eye(), d / l, l + 0.6, c).get("c", -1) == e.id
# Wen sieht die Figur? Nur was im Blickfeld liegt, und Fernes, Geducktes oder Stehendes fällt später auf
func _look(c: Chr, b: B) -> void:
	if c.guest != "": _look_gast(c, b); return
	var dtl := clampf(s.time - b.lookt, 0.05, 0.6); b.lookt = s.time; var bx := s.box_of(c); var gun := s.gunner(c); var best := -1; var bs := 1e9; var reach := 52.0 if c.weapon in ["rifle", "launcher"] or gun else 42.0
	reach = minf(reach, News.sicht(s) if bx < 0 or c.veh < 0 else 1e9)   # Stromausfall und Schneesturm
	var cone := 2.2 if c.veh >= 0 else 1.2; var alt := b.tgt
	for e in s.chrs:
		if D.mates(e.team, c.team) or not e.alive or s.is_safe(e) or b.skip.get("f%d" % e.id, 0.0) > s.time: continue
		var d: float = e.pos.distance_to(c.pos); var eb := s.box_of(e)
		if d > reach or (eb != bx and (bx >= 0 or d > 22.0)): continue
		var m: Dictionary = b.mem.get(e.id, {}); var kennt: bool = not m.is_empty() and s.time - m.t < 3.0
		var off := absf(angle_difference(c.yaw, D.yaw_of(e.pos - c.pos)))
		if off > cone and e.id != alt and eb != bx or (off > cone and bx < 0 and e.id != alt):
			# hinter einem: nur Schritte aus der Nähe hört man
			if not _friedlich(c, e, d) and d < (9.0 if e.vel.length() > 7.0 else 4.5) and not e.duck and e.veh < 0: kopf.merke(b, e, e.pos, Vector3.ZERO, true); kopf._hin(c, b, e.pos, 0.9)
			continue
		if not _frei(c, e): continue
		var k: float = b.noti.get(e.id, [0.0, 0.0])[0] if s.time - b.noti.get(e.id, [0.0, -9.0])[1] < 2.0 else 0.0
		k += dtl * lerpf(7.0, 1.3, d / reach) * (0.5 if e.duck else 1.0) * (1.5 if e.vel.length() > 5 else 0.8) * (3.0 if kennt else 1.0) * (1.5 if off < 0.4 else 1.0); b.noti[e.id] = [minf(k, 2.0), s.time]
		if k < 1.0: continue
		if _friedlich(c, e, d): kopf._hin(c, b, e.pos, 1.0); continue
		if not kennt: _ruf(c, b, e)
		kopf.merke(b, e, e.pos, e.vel, false)
		var sc := d * (0.7 if e.id == alt else 1.0) * (0.72 if e.hp < 45 and d < 25 else 1.0) * (0.65 if e.id == b.boese and c.hit_t < 4 else 1.0)
		for o in s.chrs: if o.team == c.team and o != c and o.alive and o.peer == 0 and o.bot and o.bot.tgt == e.id: sc *= 0.85   # zusammen auf einen
		if sc < bs: bs = sc; best = e.id
	b.sicht = best >= 0
	# Gerade hinter der Ecke verschwunden: dranbleiben, aber nur am letzten bekannten Ort
	if best < 0 and alt >= 0 and s.chrs[alt].alive and b.mem.has(alt) and s.time - b.mem[alt].t < 2.5 + 1.5 * b.mut and s.box_of(s.chrs[alt]) == bx: best = alt
	if best != alt: b.react = REACT[s.skill] * b.reakk * s.rng.randf_range(0.75, 1.35) * (0.55 if best >= 0 and s.time - b.blickb < 1.5 else 1.0); b.seen = 0.0; b.fight = s.time; b.plan = ""; b.maus = Vector2(s.rng.randfn(), s.rng.randfn() * 0.5) * 0.09 * b.zielk
	elif best >= 0 and s.time - b.fight > 14 and c.hit_t > 9 and s.chrs[best].hit_t > 9: b.skip["f%d" % best] = s.time + 15.0; b.fight = s.time; best = -1
	b.tgt = best; b.tv = -1
	_look_wagen(c, b, bx, best, bs)
	if b.sicht or b.tv >= 0: b.seen += dtl
	elif best < 0: b.seen = 0.0
# Am Anfang fängt nicht jede Familie gleich Streit an: Wer einem nichts getan hat und Abstand hält, wird nur beobachtet
func _friedlich(c: Chr, e: Chr, d: float) -> bool:
	return c.team < D.N and e.team < D.N and not s.duel and s.time < Kopf.fam(c.team).ruhe and d > 9.0 and c.hit_t > 8.0 and kopf.groll[c.team][e.team] < 0.25 and teams[c.team].goal != "kuehl"
# Mitspieler in Rufweite wissen nach dem Zuruf ungefähr Bescheid
func _ruf(c: Chr, b: B, e: Chr) -> void:
	if b.mem.has(e.id) and s.time - b.mem[e.id].t < 8.0 or e.team >= D.N: return
	for m in s.chrs: if m.team == c.team and m != c and m.peer == 0 and m.bot and m.alive and m.pos.distance_to(c.pos) < 40 and not b.mem.has(e.id): kopf.merke(m.bot, e, e.pos, Vector3.ZERO, true)
	kopf.say(c, "Da sind %s!" % D.TEAM[e.team] if s.rng.randf() < 0.6 else "Vorsicht, da!", 14.0)
func _look_gast(c: Chr, b: B) -> void:
	var bx := s.box_of(c); var best := -1; var bd := 48.0 if c.weapon in ["rifle", "launcher"] or (c.veh >= 0 and c.seat == 2) else 36.0
	for e in s.chrs:
		if D.mates(e.team, c.team) or not e.alive or (c.mark >= 0 and e.team != c.mark) or s.is_safe(e) or s.box_of(e) != bx or b.skip.get("f%d" % e.id, 0.0) > s.time: continue
		var d: float = e.pos.distance_to(c.pos) * (0.7 if e.id == b.tgt else 1.0)
		if d < bd and s.free_line(c.eye(), e.body(), [c.roof, c.veh, e.roof, e.veh]): bd = d; best = e.id
	b.sicht = best >= 0
	if best != b.tgt: b.react = REACT[s.skill]; b.seen = 0.0; b.fight = s.time
	elif best >= 0 and s.time - b.fight > 14 and c.hit_t > 9 and s.chrs[best].hit_t > 9: b.skip["f%d" % best] = s.time + 15.0; b.fight = s.time; best = -1   # keiner trifft: etwas anderes tun
	b.tgt = best; b.tv = -1
	_look_wagen(c, b, bx, best, bd)
	if b.tgt >= 0 or b.tv >= 0: b.seen += 0.4
	else: b.seen = 0
func _look_wagen(c: Chr, b: B, bx: int, best: int, bd: float) -> void:
	if bx < 0 and (best < 0 or (s.gunner(c) and bd > 12) or c.weapon == "launcher"):
		var vd := 52.0 if s.gunner(c) else 34.0
		for e in s.vehs:
			if e.kind == "cool" and c.team < D.N and not e.dead and e.stolen < 6 and teams[c.team].goal == "kuehl" and best < 0 and e.pos.distance_to(c.pos) < 40 and s.city.sees(c.eye(), e.pos + Vector3(0, 2.0, 0)): b.tv = e.id; break
			if e.dead or e.kind != "truck" or e.team < 0 or D.mates(e.team, c.team) or (c.mark >= 0 and e.team != c.mark) or e.seats.all(func(x): return x < 0) or (s.time < D.SAFE and D.DSTART[City.dist_at(e.pos)] == e.team) or (c.team < D.N and e.team < D.N and not s.duel and s.time < Kopf.fam(c.team).ruhe and kopf.groll[c.team][e.team] < 0.25 and teams[c.team].goal != "kuehl"): continue
			var d: float = e.pos.distance_to(c.pos)
			if d < vd and s.city.sees(c.eye(), e.pos + Vector3(0, 2.0, 0)): vd = d; b.tv = e.id
func _go(b: B, m: String, p: Vector3, r: float, a = null) -> void:
	if b.goal == Vector3.INF or b.goal.distance_to(p) > 2.0: b.path = PackedVector3Array(); b.since = s.time
	if s.time - b.since > 14 and m in ["take", "loot"]: b.skip[a[1]] = s.time + 180; b.since = s.time
	b.mode = m; b.goal = p; b.until = r; b.a = a
func _side(v: Veh, p: Vector3, z := -1.1) -> Vector3:
	var a := v.to_world(Vector3(-v.hw - 0.75, 0, z)); var c := v.to_world(Vector3(v.hw + 0.75, 0, z))
	if not s.is_free(a, 0.3): return c
	if not s.is_free(c, 0.3): return a
	return a if a.distance_to(p) < c.distance_to(p) else c
func _decide(c: Chr, b: B) -> void:
	if c.guest != "": s.gaeste.brain(c, b); return
	var t := c.team; var v: Veh = s.truck_of(t) if t < D.N else null
	if c.hp < 48 and c.hit_t > 1.2 and c.act.is_empty() and c.carry.is_empty() and not (c.veh >= 0 and c.seat == 0):
		var pk := c.pockets().map(func(x): return x[0]); var i := pk.find("medkit") if c.hit_t > 5 and c.veh < 0 else -1
		if i < 0: i = pk.find("pills")
		if i >= 0: s.use_item(c, i)
	if t == D.POL: _police_bot(c, b); return
	var q: T = teams[t]
	if not c.act.is_empty(): return
	if c.veh >= 0:
		var cv: Veh = s.vehs[c.veh]
		if cv.kind != "truck": s.leave(c); return
		if cv.team != t and c.seat >= 0:
			# Wagen gehört uns nicht mehr (Mitspieler haben einen anderen genommen)
			s.leave(c); return
		if _intruder(cv) and (c.seat > 0 or cv.speed() < 6):
			if b.skip.get("wehr", 0.0) == 0.0: b.skip["wehr"] = s.time + REACT[s.skill] + 0.3
			elif s.time > b.skip["wehr"]: b.skip.erase("wehr"); s.go_in(c, cv, Vector3(0.0, 0, -0.4 if c.seat == 0 else 0.3)); b.think = 0
			return
		b.skip.erase("wehr")
		# Platz verteilen: Fahrer, dann Schütze, dann Verkäufer. Beim Verkaufen muss hinten jemand stehen
		if cv.seats[0] < 0 and c.seat != 0 and cv.sell.is_empty() and (humans(t).all(func(h): return not h.alive or (h.veh != cv.id and h.roof != cv.id)) or q.order == "go" or (cv.seats.all(func(x): return x < 0 or s.chrs[x].peer == 0) and not humans(t).any(func(h): return h.alive and h.roof == cv.id))): s.swap_seat(c, 0); return
		if not cv.sell.is_empty():
			if cv.seats[1] < 0 and c.seat in [2, Veh.BEI]: s.swap_seat(c, 1); return
			if cv.seats[1] < 0 and c.seat == 0 and cv.speed() < 0.5: s.swap_seat(c, 1); return
			if c.seat == 1 and cv.seats[0] < 0 and cv.sell.left <= 0 and s.front_cust(cv).is_empty(): s.swap_seat(c, 0); return
		if cv.speed() < 2.0:
			for m in dead_mates(t):
				if (m.in_veh == cv.id or (m.pos.distance_to(cv.pos) < 26 and m.held_by < 0 and _safe_revive(t, m, c))) and not _claimed(t, m.id, c) and (c.seat != 0 or not s.chrs.any(func(x): return x.team == t and x != c and x.alive and x.pos.distance_to(m.pos) < 40)) and b.skip.get("m%d" % m.id, 0.0) < s.time: b.skip["m%d" % m.id] = s.time + 12.0; s.leave(c); b.think = 0; return
			if _raid_ok(t, q) and (c.seat == 1 or (c.seat == 2 and not s.gunner(c))) and s.vehs[q.tgt].pos.distance_to(cv.pos) < 26: s.leave(c); return
			if c.seat > 0 and cv.pos.distance_to(q.pos) < (22.0 if q.goal == "kuehl" else 12.0 if q.goal == "gold" else 8.0) and (q.goal == "kuehl" and not s.gunner(c) or q.goal == "holen" or q.goal == "gold") and s.time < q.until: s.leave(c); return
			if q.goal in ["heist", "defend"] and c.seat > 0 and (_heist_ok(q.tgt) if q.goal == "heist" else s.lager[t].open and s.city.in_lager(s.city.lager[t].in) >= 0 and _danger(t, s.city.lager[t].in, 14) > 0) and cv.pos.distance_to(q.pos) < 14 and s.time < q.until: s.leave(c); return
			if _get_out(c, b, cv, q): b.job = ""; s.leave(c); b.think = 0; return
			if c.seat > 0 and b.tgt >= 0 and s.chrs[b.tgt].veh < 0 and s.chrs[b.tgt].pos.distance_to(c.pos) < 14 and cv.seats[0] >= 0 and not cv.sell.is_empty() and c.seat == 2 and not s.gunner(c): s.leave(c); return
		return
	if c.inside(): _decide_in(c, b, s.vehs[c.roof], q); return
	# ---- zu Fuß
	var il := s.city.in_lager(c.pos)
	if il >= 0 and not s.lager[il].open:
		if il == t: s._gate(t, true); s.lager[t].by = -1
		return
	if _raid_ok(t, q) and c.carry.is_empty() and s.vehs[q.tgt].pos.distance_to(c.pos) < 11 and c.hp > 35:
		var e: Veh = s.vehs[q.tgt]; var hinten := e.to_world(Vector3(0.12, 0, e.hl + 0.75))
		if s.city.clear(hinten, 0.35): _go(b, "raid", hinten, 0.7, ["board", e.id]); return
	if c.carry.is_empty() and s.time < b.freu and b.tgt < 0 and kopf.feinde(c, b, 4.0, 40.0) == 0: _go(b, "freude", b.freup, 1.0); return
	if c.carry.is_empty() and b.tgt < 0 and _suche(c, b, v): return
	if c.carry.is_empty() and b.tgt >= 0 and not (s.chrs[b.tgt].pos.distance_to(c.pos) > 26 and dead_mates(t).size()): b.mode = "fight"; return
	if not c.carry.is_empty():
		if c.carry.k == "corpse": s.act(c, "revive"); return
		b.carryt += 0.42
		if b.carryt > 25.0:   # Einladen klappt nicht: liegen lassen und den Haufen vergessen
			b.carryt = 0.0; s.drop_held(c)
			for g in s.ground: if g.pos.distance_to(c.pos) < 14: b.skip[g.id] = s.time + 120
			return
		if v and v.pos.distance_to(c.pos) < 90 and (v.tubs.size() < v.cap() or (v.sig == "" and c.carry.a == D.FAMS[t])): _go(b, "ride", _side(v, c.pos), 1.0, ["loadtub"])
		else: s.drop_held(c)
		return
	b.carryt = 0.0
	for m in dead_mates(t):
		if m.held_by >= 0 and s.chrs[m.held_by].team != t: b.tgt = m.held_by; b.mode = "fight"; return
		if (m.pos.distance_to(c.pos) < 130 or v == null or v.dead) and _safe_revive(t, m, c) and not _claimed(t, m.id, c):
			if m.peer != 0: kopf.say(c, "Ich hol dich hoch!", 12.0)
			_go(b, "revive", m.pos if m.in_veh < 0 else _side(s.vehs[m.in_veh], c.pos), 1.5, ["revive", m.id]); return
	for g in s.ground:
		if g.pos.y > 0.9: continue   # liegt auf einem Container, da kommt kein Bot hin
		if g.pos.distance_to(c.pos) < 13 and b.skip.get(g.id, 0.0) < s.time and s.can_take(c, g) and not g.k.begins_with("part:") and (not D.WEAPONS.has(g.k) or c.weapon == "pistol") and (g.k != "ammo" or c.weapon != "pistol") and (g.k != "bomb" or c.bombs < 2) and not (g.k.begins_with("tub:") and (v == null or v.tubs.size() >= v.cap() or v.pos.distance_to(g.pos) > 60)): _go(b, "take", g.pos, 1.0, ["take", g.id]); return
	if v == null or v.dead:
		var best: Veh = null; var bd := 1e9
		for o in s.vehs:
			if o.kind == "truck" and not o.dead and o.team < 0 and o.pos.distance_to(c.pos) < bd: bd = o.pos.distance_to(c.pos); best = o
		if best: _go(b, "ride", _side(best, c.pos), 1.1, ["enter", best.id]); return
		# Kein freier Wagen mehr in der Stadt: einem Gegner seinen abnehmen, statt herumzustehen
		for o in s.vehs:
			if o.kind == "truck" and not o.dead and o.team >= 0 and o.team != t and o.pos.distance_to(c.pos) < bd: bd = o.pos.distance_to(c.pos); best = o
		if best:
			var hi := best.to_world(Vector3(0.12, 0, best.hl + 0.75))
			if best.seats[0] >= 0 and s.city.clear(hi, 0.35): _go(b, "raid", hi, 0.7, ["board", best.id])
			else: _go(b, "raid", _side(best, c.pos, -1.4), 1.1, ["steal" if best.seats[0] < 0 else "kick", best.id])
		else: b.goal = Vector3.INF; b.a = null
		return
	var hs := humans(t).filter(func(h): return h.alive)
	# Schmerzmittel abgeben, wenn der Mensch angeschlagen ist und selbst keine hat
	for h in hs:
		if h.hp > 45 or h.veh >= 0 or h.inside() or h.items.has("pills") or not c.items.has("pills") or c.hp < 60 or h.pos.distance_to(c.pos) > 26 or s.time < b.skip.get("gabe", 0.0): continue
		_go(b, "gabe", h.pos, 2.0)
		if c.pos.distance_to(h.pos) < 3.0:
			b.skip["gabe"] = s.time + 30.0; c.yaw = D.yaw_of(h.pos - c.pos); c.held = "pills"; s.drop_held(c); c.held = ""; kopf.say(c, "Hier, Schmerzmittel!", 4.0); var gid: int = s.ground[-1].id
			for m in s.chrs: if m.team == t and m.peer == 0 and m.bot: m.bot.skip[gid] = s.time + 40.0
		return
	if hs.size() and q.order == "follow" and hs[0].veh < 0: _go(b, "follow", hs[0].pos + D.right(hs[0].yaw) * (2.5 if c.slot % 2 else -2.5), 3.0); return
	if q.goal == "hunt" and s.vehs[q.tgt].pos.distance_to(c.pos) < 32 and not s.vehs[q.tgt].dead and s.vehs[q.tgt].speed() < 5 and s.vehs[q.tgt].team != t and s.vehs[q.tgt].team >= 0:
		var e: Veh = s.vehs[q.tgt]; var hinten := e.to_world(Vector3(0.12, 0, e.hl + 0.75))
		if s.city.clear(hinten, 0.35) and c.slot != 0: _go(b, "raid", hinten, 0.7, ["board", e.id])
		else: _go(b, "raid", _side(e, c.pos, -1.4), 1.1, ["steal" if e.seats[0] < 0 and _want_truck(t) else "kick", e.id])
		return
	if q.goal == "holen" and s.time < q.until and s.city.lager[t].pos.distance_to(c.pos) < 40:
		var L: Dictionary = s.lager[t]; var P: Dictionary = s.city.lager[t]; var need: bool = L.tubs.size() and v.tubs.size() < v.cap()
		if not L.open and need: _go(b, "lager", P.door, 0.8, ["gate", t]); return
		if L.open and need: _go(b, "lager", P.fridge, 1.4, ["fetch", t]); return
		if L.open and il < 0 and not s.chrs.any(func(m): return m.team == t and m.alive and s.city.in_lager(m.pos) == t): _go(b, "lager", P.door, 0.8, ["gate", t]); return
		if il == t: _go(b, "lager", P.door + D.fwd(P.yaw) * 2.0, 1.0); return
	if q.goal == "gold" and s.time < q.until and s.vehs[q.tgt].team < 0 and s.vehs[q.tgt].pos.distance_to(c.pos) < 40: _go(b, "ride", _side(s.vehs[q.tgt], c.pos), 1.1, ["enter", q.tgt]); return
	if q.goal == "kuehl" and s.time < q.until:
		var k := _kuehl()
		if k and k.pos.distance_to(c.pos) < 50: b.tv = k.id; _go(b, "kuehl", k.pos + (c.pos - k.pos).normalized().rotated(Vector3.UP, 0.5 if c.slot % 2 else -0.5) * 11.0, 2.0); return
	if q.goal == "heist" and s.time < q.until and s.city.lager[q.tgt].pos.distance_to(c.pos) < 40:
		var L: Dictionary = s.lager[q.tgt]; var P: Dictionary = s.city.lager[q.tgt]
		if L.open and L.taken < 2 and L.tubs.size() and s.time - L.since < 20: _go(b, "heist", P.fridge, 1.4, ["raid", q.tgt]); return
		if not L.open and s.time > L.rest and L.trap <= 0: _go(b, "heist", P.door, 0.8, ["break", q.tgt]); return
	if s.duel and q.goal in ["jagd", "hunt"] and c.hp > 30 and q.pos.distance_to(c.pos) < 45: _go(b, "jagd", q.pos, 3.0, null); return
	if _job(c, b, v, q, hs): return
	if v.speed() < 4 or v.pos.distance_to(c.pos) > 20: _go(b, "ride", _side(v, c.pos), 1.1, ["enter", v.id])
# Steigt ein Mitfahrer aus? Niemand soll am Fenster oder auf dem Dach stehen bleiben, wenn es draußen etwas zu tun gibt
func _get_out(c: Chr, b: B, v: Veh, q: T) -> bool:
	if s.time < b.skip.get("raus", 0.0) or v.speed() > 0.8 or q.goal == "flee": return false
	if s.duel and q.goal in ["jagd", "hunt"] and v.pos.distance_to(q.pos) < 30 and (c.seat == 1 or not s.gunner(c)): b.skip["raus"] = s.time + 8.0; return true
	var t := c.team; var selling: bool = not v.sell.is_empty() and v.sell.left > 0; var gun := s.gunner(c); var foe := b.tgt >= 0 or b.tv >= 0
	if selling:
		if c.seat == 2:
			if gun and (foe or s.time - v.hurt < 8): b.jobt = s.time + 9.0; return false   # Kanone wird gebraucht
			if gun and s.time < b.jobt: return false
			b.skip["raus"] = s.time + 20.0; return true
		if c.seat == 1:   # Verkäufer greift nur zur Waffe, wenn einer direkt vor dem Wagen steht und sonst keiner hilft
			if b.tgt >= 0 and c.hp > 45 and s.chrs[b.tgt].veh < 0 and s.chrs[b.tgt].pos.distance_to(v.pos) < 13 and not s.chrs.any(func(m): return m.team == t and m != c and m.alive and (m.veh < 0 or m.seat == 2) and m.pos.distance_to(v.pos) < 25): b.skip["raus"] = s.time + 15.0; return true
			return false
		# Fahrer: nur für etwas Lohnendes, sonst bleibt er als Fluchtfahrer sitzen
		if not foe and v.sell.left > 1 and v.seats[1] >= 0 and s.alive_n(t) > 1 and (_loot_near(v.pos, 34, b) >= 0 or _dealer_near(c, v.pos) >= 0): b.skip["raus"] = s.time + 25.0; return true
		return false
	# Mensch ist zu Fuß unterwegs: mitkommen
	if c.seat > 0 and q.order != "go":
		for h in humans(t): if h.alive and h.veh < 0 and h.roof != v.id and h.pos.distance_to(v.pos) < 110 and h.pos.distance_to(v.pos) > 5: b.skip["raus"] = s.time + 4.0; return true
	return false
func _dealer_near(c: Chr, p: Vector3) -> int:
	if c.weapon != "pistol" or s.money[c.team] < 190: return -1
	for i in s.city.shops.size():
		if s.city.shops[i].kind == "dealer" and s.city.shops[i].pos.distance_to(p) < 48 and s.dealer[i].any(func(k): return D.WEAPONS.has(k) and s.money[c.team] >= s.cost(c.team, i, k)): return i
	return -1
# Zu Fuß neben dem stehenden Wagen: überfallen, einkaufen, looten, Wache laufen. Gibt true zurück, solange es etwas zu tun gibt
func _job(c: Chr, b: B, v: Veh, q: T, hs: Array) -> bool:
	var t := c.team; var walk: Chr = null
	for h in hs: if h.veh < 0 and h.roof != v.id and q.order != "go" and h.pos.distance_to(c.pos) < 120: walk = h; break
	var selling: bool = not v.sell.is_empty() and v.sell.left > 0
	if not selling and walk == null: b.job = ""; return false
	if selling and v.seats[1] < 0 and not s.chrs.any(func(m): return m.team == t and m != c and m.alive and (m.inside() and m.roof == v.id or m.peer == 0 and m.bot and m.bot.job == "fenster")):
		b.job = "fenster"; _go(b, "ride", _side(v, c.pos), 1.1, ["enter", v.id]); return true
	if q.goal == "flee": return false
	var mid: Vector3 = walk.pos if walk else v.pos
	# Kanone besetzen, sobald es knallt
	if b.tv >= 0 and v.count("cannon") and v.seats[2] < 0 and v.pos.distance_to(c.pos) < 14: b.job = "ride"; _go(b, "ride", _side(v, c.pos), 1.1, ["enter", v.id]); return true
	if s.time > b.jobt or b.job == "" or b.job == "fenster": _new_job(c, b, v, mid, walk != null)
	match b.job:
		"raid":
			var e: Veh = s.vehs[b.ja]
			if e.dead or e.team < 0 or e.team == t or e.speed() > 4 or c.hp < 40 or e.pos.distance_to(mid) > 75: b.job = ""; b.jobt = 0; return true
			var hinten := e.to_world(Vector3(0.12, 0, e.hl + 0.75))
			if s.city.clear(hinten, 0.35): _go(b, "raid", hinten, 0.7, ["board", e.id])
			else: _go(b, "raid", _side(e, c.pos, -1.4), 1.1, ["kick", e.id])
			b.jobt = maxf(b.jobt, s.time + 1.0)
		"loot":
			if s.loot[b.ja] == "" or b.skip.get(b.ja, 0.0) > s.time: b.job = ""; b.jobt = 0; return true
			_go(b, "loot", s.city.loot[b.ja].pos, 1.6, ["loot", b.ja])
		"kauf":
			var p: Vector3 = s.city.shops[b.ja].pos; _go(b, "kauf", p, 2.6, null)
			if c.pos.distance_to(p) < 3.2:
				for k in s.dealer[b.ja]: if D.WEAPONS.has(k) and c.weapon == "pistol" and s.money[t] >= s.cost(t, b.ja, k): s.buy(c, b.ja, k)
				if c.weapon != "pistol" and s.money[t] > 160 and s.dealer[b.ja].has("bomb") and c.bombs < 2: s.buy(c, b.ja, "bomb")
				b.job = ""; b.jobt = 0
		"mit":
			# Begleiter: schräg hinter dem Menschen, jeder auf seiner Seite
			var p: Vector3 = mid + D.right(walk.yaw if walk else 0.0) * (2.8 if c.slot % 2 else -2.8) - D.fwd(walk.yaw if walk else 0.0) * 1.6
			if not s.city.clear(p, 0.4): p = mid
			_go(b, "follow", p, 2.2, null)
		_:
			_go(b, "wache", b.jp, 1.2, null)
	return true
func _new_job(c: Chr, b: B, v: Veh, mid: Vector3, walk: bool) -> void:
	var t := c.team; var far := 40.0 if not walk else 22.0
	# Steht ein fremder Wagen in der Nähe, holen sich die Bots dessen Eis
	if s.time > maxf(D.SAFE, Kopf.fam(t).ruhe) and c.hp > 60 and s.time > b.skip.get("ueberfall", 0.0):
		for e in s.vehs:
			if e.kind != "truck" or e.dead or e.team < 0 or e.team == t or e.team >= D.N or e.speed() > 1.0 or e.pos.distance_to(mid) > 65 or (e.sig == "" and e.tubs.is_empty()): continue
			b.job = "raid"; b.ja = e.id; b.jobt = s.time + 22.0; b.skip["ueberfall"] = s.time + 40.0; return
	var i := _dealer_near(c, mid)
	if i >= 0: b.job = "kauf"; b.ja = i; b.jobt = s.time + 20.0; return
	i = _loot_near(mid, far, b)
	if i >= 0 and not s.chrs.any(func(m): return m != c and m.team == t and m.bot and m.peer == 0 and m.bot.job == "loot" and m.bot.ja == i): b.job = "loot"; b.ja = i; b.jobt = s.time + 18.0; return
	if walk: b.job = "mit"; b.jobt = s.time + 3.0; return
	# Wache: von Ecke zu Ecke um den Wagen, mit Blick nach außen
	b.job = "wache"; b.jobt = s.time + s.rng.randf_range(4.0, 7.5); var a0 := atan2(c.pos.z - mid.z, c.pos.x - mid.x)
	for k in 10:
		var a := a0 + s.rng.randf_range(0.7, 2.0) * (1.0 if c.slot % 2 else -1.0); var p := mid + Vector3(cos(a), 0, sin(a)) * s.rng.randf_range(6.0, 12.0)
		if s.city.clear(p, 0.6) and s.city.sees(p + Vector3(0, 1.5, 0), mid + Vector3(0, 3.2, 0)): b.jp = p; return
	b.jp = _side(v, c.pos)
func _raid_ok(t: int, q: T) -> bool:
	if q.goal != "hunt" or q.tgt < 0: return false
	var e: Veh = s.vehs[q.tgt]; return not e.dead and e.team >= 0 and e.team != t and e.speed() < 4 and s.time > D.SAFE and (e.sig != "" or e.tubs.size() > 0 or e.seats[0] >= 0)
# Einen ganzen Wagen klauen Bots nur, wenn der eigene weg ist oder leer herumsteht
func _want_truck(t: int) -> bool:
	var o := s.truck_of(t); return o == null or (o.seats.all(func(x): return x < 0) and humans(t).is_empty())
func _intruder(v: Veh) -> bool:
	for e in s.chrs: if e.alive and e.team != v.team and e.inside() and e.roof == v.id: return true
	return false
# Hinten im Eiswagen: im eigenen einen Platz suchen, im fremden plündern
func _decide_in(c: Chr, b: B, v: Veh, q: T) -> void:
	if b.tgt >= 0 and s.chrs[b.tgt].alive and s.box_of(s.chrs[b.tgt]) == v.id and c.carry.is_empty(): b.mode = "fight"; return
	b.mode = "ride"; b.goal = Vector3.INF; var foe: bool = v.team >= 0 and v.team != c.team
	if foe:
		if not c.carry.is_empty(): s.act(c, "exit"); return
		if v.sig != "" and s.rng.randf() < 0.7: s.act(c, "robsig", v.id)
		elif v.seats[0] < 0 and _want_truck(c.team): s.act(c, "steal", v.id)
		elif v.seats[0] >= 0 and s.rng.randf() < 0.6: s.act(c, "kick", v.id)
		elif v.tubs.size(): s.act(c, "robtub", v.id)
		else: s.act(c, "exit")
		return
	if v.team != c.team: s.act(c, "exit"); return
	if not c.carry.is_empty():
		if c.carry.k == "tub" and (v.tubs.size() < v.cap() or (v.sig == "" and c.carry.a == D.FAMS[c.team])): s.act(c, "loadtub", v.id)
		else: s.drop_held(c)
		return
	for id in v.corpses: if s.chrs[id].team == c.team and not _claimed(c.team, id, c):
		s.act(c, "revive", id)
		if c.act.is_empty(): b.mode = "inwalk"; b.jp = s.chrs[id].pos   # im Gang erst hingehen
		return
	var i := v.free_seat()
	if not v.sell.is_empty() and v.sell.left > 0: i = 1 if v.seats[1] < 0 else 2 if v.seats[2] < 0 and v.count("cannon") else i
	if i >= 0: s.take_seat(c, v, i)
func _safe_revive(t: int, m: Chr, c: Chr) -> bool:
	# Umkämpfte Leichen erst nach einer Weile riskieren, sonst warten beide Seiten ewig
	return _danger(t, m.pos, 30) <= s.alive_n(t) or fmod(s.time + c.team * 17, 60.0) > 38.0
func _claimed(t: int, id: int, me: Chr) -> bool:
	for c in s.chrs:
		if c.team == t and c != me and c.alive and c.peer == 0 and c.bot and c.veh < 0 and c.bot.mode == "revive" and c.bot.a and c.bot.a[1] == id: return true
		if c.team == t and c != me and c.act.get("k") == "revive" and c.act.a == id: return true
	return false
func _loot_near(p: Vector3, r: float, b: B) -> int:
	var best := -1; var bd := r
	for i in s.loot.size():
		if s.loot[i] != "" and b.skip.get(i, 0.0) < s.time and s.city.loot[i].pos.distance_to(p) < bd: bd = s.city.loot[i].pos.distance_to(p); best = i
	return best
func _police_bot(c: Chr, b: B) -> void:
	if c.veh >= 0:
		if not cars.has(c.veh): cars[c.veh] = T.new()
		return
	if b.tgt >= 0: b.mode = "fight"; return
	var best: Chr = null; var bd := 1e9
	for e in s.chrs: if e.alive and e.team < D.N and e.pos.distance_to(c.pos) < bd: bd = e.pos.distance_to(c.pos); best = e
	if best: _go(b, "hunt", best.pos, 8.0)
# Um stehende Fahrzeuge herumgehen: Das Wegenetz kennt nur Häuser
func around(p: Vector3, q: Vector3) -> Vector3:
	var way := q; var near := 1e9
	for v in s.vehs:
		var vd: float = v.pos.distance_squared_to(p)
		if vd > 100 or vd > near or not v.solid() or v.speed() > 3: continue
		var a: Vector3 = v.to_local(p); var g: Vector3 = v.to_local(q); a.y = 0; g.y = 0; var hx: float = v.hw + 0.35; var hz: float = v.hl + maxf(v.nose, v.tail) + 0.35
		if not _cuts(a, g, hx, hz): continue
		var best := q; var bd := 1e9
		for sx: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				var k := Vector3(sx * (v.hw + 0.8), 0, sz * (hz + 0.45)); var w: Vector3 = v.to_world(k); w.y = 0
				if a.distance_to(k) < 0.5 or _cuts(a, k, hx, hz) or not s.is_free(w, 0.35): continue
				var l: float = a.distance_to(k) + k.distance_to(g) + (6.0 if _cuts(k, g, hx, hz) else 0.0)
				if l < bd: bd = l; best = w
		way = best; near = vd
	return way
func _cuts(a: Vector3, b: Vector3, hx: float, hz: float) -> bool:
	# Schneidet die Strecke das Rechteck? Punkte im Rand werden herausgeschoben
	for i in 2:
		var p := a if i == 0 else b
		if absf(p.x) < hx and absf(p.z) < hz:
			if hx - absf(p.x) < hz - absf(p.z): p.x = signf(p.x) * (hx + 0.01)
			else: p.z = signf(p.z) * (hz + 0.01)
			if i == 0: a = p
			else: b = p
	var d := b - a; var n := 0.0; var f := 1.0
	for z in [[a.x, d.x, hx], [a.z, d.z, hz]]:
		if absf(z[1]) < 1e-5:
			if absf(z[0]) > z[2]: return false
			continue
		var t1: float = (-z[2] - z[0]) / z[1]; var t2: float = (z[2] - z[0]) / z[1]; n = maxf(n, minf(t1, t2)); f = minf(f, maxf(t1, t2))
	return n < f
func _walk(c: Chr, b: B, p: Vector3, dt: float) -> void:
	if c.inside(): return
	if c.roof >= 0: c.mv = D.right(s.vehs[c.roof].yaw) * (-1.0 if s.city.clear(s.vehs[c.roof].to_world(Vector3(-2.2, 0, 0)), 0.3) else 1.0); return
	if b.path.is_empty() or b.repath <= 0: b.path = s.tidy(s.city.walk_path(c.pos, p)); b.pi = 0; b.repath = 2.5; b.fine = false
	while b.pi < b.path.size() - 1 and Vector2(b.path[b.pi].x - c.pos.x, b.path[b.pi].z - c.pos.z).length() < (0.4 if b.fine else 1.0): b.pi += 1
	var q := p if b.path.is_empty() or (b.pi >= b.path.size() - 1 and not b.fine) else b.path[b.pi]
	if b.fine and b.pi >= b.path.size() - 1 and c.pos.distance_to(q) < 0.5: b.repath = 0.0
	if not b.fine: q = around(c.pos, q)
	var d := q - c.pos; d.y = 0
	if d.length() < 0.15: return
	c.mv = d.normalized(); c.sprint = b.mode not in ["such", "wache"] or c.pos.distance_to(p) > 12.0 or c.hit_t < 3.0
	if c.guest != "" and (b.tgt < 0 or b.seen < 0.4): c.yaw = lerp_angle(c.yaw, D.yaw_of(d), 1 - exp(-10 * dt)); c.pitch = 0
	elif c.guest == "" and (b.mode != "fight" or c.sprint and not b.sicht):
		# Beim Laufen sieht man sich um, und wo es knallt, schaut man hin
		if s.time > b.glt: b.glz = s.time + 0.45 + s.rng.randf() * 0.4; b.glt = b.glz + s.rng.randf_range(1.5, 6.0); b.gl = s.rng.randf_range(0.6, 1.6) * (1.0 if s.rng.randf() < 0.5 else -1.0)
		if b.mode == "such" and b.blickb > 0 and c.pos.distance_to(b.goal) < 16: _dreh(c, b, b.goal, dt); c.aim = c.pos.distance_to(b.goal) < 9
		elif s.time > b.blicka and s.time < b.blickb: _dreh(c, b, b.blick, dt)
		else: _dreh(c, b, c.pos + D.fwd(D.yaw_of(d) + (b.gl if s.time < b.glz else 0.0)) * 9.0, dt)
		if c.sprint and s.rng.randf() < 0.14 * b.hopp * dt and _platz(c, d.normalized()): c.jump = true   # aus Spaß
	if c.pos.distance_to(b.last) < 0.8 * dt: b.stuck += dt
	else: b.stuck = 0
	b.last = c.pos; b.homet += dt
	# Kommt jemand nicht vom Fleck, sucht er sich auf feinem Raster einen Weg zwischen Wagen und Wand hindurch
	if c.pos.distance_to(b.home) > 1.2 or b.homet > 12: b.home = c.pos; b.homet = 0.0
	elif b.homet > 1.5:
		if not b.fine:
			# Ziel ist die weiteste Stelle des normalen Wegs im Umkreis, nicht die Luftlinie, die endet in Sackgassen
			var g := p
			for i in range(b.path.size() - 1, b.pi - 1, -1):
				if maxf(absf(b.path[i].x - c.pos.x), absf(b.path[i].z - c.pos.z)) < 7.0: g = b.path[i]; break
			if c.pos.distance_to(p) < 7.0: g = p
			b.path = s.detour(c.pos, g); b.pi = 0; b.repath = 4.0; b.fine = b.path.size() > 1
		if b.homet > 9.0: s.notfall += 1; c.pos = s.free_spot(c.pos.move_toward(q, 2.5), 0.4, c, c.pos); b.homet = 0.0; b.fine = false; b.path = PackedVector3Array(); s.ev(["pos", c.id, c.pos, -1, c.lp, c.vel])
		return
	if b.stuck > 0.5: c.mv = c.mv.rotated(Vector3.UP, 1.3 * b.strafe); if b.stuck > 1.0: b.stuck = 0; b.strafe *= -1; b.path = PackedVector3Array()
func _fight(c: Chr, b: B, dt: float) -> void:
	var e: Chr = s.chrs[b.tgt]
	if c.inside():
		# Nahkampf im engen Gang
		var di := e.pos - c.pos; di.y = 0; var li := di.length(); var ni := di / maxf(li, 0.01)
		if s.box_of(e) != c.roof: b.mode = "ride"; b.think = 0; return
		c.mv = ni if li > 1.5 else Vector3.ZERO; if li < 2.0 and c.melee_t <= 0 and s.rng.randf() < 2.2 * dt * (s.skill + 1): c.yaw = D.yaw_of(ni); s.melee(c)
		_shoot(c, b, dt); return
	# Wo ist er? Ohne Sicht nur der letzte bekannte Ort
	var m: Dictionary = b.mem.get(e.id, {}); var w: Vector3 = e.pos if b.sicht or m.is_empty() else m.p + m.v * minf(s.time - m.t, 0.5)
	var d := w - c.pos; d.y = 0; var l := d.length(); var n := d / maxf(l, 0.01)
	if c.guest != "": b.plan = "duell"
	elif b.plan == "" or s.time > b.plant: _plan_fight(c, b, e, l)
	# Getroffen werden: wegrollen, aber nicht jedes Mal
	if c.hit_t < 0.25 and s.time > b.rollt:
		b.rollt = s.time + s.rng.randf_range(1.8, 4.5)
		if s.rng.randf() < 0.22 + 0.12 * s.skill and c.grounded: c.mv = D.right(D.yaw_of(n)) * b.strafe; c.dodge()
	if c.bombs > 0 and s.time > D.SAFE and l > 7 and l < 17 and b.st <= 0 and s.rng.randf() < (0.22 if not b.sicht else 0.07) * (1.6 if c.team == 3 else 1.0): s.bomb(c, (n + Vector3(0, 0.15 + l * 0.012, 0)).normalized())
	c.duck = s.time < b.dk
	match b.plan:
		"weg":
			# Rücken zudrehen und rennen, Haken schlagen
			if b.cover != Vector3.INF and c.pos.distance_to(b.cover) > 1.2: _walk(c, b, b.cover, dt); c.duck = false; if b.sicht: c.mv = c.mv.rotated(Vector3.UP, sin(s.time * 3.1 + c.id) * 0.4)
			else: b.plant = 0.0; c.duck = true
			return
		"deckung":
			if b.cover != Vector3.INF:
				if s.time > b.raust:
					b.raus = not b.raus and c.reload_t <= 0 and c.hp > 20
					b.raust = s.time + (s.rng.randf_range(0.9, 2.1) if b.raus else s.rng.randf_range(0.6, 1.7) * (1.0 if c.hp > 40 else 1.6))
				if not b.raus:
					if c.pos.distance_to(b.cover) > 0.7: _walk(c, b, b.cover, dt); if b.sicht: _shoot(c, b, dt)
					else:
						c.duck = b.hopp < 0.75; _dreh(c, b, w + Vector3(0, 1.1, 0), dt); if c.mag < D.WEAPONS[c.weapon].mag * 0.7: s.reload(c)
					return
				# herauslehnen: quer zur Linie, bis man ihn sieht
				c.duck = false
				if not b.sicht: var q := c.pos + (D.right(D.yaw_of(n)) * b.strafe + n * 0.35) * 1.6; if s.city.clear(q, 0.4): c.mv = (q - c.pos).normalized()
				else: b.strafe = -b.strafe
				_shoot(c, b, dt); return
		"flanke":
			if b.cover != Vector3.INF and c.pos.distance_to(b.cover) > 2.0 and not (b.sicht and l < 9): _walk(c, b, b.cover, dt); if b.sicht and l < 18: _shoot(c, b, dt)
			else: b.plant = 0.0
			return
	if not b.sicht:
		# nachrücken, Waffe schon im Anschlag. Ist er dort nicht, schaut man sich um
		if l > 1.5: _walk(c, b, w, dt); _dreh(c, b, w + Vector3(0, 1.1, 0), dt); c.aim = l < 10; c.sprint = l > 14 or b.plan == "druck"
		if l < 2.5: b.mem.erase(e.id); b.tgt = -1; b.glt = 0.0; b.ruht = s.time + s.rng.randf_range(0.8, 1.8)
		else: _shoot(c, b, dt)
		return
	if b.st <= 0:
		b.st = s.rng.randf_range(0.35, 1.5); b.strafe = -b.strafe if s.rng.randf() < 0.55 else b.strafe; var r := s.rng.randf()
		if c.guest != "": pass
		elif r < 0.14 * b.hopp + 0.03 and l < 20 and _platz(c, D.right(D.yaw_of(n)) * b.strafe): c.jump = true
		elif r < 0.30 and l > 12: b.dk = s.time + s.rng.randf_range(0.5, 1.6)
	var want: float = {"shotgun": 5.0, "rifle": 28.0, "smg": 12.0, "launcher": 16.0}.get(c.weapon, 13.0) * (1.15 - 0.3 * b.mut)
	if b.plan == "druck": want = minf(want, 6.0)
	if c.hp < 30: want += 12
	var mv := D.right(D.yaw_of(n)) * b.strafe * (0.9 if b.plan != "druck" else 0.45)
	if l > want + 3: mv += n
	elif l < want - 3: mv -= n
	c.mv = mv.limit_length(1); var ahead := c.pos + c.mv * 1.2
	if c.gk == "killer" and s.box_of(e) >= 0: c.mv = n if l > 4.0 else Vector3.ZERO   # bleibt vor dem Fenster stehen
	if not s.city.clear(ahead, 0.4): b.strafe *= -1; c.mv = n * 0.5
	if l < 2.1 and c.melee_t <= 0 and c.gk != "killer": c.yaw = D.yaw_of(n); s.melee(c)
	_shoot(c, b, dt)
# Platz für einen Sprung? An Wagen und Mauern würde man sich sonst hochziehen
func _platz(c: Chr, d: Vector3) -> bool:
	return c.grounded and s.city.clear(c.pos + d * 1.6, 0.5) and s.city.clear(c.pos + d * 3.2, 0.5) and not s.vehs.any(func(v): return v.pos.distance_squared_to(c.pos) < 42.0)
# Alle paar Sekunden neu entscheiden: draufgehen, umgehen, Deckung oder abhauen
func _plan_fight(c: Chr, b: B, e: Chr, l: float) -> void:
	var odds := kopf.kraft(c.team, c.pos, 30.0); var r := s.rng.randf(); b.cover = Vector3.INF; b.raus = false; b.raust = 0.0; b.plan = "duell"; b.plant = s.time + s.rng.randf_range(1.6, 3.6); b.path = PackedVector3Array()
	var v := s.truck_of(c.team) if c.team < D.N else null
	if s.time > b.ruht + 6.0 and l > 6 and (c.hp < 22 + 18 * (1.0 - b.mut) or (odds < 0.55 and r > b.mut)):
		# verliert: weg hier, am liebsten hinter den eigenen Wagen
		var p := _cover(c, e); if v and not v.dead and v.pos.distance_to(c.pos) < 45 and v.pos.distance_to(e.pos) > l: p = _side(v, c.pos, 0.5)
		if p != Vector3.INF: b.plan = "weg"; b.cover = p; b.plant = s.time + 5.0; b.ruht = s.time; if r < 0.5: kopf.say(c, "Ich muss weg!")
		return
	if e.hp < 40 and l < 22 or (e.reload_t > 0.4 and l < 16 and r < 0.3 + b.mut) or (c.weapon == "shotgun" and l < 20 and c.hp > 45) or (odds > 1.8 and r < b.mut): b.plan = "druck"; return
	# Ein Mitspieler hält ihn schon beschäftigt: außen herum
	if l > 9 and l < 34 and r < 0.55 and s.chrs.any(func(m): return m.team == c.team and m != c and m.alive and m.pos.distance_to(e.pos) < 34 and (m.peer != 0 or (m.bot and m.bot.tgt == e.id and m.bot.plan != "flanke"))):
		b.flank = 1.0 if c.slot % 2 else -1.0; var a := c.pos - e.pos; a.y = 0
		for k: float in [b.flank, -b.flank]:
			var p := e.pos + a.normalized().rotated(Vector3.UP, k * s.rng.randf_range(1.0, 1.6)) * clampf(l * 0.7, 7.0, 15.0)
			if s.city.clear(p, 0.5): b.plan = "flanke"; b.cover = p; b.plant = s.time + 6.0; if r < 0.15: kopf.say(c, "Ich geh außen rum"); return
	if l > 8 and (c.reload_t > 0.4 or c.hp < 60 or r > 0.35 + 0.5 * b.mut):
		b.cover = _cover(c, e)
		if b.cover != Vector3.INF and b.cover.distance_to(c.pos) < 14: b.plan = "deckung"; b.plant = s.time + s.rng.randf_range(4.0, 8.0)
# Spur aufnehmen: nachsehen oder die Ecke im Blick behalten. Gibt true zurück, solange das wichtiger ist als die Arbeit
func _suche(c: Chr, b: B, v: Veh) -> bool:
	var i := kopf.spur(c, b)
	if i < 0: return false
	var m: Dictionary = b.mem[i]; var d: float = m.p.distance_to(c.pos)
	if v and not v.dead and (m.p.distance_to(v.pos) > 48 and not s.duel or v.seats[0] >= 0 and v.speed() > 3): return false
	if c.hp < 50 or kopf.feinde(c, b, 8.0, 45.0) > s.alive_n(c.team) or (m.ohr and b.mut < 0.45):
		if m.ohr and d > 22: return false
		b.mode = "lauer"; b.goal = c.pos; b.until = 99.0; b.a = null; b.blick = m.p + Vector3(0, 1.1, 0); return true
	if d < 2.5: b.mem.erase(i); b.ruht = s.time + 1.2; b.glt = 0.0; return false
	b.blickb = maxf(b.blickb, 0.1); _go(b, "such", m.p, 1.6); return true
# Kurze Augenblicke ohne Aufgabe. Gibt true zurück, wenn die Figur damit beschäftigt ist
func _leerlauf(c: Chr, b: B, dt: float) -> bool:
	if b.tgt < 0 and c.reload_t <= 0 and c.hit_t > 2.0 and c.mag < D.WEAPONS[c.weapon].mag * 0.65: s.reload(c)
	if b.mode == "lauer": _dreh(c, b, b.blick, dt); c.aim = true; c.duck = b.hopp < 0.6; return true
	if b.mode == "freude" and c.pos.distance_to(b.freup) < 1.2:
		# Siegestänzchen über dem Gegner
		if b.freu > s.time + 2.0: b.freu = s.time + s.rng.randf_range(1.0, 1.9)
		c.duck = fmod(s.time * 3.4, 1.0) < 0.5; c.yaw += 2.5 * dt * b.strafe; return s.time < b.freu
	if s.time < b.ruht and b.mode in ["such", "fight"]:
		# hier war er doch eben noch
		if s.time > b.glt: b.glt = s.time + s.rng.randf_range(0.35, 0.8); b.gl = c.yaw + s.rng.randf_range(0.8, 2.2) * (1.0 if s.rng.randf() < 0.5 else -1.0)
		_dreh(c, b, c.pos + D.fwd(b.gl) * 9.0, dt); c.aim = true; return true
	return false
# Die Maus bewegen: schnell, aber nicht unendlich schnell
func _dreh(c: Chr, _b: B, p: Vector3, dt: float) -> void:
	var d := p - c.eye(); var ty := D.yaw_of(d); var r: float = DREH[s.skill] * dt; var k := 1.0 - exp(-9.0 * dt)
	c.yaw = wrapf(c.yaw + clampf(angle_difference(c.yaw, ty) * k, -r, r), -PI, PI); c.pitch = lerpf(c.pitch, clampf(atan2(d.y, Vector2(d.x, d.z).length()), -0.5, 0.5), k)
func _cover(c: Chr, e: Chr) -> Vector3:
	var best := Vector3.INF; var bs := 1e9; var eye := e.eye()
	for v in s.vehs:
		if v.speed() > 1 or v.kind == "moped" or v.pos.distance_squared_to(c.pos) > 200: continue
		var n: Vector3 = v.pos - e.pos; n.y = 0; var p: Vector3 = v.pos + n.normalized() * (v.hl + 0.9 if absf(n.normalized().dot(D.fwd(v.yaw))) > 0.7 else v.hw + 0.9); p.y = 0
		var sc := p.distance_to(c.pos) + (3.0 if v.kind != "truck" else 0.0)
		if sc < bs and s.city.clear(p, 0.4): bs = sc; best = p
	for i in 12:
		var a := i * TAU / 12; var p := c.pos + Vector3(cos(a), 0, sin(a)) * (4.0 + (i % 3) * 3.0)
		if p.distance_to(c.pos) < bs and p.distance_to(e.pos) > 5 and s.city.clear(p, 0.45) and not s.city.sees(eye, p + Vector3(0, 1.2, 0)): bs = p.distance_to(c.pos); best = p
	return best
func _shoot(c: Chr, b: B, dt: float) -> void:
	var g := s.gunner(c); var p: Vector3; var vel := Vector3.ZERO; var isv := b.tv >= 0 and (b.tgt < 0 or g or c.weapon == "launcher" or not b.sicht); var gast := c.guest != ""; var blind := false
	if isv: var e: Veh = s.vehs[b.tv]; p = e.pos + Vector3(0, 1.5, 0); vel = e.vel3()
	elif b.tgt >= 0:
		var e: Chr = s.chrs[b.tgt]; p = e.pos + Vector3(0, 0.75 if e.duck else 1.15, 0); vel = e.vel
		if not b.sicht and not gast and s.box_of(e) < 0:
			# noch einen Moment auf die Ecke halten, hinter der er verschwunden ist
			if not b.mem.has(b.tgt): return
			var m: Dictionary = b.mem[b.tgt]; p = m.p + Vector3(0, 1.15, 0); vel = Vector3.ZERO; blind = true
	else: return
	var o := s.muzzle(c); var l := o.distance_to(p); var sp: float = D.CANNON.speed if g else D.WEAPONS[c.weapon].get("speed", 0.0)
	if sp > 0: p += vel * (l / sp) * 0.9; p.y += (2.0 if g else 4.5) * pow(l / sp, 2) * (1.0 if g else 1.0) - (0.0 if g else l * 0.05); if not isv: p.y -= 0.6
	elif not gast: p -= vel * 0.055 * b.reakk * (1.6 - 0.4 * s.skill)   # die Maus hinkt einem Laufenden etwas hinterher
	b.errt -= dt
	if b.errt <= 0:
		b.errt = 0.35 if gast else s.rng.randf_range(0.2, 0.55); var e: float = deg_to_rad(ERR[s.skill]) * (1.6 if vel.length() > 6 else 1.0) * clampf(1.6 - b.seen * 0.25, 0.7, 1.6) * (0.6 if isv else 1.0) * (b.zielk * (1.35 if c.hit_t < 0.6 else 1.0) * (0.75 if c.duck else 1.0) if not gast else 1.0); if c.gk == "killer": e = deg_to_rad(D.KILL.err)
		b.err = Vector2(s.rng.randfn(), s.rng.randfn() * 0.6) * e
	b.maus = b.err if gast else b.maus.lerp(b.err, 1.0 - exp(-7.0 * dt))
	var d := (p - o).normalized(); var ty := D.yaw_of(d) + b.maus.x; var tp := asin(clampf(d.y, -1, 1)) + b.maus.y; var k := 1.0 - exp(-11.0 * dt); var mx: float = (30.0 if gast else DREH[s.skill]) * dt
	# Nah dran schießt man aus der Hüfte und bleibt beweglich
	c.aim = gast or l > 11.0 or c.weapon == "rifle" or c.duck or g; c.yaw = wrapf(c.yaw + clampf(angle_difference(c.yaw, ty) * k, -mx, mx), -PI, PI); c.pitch = lerpf(c.pitch, tp, k)
	if b.react > 0 or absf(angle_difference(c.yaw, ty)) > (0.09 if c.weapon != "rifle" else 0.03): return
	var rng_: float = 55.0 if g else D.WEAPONS[c.weapon].get("range", 40.0) * 0.95
	if l > rng_ or (blind and (s.time - b.mem[b.tgt].t > 0.7 or c.weapon in ["rifle", "shotgun"])): return
	if not gast and not g:
		# Finger am Abzug: Salven statt Takt, dazwischen neu zielen
		if s.time < b.pause or (c.weapon == "shotgun" and l > 15.0): return
		if b.salve <= 0: b.salve = {"pistol": s.rng.randi_range(2, 6), "smg": s.rng.randi_range(5, 15), "shotgun": 2}.get(c.weapon, 1); b.pause = s.time + {"pistol": 0.3, "smg": 0.25, "rifle": 0.35}.get(c.weapon, 0.2) * s.rng.randf_range(0.6, 2.2) * (1.0 if l > 8 else 0.5); return
	elif gast and c.gk != "killer" and c.weapon == "pistol" and fmod(s.time + c.id * 0.37, 1.7) > 1.25 - 0.1 * s.skill: return   # kleine Feuerpausen
	var mg := c.mag; c.fire = true; s.fire(c, c.aimdir())
	if c.mag < mg: b.salve -= 1; if c.weapon == "pistol" and not gast: b.pause = maxf(b.pause, s.time + 0.24 + s.rng.randf() * 0.12)
	if c.gk == "killer" and c.mag < mg: c.cool = maxf(c.cool, D.KILL.rate)
func _serve(c: Chr, b: B, v: Veh, dt: float) -> void:
	c.yaw = lerp_angle(c.yaw, v.yaw - PI / 2, 8 * dt); c.pitch = 0
	var k := s.front_cust(v)
	if k.is_empty(): b.errt = [3.4, 2.4, 1.8][s.skill] * b.reakk + s.rng.randf() * 1.4; return
	b.errt -= dt
	if b.errt > 0: return
	b.errt = 2.0; var f: String = k.want[0]; var have: Array = v.tubs.map(func(x): return x.f)
	if v.sig != "": have.append(v.sig)
	if not have.has(f) or (v.cups if k.want[1] else v.waffles) <= 0: s.send_away(c, k.id); return
	s.serve(c, f, k.want[1], k.want[2])
