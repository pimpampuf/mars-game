class_name Kopf
extends RefCounted
# Was Bots menschlich macht: Charakter, Ohren, Gedächtnis und Groll. Gehört zu bots.gd, läuft nur beim Gastgeber.
# Charakter je Familie. mut: sucht Kämpfe und bleibt drin, gier: klaut und bricht ein, treu: wie lange sie einem etwas nachtragen,
# ruhe: so viele Sekunden fängt sie von sich aus keinen Krieg an
const FAM := [
	{"mut": 0.85, "gier": 0.30, "treu": 0.6, "ruhe": 75.0},    # Die Scharfen: greifen früh und oft an
	{"mut": 0.55, "gier": 0.90, "treu": 0.4, "ruhe": 120.0},   # Tiefsee-Bande: Räuber, klauen Eis und brechen ein
	{"mut": 0.35, "gier": 0.20, "treu": 0.7, "ruhe": 200.0},   # Käsebarone: verkaufen in Ruhe, panzern sich ein
	{"mut": 0.65, "gier": 0.50, "treu": 0.5, "ruhe": 130.0},   # Die Strahlenden: werfen gern Bomben
	{"mut": 0.45, "gier": 0.60, "treu": 0.3, "ruhe": 180.0},   # Die Goldjungs: gehen nur auf Angeschlagene los
	{"mut": 0.75, "gier": 0.45, "treu": 0.4, "ruhe": 100.0},   # Die Einhörner: albern und unberechenbar
	{"mut": 0.30, "gier": 0.55, "treu": 0.5, "ruhe": 190.0},   # Die Heringe: hauen lieber ab
	{"mut": 0.60, "gier": 0.15, "treu": 1.0, "ruhe": 150.0}]   # Die Saubermänner: verzeihen nichts
static func fam(t: int) -> Dictionary: return FAM[t] if t >= 0 and t < D.N else {"mut": 0.9, "gier": 0.0, "treu": 0.0, "ruhe": 0.0}
var s: Sim; var bots: Bots
var groll: Array = range(D.N).map(func(_i): return D.nul())   # groll[wer][auf wen]
var wagen: Array = range(D.N).map(func(_i): return {})        # was ein Team über fremde Wagen weiß: [wer] -> {Wagen: [Ort, Zeit]}
var krach := {}            # Wagen -> Zeit, zu der es dort zuletzt geknallt hat
var said: Array = D.nul()
var _wt := 0.0
# ---- Jeder Bot ist ein eigener Mensch
func charakter(c: Chr, b: Bots.B) -> void:
	var r := s.rng; var f := fam(c.team)
	b.zielk = clampf(r.randfn(1.0, 0.22), 0.65, 1.5); b.reakk = clampf(r.randfn(1.0, 0.2), 0.65, 1.5); b.mut = clampf(f.mut + r.randfn(0.0, 0.15), 0.1, 1.0)
	b.hopp = clampf(r.randf() + (0.35 if c.team == 5 else 0.0), 0.0, 1.0)
func say(c: Chr, txt: String, pause := 9.0) -> void:
	# nur ein Team mit Menschen hört seine Bots, und selten genug, dass es nicht nervt
	if c.team >= D.N or s.time < said[c.team] or not s.chrs.any(func(h): return h.team == c.team and h.peer != 0): return
	said[c.team] = s.time + pause; s.ev(["say", c.id, txt])
func merke(b: Bots.B, e: Chr, p: Vector3, v: Vector3, ohr: bool) -> void:
	var m: Dictionary = b.mem.get(e.id, {})
	if ohr and not m.is_empty() and not m.ohr and s.time - m.t < 2.0: return   # gesehen zählt mehr als gehört
	b.mem[e.id] = {"p": p, "v": v, "t": s.time, "ohr": ohr}
func dazu(t: int, o: int, n: float) -> void:
	if t >= 0 and t < D.N and o >= 0 and o < D.N and t != o: groll[t][o] = minf(8.0, groll[t][o] + n)
# ---- Ohren: Sim.ev reicht alles durch, was passiert
func hear(e: Array) -> void:
	match e[0]:
		"shot": _knall(s.chrs[e[1]], 75.0 if e[2] == "rifle" else 52.0)
		"cannon": _knall(s.chrs[e[1]], 80.0)
		"hit":
			if e[2] < 0: return
			var c: Chr = s.chrs[e[1]]; var by: Chr = s.chrs[e[2]]; dazu(c.team, by.team, e[3] * 0.004)
			if c.peer == 0 and c.bot is Bots.B:
				# man merkt nur ungefähr, woher der Schuss kam
				var d := by.pos.distance_to(c.pos); merke(c.bot, by, by.pos + _ung(d * 0.10), Vector3.ZERO, true); c.bot.boese = by.id; _hin(c, c.bot, by.pos + _ung(d * 0.10), 1.6)
			for m in s.chrs: if m.team == c.team and m != c and m.peer == 0 and m.bot is Bots.B and m.alive and m.pos.distance_to(c.pos) < 30.0 and s.time - m.bot.mem.get(by.id, {"t": -99.0}).t > 1.0: merke(m.bot, by, by.pos + _ung(5.0), Vector3.ZERO, true); _hin(m, m.bot, by.pos, 1.2)
		"vhit": krach[e[1]] = s.time
		"die":
			if e[2] < 0: return
			var c: Chr = s.chrs[e[1]]; var by: Chr = s.chrs[e[2]]; dazu(c.team, by.team, 1.0)
			for m in s.chrs: if m.bot is Bots.B: m.bot.mem.erase(c.id)
			if by.peer == 0 and by.bot is Bots.B and by.team < D.N and c.guest == "" and by.veh < 0 and by.pos.distance_to(c.pos) < 12.0 and s.rng.randf() < by.bot.hopp * 0.45: by.bot.freu = s.time + 7.0; by.bot.freup = c.pos
		"boom": if e[2] >= 0: dazu(s.vehs[e[1]].team, s.chrs[e[2]].team, 2.5)
		"steal": dazu(e[2], e[1], 3.0)
		"attack": dazu(e[1], e[3], 0.5)
		"broken": dazu(e[1], e[2], 1.5)
		"boarded": dazu(s.vehs[e[1]].team, s.chrs[e[2]].team, 1.0)
		"lost": dazu(e[2], e[3], 2.0)
