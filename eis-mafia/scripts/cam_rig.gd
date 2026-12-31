class_name CamRig
extends RefCounted
# Führt die Kamera um einen Blickpunkt herum, ohne dass sie irgendwo hineingerät: sofort heran, erst nach kurzer Pause langsam zurück.
# Alles, was der Kamera zu nah kommt (eigene Figur, Mitspieler, Deko auf dem eigenen Dach), wird durchscheinend.
const RAD := 0.22        # dicker als die nahe Bildebene (Ecken bei höchstens 0,11 m)
const NEAR := 0.05
var w := CamWelt.new(); var view: View
var dist := 4.0; var side := 0.0; var lift := 0.0; var hold := 0.0; var mp := -0.28; var _foc := Vector3.ZERO; var _yaw := 0.0; var _rate := 0.0; var _vel := Vector3.ZERO
var _faded := {}
var dach := -1            # Wagen, auf dem man steht: Eistüte und Kanone halten die Kamera dort nicht auf
func setup(v: View) -> void: view = v; _faded = {}; w.setup(v)
func ignore(id: int) -> void:
	var l: Array[RID] = []; l.assign(w.bodies(id) + w.deko(dach)); w.q.exclude = l
# foc Blickpunkt, b Blickrichtung, sd Versatz zur Seite, d gewünschter Abstand, own Wagen, der nicht im Weg ist, up so weit darf der Blickpunkt über den eigenen Wagen steigen
func orbit(foc: Vector3, b: Basis, sd: float, d: float, dt: float, snap: bool, own := -1, up := 0.0, ahead := 0.13) -> Vector3:
	var yaw := b.get_euler().y; snap = snap or foc.distance_squared_to(_foc) > 25.0; w.sync(foc); ignore(own)
	if snap: _rate = 0.0; _vel = Vector3.ZERO; hold = 0.0; lift = 0.0; dist = 99.0; side = sd
	else: var k := 1 - exp(-10 * dt); _rate = lerpf(_rate, wrapf(yaw - _yaw, -PI, PI) / maxf(dt, 0.001), k); _vel = _vel.lerp((foc - _foc) / maxf(dt, 0.001), k)
	_yaw = yaw; _foc = foc
	if up > 0.0:
		# Wand dicht hinter dem Wagen: über das Dach heben statt in den Wagen hinein
		var near := w.sweep(foc, b.z, d, RAD); lift = lerpf(lift, up * smoothstep(up * 2.4, up, near), 1.0 if snap else 1 - exp(-6 * dt)); foc.y += w.sweep(foc, Vector3.UP, lift, RAD)
	side = lerpf(side, sd, 1.0 if snap else 1 - exp(-10 * dt)); side = signf(side) * w.sweep(foc, b.x * signf(side), absf(side), RAD) if absf(side) > 0.001 else 0.0
	var o := foc + b.x * side; var td := reach(o, b, d); var want := td
	# kurz vorausschauen, damit die Kamera schon herankommt, bevor die Ecke da ist
	if not snap and ahead > 0.0 and (absf(_rate) > 0.02 or _vel.length_squared() > 0.5):
		var b2 := Basis(Vector3.UP, clampf(_rate * ahead, -0.6, 0.6)) * b; var mv := (_vel * ahead).limit_length(2.0); var ml := mv.length(); var o2 := foc + b2.x * side; if ml > 0.01: o2 += mv / ml * w.sweep(foc, mv / ml, ml, RAD)
		if w.free_at(o2, RAD, CamWelt.FEST): want = minf(td, maxf(0.6, reach(o2, b2, d)))
	hold = maxf(0.0, hold - dt)
	if want < dist - 0.02: dist = lerpf(dist, want, 1.0 if snap else 1 - exp(-13 * dt)); hold = 0.22
	elif hold <= 0.0: dist = lerpf(dist, want, 1 - exp(-4.5 * dt))
	if dist > td: dist = td; hold = 0.22
	elif dist < td - 0.01: dist = _thin(o, b, dist)
	return _at(o, b, dist)
# Weg der Kamera nach hinten: gerade, und wenn sie dabei den Boden erreicht, flach darüber weiter
func _ground(o: Vector3, b: Basis) -> float: return maxf(0.0, (o.y - RAD - 0.08) / -b.z.y) if b.z.y < -0.001 else 1e9
func _at(o: Vector3, b: Basis, d: float) -> Vector3: var g := _ground(o, b); return o + b.z * minf(d, g) + Vector3(b.z.x, 0, b.z.z) * maxf(0.0, d - g)
func reach(o: Vector3, b: Basis, d: float) -> float:
	var g := _ground(o, b)
	if g >= d: d = w.sweep(o, b.z, d, RAD)
	else:
		var f := w.sweep(o, b.z, g, RAD)
		if f >= g - 0.001: var fl := Vector3(b.z.x, 0, b.z.z); var fk := fl.length(); d = g + (w.sweep(o + b.z * g, fl / fk, (d - g) * fk, RAD) / fk if fk > 0.01 else 0.0)
		else: d = f
	return _thin(o, b, d)
