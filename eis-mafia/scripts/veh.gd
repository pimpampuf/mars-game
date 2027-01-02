class_name Veh
extends RefCounted
# Ein Fahrzeug: Zustand und Fahrphysik (gewollt übertrieben, mit Driften).
var drt := 0.0; var push := 0.0      # Driftschub
const KIND := {
	"truck": {"hw": 1.28, "hl": 3.5, "top": 3.12, "m": 1.0, "vmax": 20.5, "acc": 14.0, "turn": 1.85, "hp": 1000.0, "seats": 5},
	"cool": {"hw": 1.3, "hl": 3.2, "top": 3.46, "m": 1.2, "vmax": 11.0, "acc": 7.0, "turn": 1.6, "hp": 700.0, "seats": 1},
	"car": {"hw": 0.92, "hl": 1.98, "top": 1.8, "m": 0.55, "vmax": 25.0, "acc": 16.0, "turn": 2.1, "hp": 220.0, "seats": 3},
	"police": {"hw": 0.92, "hl": 1.98, "top": 1.8, "m": 0.7, "vmax": 26.0, "acc": 14.0, "turn": 2.2, "hp": 420.0, "seats": 3},
	"moped": {"hw": 0.4, "hl": 0.85, "top": 1.0, "m": 0.2, "vmax": 26.0, "acc": 15.0, "turn": 2.6, "hp": 90.0, "seats": 2},
}
var id := 0
var kind := "truck"
var team := -1               # Familie, der der Wagen gehört (-1 niemand)
var look := 0
var gold := false            # der goldene Eiswagen, siehe news.gd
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
var seen := -1   # fremder Wagen, der zuletzt in der Nähe war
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
var swing := 1.0             # Hecktür schwingt nach außen (1) oder innen (-1)
var door := 0.0              # Hecktür offen bis (Spielzeit)
var home := Vector3.ZERO; var home_yaw := 0.0
var wake := 1.0              # stehende Wagen rechnen nur, wenn sich in der Nähe etwas bewegt
var dead_t := 0.0            # so lange liegt das Wrack schon da
var nose := 0.0; var tail := 0.0     # Rammbock vorn und Turbo hinten stehen über
const WRECK := 25.0          # danach ist das Wrack verschwunden (auch in veh_view.gd)

func setup(k: String) -> void:
	kind = k; var q: Dictionary = KIND[k]; hw = q.hw; hl = q.hl; top = q.top; maxhp = q.hp; hp = maxhp; seats = []; for i in q.seats: seats.append(-1)
func vel3() -> Vector3: return Vector3(vel.x, 0, vel.y)
func to_world(l: Vector3) -> Vector3: return pos + l.rotated(Vector3.UP, yaw)
func to_local(p: Vector3) -> Vector3: return (p - pos).rotated(Vector3.UP, -yaw)
func solid() -> bool: return not dead or dead_t < WRECK
# Kreis (Ort im Wagen) aus dem Umriss schieben. Gibt true zurück, wenn er drin war
var out := Vector3.ZERO
func push_out(l: Vector3, r: float) -> bool:
	var zc := (tail - nose) * 0.5; var ex := hw + r - absf(l.x); var dz := l.z - zc; var ez := hl + (tail + nose) * 0.5 + r - absf(dz)
	if ex <= 0.0 or ez <= 0.0: return false
	if ex < ez: l.x += ex * (1.0 if l.x >= 0.0 else -1.0)
	else: l.z += ez * (1.0 if dz >= 0.0 else -1.0)
	out = l; return true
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
const STUFF := [[0.68, 1.3, -0.9, 1.72], [0.56, 1.3, 1.7, 2.62], [-1.3, -0.74, -0.16, 0.86], [-1.3, -0.74, 0.86, 1.96], [-1.3, -0.6, 2.3, 3.3]]   # Theke, Kühlschrank, Waffenschrank, Regal, Bananenkiste
const STATIONS := {"door": Vector3(0.12, 0, 3.2), "fridge": Vector3(0.8, 0, 2.16), "counter": Vector3(0.9, 0, 0.6), "arms": Vector3(-0.95, 0, 0.36), "shelf": Vector3(-0.95, 0, 1.42), "cab": Vector3(0.3, 0, -0.95)}
const BEI := 4               # Beifahrersitz im Eiswagen (0 Fahrer, 1 und 3 Fenster, 2 Kanone auf dem Dach)
const TUER := [-0.42, 0.66]  # Öffnung der Hecktür in der Breite
# Hecktüren von eigenen und herrenlosen Wagen sind nie abgeschlossen
func opens_for(t: int) -> bool: return kind == "truck" and not dead and (team == t or team < 0)
func door_end() -> float: return hl + tail + 0.45
# Platz nach dem Freiwerden: Bots nehmen Steuer, Fenster, Kanone, dann erst den Beifahrersitz
func free_seat() -> int:
	for i in ([0, 1, 2, BEI, 3] if kind == "truck" else range(seats.size())): if i < seats.size() and seats[i] < 0: return i
	return -1
