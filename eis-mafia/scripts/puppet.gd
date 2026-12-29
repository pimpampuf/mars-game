class_name Puppet
extends Node3D
# Bewegt eine Figur. Alle Haltungen werden in jedem Bild berechnet: Schritte, Zielen, Rückstoß, Tragen, Rollen, Umfallen.
# Arme und Beine finden ihre Beugung selbst (zwei Knochen), Federn sorgen für Nachschwingen.
class S:                 # was die Figur gerade tut
	var pos := Vector3.ZERO; var yaw := 0.0; var pitch := 0.0; var vel := Vector3.ZERO; var grounded := true; var aim := false; var weapon := ""; var two := false
	var act := ""; var actp := 0.0; var carry := ""; var sit := ""; var steer := 0.0; var roll := 0.0; var climb := false; var dead := false; var fire := false; var held := false; var hurry := false; var scared := false; var truck := false
const HIP := 0.62
const UA := 0.3; const FA := 0.31; const TH := 0.27; const SH := 0.26
var kind := "chili"
var fat := 1.0
var st := S.new()
var body: Node3D; var torso: MeshInstance3D; var head: Node3D; var hat: Node3D; var gun: Node3D; var prop: Node3D
var ua: Array = []; var fa: Array = []; var th: Array = []; var sh: Array = []; var ft: Array = []; var hd: Array = []; var op: Array = []
var ph := 0.0; var t := 0.0; var v2 := Vector3.ZERO; var lean := Vector3.ZERO; var leanv := Vector3.ZERO; var sq := 0.0; var sqv := 0.0
var rec := 0.0; var recv := 0.0; var recup := 0.0; var swing := 1.0; var rel := 1.0; var reld := 1.0; var give := 1.0; var thro := 1.0; var pain := 0.0; var fall := 0.0; var up := 1.0; var hip := 0.0
var wasg := true; var vy := 0.0; var cur := ["", ""]; var bs := 0.0; var hatv := Vector3.ZERO; var hatp := Vector3.ZERO; var hatfly := false; var hatr := 0.0; var aimk := 0.0; var seed_ := 0.0; var h0 := [Vector3.ZERO, Vector3.ZERO]; var first := true
var stepcb: Callable
var all: Array = []

func setup(k: String, cols := []) -> void:
	kind = k; seed_ = randf() * 100; fat = {"cheese": 1.16, "ink": 0.92, "chili": 1.0, "atom": 1.0, "gold": 1.1, "uni": 0.94, "mint": 1.05, "soap": 0.98}.get(k, 0.95)
	body = Node3D.new(); add_child(body); var civ := k.begins_with("civ"); var p := "p_civ_" if civ else "p_%s_" % k
	torso = D.mi("p_%s_torso" % k, body); head = Node3D.new(); body.add_child(head); all = [torso, D.mi("p_%s_head" % k, head)]
	hat = Node3D.new(); head.add_child(hat)
	if not civ: all.append(D.mi("p_%s_hat" % k, hat))
	for i in 2:
		var s: String = "r" if i == 0 else "l"   # Index 0 = rechte Hand der Figur (+x)
		ua.append(D.mi(p + "uarm", body)); fa.append(D.mi(p + "farm", body)); th.append(D.mi(p + "thigh", self)); sh.append(D.mi(p + "shin", self)); ft.append(D.mi("p_foot", self))
		hd.append(D.mi(("p_civ_hand_" if civ else "p_hand_") + ("l" if i == 0 else "r"), body)); op.append(D.mi(("p_civ_hand_" if civ else "p_open_") + ("l" if i == 0 else "r"), body))
	for a in [ua, fa, th, sh, ft, hd, op]: all.append_array(a)
	gun = Node3D.new(); body.add_child(gun); prop = Node3D.new(); body.add_child(prop)
	if cols.size():
		for m in all: D.tint(m, cols)
