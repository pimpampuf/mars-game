class_name Veh
extends RefCounted
# Ein Fahrzeug: Zustand und Fahrphysik (gewollt übertrieben, mit Driften).
var drt := 0.0; var push := 0.0      # Driftschub
const KIND := {
	"truck": {"hw": 1.28, "hl": 3.5, "top": 3.12, "m": 1.0, "vmax": 20.5, "acc": 14.0, "turn": 1.85, "hp": 1000.0, "seats": 3},
	"cool": {"hw": 1.3, "hl": 3.2, "top": 3.46, "m": 1.2, "vmax": 11.0, "acc": 7.0, "turn": 1.6, "hp": 700.0, "seats": 1},
	"car": {"hw": 0.92, "hl": 1.98, "top": 1.8, "m": 0.55, "vmax": 25.0, "acc": 16.0, "turn": 2.1, "hp": 220.0, "seats": 3},
	"police": {"hw": 0.92, "hl": 1.98, "top": 1.8, "m": 0.7, "vmax": 26.0, "acc": 14.0, "turn": 2.2, "hp": 420.0, "seats": 3},
	"moped": {"hw": 0.4, "hl": 0.85, "top": 1.0, "m": 0.2, "vmax": 26.0, "acc": 15.0, "turn": 2.6, "hp": 90.0, "seats": 2},
}
var id := 0
var kind := "truck"
var team := -1               # Familie, der der Wagen gehört (-1 niemand)
var look := 0
var pos := Vector3.ZERO
var yaw := 0.0
var vel := Vector2.ZERO      # x/z
var st := 0.0
var hp := 1000.0
var maxhp := 1000.0
var dead := false
var seats: Array = [-1, -1, -1]
var parts: Array = []        # [{t, s, hp}]
var tubs: Array = []         # [{f, n}]
var sig := ""                # Signature im Wagen
var sig_t := 0.0             # wann sie wiederkommt (Spielzeit), 0 = nichts
var waffles := 0; var cups := 0; var spr := 0
var arms: Array = []
var corpses: Array = []
var sell := {}               # {left, next, stop}
var nitro := 4.0
var boosting := false
var hw := 1.28; var hl := 3.0; var top := 3.12
var horn := 0.0
var nthr := 0.0; var nsteer := 0.0   # Kühllaster fährt von selbst
var freeze := 0.0            # Werkstatt
var hurt := 0.0
var driver_peer := 0
var ram_cd := 0.0
var drift := 0.0
var bump := 0.0
var stolen := 0              # wie viele Teile ein Dieb schon geholt hat
var door := 0.0              # Hecktür offen bis (Spielzeit)
var home := Vector3.ZERO; var home_yaw := 0.0

func setup(k: String) -> void:
	kind = k; var q: Dictionary = KIND[k]; hw = q.hw; hl = q.hl; top = q.top; maxhp = q.hp; hp = maxhp; seats = []; for i in q.seats: seats.append(-1)
func vel3() -> Vector3: return Vector3(vel.x, 0, vel.y)
func to_world(l: Vector3) -> Vector3: return pos + l.rotated(Vector3.UP, yaw)
func to_local(p: Vector3) -> Vector3: return (p - pos).rotated(Vector3.UP, -yaw)
func top_at(l: Vector3) -> float:
	if absf(l.x) > hw + 0.12: return -1.0
	if kind == "truck": return 3.12 if l.z > -2.0 and l.z < hl + 0.1 else (1.75 if l.z > -hl - 0.1 and l.z <= -2.0 else -1.0)
	if kind in ["car", "police"]: return 1.8 if l.z > -0.45 and l.z < 1.15 else (1.12 if absf(l.z) < hl else -1.0)
	if kind == "cool": return 3.46 if l.z > -1.2 and l.z < hl else (2.7 if l.z > -hl and l.z <= -1.2 else -1.0)
	return -1.0
