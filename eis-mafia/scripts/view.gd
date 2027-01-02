class_name View
extends Node3D
# Macht aus der Spielwelt (Sim) Bilder: Figuren, Wagen, Kunden, Sachen am Boden, und übersetzt Ereignisse in Effekte und Töne.
var s: Sim
var me: Chr = null
var fx := Fx.new()
var city := CityView.new()
var news := NewsView.new()
var pup: Array = []; var vv: Array = []
var items := {}; var proj := {}; var cu := {}; var pool: Array = []
var prev_c: Array = []; var prev_v: Array = []       # Zustand vor dem letzten Takt, für flüssige Zwischenbilder
var hud = null
var snd = null
var cam: Camera3D
var shake := 0.0
var landt := {}; var said := 0.0
var ice := {}                 # Figur -> [Eis, Restzeit] in der Hand
var arrow: MeshInstance3D
var vm: Ego = null
func setup(sim: Sim) -> void: s = sim; add_child(fx); add_child(city); city.setup(s); _sync(); news.setup(self); add_child(news)
func _sync() -> void:
	while pup.size() < s.chrs.size():
		var c: Chr = s.chrs[pup.size()]; pup.append(_chrpup(c)); pg.append(c.guest); prev_c.append([c.pos, c.yaw])
	for i in pg.size(): if pg[i] != s.chrs[i].guest: pg[i] = s.chrs[i].guest; if pg[i] != "-": pup[i].queue_free(); pup[i] = _chrpup(s.chrs[i])
	while vv.size() < s.vehs.size():
		var w := VehView.new(); add_child(w); w.setup(s.vehs[vv.size()]); vv.append(w); prev_v.append([w.v.pos, w.v.yaw])
var pg: Array = []            # wie die Figur gerade aussieht (Gäste wechseln)
func _chrpup(c: Chr) -> Puppet:
	var g := c.guest.split("|"); var p := Puppet.new(); add_child(p); p.stepcb = _step
	if g[0] in ["spion", "killer"]: var l := int(g[1]); p.setup_kunde(D.gast("team" + g[2] if g[0] == "spion" else "", l)); _dress(p, l)
	else: p.setup(D.FAMS[int(g[1])] if g[0] == "helfer" else D.FAMS[c.team] if c.team < D.N else "police")
	return p
func _dress(p: Puppet, look: int) -> void:
	if p.kind != "civn": return
	var sk := ["f2c39a", "e0a67e", "b97a52", "8a5638", "ffd9c0"]; var hr := ["3a2418", "6a4326", "c8924a", "1c1210", "a8502a", "e0b050", "8a8088"]; var cl := ["4a9a6a", "c8483a", "e88a9a", "3a8ac0", "7a5a9a", "d8862a", "e0b83a", "4aa8a0", "5a6fae", "8a6a4a"]; var ho := ["4a5a80", "3a3a44", "6a6a72", "8a7048", "4a5a4a", "6a4a5a"]
	for m in p.all: D.tint(m, [Color(cl[(look >> 3) % 10]), Color(ho[(look >> 6) % 6]), Color(sk[(look >> 9) % 5]), Color(hr[(look >> 11) % 7])])
func before_tick() -> void:
	for i in prev_c.size(): prev_c[i][0] = s.chrs[i].pos; prev_c[i][1] = s.chrs[i].yaw
	for i in prev_v.size(): prev_v[i][0] = s.vehs[i].pos; prev_v[i][1] = s.vehs[i].yaw
func vpos(v: Veh, a: float) -> Vector3: var o: Vector3 = prev_v[v.id][0]; return v.pos if o.distance_squared_to(v.pos) > 16 else o.lerp(v.pos, a)
var fp := false              # Ich-Sicht zu Fuß
var ego := -1                 # Wagen, in dem man gerade in Ich-Sicht steckt
func inpos(id: int, l: Vector3) -> Vector3: return (vv[id] as VehView).frame() * l
func cpos(c: Chr, a: float) -> Vector3:
	if s.box_of(c) >= 0: return inpos(s.box_of(c), s.seat_pos(s.vehs[c.veh], c.seat) if c.veh >= 0 else c.lp)
	if c.veh >= 0: var v: Veh = s.vehs[c.veh]; return vpos(v, a) + s.seat_pos(v, c.seat).rotated(Vector3.UP, lerp_angle(prev_v[v.id][1], v.yaw, a))
	if c.roof >= 0 and c.climb <= 0: var v: Veh = s.vehs[c.roof]; return vpos(v, a) + c.lp.rotated(Vector3.UP, lerp_angle(prev_v[v.id][1], v.yaw, a))
	var o: Vector3 = prev_c[c.id][0]; return c.pos if o.distance_squared_to(c.pos) > 9 else o.lerp(c.pos, a)
func _step(p: Puppet, run: float) -> void:
	if p.global_position.distance_squared_to(cam.global_position) > 900: return
	if run > 0.35 and p.st.pos.y < 0.3: fx.p(p.global_position + Vector3(0, 0.08, 0), Vector3(randfn(0, 0.4), 0.7, randfn(0, 0.4)), 0.32, 0.05, 0.17, Color("e6d6bd"), -0.2, 2)
	snd.at("step", p.global_position, -16 + run * 6, randf_range(0.9, 1.15), 18)