func flash(x: float) -> void: for m in all: m.set_instance_shader_parameter("flash", x)
func on_shot(k: String) -> void: recv += {"pistol": 5.0, "shotgun": 13.0, "smg": 2.6, "rifle": 12.0, "launcher": 11.0}.get(k, 5.0); recup += {"pistol": 0.10, "shotgun": 0.3, "smg": 0.04, "rifle": 0.25, "launcher": 0.22}.get(k, 0.1); bs = 1.0
func on_melee() -> void: swing = 0.0
func on_reload(d: float) -> void: rel = 0.0; reld = d
func on_give() -> void: give = 0.0
func on_throw() -> void: thro = 0.0
func on_hit(push := Vector3.ZERO) -> void: pain = 1.0; leanv += Vector3(push.dot(D.fwd(st.yaw)), 0, 0) * -3.0 + Vector3(0, 0, push.dot(D.right(st.yaw))) * -3.0; sqv -= 1.6
func on_revive() -> void: up = 0.0; fall = 0.0; hatfly = false; hat.top_level = false; hat.transform = Transform3D.IDENTITY
func on_die(v: Vector3) -> void:
	fall = 0.0; up = 1.0
	if hat.get_child_count(): hatfly = true; var g := hat.global_transform; hat.top_level = true; hat.global_transform = g; hatv = v * 0.4 + Vector3(randf_range(-2, 2), 6.5, randf_range(-2, 2)); hatp = g.origin
func _spring(x: float, v: float, k: float, d: float, dt: float) -> Array: v += (-k * x - d * v) * dt; return [x + v * dt, v]
func _limb(a: Node3D, b: Node3D, s: Vector3, e: Vector3, l1: float, l2: float, pole: Vector3, mir := false) -> void:
	var d := e - s; var l := clampf(d.length(), 0.05, (l1 + l2) * 0.999); var n := d.normalized() if d.length() > 0.001 else Vector3.DOWN
	var c := clampf((l1 * l1 + l * l - l2 * l2) / (2 * l1 * l), -1, 1); var pp := (pole - n * pole.dot(n)); pp = pp.normalized() if pp.length() > 0.01 else Vector3.BACK
	var k := s + n * (l1 * c) + pp * (l1 * sqrt(1 - c * c)); _bone(a, s, k, pp); _bone(b, k, s + n * l, pp)
func _bone(m: Node3D, a: Vector3, b: Vector3, pole: Vector3) -> void:
	var y := (a - b).normalized(); var x := y.cross(pole).normalized() if absf(y.dot(pole)) < 0.99 else y.cross(Vector3.RIGHT).normalized(); m.transform = Transform3D(Basis(x, y, x.cross(y)), a)
static func e(a: float, b: float, x: float) -> float: x = clampf((x - a) / (b - a), 0, 1); return x * x * (3 - 2 * x)
func _show(w: String, p: String) -> void:
	if cur[0] != w:
		cur[0] = w; for q in gun.get_children(): q.queue_free()
		if w != "": D.mi("w_" + w, gun)
	if cur[1] != p:
		cur[1] = p; for q in prop.get_children(): q.queue_free()
		if p != "": D.mi(p, prop)

# Nah wird alles berechnet und alles wirft Schatten. Weiter weg fallen erst Schatten der kleinen Teile, dann die Hände weg.
var far_ := -1
func _far(l: int) -> void:
	far_ = l
	for m in all: m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if l == 0 or (l == 1 and (m == torso or m == all[1])) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if l >= 2: for i in 2: hd[i].visible = false; op[i].visible = false