# ext > 0: Die Hecktür lässt sich aufdrücken, dahinter geht es über die Stufe bis auf die Straße (z = ext)
static func room(l: Vector3, r := 0.24, ext := 0.0) -> Vector3:
	if ext > 0.0 and l.z > ROOM[3] - r and l.x > TUER[0] and l.x < TUER[1]:
		l.x = clampf(l.x, TUER[0] + r, TUER[1] - r); l.z = minf(l.z, ext); l.y = FLOOR * (1.0 - smoothstep(3.4, ext - 0.05, l.z)); return l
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
	nose = 0.8 if count("ram") else 0.0; tail = 0.62 if count("turbo") else 0.0
	if wake > 0.0: wake -= dt
	elif seats[0] < 0 and thr == 0.0 and vel == Vector2.ZERO: st = 0.0; drift = 0.0; boosting = false; nitro = minf(2.0 * maxi(1, count("turbo")), nitro + dt * 0.22); return
	if freeze > 0: thr = 0; steer = 0; vel *= exp(-8 * dt)
	var f := fwd2(); var rt := Vector2(-f.y, f.x); var vf := vel.dot(f); var vs := vel.dot(rt)
	var vm := vmax(); var a := acc(); boosting = false
	if nit and count("turbo") and nitro > 0.05 and thr > 0: vm *= 1.45; a *= 2.6; nitro = maxf(0, nitro - dt); boosting = true
	else: nitro = minf(2.0 * maxi(1, count("turbo")), nitro + dt * 0.22)
	if thr > 0: vf += a * thr * (1.6 if vf < 0 else 1.0) * clampf(1.15 - vf / vm, -0.6, 1.0) * dt
	elif thr < 0: vf += a * thr * ((2.3 if s.news != "schnee" else 2.3 * News.BREMS) if vf > 0.5 else 0.8) * (1.0 if vf > -vm * 0.4 else 0.0) * dt
	else: vf = move_toward(vf, 0, (2.0 + absf(vf) * 0.35) * dt)
	# Driften lädt einen Schub: Leertaste halten und lenken, beim Loslassen schießt der Wagen nach vorn
	if hb and absf(vs) > 2.5 and vf > 5.0: drt = minf(2.0, drt + dt)
	elif drt > 0.0:
		if drt > 0.55 and thr > 0 and not hb: vf += 3.0 + 3.0 * drt; push = 0.55; s.ev(["schub", id])
		drt = 0.0
	push = maxf(0, push - dt); if push > 0: boosting = true
	var glatt: bool = s.news == "schnee"
	if hb: vf = move_toward(vf, 0, (3.5 if absf(steer) > 0.2 and thr > 0 else 8.0) * (News.BREMS if glatt else 1.0) * dt)
	st = move_toward(st, steer, dt * 7.5)
	var t: float = KIND[kind].turn
	yaw -= st * t * clampf(vf / 6.5, -1, 1) / (1.0 + absf(vf) * 0.022) * (1.7 if hb else 1.0) * dt
	f = fwd2(); rt = Vector2(-f.y, f.x); var nv := f * vf + rt * vs
	vf = nv.dot(f); vs = nv.dot(rt); var gr := 1.7 if hb else (3.2 if absf(vs) > 5.0 else 6.5)
	if glatt: gr *= News.GRIP
	vs *= exp(-gr * dt); vel = f * vf + rt * vs; drift = absf(vs)
	if vel.length() < 0.05: vel = Vector2.ZERO
	# schnelle Fahrt in Teilstrecken, sonst springt der Wagen über Zäune und Mauern
	var n := clampi(int(ceilf(vel.length() * dt / minf(hw * 0.7, 0.6))), 1, 8)
	for i in n: pos += vel3() * dt / n; pos.y = 0; _collide(s)
