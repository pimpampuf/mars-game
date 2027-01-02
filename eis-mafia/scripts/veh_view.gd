class_name VehView
extends Node3D
# Zeigt ein Fahrzeug: Karosserie federt, Räder drehen und lenken, Anbauteile sitzen sichtbar am Wagen.
var v: Veh
var body := Node3D.new()
var wheels: Array = []
var gun: Node3D
var parts := {}
var tubs: Array = []
var fam := -9; var sig := "?"; var isdead := false; var tubk := ""
var roll := 0.0; var rollv := 0.0; var pit := 0.0; var pitv := 0.0; var hop := 0.0; var hopv := 0.0; var spin := 0.0; var lastv := Vector2.ZERO; var t := 0.0; var gkick := 0.0; var hitt := 0.0
var cone: MeshInstance3D
var main_: MeshInstance3D
var lamp: OmniLight3D
var ghost := []
const CARS := ["58a6c8", "e0705a", "f0c05a", "8ab86a", "c88ac0", "f3ead8", "5a78b8"]
func setup(veh: Veh) -> void:
	v = veh; add_child(body); var wp: Array = []; var wm := "v_wheel"
	match v.kind:
		"truck": main_ = D.mi("t_body", body); D.mi("t_horns", body); wm = "t_wheel"; wp = [Vector3(1.18, 0.53, -2.1), Vector3(-1.18, 0.53, -2.1), Vector3(1.18, 0.53, 2.1), Vector3(-1.18, 0.53, 2.1)]; gun = Node3D.new(); body.add_child(gun); _inner()
		"cool": main_ = D.mi("v_cool", body); wm = "t_wheel"; wp = [Vector3(1.05, 0.53, -1.95), Vector3(-1.05, 0.53, -1.95), Vector3(1.05, 0.53, 1.9), Vector3(-1.05, 0.53, 1.9)]
		"moped": main_ = D.mi("v_moped", body); wp = [Vector3(0, 0.38, -0.62), Vector3(0, 0.38, 0.6)]; D.tint(main_, [Color(CARS[v.look % 7]), Color("3a3030")])
		_:
			main_ = D.mi("v_" + v.kind, body); wp = [Vector3(0.78, 0.38, -1.25), Vector3(-0.78, 0.38, -1.25), Vector3(0.78, 0.38, 1.25), Vector3(-0.78, 0.38, 1.25)]; if v.kind == "car": D.tint(main_, [Color(CARS[v.look % 7]), Color("3a3030")])
			else: lamp = OmniLight3D.new(); lamp.position = Vector3(0, 2.1, 0); lamp.omni_range = 9; add_child(lamp)
	for p in wp:
		var n := Node3D.new(); n.position = p; add_child(n); var m := D.mi(wm, n); if wm == "v_wheel" and v.kind == "moped": m.scale = Vector3(0.55, 0.9, 0.9)
		wheels.append([n, m])
