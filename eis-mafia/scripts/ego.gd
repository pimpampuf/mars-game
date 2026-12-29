class_name Ego
extends Node3D
# Ich-Sicht im Eiswagen: Hände, Waffe, Eis und Kübel hängen an der Kamera.
var fam := ""; var hands: Array = []; var arms: Array = []; var hold := Node3D.new(); var gun := Node3D.new(); var cur := ["", ""]
var t := 0.0; var rec := 0.0; var recv := 0.0; var swing := 1.0; var give := 1.0; var rel := 1.0; var reld := 1.0; var sway := Vector2.ZERO; var bob := 0.0; var aimk := 0.0; var raise := 0.0; var lasty := 0.0; var lastp := 0.0
var h := [Vector3(0.3, -0.6, -0.4), Vector3(-0.3, -0.6, -0.4)]
var walk := 0.0; var runk := 0.0; var wheel = null; var ice := Eis.new(); var out := Eis.new(); var sball: MeshInstance3D; var sp := Vector3(0.3, -0.34, -0.6)
const Z := 0.74; const HEAD := Vector3(0, 0.05, -0.565)
func setup(f: String) -> void:
	if fam == f: return
	fam = f; for q in hands + arms: q.queue_free()
	hands = []; arms = []
	for i in 2: arms.append(D.mi("p_%s_farm" % f, self)); hands.append(D.mi("p_hand_" + ("l" if i == 0 else "r"), self))
	if gun.get_parent() == null: add_child(gun); add_child(hold); add_child(ice); add_child(out); sball = D.mi("x_ball", self); sball.scale = Vector3.ONE * 0.062; sball.visible = false; _off(sball)
