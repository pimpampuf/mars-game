extends Node
# Fährt die Kamera an vielen Orten durch viele Blickwinkel und prüft jedes Bild gegen die echten Netze: --test=kamera [--teil=fuss,wagen,...] [--n=Orte] [--out=Ordner]
# schnitt   die nahe Bildebene schneidet ein Netz (man sieht hinein)      innen    die Kamera steckt in einem Haus oder sieht nur Rückseiten
# figur     die Kamera steckt in einer deckenden Figur                    verdeckt feste Dinge zwischen Kamera und Blickpunkt
# sprung    die Kamera springt in einem Bild über 0,8 m näher oder weiter weg
const KIND := ["schnitt", "innen", "figur", "verdeckt", "sprung"]
var m; var out := "/tmp/kamera"; var cw: CamWelt; var sum := {}; var worst: Array = []; var last := Vector3.ZERO; var lastf := Vector3.ZERO; var fresh := true; var rng := RandomNumberGenerator.new(); var N := 60; var us := 0; var usmax := 0; var frames := 0; var box := PhysicsServer3D.convex_polygon_shape_create()
func _ready() -> void: m = get_parent(); out = m.autotest.get("out", out); N = int(m.autotest.get("n", "60")); m.fp = m.autotest.get("sicht", "") == "ich"; DirAccess.make_dir_recursive_absolute(out); run()
func frame(part: String, foc: Vector3, own := -1, dt := 1 / 60.0) -> void:
	m.view.ego = m.ego; m.view.update(dt, 1.0); var t := Time.get_ticks_usec(); m._camera(dt, 1.0); t = Time.get_ticks_usec() - t; us += t; usmax = maxi(usmax, t); frames += 1
	await judge(part, foc, own); sum[part][6] += t
func judge(part: String, foc: Vector3, own: int) -> void:
	var C: Camera3D = m.cam; var p := C.global_position; var g := C.global_transform; cw.sync(p); var bad := [0, 0, 0, 0, 0]; var ego: bool = m.ego >= 0
	# nahe Bildebene als kleine Pyramide
	var h := C.near * tan(deg_to_rad(C.fov) / 2); var w := h * 16.0 / 9.0; PhysicsServer3D.shape_set_data(box, PackedVector3Array([Vector3.ZERO, Vector3(-w, -h, -C.near), Vector3(w, -h, -C.near), Vector3(-w, h, -C.near), Vector3(w, h, -C.near)]))
	var q := PhysicsShapeQueryParameters3D.new(); q.shape_rid = box; q.transform = g; q.collision_mask = 7; if not cw.st.intersect_shape(q, 1).is_empty() or p.y < 0.1: bad[0] = 1
	# steckt in einem Gebäude, oder die meisten Blickstrahlen treffen zuerst Rückseiten
	for i in m.s.city.houses.size():
		var o: Array = m.s.city.houses[i]; var l: Vector3 = (p - o[0]).rotated(Vector3.UP, -o[1]); if o[3] > 1.0 and absf(l.x) < o[2].x - 1.0 and absf(l.z) < o[2].y - 1.0 and p.y < o[3] * 0.8: bad[1] = 1; why = "Haus " + str(o)
	var back := 0; var r := PhysicsRayQueryParameters3D.new(); r.collision_mask = 3; r.hit_back_faces = true; r.hit_from_inside = false
	for i in 9:
		var d := (g.basis * Vector3((i % 3 - 1) * w * 0.9, (i / 3 - 1) * h * 0.9, -C.near)).normalized(); r.from = p; r.to = p + d * 12.0; var c := cw.st.intersect_ray(r)
		if c and c.face_index >= 0:
			var F: PackedVector3Array = CamWelt.info[c.rid]; var T: Transform3D = PhysicsServer3D.body_get_state(c.rid, PhysicsServer3D.BODY_STATE_TRANSFORM); var j: int = c.face_index * 3
			if j + 2 < F.size() and (T.basis * (F[j + 2] - F[j]).cross(F[j + 1] - F[j])).dot(d) > 0: back += 1
	if back >= 5: bad[1] = 1; why = "Rückseiten"
	var pups: Array = m.view.pup + m.view.cu.values().map(func(x): return x.p) + m.view.city.dealers
	for u in pups: if u.visible and u.torso.transparency < 0.6 and CamRig.body_dist(u, p) < (0.12 if u.st.dead else 0.42): bad[2] = 1
	if not ego:
		var b: Array[RID] = []; b.assign(cw.bodies(own) if own >= 0 else []); r.exclude = b; r.collision_mask = 1; r.from = foc; r.to = p; if cw.st.intersect_ray(r): bad[3] = 1
		if not fresh and absf(p.distance_to(foc) - last.distance_to(lastf)) > 0.8: bad[4] = 1
	last = p; lastf = foc; fresh = false
	if not sum.has(part): sum[part] = [0, 0, 0, 0, 0, 0, 0]
	sum[part][5] += 1; for i in 5: sum[part][i] += bad[i]
	var k: int = bad[0] * 3 + bad[1] * 4 + bad[2] * 3 + bad[3]
	if DisplayServer.get_name() != "headless":
		if k > 0 and (worst.filter(func(x): return x[1].begins_with(part)).size() < 3) and randf() < 0.3: worst.append([k, part]); await _shot("%s_%s" % [part, "".join(range(4).filter(func(i): return bad[i]).map(func(i): return KIND[i].left(3)))])
	elif k > 0 and m.autotest.has("zeig") and sum[part][5] % 7 == 0: print("  ", part, " ", bad, " ", p, " foc ", foc, " ", why, " in ", _in(p), " weg ", _way(foc, p, own), " lift %.2f" % m.rig.lift, " yaw %.2f pitch %.2f dist %.2f" % [m.yaw, m.pitch, m.dist])
