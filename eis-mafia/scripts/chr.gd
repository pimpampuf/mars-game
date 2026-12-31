class_name Chr
extends RefCounted
# Eine Figur: Zustand und Bewegung. Läuft beim Gastgeber für Bots und auf jedem Rechner für die eigene Figur.
var id := 0
var team := 0
var name := ""
var peer := 0               # 0 = Bot
var slot := 0
var pos := Vector3.ZERO
var vel := Vector3.ZERO
var yaw := 0.0
var pitch := 0.0
var hp := 100.0
var alive := true
var grounded := true
var roof := -1              # steht auf Fahrzeug
var lp := Vector3.ZERO      # Ort im Fahrzeug
var veh := -1
var seat := -1
var weapon := "pistol"
var mag := 10
var res := {"shotgun": 0, "smg": 0, "rifle": 0, "launcher": 0}
var reload_t := 0.0
var cool := 0.0
var heat := 0.0
var melee_t := 0.0
var bombs := 1
var items: Array = ["pills"]
var held := ""               # Sache aus der Tasche, die man gerade in der Hand hat
var dv := 0                  # Entwicklermodus: 1 unverwundbar, 2 fliegt, 4 endlos Munition
var carry := {}             # {k: tub/corpse, a: Sorte oder Figur, n: Portionen}
var act := {}               # {k, a, t, d}
var roll := 0.0
var rdir := Vector3.ZERO
var aim := false
var boost := {}             # speed/jump/armor -> Restzeit
var hit_t := 99.0
var air := 0.0
var held_by := -1           # Leiche wird getragen
var in_veh := -1            # Leiche liegt im Wagen
var climb := 0.0
var climb_to := Vector3.ZERO
var land := 0.0
var duck := false            # geduckt: kleiner, langsamer, genauer
var jbuf := 0.0              # Sprung kurz vor dem Aufkommen gedrückt
var climb_d := 0.45; var climb_a := Vector3.ZERO; var climb_v := Vector3.ZERO; var climb_m := Vector3.ZERO; var climb_e := Vector3.ZERO   # Hochziehen an Zaun, Mauer oder Kiste
var kills := 0; var deaths := 0; var revives := 0; var served := 0
var bot: RefCounted = null
var guest := ""; var gk := ""; var mark := -1; var first := -1; var gt := 0.0   # Gäste, siehe gaeste.gd
var net_t := 0.0
var drin := -1                # fremder Wagen, in dem man gerade steckt (zum Melden, nur beim Gastgeber)
# Eingaben
var mv := Vector3.ZERO
var sprint := false
var jump := false
var fire := false
var thr := 0.0; var steer := 0.0; var hb := false; var nitro := false

# Taschen: [Sache, Anzahl]. In items steht jede Sache einzeln, gleiche stapeln sich bis D.STACK
func pockets() -> Array:
	var o: Array = []
	for k in items:
		var hit := false
		for q in o:
			if q[0] == k and q[1] < D.STACK.get(k, 1): q[1] += 1; hit = true; break
		if not hit: o.append([k, 1])
	return o
func can_hold(k: String) -> bool:
	var o := pockets(); return o.size() < D.POCKETS or o.any(func(q): return q[0] == k and q[1] < D.STACK.get(k, 1))
func use_up(k: String) -> void:   # die letzte zuerst, dann bleiben die Taschen in ihrer Reihenfolge
	var i := items.rfind(k)
	if i >= 0: items.remove_at(i)
func inside() -> bool: return roof >= 0 and lp.y < 1.0   # läuft hinten im Eiswagen herum
func at_window() -> bool: return veh >= 0 and seat in [1, 3]   # nur im Eiswagen gefragt: verkauft gerade
func eye() -> Vector3: return pos + Vector3(0, 1.0 if duck else 1.55, 0)
func body() -> Vector3: return pos + Vector3(0, 0.7 if duck else 1.2, 0)   # dahin zielen Bots
func aimdir() -> Vector3: return Vector3(-sin(yaw) * cos(pitch), sin(pitch), -cos(yaw) * cos(pitch))
func speed() -> float:
	if not act.is_empty() and act.k != "pills": return 0.0 if act.k in ["medkit", "repair"] else 2.0
	var s := 5.8
	if not carry.is_empty(): s = (7.6 if sprint and act.is_empty() else 4.2) if carry.k == "tub" else 3.2   # mit Leichen bleibt man langsam
	elif duck: s = 2.6 if aim else 3.3
	elif aim: s = 4.0
	elif sprint and act.is_empty(): s = 9.0
	if act.get("k", "") == "pills": s = 7.6 if sprint and carry.is_empty() and not duck else minf(s, 4.0)
	if gk == "spion": s *= 0.86
	return s * (1.25 if boost.has("speed") else 1.0)