func update(dt: float) -> void:
	dt = minf(dt, 0.05); t += dt; var s := st; global_position = s.pos
	var cam := get_viewport().get_camera_3d()
	if cam and not first:
		var d2 := cam.global_position.distance_squared_to(s.pos); var l := 0 if d2 < 784 else 1 if d2 < 2500 else 2
		if l != far_: _far(l)
		if d2 > 150 and not hatfly and not cam.is_position_in_frustum(s.pos + Vector3(0, 1, 0)):
			# Nicht im Bild: nur Zeiten und Schritte (Ton) weiterzählen, Haltung kommt beim nächsten Anblick von selbst
			var sp0 := Vector2(s.vel.x, s.vel.z).length(); var o_ := ph; ph += sp0 * dt / lerpf(0.75, 1.75, clampf(sp0 / 9.0, 0, 1)) * PI; rotation.y = s.yaw; vy = s.vel.y; wasg = s.grounded; bs = 0
			swing = 1.0; rel = minf(1, rel + dt / reld); give = 1.0; thro = 1.0; pain = 0.0; up = minf(1, up + dt / 0.75); fall = minf(1, fall + dt / 0.55) if s.dead else 0.0
			if s.grounded and sp0 > 0.8 and stepcb.is_valid() and floorf(o_ / PI) != floorf(ph / PI): stepcb.call(self, clampf((sp0 - 3.5) / 4.0, 0, 1))
			return
	# ---- geglättete Größen
	var plat := s.vel; v2 = v2.lerp(plat, 1 - exp(-14 * dt)); var loc := Vector3(v2.x, 0, v2.z).rotated(Vector3.UP, -s.yaw); var sp := loc.length()
	if first: first = false; hip = s.yaw; rotation.y = s.yaw
	rotation.y = lerp_angle(rotation.y, s.yaw, 1 - exp(-22 * dt))
	var tl := Vector3(clampf(loc.z * 0.035, -0.35, 0.22), 0, clampf(-loc.x * 0.03, -0.2, 0.2)) if s.sit == "" else Vector3.ZERO
	leanv += ((tl - lean) * 120 - leanv * 15) * dt; lean += leanv * dt
	var r := _spring(rec, recv, 260, 22, dt); rec = r[0]; recv = r[1]; recup = lerpf(recup, 0, 1 - exp(-9 * dt))
	if s.grounded and not wasg: sqv -= clampf(absf(vy) * 0.75, 1.5, 6.0)
	if not s.grounded and wasg and s.vel.y > 2: sqv += 3.0
	wasg = s.grounded; vy = s.vel.y
	r = _spring(sq, sqv, 190, 13, dt); sq = clampf(r[0], -0.4, 0.35); sqv = r[1]
	swing = minf(1, swing + dt / 0.42); rel = minf(1, rel + dt / reld); give = minf(1, give + dt / 0.6); thro = minf(1, thro + dt / 0.45); pain = maxf(0, pain - dt * 3.5); up = minf(1, up + dt / 0.75); bs = maxf(0, bs - dt * 1.4)
	fall = minf(1, fall + dt / 0.55) if s.dead else 0.0
	if hatfly:
		hatv.y -= 14 * dt; hatp += hatv * dt; hatr += dt * 9
		if hatp.y < 0.05: hatp.y = 0.05; hatv *= 0.0; hatr = 0
		hat.global_transform = Transform3D(Basis(Vector3(1, 0.3, 0).normalized(), hatr), hatp)
	aimk = lerpf(aimk, 1.0 if (s.aim or s.fire or bs > 0.25) else 0.0, 1 - exp(-13 * dt))
	# ---- Beine
	var moving := clampf(sp / 1.6, 0, 1); var run := clampf((sp - 3.5) / 4.0, 0, 1); var stride := lerpf(0.75, 1.75, clampf(sp / 9.0, 0, 1))
	var op_ := ph; ph += sp * dt / stride * PI
	if s.grounded and moving > 0.5 and stepcb.is_valid() and floorf(op_ / PI) != floorf(ph / PI): stepcb.call(self, run)
	var dir := loc.normalized() if sp > 0.05 else Vector3.FORWARD; var hy := HIP + sq * 0.35; var bob := (absf(sin(ph)) * lerpf(0.05, 0.12, run) - 0.05 * run) * moving
	var bp := Vector3(0, hy + bob, 0); var brot := Vector3(lean.x, 0, lean.z); var feet := [Vector3.ZERO, Vector3.ZERO]; var frot := [0.0, 0.0]; var fyaw := 0.0
	for i in 2:
		var sx := 1.0 if i == 0 else -1.0; var a := ph + (0.0 if i == 0 else PI); var f := Vector3(sx * 0.17, 0.1, 0.0)
		f += dir * (cos(a) * stride * 0.36 * moving); f.y += maxf(0, sin(a)) * lerpf(0.16, 0.34, run) * moving; frot[i] = (-0.5 * maxf(0, sin(a + 0.9)) + 0.35 * maxf(0, cos(a)) * (1.0 if sin(a) > 0 else 0.0)) * moving * (1.0 if loc.z <= 0.5 else -0.6)
		if moving < 0.05: f += Vector3(sx * 0.03, 0, -0.03 if i == 0 else 0.06)
		feet[i] = f
	brot.y = sin(ph) * 0.16 * moving; brot.z += cos(ph) * 0.05 * moving
	if not s.grounded and s.sit == "" and not s.dead and not s.climb:
		var k := clampf(s.vel.y / 7.0, -1, 1)
		for i in 2: var sx := 1.0 if i == 0 else -1.0; feet[i] = Vector3(sx * 0.2, 0.32 + 0.12 * k + (0.14 if i == 0 else 0.0), -0.24 if i == 0 else 0.26); frot[i] = -0.5
		brot.x += -0.12 * k; bp.y = HIP + 0.05
	var breath := sin(t * 2.1 + seed_) * 0.012 * (1 - moving); bp.y += breath
	# ---- Hände: Grundhaltung mit Armschwung
	var H := [Vector3(0.42 * fat, 0.12, -0.05), Vector3(-0.42 * fat, 0.12, -0.05)]; var pole := [Vector3(0.7, -0.4, 0.8), Vector3(-0.7, -0.4, 0.8)]; var hrot := [Basis.IDENTITY, Basis.IDENTITY]; var open := [false, false]; var hx := Vector3(clampf(s.pitch, -0.7, 0.7), 0, 0); var pr := ""; var ps := Vector3.ZERO; var prb := Basis.IDENTITY; var showgun := s.weapon != ""
	for i in 2:
		var sx := 1.0 if i == 0 else -1.0; var a := cos(ph + (PI if i == 0 else 0.0)) * moving
		H[i] += Vector3(-sx * 0.05 * absf(a), absf(a) * lerpf(0.05, 0.22, run) + 0.1 * run, -a * lerpf(0.2, 0.36, run)); hrot[i] = Basis.from_euler(Vector3(0.2 - a * 0.5, 0, 0))
		H[i].y += sin(t * 2.1 + seed_ + 0.5) * 0.015
	if not s.grounded and s.sit == "" and not s.climb:
		var fl := clampf(-s.vel.y / 8.0, 0, 1)
		for i in 2: var sx := 1.0 if i == 0 else -1.0; H[i] = Vector3(sx * 0.62, 0.62 + sin(t * 17 + i * 2.0) * 0.16 * fl, -0.12 + cos(t * 17 + i * 2.0) * 0.16 * fl); open[i] = true
	var gunb := Basis.IDENTITY; var gunp := Vector3.ZERO
	if showgun and s.carry == "" and s.act == "" and not s.climb:
		var pit := clampf(s.pitch, -1.1, 1.1) + recup; var rb := Basis.from_euler(Vector3(pit, 0, 0) - Vector3(brot.x, 0, 0)); var low := 1.0 - aimk; var two := s.two
		var g := (Vector3(0.2, 0.44, -0.36) if two else Vector3(0.24, 0.6, -0.56)); g = Vector3(0, 0.5, 0) + rb * (g - Vector3(0, 0.5, 0)); g += rb * Vector3(0, 0, 1) * rec * (0.7 if two else 1.0)
		var idle := Vector3(0.24, 0.26 + bob * 0.4, -0.38) if two else Vector3(0.42 * fat, 0.2 + bob * 0.4, -0.25); var ib := Basis.from_euler(Vector3(-0.35, 0.75, 0) if two else Vector3(-0.55 - sin(ph) * 0.15 * moving, 0.0, 0)); var run2 := run * low
		if two: ib = ib.slerp(Basis.from_euler(Vector3(0.5, 0.9, 0)), run2); idle.y += 0.12 * run2
		gunp = idle.lerp(g, aimk); gunb = ib.slerp(rb, aimk); brot.y += (-0.32 if two else -0.42) * aimk; gunp = gunp.rotated(Vector3.UP, 0.32 * aimk if two else 0.42 * aimk); gunb = Basis(Vector3.UP, 0.32 * aimk if two else 0.42 * aimk) * gunb
		H[0] = gunp + gunb * Vector3(0.0, -0.1, 0.03); hrot[0] = gunb; pole[0] = Vector3(0.9, -0.7, 0.4)
		if two: H[1] = gunp + gunb * Vector3(-0.02, -0.04, -0.36); hrot[1] = gunb * Basis(Vector3.BACK, -0.6); pole[1] = Vector3(-0.8, -0.8, 0.0)
		elif aimk > 0.4: H[1] = H[1].lerp(gunp + gunb * Vector3(-0.06, -0.13, 0.03), e(0.4, 1, aimk) if s.aim else 0.0)
		if rel < 1:
			var q := sin(rel * PI); gunb = gunb * Basis.from_euler(Vector3(0.5 * q, 0.25 * q, 0.7 * q)); gunp += Vector3(0, -0.06 * q, 0.05 * q); H[0] = gunp + gunb * Vector3(0, -0.1, 0.03); hrot[0] = gunb
			var k := e(0.1, 0.35, rel) - e(0.65, 0.85, rel); H[1] = H[1].lerp(Vector3(-0.32, -0.05, -0.1), k); var tap := maxf(0, sin((rel - 0.7) * 40)) * e(0.7, 0.75, rel) * (1 - e(0.92, 1, rel)); H[1] = H[1].lerp(gunp + gunb * Vector3(0, -0.2, -0.08 - 0.05 * tap), e(0.55, 0.72, rel) * (1 - e(0.93, 1, rel)) if not two else 0.4 * k)
	# ---- Nahkampf: weit ausholen, durchziehen
	if swing < 1 and s.sit == "":
		showgun = false; var k := e(0, 0.28, swing); var h := e(0.28, 0.55, swing); var o := e(0.7, 1, swing); var a := lerpf(-1.9 * k, 1.5, h); a = lerpf(a, 0, o)
		brot.y += -a * 0.55; brot.x -= 0.2 * h * (1 - o); H[0] = Vector3(0.05, 0.62 + 0.25 * k - 0.45 * h, 0) + Vector3(-sin(a), 0.1, -cos(a)) * 0.6; hrot[0] = Basis.from_euler(Vector3(0.9 * k - 1.2 * h, a, 0)); pr = "w_scoop"; ps = H[0]; prb = hrot[0]; H[1] = Vector3(-0.55, 0.4, 0.1); sq = minf(sq, 0.05)
	if thro < 1: showgun = false; var k := e(0, 0.35, thro); var h := e(0.35, 0.6, thro); H[0] = Vector3(0.4, 0.75 + 0.35 * k - 0.4 * h, 0.35 * k - 0.95 * h); brot.y += 0.5 * k - 1.0 * h; brot.x -= 0.25 * h; if thro < 0.4: pr = "w_bomb"; ps = H[0] + Vector3(0, 0.05, 0)
	# ---- Tragen
	if s.carry != "":
		showgun = false; brot.x += 0.12
		if s.carry == "corpse": H = [Vector3(0.3, 0.55, -0.42), Vector3(-0.42, 0.72, -0.42)]; pole = [Vector3(1, -0.6, 0), Vector3(-1, -0.4, 0)]; brot.x -= 0.22
		else: H = [Vector3(0.3, 0.16, -0.5), Vector3(-0.3, 0.16, -0.5)]; pr = "i_tub_" + s.carry; ps = Vector3(0, 0.1 + bob * 0.5, -0.62); prb = Basis(Vector3.FORWARD, sin(ph) * 0.07 * moving); hrot = [Basis(Vector3.UP, 0.6), Basis(Vector3.UP, -0.6)]
	# ---- Handlungen
	var kneel := 0.0; var a_ := s.act
	if a_ != "": showgun = false
	match a_:
		"revive":
			kneel = e(0, 0.06, s.actp); var c := fposmod(t * 0.9, 1.0); var last := s.actp > 0.9
			if last: c = e(0.9, 0.96, s.actp)
			var hi := e(0.0, 0.45, c) - e(0.55, 0.66, c); pr = "i_syringe"; H[0] = Vector3(0.12, 0.25 + 0.75 * hi, -0.52 - 0.08 * (1 - hi)); hrot[0] = Basis.from_euler(Vector3(-0.2 + 0.6 * hi, 0, 0)); ps = H[0]; prb = Basis(Vector3.RIGHT, PI); H[1] = Vector3(-0.2, 0.02, -0.55); brot.x -= 0.35 * (1 - hi) + 0.1; open[1] = true
		"defi":
			kneel = 1.0; var c := fposmod(t * 1.1, 1.0); var hit := e(0.6, 0.7, c); H = [Vector3(0.2, 0.35 - 0.35 * hit, -0.55), Vector3(-0.2, 0.35 - 0.35 * hit, -0.55)]; pr = "i_defi"; ps = Vector3(0.0, 0.32 - 0.35 * hit, -0.6); brot.x -= 0.3
		"pills": var c := e(0, 0.3, s.actp) - e(0.75, 1, s.actp); H[0] = Vector3(0.12, 0.35 + 0.52 * c, -0.42); pr = "i_pills"; ps = H[0] + Vector3(-0.02, 0.08, -0.03); prb = Basis(Vector3.RIGHT, 1.9 * c); hx.x += 0.55 * c; H[1].y += 0.1
		"medkit": kneel = 0.8; pr = "i_medkit"; ps = Vector3(-0.35, -0.32, -0.45); var w := t * 7; H[0] = Vector3(0.12 + 0.13 * cos(w), 0.28 + 0.13 * sin(w), -0.42); H[1] = Vector3(-0.2, 0.25, -0.4); hx.x -= 0.4
		"repair", "break": var c := fposmod(t * 1.9, 1.0); var hi := e(0, 0.5, c) - e(0.5, 0.68, c); H[0] = Vector3(0.15, 0.3 + 0.6 * hi, -0.4 - 0.22 * (1 - hi)); hrot[0] = Basis.from_euler(Vector3(1.0 * hi, 0, 0)); H[1] = Vector3(-0.25, 0.4, -0.55); pr = "w_scoop"; ps = H[0]; prb = hrot[0]; brot.x -= 0.22 * (1 - hi); brot.y += 0.25 * hi; sq -= 0.06 * (1 - hi) * dt * 10
		"loot", "take", "grab", "store", "loadtub", "loadcorpse", "robtub", "raid", "coolbuy", "safesig": var w := t * 11; brot.x -= 0.55; H = [Vector3(0.2, 0.02 + 0.13 * sin(w), -0.55 + 0.08 * cos(w)), Vector3(-0.2, 0.02 + 0.13 * sin(w + 2.4), -0.55 + 0.08 * cos(w + 2.4))]; bp.y -= 0.08; hx.x -= 0.2
		"steal", "kick", "enter": var c := sin(t * 14); H = [Vector3(0.2, 0.55 + 0.06 * c, -0.62), Vector3(-0.2, 0.55 - 0.06 * c, -0.62)]; brot.z += 0.08 * c; brot.x -= 0.15
	if kneel > 0: bp.y = lerpf(bp.y, 0.36, kneel); feet = [Vector3(0.2, 0.1, -0.24), Vector3(-0.18, 0.12, 0.38)]; frot = [0.0, -1.1]
	# ---- Sitzen und Stehen im Wagen
	if s.sit == "drive": showgun = false; bp.y = 0.42; brot = Vector3(0.12, 0, -s.steer * 0.12 + lean.z); feet = [Vector3(0.17, 0.12, -0.5), Vector3(-0.17, 0.12, -0.5)]; var q := s.steer * 0.9; var hc := Vector3(0, 0.74, -0.56) if s.truck else Vector3(0, 0.42, -0.5); H = [hc + Vector3(cos(q) * 0.2, -sin(q) * 0.17, 0), hc + Vector3(-cos(q) * 0.2, sin(q) * 0.17, 0)]; hx.x = 0; frot = [0.4, 0.4]
	elif s.sit == "ride": bp.y = 0.42; feet = [Vector3(0.17, 0.12, -0.45), Vector3(-0.17, 0.12, -0.45)]; frot = [0.4, 0.4]
	elif s.sit == "serve":
		showgun = false; var w := t * 3; H = [Vector3(0.24, 0.34 + 0.02 * sin(w), -0.45), Vector3(-0.24, 0.34 + 0.02 * cos(w), -0.45)]; hx.x = -0.1
		if give < 1: var k := e(0, 0.3, give) - e(0.7, 1, give); H[0] = H[0].lerp(Vector3(0.08, 0.5, -0.78), k); brot.x -= 0.25 * k; if ice: ice.visible = true; ice.transform = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 1.1), H[0] + Vector3(0, 0.02, -0.02))
		elif ice: ice.visible = false
	elif s.sit == "gun": showgun = false; H = [Vector3(0.12, 0.42, -0.5), Vector3(-0.12, 0.42, -0.5)]; brot.x += rec * 1.2; feet = [Vector3(0.28, 0.1, 0.1), Vector3(-0.28, 0.1, -0.1)]
	if s.climb: H = [Vector3(0.28, 1.05, -0.35), Vector3(-0.28, 0.9 + 0.1 * sin(t * 20), -0.35)]; feet = [Vector3(0.2, 0.35 + 0.15 * sin(t * 18), -0.2), Vector3(-0.2, 0.35 - 0.15 * sin(t * 18), -0.2)]; brot.x -= 0.25
	if s.scared: H = [Vector3(0.4, 0.98 + 0.12 * sin(t * 19), -0.05), Vector3(-0.4, 0.98 + 0.12 * cos(t * 21), -0.05)]; open = [true, true]; showgun = false
	if mood != "" and not s.scared and not s.dead: var mo := _mood(H, open, feet, dt); bp.y += mo[0]; brot += mo[1]; hx += mo[2]; showgun = false
	brot.x += pain * 0.22 * sin(pain * 9); brot.z += pain * 0.1
	# ---- Rolle, Umfallen, Aufspringen
	var whole := Transform3D.IDENTITY
	if s.roll > 0:
		var q := 1.0 - s.roll / 0.5; var ax := Vector3(loc.z, 0, -loc.x).normalized() if sp > 0.5 else Vector3.LEFT; whole = Transform3D(Basis(ax, q * TAU), Vector3(0, 0.55, 0)) * Transform3D(Basis.IDENTITY, Vector3(0, -0.62, 0)); bp.y = 0.5; brot = Vector3(-0.8, 0, 0); hx.x = -0.7; showgun = false
		feet = [Vector3(0.18, 0.28, -0.2), Vector3(-0.18, 0.28, -0.2)]; H = [Vector3(0.22, 0.1, -0.42), Vector3(-0.22, 0.1, -0.42)]
	if s.dead:
		showgun = false; var k := e(0, 0.75, fall); var b := sin(clampf((fall - 0.7) / 0.3, 0, 1) * PI) * 0.07; whole = Transform3D(Basis(Vector3.RIGHT, k * PI / 2), Vector3(0, 0.36 * k + b + sin(k * PI) * 0.25, 0.3 * k)); bp.y = HIP; brot = Vector3.ZERO; hx = Vector3(0.2, sin(seed_) * 0.5, 0)
		feet = [Vector3(0.28, 0.12 + 0.1 * sin(k * PI), 0.0), Vector3(-0.24, 0.14, -0.1 * k)]; H = [Vector3(0.62, 0.55, 0.05), Vector3(-0.6, 0.62, 0.05)]; open = [true, true]; frot = [-0.6, -0.4]
		if s.held: whole = Transform3D(Basis(Vector3.UP, PI + 0.12) * Basis(Vector3.RIGHT, -PI / 2 - 0.22), Vector3(-0.52, 1.42, -0.72)); H = [Vector3(0.35, 1.0, -0.2), Vector3(-0.35, 1.0, -0.2)]
	elif up < 1:
		var k := 1.0 - e(0, 0.45, up); var j := sin(clampf(up / 0.8, 0, 1) * PI); whole = Transform3D(Basis(Vector3.RIGHT, k * PI / 2), Vector3(0, 0.36 * k + j * 0.75, 0)); H = [Vector3(0.45, 0.6 + 0.5 * j, -0.1), Vector3(-0.45, 0.6 + 0.5 * j, -0.1)]; open = [true, true]; showgun = up > 0.8
	# ---- Zusammensetzen
	var sc := Vector3(1.0 - sq * 0.55, 1.0 + sq, 1.0 - sq * 0.55); body.transform = whole * Transform3D(Basis.from_euler(brot).scaled_local(sc), bp)
	_show(s.weapon if showgun else "", pr); gun.transform = Transform3D(gunb, gunp); prop.transform = Transform3D(prb, ps)
	head.transform = Transform3D(Basis.from_euler(Vector3(hx.x * 0.75 - brot.x * 0.8, hx.y - brot.y * 0.75, sin(t * 1.3 + seed_) * 0.02 - lean.z * 0.5)), Vector3(0, 0.78 + sq * 0.12, 0.03)); if not hatfly: hat.position.y = maxf(0, sqv * 0.012 if sqv > 0 else 0.0) + maxf(0, -vy) * 0.008 * (0.0 if s.grounded else 1.0)
	var hk := 1 - exp(-(38.0 if aimk > 0.5 else 24.0) * dt)
	for i in 2:
		var sx := 1.0 if i == 0 else -1.0; h0[i] = h0[i].lerp(H[i], hk); if gun.get_child_count() and (i == 0 or s.two) and rel >= 1: h0[i] = H[i]
		var shd := Vector3(sx * 0.27 * fat, 0.55, 0); var hp: Vector3 = h0[i]; var dd := hp - shd
		if dd.length() > 0.66: hp = shd + dd.normalized() * 0.66
		if i == 0 and ice and ice.visible and s.sit == "": ice.transform = Transform3D(Basis.from_euler(Vector3(0.15, 0, 0)).scaled(Vector3.ONE * 1.25), hp + Vector3(-0.01, 0.0, -0.05))
		_limb(ua[i], fa[i], shd, hp, UA, FA, pole[i]); var h: Node3D = op[i] if open[i] else hd[i]; hd[i].visible = far_ < 2 and not open[i]; op[i].visible = far_ < 2 and open[i]
		var bb: Basis = hrot[i]; h.transform = Transform3D(bb if not open[i] else (fa[i].transform.basis as Basis).orthonormalized(), hp)
		# Beine hängen an der Hüfte des Körpers
		var hipp: Vector3 = body.transform * Vector3(sx * 0.16, 0.02, 0); var fp: Vector3 = whole * feet[i]; var fd := fp - hipp
		if fd.length() > TH + SH: fp = hipp + fd.normalized() * (TH + SH)
		_limb(th[i], sh[i], hipp, fp, TH, SH, whole.basis * Vector3(sx * 0.25, 0.1, -1)); ft[i].transform = Transform3D(whole.basis * Basis.from_euler(Vector3(frot[i], -sx * 0.18 + (0.0), 0)), fp)