func _nm(q: Array) -> String:
	for x in q:
		for k in CamWelt.shapes: for f in CamWelt.shapes[k]: if f[2] == CamWelt.info[x.rid] and f[2].size(): return CamWelt.name_of(k)
	return "-" if q.is_empty() else "Hülle"
func _in(p: Vector3) -> String: var q := PhysicsShapeQueryParameters3D.new(); q.shape_rid = box; q.transform = Transform3D(m.cam.global_basis, p); return _nm(cw.st.intersect_shape(q, 1))
func _way(a: Vector3, b: Vector3, own: int) -> String:
	var r := PhysicsRayQueryParameters3D.create(a, b, 1); var l: Array[RID] = []; l.assign(cw.bodies(own) if own >= 0 else []); r.exclude = l; var c := cw.st.intersect_ray(r); return _nm([c] if c else []) + (" %.1f" % a.distance_to(c.position) if c else "")
var nr := 0; var why := ""
func _shot(nm: String) -> void:
	for i in 2: await get_tree().process_frame
	await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_jpg("%s/%02d_%s.jpg" % [out, nr, nm], 0.88); nr += 1
func cut() -> void: fresh = true; m.snapcam = true
# Orte dicht an Hindernissen
func tight(near := 0.95) -> Vector3:
	var c: City = m.s.city
	for i in 4000:
		var p := City.at(rng.randf() * TAU, sqrt(rng.randf()) * 182.0)
		if c.clear(p, 0.42) and not c.clear(p, near) and c.in_lager(p) < 0: return p
	return Vector3.ZERO
func stand(p: Vector3) -> void: var c: Chr = m.me; c.pos = p; c.vel = Vector3.ZERO; c.roof = -1; c.veh = -1; c.seat = -1; c.climb = 0; c.grounded = true; m.view.before_tick(); cut()
func turn(part: String, n: int, foc: Callable, own := -1, p0 := -0.7, p1 := 0.55) -> void:
	# eine Umdrehung in n Bildern, dabei hoch und runter schauen
	var a: float = rng.randf() * TAU
	for i in n: m.look_t = 0.0; m.yaw = wrapf(a + TAU * i / n, -PI, PI); m.pitch = lerpf(p0, p1, 0.5 + 0.5 * sin(i * TAU * 2.6 / n)); m.me.yaw = m.yaw; m.me.pitch = 0.0; await frame(part, foc.call(), own)