func update(dt: float, a: float) -> void:
	_sync(); var cp := cam.global_position; shake = maxf(0, shake - dt * 2.2)
	for v in s.vehs:
		var w: VehView = vv[v.id]; var p := vpos(v, a); var near := p.distance_squared_to(cp) < 14400; w.close = p.distance_squared_to(cp) < 1400; w.ego = ego == v.id; w.low = me != null and me.veh == v.id and me.seat == 2; var gu: Chr = s.chrs[v.seats[2]] if v.kind == "truck" and v.seats[2] >= 0 else null
		w.update(dt, p, lerp_angle(prev_v[v.id][1], v.yaw, a), fx, near, gu.aimdir() if gu else Vector3.ZERO, gu != null, v.door > s.time)
		if v.kind == "truck" and v.door > s.time and w.dk < 0.05 and w.close and not v.dead: snd.at("door", v.to_world(Vector3(0.1, 1.6, v.hl)), 0, randf_range(0.8, 0.95), 35); w.bounce(0.3)
	for c in s.chrs:
		var p: Puppet = pup[c.id]; var q := p.st; var pos := cpos(c, a); var d := pos.distance_squared_to(cp)
		if p.relo != p.rel or p.rel < 1: _nachladen(c, p, d)
		var v: Veh = s.vehs[c.veh] if c.veh >= 0 else null; var hid: bool = (v != null and v.kind != "moped" and v.kind != "truck") or (s.box_of(c) >= 0 and d > 1400) or (c == me and (ego >= 0 or fp)) or (ego >= 0 and me and c.team == me.team and c.alive and s.box_of(c) == ego and Vector2(pos.x - cp.x, pos.z - cp.z).length() < 0.62) or c.in_veh >= 0 or d > 22500 or (c.team < D.N and s.out[c.team] and not c.alive and false)
		p.visible = not hid
		if hid: q.pos = pos; p.rel = minf(1.0, p.rel + dt / p.reld); continue
		if c.guest == "-": p.visible = false; continue
		q.pos = pos; q.yaw = c.yaw; q.pitch = c.pitch; q.vel = c.vel; q.grounded = c.grounded or c.climb > 0; q.aim = c.aim; q.weapon = c.weapon if not c.guest.begins_with("spion") else ""; q.two = D.WEAPONS[c.weapon].two; q.roll = c.roll; q.climb = c.climb > 0; q.duck = c.duck; q.item = c.held if c.alive and c.veh < 0 else ""; q.fire = c.cool > 0 and c.weapon != "launcher" and c.act.is_empty() and D.WEAPONS[c.weapon].auto; q.held = c.held_by >= 0; q.sit = ""; q.steer = 0
		if c.climb <= 0: p.clh = 0.0
		elif p.clh == 0.0: p.clh = 1.2 if c.roof >= 0 else _ledge(c)   # wie hoch es geht, auch bei Mitspielern
		q.ch = p.clh
		if p.rel < 1 and not c.act.is_empty(): p.rel = 1.0
		q.act = c.act.get("k", ""); q.actp = c.act.t / maxf(0.01, c.act.d) if q.act != "" else 0.0
		if q.act == "revive" and c.items.has("defi"): q.act = "defi"
		q.carry = "" if c.carry.is_empty() else "corpse" if c.carry.k == "corpse" else c.carry.a; q.dead = not c.alive
		if c.roof >= 0 and c.climb <= 0: q.vel -= s.vehs[c.roof].vel3()
		if v:
			q.vel = Vector3.ZERO; q.grounded = true; var vy: float = lerp_angle(prev_v[v.id][1], v.yaw, a); q.steer = v.st
			if v.kind == "moped": q.sit = "drive" if c.seat == 0 else "ride"; q.yaw = vy
			elif c.seat == 0: q.sit = "drive"; q.yaw = vy; q.truck = true
			elif c.seat == Veh.BEI and v.kind == "truck": q.sit = "bei"; q.yaw = vy
			elif c.seat != 2: q.sit = "serve"; q.yaw = vy - PI / 2
			elif c.seat == 2: q.sit = "gun" if v.count("cannon") else ""
		elif c.held_by >= 0: q.pos = cpos(s.chrs[c.held_by], a); q.yaw = s.chrs[c.held_by].yaw
		p.head.visible = not (c == me and ego >= 0)
		if d < 3600 or Engine.get_frames_drawn() % 3 == c.id % 3: p.update(dt if d < 3600 else dt * 3)
		if not c.boost.is_empty() and randf() < dt * 14: fx.p(pos + Vector3(randfn(0, 0.3), randf() * 1.6, randfn(0, 0.3)), Vector3(0, 0.8, 0), 0.5, 0.1, 0.02, Color("fff04a") if c.boost.has("speed") else Color("ff7fa8") if c.boost.has("jump") else Color("9a5a36"))
	said -= dt; _landings(a)
	_items(dt); _proj(dt); _cust(dt); fx.update(dt); city.update(dt, cp); news.update(dt, cp)