func step(dt: float, s) -> void:
	cool = maxf(0, cool - dt); melee_t = maxf(0, melee_t - dt); land = maxf(0, land - dt)
	if not alive or veh >= 0 or inside(): duck = false
	if not alive or veh >= 0: return
	if dv & 2: _fly(dt, s); return
	if climb > 0.0 and roof < 0:
		# erst hoch, dann hinüber, Schwung bleibt erhalten
		climb -= dt; var k := 1.0 - clampf(climb / climb_d, 0, 1); var old_ := pos
		var hoch := climb_to.y - climb_a.y > 1.6   # ganz hoch: erst an die Wand heran, dann senkrecht hinauf, dann hinüber
		pos = climb_a.lerp(climb_m, smoothstep(0.0, 0.22, k)).lerp(climb_to, smoothstep(0.7 if hoch else 0.5, 1.0, k)); pos.y = lerpf(climb_a.y, climb_to.y, smoothstep(0.06 if hoch else 0.0, 0.84 if hoch else 0.72, k)); vel = (pos - old_) / maxf(dt, 0.001); jump = false; grounded = false
		if climb <= 0.0: climb = 0.0; pos = climb_to; vel = climb_v; air = 0
		return
	if climb > 0.0:
		climb -= dt; if climb <= 0.0: landed = 5.0
		var v = s.vehs[roof]
		lp = lp.lerp(climb_to, 1.0 - exp(-13.0 * dt)); pos = v.to_world(lp); vel = v.vel3()
		if climb <= 0.0: lp = climb_to; grounded = true
		return
	var want := mv * speed(); var r := 0.4
	if roll > 0.0: roll -= dt; want = rdir * 11.5
	if roof >= 0:
		var v = s.vehs[roof]
		if v.dead: roof = -1; grounded = false; return
		if inside():
			# Menschen drücken die Hecktür beim Rauslaufen auf, Bots nehmen den kurzen Weg (act "exit")
			var was := lp; var ext: float = v.door_end() if peer != 0 else 0.0
			lp = Veh.room(lp + want.limit_length(3.6).rotated(Vector3.UP, -v.yaw) * dt, 0.24, ext)
			_gang(s, v, ext)
			if lp.z > 3.3 and lp.z > was.z and not s.door_free(v, lp, self): lp = Veh.room(Vector3(lp.x, 0, was.z), 0.24, ext)
			if ext > 0.0 and lp.z >= ext - 0.01:
				pos = v.to_world(lp); pos.y = s.city.floor_y(Vector3(pos.x, 0.3, pos.z)); roof = -1; vel = v.vel3() * 0.6 + want; grounded = true; jump = false; return
			pos = v.to_world(lp); vel = v.vel3() + want.limit_length(3.6); grounded = true; jump = false; roll = 0.0
			return
		var l: Vector3 = lp + want.rotated(Vector3.UP, -v.yaw) * dt
		var h: float = v.top_at(l)
		if h < 0.0 or h < lp.y - 0.6: roof = -1; grounded = false; pos = v.to_world(l); vel = v.vel3() + want
		else:
			l.y = h; lp = _roof_push(l, v, s); pos = v.to_world(lp); vel = v.vel3() + want
			# Hauswand, Baum oder Laterne neben dem Dach
			var q: Vector3 = s.city.push(pos, r, pos.y, 1.8, 0.1)
			if absf(q.x - pos.x) + absf(q.z - pos.z) > 0.001:
				pos.x = q.x; pos.z = q.z; lp = v.to_local(pos); lp.y = h
				if v.top_at(lp) < 0.0: roof = -1; grounded = false; return
		if jump and roof >= 0: _jump(v.vel3(), s)
		jump = false
		return
	var k := (22.0 if mv.length() > 0.1 else 17.0) if grounded else 4.5
	var hv := Vector3(vel.x, 0, vel.z).lerp(want, 1.0 - exp(-k * dt)); vel.x = hv.x; vel.z = hv.z
	jbuf = maxf(0, jbuf - dt)
	if jump: jbuf = 0.14
	jump = false
	if jbuf > 0.0:
		if roll <= 0.0 and carry.is_empty() and act.is_empty() and _mantle(s): return
		if grounded or (air < 0.1 and vel.y <= 0.0):
			jbuf = 0.0; duck = false
			# am Wagen hochziehen
			for v in s.vehs:
				if v.dead or v.kind == "moped" or absf(v.vel.length()) > 7: continue
				var l: Vector3 = v.to_local(pos); var d := Vector2(maxf(absf(l.x) - v.hw, 0), maxf(absf(l.z) - v.hl, 0)).length()
				if d < 1.15 and carry.is_empty():
					roof = v.id; lp = l; climb = 0.4; climb_to = Vector3(clampf(l.x, -v.hw + 0.35, v.hw - 0.35), v.top, clampf(l.z, -1.5 if v.kind == "truck" else -v.hl * 0.3, v.hl - 0.4)); vel = Vector3.ZERO; grounded = false; return
			_jump(Vector3.ZERO, s)
	vel.y -= 21.0 * dt
	# in Teilstrecken laufen, sonst springt man bei Tempo durch dünne Wände
	var old := pos; var fy := pos.y; var near: Array = []; var n := clampi(int(ceilf(Vector2(vel.x, vel.z).length() * dt / 0.3)), 1, 8)
	for v in s.vehs: if absf(v.pos.x - pos.x) < 6.5 and absf(v.pos.z - pos.z) < 6.5 and v.solid(): near.append(v)
	for i in n:
		var was := pos; pos += vel * dt / n
		if vel.y > 0.0:
			var ce: float = s.city.ceil_y(old, old.y + 1.8)
			if pos.y + 1.8 > ce: pos.y = maxf(old.y, ce - 1.8); vel.y = 0.0
		_walls(was, r, s)
		if near.is_empty(): continue
		if peer != 0 and pos.y < 0.9: for v in near: if _tuer(v, want, dt / n, s): return
		for v in near:
			var h: float = v.top_at(v.to_local(pos)) if not v.dead else -1.0
			if h > 0.0 and vel.y <= 0.0 and fy >= h - 0.35 and pos.y <= h + 0.05:
				var l: Vector3 = v.to_local(pos); roof = v.id; lp = Vector3(l.x, h, l.z); pos = v.to_world(lp); _land(); grounded = true; return
		if _out(near, r):
			_walls(pos, r, s)
			if _out(near, r):
				# zwischen Wagen und Wand ist kein Platz: stehen bleiben. Drückt der Wagen einen dagegen: an die nächste freie Stelle
				var q: Vector3 = s.city.push(pos, r, pos.y, 1.8)
				if absf(q.x - pos.x) + absf(q.z - pos.z) > 0.05:
					q = was if s.is_free(was, r - 0.03) else s.free_spot(pos, r, self); pos.x = q.x; pos.z = q.z
	var before := pos
	if _crowd(s):
		_walls(before, r, s)
		if not near.is_empty() and _out(near, r): _walls(before, r, s)
	var g: float = s.city.floor_y(Vector3(pos.x, old.y, pos.z))
	if pos.y <= g + 0.001 or (grounded and vel.y <= 0 and pos.y < g + 0.3):
		pos.y = g
		if not grounded: _land()
		grounded = true; vel.y = 0; air = 0
	else: grounded = false; air += dt
	if absf(pos.x) > 192 or absf(pos.z) > 192: pos.x = clampf(pos.x, -188, 188); pos.z = clampf(pos.z, -188, 188)