# Laternen, Stämme und Bänke: nur nicht hineingeraten, notfalls ein Stück davor
func _thin(o: Vector3, b: Basis, d: float) -> float:
	if d > 0.0 and not w.free_at(_at(o, b, d), RAD, CamWelt.DUENN):
		for i in 24: d -= 0.15; if d <= 0.0 or w.free_at(_at(o, b, d), RAD, CamWelt.DUENN): break
	return maxf(0.0, d)
# Menü: aus so flachem Winkel wie möglich um den Wagen, in engen Straßen von weiter oben. Geprüft wird vom Punkt über dem Dach aus.
func menu(foc: Vector3, y: float, sd: float, d: float, dt: float, snap: bool, own: int) -> Transform3D:
	w.sync(foc); ignore(own); var h := foc + Vector3(0, 2.6, 0); var best := -1.05; var off := Vector3(sd, 0, d)
	for p in [-0.28, -0.45, -0.65, -0.85]:
		var v := foc + Basis.from_euler(Vector3(p, y + 0.08, 0)) * off - h; var l := v.length()
		if w.sweep(h, v / l, l, 0.8) > l - 0.01 and w.free_at(h + v, 0.6, CamWelt.DUENN): best = p; break
	mp = lerpf(mp, best, 1.0 if snap else 1 - exp(-1.2 * dt)); var b := Basis.from_euler(Vector3(mp, y, 0)); var v := foc + b * off - h; var l := v.length(); var td := w.sweep(h, v / l, l, 0.6)
	dist = td if snap else minf(td, lerpf(dist, td, 1 - exp(-2.0 * dt))); return Transform3D(b, h + v / l * dist)
# fester Ort: vom Blickpunkt aus so weit, wie es geht
func clamped(foc: Vector3, pos: Vector3, own := -1) -> Vector3:
	w.sync(foc); ignore(own); var v := pos - foc; var l := v.length(); if l < 0.01: return foc
	return foc + v / l * w.sweep(foc, v / l, l, RAD)
# Kopf im Wagen: vom freien Gang aus zur gewünschten Stelle, id = Wagen
func head(fr: Transform3D, eye: Vector3, id: int) -> Vector3:
	w.sync(fr * eye); ignore(-1); var g := Vector3(-0.03, 2.25, clampf(eye.z, -0.75, 2.95)) if eye.z > -0.9 else Vector3(-0.35, 2.4, -1.2); var v := eye - g; var l := v.length()
	return g + v / l * w.sweep(fr * g, fr.basis * v / l, l, 0.11, CamWelt.ALLES) if l > 0.001 else g

# ---- Durchscheinen
func _alpha(n: Node, a: float) -> void:
	# in den Schattendurchgang kommt die Figur weiter, nur das Bild wird durchsichtig
	if n is GeometryInstance3D: n.transparency = 1.0 - a
	for c in n.get_children(): _alpha(c, a)
func _fade(n: Node3D, a: float) -> void:
	# Waffen haben Glas und blenden nicht sauber aus, deshalb ganz weg
	if n is Puppet: n.gun.visible = a > 0.6
	if a >= 0.995:
		if _faded.has(n): _faded.erase(n); _alpha(n, 1.0)
		return
	_faded[n] = true; _alpha(n, a)
	if a < 0.02 and n is Puppet: n.visible = false
static func body_dist(p: Puppet, c: Vector3) -> float:
	var o := p.st.pos
	if p.st.dead: return maxf(0.0, c.distance_to(o + Vector3(0, 1.3 if p.st.held else 0.2, 0)) - 0.35)
	return c.distance_to(Vector3(o.x, clampf(c.y, o.y + 0.3, o.y + 1.65), o.z))
func fade(cam: Vector3, own: int, ego: bool, car: int) -> void:
	for i in view.pup.size(): var p: Puppet = view.pup[i]; if p.visible: _near(p, cam, 0.4 if i == own else 0.55, 0.85 if i == own else 1.05)
	for k in view.cu: if view.cu[k].p.visible: _near(view.cu[k].p, cam, 0.55, 1.05)
	for p in view.city.dealers: if p.visible: _near(p, cam, 0.55, 1.05)
	if car >= 0 and not ego:
		var v: VehView = view.vv[car]; var l: Array = v.parts.keys().filter(func(k): return k[0] in ["waffle", "cannon", "freezer"]).map(func(k): return v.parts[k]); if v.cone: l.append(v.cone)
		for n in l:
			var bb: AABB = (n as MeshInstance3D).get_aabb(); var q := (n as Node3D).global_transform.affine_inverse() * cam; _fade(n, smoothstep(0.25, 1.1, q.distance_to(q.clamp(bb.position, bb.end))))
func _near(p: Puppet, cam: Vector3, a: float, b: float) -> void:
	if p.st.pos.distance_squared_to(cam) < 9.0 or _faded.has(p): _fade(p, pow(smoothstep(a, b, body_dist(p, cam)), 2.0))