# Landen: auf einem Wagendach scheppert es, der Wagen federt ein
func _landings(a: float) -> void:
	for c in s.chrs:
		if c.landed <= 0.0: continue
		var k: float = clampf(c.landed / 9.0, 0.0, 1.6); c.landed = 0.0
		if k < 0.35 or not c.alive: continue
		var p := cpos(c, a); if p.distance_squared_to(cam.global_position) > 3600: continue
		if c.roof >= 0 and not c.inside():
			vv[c.roof].stomp(k * 1.5); snd.at("stampf", p, 1 + k * 4, randf_range(0.9, 1.1), 60); var foe: bool = s.vehs[c.roof].team >= 0 and s.vehs[c.roof].team != c.team
			for i in 14: var w := i * TAU / 14; fx.p(p + Vector3(cos(w), 0.12, sin(w)) * 0.35, Vector3(cos(w), 0.25, sin(w)) * 4.5 * k, 0.4, 0.14, 0.34, Color("fff2e0"), -0.2, 5)
			if c == me:
				shake = minf(1, shake + 0.4 * k); hud.main.punch(-5.0 * k); if foe: fx.text(p + Vector3(0, 2.2, 0), "RUMS!", Ui.GOLD, 1.7)
			elif me and (me.veh == c.roof or me.roof == c.roof): shake = minf(1, shake + 0.3 * k)
		else:
			snd.at("thud", p, -6 + k * 4, 0.8, 25); fx.smoke(p + Vector3(0, 0.1, 0), 3 + int(k * 4), 0.6, Color("e6d6bd"), 0.4); if c == me and k > 0.8: shake = minf(1, shake + 0.2 * k)
func _nachladen(c: Chr, p: Puppet, d: float) -> void:
	var mine: bool = c == me and (ego >= 0 or fp) and vm != null; var r: float = vm.rel if mine else p.rel; var o := p.relo; p.relo = r
	if r <= o or d > 900 or not c.alive: return
	var q: Dictionary = Nachladen.W[c.weapon]; var at: Vector3 = vm.gun.global_transform * Vector3(0, 0.05, -0.15) if mine else p.gun.global_transform * Vector3(0, 0.05, -0.15); var k := 0.3 if mine else 1.0
	for w in Nachladen.events(c.weapon, o, r):
		match w:
			"raus":
				snd.at("whoosh", c.pos, -12, 1.5, 15)
				for i in 5: fx.p(at, (D.right(c.yaw) * randf_range(0.6, 1.6) + Vector3(0, randf_range(0.5, 1.6), 0)) * k, 0.5, 0.05 * k, 0.02 * k, [Color("e8c088"), Color("fff0dc")][i % 2], 7 * k)
			"rein":
				snd.at(q.snd, c.pos, -4, randf_range(0.95, 1.1), 20)
				for i in 7: fx.p(at + Vector3(0, 0.08 * k, 0), (fx.rv(0.7) + Vector3(0, 0.8, 0)) * k, 0.4, 0.045 * k, 0.01, Color.from_hsv(randf(), 0.55, 1.0) if c.weapon == "pistol" else {"rifle": Color("b8f0ff"), "smg": Color("ffb0d0")}.get(c.weapon, Color("fff0dc")), 6 * k)
			"zu": snd.at(q.end, c.pos, -6, 1.25, 22)
func _ledge(c: Chr) -> float:
	if c == me: return c.climb_to.y - c.climb_a.y
	for i in 5:
		var q := c.pos + D.fwd(c.yaw) * (0.5 + i * 0.16); var h: float = s.city.floor_y(Vector3(q.x, c.pos.y + 2.85, q.z), 0.0) - c.pos.y
		if h > 0.5: return h
	return 1.2
func _model(k: String) -> String:
	if k.begins_with("tub:"): return "i_tub_" + k.substr(4)
	if k.begins_with("part:"): var p := k.substr(5); return "u_cannon_gun" if p == "cannon" else "u_" + p
	return "w_" + k if D.WEAPONS.has(k) or k == "bomb" else "i_" + k
func _items(dt: float) -> void:
	var on := {}; var t := Time.get_ticks_msec() / 1000.0
	for g in s.ground:
		on[g.id] = true
		if not items.has(g.id):
			var n := Node3D.new(); n.position = g.pos; add_child(n); var m := D.mi(_model(g.k), n); var big: bool = g.k.begins_with("tub:") or g.k.begins_with("part:"); m.scale = Vector3.ONE * (1.0 if g.k.begins_with("tub:") else 0.6 if g.k == "part:waffle" else 0.8 if big else 1.0 if D.WEAPONS.has(g.k) or g.k == "bomb" else 2.0); m.visibility_range_end = 60; items[g.id] = [n, m, big, 0.0 if s.time > 3.0 else 1.0]
		var q: Array = items[g.id]
		if not q[2]: q[1].position.y = 0.45 + 0.08 * sin(t * 2.5 + g.id); q[1].rotation.y = t * 1.4 + g.id
		if q[3] < 1.0: q[3] = minf(1.0, q[3] + dt * 2.6); q[0].position.y = g.pos.y + 0.75 * (1.0 - q[3] * q[3]) + 0.18 * absf(sin(q[3] * PI * 2.0)) * q[3]   # fällt und hüpft
	for k in items.keys(): if not on.has(k): items[k][0].queue_free(); items.erase(k)
func _proj(dt: float) -> void:
	for k in proj.keys():
		var q: Dictionary = proj[k]; q.t += dt; q.v.y -= {"cannon": 4.0, "ball": 9.0, "bomb": 18.0}[q.k] * dt; q.p += q.v * dt
		if q.k == "bomb" and q.p.y < 0.2: q.p.y = 0.2; q.v = Vector3(q.v.x * 0.5, absf(q.v.y) * 0.35, q.v.z * 0.5)
		q.n.position = q.p; q.n.rotation += Vector3(6, 3, 0) * dt
		var c: Color = q.c
		if q.k == "bomb":
			if randf() < dt * 40: fx.p(q.p + Vector3(0, 0.4, 0), fx.rv(0.8) + Vector3(0, 1, 0), 0.3, 0.09, 0.02, Color("8fe8ff"), 4)
		else: fx.p(q.p, fx.rv(0.4), 0.35, 0.2 if q.k == "cannon" else 0.26, 0.02, c, 3)
		if q.t > 4.5: q.n.queue_free(); proj.erase(k)
