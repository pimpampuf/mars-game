class_name StilPuppet
extends Puppet
# Probefiguren für die Auswahl: stil "a" = KayKit, "b" = selbst berechneter Trickfilm, "c" = Mischung
var stil := "b"; var kay: Kay; var mode := "move"; var mp := 0.0; var edge := Vector3.ZERO; var skid := 0.0
var last := {}; var old := {}; var blend := 1.0; var lm := ""; var hs := 0.0; var hsv := 0.0; var kick := 0.0; var pop := 0.0; var sp_ := 0.0; var air_ := 0.0
func E3(x: float, y: float, z: float) -> Basis: return Basis.from_euler(Vector3(x, y, z))
func shot() -> void: kick = 1.0; recv += {"a": 5.0, "b": 11.0, "c": 8.0}[stil]; recup += {"a": 0.08, "b": 0.34, "c": 0.2}[stil]; if stil != "a": leanv.x += 1.6 if stil == "b" else 0.9
func base() -> Dictionary: return {"b": Basis.IDENTITY, "y": HIP, "x": Vector3.ZERO, "head": Basis.IDENTITY, "f": [Vector3(0.18, 0.1, -0.03), Vector3(-0.18, 0.1, 0.05)], "fr": [Basis.IDENTITY, Basis.IDENTITY], "h": [Vector3(0.44 * fat, 0.12, -0.05), Vector3(-0.44 * fat, 0.12, -0.05)], "hr": [Basis.IDENTITY, Basis.IDENTITY], "pole": [Vector3(0.7, -0.4, 0.8), Vector3(-0.7, -0.4, 0.8)]}
func toon(sp: float, dir: Vector3) -> Dictionary:
	var p := base(); var m := clampf(sp / 1.5, 0, 1); var run := clampf((sp - 3.0) / 4.0, 0, 1)
	match mode:
		"move", "aim":
			if m < 0.05:
				var w := sin(t * 3.1); var w2 := sin(t * 1.55); p.y += -0.02 + 0.03 * w; p.b = E3(0.03 * w, 0.12 * w2, 0.05 * w2); p.head = E3(0.0, 0.45 * sin(t * 1.3), -0.06 * w2)
				for i in 2: p.h[i] += Vector3((1 if i == 0 else -1) * (0.05 + 0.03 * w), 0.05 + 0.04 * w, 0)
				return p
			var St := lerpf(0.42, 0.62, run)
			for i in 2:
				var sx := 1.0 if i == 0 else -1.0; var u := fposmod(ph / TAU + (0.0 if i == 0 else 0.5), 1.0); var f := Vector3(sx * lerpf(0.17, 0.1, run), 0.1, 0); var pi_ := 0.0
				if u < 0.42: var q := u / 0.42; f += dir * lerpf(St, -St, q); pi_ = lerpf(0.45, -0.75, q * q); f.y += 0.18 * maxf(0, q - 0.75) * run
				else:
					var q := (u - 0.42) / 0.58; f += dir * lerpf(-St, St, e(0, 1, q)); f.y += sin(q * PI) * lerpf(0.2, 0.42, run) + 0.14 * sin(minf(1, q * 2) * PI) * run; pi_ = lerpf(-1.25, 0.45, e(0.1, 0.9, q))
				p.f[i] = f; p.fr[i] = E3(pi_ * (1 if dir.z <= 0.3 else -0.5), 0, 0)
				var a := cos(u * TAU - 0.5); p.h[i] = Vector3(sx * (0.4 + 0.08 * run), 0.22 + 0.22 * run + 0.3 * maxf(0, -a) * run, -0.1 - (-a) * lerpf(0.28, 0.5, run)); p.hr[i] = E3(0.6 - a * 0.9, 0, 0); p.pole[i] = Vector3(sx * 0.9, -0.5, 0.7)
			var b2 := cos(ph * 2.0 - 0.9); p.y += (-0.03 + 0.09 * run * -b2 - 0.03 * b2) * m; p.b = E3(-0.36 * run * -dir.z - 0.06, sin(ph + 0.4) * 0.36, cos(ph) * 0.12 - dir.x * 0.18); p.head = E3(0.22 * run + 0.1 * b2 * run, 0, -cos(ph + 0.7) * 0.12); sq += -b2 * 0.0
			if skid > 0:
				var k := skid; p.b = E3(0.5 * k, 0.15 * sin(t * 20) * k, 0.1 * sin(t * 24) * k); p.y -= 0.1 * k; p.f = [Vector3(0.2, 0.12, -0.42 * k), Vector3(-0.2, 0.1, -0.26 * k)]; p.fr = [E3(0.5 * k, 0, 0), E3(0.35 * k, 0, 0)]
				for i in 2: var sx := 1.0 if i == 0 else -1.0; var w := t * 26 + i * PI; p.h[i] = Vector3(sx * 0.5, 0.6 + 0.3 * sin(w), 0.3 * cos(w)); 
		"crouch":
			# Schleichen auf Zehenspitzen wie im Trickfilm
			var b2 := cos(ph * 2.0); p.y = 0.44 + 0.05 * b2; p.b = E3(-0.55, sin(ph) * 0.2, cos(ph) * 0.12); p.head = E3(0.45, 0.35 * sin(ph * 0.5), 0)
			for i in 2:
				var sx := 1.0 if i == 0 else -1.0; var u := fposmod(ph / TAU + (0.0 if i == 0 else 0.5), 1.0); var f := Vector3(sx * 0.16, 0.1, 0)
				if u < 0.55: f.z = lerpf(-0.36, 0.3, u / 0.55); p.fr[i] = E3(-0.45, 0, 0)
				else: var q := (u - 0.55) / 0.45; f.z = lerpf(0.3, -0.36, e(0, 1, q)); f.y += 0.34 * sin(q * PI); p.fr[i] = E3(-0.9 + 0.7 * q, 0, 0)
				p.f[i] = f; p.h[i] = Vector3(sx * 0.24, 0.42 + 0.08 * sin(ph + i * PI), -0.42); p.hr[i] = E3(0.9, 0, 0); p.pole[i] = Vector3(sx, -0.6, 0.2)
		"air":
			var k := clampf(st.vel.y / 6.0, -1, 1); p.b = E3(-0.15 * k, 0, 0); p.y += 0.06
			for i in 2: var sx := 1.0 if i == 0 else -1.0; var w := t * 24 + i * PI; p.f[i] = Vector3(sx * 0.17, 0.3 + 0.12 * sin(w), 0.3 * cos(w)); p.fr[i] = E3(-0.5, 0, 0); p.h[i] = Vector3(sx * 0.62, 0.75 + 0.2 * sin(t * 28 + i), -0.05)
	return p