func run() -> void:
	await get_tree().create_timer(0.3).timeout; rng.seed = int(m.autotest.get("seed", "5")); seed(rng.seed); m.play(); m.set_process(false); m.set_physics_process(false); m.hud.visible = false; cw = m.rig.w if m.get("rig") else CamWelt.new(); if not m.get("rig"): cw.setup(m.view)
	var S: Sim = m.s; S.time = 200.0; var me: Chr = m.me; var c: City = S.city; var v: Veh = S.truck_of(m.my_team)
	var only: PackedStringArray = m.autotest.get("teil", "fuss,rennen,lager,dach,aussen,kanone,tot,ich,menue").split(","); var head := func() -> Vector3: return m.view.cpos(me, 1.0) + Vector3(0, 1.62, 0)
	for x in S.chrs: x.veh = -1; x.roof = -1; if x != me: x.pos = Vector3(-150, 0, 150) + Vector3(x.id % 6, 0, x.id / 6) * 1.2
	for x in S.vehs: x.seats = x.seats.map(func(_q): return -1)
	if "bilder" in only:
		# feste Beispiele zum Ansehen
		var ws: Array = c.houses.filter(func(h): return h[3] > 5.0); var h: Array = ws[7]; var sp := func(nm: String) -> void: for k in 40: await frame("Bilder", head.call())
		var q: Dictionary = c.spots[20]; v.pos = q.p; v.yaw = q.yaw
		stand(City.loc(h[0], h[1], 0.5, -h[2].y - 0.45)); m.yaw = h[1]; m.pitch = -0.1; me.yaw = m.yaw; await sp.call(""); await _shot("ruecken_an_wand"); m.yaw = h[1] + 1.2; await sp.call(""); await _shot("wand_schraeg"); m.yaw = h[1] + PI; me.yaw = m.yaw; m.pitch = 0.5; await sp.call(""); await _shot("hoch_schauen")
		stand(v.to_world(Vector3(-1.75, 0, 0.5))); m.yaw = v.yaw + PI / 2; me.yaw = m.yaw; m.pitch = -0.15; await sp.call(""); await _shot("am_wagen")
		S.chrs.filter(func(x): return x != me)[0].pos = me.pos + D.fwd(m.yaw) * -1.0 + D.right(m.yaw) * 0.6; await sp.call(""); await _shot("figur_vor_kamera")
		S._gate(0, true); for k in 30: m.view.city.update(0.1, me.pos)
		stand(c.lloc(0, Vector3(5.0, 0, 6.6))); m.yaw = c.lager[0].yaw + PI; me.yaw = m.yaw; await sp.call(""); await _shot("kuehlraum"); stand(c.lloc(0, Vector3(3.0, 0, 3.4))); m.yaw = c.lager[0].yaw + 0.5; me.yaw = m.yaw; await sp.call(""); await _shot("halle")
		m.outview = true; me.veh = v.id; me.seat = 0; var e: Array = ws[11]; v.pos = City.loc(e[0], e[1], 0, -e[2].y - 4.2); v.yaw = e[1]; m.yaw = v.yaw; m.pitch = -0.2; m.view.before_tick(); cut(); for k in 60: m.look_t = 0.0; await frame("Bilder", head.call(), v.id)
		await _shot("wagen_vor_wand"); m.outview = false; me.veh = -1; me.seat = -1
		var mt: Chr = S.chrs.filter(func(x): return x.team == me.team and x != me)[0]; mt.peer = 99; mt.roof = v.id; mt.lp = Vector3(0.1, 0.78, 1.0); mt.pos = v.to_world(mt.lp); me.roof = v.id; me.lp = Vector3(0.05, 0.78, 1.85); me.pos = v.to_world(me.lp); m.view.before_tick(); cut(); await sp.call(""); m.yaw = v.yaw; m.pitch = -0.1; await sp.call(""); await _shot("mitspieler_im_gang"); mt.roof = -1; me.roof = -1
		m.to_menu(); for z in 5:
			m.menu_a = z * 1.25 + 0.3; for k in 60: m.view.before_tick(); await frame("Bilder", m.camfoc)
			await _shot("menue")
	if "fuss" in only:
		for i in N: stand(tight()); me.aim = i % 3 == 0; await turn("zielen" if me.aim else "zu Fuß", 120, head)
		me.aim = false
		for i in N / 4:
			# neben Wagen und anderen Figuren
			var q: Dictionary = c.spots[rng.randi() % c.spots.size()]; v.pos = q.p; v.yaw = q.yaw; stand(v.to_world(Vector3([1.75, -1.75, 0.3, -0.2][i % 4], 0, [0.6, -1.0, 4.0, -4.0][i % 4]))); S.chrs[1].pos = me.pos + Vector3(0.9, 0, 0.2); S.chrs[2].pos = me.pos + Vector3(-0.3, 0, -1.6); m.view.before_tick(); await turn("am Wagen", 120, head)
	if "rennen" in only:
		for i in N / 2:
			var e: Dictionary = c.roads[rng.randi() % c.roads.size()]; var P: PackedVector3Array = e.pts; var sg := 1.0 if i % 2 else -1.0; var p := P[1]; cut(); stand(p)
			for j in 150:
				var u := j * 8.2 / 60 + 3.0; var k := clampi(int(u / 4.0), 0, P.size() - 2); var d := (P[k + 1] - P[k]).normalized(); p = P[k].lerp(P[k + 1], clampf(u / 4.0 - k, 0, 1)) + D.right(D.yaw_of(d)) * 7.6 * sg; p = c.push(p, 0.4, 0.0, 1.8)
				var old := me.pos; me.pos = p; me.vel = (p - old) * 60.0 if j else Vector3.ZERO; m.yaw = lerp_angle(m.yaw, D.yaw_of(d) + 0.7 * sin(j * 0.045), 0.15) if j else D.yaw_of(d); me.yaw = m.yaw; m.pitch = -0.1; m.view.before_tick(); await frame("rennen", head.call())
	if "lager" in only:
		for t in 2: S._gate(t, true)
		for i in N:
			var l := Vector3.ZERO; var up := i % 4 == 3
			for z in 500:
				l = Vector3(rng.randf_range(-9.2, 9.2), 2.9 if up else 0.0, rng.randf_range(4.4, 7.7) if up else rng.randf_range(-9.0, 7.7)); var w := c.lloc(i % 2, l); var pu := c.push(w, 0.42, l.y, 1.8); if Vector2(pu.x - w.x, pu.z - w.z).length() < 0.01: break
			stand(c.lloc(i % 2, l)); for k in 40: m.view.city.update(0.1, me.pos)
			await turn("Lager", 120, head)
	v = S.truck_of(m.my_team)
	var car := [v]
	var park := func() -> void:
		v = car[0]
		for z in 3000:
			var q: Dictionary = c.spots[rng.randi() % c.spots.size()]; v.pos = q.p + D.right(q.yaw) * rng.randf_range(-1, 5.5); v.yaw = q.yaw + rng.randf_range(-1.6, 1.6); v.vel = Vector2.ZERO
			if range(-3, 4).all(func(k): var w: Vector3 = v.to_world(Vector3(0, 0, k * 0.85)); return c.clear(w, v.hw)) and S.vehs.all(func(o): return o == v or o.pos.distance_to(v.pos) > 7.5): break
		m.view.before_tick(); cut()
	if "dach" in only:
		for i in N / 2: park.call(); me.veh = -1; me.roof = v.id; me.lp = Vector3([0.8, -0.8, 0.0][i % 3], 3.12, [0.0, 1.0, 2.9][i % 3]); await turn("auf dem Dach", 90, head)
	if "aussen" in only:
		m.outview = true
		for i in N: park.call(); me.roof = -1; me.veh = v.id; me.seat = 0; await turn("Wagen von außen", 90, func(): return v.pos + Vector3(0, 3.5, 0), v.id, -0.8, 0.2)
		for i in N / 2:
			var e: Dictionary = c.roads[rng.randi() % c.roads.size()]; var P: PackedVector3Array = e.pts; cut()
			for j in 110: var u := j * 16.0 / 60 + 3.0; var k := clampi(int(u / 4.0), 0, P.size() - 2); var d := (P[k + 1] - P[k]).normalized(); v.pos = P[k].lerp(P[k + 1], clampf(u / 4.0 - k, 0, 1)); v.yaw = lerp_angle(v.yaw, D.yaw_of(d), 0.1) if j else D.yaw_of(d); v.vel = v.fwd2() * 16.0; m.view.before_tick(); m.yaw = v.yaw if j == 0 else m.yaw; m.look_t = 9.0; await frame("Fahrt von außen", v.pos + Vector3(0, 3.5, 0), v.id)
		me.veh = -1; v.vel = Vector2.ZERO; var tr := v
		for x in S.vehs:
			if x.kind in ["car", "moped", "cool"] and x.pos.length() < 180: car[0] = x; me.veh = x.id; me.seat = 0; for k in 3: park.call(); await turn("Auto und Roller", 60, func(): return x.pos + Vector3(0, 1.7, 0), x.id, -0.8, 0.2)
			if sum.get("Auto und Roller", [0, 0, 0, 0, 0, 0])[5] > N * 90: break
		car[0] = tr; me.veh = v.id; me.seat = 1
		for i in N / 4: park.call(); me.veh = v.id; await turn("Verkauf von außen", 40, func(): return v.to_world(Vector3(1.6, 1.35, 0.9)), v.id)
		m.outview = false; me.veh = -1; me.seat = -1
	if "kanone" in only:
		if v.count("cannon") == 0: S._mount(v, "cannon"); S._mount(v, "waffle"); S._mount(v, "freezer")
		for i in N / 2: park.call(); me.roof = -1; me.veh = v.id; me.seat = 2; await turn("Kanone", 90, func(): return v.to_world(Vector3(0, 5.0, 0.3)), -1, -0.9, 0.9)
		me.veh = -1; me.seat = -1
	if "tot" in only:
		me.alive = false; m.watch = 0
		var tm: Array = S.chrs.filter(func(x): return x.team == me.team and x != me); var a: Chr = tm[0]
		for i in N / 2:
			park.call(); tm[1].alive = false; a.roof = -1; a.veh = -1; a.seat = -1; me.roof = -1; me.pos = tight(); var own := -1
			match i % 4:
				0: a.pos = tight()
				1: a.roof = v.id; a.lp = Vector3(0, 0.78, 1.5); a.pos = v.to_world(a.lp); own = v.id
				2: a.veh = v.id; a.seat = 0; own = v.id
				3: a.alive = false
			m.view.before_tick(); await turn("nach dem Tod", 60, func(): return v.pos + Vector3(0, 3.5, 0) if own >= 0 else m.view.cpos(a if a.alive else me, 1.0) + Vector3(0, 1.62, 0), own); a.alive = true
		me.alive = true; tm[1].alive = true; a.roof = -1; a.veh = -1; a.seat = -1
	if "ich" in only:
		park.call(); S.time = 300.0
		for i in 3: var x: Chr = S.chrs[[1, 2, 4][i]]; x.peer = 99; x.roof = v.id; x.lp = Veh.room([Vector3(0.1, 0, 0.2), Vector3(-0.3, 0, 1.6), Vector3(0.2, 0, 2.7)][i]); x.pos = v.to_world(x.lp); x.yaw = v.yaw + i * 2.0
		for i in N: me.veh = -1; me.seat = -1; me.roof = v.id; me.lp = Veh.room(Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-0.7, 3.1))); me.pos = v.to_world(me.lp); v.door = 999.0 if i % 3 == 0 else 0.0; m.view.before_tick(); cut(); await turn("im Wagen", 60, head, -1, -1.2, 0.95)
		me.roof = -1; me.veh = v.id
		for st in [0, 1]:
			me.seat = st
			for i in 4: m.remove_meta("bot_back"); m.set_meta("bot_back" if i == 3 else "nix", 1); cut(); await turn(["Fahrersitz", "Fenster"][st], 120, head, -1, -1.2, 0.95)
		m.remove_meta("bot_back"); me.veh = -1; me.seat = -1
	if "menue" in only:
		m.to_menu(); if not m.get("rig"): cw.setup(m.view)
		cut(); S = m.s; var was := -1
		for i in N * 150:
			m.view.before_tick(); S.tick(1 / 60.0); S.events.clear(); var tr = S.truck_of(int(m.menu_a * 0.8) % D.N); m.menu_a += 0.0016; if (tr.id if tr else -1) != was: fresh = true; was = tr.id if tr else -1
			if S.winner >= 0: break
			await frame("Menü", m.camfoc, was); if i % 400 == 0: await get_tree().process_frame
	var tot := [0, 0, 0, 0, 0, 0, 0]
	for k in sum:
		for i in 7: tot[i] += sum[k][i]
	sum["GESAMT"] = tot
	print("KAMERA %-18s %7s %8s %8s %8s %8s %8s %8s" % (["", "Bilder"] + KIND + ["ms"]))
	for k in sum: print("KAMERA %-18s %7d %8d %8d %8d %8d %8d %8.2f" % [k, sum[k][5], sum[k][0], sum[k][1], sum[k][2], sum[k][3], sum[k][4], sum[k][6] / 1000.0 / sum[k][5]])
	print("KAMERA Rechenzeit je Bild %.3f ms, höchstens %.1f ms" % [us / 1000.0 / maxi(1, frames), usmax / 1000.0]); print("FERTIG"); get_tree().quit()