func _cust(dt: float) -> void:
	var on := {}
	for k in s.cust:
		on[k.id] = true
		if not cu.has(k.id):
			var g := D.gast(k.odd, k.look); var p: Puppet = null
			for q in pool: if q.gast == g: p = q; pool.erase(q); break
			if p == null: p = Puppet.new(); add_child(p); p.setup_kunde(g)
			p.visible = true; p.first = true; p.st.dead = false; p.st.carry = ""; p.on_revive(); p.up = 1.0; _dress(p, k.look)
			cu[k.id] = {"p": p, "pos": k.p, "ice": [], "icet": 0.0, "bad": false, "again": false, "sad": false}; p.st.pos = k.p; p.hold_ice(-1); p.set_mood("")
		var c: Dictionary = cu[k.id]; var p: Puppet = c.p; var np: Vector3 = c.pos.lerp(k.p, 1 - exp(-14 * dt)); p.st.vel = (np - c.pos) / maxf(dt, 0.001); c.pos = np; p.st.pos = np; p.st.yaw = k.y; p.st.scared = k.st == 3; p.st.dead = k.st == 6; _ice(c, k, p, dt)
		var vis: bool = np.distance_squared_to(cam.global_position) < 6400; p.visible = vis
		if vis: p.update(dt)
	for id in cu.keys():
		if not on.has(id): cu[id].p.visible = false; pool.append(cu[id].p); cu.erase(id)
# Was ein Kunde mit seinem Eis macht: schlecken, bis es weg ist, oder das falsche Eis auf den Boden werfen
func _ice(c: Dictionary, k: Dictionary, p: Puppet, dt: float) -> void:
	p.hurryk = k.t / Sim.patience(k)
	if k.odd == "promi" and randf() < dt * 5: fx.p(c.pos + Vector3(randfn(0, 0.35), randf_range(0.4, 2.0), randfn(0, 0.35)), Vector3(0, 0.5, 0), 0.6, 0.07, 0.01, Color("fff2a0"), 0)
	if k.odd == "promi" and k.st < 3 and randf() < dt * 1.4:
		# Blitzlicht: aus der Ferne größer, damit man es aus rund 60 m noch sieht
		var at: Vector3 = c.pos + Vector3(randf_range(-1.6, 1.6), randf_range(1.2, 2.3), randf_range(-1.6, 1.6)); var far := clampf(at.distance_to(cam.global_position) / 14.0, 1.0, 5.0); fx.light(at, Color.WHITE, 3.0, 0.12, 6.0); fx.p(at, Vector3.ZERO, 0.1 if far < 1.5 else 0.16, 0.16 * far, 0.04 * far, Color.WHITE, 0)
	if k.st == 5 and randf() < dt * 14: fx.p(c.pos + Vector3(0, 0.1, 0), Vector3(randfn(0, 0.6), 0.8, randfn(0, 0.6)), 0.4, 0.22, 0.04, Color("efe3d2"), 0)
	if not c.ice.is_empty():
		c.icet += dt; var t_: float = c.icet; var end := 0.75 if c.bad else 1.15 if c.again else 30.0 if k.st == 5 else 7.0
		if t_ > end:
			if c.bad:
				var at: Vector3 = c.pos + D.fwd(k.y) * 0.7; snd.at("splat", at, -6, 1.3, 20); for i in 10: fx.p(at + Vector3(0, 0.15, 0), fx.rv(1.6) + Vector3(0, 1.6, 0), 0.5, 0.1, 0.02, D.FCOL[c.ice[1]], 8)
			c.ice = []; p.hold_ice(-1)
		else: p.hold_ice(c.ice[0], c.ice[1], 1.0 - 0.75 * clampf((t_ - 0.6) / (end - 0.6), 0, 1) if not c.bad else 1.0, c.ice[2] and t_ < end * 0.6)
	if k.st == 2: p.set_mood("nimmt")
	elif k.st == 4: p.set_mood("traurig" if c.sad else "sauer")
	elif k.st == 3 or k.st >= 5: p.set_mood("")
	elif k.odd == "oma2": p.set_mood("zaehlt")
	elif k.odd == "dieb2" and k.st == 1: p.set_mood("greift")
	elif not c.ice.is_empty(): pass
	elif k.st == 1: p.set_mood({"kontrolle": "mustert", "wankel": "waehlt", "wankel2": "waehlt", "eilig": "eilig", "influ": "filmt", "suff": "lallt", "suff2": "schlaeft", "dieb2": "greift"}.get(k.odd, "warten"))
	else: p.set_mood("")
func _mz(c: Chr) -> Vector3:
	var p: Puppet = pup[c.id]
	if c == me and (ego >= 0 or fp) and vm: return vm.muzzle(c.weapon)
	if p.gun.get_child_count(): return p.gun.global_transform * Vector3(0, 0.02, {"pistol": -0.58, "shotgun": -0.92, "smg": -0.85, "rifle": -1.6, "launcher": -0.9}.get(c.weapon, -0.6))
	return s.muzzle(c)