func paint(sp: float, dir: Vector3) -> Dictionary:
	var q := ph / TAU
	match mode:
		"move":
			if sp < 0.6: return kay.pose("Idle_A", t / 1.6)
			var w := kay.pose("Walking_A", q); return Kay.mix(w, kay.pose("Running_A", q), clampf((sp - 2.5) / 2.5, 0, 1))
		"aim":
			if sp < 0.6: return kay.pose("Ranged_1H_Aiming", t / 1.1)
			var l := kay.pose("Running_Strafe_Right" if dir.x > 0 else "Running_Strafe_Left", q); return l
		"crouch": return kay.pose("Sneaking", q)
		"air": return kay.pose("Jump_Idle", t)
	return base()
func special(p: Dictionary) -> Dictionary:
	var W := Transform3D.IDENTITY
	if mode == "climb":
		# Hände an der Kante, hochziehen, Bein drüber
		p = base(); var k := mp; var lo := (Basis(Vector3.UP, st.yaw).inverse() * (edge - st.pos)); var up_ := e(0.2, 0.8, k); p.b = E3(lerpf(0.15, -0.75, up_), 0, 0.12 * sin(k * 22)); p.head = E3(0.35, 0, 0); p.y = HIP - 0.08 * sin(k * PI)
		var bi := p.b.inverse() as Basis
		for i in 2:
			var sx := 1.0 if i == 0 else -1.0; p.h[i] = bi * (lo + Vector3(sx * 0.3, 0.05, 0) - Vector3(0, p.y, 0)); p.pole[i] = Vector3(sx, 0.2, 0.6); p.hr[i] = E3(0.4, 0, 0)
			var w := k * 20 + i * PI; p.f[i] = Vector3(sx * 0.18, 0.3 + 0.2 * sin(w), -0.12 + 0.12 * cos(w)); p.fr[i] = E3(0.5, 0, 0)
		if k > 0.6: var q := e(0.6, 0.95, k); p.f[0] = p.f[0].lerp(Vector3(0.3, 0.32, -0.32), q)
	elif mode == "roll":
		var k := mp; p = base(); p.y = 0.5; p.b = E3(-0.85, 0, 0); p.head = E3(-0.75, 0, 0); p.f = [Vector3(0.17, 0.3, -0.2), Vector3(-0.17, 0.3, -0.2)]; p.h = [Vector3(0.24, 0.05, -0.42), Vector3(-0.24, 0.05, -0.42)]
		if stil == "a": p = Kay.mix(kay.pose("Dodge_Forward", k, false), p, 0.0)
		else: W = Transform3D(Basis(Vector3.RIGHT, -e(0, 1, k) * TAU * (1.0 if stil == "c" else 1.0)), Vector3(0, 0.62 + sin(k * PI) * (0.18 if stil == "c" else 0.5), 0)) * Transform3D(Basis.IDENTITY, Vector3(0, -0.6, 0))
	p.w = W; return p