func _ung(r: float) -> Vector3: return Vector3(s.rng.randfn(), 0, s.rng.randfn()) * r
func _knall(by: Chr, r: float) -> void:
	for c in s.chrs:
		if c.peer != 0 or not c.bot is Bots.B or not c.alive or c.guest != "" or D.mates(c.team, by.team): continue
		var d: float = c.pos.distance_to(by.pos)
		if d > r or s.time - c.bot.mem.get(by.id, {"t": -99.0}).t < 0.7: continue
		merke(c.bot, by, by.pos + _ung(d * 0.13), Vector3.ZERO, true)
		if c.bot.tgt < 0 and s.rng.randf() < 0.75: _hin(c, c.bot, by.pos, s.rng.randf_range(0.7, 1.8))
# nach einer kurzen Schrecksekunde dorthin schauen
func _hin(_c: Chr, b: Bots.B, p: Vector3, dur: float) -> void:
	if s.time < b.blickb: return
	b.blick = p; b.blicka = s.time + 0.18 + s.rng.randf() * 0.25 * b.reakk; b.blickb = b.blicka + dur
# ---- Was weiß ein Team über fremde Wagen? Nur was es sieht, was Musik macht oder auf der Karte steht
func tick(dt: float) -> void:
	_wt -= dt
	if _wt > 0: return
	_wt = 0.5
	for t in D.N:
		for o in D.N: groll[t][o] = maxf(0.0, groll[t][o] - 0.5 * (0.022 - 0.016 * FAM[t].treu))
		if s.out[t]: continue
		var v := s.truck_of(t); var W: Dictionary = wagen[t]
		for e in s.vehs:
			if e.kind != "truck" or e.team < 0 or e.team >= D.N or e.team == t: continue
			if e.dead: W.erase(e.id); continue
			if kennt(t, v, e): W[e.id] = [e.pos, s.time]
func kennt(t: int, v: Veh, e: Veh) -> bool:
	if s.duel or e.id == s.gold: return true   # den goldenen Wagen zeigt die Karte allen
	if s.tips.has(t) and s.tips[t].v == e.id: return true
	var r := 65.0 if e.sell.is_empty() else 110.0
	if s.time - krach.get(e.id, -99.0) < 3.0: r = 110.0
	if v and v.pos.distance_squared_to(e.pos) < r * r: return true
	if e.seats.any(func(i): return i >= 0 and s.spotted.get(i, 0.0) > s.time) and s.owner[City.dist_at(e.pos)] == t: return true
	return s.chrs.any(func(c): return c.team == t and c.alive and c.pos.distance_to(e.pos) < 50.0)
func wo(t: int, e: Veh, alt := 30.0) -> bool: return wagen[t].has(e.id) and s.time - wagen[t][e.id][1] < alt
# ---- Kräfteverhältnis an einer Stelle: über 1 heißt, wir sind stärker
func kraft(t: int, p: Vector3, r := 34.0) -> float:
	var a := 0.4; var b := 0.4
	for c in s.chrs:
		if not c.alive or c.pos.distance_squared_to(p) > r * r: continue
		var k: float = (0.35 + c.hp / 100.0) * (1.25 if c.weapon != "pistol" else 1.0) * (1.6 if s.gunner(c) else 1.0)
		if D.mates(c.team, t): a += k
		else: b += k
	return a / b
# Welche Gegner hat diese Figur noch im Kopf?
func feinde(c: Chr, b: Bots.B, alt: float, r: float) -> int:
	var n := 0
	for i in b.mem: if s.time - b.mem[i].t < alt and s.chrs[i].alive and b.mem[i].p.distance_to(c.pos) < r: n += 1
	return n
func spur(c: Chr, b: Bots.B) -> int:
	# die frischeste Spur, der nachzugehen sich lohnt
	var best := -1; var bt := 0.0
	for i in b.mem.keys():
		var m: Dictionary = b.mem[i]; var age: float = s.time - m.t
		if age > 14.0 or not s.chrs[i].alive or D.mates(s.chrs[i].team, c.team): b.mem.erase(i); continue
		if age > (3.0 if m.ohr else 5.0) + 6.0 * b.mut or m.p.distance_to(c.pos) > (30.0 if m.ohr else 42.0) or s.is_safe(s.chrs[i]): continue
		if m.t > bt: bt = m.t; best = i
	return best
