class_name Puppet
extends Node3D
# Bewegt eine Figur. Alle Haltungen werden in jedem Bild berechnet: Schritte, Zielen, Rückstoß, Tragen, Rollen, Umfallen.
# Arme und Beine finden ihre Beugung selbst (zwei Knochen), Federn sorgen für Nachschwingen.
class S:                 # was die Figur gerade tut
	var pos := Vector3.ZERO; var yaw := 0.0; var pitch := 0.0; var vel := Vector3.ZERO; var grounded := true; var aim := false; var weapon := ""; var two := false
	var act := ""; var actp := 0.0; var carry := ""; var sit := ""; var steer := 0.0; var roll := 0.0; var climb := false; var dead := false; var fire := false; var held := false; var hurry := false; var scared := false; var truck := false; var duck := false; var ch := 1.2; var item := ""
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

var gast := []; var ding2: Array = []; var boden: Node3D
# Kunden: g kommt aus D.gast()
func setup_kunde(g: Array) -> void:
	var f: Dictionary = D.figs()[g[1]]; var fk: Dictionary = D.figs()[g[2]]; kind = g[0]; gast = g; seed_ = randf() * 100; fat = 1.75 if f.fat else 0.95; scale = Vector3.ONE * (0.92 if f.klein < 1 else 1.0)
	body = Node3D.new(); add_child(body); torso = D.mi(f.torso, body); head = Node3D.new(); body.add_child(head); all = [torso, D.mi(fk.head, head)]; hat = Node3D.new(); head.add_child(hat)
	for i in 2:
		var h := "l" if i == 0 else "r"; ua.append(D.mi(f.uarm, body)); fa.append(D.mi(f.farm, body)); th.append(D.mi(f.thigh, self)); sh.append(D.mi(f.shin, self)); ft.append(D.mi(f.foot, self)); hd.append(D.mi(f["hand_" + h], body)); op.append(D.mi(f["open_" + h], body))
	for a in [ua, fa, th, sh, ft, hd, op]: all.append_array(a)
	if f.has("ding"): all.append(D.mi(f.ding, hd[1])); all.append(D.mi(f.ding, op[1]))
	if f.has("ding2"): ding2 = [D.mi(f.ding2, hd[0]), D.mi(f.ding2, op[0])]; all.append_array(ding2)
	if f.has("boden"): boden = D.mi(f.boden, self); all.append(boden)
	gun = Node3D.new(); body.add_child(gun); prop = Node3D.new(); body.add_child(prop)
func setup(k: String, cols := []) -> void:
	kind = k; seed_ = randf() * 100; fat = {"cheese": 1.16, "ink": 0.92, "chili": 1.0, "atom": 1.0, "gold": 1.1, "uni": 0.94, "mint": 1.05, "soap": 0.98}.get(k, 0.95)
	body = Node3D.new(); add_child(body); var p := "p_%s_" % k
	torso = D.mi(p + "torso", body); head = Node3D.new(); body.add_child(head); all = [torso, D.mi(p + "head", head)]
	hat = Node3D.new(); head.add_child(hat); all.append(D.mi(p + "hat", hat))
	for i in 2:
		var h := "l" if i == 0 else "r"   # Index 0 = rechte Hand der Figur (+x)
		ua.append(D.mi(p + "uarm", body)); fa.append(D.mi(p + "farm", body)); th.append(D.mi(p + "thigh", self)); sh.append(D.mi(p + "shin", self)); ft.append(D.mi("p_foot", self)); hd.append(D.mi("p_hand_" + h, body)); op.append(D.mi("p_open_" + h, body))
	for a in [ua, fa, th, sh, ft, hd, op]: all.append_array(a)
	gun = Node3D.new(); body.add_child(gun); prop = Node3D.new(); body.add_child(prop)
	if cols.size():
		for m in all: D.tint(m, cols)