func _collide(s) -> void:
	_city(s)
	for o in s.vehs:
		if o == self or absf(o.pos.x - pos.x) > 9 or absf(o.pos.z - pos.z) > 9 or not o.solid(): continue
		if not _hit(o): continue
		var nn := _n; var ma: float = KIND[kind].m; var mb: float = KIND[o.kind].m; var w := 1.0 if o.dead else mb / (ma + mb)
		o.wake = 0.5; wake = 0.5
		pos += Vector3(nn.x, 0, nn.y) * _deep * w; var vn: float = (vel - o.vel).dot(nn)
		if vn < 0:
			vel -= nn * vn * 1.3 * w; yaw += clampf((_at - pos).cross(Vector3(nn.x, 0, nn.y)).y * -vn * 0.003, -0.06, 0.06)
			if s.owns_veh(o) and not o.dead: o.vel += nn * vn * 1.3 * (1.0 - w)
			if -vn > 4 and not o.dead: bump = 1.0; s.rammed(self, o, -vn, _at)
# Umriss des Wagens gegen die Kästen der Stadt
func _city(s) -> void:
	var C: City = s.city
	for go in 3:
		var hit := false; var m := mid(); var ha := half(); var reach := sqrt(ha * ha + hw * hw)
		for i in C._near(m, reach):
			if C.on[i] == 0 or C.y1[i] <= 0.35 or C.y0[i] >= 2.0: continue
			var dx := pos.x - C.bx[i]; var dz := pos.z - C.bz[i]; var far := reach + 0.9 + C.hx[i] + C.hz[i]
			if dx > far or dx < -far or dz > far or dz < -far: continue
			if not _sat(Vector3(C.bx[i], 0, C.bz[i]), C.hx[i], C.hz[i], Vector2(C.bs[i], C.bc[i])): continue
			hit = true; pos += Vector3(_n.x, 0, _n.y) * _deep; _bounce(s, go)
		# Rand der Insel
		for z: float in [hw - hl, hl - hw]:
			var c := to_world(Vector3(0, 0, z)); var l := sqrt(c.x * c.x + c.z * c.z); var over := l - (City.R - hw)
			if over > 0.0: _n = Vector2(-c.x, -c.z) / l; _at = c; hit = true; pos += Vector3(_n.x, 0, _n.y) * over; _deep = over; _bounce(s, go)
		if not hit: return
func _bounce(s, go: int) -> void:
	var vn := vel.dot(_n)
	if go < 2: yaw += clampf((_at - pos).cross(Vector3(_n.x, 0, _n.y)).y * _deep * 0.02, -0.05, 0.05)
	if vn < 0:
		vel -= _n * vn * 1.25
		if -vn > 7: bump = 1.0; s.crash(self, -vn, _at)