# aus Wänden herausschieben. In zu engen Spalten bleibt man stehen, wo man war
func _walls(was: Vector3, r: float, s) -> void:
	var st := 0.45 if grounded else 0.15; var q: Vector3 = s.city.push(pos, r, pos.y, 1.8, st)
	if q.x == pos.x and q.z == pos.z: return
	var w: Vector3 = s.city.push(q, r, pos.y, 1.8, st)
	if absf(w.x - q.x) + absf(w.z - q.z) > 0.02:
		q = w; var u: Vector3 = s.city.push(was, r, pos.y, 1.8, st)
		if absf(u.x - was.x) + absf(u.z - was.z) < 0.03: q = was
	pos.x = q.x; pos.z = q.z
# Gegen die Hecktür laufen heißt einsteigen: Bei eigenen und herrenlosen Wagen geht sie von selbst auf, bei fremden nur, wenn sie schon offen steht
func _tuer(v: Veh, want: Vector3, dt: float, s) -> bool:
	if v.kind != "truck" or v.dead or v.speed() > 5.0 or not (v.opens_for(team) or v.door > s.time): return false
	var l := v.to_local(pos); var w := want.rotated(Vector3.UP, -v.yaw); var e := v.door_end()
	if w.z > -0.6 or l.z > e or l.z < v.hl - 0.1 or l.x < -0.95 or l.x > 1.2: return false
	if l.x < Veh.TUER[0] + 0.06 or l.x > Veh.TUER[1] - 0.06:
		# knapp daneben: ein bisschen zur Öffnung hin führen
		if absf(w.x) < 2.5: l.x = move_toward(l.x, 0.12, dt * 2.5); var q := v.to_world(l); pos.x = q.x; pos.z = q.z
		return false
	roof = v.id; lp = Veh.room(Vector3(l.x, 0, minf(l.z, e - 0.03)), 0.24, e); pos = v.to_world(lp); vel = v.vel3() + want.limit_length(3.6); grounded = true; duck = false; jump = false; jbuf = 0.0; roll = 0.0; return true