func flash(x: float) -> void: for m in all: m.set_instance_shader_parameter("flash", x)
func on_shot(k: String) -> void: recv += {"pistol": 8.0, "shotgun": 17.0, "smg": 3.6, "rifle": 15.0, "launcher": 14.0}.get(k, 5.0); leanv.x += {"pistol": 0.9, "shotgun": 3.2, "smg": 0.3, "rifle": 2.6, "launcher": 2.6}.get(k, 0.9); recup += {"pistol": 0.2, "shotgun": 0.42, "smg": 0.07, "rifle": 0.34, "launcher": 0.3}.get(k, 0.1); bs = 1.0
func on_melee() -> void: swing = 0.0
func on_reload(d: float) -> void: rel = 0.0; reld = d
func on_give() -> void: give = 0.0
func on_throw(m := "w_bomb") -> void: thro = 0.0; thm = m
var thm := "w_bomb"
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
		if p.begins_with("nl:"): var q := p.split(":"); Nachladen.build(q[1], int(q[2]), prop)
		elif p != "": D.mi(p, prop)

# Nah wird alles berechnet und alles wirft Schatten. Weiter weg fallen erst Schatten der kleinen Teile, dann die Hände weg.
var far_ := -1; var rt_ := 0.0
# ---- Grundhaltung aus der Vorlage, mit mehr Schwung (Stil C)
var gp_: Gang.P; var gkey := ""; var gold: Gang.P; var gk := 1.0; var skid := 0.0; var spo := 0.0; var clt := 0.0; var clh := 0.0; var relo := 1.0; var cly := 0.0; var hs := 0.0; var hsv := 0.0; var duckk := 0.0
func _gait(loc: Vector3, sp: float, run: float, dt: float) -> Gang.P:
	var q := ph / TAU; var key := "air" if not st.grounded else ("duck" if st.duck else "aim" if st.aim or aimk > 0.5 else "go") + ("1" if sp > 0.6 else "0"); var p: Gang.P
	match key:
		"air": p = Gang.pose("Jump_Idle", t)
		"duck0": p = Gang.pose("Crouching", t / 1.6)
		"duck1": p = Gang.pose("Sneaking", q if loc.z <= 0.3 * sp else -q)
		"aim0": p = Gang.pose("Ranged_1H_Aiming", t / 1.4)
		"go0": p = Gang.pose("Idle_A", t / 1.6 + seed_)
		_:
			var fw := -loc.z / sp; var rt := loc.x / sp
			if fw < -0.35: p = Gang.pose("Walking_Backwards", q)
			else: p = Gang.pose("Walking_A", q); p.mix(Gang.pose("Running_A", q), clampf((sp - 2.5) / 2.5, 0, 1))
			if absf(rt) > 0.3: p.mix(Gang.pose("Running_Strafe_Right" if rt > 0 else "Running_Strafe_Left", q), smoothstep(0.3, 0.9, absf(rt)))
	if key != gkey: gkey = key; gold = gp_; gk = 0.0
	gk = minf(1, gk + dt / 0.11)
	if gold and gk < 1: p.mix(gold, 1.0 - e(0, 1, gk))
	gp_ = p; return p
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
	if s.grounded and not wasg: sqv -= clampf(absf(vy) * 0.8, 1.8, 6.5)
	if not s.grounded and wasg and s.vel.y > 2: sqv += 3.8
	wasg = s.grounded; vy = s.vel.y
	r = _spring(sq, sqv, 190, 13, dt); sq = clampf(r[0], -0.4, 0.35); sqv = r[1]
	swing = minf(1, swing + dt / 0.42); rel = minf(1, rel + dt / reld); give = minf(1, give + dt / 0.6); thro = minf(1, thro + dt / 0.45); pain = maxf(0, pain - dt * 3.5); up = minf(1, up + dt / 0.75); bs = maxf(0, bs - dt * 1.4)
	fall = minf(1, fall + dt / 0.55) if s.dead else 0.0
	if hatfly:
		hatv.y -= 14 * dt; hatp += hatv * dt; hatr += dt * 9
		if hatp.y < 0.05: hatp.y = 0.05; hatv *= 0.0; hatr = 0
		hat.global_transform = Transform3D(Basis(Vector3(1, 0.3, 0).normalized(), hatr), hatp)
	aimk = lerpf(aimk, 1.0 if (s.aim or s.fire or bs > 0.25) else 0.0, 1 - exp(-20 * dt))
	# ---- Gang: Vorlage plus Schwung
	var moving := clampf(sp / 1.6, 0, 1); var run := clampf((sp - 3.5) / 4.0, 0, 1); var stride := lerpf(0.72, 1.75, clampf(sp / 9.0, 0, 1))
	var acc := (sp - spo) / maxf(dt, 0.001); spo = sp; skid = lerpf(skid, 1.0 if acc < -16 and sp > 0.8 and s.grounded and not s.aim else 0.0, 1 - exp(-16 * dt)); duckk = lerpf(duckk, 1.0 if s.duck else 0.0, 1 - exp(-14 * dt))
	var op_ := ph; ph += sp * dt / stride * PI
	if s.grounded and moving > 0.5 and stepcb.is_valid() and floorf(op_ / PI) != floorf(ph / PI): stepcb.call(self, run)
	var gt := _gait(loc, sp, run if not s.duck else 0.0, dt); var B := gt.b; var bob := 0.0; var free := 1.0 - aimk
	if s.grounded and not s.duck and sp > 0.6: B = Basis.from_euler(Vector3(-0.2 * run * free * clampf(-loc.z / sp, -0.4, 1), sin(ph + 0.4) * 0.24 * free * run, cos(ph) * 0.13 * run)) * B; bob = -cos(ph * 2 - 0.9) * 0.08 * run
	if skid > 0.02 and not s.duck: B = B.slerp(Basis.from_euler(Vector3(0.42, 0, 0.08 * sin(t * 22))), skid * 0.8)
	if s.duck: bob = -0.03 * cos(ph * 2) * moving
	var be := B.get_euler(); be.y *= 0.35 if s.duck else lerpf(1.0, 0.6, aimk); var brot := Vector3(be.x + lean.x, be.y, be.z + lean.z); var hy: float = gt.y; if s.duck: hy = minf(hy, 0.5)
	var bp := Vector3(0, hy + sq * 0.35 + bob, 0); var feet: Array = [gt.f[0], gt.f[1]]; var frot: Array = [asin(clampf(gt.fr[0], -1, 1)), asin(clampf(gt.fr[1], -1, 1))]
	var breath := sin(t * 2.1 + seed_) * 0.012 * (1 - moving); bp.y += breath
	if s.act != "" or s.carry != "" or s.sit != "" or s.dead or s.climb: brot = Vector3(lean.x, 0, lean.z) + Vector3(0, sin(ph) * 0.16 * moving, cos(ph) * 0.05 * moving)
	# ---- Hände: Armschwung der Vorlage, beim Rennen weiter ausgeholt
	var H: Array = [gt.h[0], gt.h[1]]; var pole: Array = [gt.pole[0], gt.pole[1]]; var hrot := [Basis.IDENTITY, Basis.IDENTITY]; var open := [false, false]; var hx := Vector3(clampf(s.pitch, -0.7, 0.7), 0, 0); var pr := ""; var ps := Vector3.ZERO; var prb := Basis.IDENTITY; var showgun := s.weapon != ""
	for i in 2:
		var sx := 1.0 if i == 0 else -1.0
		if s.grounded and not s.duck: H[i] += (H[i] - Vector3(sx * 0.42, 0.15, 0)) * 0.45 * run; feet[i] *= Vector3(1, 1, 1.0 + 0.25 * run)
		H[i].x += sx * (fat - 1.0) * 0.4; hrot[i] = Basis.from_euler(Vector3(0.2 - sin(ph + PI * i) * 0.4 * run, 0, 0))
		if s.duck and s.weapon != "" and i == 0 and not s.two: H[0] = Vector3(0.32, 0.2, -0.5)
	if not s.grounded and s.sit == "" and not s.climb:
		var fl := clampf(-s.vel.y / 8.0, 0, 1)
		for i in 2: var sx := 1.0 if i == 0 else -1.0; H[i] = H[i].lerp(Vector3(sx * 0.62, 0.66 + sin(t * 17 + i * 2.0) * 0.16, -0.12 + cos(t * 17 + i * 2.0) * 0.16), maxf(0.35, fl)); open[i] = true
	var gunb := Basis.IDENTITY; var gunp := Vector3.ZERO
	if showgun and s.carry == "" and s.act == "" and not s.climb:
		var pit := clampf(s.pitch, -1.1, 1.1) + recup * 1.5; var two := s.two; var Bi := Basis.from_euler(brot).inverse(); var rb := Bi * Basis.from_euler(Vector3(pit, 0, 0))
		var tw := (-0.32 if two else -0.3) * aimk; brot.y += tw; Bi = Basis.from_euler(brot).inverse(); rb = Bi * Basis.from_euler(Vector3(pit, 0, 0))
		var g := Vector3(0, 0.45, 0) + Basis.from_euler(Vector3(pit, 0, 0)) * ((Vector3(0.22, -0.02, -0.4) if two else Vector3(0.26, 0.04, -0.6)) + Vector3(0, 0, rec * (0.8 if two else 1.3))); g = Bi * g
		var ib := Basis.from_euler(Vector3(-0.35, 0.75, 0) if two else Vector3(-0.15 + 0.4 * run - sin(ph) * 0.2 * moving, 0.0, 0)); var idle: Vector3 = Vector3(0.24, 0.26 + bob * 0.4, -0.38) if two else H[0] + ib * Vector3(0, 0.1, -0.03); var run2 := run * (1.0 - aimk)
		if two: ib = ib.slerp(Basis.from_euler(Vector3(0.5, 0.9, 0)), run2); idle.y += 0.12 * run2 + 0.05 * sin(ph * 2) * run2
		if s.duck: ib = Bi * Basis.from_euler(Vector3(0.05, 0.5 if two else 0.0, 0.1 * sin(ph))); idle = Bi * Vector3(0.3, 0.42, -0.45)
		gunp = idle.lerp(g, aimk); gunb = ib.orthonormalized().slerp(rb.orthonormalized(), aimk)
		H[0] = gunp + gunb * Vector3(0.0, -0.1, 0.03); hrot[0] = gunb; if two or aimk > 0.3 or s.duck: pole[0] = Vector3(0.9, -0.7, 0.4)
		if two: H[1] = gunp + gunb * Vector3(-0.02, -0.04, -0.36); hrot[1] = gunb * Basis(Vector3.BACK, -0.6); pole[1] = Vector3(-0.8, -0.8, 0.0)
		elif aimk > 0.4: H[1] = H[1].lerp(gunp + gunb * Vector3(-0.06, -0.13, 0.03), e(0.4, 1, aimk) if s.aim else 0.0)
		if rel < 1:
			var nl := Nachladen.pose(s.weapon, rel); var gr: Vector3 = H[1]; gunb = gunb * Basis.from_euler((nl[1] as Vector3) * 0.85); gunp += (nl[0] as Vector3) * 0.6; H[0] = gunp + gunb * Vector3(0, -0.1, 0.03); hrot[0] = gunb
			var q: Vector3 = Vector3(-0.32, -0.05, -0.12).lerp(gunp + gunb * (nl[2] as Vector3), nl[3]); H[1] = (q + Vector3(-0.03, -0.05, 0.04)).lerp(gr, nl[4]); hx.x -= 0.3 * (1.0 - nl[4])
			if nl[5] >= 0: pr = "nl:%s:%d" % [s.weapon, nl[5]]; ps = q; prb = gunb * Basis.from_euler(Nachladen.W[s.weapon].rot)
	# ---- Nahkampf: weit ausholen, durchziehen
	if swing < 1 and s.sit == "":
		showgun = false; var k := e(0, 0.28, swing); var h := e(0.28, 0.55, swing); var o := e(0.7, 1, swing); var a := lerpf(-1.9 * k, 1.5, h); a = lerpf(a, 0, o)
		brot.y += -a * 0.55; brot.x -= 0.2 * h * (1 - o); H[0] = Vector3(0.05, 0.62 + 0.25 * k - 0.45 * h, 0) + Vector3(-sin(a), 0.1, -cos(a)) * 0.6; hrot[0] = Basis.from_euler(Vector3(0.9 * k - 1.2 * h, a, 0)); pr = "w_scoop"; ps = H[0]; prb = hrot[0]; H[1] = Vector3(-0.55, 0.4, 0.1); sq = minf(sq, 0.05)
	# ---- Sache in der Hand
	if s.item != "" and swing >= 1 and s.sit == "" and s.act == "" and s.carry == "":
		showgun = false; H[0] = Vector3(0.3, 0.42 + bob * 0.4, -0.4); hrot[0] = Basis.from_euler(Vector3(0.2, 0, 0)); pr = "i_" + s.item; ps = H[0] + (Vector3(0, 0.08, -0.05) if s.item in ["pills", "pick"] else Vector3(0, -0.16, -0.06)); prb = Basis(Vector3.UP, 0.3); pole[0] = Vector3(0.9, -0.7, 0.4)
	if thro < 1: showgun = false; var k := e(0, 0.35, thro); var h := e(0.35, 0.6, thro); H[0] = Vector3(0.4, 0.75 + 0.35 * k - 0.4 * h, 0.35 * k - 0.95 * h); brot.y += 0.5 * k - 1.0 * h; brot.x -= 0.25 * h; if thro < 0.4: pr = thm; ps = H[0] + Vector3(0, 0.05, 0)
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
	elif s.sit == "bei": showgun = false; bp.y = 0.42; brot = Vector3(0.12, 0, lean.z); feet = [Vector3(0.15, 0.12, -0.5), Vector3(-0.15, 0.12, -0.5)]; frot = [0.4, 0.4]; H = [Vector3(0.2, 0.12, -0.42), Vector3(-0.2, 0.12, -0.42)]; hx.x = 0
	elif s.sit == "serve":
		showgun = false; var w := t * 3; H = [Vector3(0.24, 0.34 + 0.02 * sin(w), -0.45), Vector3(-0.24, 0.34 + 0.02 * cos(w), -0.45)]; hx.x = -0.1
		if give < 1: var k := e(0, 0.3, give) - e(0.7, 1, give); H[0] = H[0].lerp(Vector3(0.08, 0.5, -0.78), k); brot.x -= 0.25 * k; if ice: ice.visible = true; ice.transform = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 1.1), H[0] + Vector3(0, 0.02, -0.02))
		elif ice: ice.visible = false
	elif s.sit == "gun": showgun = false; H = [Vector3(0.12, 0.42, -0.5), Vector3(-0.12, 0.42, -0.5)]; brot.x += rec * 1.2; feet = [Vector3(0.28, 0.1, 0.1), Vector3(-0.28, 0.1, -0.1)]
	if s.climb:
		showgun = false
		if clt <= 0.0: cly = s.pos.y
		clt += dt; var k := clampf(clt / (0.3 + 0.14 * s.ch if s.ch < 1.6 else 0.4 + 0.19 * s.ch), 0, 1); var ey := maxf(0.0, s.ch - (s.pos.y - cly)); brot = Vector3(lerpf(0.15, -0.75, e(0.2, 0.8, k)), 0, 0.12 * sin(k * 22)); hx = Vector3(0.35, 0, 0); bp.y = HIP - 0.08 * sin(k * PI); var Bi := Basis.from_euler(brot).inverse()
		for i in 2:
			var sx := 1.0 if i == 0 else -1.0; H[i] = Bi * (Vector3(sx * 0.3, ey + 0.05, -0.42) - Vector3(0, bp.y, 0)); pole[i] = Vector3(sx, 0.2, 0.6); open[i] = true; var w := k * 20 + i * PI; feet[i] = Vector3(sx * 0.18, 0.3 + 0.2 * sin(w), -0.12 + 0.12 * cos(w)); frot[i] = 0.5
		if k > 0.6: feet[0] = (feet[0] as Vector3).lerp(Vector3(0.3, 0.32, -0.32), e(0.6, 0.95, k))
	else: clt = 0.0
	if s.scared: H = [Vector3(0.4, 0.98 + 0.12 * sin(t * 19), -0.05), Vector3(-0.4, 0.98 + 0.12 * cos(t * 21), -0.05)]; open = [true, true]; showgun = false
	if mood != "" and not s.scared and not s.dead: var mo := _mood(H, open, feet, dt); bp.y += mo[0]; brot += mo[1]; hx += mo[2]; showgun = false
	if kind == "civd" and not s.dead and Vector2(s.vel.x, s.vel.z).length() > 0.6: brot.z += 0.17 * sin(t * 7.5)   # watschelt
	if kind == "civb" and not s.dead: brot.z += 0.2 * sin(t * 2.1); brot.x += 0.1 * sin(t * 1.3)
	if kind == "civo" and not s.dead: brot.x -= 0.22; hx.x += 0.2
	brot.x += pain * 0.22 * sin(pain * 9); brot.z += pain * 0.1
	# ---- Rolle, Umfallen, Aufspringen
	var whole := Transform3D.IDENTITY; var sqr := -cos(ph * 2 - 0.9) * 0.08 * run if s.grounded and s.sit == "" and not s.dead and not s.duck else 0.0
	if s.roll > 0:
		rt_ += dt; var q := clampf(rt_ / 0.5, 0, 1); var ax := Vector3(loc.z, 0, -loc.x).normalized() if sp > 0.5 else Vector3.LEFT; whole = Transform3D(Basis(ax, e(0, 1, q) * TAU), Vector3(0, 0.62 + sin(q * PI) * 0.18, 0)) * Transform3D(Basis.IDENTITY, Vector3(0, -0.6, 0)); bp.y = 0.5; brot = Vector3(-0.85, 0, 0); hx.x = -0.7; showgun = false; sqr = -0.12
		feet = [Vector3(0.17, 0.3, -0.2), Vector3(-0.17, 0.3, -0.2)]; H = [Vector3(0.24, 0.05, -0.42), Vector3(-0.24, 0.05, -0.42)]; frot = [0.0, 0.0]
	else: rt_ = 0.0
	if s.dead:
		showgun = false; var k := e(0, 0.75, fall); var b := sin(clampf((fall - 0.7) / 0.3, 0, 1) * PI) * 0.07; whole = Transform3D(Basis(Vector3.RIGHT, k * PI / 2), Vector3(0, 0.36 * k + b + sin(k * PI) * 0.25, 0.3 * k)); bp.y = HIP; brot = Vector3.ZERO; hx = Vector3(0.2, sin(seed_) * 0.5, 0)
		feet = [Vector3(0.28, 0.12 + 0.1 * sin(k * PI), 0.0), Vector3(-0.24, 0.14, -0.1 * k)]; H = [Vector3(0.62, 0.55, 0.05), Vector3(-0.6, 0.62, 0.05)]; open = [true, true]; frot = [-0.6, -0.4]
		if s.held: whole = Transform3D(Basis(Vector3.UP, PI + 0.12) * Basis(Vector3.RIGHT, -PI / 2 - 0.22), Vector3(-0.52, 1.42, -0.72)); H = [Vector3(0.35, 1.0, -0.2), Vector3(-0.35, 1.0, -0.2)]
	elif up < 1:
		var k := 1.0 - e(0, 0.45, up); var j := sin(clampf(up / 0.8, 0, 1) * PI); whole = Transform3D(Basis(Vector3.RIGHT, k * PI / 2), Vector3(0, 0.36 * k + j * 0.75, 0)); H = [Vector3(0.45, 0.6 + 0.5 * j, -0.1), Vector3(-0.45, 0.6 + 0.5 * j, -0.1)]; open = [true, true]; showgun = up > 0.8
	# ---- Zusammensetzen
	var st2 := clampf(sq + sqr, -0.42, 0.38); var sc := Vector3(1.0 - st2 * 0.6, 1.0 + st2, 1.0 - st2 * 0.6); body.transform = whole * Transform3D(Basis.from_euler(brot).scaled_local(sc), bp)
	_show(s.weapon if showgun else "", pr); gun.transform = Transform3D(gunb, gunp); prop.transform = Transform3D(prb, ps)
	# Kopf hält den Blick und kommt etwas später nach
	var ht := -cos(ph * 2) * 0.08 * run + clampf(acc * 0.004, -0.15, 0.15) if s.sit == "" and not s.dead else 0.0; hsv += ((ht - hs) * 160 - hsv * 11) * dt; hs = clampf(hs + hsv * dt, -0.4, 0.4); var tuck := 1.0 if s.roll > 0 else 0.0
	head.transform = Transform3D((Basis.from_euler(brot * 0.9).inverse() if tuck == 0.0 else Basis.IDENTITY) * Basis.from_euler(Vector3(hx.x * 0.75 + hs, hx.y, sin(t * 1.3 + seed_) * 0.02 - lean.z * 0.5)), Vector3(0, 0.78 + st2 * 0.14 - 0.2 * tuck, 0.03 - 0.12 * tuck))
	if not hatfly: hat.position.y = maxf(0, hsv * 0.025) + maxf(0, -vy) * 0.02 * (0.0 if s.grounded else 1.0); hat.rotation.x = clampf(-hsv * 0.05, -0.3, 0.3)
	for q in ding2: q.visible = not (ice and ice.visible)
	if boden: boden.visible = not s.dead and far_ < 2
	var hk := 1 - exp(-(38.0 if aimk > 0.5 else 24.0) * dt)
	for i in 2:
		var sx := 1.0 if i == 0 else -1.0; h0[i] = h0[i].lerp(H[i], hk); if gun.get_child_count() and (i == 0 or s.two) and rel >= 1: h0[i] = H[i]
		var shd := Vector3(sx * 0.27 * fat, 0.55, 0); var hp: Vector3 = h0[i]
		if kind == "civd": shd = Vector3(sx * 0.44, 0.58, -0.14); if hp.y > 0.35: hp += Vector3(sx * 0.06, 0.02, -0.2)   # am Bauch vorbei
		var dd := hp - shd
		if dd.length() > 0.66: hp = shd + dd.normalized() * 0.66
		if i == 0 and ice and ice.visible and s.sit == "": ice.transform = Transform3D(Basis.from_euler(Vector3(0.15, 0, 0)).scaled(Vector3.ONE * 1.25), hp + Vector3(-0.01, 0.0, -0.05))
		_limb(ua[i], fa[i], shd, hp, UA, FA, pole[i]); var h: Node3D = op[i] if open[i] else hd[i]; hd[i].visible = far_ < 2 and not open[i]; op[i].visible = far_ < 2 and open[i]
		var bb: Basis = hrot[i]; h.transform = Transform3D(bb if not open[i] else (fa[i].transform.basis as Basis).orthonormalized(), hp)
		# Beine hängen an der Hüfte des Körpers
		var hipp: Vector3 = body.transform * Vector3(sx * (0.27 if kind == "civd" else 0.16), 0.02, 0); var fp: Vector3 = whole * feet[i]; var fd := fp - hipp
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
		"waehlt": hd_ = Vector3(0.22, 0.55 * clampf(sin(t * 1.6) * 3.0, -1, 1), 0.1 * sin(t * 0.8)); H[0] = Vector3(0.1, 0.92, -0.4); open[0] = true   # schaut von Kübel zu Kübel, Hand am Kinn
		"mustert": hd_ = Vector3(-0.3, 0.6 * sin(t * 0.9), 0); H[0] = Vector3(0.2, 0.55, -0.42); H[1] = Vector3(-0.2, 0.55, -0.42)   # beugt sich vor und mustert den Tresen
		"schlaeft": hd_ = Vector3(-0.55 + 0.06 * sin(t * 1.6), 0, 0.25); H[0] = Vector3(0.28, 0.72, -0.5); H[1] = Vector3(-0.28, 0.72, -0.5); up_ = 0.02 * sin(t * 1.6)
		"greift": H[0] = Vector3(0.3, 1.02, -0.95); H[1] = Vector3(-0.3, 1.02, -0.95); open[0] = true; open[1] = true; up_ = 0.1; hd_ = Vector3(0, 0.5 * sin(t * 9), 0)
		"eilig": up_ = absf(sin(t * 11)) * 0.07; for i in 2: feet[i].y += maxf(0, sin(t * 11 + i * PI)) * 0.16
		"filmt": H[1] = Vector3(-0.2, 1.0 + 0.03 * sin(t * 3), -0.52); hd_ = Vector3(0.05, 0.25 * sin(t * 1.7), 0.15 * sin(t * 2.3)); H[0] = Vector3(0.42, 0.98, -0.25 + 0.03 * sin(t * 9)); open[0] = true
		"lallt": H[0] = Vector3(0.34 + 0.12 * sin(t * 1.9), 0.75 + 0.14 * sin(t * 2.7), -0.42); open[0] = true; hd_ = Vector3(0.15 * sin(t * 1.4), 0.3 * sin(t * 1.1), 0.25 * sin(t * 1.7))
		"zaehlt": H[0] = Vector3(0.08 + 0.03 * sin(t * 9), 0.5 + 0.04 * absf(sin(t * 9)), -0.46); H[1] = Vector3(-0.1, 0.42, -0.46); hd_ = Vector3(-0.35, 0.08 * sin(t * 4), 0); open[1] = true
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