func kick() -> void: gkick = 1.0
func hit() -> void: hitt = 1.0
func stomp(k: float) -> void: hopv -= 2.2 * k; pitv += randf_range(-0.5, 0.5) * k; rollv += randf_range(-0.9, 0.9) * k
func bounce(k: float) -> void: hopv += k; rollv += randf_range(-1, 1) * k * 0.5; pitv += randf_range(-1, 1) * k * 0.3
func _look() -> void:
	if v.kind == "truck":
		if v.team != fam or v.gold != au:
			fam = v.team; au = v.gold; var c: Color = D.COL[fam] if fam >= 0 else Color(CARS[v.look % 7]).lerp(Color("c8b8a0"), 0.25); var c2: Color = D.COLD[fam] if fam >= 0 else Color("4a3a34"); D.tint(main_, [c, c2] if not au else [Color("ffc21a"), c2 if fam >= 0 else Color("b06a00")]); D.tint(inside, [c, c2]); for q in doors: D.tint(q, [c, c2])
			if cone: cone.queue_free(); cone = null
			if fam >= 0 and fam < 4: cone = D.mi("t_cone_" + D.FAMS[fam], body, Vector3(-0.35, 3.1, 1.95)); cone.scale = Vector3.ONE * 1.05
		var want := {}
		for p in v.parts: want[[p.t, p.s]] = true
		for k in parts.keys(): if not want.has(k): parts[k].queue_free(); parts.erase(k); if k[0] == "cannon": _guns()
		for k in want:
			if not parts.has(k):
				var sl: Array = D.SLOTS[k[0]][k[1]]; var m := D.mi("u_cannon_base" if k[0] == "cannon" else "u_" + k[0], body, sl[0], deg_to_rad(sl[1])); parts[k] = m; if k[0] == "motor": m.scale = Vector3.ONE * 0.75
				m.scale *= 0.1; var s1 := 1.0 if k[0] != "motor" else 0.75; create_tween().tween_property(m, "scale", Vector3.ONE * s1, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT); if k[0] == "cannon": D.mi("u_cannon_gun", m, Vector3(0, 0.62, 0)).name = "g"
		var tk := str(v.tubs.map(func(x): return x.f)) + v.sig + str(v.arms.map(func(x): return x.k))
		if tk != tubk:
			tubk = tk; for q in tubs: q.queue_free()
			tubs = []; var l: Array = v.tubs.map(func(x): return x.f); if v.sig != "": l.append(v.sig)
			for i in mini(7, l.size()): var m := D.mi("i_tub_" + l[i], store, Vector3(0.94, 1.43, -0.30 + i * 0.30)); m.scale = Vector3.ONE * 0.52; tubs.append(m)
			for i in mini(6, v.tubs.size()): var m := D.mi("i_tub_" + v.tubs[i].f, store, Vector3(0.87, 1.42 - 0.5 * (i / 2) if i < 4 else 1.92, 2.0 + 0.33 * (i % 2))); m.scale = Vector3.ONE * 0.55; tubs.append(m)
			for i in mini(4, v.arms.size()): var m := D.mi("w_" + v.arms[i].k, store, Vector3(-0.90, 1.32, 0.03 + i * 0.22)); m.basis = Basis(Vector3.RIGHT, PI / 2).scaled(Vector3.ONE * 0.58); tubs.append(m)
func _guns() -> void: pass
# ---- Innenraum: nur in der Nähe sichtbar
var inside: MeshInstance3D; var store := Node3D.new(); var doors: Array = []; var steer: MeshInstance3D; var glow: OmniLight3D; var dk := 0.0; var sw := 1.0; var close := false; var ego := false
func _inner() -> void:
	inside = D.mi("t_inside", body); body.add_child(store); _counter(); doors = [D.mi("t_door_l", body, Vector3(-0.42, 0.78, 3.36)), D.mi("t_door_r", body, Vector3(0.66, 0.78, 3.36))]; steer = D.mi("t_steer", body, Vector3(-0.54, 1.93, -1.93))
	glow = OmniLight3D.new(); glow.position = Vector3(0, 2.6, 0.5); glow.omni_range = 5.5; glow.light_color = Color("ffe2b0"); glow.light_energy = 1.3; body.add_child(glow)
# Auf dem Fensterbrett: Waffeln, Becher und Streuseldose zum Greifen
var shelf := {}
func _counter() -> void:
	for q in [["w", "i_cone", Theke.CONES], ["c", "i_cup", Theke.CUPS], ["s", "i_sprinkles", Theke.SHAKER]]:
		var n := Node3D.new(); n.position = q[2]; store.add_child(n); shelf[q[0]] = n
		if q[0] == "s": D.mi(q[1], n).scale = Vector3.ONE * 1.1; continue
		for i in 5: var m := D.mi(q[1], n, Vector3(0, 0.2 + i * 0.045 if q[0] == "w" else i * 0.05, 0), i * 0.7); if q[0] == "w": m.rotation.x = PI
func _in(dt: float, open: bool) -> void:
	inside.visible = close; store.visible = close; if close: shelf.w.visible = v.waffles > 0; shelf.c.visible = v.cups > 0; shelf.s.visible = v.spr > 0
	steer.visible = close; glow.visible = ego
	dk = lerpf(dk, 1.0 if open else 0.0, 1 - exp(-(11.0 if open else 6.0) * dt)); sw = v.swing if dk < 0.1 else sw; var da := (1.9 if sw > 0 else -1.35) * dk; doors[0].rotation.y = -da; doors[1].rotation.y = da
	steer.basis = Basis(Vector3.RIGHT, 1.1) * Basis(Vector3.UP, -v.st * 0.9)