# aus allen Wagen in der Nähe herausschieben
func _out(near: Array, r: float) -> bool:
	var hit := false
	for v in near:
		if pos.y >= v.top - 0.1: continue
		if v.push_out(v.to_local(pos), r): var w: Vector3 = v.to_world(v.out); pos.x = w.x; pos.z = w.z; hit = true
	return hit
# Wie viel weiche ich aus, wenn ich mit o zusammenstoße? Bots machen Menschen aus dem eigenen Team ganz Platz
func _yield(o: Chr) -> float:
	if o.team == team and (peer == 0) != (o.peer == 0): return 1.0 if peer == 0 else 0.0
	return 0.5
# Figuren schieben sich sanft auseinander und dabei etwas zur Seite, damit zwei aneinander vorbeikommen
const BODY := 0.6
func _crowd(s) -> bool:
	var hit := false
	for o in s.chrs:
		var dx: float = pos.x - o.pos.x
		if dx > BODY or dx < -BODY or o == self or not o.alive: continue
		var dz: float = pos.z - o.pos.z; var l := dx * dx + dz * dz
		if l >= BODY * BODY or absf(o.pos.y - pos.y) > 1.6 or (o.veh >= 0 and (o.seat != 2 or s.vehs[o.veh].kind != "truck")) or o.inside(): continue
		var k := _yield(o); if k == 0.0: continue
		l = sqrt(l); var d := Vector2(dx, dz) / l if l > 0.01 else Vector2.from_angle(id * 2.4); var p := (BODY - l) * k
		pos.x += d.x * p - d.y * p * 0.5; pos.z += d.y * p + d.x * p * 0.5; hit = true
	return hit
# Hinten im Eiswagen: Der Gang ist schmal, deshalb weicht man vor allem zur Seite aus
func _gang(s, v: Veh, ext := 0.0) -> void:
	for o in s.chrs:
		if o == self or not o.alive or (o.roof != v.id and o.veh != v.id) or s.box_of(o) != v.id or o.seat in [0, Veh.BEI]: continue
		var ol: Vector3 = v.to_local(o.pos); var dx := lp.x - ol.x; var dz := lp.z - ol.z; var l := sqrt(dx * dx + dz * dz)
		if l >= 0.5: continue
		var k := 1.0 if o.veh >= 0 else _yield(o); var p := (0.5 - l) * k; if k == 0.0: continue
		var sg := signf(dx) if absf(dx) > 0.05 else (1.0 if id > o.id else -1.0)
		if l > 0.01: lp.x += dx / l * p; lp.z += dz / l * p
		lp.x += sg * p * 0.8; lp = Veh.room(lp, 0.24, ext)