# Überschneidet sich mein Umriss mit einem anderen Rechteck? Ergebnis: _n (Richtung für mich), _deep (Tiefe), _at (Stelle)
var _n := Vector2.ZERO; var _deep := 0.0; var _at := Vector3.ZERO
func mid() -> Vector3: return pos + D.fwd(yaw) * (nose - tail) * 0.5
func half() -> float: return hl + (nose + tail) * 0.5
func _hit(o: Veh) -> bool: return _sat(o.mid(), o.hw, o.half(), o.fwd2(), o.hw * 0.36)
# B Mitte, bw und hb halbe Breite und Länge, fb Längsrichtung
# Die Ecken sind abgeschrägt (cut beim anderen), damit man an Laternen und Wagen abgleitet statt hängen zu bleiben
func _sat(B: Vector3, bw: float, hb: float, fb: Vector2, cut := 0.0) -> bool:
	var A := mid(); var d := Vector2(A.x - B.x, A.z - B.z); var ha := half(); var fa := fwd2(); var ra := Vector2(-fa.y, fa.x); var rb := Vector2(-fb.y, fb.x); var cc := absf(fa.dot(fb)); var ss := absf(fa.dot(rb))
	var t := d.dot(ra); var e := hw + bw * cc + hb * ss - absf(t)
	if e <= 0.0: return false
	_deep = e; _n = ra if t >= 0 else -ra
	t = d.dot(fa); e = ha + hb * cc + bw * ss - absf(t)
	if e <= 0.0: return false
	if e < _deep: _deep = e; _n = fa if t >= 0 else -fa
	t = d.dot(rb); e = bw + hw * cc + ha * ss - absf(t)
	if e <= 0.0: return false
	if e < _deep: _deep = e; _n = rb if t >= 0 else -rb
	t = d.dot(fb); e = hb + ha * cc + hw * ss - absf(t)
	if e <= 0.0: return false
	if e < _deep: _deep = e; _n = fb if t >= 0 else -fb
	for k in 4 if cut > 0.0 else 2:
		var ax := ((ra if k < 2 else rb) + (fa if k < 2 else fb) * (1.0 if k & 1 else -1.0)) * 0.70711
		e = -absf(d.dot(ax))
		if k < 2: e += (hw * 0.64 + ha) * 0.70711 + (minf(bw * absf(ax.dot(rb)) + hb * absf(ax.dot(fb)), (bw + hb - cut) * 0.70711) if cut > 0.0 else bw * absf(ax.dot(rb)) + hb * absf(ax.dot(fb)))
		else: e += (bw + hb - cut) * 0.70711 + hw * absf(ax.dot(ra)) + ha * absf(ax.dot(fa))
		if e <= 0.0: return false
		if e < _deep: _deep = e; _n = ax if d.dot(ax) >= 0 else -ax
	# Berührpunkt: Ecken, die im anderen Rechteck liegen
	var sum := Vector3.ZERO; var m := 0
	for k in 4:
		var sx := 1.0 if k & 1 else -1.0; var sz := 1.0 if k & 2 else -1.0
		var p := A + Vector3(ra.x, 0, ra.y) * hw * sx + Vector3(fa.x, 0, fa.y) * ha * sz; var q := Vector2(p.x - B.x, p.z - B.z)
		if absf(q.dot(rb)) <= bw and absf(q.dot(fb)) <= hb: sum += p; m += 1
		p = B + Vector3(rb.x, 0, rb.y) * bw * sx + Vector3(fb.x, 0, fb.y) * hb * sz; q = Vector2(p.x - A.x, p.z - A.z)
		if absf(q.dot(ra)) <= hw and absf(q.dot(fa)) <= ha: sum += p; m += 1
	_at = sum / m if m else (A + B) * 0.5; _at.y = 0; return true
func pack() -> Array: return [id, pos, yaw, vel, st, (1 if boosting else 0) | (2 if horn > 0 else 0) | (4 if drift > 2.5 else 0)]