# ---- Innenraum des Eiswagens (Orte im Wagen, vorn = -z)
const FLOOR := 0.78
const REAR := Vector3(0.0, 0.78, 2.3)
const ROOM := [-1.08, 1.08, -0.72, 3.12]
const STUFF := [[0.68, 1.3, -0.9, 1.72], [0.56, 1.3, 1.7, 2.62], [-1.3, -0.74, -0.16, 0.86], [-1.3, -0.74, 0.86, 1.96], [-1.3, -0.66, 2.3, 3.3]]   # Theke, Kühlschrank, Waffenschrank, Regal, Bananenkiste
const STATIONS := {"door": Vector3(0.12, 0, 3.2), "fridge": Vector3(0.8, 0, 2.16), "counter": Vector3(0.9, 0, 0.6), "arms": Vector3(-0.95, 0, 0.36), "shelf": Vector3(-0.95, 0, 1.42), "cab": Vector3(0.3, 0, -0.95)}
static func room(l: Vector3, r := 0.2) -> Vector3:
	l.x = clampf(l.x, ROOM[0] + r, ROOM[1] - r); l.z = clampf(l.z, ROOM[2] + r, ROOM[3] - r); l.y = FLOOR
	for b in STUFF:
		var ex0: float = l.x + r - b[0]; var ex1: float = b[1] + r - l.x; var ez0: float = l.z + r - b[2]; var ez1: float = b[3] + r - l.z
		if ex0 <= 0 or ex1 <= 0 or ez0 <= 0 or ez1 <= 0: continue
		var m := minf(minf(ex0, ex1), minf(ez0, ez1))
		if m == ex0: l.x -= ex0
		elif m == ex1: l.x += ex1
		elif m == ez0: l.z -= ez0
		else: l.z += ez1
	return l
# Öffnungen, durch die man schießen kann: Verkaufsfenster, offene Hecktür, Frontscheibe
func hole(l: Vector3, open: bool) -> bool:
	if l.x > hw - 0.2 and l.z > -0.45 and l.z < 1.65 and l.y > 1.55 and l.y < 2.72: return true
	if l.z > hl - 0.3: return open and l.x > -0.42 and l.x < 0.66 and l.y > 0.7 and l.y < 2.72
	return l.y > 1.9 and l.y < 2.9 and l.z < -1.6
func in_box(l: Vector3) -> bool: return kind == "truck" and absf(l.x) < 1.2 and l.y > 0.5 and l.y < 3.0 and l.z > -2.4 and l.z < 3.3
func count(t: String) -> int:
	var n := 0
	for p in parts: if p.t == t: n += 1
	return n
func weight() -> float:
	var w := 0.0
	for p in parts: w += D.PARTS[p.t].w
	return w
func vmax() -> float: return KIND[kind].vmax * (1.0 + 0.17 * count("motor")) / (1.0 + 0.055 * weight())
func acc() -> float: return KIND[kind].acc * (1.0 + 0.2 * count("motor")) / (1.0 + 0.07 * weight())
func cap() -> int: return 6 if count("freezer") else 4
func speed() -> float: return vel.length()
func fwd2() -> Vector2: return Vector2(-sin(yaw), -cos(yaw))