func add_shake(p: Vector3, k: float, r := 30.0) -> void: shake = minf(1.0, shake + k * clampf(1 - p.distance_to(cam.global_position) / r, 0, 1))
func event(e: Array) -> void:
	_sync()
	match e[0]:
		"shot":
			var c: Chr = s.chrs[e[1]]; var p: Puppet = pup[c.id]; p.on_shot(e[2]); if c == me and vm: vm.on_shot(e[2])
			var m := _mz(c); var col: Color = {"pistol": Color("ff6aa8"), "shotgun": Color("e8a848"), "smg": Color("fff2d0"), "rifle": Color("9ae8ff"), "launcher": Color("ff8ab0")}[e[2]]
			if c == me and hud: hud.kick(e[2])
			fx.light(m, Color("ffd890"), 2.2, 0.08, 6)
			var big: float = {"pistol": 1.0, "shotgun": 1.9, "smg": 0.9, "rifle": 1.6, "launcher": 1.7}[e[2]]; var ad := c.aimdir(); var far := m.distance_squared_to(cam.global_position) > 1600
			fx.p(m + ad * 0.12, ad * 2, 0.06, 0.34 * big, 0.12, Color("fff6c8"), 0)
			for i in (2 if far else 3 + int(big * 2)): fx.p(m, ad * randf_range(2, 7) * big + fx.rv(0.9 * big), 0.15, 0.17 * big, 0.03, col.lerp(Color.WHITE, 0.5), 0, 6)
			# leere Hülse: ein Streusel fliegt zur Seite raus
			if not far: fx.p(m - ad * 0.35, D.right(c.yaw) * randf_range(1.6, 2.8) + Vector3(0, randf_range(1.8, 3.0), 0) + c.vel * 0.6, 0.7, 0.07, 0.05, [Color("ff4a6a"), Color("ffd23c"), Color("4ac8ff"), Color("8aff6a")][randi() % 4], 14)
			if e[2] in ["shotgun", "rifle", "launcher"] and not far: fx.smoke(m + ad * 0.2, 2, 0.45, Color("fff2e6"), 0.7)
			for q in e[3]:
				if e[2] == "launcher": break
				if c != me and me and c.team != me.team and said <= 0:
					# Kugel zischt am Kopf vorbei
					var cp := cam.global_position; var near := Geometry3D.get_closest_point_to_segment(cp, m, q)
					if near.distance_to(cp) < 2.6 and near.distance_to(m) > 6: said = 0.12; snd.at("zisch", near, 2, randf_range(0.85, 1.25), 20)
				fx.tracer(m, q, col, 0.075 if e[2] == "rifle" else 0.05, 0.22 if e[2] == "rifle" else 0.09)
				var back: Vector3 = (m - q).normalized()
				if q.distance_to(m) < D.WEAPONS[e[2]].range - 1: fx.cream(q + back * 0.05, col, 3, 0.6); if randf() < 0.5: fx.splat(q + back * 0.01, Vector3.UP if q.y < 0.05 else back, col, 0.07)
			snd.at("shot_" + e[2], m, 0, randf_range(0.94, 1.06), 90)
		"cannon":
			var c: Chr = s.chrs[e[1]]
			pup[c.id].recv += 8
			if c.veh >= 0: vv[c.veh].kick(); vv[c.veh].pitv += 0.35
			if c == me and hud: hud.kick("cannon")
			snd.at("cannon", c.pos, 2, randf_range(0.93, 1.07), 110); fx.smoke(s.muzzle(c), 4, 0.8, Color("fff6e6"))
		"proj":
			var n := D.mi("w_bomb" if e[2] == "bomb" else "x_ball", self, e[3]); var c: Color = D.FCOL.get(e[5], Color("ff7a4a")) if e[2] != "ball" else Color("ff9ac0"); if e[2] != "bomb": n.scale = Vector3.ONE * (0.2 if e[2] == "cannon" else 0.24); D.tint(n, [c.lerp(Color.WHITE, 0.3)])
			proj[e[1]] = {"n": n, "k": e[2], "p": e[3], "v": e[4], "t": 0.0, "c": c}
		"proj-": _unproj(e[1])
		"boomp":
			var col := Color("fff2dc"); if proj.has(e[3]): col = proj[e[3]].c.lerp(Color.WHITE, 0.25)
			_unproj(e[3]); fx.boom(e[1], e[2], col); add_shake(e[1], 0.14 * e[2]); snd.at("splat" if e[2] < 2.5 else "bomb", e[1], 0 if e[2] < 3 else 3, randf_range(0.9, 1.1), 60 if e[2] < 2.5 else 150)
			if e[2] < 2.0 and e[1].y > 0.3: fx.splat(e[1], cam.global_position - e[1], col, 0.18)
		"melee":
			if me and e[1] == me.id and vm: vm.swing = 0.0
			pup[e[1]].on_melee(); snd.at("whoosh", s.chrs[e[1]].pos, -4, randf_range(0.9, 1.1), 25)
		"drop":
			pup[e[1]].on_throw(_model(e[2])); snd.at("whoosh", s.chrs[e[1]].pos, -8, 1.3, 20); if me and e[1] == me.id and vm: vm.on_drop()
		"knack": var vk: Veh = s.vehs[e[1]]; snd.at("clank" if randf() < 0.5 else "wrench", vk.to_world(Vector3(0, 1.4, vk.hl if vk.to_local(s.chrs[e[2]].pos).z > 0 else -1.0)), 2, randf_range(0.7, 0.9), 40); if vv.has(vk.id): vv[vk.id].bounce(0.18)
		"held":
			if e[2] != "": snd.at("streusel" if e[2] == "pills" else "pick", s.chrs[e[1]].pos, -7, 1.2, 15)
			pup[e[1]].rel = 1.0; if me and e[1] == me.id and vm: vm.rel = 1.0; vm.itk = 0.0
		"throw": pup[e[1]].on_throw(); snd.at("whoosh", s.chrs[e[1]].pos, -2, 0.8, 25)
		"reload":
			if me and e[1] == me.id and vm: vm.on_reload(s.reload_t(me))
			pup[e[1]].on_reload(s.reload_t(s.chrs[e[1]]))
		"hit":
			var c: Chr = s.chrs[e[1]]; var p: Puppet = pup[c.id]; var by: Chr = s.chrs[e[2]] if e[2] >= 0 else null; var dir := (c.pos - by.pos) if by else Vector3.UP; dir.y = 0; dir = dir.normalized(); p.on_hit(dir * clampf(e[3] * 0.09, 0.8, 3.0)); create_tween().tween_method(p.flash, 0.3 if c == me else 1.0, 0.0, 0.16); var hp := cpos(c, 1) + Vector3(0, 1.1, 0)
			for i in clampi(int(e[3] * 0.35), 4, 12): fx.p(hp + fx.rv(0.1), dir * randf_range(1.5, 5.5) + fx.rv(1.3) + Vector3(0, 1.6, 0), randf_range(0.3, 0.6), randf_range(0.09, 0.2), 0.02, Color("ff5a7a").lerp(Color.WHITE, randf() * 0.4), 13)
			if e[4]: fx.cream(hp + Vector3(0, 0.5, 0), Color("ffe27a"), 8, 0.9); snd.at("kopf", hp, 2, 1, 45)
			if e[3] > 20: fx.splat(Vector3(hp.x, 0, hp.z) + dir * 1.2, Vector3.UP, Color("ff8aa0"), 0.12)
			snd.at("hit", hp, -3, randf_range(0.9, 1.15), 35)
			if me and e[2] == me.id: fx.text(hp + Vector3(0, 0.9, 0), str(maxi(1, int(round(e[3])))), Color("ffd23c") if e[4] else Color.WHITE, 1.5 if e[4] else 1.0); hud.hitmark(e[4]); snd.ui("hitmark", -1 if not e[4] else 3, 1.0 if not e[4] else 1.4)
			if c == me: hud.hurt(s.chrs[e[2]].pos if e[2] >= 0 else c.pos, e[3]); shake = minf(1, shake + 0.12 + e[3] * 0.006)
		"die":
			var c: Chr = s.chrs[e[1]]; var kb: Chr = s.chrs[e[2]] if e[2] >= 0 else null; var kd := (c.pos - kb.pos).normalized() if kb else Vector3.ZERO; pup[c.id].on_die(c.vel + kd * 9); fx.cream(c.pos + Vector3(0, 1, 0), D.col(c.team), 22, 1.3); fx.splat(c.pos, Vector3.UP, D.col(c.team), 0.5); snd.at("die", c.pos, 2, randf_range(0.9, 1.1), 60); if me and e[2] == me.id: snd.ui("kill", 3); snd.ui("wumms", 0); hud.killmark(c.name); shake = minf(1, shake + 0.35); hud.main.punch(4.0); fx.text(c.pos + Vector3(0, 2.2, 0), ["ZACK!", "BÄM!", "SCHMELZ!", "PLATSCH!"][randi() % 4], D.col(c.team).lightened(0.35), 1.9)
			for i in 14: fx.p(c.pos + Vector3(0, 1, 0), kd * randf_range(2, 8) + fx.rv(2.2) + Vector3(0, 3.5, 0), randf_range(0.5, 1.0), 0.13, 0.03, [D.col(c.team), Color("fff2d8"), D.FCOL.get(D.FAMS[c.team] if c.team < D.N else "vanille", Color.WHITE)][i % 3], 14)
			if c.team < D.N and me and c.team == me.team and c != me: snd.ui("matedown", -2)
		"revive":
			var c: Chr = s.chrs[e[1]]; pup[c.id].on_revive(); fx.hearts(c.pos + Vector3(0, 0.8, 0)); fx.light(c.pos + Vector3(0, 1, 0), Color("ffe08a"), 4, 0.6); snd.at("revive", c.pos, 2, 1, 45)
		"heal": fx.hearts(s.chrs[e[1]].pos + Vector3(0, 0.6, 0)); snd.at("heal", s.chrs[e[1]].pos, -2, 1, 25)
		"eat": fx.cream(s.chrs[e[1]].pos + Vector3(0, 1.2, 0), D.FCOL[e[2]], 8, 0.6); snd.at("eat", s.chrs[e[1]].pos, -2, 1, 20)
		"vhit": vv[e[1]].hit(); fx.cream(e[2], Color("ffe0a0") if e[3] else Color("e8e0e0"), 4, 0.7); snd.at("clank" if e[3] else "thud", e[2], -4, randf_range(0.85, 1.2), 45)
		"crash":
			vv[e[1]].bounce(clampf(e[2] * 0.12, 0.5, 2.6))
			add_shake(e[3], clampf(e[2] * 0.035, 0.1, 0.6), 22)
			fx.smoke(e[3] + Vector3(0, 0.8, 0), 6, 1.0)
			snd.at("crash", e[3], clampf(e[2] * 0.6 - 10, -8, 4), randf_range(0.85, 1.15), 80)
			for i in 8: fx.p(e[3] + Vector3(0, 0.8, 0), fx.rv(3.5) + Vector3(0, 3, 0), 0.5, 0.1, 0.02, Color("ffd060"), 14)
		"boom":
			var v: Veh = s.vehs[e[1]]; fx.boom(v.pos + Vector3(0, 1.2, 0), 7.0, D.COL[v.team] if v.team >= 0 and v.team < D.N else Color("fff0d0")); fx.boom(v.pos + Vector3(0, 3.4, 0), 6.0, D.COL[v.team] if v.team >= 0 and v.team < D.N else Color("fff0d0")); add_shake(v.pos, 1.0, 60); snd.at("explode", v.pos, 6, 1, 260)
			for i in 26: fx.p(v.pos + Vector3(0, 1.5, 0), fx.rv(6) + Vector3(0, 8, 0), 1.4, 0.35, 0.05, [Color("fff0d0"), Color("ff9ac0"), Color("7a4326")][i % 3], 14)
		"partoff": var v: Veh = s.vehs[e[1]]; fx.smoke(v.to_world(D.SLOTS[e[2]][e[3]][0]), 8); snd.at("clank", v.pos, 4, 0.6, 70); if me and v.team == me.team: hud.leise("%s abgefallen!" % D.nice(e[2]), Color("ff9a5a"))
		"schub":
			var v: Veh = s.vehs[e[1]]; snd.at("schub", v.pos, 2, randf_range(0.95, 1.1), 60); vv[v.id].pitv += 0.9
			for i in 12: fx.p(v.to_world(Vector3(randf_range(-0.8, 0.8), 0.4, v.hl)), v.vel3() * 0.2 + fx.rv(1.6), 0.35, 0.3, 0.03, Color("ffb03a") if i % 2 else Color("fff0a0"), -1, 2)
			if me and me.veh == v.id: hud.main.punch(6.0)
		"serve":
			var c: Chr = s.chrs[e[1]]; var p: Puppet = pup[c.id]; p.hold_ice(e[4], e[3], 1.0, e[5]); p.on_give()
			if c == me and vm: vm.give = 0.0; vm.out.put(e[4], e[3], 1.0, e[5]); hud.main.theke.served()
			var k = cu.get(e[2]); var at: Vector3 = (k.pos if k else c.pos) + Vector3(0, 2.0, 0); var mine: bool = me != null and c.team == me.team
			if k:
				k.ice = [e[4], e[3], e[5]]; k.icet = 0.0; k.bad = not e[7]; k.again = e[9]; k.p.hold_ice(e[4], e[3], 1.0, e[5]); k.p.set_mood("schlingt" if e[9] else "nimmt")
				if e[9]: for q in s.cust: if q.id == e[2]: q.t = -1.2
			if e[7] and not e[9] and k and k.p.kind == "civd": get_tree().create_timer(1.6).timeout.connect(func(): if snd and is_instance_valid(k.p): snd.at("burp", k.pos + Vector3(0, 1.6, 0), 3, randf_range(0.85, 1.05), 40); fx.p(k.pos + Vector3(0, 1.75, 0), Vector3(0, 0.6, 0), 0.9, 0.2, 0.5, Color(0.75, 0.95, 0.55, 0.6), 0))
			if e[7] and e[6] == 0: snd.at("schleck", at, -2, randf_range(0.9, 1.15), 18)
			elif e[7]: fx.hearts(at); snd.at("coin", at, 0, 1, 30); snd.at("schleck", at, -2, randf_range(0.9, 1.15), 18)
			else: fx.smoke(at, 5, 0.6, Color("5a4a4a")); snd.at("wrong", at, 0, 1, 30)
			if mine and ego >= 0 and s.box_of(me) == c.veh: at.y -= 0.75   # sonst steht es am Fenster hinter den Anzeigen
			if mine and e[6] > 0:
				fx.text(at, "+%d $" % e[6], Color("8aff6a") if e[7] else Color("ff7a5a"), 1.3)
				if e[8] > 0: fx.text(at + Vector3(0, 0.45, 0), "%d $ Trinkgeld" % e[8], Ui.GOLD, 0.95)
		"omapay":
			var k = cu.get(e[2]); if k and me and me.team == e[1]: var at: Vector3 = k.pos + Vector3(0, 1.3 if ego >= 0 else 2.0, 0); snd.at("coin", at, 0, 0.9, 30); fx.hearts(at); fx.text(at, "+%d $" % e[3], Color("8aff6a"), 1.3)
		"chit":
			var k = cu.get(e[1]); var by: Chr = s.chrs[e[2]]
			if k:
				var hp: Vector3 = k.pos + Vector3(0, 1.1, 0); var dir: Vector3 = (k.pos - by.pos).normalized(); k.p.on_hit(dir * 1.5); create_tween().tween_method(k.p.flash, 1.0, 0.0, 0.16); snd.at("hit", hp, -3, 1, 35)
				for i in 7: fx.p(hp, dir * randf_range(1.5, 5) + fx.rv(1.3) + Vector3(0, 1.6, 0), 0.5, 0.15, 0.02, Color("ff5a7a"), 13)
				if by == me: fx.text(hp + Vector3(0, 0.9, 0), str(int(e[3])), Color.WHITE, 1.0); hud.hitmark(false); snd.ui("hitmark", -1)
		"cdie": var k = cu.get(e[1]); if k: k.ice = []; k.p.hold_ice(-1); k.p.on_die((k.pos - s.chrs[e[2]].pos).normalized() * 9); fx.cream(k.pos + Vector3(0, 1, 0), Color("ff9ac0"), 18, 1.2); snd.at("die", k.pos, 2, 1, 60)
		"poof": fx.smoke(e[1] + Vector3(0, 1, 0), 10, 1.2); snd.at("whoosh", e[1], 0, 0.7, 40)
		"thief": var k = cu.get(e[2]); if k: k.p.st.carry = e[3]; snd.at("warn", k.pos, 0, 1.3, 30); snd.at("clank", k.pos, 0, 1, 30)
		"reach": var k = cu.get(e[2]); if k: snd.at("whoosh", k.pos + Vector3(0, 1.3, 0), 0, 0.8, 20)
		"caught": var k = cu.get(e[2]); if k: k.p.st.carry = ""; fx.hearts(k.pos + Vector3(0, 2, 0)); snd.at("clank", k.pos, 0, 0.9, 30)
		"sleep": var k = cu.get(e[1]); if k: snd.at("schleck", k.pos, -2, 0.5, 20)
		"inspect": var k = cu.get(e[2]); if k and e[4] == "kontrolle": fx.text(k.pos + Vector3(0, 2.3, 0), "KONTROLLE!", Color("8aff6a") if e[3] else Color("ff5a4a"), 1.4); snd.at("order", k.pos, 0, 1.1 if e[3] else 0.6, 30)
		"fake": var k = cu.get(e[3]); if k: fx.text(k.pos + Vector3(0, 2.3, 0), "FALSCHGELD!", Color("ff5a4a"), 1.4); snd.at("wrong", k.pos, 0, 1, 40)
		"wake":
			var k = cu.get(e[1])
			for q in s.cust: if q.id == e[1]: q.t = e[2]
			if k: snd.at("order", k.pos, 0, 1.3, 25); fx.text(k.pos + Vector3(0, 2.1, 0), "Hä?!", Color("ffd23c"), 1.2)
		"bonk": var k = cu.get(e[1]); if k: snd.at("clank", e[2] + Vector3(0, 1.4, 0), 4, 0.7, 40); fx.text(e[2] + Vector3(0, 2.2, 0), "BONK!", Color("ffd23c"), 1.6); k.p.on_hit((k.pos - e[2]).normalized() * 2.5); for i in 8: fx.p(e[2] + Vector3(0, 1.7, 0), fx.rv(2.0) + Vector3(0, 1.5, 0), 0.8, 0.12, 0.02, Color("ffe060"), 4)
		"away": var k = cu.get(e[2]); if k: k.sad = true; snd.at("wrong", k.pos, -8, 1.3, 20)
		"change":
			var k = cu.get(e[1])
			for q in s.cust: if q.id == e[1]: q.t = 0.0
			if k and me: snd.at("order", k.pos, -2, 0.75, 25); if s.box_of(me) >= 0 and me.pos.distance_to(k.pos) < 5: hud.leise("Doch lieber was anderes!", Ui.GOLD)
		"order": var k = cu.get(e[1]); if k and me: snd.at("order", k.pos, -4, randf_range(0.9, 1.2), 25)
		"enter": snd.at("door", s.vehs[e[2]].pos, -3, randf_range(0.9, 1.1), 30); vv[e[2]].bounce(0.5)
		"door": if e[1] >= 0: vv[e[1]].bounce(0.45)
		"luke": snd.at("door", s.vehs[e[2]].pos + Vector3(0, 3, 0), -2, 1.25, 30)
		"boarded": var v: Veh = s.vehs[e[1]]; snd.at("clank", v.pos, 2, 0.8, 50); vv[v.id].bounce(1.0); if me and v.team == me.team: snd.ui("warn", 0)
		"music", "stopdone": pass
		"horn": snd.at("horn", s.vehs[e[1]].pos, 0, [0.9, 0.7, 1.05, 1.2, 1.0][maxi(0, s.vehs[e[1]].team)], 90)
		"mount": snd.at("wrench", s.vehs[e[1]].pos, 0, 1, 50)
		"repaired": snd.at("wrench", s.vehs[e[1]].pos, 0, 1.2, 50); fx.smoke(s.vehs[e[1]].pos + Vector3(0, 2, 0), 8)
		"buy", "loaded", "pick", "grab", "got": if me and e[1] == me.id: snd.ui("buy" if e[0] == "buy" else "pick", -4)
		"gate": snd.at("gate", s.city.lager[e[1]].door, 2, 1, 60)
		"trap": snd.at("gate", s.city.lager[e[1]].door, 6, 0.8, 90); fx.smoke(s.city.lager[e[1]].door, 14, 1.4)
		"alarm": if e[3]: snd.at("alarm", s.city.lager[e[1]].door, 4, 1, 160)
	hud.event(e)
func _unproj(id: int) -> void: if proj.has(id): proj[id].n.queue_free(); proj.erase(id)