# Oben auf dem Dach stehen Kegel und Kanonen
func _roof_push(l: Vector3, v: Veh, s) -> Vector3:
	if v.kind == "truck":
		var st: Array = [[Vector3(-0.35, 0, 1.95), 0.45]] if v.team >= 0 and v.team < 4 else []
		for p in v.parts: if p.t in ["cannon", "waffle", "freezer"]: st.append([D.SLOTS[p.t][p.s][0], 0.62 if p.t != "waffle" else 0.42])
		for q in st:
			var dx: float = l.x - q[0].x; var dz: float = l.z - q[0].z; var k := sqrt(dx * dx + dz * dz)
			if k < q[1] and k > 0.01: l.x += dx / k * (q[1] - k); l.z += dz / k * (q[1] - k)
	for o in s.chrs:
		if o == self or not o.alive or (o.roof != v.id and not (o.veh == v.id and o.seat == 2)) or o.inside(): continue
		var ol: Vector3 = v.to_local(o.pos); var dx := l.x - ol.x; var dz := l.z - ol.z; var k := sqrt(dx * dx + dz * dz)
		if k < 0.5 and absf(ol.y - l.y) < 1.5: var d := Vector2(dx, dz) / k if k > 0.01 else Vector2.from_angle(id * 2.4); var p := (0.5 - k) * _yield(o); l.x += d.x * p; l.z += d.y * p
	return l
var landed := 0.0            # Aufprall fürs Bild
func _land() -> void: landed = -vel.y; land = 0.22 if vel.y < -5 else 0.1; vel.y = 0; air = 0
func _jump(base: Vector3, s) -> void:
	var from := roof; roof = -1; grounded = false; air = 0
	var up := 8.6 if not boost.has("jump") else 11.5
	vel = base * 1.0 + mv * maxf(speed(), 5.0); vel.y = up
	if from < 0 and base == Vector3.ZERO: return
	# Sprunghilfe: liegt ein Wagendach ungefähr in Laufrichtung, landet man darauf
	var best := 12.0; var tgt = null
	for v in s.vehs:
		if v.id == from or v.dead or v.kind == "moped": continue
		var d: Vector3 = v.pos - pos; d.y = 0; var l := d.length()
		if l < best and (mv.length() < 0.1 or d.normalized().dot(mv.normalized()) > 0.45): best = l; tgt = v
	if tgt:
		var h: float = tgt.top; var disc := up * up - 2.0 * 21.0 * (h - pos.y)
		if disc > 0:
			var t := (up + sqrt(disc)) / 21.0; var goal: Vector3 = tgt.pos + tgt.vel3() * t
			var near: Vector3 = tgt.to_local(pos); near = tgt.to_world(Vector3(0, 0, clampf(near.z, -0.8, tgt.hl - 1.2))) + tgt.vel3() * t
			goal = near; vel.x = (goal.x - pos.x) / t; vel.z = (goal.z - pos.z) / t
# Vor einem Hindernis zwischen Knie und Reichweite: hochziehen. Dünne Zäune überklettert man in einem Zug
func _mantle(s) -> bool:
	var d := mv.normalized() if mv.length() > 0.1 else D.fwd(yaw)
	if _pull(s, d, 1.75): return true
	return peer != 0 and _pull(s, d, 2.85)   # Container, Garagen und Hütten: nur Menschen, Bots fänden nicht wieder herunter