func update(dt: float) -> void:
	t += dt; var s := st; global_position = s.pos; rotation.y = s.yaw; var loc := Vector3(s.vel.x, 0, s.vel.z).rotated(Vector3.UP, -s.yaw); var sp := loc.length(); var dir := loc / sp if sp > 0.05 else Vector3.FORWARD
	var acc := (sp - sp_) / dt; sp_ = sp; skid = lerpf(skid, 1.0 if acc < -8 and sp > 0.8 and mode == "move" else 0.0, 1 - exp(-16 * dt))
	ph += sp * dt / lerpf(0.72, 1.85 if stil == "b" else 1.75, clampf(sp / 9.0, 0, 1)) * PI
	# Wechsel weich überblenden
	var key := mode + ("0" if sp < 0.6 else "1")
	if key != lm: lm = key; old = last; blend = 0.0
	blend = minf(1, blend + dt / (0.09 if stil != "a" else 0.14))
	var p: Dictionary
	if mode in ["climb", "roll"]: p = special({})
	elif stil == "b": p = toon(sp, dir)
	else: p = paint(sp, dir)
	var W: Transform3D = p.get("w", Transform3D.IDENTITY)
	if old.size() and blend < 1 and mode != "roll": p = Kay.mix(old, p, e(0, 1, blend))
	last = p
	# Federn: Schwung beim Anlaufen und Bremsen, Stauchen beim Landen
	var g := {"a": 0.0, "b": 1.0, "c": 0.8}[stil] as float
	if s.grounded and not wasg: sqv -= (6.5 if stil == "b" else 5.0) * g; pop = 1.0
	if not s.grounded and wasg: sqv += 4.0 * g
	wasg = s.grounded; var r := _spring(sq, sqv, 210, 10 if stil == "b" else 13, dt); sq = clampf(r[0], -0.42, 0.4); sqv = r[1]
	var tl := Vector3(clampf(-acc * 0.012, -0.4, 0.45), 0, 0) * g; leanv += ((tl - lean) * 130 - leanv * 13) * dt; lean += leanv * dt
	r = _spring(rec, recv, 260, 20, dt); rec = r[0]; recv = r[1]; recup = lerpf(recup, 0, 1 - exp(-10 * dt)); kick = maxf(0, kick - dt * 6)
	aimk = lerpf(aimk, 1.0 if mode == "aim" else 0.0, 1 - exp(-16 * dt)); var run := clampf((sp - 3.5) / 4, 0, 1)
	var B: Basis = p.b; var by: float = p.y; var bob := 0.0; var H: Array = [p.h[0], p.h[1]];
	if stil == "c" and mode == "move" and sp > 0.6:
		B = E3(-0.3 * run, sin(ph + 0.4) * 0.24, cos(ph) * 0.13) * B; bob = -cos(ph * 2 - 0.9) * 0.08 * run;
		for i in 2: H[i] += (H[i] - Vector3(0.42 - 0.84 * i, 0.15, 0)) * 0.45 * run; p.f[i] = p.f[i] * Vector3(1, 1.0, 1.25)
	if stil == "c" and mode == "move" and sp > 0.6: if skid > 0.02: B = B.slerp(E3(0.42, 0, 0.08 * sin(t * 22)), skid * 0.8)
	if stil == "c" and mode == "crouch": by = minf(by, 0.5) - 0.03 * cos(ph * 2)
	var st2 := sq + ((-cos(ph * 2 - 0.9) * (0.1 if stil == "b" else 0.08) * run) if mode == "move" and g > 0 else 0.0); if mode == "roll" and g > 0: st2 -= 0.12
	B = B * E3(lean.x, 0, lean.z); var pole: Array = [p.pole[0], p.pole[1]]; var hr: Array = [p.hr[0], p.hr[1]]
	# Waffe
	var gb := Basis.IDENTITY; var gp := Vector3.ZERO; var show_ := s.weapon != "" and not mode in ["roll", "climb"]
	if show_:
		gp = H[0]; gb = (hr[0] as Basis).slerp(E3(-0.35, 0, 0), 0.6) if stil == "a" else E3((-0.5 if stil == "b" else -0.15) - sin(ph) * 0.2, 0, 0)
		if mode == "crouch" and stil != "a": gb = B.inverse() * E3(0.05, 0, 0.1 * sin(ph)); gp = B.inverse() * Vector3(0.3, 0.42, -0.5 + 0.05 * sin(ph)); H[0] = gp; hr[0] = gb; H[1] = B.inverse() * Vector3(-0.3, 0.5 + 0.06 * sin(ph), -0.42); pole[0] = Vector3(0.9, -0.7, 0.3)
		if aimk > 0.02:
			var yb := B.get_euler().y; var rb := B.inverse() * E3(recup, 0, 0); var tg := B.inverse() * (Vector3(0.27, 0.47, -0.58) + Vector3(0, 0.25 * recup, rec * 1.3)); gp = gp.lerp(tg, aimk); gb = gb.orthonormalized().slerp(rb.orthonormalized(), aimk); H[0] = gp; hr[0] = gb; pole[0] = Vector3(0.9, -0.7, 0.4)
			if stil != "b" or sp < 0.6: H[1] = H[1].lerp(gp + gb * Vector3(-0.07, -0.05, 0.02), aimk)
		gp += gb * Vector3(0, 0.1, -0.03)
	_show(s.weapon if show_ else "", ""); gun.transform = Transform3D(gb, gp)
	var sc := Vector3(1 - st2 * 0.6, 1 + st2, 1 - st2 * 0.6); body.transform = W * Transform3D(B * Basis.from_scale(sc), Vector3(0, by + bob + st2 * 0.3, 0) + p.x)
	# Kopf bleibt etwas zurück
	var ht := (-cos(ph * 2) * 0.1 * run + acc * 0.004) * g; hsv += ((ht - hs) * 160 - hsv * 11) * dt; hs += hsv * dt; var hb: Basis = p.head
	if stil == "b": hb = B.inverse() * E3(lean.x * 0.3, 0, 0) * hb if mode != "roll" and mode != "move" else hb
	else: hb = (B.inverse() * hb) if mode != "roll" else hb
	if mode == "aim": hb = B.inverse() * E3(0.02, 0, 0)
	head.transform = Transform3D(hb.orthonormalized() * E3(clampf(hs, -0.4, 0.4), 0, 0), Vector3(0, 0.78 + st2 * 0.14 - (0.2 if mode == "roll" else 0.0), 0.03 - (0.12 if mode == "roll" else 0.0))); hat.position.y = maxf(0, hsv * 0.03) * g + (maxf(0, -s.vel.y) * 0.035 if not s.grounded else 0.0) * g; hat.rotation.x = clampf(-hsv * 0.05, -0.3, 0.3) * g
	for i in 2:
		var sx := 1.0 if i == 0 else -1.0; var shd := Vector3(sx * 0.27 * fat, 0.55, 0); var hp: Vector3 = H[i]; var dd := hp - shd; var mx := 0.66 if stil != "b" else 0.7
		if dd.length() > mx: hp = shd + dd.normalized() * mx
		_limb(ua[i], fa[i], shd, hp, UA, FA, pole[i]); var h: Node3D = op[i] if not show_ and stil != "a" and mode in ["air", "climb"] else hd[i]; hd[i].visible = h == hd[i]; op[i].visible = h == op[i]
		h.transform = Transform3D(((hr[i] as Basis).orthonormalized() if h == hd[i] and (i == 0 and show_) else (fa[i].transform.basis as Basis).orthonormalized() * E3(0, 0, 0)), hp)
		var hipp: Vector3 = body.transform * Vector3(sx * 0.16, 0.02, 0); var fp: Vector3 = W * p.f[i]; if mode != "roll" and not (stil == "b" and mode != "climb"): fp += p.x * 0.0
		var fd := fp - hipp; if fd.length() > TH + SH: fp = hipp + fd.normalized() * (TH + SH)
		_limb(th[i], sh[i], hipp, fp, TH, SH, W.basis * Vector3(sx * 0.25, 0.1, -1)); ft[i].transform = Transform3D(W.basis * (p.fr[i] as Basis).orthonormalized() * E3(0, -sx * 0.15, 0), fp)