func on_shot(k: String) -> void: recv += {"pistol": 4.4, "shotgun": 10.0, "smg": 2.1, "rifle": 9.0, "launcher": 9.0}.get(k, 3.0)
func muzzle(k: String) -> Vector3: return gun.global_transform * Vector3(0, 0.02, {"pistol": -0.5, "shotgun": -0.85, "smg": -0.8, "rifle": -1.4, "launcher": -0.8}.get(k, -0.5))
static func e(a: float, b: float, x: float) -> float: x = clampf((x - a) / (b - a), 0, 1); return x * x * (3 - 2 * x)
func update(dt: float, me: Chr, on: bool, serving: bool, yaw: float, pitch: float, th: Theke) -> void:
	visible = on; if not on: raise = 0.0; lasty = yaw; lastp = pitch; return
	dt = minf(dt, 0.05); t += dt; raise = minf(1, raise + dt * 3.5); swing = minf(1, swing + dt / 0.42); give = minf(1, give + dt / 0.5); rel = minf(1, rel + dt / reld)
	sway = sway.lerp(Vector2(clampf(wrapf(yaw - lasty, -PI, PI) / maxf(dt, 0.001) * 0.012, -0.07, 0.07), clampf((pitch - lastp) / maxf(dt, 0.001) * 0.01, -0.05, 0.05)), 1 - exp(-10 * dt)); lasty = yaw; lastp = pitch
	recv += (-rec * 240 - recv * 21) * dt; rec += recv * dt; var mv := me.mv.length() if me.inside() else clampf(walk / 5.8, 0, 1.6) if me.veh < 0 and me.grounded and not me.aim else 0.0; bob += dt * (mv * 10.0 if me.inside() else lerpf(7.0, 15.0, clampf(walk / 9.0, 0, 1))); runk = lerpf(runk, 1.0 if me.sprint and me.veh < 0 and not me.inside() and walk > 6.5 and me.cool <= 0 else 0.0, 1 - exp(-12 * dt)); aimk = lerpf(aimk, 1.0 if me.aim else 0.0, 1 - exp(-14 * dt))
	var off := Vector3(sin(bob) * 0.012 * mv, absf(cos(bob)) * 0.014 * mv - 0.4 * (1 - e(0, 1, raise)) + sin(t * 1.9) * 0.004, 0) + Vector3(sway.x, sway.y, 0)
	var H := [Vector3(0.34, -0.62, -0.42), Vector3(-0.34, -0.62, -0.42)]; var rot := [Basis.IDENTITY, Basis.IDENTITY]; sball.visible = false; ice.visible = false; out.visible = false; var w := ""; var p := ""; var pp := Vector3.ZERO; var pb := Basis.IDENTITY
	if wheel != null:
		off = Vector3.ZERO; raise = 1.0; var inv := global_transform.affine_inverse() * (wheel as Transform3D)
		for i in 2: H[i] = inv * Vector3(0.2 if i == 0 else -0.2, 0.03, 0.0); rot[i] = inv.basis * Basis(Vector3.RIGHT, -PI / 2) * Basis(Vector3.BACK, -0.5 if i == 0 else 0.5); h[i] = H[i]
	elif not me.carry.is_empty() and me.carry.k == "tub": p = "i_tub_" + me.carry.a; pp = Vector3(0, -0.52, -0.72); H = [Vector3(0.27, -0.46, -0.66), Vector3(-0.27, -0.46, -0.66)]; rot = [Basis(Vector3.UP, 0.5), Basis(Vector3.UP, -0.5)]
	elif not me.carry.is_empty(): H = [Vector3(0.24, -0.4, -0.5), Vector3(-0.3, -0.36, -0.55)]
	elif not me.act.is_empty():
		var q := t * 11; H = [Vector3(0.2, -0.27 + 0.05 * sin(q), -0.6 + 0.05 * cos(q)), Vector3(-0.2, -0.27 + 0.05 * sin(q + 2.4), -0.6 + 0.05 * cos(q + 2.4))]
		if me.act.k == "revive": p = "i_syringe"; var c := e(0, 0.45, fposmod(t * 0.9, 1.0)) - e(0.55, 0.66, fposmod(t * 0.9, 1.0)); H[0] = Vector3(0.14, -0.38 + 0.25 * c, -0.6); pp = H[0]; pb = Basis(Vector3.RIGHT, PI)
	elif serving:
		# links Waffel oder Becher, rechts die Kelle oder die Streuseldose. Beim Verkaufen reicht die linke Hand das Eis hinaus
		var g := e(0, 0.4, give) - e(0.7, 1, give); var L := Vector3(-0.24, -0.27, -0.56); H[1] = L.lerp(Vector3(-0.04, -0.16, -1.05), g); var tilt := Basis.from_euler(Vector3(-0.2 * g, 0, 0.1))
		if give < 0.7 and out.cur >= 0: out.visible = true; out.transform = Transform3D(tilt.scaled(Vector3.ONE * 1.05), H[1] + Vector3(0, 0.0, -0.03) + off)
		var up := L + Vector3(0.0, 0.3, 0.02); var goal := Vector3.ZERO; var sb := Basis.from_euler(Vector3(0.25, 0.35, 0))
		if give >= 0.7 and th.base >= 0:
			var full := th.ready(); var kk := e(0.86, 1.0, th.k); var sh := absf(sin(t * 30)) * 0.02 if th.doing == "shake" else 0.0
			ice.put(th.base, th.f if full else th.kf, 1.0 if full else kk, th.spr or th.sk > 0.5); ice.transform = Transform3D(tilt.scaled(Vector3.ONE * 1.05), H[1] + Vector3(0, -sh * 0.4, -0.03) + off)
		if th.doing == "scoop":
			# einstechen, drehen, hochheben, aufsetzen
			var T_ := global_transform.affine_inverse() * th.tubp; var q := th.k; var dig := T_ + Vector3(cos(q * 15) * 0.05, 0.05 - 0.05 * sin(q * 7), sin(q * 15) * 0.04); goal = dig.lerp(up, e(0.58, 0.86, q)); var o := e(0.5, 0.8, q); sb = Basis.from_euler(Vector3(-0.5 + 0.35 * o, 0.95, sin(q * 15) * 0.3)); p = "w_scoop"
			sp = sp.lerp(goal, 1 - exp(-22 * dt)); H[0] = sp - sb * HEAD * Z; pp = H[0]; pb = sb
			# die Kelle hat eine Kugel im Modell, darüber sitzt die in der richtigen Farbe
			sball.visible = true; D.tint(sball, [D.FCOL[th.kf]]); sball.position = sp + off; sball.scale = Vector3.ONE * 0.128 * Z
		elif th.doing == "shake":
			p = "i_sprinkles"; goal = up + Vector3(0.05, 0.16 + 0.035 * sin(t * 38), 0); sp = sp.lerp(goal, 1 - exp(-20 * dt)); pp = sp; pb = Basis(Vector3.BACK, 2.5); H[0] = sp + Vector3(0.1, -0.06, 0.03)
		else: goal = Vector3(0.34, -0.5, -0.5); sp = sp.lerp(goal, 1 - exp(-12 * dt)); H[0] = sp
		rot[0] = pb if p == "w_scoop" else Basis.IDENTITY
	else:
		w = me.weapon; var two: bool = D.WEAPONS[w].two; var g := Vector3(0.27, -0.25, -0.62 if not two else -0.45).lerp(Vector3(0.0, {"pistol": -0.36, "smg": -0.36}.get(w, -0.22), -0.52 if not two else -0.36), aimk); var gb := Basis.from_euler(Vector3(rec * 0.5, 0.03 * (1 - aimk), 0)); g += Vector3(0, rec * 0.05, rec * 0.22); gb = gb * Basis.from_euler(Vector3(-0.35 * runk, 0.55 * runk, 0.12 * sin(bob) * runk)); g += Vector3(-0.05, -0.05 + 0.025 * absf(cos(bob)), 0.04) * runk
		if rel < 1: var q := sin(rel * PI); gb = gb * Basis.from_euler(Vector3(0.55 * q, 0.2 * q, 0.7 * q)); g.y -= 0.07 * q
		if swing < 1:
			w = ""; p = "w_scoop"; var k := e(0, 0.28, swing); var hh := e(0.28, 0.55, swing); var o := e(0.7, 1, swing); var a := lerpf(lerpf(-1.3 * k, 1.1, hh), 0, o); H[0] = Vector3(-sin(a) * 0.45, -0.05 - 0.25 * hh, -0.62); rot[0] = Basis.from_euler(Vector3(0.7 * k - 1.0 * hh, a, 0)); pp = H[0]; pb = rot[0]
		else:
			gun.transform = Transform3D(gb.scaled(Vector3.ONE * Z), g + off); H[0] = g + gb * Vector3(0, -0.1, 0.03) * Z; rot[0] = gb
			if two: H[1] = g + gb * Vector3(-0.02, -0.04, -0.36) * Z; rot[1] = gb * Basis(Vector3.BACK, -0.6)
			elif rel < 1: H[1] = g + gb * Vector3(0, -0.22, -0.02)
	gun.visible = w != ""
	if w != "" and cur[0] != w:
		cur[0] = w; for q in gun.get_children(): q.queue_free()
		_off(D.mi("w_" + w, gun))
	if cur[1] != p:
		cur[1] = p; for q in hold.get_children(): q.queue_free()
		if p != "": _off(D.mi(p, hold))
	hold.transform = Transform3D(pb.scaled(Vector3.ONE * (Z if p in ["w_scoop", "i_syringe"] else 0.9)), pp + off)
	for i in 2:
		h[i] = h[i].lerp(H[i], 1 - exp(-26 * dt)); if w != "" and swing >= 1 and (i == 0 or H[1].y > -0.5): h[i] = H[i]
		if p != "" and i == 0: h[0] = H[0]
		var a: Vector3 = h[i] + off; hands[i].transform = Transform3D((rot[i] as Basis).scaled(Vector3.ONE * Z), a); var el := a + Vector3(0.14 if i == 0 else -0.14, -0.26, 0.24); var y := (el - a).normalized(); var x := y.cross(Vector3.BACK).normalized(); arms[i].transform = Transform3D(Basis(x * Z, y, x.cross(y) * Z), el); _off(arms[i]); _off(hands[i])
func _off(m: GeometryInstance3D) -> void: m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