func _pull(s, d: Vector3, reach: float) -> bool:
	var c: City = s.city
	for i in 5:
		var q := pos + d * (0.5 + i * 0.16); var h: float = c.floor_y(Vector3(q.x, pos.y + reach, q.z), 0.0)
		if h < pos.y + 0.55: continue
		if h > (2.35 if reach < 2.0 else 5.05): return false   # Hausdächer bleiben tabu
		if h - pos.y > 2.1:
			# Bäume, Laternen und Säulen sind zu schmal zum Draufstehen
			for w in [Vector2(0.45, 0.35), Vector2(-0.45, 0.35), Vector2(0, 1.2)]:
				var x: Vector3 = q + d * w.y + Vector3(-d.z, 0, d.x) * w.x
				if absf(c.floor_y(Vector3(x.x, h, x.z), 0.0) - h) > 0.1: return false
		var goal := Vector3(q.x, h, q.z) + d * 0.3; var over := pos + d * (0.5 + i * 0.16 + 1.15); var fl: float = c.floor_y(Vector3(over.x, h, over.z), 0.3)
		var thin := fl < h - 0.4 and _fits(c, Vector3(over.x, h, over.z))
		if thin: goal = Vector3(over.x, h + 0.02, over.z)
		elif not _fits(c, goal): return false
		var o := Vector3(pos.x, h + 0.3, pos.z); var w := goal - pos; w.y = 0; var l := w.length()
		for y in [0.3, 1.0, 1.6]: if c.ray(Vector3(o.x, h + y, o.z), w / l, l + 0.25) < l + 0.2: return false
		if c.ceil_y(pos, pos.y + 1.8) < h + 1.8: return false
		for v in s.vehs: if v.pos.distance_squared_to(goal) < 40.0 and not v.dead and v.top_at(v.to_local(goal)) > 0.0: return false
		climb_d = 0.3 + 0.14 * (h - pos.y) if h - pos.y < 1.6 else 0.4 + 0.19 * (h - pos.y); climb = climb_d; climb_a = pos; climb_m = pos + d * i * 0.16; climb_m.y = pos.y; climb_e = Vector3(climb_m.x, h, climb_m.z) + d * 0.42; yaw = D.yaw_of(d) if h - pos.y > 1.6 else yaw; climb_to = goal; climb_v = d * (speed() * 0.85 if mv.length() > 0.1 else 1.0); grounded = false; jbuf = 0.0; duck = false; air = 0; return true
	return false
# Entwicklermodus: durch die Gegend fliegen, auch durch Wände
func _fly(dt: float, s) -> void:
	if inside() or roof >= 0: pos = s.vehs[roof].to_world(lp); roof = -1
	climb = 0.0; roll = 0.0; grounded = true; duck = false; jump = false; air = 0.0
	vel = vel.lerp((mv + Vector3(0, fly, 0)) * (32.0 if sprint else 13.0), 1.0 - exp(-10.0 * dt)); pos += vel * dt; pos.y = clampf(pos.y, 0.0, 90.0)
	pos.x = clampf(pos.x, -195, 195); pos.z = clampf(pos.z, -195, 195)
var fly := 0.0
func _fits(c: City, q: Vector3) -> bool:
	var w := c.push(q, 0.32, q.y, 1.8, 0.12); return absf(w.x - q.x) + absf(w.z - q.z) < 0.02 and c.ceil_y(q, q.y + 0.2) > q.y + 1.8
func dodge() -> void:
	if roll > 0 or not grounded or veh >= 0 or not carry.is_empty() or roof >= 0 or not alive: return
	duck = false; roll = 0.5; rdir = mv.normalized() if mv.length() > 0.1 else D.fwd(yaw)
func pack() -> Array:
	return [id, pos, vel, yaw, pitch, (1 if alive else 0) | (2 if grounded else 0) | (4 if aim else 0) | (8 if roll > 0 else 0) | (16 if climb > 0 else 0) | (32 if fire else 0) | (64 if sprint else 0), roof, lp, veh, seat]
func unpack(a: Array, own: bool) -> void:
	if own: return
	vel = a[2]; pitch = a[4]
	var f: int = a[5]; alive = f & 1; grounded = f & 2; aim = f & 4; roll = 0.3 if f & 8 else 0.0; climb = 0.2 if f & 16 else 0.0; fire = f & 32; sprint = f & 64
	roof = a[6]; veh = a[8]; seat = a[9]