# Lage des wackelnden Wagens, ohne Stauchung
func frame() -> Transform3D: var b := global_transform * body.transform; return Transform3D(b.basis.orthonormalized(), b.origin)
func update(dt: float, pos: Vector3, yaw: float, fx: Fx, near: bool, aim := Vector3.ZERO, gx := false, open := false) -> void:
	t += dt; position = pos; rotation.y = yaw; visible = true
	if v.dead != isdead:
		isdead = v.dead
		main_.set_instance_shader_parameter("flash", -1.0 if isdead else 0.0)
		for k in parts: parts[k].set_instance_shader_parameter("flash", -1.0 if isdead else 0.0)
		if cone: cone.set_instance_shader_parameter("flash", -1.0 if isdead else 0.0)
		if inside: for q in doors + [inside]: D.tint(q, [Color("2a2222"), Color("1a1616")]); q.set_instance_shader_parameter("flash", -1.0 if isdead else 0.0)
		if inside and isdead: store.visible = false; glow.visible = false; tubk = "x"
		if isdead: D.tint(main_, [Color("2a2222"), Color("1a1616")]); fam = -9
		elif v.kind in ["car", "moped"]: D.tint(main_, [Color(CARS[v.look % 7]), Color("3a3030")])
	if isdead:
		body.rotation.z = lerpf(body.rotation.z, 0.12, dt * 3); body.position.y = lerpf(body.position.y, -0.22, dt * 3)
		if cone: cone.visible = false
		if near and randf() < dt * 7: fx.p(pos + Vector3(randf_range(-0.8, 0.8), 1.8, randf_range(-1.5, 1.5)), Vector3(0.3, 2.2, 0), 1.6, 0.5, 1.5, Color("4a4040"), -0.5)
		if visible and time_dead > 25: visible = false
		time_dead += dt; return
	time_dead = 0.0
	if cone: cone.visible = not low
	for k in parts: if k[0] == "waffle": parts[k].visible = not low
	_look()
	if inside: _in(dt, open)
	if not near: return
	var acc := (v.vel - lastv) / maxf(dt, 0.001); lastv = lastv.lerp(v.vel, 1 - exp(-12 * dt)); var f := Vector2(-sin(yaw), -cos(yaw)); var r := Vector2(-f.y, f.x); var hz := 1.0 if v.kind in ["truck", "cool"] else 0.6
	var sp := v.vel.dot(f); var ta := clampf(-acc.dot(f) * 0.0022, -0.07, 0.07) * hz; var tr := clampf(-v.st * sp * 0.008 - v.vel.dot(r) * 0.012, -0.16, 0.16) * hz * (-1.0 if v.kind != "moped" else 1.6)
	pitv += ((-ta - pit) * 110 - pitv * 9) * dt; pit += pitv * dt; rollv += ((tr - roll) * 95 - rollv * 7) * dt; roll += rollv * dt; hopv += (-hop * 170 - hopv * 10) * dt; hop += hopv * dt; hop = clampf(hop, -0.2, 0.3)
	var idle := sin(t * 34) * 0.004 if v.seats[0] >= 0 else 0.0; var jig := 0.0
	if not v.sell.is_empty(): jig = absf(sin(t * 6.3)) * 0.05; roll += sin(t * 6.3) * 0.02 * dt * 20
	body.transform = Transform3D(Basis.from_euler(Vector3(pit, 0, roll)).scaled_local(Vector3(1, 1.0 + hop * 0.35 + jig * 0.4, 1)), Vector3(0, hop + idle + jig, 0))
	if cone: cone.rotation = Vector3(pit * 2.2 - pitv * 0.03, 0, roll * 2.0 - rollv * 0.04 + 0.03 * sin(t * 3))
	spin -= sp * dt / (0.53 if v.kind in ["truck", "cool"] else 0.38)
	for i in wheels.size(): wheels[i][0].rotation.y = -v.st * 0.48 if i < (2 if wheels.size() > 2 else 1) else 0.0; wheels[i][1].rotation.x = spin
	gkick = maxf(0, gkick - dt * 7); hitt = maxf(0, hitt - dt * 6); main_.set_instance_shader_parameter("flash", hitt * 0.5)
	for k in parts:
		if k[0] == "cannon":
			var g: Node3D = parts[k].get_node("g")
			if gx: var l := (global_transform.basis * body.transform.basis).inverse() * aim; g.rotation = Vector3(clampf(asin(clampf(l.normalized().y, -1, 1)), -0.5, 1.0), atan2(-l.x, -l.z), 0); g.position = Vector3(0, 0.62, 0) + g.basis.z * gkick * 0.3
			else: g.rotation = g.rotation.lerp(Vector3(0.15, sin(t * 0.5) * 0.2, 0), dt * 2)
	if lamp: lamp.light_energy = 2.5; lamp.light_color = Color("ff3030") if fmod(t * 2.4, 1.0) < 0.5 else Color("3060ff"); lamp.visible = v.seats[0] >= 0
	# Staub, Rauch, Familienspuren
	var back := pos - Vector3(f.x, 0, f.y) * v.hl
	if v.drift > 3.0 and randf() < dt * 26: fx.smoke(back + Vector3(r.x, 0, r.y) * randf_range(-1, 1) + Vector3(0, 0.15, 0), 1, 0.9, Color("e8dccb"), 0.6)
	if v.kind == "truck" and v.drift > 3.0 and v.drt > 0.55 and randf() < dt * 40: fx.p(back + Vector3(r.x, 0, r.y) * randf_range(-1.1, 1.1) + Vector3(0, 0.2, 0), fx.rv(1.5) + Vector3(0, 2.2, 0), 0.35, 0.13, 0.02, Color("6ae0ff") if v.drt < 1.2 else Color("ffb03a"), 10)   # Funken: Driftschub ist geladen
	elif sp > 15 and v.kind != "moped" and randf() < dt * 12: fx.smoke(back + Vector3(r.x, 0, r.y) * (0.9 if randf() < 0.5 else -0.9) + Vector3(0, 0.1, 0), 1, 0.6, Color("e8dccb"), 0.4)
	if v.boosting: for i in 2: fx.p(back + Vector3(r.x * (0.4 if i else -0.4), 1.05, r.y * (0.4 if i else -0.4)), Vector3(-f.x, 0.1, -f.y) * 9, 0.22, 0.4, 0.05, Color("ffd24a") if randf() < 0.5 else Color("ff7a2a"))
	if v.kind == "truck" and v.team >= 0 and v.team < D.N and randf() < dt * (3.0 + absf(sp) * 0.25):
		var top := pos + Vector3(0, 4.9, 0) + Vector3(-f.x, 0, -f.y) * 1.7; var c: Color = [Color("ff8a4a"), Color("3a2468"), Color("a8c83a"), Color("8aff4a"), Color("ffd75a"), Color("ff9ae0"), Color("8af4ea"), Color("e8f4ff")][v.team]; fx.p(top, Vector3(randfn(0, 0.3), 0.9, randfn(0, 0.3)), 0.9, 0.05, 0.24 if v.team != 3 else 0.02, c, -0.3)
	if v.hp < v.maxhp * 0.5 and randf() < dt * (3 + 12 * (1 - v.hp / v.maxhp * 2)): fx.p(pos + Vector3(f.x, 0, f.y) * (v.hl * 0.8) + Vector3(0, 1.6, 0), Vector3(0, 2.4, 0), 1.2, 0.25, 0.9, Color("55494a") if v.hp < v.maxhp * 0.25 else Color("c8bdb4"), -0.6)
	if v.freeze > 0 and randf() < dt * 14: fx.p(pos + fx.rv(1.3) + Vector3(0, 1.4, 0), fx.rv(2) + Vector3(0, 2, 0), 0.35, 0.09, 0.02, Color("ffe070"), 9)
var time_dead := 0.0
var au := false              # golden lackiert
func wetter(w: float) -> void: main_.set_instance_shader_parameter("wetter", w)
var low := false             # man selbst steht am Geschütz: hohe Deko ausblenden