func step(dt: float, thr: float, steer: float, hb: bool, nit: bool, s) -> void:
	horn = maxf(0, horn - dt); ram_cd = maxf(0, ram_cd - dt); bump = maxf(0, bump - dt * 3)
	if dead: return
	if freeze > 0: thr = 0; steer = 0; vel *= exp(-8 * dt)
	var f := fwd2(); var rt := Vector2(-f.y, f.x); var vf := vel.dot(f); var vs := vel.dot(rt)
	var vm := vmax(); var a := acc(); boosting = false
	if nit and count("turbo") and nitro > 0.05 and thr > 0: vm *= 1.45; a *= 2.6; nitro = maxf(0, nitro - dt); boosting = true
	else: nitro = minf(2.0 * maxi(1, count("turbo")), nitro + dt * 0.22)
	if thr > 0: vf += a * thr * (1.6 if vf < 0 else 1.0) * clampf(1.15 - vf / vm, -0.6, 1.0) * dt
	elif thr < 0: vf += a * thr * (2.3 if vf > 0.5 else 0.8) * (1.0 if vf > -vm * 0.4 else 0.0) * dt
	else: vf = move_toward(vf, 0, (2.0 + absf(vf) * 0.35) * dt)
	# Driften lädt einen Schub: Leertaste halten und lenken, beim Loslassen schießt der Wagen nach vorn
	if hb and absf(vs) > 2.5 and vf > 5.0: drt = minf(2.0, drt + dt)
	elif drt > 0.0:
		if drt > 0.55 and thr > 0 and not hb: vf += 3.0 + 3.0 * drt; push = 0.55; s.ev(["schub", id])
		drt = 0.0
	push = maxf(0, push - dt); if push > 0: boosting = true
	if hb: vf = move_toward(vf, 0, (3.5 if absf(steer) > 0.2 and thr > 0 else 8.0) * dt)
	st = move_toward(st, steer, dt * 7.5)
	var t: float = KIND[kind].turn
	yaw -= st * t * clampf(vf / 6.5, -1, 1) / (1.0 + absf(vf) * 0.022) * (1.7 if hb else 1.0) * dt
	f = fwd2(); rt = Vector2(-f.y, f.x); var nv := f * vf + rt * vs
	vf = nv.dot(f); vs = nv.dot(rt); var gr := 1.7 if hb else (3.2 if absf(vs) > 5.0 else 6.5)
	vs *= exp(-gr * dt); vel = f * vf + rt * vs; drift = absf(vs)
	if vel.length() < 0.05: vel = Vector2.ZERO
	pos += vel3() * dt; pos.y = 0
	_collide(s)
func _collide(s) -> void:
	var n := 3 if hl > 1.5 else 1
	for i in n:
		var z := (i - 1) * (hl - hw) if n == 3 else 0.0
		var c := to_world(Vector3(0, 0, z)); var q: Vector3 = s.city.push(c, hw, 0.0, 2.0, 0.6); var d := q - c; d.y = 0
		var l := d.length()
		if l > 0.001:
			pos += d; var nn := Vector2(d.x, d.z) / l; var vn := vel.dot(nn)
			yaw += clampf((c - pos).cross(d).y * 0.02, -0.05, 0.05)
			if vn < 0:
				vel -= nn * vn * 1.25
				if -vn > 7: bump = 1.0; s.crash(self, -vn, c - Vector3(nn.x, 0, nn.y) * hw)
	for o in s.vehs:
		if o == self or o.dead or absf(o.pos.x - pos.x) > 7 or absf(o.pos.z - pos.z) > 7: continue
		if o.kind == "moped" and o.seats[0] < 0: continue
		var on := 3 if o.hl > 1.5 else 1
		for i in n:
			var c := to_world(Vector3(0, 0, (i - 1) * (hl - hw) if n == 3 else 0.0))
			for j in on:
				var e: Vector3 = o.to_world(Vector3(0, 0, (j - 1) * (o.hl - o.hw) if on == 3 else 0.0)); var d := c - e; d.y = 0; var l := d.length(); var rr: float = hw + o.hw
				if l >= rr or l < 0.01: continue
				var nn := Vector2(d.x, d.z) / l; var ma: float = KIND[kind].m; var mb: float = KIND[o.kind].m; var w := mb / (ma + mb)
				pos += Vector3(nn.x, 0, nn.y) * (rr - l) * w; var vn: float = (vel - o.vel).dot(nn)
				if vn < 0:
					vel -= nn * vn * 1.3 * w; yaw += clampf((c - pos).cross(d).y * -vn * 0.0012, -0.06, 0.06)
					if s.owns_veh(o): o.vel += nn * vn * 1.3 * (1.0 - w)
					if -vn > 4: bump = 1.0; s.rammed(self, o, -vn, (c + e) * 0.5)
func pack() -> Array: return [id, pos, yaw, vel, st, (1 if boosting else 0) | (2 if horn > 0 else 0) | (4 if drift > 2.5 else 0)]
