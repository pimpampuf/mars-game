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
var ghost := 0.0            # Bot klemmt fest: kurz durch Fahrzeuge hindurch
var climb := 0.0
var climb_to := Vector3.ZERO
var land := 0.0
var kills := 0; var deaths := 0; var revives := 0; var served := 0
var bot: RefCounted = null
var net_t := 0.0
# Eingaben
var mv := Vector3.ZERO
var sprint := false
var jump := false
var fire := false
var thr := 0.0; var steer := 0.0; var hb := false; var nitro := false

func inside() -> bool: return roof >= 0 and lp.y < 1.0   # läuft hinten im Eiswagen herum
func eye() -> Vector3: return pos + Vector3(0, 1.55, 0)
func aimdir() -> Vector3: return Vector3(-sin(yaw) * cos(pitch), sin(pitch), -cos(yaw) * cos(pitch))
func speed() -> float:
	if not act.is_empty() and act.k != "pills": return 0.0 if act.k in ["medkit", "repair"] else 2.0
	var s := 5.2
	if not carry.is_empty(): s = (7.2 if sprint and act.is_empty() else 3.9) if carry.k == "tub" else 3.2   # mit Leichen bleibt man langsam
	elif aim: s = 3.6
	elif sprint and act.is_empty(): s = 8.2
	if act.get("k", "") == "pills": s = 7.2 if sprint and carry.is_empty() else minf(s, 4.0)
	return s * (1.25 if boost.has("speed") else 1.0)

func step(dt: float, s) -> void:
	cool = maxf(0, cool - dt); melee_t = maxf(0, melee_t - dt); ghost = maxf(0, ghost - dt); land = maxf(0, land - dt)
	if not alive or veh >= 0: return
	if climb > 0.0:
		climb -= dt; if climb <= 0.0: landed = 5.0
		var v = s.vehs[roof]
		lp = lp.lerp(climb_to, 1.0 - exp(-13.0 * dt)); pos = v.to_world(lp); vel = v.vel3()
		if climb <= 0.0: lp = climb_to; grounded = true
		return
	var want := mv * speed(); var r := 0.4
	if roll > 0.0: roll -= dt; want = rdir * 10.5
	if roof >= 0:
		var v = s.vehs[roof]
		if v.dead: roof = -1; grounded = false; return
		if inside():
			lp = Veh.room(lp + want.limit_length(3.6).rotated(Vector3.UP, -v.yaw) * dt)
			for o in s.chrs:
				# an anderen im Gang vorbeischieben
				if o == self or not o.alive or s.box_of(o) != v.id or o.seat == 0: continue
				var ol: Vector3 = v.to_local(o.pos); var dx := lp.x - ol.x; if absf(lp.z - ol.z) < 0.6 and absf(dx) < 0.75: lp = Veh.room(lp + Vector3((1.0 if dx > 0.05 or ol.x < -0.2 else -1.0) * 2.5 * dt, 0, 0))
			pos = v.to_world(lp); vel = v.vel3() + want.limit_length(3.6); grounded = true; jump = false; roll = 0.0
			return
		var l: Vector3 = lp + want.rotated(Vector3.UP, -v.yaw) * dt
		var h: float = v.top_at(l)
		if h < 0.0 or h < lp.y - 0.6: roof = -1; grounded = false; pos = v.to_world(l); vel = v.vel3() + want
		else: l.y = h; lp = l; pos = v.to_world(lp); vel = v.vel3() + want
		if jump and roof >= 0: _jump(v.vel3(), s)
		jump = false
		return
	var k := 14.0 if grounded else 2.2
	var hv := Vector3(vel.x, 0, vel.z).lerp(want, 1.0 - exp(-k * dt)); vel.x = hv.x; vel.z = hv.z
	if jump:
		jump = false
		if grounded:
			# am Wagen hochziehen
			for v in s.vehs:
				if v.dead or v.kind == "moped" or absf(v.vel.length()) > 7: continue
				var l: Vector3 = v.to_local(pos); var d := Vector2(maxf(absf(l.x) - v.hw, 0), maxf(absf(l.z) - v.hl, 0)).length()
				if d < 1.15 and carry.is_empty():
					roof = v.id; lp = l; climb = 0.4; climb_to = Vector3(clampf(l.x, -v.hw + 0.35, v.hw - 0.35), v.top, clampf(l.z, -1.5 if v.kind == "truck" else -v.hl * 0.3, v.hl - 0.4)); vel = Vector3.ZERO; grounded = false; return
			_jump(Vector3.ZERO, s)
	vel.y -= 21.0 * dt
	var old := pos; var fy := pos.y; pos += vel * dt
	var q: Vector3 = s.city.push(pos, r, pos.y, 1.8, 0.45 if grounded else 0.15); pos.x = q.x; pos.z = q.z
	for v in s.vehs:
		if v.dead or absf(v.pos.x - pos.x) > 5 or absf(v.pos.z - pos.z) > 5: continue
		var l: Vector3 = v.to_local(pos); var h: float = v.top_at(l)
		if h > 0.0 and vel.y <= 0.0 and fy >= h - 0.35 and pos.y <= h + 0.05:
			roof = v.id; lp = Vector3(l.x, h, l.z); pos = v.to_world(lp); _land(); grounded = true; return
		if v.kind == "moped" or pos.y >= v.top - 0.1 or ghost > 0: continue
		var ex: float = v.hw + r - absf(l.x); var ez: float = v.hl + r - absf(l.z)
		if ex > 0 and ez > 0:
			if ex < ez: l.x += ex * signf(l.x)
			else: l.z += ez * signf(l.z)
			var w: Vector3 = v.to_world(l); pos.x = w.x; pos.z = w.z
	var g: float = s.city.floor_y(Vector3(pos.x, old.y, pos.z))
	if pos.y <= g + 0.001 or (grounded and vel.y <= 0 and pos.y < g + 0.3):
		pos.y = g
		if not grounded: _land()
		grounded = true; vel.y = 0; air = 0
	else: grounded = false; air += dt
	if absf(pos.x) > 192 or absf(pos.z) > 192: pos.x = clampf(pos.x, -188, 188); pos.z = clampf(pos.z, -188, 188)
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
func dodge() -> void:
	if roll > 0 or not grounded or veh >= 0 or not carry.is_empty() or roof >= 0 or not alive: return
	roll = 0.5; rdir = mv.normalized() if mv.length() > 0.1 else D.fwd(yaw)
func pack() -> Array:
	return [id, pos, vel, yaw, pitch, (1 if alive else 0) | (2 if grounded else 0) | (4 if aim else 0) | (8 if roll > 0 else 0) | (16 if climb > 0 else 0) | (32 if fire else 0) | (64 if sprint else 0), roof, lp, veh, seat]
func unpack(a: Array, own: bool) -> void:
	if own: return
	vel = a[2]; pitch = a[4]
	var f: int = a[5]; alive = f & 1; grounded = f & 2; aim = f & 4; roll = 0.3 if f & 8 else 0.0; climb = 0.2 if f & 16 else 0.0; fire = f & 32; sprint = f & 64
	roof = a[6]; veh = a[8]; seat = a[9]