var ice: Eis = null; var mood := ""; var moodt := 0.0; var hurryk := 0.0      # Kunden: Eis in der Hand, Laune
func set_mood(m: String) -> void: if mood != m: mood = m; moodt = 0.0
# Kunden am Eiswagen: warten, nehmen und schlecken, schimpfen. Gibt [Körper hoch, Körper drehen, Kopf] zurück
func _mood(H: Array, open: Array, feet: Array, dt: float) -> Array:
	moodt += dt; var up_ := 0.0; var rot := Vector3.ZERO; var hd_ := Vector3.ZERO; var m := moodt
	match mood:
		"warten":
			var im := clampf((hurryk - 0.45) / 0.4, 0, 1); feet[0].y += maxf(0, sin(t * 13)) * 0.09 * im; hd_ = Vector3(0.12, sin(t * 1.3) * 0.25 + sin(t * 5) * 0.12 * im, 0)
			if im > 0.3: H[0] = Vector3(0.3, 0.72 + 0.07 * sin(t * 11), -0.36); open[0] = true
		"eilig": up_ = absf(sin(t * 11)) * 0.07; for i in 2: feet[i].y += maxf(0, sin(t * 11 + i * PI)) * 0.16
		"nimmt":
			# erst greifen, dann schlecken und wippen
			var g := e(0, 0.16, m) * (1 - e(0.34, 0.6, m)); var l := maxf(0, m - 0.5); H[0] = Vector3(0.12, 0.56 + 0.05 * sin(l * 8), -0.42).lerp(Vector3(0.02, 0.8, -0.62), g); hd_ = Vector3(0.12 * g - (0.16 + 0.12 * sin(l * 8)) * (1 - g), 0, 0.08 * sin(l * 4)); up_ = absf(sin(l * 8)) * 0.045
			if m > 0.5 and m < 1.5: H[1] = Vector3(-0.42, 1.0 + 0.08 * sin(m * 22), -0.1); open[1] = true
		"schlingt": H[0] = Vector3(0.08, 0.66, -0.42 + 0.04 * sin(m * 30)); hd_ = Vector3(0.1 * sin(m * 30), 0, 0); up_ = 0.03 * absf(sin(m * 30))
		"sauer": H[0] = Vector3(0.36, 0.95 + 0.12 * sin(m * 20), -0.28); H[1] = Vector3(-0.4, 0.14, 0.06); rot = Vector3(-0.1, 0, 0); hd_ = Vector3(0, 0.4 * sin(m * 11), 0); if m < 0.8: feet[1].y += maxf(0, sin(m * 24)) * 0.14
		"traurig": rot = Vector3(-0.2, 0, 0); hd_ = Vector3(-0.45, 0.2 * sin(m * 6), 0)
	return [up_, rot, hd_]
# Eis zeigen oder wegnehmen (cupp -1)
func hold_ice(cupp: int, f := "", k := 1.0, spr := false) -> void:
	if ice == null:
		if cupp < 0: return
		ice = Eis.new(); body.add_child(ice)
	ice.put(cupp, f, k, spr)
