extends Node
# Bewegung im echten Spiel mit echten Tasten: --test=beweg [--bilder=Ordner]
var m; var bad := 0; var dir := ""; var n := 0
func _ready() -> void: m = get_parent(); dir = m.autotest.get("bilder", ""); _run()
func ok(x: bool, t: String) -> void: print("ok " if x else "FEHLER ", t); if not x: bad += 1
func w(k: int) -> void: for i in k: await get_tree().physics_frame
func key(k: Key, d: bool) -> void: var e := InputEventKey.new(); e.keycode = k; e.physical_keycode = k; e.pressed = d; Input.parse_input_event(e)
func tap(k: Key) -> void: key(k, true); await w(2); key(k, false); await w(2)
func pic(t: String) -> void:
	if dir == "": return
	await get_tree().process_frame; await RenderingServer.frame_post_draw; n += 1; get_viewport().get_texture().get_image().save_jpg("%s/%02d_%s.jpg" % [dir, n, t])
func _run() -> void:
	await w(10); m.fp = false; m.play(); await w(30); m.capture(true); var c: Chr = m.me; var s: Sim = m.s
	for o in s.chrs: if o.team != c.team: o.hp = 100; o.set_meta("ruhe", true)
	# freier Platz auf der Straße
	var p := Vector3.ZERO; for q in s.city.spots: if s.city.push(q.p, 2.5, 0, 2).distance_to(q.p) < 0.01 and q.p.distance_to(c.pos) < 120: p = q.p; break
	c.veh = -1; c.roof = -1; c.pos = p; c.vel = Vector3.ZERO; m.yaw = s.city.road_near(p + Vector3(6, 0, 0)).signed_angle_to(p, Vector3.UP) * 0.0; await w(20); await pic("stehen")
	for o in s.chrs: if o.team != c.team: o.pos = Vector3(150, 0, 0); o.alive = false
	if m.autotest.get("teil", "") == "waffen":
		m.fp = true; m.pitch = 0.0
		for q in D.WEAPONS:
			c.weapon = q; c.mag = 5; c.cool = 0; c.reload_t = 0; m.remove_meta("bot_in"); await w(16); await pic(q); m._fire(); await w(2); await pic(q + "_schuss"); m.set_meta("bot_in", {"aim": true}); await w(22); await pic(q + "_zielen")
		m.remove_meta("bot_in"); c.weapon = "pistol"; c.carry = {"k": "tub", "a": "vanille" if D.FLAV.has("vanille") else D.FLAV.keys()[0], "n": 5}; await w(20); await pic("kuebel"); c.carry = {}; print("FERTIG, Fehler: ", bad); get_tree().quit(); return
	if m.autotest.get("teil", "") == "klettern": await _klettern(c, s); return
	key(KEY_W, true); await w(12); ok(Vector2(c.vel.x, c.vel.z).length() > 5.2, "läuft nach 0,2 s fast voll: %.1f" % Vector2(c.vel.x, c.vel.z).length()); key(KEY_SHIFT, true); await w(12); ok(c.speed() > 8.9, "rennt"); await pic("rennen")
	await tap(KEY_C); ok(c.roll > 0, "C beim Rennen rollt"); await w(6); await pic("rolle"); await w(40); key(KEY_SHIFT, false); key(KEY_W, false); await w(20); ok(Vector2(c.vel.x, c.vel.z).length() < 0.3, "steht nach 0,3 s")
	await tap(KEY_C); ok(c.duck and c.eye().y - c.pos.y < 1.1, "C duckt"); key(KEY_W, true); await w(20); await pic("ducken"); ok(Vector2(c.vel.x, c.vel.z).length() < 3.6, "geduckt langsam"); key(KEY_W, false); await tap(KEY_C); ok(not c.duck, "C steht auf")
	await tap(KEY_V); await w(10); ok(m.fp and m.fpnow() and m.vm.visible, "V schaltet Ich-Sicht"); await pic("ego"); ok(not m.view.pup[c.id].visible, "eigene Figur unsichtbar")
	key(KEY_W, true); key(KEY_SHIFT, true); await w(25); await pic("ego_rennen"); key(KEY_SHIFT, false); key(KEY_W, false); await w(15)
	var mag := c.mag; m._fire(); await w(3); await pic("ego_schuss"); ok(c.mag == mag - 1, "schießt in Ich-Sicht"); m.set_meta("bot_in", {"aim": true}); await w(20); await pic("ego_zielen"); m.remove_meta("bot_in"); c.mag = 3; await tap(KEY_R); await w(12); ok(c.reload_t > 0, "lädt nach"); await pic("ego_nachladen"); await w(90)
	await tap(KEY_Q); ok(c.melee_t > 0, "Q schlägt"); await w(6); await pic("ego_loeffel"); await w(40)
	await _klettern(c, s)
func _klettern(c: Chr, s: Sim) -> void:
	# Klettern: niedriges Hindernis suchen
	var ct := s.city; var done := false
	for i in ct.bx.size():
		if not ct.on[i] or ct.y0[i] > 0.1 or ct.y1[i] < 0.6 or ct.y1[i] > 1.4 or ct.hx[i] < 1.0 or ct.hz[i] > 0.3: continue
		var d := Vector3(ct.bs[i], 0, ct.bc[i]); var from := Vector3(ct.bx[i], 0, ct.bz[i]) - d * 1.3; if ct.push(from, 0.4, 0, 1.8).distance_to(from) > 0.01 or ct.in_lager(from) >= 0: continue
		for fpx in [true, false]:
			m.fp = fpx; c.pos = from; c.vel = Vector3.ZERO; c.climb = 0; m.yaw = D.yaw_of(d); m.pitch = -0.15; await w(20); key(KEY_W, true); await w(8); key(KEY_SPACE, true); await w(4); var cl := c.climb > 0; await w(5); await pic("klettern"); key(KEY_SPACE, false); await w(25); key(KEY_W, false); await w(10); ok(cl, "klettert über %.1f m" % ct.y1[i]); ok((c.pos - from).dot(d) > 2.0, "ist drüben: %.1f m" % (c.pos - from).dot(d))
		done = true; break
	ok(done, "Hindernis gefunden"); m.fp = true
	# Einsteigen und Aussteigen in Ich-Sicht
	var v := s.truck_of(c.team); m.cmd(["act", "back", null]); s.enter(c, v, 0) if s.has_method("enter") else null; await w(20); await pic("nach_einsteigen"); print("FERTIG, Fehler: ", bad); get_tree().quit()
