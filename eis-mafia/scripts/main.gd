extends Node3D
# Ablauf: Menü, Runde, Kamera, Eingaben.
var s: Sim; var view: View; var me: Chr = null
var hud: Hud; var net: Net; var snd: Snd; var menu: Menu
var cam: Camera3D
var my_name := "Boss"; var my_team := 0; var skill := 1; var fill := true; var sens := 1.0; var vol := 0.8; var gfx := 1; var quality: Quality
var yaw := 0.0; var pitch := -0.1; var dist := 4.0; var fov := 70.0; var mode := "menu"
var watch := 0; var look_t := 0.0; var recoil := 0.0; var paused := false; var flav := 0; var campos := Vector3.ZERO; var camfoc := Vector3.ZERO; var snapcam := true
var firing := false; var hot_t := 0.0; var autotest := {}; var climbfix := 0.0; var ended := false; var menu_a := 0.0
var bomb_t := 0.0; var rig := CamRig.new(); var menu_tr := -1
# ---- Ich-Sicht im Eiswagen
var theke := Theke.new(); var glance := Vector3.INF; var vm := Ego.new(); var ego := -1; var egoseat := -9; var vyl := 0.0; var outview := false; var backk := 0.0; var backt := 0.0; var walkt := 0.0
var tipps := false; var aimtog := false; var aimon := false; var aimwas := false; var schlag := "zufall"; var letzte := ""; var devon := false          # Entwicklermodus gewählt (gilt, wenn ich Gastgeber bin)
var fp := false; var eyey := 1.55; var fpdip := 0.0     # Ich-Sicht zu Fuß, mit V umschaltbar
func fpnow() -> bool: return fp and ego < 0 and mode == "game" and me != null and me.alive and me.veh < 0 and s.box_of(me) < 0 and me.held_by < 0
func ego_veh() -> int: return s.box_of(me) if s and me and me.alive and mode == "game" and not (outview and me.veh >= 0 and not me.at_window()) else -1
func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS; quality = Quality.new(); quality.main = self; load_cfg(); add_child(quality); cam = Camera3D.new(); cam.far = 900; cam.near = CamRig.NEAR; add_child(cam); cam.make_current(); cam.add_child(vm); vm.visible = false; var al := AudioListener3D.new(); cam.add_child(al); al.make_current()
	net = Net.new(); net.name = "Net"; net.main = self; add_child(net)
	var cl := CanvasLayer.new(); add_child(cl); hud = Hud.new(); hud.main = self; cl.add_child(hud); menu = Menu.new(); menu.main = self; cl.add_child(menu)
	snd = Snd.new(); add_child(snd); apply_cfg(); to_menu()
	var a := OS.get_cmdline_user_args()
	for q in a: if q.begins_with("--"): var kv := q.substr(2).split("="); autotest[kv[0]] = kv[1] if kv.size() > 1 else "1"
	if autotest.has("test"): add_child(load("res://tools/%s.gd" % {"net": "nettest", "halt": "halttest", "item": "itemtest", "find": "findtest", "verkauf": "verkauftest", "theke": "thekenbilder", "perf": "perftest", "karte": "kartentest", "kamera": "kameratest", "beweg": "bewegbild", "neu": "neutest", "bots": "botbild", "news": "newstest"}.get(autotest.test, "playtest")).new())
func _exit_tree() -> void: rig.w.finish()
func load_cfg() -> void:
	var c := ConfigFile.new(); if c.load("user://einstellungen.cfg") != OK: return
	my_name = c.get_value("a", "name", my_name); my_team = c.get_value("a", "team", 0); skill = c.get_value("a", "skill", 1); fill = c.get_value("a", "auffuellen", true); schlag = c.get_value("a", "schlagzeile", "zufall"); letzte = c.get_value("a", "letzte", ""); sens = c.get_value("a", "sens", 1.0); fp = c.get_value("a", "ichsicht", false); tipps = c.get_value("a", "tipps", false); aimtog = c.get_value("a", "zielumschalten", false); vol = c.get_value("a", "vol", 0.8); gfx = c.get_value("a", "grafik", 1); quality.show_fps = c.get_value("a", "fps", true); quality.r.h = c.get_value("a", "hoehe", 1080.0); devon = c.get_value("a", "dev", false); Tasten.load_cfg(c)
func save_cfg() -> void:
	var c := ConfigFile.new(); for k in [["name", my_name], ["team", my_team], ["skill", skill], ["auffuellen", fill], ["schlagzeile", schlag], ["letzte", letzte], ["sens", sens], ["ichsicht", fp], ["dev", devon], ["tipps", tipps], ["zielumschalten", aimtog], ["vol", vol], ["grafik", gfx], ["fps", quality.show_fps], ["hoehe", quality.r.h if gfx == 1 else 1080.0]]: c.set_value("a", k[0], k[1])
	Tasten.save_cfg(c)
	c.save("user://einstellungen.cfg")
func apply_cfg() -> void: AudioServer.set_bus_volume_db(0, linear_to_db(maxf(0.0001, vol))); quality.apply(gfx, view)
func _clear() -> void:
	if view: rig.w.drop(); view.queue_free(); view = null
	s = null; me = null; ego = -1; vm.visible = false; ended = false; paused = false; snapcam = true
func _world(sim: Sim) -> void: s = sim; view = View.new(); view.cam = cam; view.hud = hud; view.snd = snd; view.vm = vm; add_child(view); view.setup(s); rig.setup(view); snd.s = s; apply_cfg()
# Bots, die hinter dem Menü spielen
func _backdrop() -> void: _clear(); var q := Sim.new(); q.start(randi(), [], 1); q.time = 185.0; _world(q)
func to_menu(msg := "") -> void:
	net.stop(); _backdrop(); mode = "menu"; hud.visible = false; Input.mouse_mode = Input.MOUSE_MODE_VISIBLE; menu.open("main", msg); snd.play_music("menu", -9); net.listen()
func fail(why: String) -> void: to_menu(why)
func play(online := false) -> void:
	_clear(); var q := Sim.new(); q.my_peer = 1; var pl: Array = [{"peer": 1, "name": my_name, "team": my_team}]; if online: pl.append_array(net.lobby_players())
	q.start(randi(), pl, skill, fill); q.dev = devon; var nn := News.pick(schlag, letzte) if not autotest.has("test") else str(autotest.get("news", "")); News.begin(q, nn)
	if nn != "" and not autotest.has("test"): letzte = nn; save_cfg()
	_world(q); me = s.chrs.filter(func(c): return c.peer == 1)[0]; _begin(); net.s = null
	if online: net.begin(s)
# Aus einer Runde allein ein Spiel machen, dem Freunde beitreten können
func open_online() -> void:
	if s == null or not s.host or net.online(): return
	if net.host(): net.begin(s); paused = false; menu.open("pause")
	else: hud.leise("Das Spiel konnte nicht geöffnet werden.", Color("ffd23c")); resume()
func start_client(sk: int, id: int, pos: Vector3, st: Dictionary, tm: float) -> void:
	_clear(); var q := Sim.new(); q.host = false; q.my_peer = multiplayer.get_unique_id(); q.start(1, [], sk); q.chrs.resize(st.keys().filter(func(k): return k.length() > 1 and k[0] == "c" and k.substr(1).is_valid_int()).size()); q.send_fn = net.cmd; q.time = tm; net.s = q; net.apply(st); _world(q); me = s.chrs[id]; me.pos = pos; _begin()
func _begin() -> void:
	mode = "game"; view.me = me; hud.start(); hud.visible = true; menu.close(); vm.setup(D.FAMS[me.team]); ego = -1; egoseat = -9; outview = false; yaw = me.yaw; pitch = -0.12; snapcam = true; snd.play_music("", 0); capture(true)
func capture(on: bool) -> void: Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if on and autotest.get("test", "verkauf") in ["verkauf", "theke"] else Input.MOUSE_MODE_VISIBLE
func lobby_list(l: Array) -> void: menu.lobby(l)
func cmd(a: Array) -> void:
	if s.host: s.command(me, a)
	else: net.cmd(a)
func ui_open() -> bool: return menu.visible or hud.panel != null
func _physics_process(dt: float) -> void:
	if s == null or paused: return
	view.before_tick()
	if mode == "game": _input_tick(dt)
	if net.online(): net.follow(dt)
	s.tick(dt)
	var evs: Array = s.events if s.host else net.evq
	if not s.host: _client_ev(evs)
	for e in evs: view.event(e)
	if net.online(): net.tick(dt, evs)
	if s.host: s.events = []
	else: net.evq = []; s.events = []
	if mode == "menu" and s.winner >= 0: _backdrop()   # nicht to_menu(): Das würde eine wartende Lobby schließen
func _client_ev(evs: Array) -> void:
	for e in evs:
		match e[0]:
			"pos":
				var c: Chr = s.chrs[e[1]]
				if c == me: c.pos = e[2]; c.roof = e[3]; c.lp = e[4]; c.vel = e[5]; c.climb = 0; c.roll = 0
				net.target.erase(e[1])
			"knock": s.apply_knock(s.chrs[e[1]], e[2])
			"luke": if e[1] == me.id: s.up_hatch(me, s.vehs[e[2]])
			"devpos": var w: Veh = s.vehs[e[1]]; w.pos = e[2]; w.yaw = e[3]; w.vel = Vector2.ZERO; net.vtarget.erase(e[1])
			"respawn": s.vehs[e[1]].pos = s.vehs[e[1]].home; s.vehs[e[1]].yaw = s.vehs[e[1]].home_yaw; net.vtarget.erase(e[1])
func key(k: Key) -> bool: return Input.is_physical_key_pressed(k)
func act(a: String) -> bool: return Tasten.down(a)
func aim_point() -> Vector3:
	var o := cam.global_position; var d := -cam.global_basis.z; var skip := 0.05 if ego >= 0 or fpnow() else maxf(0.2, (me.pos + Vector3(0, 1.4, 0) - o).dot(d)); var h := s.trace(o + d * skip, d, 150.0, me); return h.p
func aim_dir() -> Vector3: return (aim_point() - s.muzzle(me)).normalized()
func _input_tick(dt: float) -> void:
	var f := 0.0; var r := 0.0; var ok := not ui_open() and me.alive
	if ok: f = float(act("vor") or key(KEY_UP)) - float(act("back") or key(KEY_DOWN)); r = float(act("rechts") or key(KEY_RIGHT)) - float(act("links") or key(KEY_LEFT))
	if autotest.has("test") and has_meta("bot_in"): var bi: Dictionary = get_meta("bot_in"); f = bi.get("f", 0.0); r = bi.get("r", 0.0)
	var lmb := ok and act("fire") and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED; var rmb := ok and (act("aim") or act("aim2"))
	# Zielen umschalten statt halten: einmal drücken an, noch einmal aus
	if aimtog:
		if rmb and not aimwas: aimon = not aimon
		aimwas = rmb; if not ok or me.veh >= 0 or me.held != "" or me.sprint and f > 0 and not aimon: aimon = false
		rmb = ok and aimon
	if autotest.has("test") and has_meta("bot_in"): lmb = get_meta("bot_in").get("fire", false); rmb = get_meta("bot_in").get("aim", false)
	me.fire = false; hot_t = maxf(0, hot_t - dt); me.thr = 0; me.steer = 0; me.hb = false; me.nitro = false
	if not me.alive: me.mv = Vector3.ZERO; return
	if me.veh >= 0:
		me.mv = Vector3.ZERO
		if me.seat == 0:
			me.thr = f; me.steer = r; me.hb = ok and act("jump"); me.nitro = ok and act("sprint"); if f != 0 or r != 0 or me.hb: hud.did("drive")
			me.yaw = s.vehs[me.veh].yaw; me.pitch = 0; me.aim = false
		else:
			me.yaw = lerp_angle(me.yaw, yaw, 0.5); me.pitch = pitch; me.aim = me.seat == 2
			if ego >= 0 and me.at_window():
				# loslaufen heißt: vom Fenster weg
				walkt = walkt + dt if absf(f) + absf(r) > 0 else 0.0
				if walkt > 0.4: walkt = -0.4; cmd(["act", "back", null])
			if lmb and s.gunner(me) or (lmb and s.vehs[me.veh].kind == "moped"): _fire()
		return
	var fw := D.fwd(yaw); var rt := D.right(yaw); me.mv = (fw * f + rt * r).limit_length(1.0)
	me.sprint = ok and act("sprint") and f > 0; if autotest.has("test") and has_meta("bot_in"): me.sprint = get_meta("bot_in").get("sprint", false)
	me.aim = rmb and me.carry.is_empty() and me.held == ""
	if me.dv & 2: me.fly = float(ok and act("jump")) - float(ok and act("duck")); me.sprint = ok and act("sprint")
	if me.inside():
		me.yaw = yaw; me.pitch = pitch; me.sprint = false; if me.mv.length() > 0.1: hud.did("inwalk")
	if me.aim: me.sprint = false
	if me.sprint and me.mv.length() > 0.1: me.duck = false
	if fpnow(): me.yaw = yaw; me.pitch = pitch
	elif me.aim or lmb or hot_t > 0 or me.melee_t > 0: me.yaw = lerp_angle(me.yaw, yaw, 1 - exp(-32 * dt))
	elif me.mv.length() > 0.1 and not me.inside(): me.yaw = lerp_angle(me.yaw, D.yaw_of(me.mv), 1 - exp(-20 * dt))
	if not fpnow(): me.pitch = lerpf(me.pitch, pitch + 0.03, 0.5) if (me.aim or hot_t > 0) else 0.0
	if me.inside(): me.pitch = pitch
	if me.mv.length() > 0.1: hud.did("walk")
	if lmb and me.carry.is_empty():
		var w: Dictionary = D.WEAPONS[me.weapon]
		if w.auto or not firing: hot_t = 0.9; if _fire(): firing = true
	if not lmb: firing = false
func _fire() -> bool:
	hot_t = 0.9; me.pitch = pitch
	if not s.gunner(me): me.yaw = yaw
	if me.cool > 0: return false
	if not s.gunner(me) and not s.can_fire(me):
		if me.mag <= 0 and me.weapon != "pistol" and me.res[me.weapon] <= 0: hud.leise("Keine Munition. Händler haben welche.", Color("ff9a5a")); return true
		return false
	cmd(["fire", aim_dir()])
	if not s.host: me.cool = D.CANNON.rate if s.gunner(me) else D.WEAPONS[me.weapon].rate
	return true
# Kurzer Stoß im Blickfeld, federt zurück
var fk := 0.0; var fkv := 0.0; var croll := 0.0
func punch(x: float) -> void: fkv += x * 14.0
func kick(k: String) -> void:
	var a: float = {"pistol": 0.015, "shotgun": 0.062, "smg": 0.0065, "rifle": 0.055, "launcher": 0.045, "cannon": 0.014}[k]; punch({"pistol": 1.2, "shotgun": 5.0, "smg": 0.7, "rifle": 4.5, "launcher": 3.8, "cannon": 2.0}[k]); pitch += a; recoil += a * 0.7; yaw += randf_range(-1, 1) * a * 0.3; view.shake = minf(1, view.shake + a * 5)
func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var k: float = 0.0024 * sens * (minf(1.0, tan(deg_to_rad(cam.fov / 2)) / tan(deg_to_rad(80.0 if fpnow() else 70.0) / 2)) if me and me.aim and me.veh < 0 else 1.0); yaw = wrapf(yaw - e.relative.x * k, -PI, PI); pitch = clampf(pitch - e.relative.y * k, -1.2, 0.95); look_t = 0.0; glance = Vector3.INF
	if mode != "game": return
	if e is InputEventMouseButton and e.pressed:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and not ui_open(): capture(true); return
		if ui_open(): return
		if not me.alive: watch += 1; return
		if not e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]: press(-e.button_index)
	if e is InputEventKey and e.pressed and not e.echo: press(e.physical_keycode)
func flavs() -> Array:
	if me.veh < 0: return []
	var v: Veh = s.vehs[me.veh]; var o: Array = v.tubs.map(func(t): return [t.f, t.n]); if v.sig != "": o.append([v.sig, -1])
	return o
func selling() -> bool: return me != null and me.at_window() and s.vehs[me.veh].kind == "truck"
# Blick dreht sich von selbst zu einer Stelle im Wagen, bis man die Maus bewegt
func _glance(dt: float, fr: Transform3D) -> void:
	if glance == Vector3.INF: return
	var d := (fr * glance - cam.global_position).normalized(); var ty := D.yaw_of(d); var tp := asin(clampf(d.y, -1, 1))
	yaw = lerp_angle(yaw, ty, 1 - exp(-16 * dt)); pitch = lerpf(pitch, tp, 1 - exp(-16 * dt)); look_t = 0.0
	if absf(angle_difference(yaw, ty)) + absf(pitch - tp) < 0.015: glance = Vector3.INF
# Was die Aktion hier bewirkt (Leertaste): im Wagen aufstehen, aufs Dach
func opt_key(a: String) -> Dictionary:
	for q in s.options(me): if q.get("key", "") == a: return q
	return {}
func press(k: int) -> void:
	if k == KEY_ESCAPE:
		if hud.panel: hud.close_panel(); capture(true)
		elif menu.visible:
			if net.again <= 0: resume()
		else: pause()
		return
	if menu.visible: return
	if hud.panel:
		if k in [KEY_E, KEY_F, KEY_TAB] or Tasten.of(k) in ["use", "use2", "dev"]: hud.close_panel(); capture(true)
		elif k >= KEY_1 and k <= KEY_9: hud.panel_key(k - KEY_1)
		return
	var a := Tasten.of(k)
	if a == "map" or k == KEY_TAB: hud.bigmap = not hud.bigmap; return
	if a == "vote" and s.time > D.POLICE_VOTE and not s.police: cmd(["vote"]); return
	if not me.alive: if a == "jump": watch += 1
	if not me.alive: return
	match a:
		"use", "use2":
			if not me.act.is_empty() and not D.ITEMS.has(me.act.k): cmd(["cancel"]); return
			var o := s.options(me).filter(func(q): return not q.has("key")); var i := 0 if a == "use" else 1
			if i < o.size() and o[i].get("hide", false): return
			if i < o.size(): cmd(["act", o[i].k, o[i].get("a")]); hud.did(o[i].k)
		"jump":
			var q := opt_key("jump")
			if q.size():
				if me.act.is_empty(): cmd(["act", q.k, q.get("a")]); hud.did("steh")
			elif me.veh < 0 and not (me.dv & 2): me.jump = true
		"roll": me.dodge()
		"duck" when me.dv & 2: pass
		"duck":
			if me.sprint and me.mv.length() > 0.1: me.dodge()
			elif me.veh < 0 and not me.inside() and me.climb <= 0 and me.roll <= 0: me.duck = not me.duck; hud.did("duck")
		"reload" when selling():
			var l := s.at_front(s.vehs[me.veh]); var om: Array = s.cust.filter(func(k): return k.veh == me.veh and k.st == 1 and k.odd == "oma2")
			if l.size() or om.size(): cmd(["away", theke.tgt.a if theke.tgt.get("k", "") == "cust" else l[0].id if l.size() else om[0].id])
		"drop" when selling(): theke.reset(); snd.ui("whoosh", -8)
		"reload": cmd(["reload"])
		"view" when me.veh >= 0: if s.box_of(me) >= 0 and not me.at_window(): outview = not outview; hud.blink = 1.0; snapcam = true
		"view":
			if me.inside(): cmd(["melee"])
			else: fp = not fp; hud.did("sicht"); hud.blink = 0.7; snapcam = true; save_cfg()
		"bomb" when selling(): pass
		"bomb": hot_t = 0.6; me.yaw = yaw; cmd(["bomb", (-cam.global_basis.z)])
		"drop": cmd(["drop"])
		"trap": cmd(["trap"])
		"perk": if s.perk_n[me.team] > 0: hud.perk_panel()
		"horn": if me.veh >= 0: cmd(["horn"])
		"melee":
			# Im Eiswagen: ans Fenster, vom Fenster ans Steuer
			if me.inside() and s.vehs[me.roof].team == me.team:
				if me.carry.is_empty(): cmd(["seat", 1])
				else: hud.leise("Erst ablegen (%s), dann ans Fenster." % Tasten.title("drop"), Color("ffd23c"))
			elif me.veh >= 0 and s.vehs[me.veh].kind == "truck" and not me.at_window(): cmd(["seat", 1])
			elif me.veh < 0: me.yaw = yaw if hot_t > 0 or fpnow() else me.yaw; cmd(["melee"])
			elif me.veh >= 0: cmd(["seat", -1 if s.vehs[me.veh].kind != "truck" else 0 if s.vehs[me.veh].seats[0] < 0 or s.chrs[s.vehs[me.veh].seats[0]].peer == 0 else 2])
		"eat" when selling():
			if not theke.ready(): hud.leise("Mach dir erst ein Eis, dann kannst du es essen.", Color("ffd23c"))
			elif theke.f == s.vehs[me.veh].sig: hud.leise("Euer Signature-Eis ist nur für Kunden.", Color("ffd23c"))
			else: cmd(["eat", theke.f]); theke.reset()
		"orders": hud.orders()
		"music": if me.veh >= 0 and s.vehs[me.veh].kind == "truck": cmd(["music"])
		"heal": cmd(["heal"])
		"dev": if s.dev: hud.dev_panel()
		"item1", "item2", "item3", "item4": if not selling(): cmd(["item", int(a.right(1)) - 1])
	if selling() and k >= KEY_1 and k <= KEY_7: glance = Theke.tub_at(mini(k - KEY_1, maxi(0, flavs().size() - 1)))
func pause() -> void: capture(false); menu.open("pause"); paused = not net.online()
func resume() -> void: paused = false; menu.close(); capture(true); save_cfg(); apply_cfg()
func _notification(w: int) -> void:
	if w == NOTIFICATION_APPLICATION_FOCUS_OUT and mode == "game" and not menu.visible and not autotest.has("test"): pause()
func _process(dt: float) -> void:
	if s == null: return
	var a := Engine.get_physics_interpolation_fraction() if not paused else 1.0
	view.ego = ego; view.fp = fpnow()
	if not paused: view.update(minf(dt, 0.1), a); snd.update(view)
	_camera(dt, a); hud.queue_redraw()
	if mode == "game" and s.winner >= 0 and not ended: ended = true; hud.finish()
func _ego_cam(dt: float, id: int) -> void:
	var w: VehView = view.vv[id]; var fr := w.frame(); var vy := w.rotation.y; var seat := me.seat if me.veh >= 0 else -1
	if ego != id or egoseat != seat:
		var was := egoseat if ego == id else -9
		# Wer durch die Hecktür hereinläuft, schaut weiter dahin, wohin er geschaut hat
		if seat != -1 or (ego != id and me.lp.z < 2.9): yaw = vy - (PI / 2 if seat in [1, 3] else 0.0); pitch = -0.55 if seat in [1, 3] else -0.12
		theke.reset(); glance = Vector3.INF
		if ego != id or absi(seat - was) > 0: hud.blink = 1.0
		ego = id; egoseat = seat; vyl = vy; snapcam = true; look_t = 0.0
	yaw = wrapf(yaw + wrapf(vy - vyl, -PI, PI), -PI, PI); vyl = vy; var v: Veh = s.vehs[id]
	recoil = maxf(0, recoil - dt * 0.25); if recoil > 0: pitch -= dt * 0.2
	var eye := Vector3(-0.54, 2.45, -1.3); var want := 74.0; backt = lerpf(backt, 1.0 if act("duck") and seat >= 0 and not ui_open() or has_meta("bot_back") else 0.0, 1 - exp(-14 * dt))
	if seat == Veh.BEI: eye = Vector3(0.62, 2.45, -1.3)
	if seat == 0:
		if look_t > 1.6 and v.speed() > 2 and backt < 0.1: yaw = lerp_angle(yaw, vy, 1 - exp(-3.0 * dt)); pitch = lerpf(pitch, -0.12, 1 - exp(-2 * dt))
		want = 76 + clampf(v.speed() * 0.45, 0, 13) + (7 if v.boosting else 0)
	elif seat in [1, 3]: eye = Vector3(0.36, 2.3, s.seat_pos(v, seat).z); want = 74
	elif seat == -1: eye = me.lp + Vector3(0, 1.52 + 0.035 * absf(sin(vm.bob)), 0); want = 76.0 if not me.aim else 26.0 if vm.scope > 0.3 else 60.0
	var rel := wrapf(yaw - vy, -PI, PI); var look := rel + PI * backt * (1.0 if rel <= 0 else -1.0)
	if seat in [0, Veh.BEI]: eye = eye.lerp(Vector3(0.28, 2.3, -0.85), smoothstep(1.7, 2.7, absf(rel) if backt < 0.5 else PI))   # zum Umdrehen in den Durchgang lehnen
	look_t += dt; campos = eye if snapcam or seat == -1 else campos.lerp(eye, 1 - exp(-16 * dt)); snapcam = false
	cam.global_transform = Transform3D(fr.basis * Basis.from_euler(Vector3(pitch if backt < 0.5 else -0.12, look, 0)), fr * rig.head(fr, campos, id)); dist = 0
	fov = lerpf(fov, want, 1 - exp(-10 * dt)); _punch(dt); _shake(0.6)
	var win := seat in [1, 3]
	if win:
		var on := not ui_open() and act("fire") and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or not ui_open() and not v.sell.is_empty() and act("use") or has_meta("bot_press")
		_glance(dt, fr); theke.update(dt, self, v, fr, on and backt < 0.3)
	rig.fade(cam.global_position, me.id, true, id); vm.wheel = w.steer.global_transform if seat == 0 else null; vm.update(dt, me, backt < 0.3, win, yaw, pitch, theke)
func _punch(dt: float) -> void: dt = minf(dt, 0.04); fkv += (-fk * 420 - fkv * 26) * dt; fk = clampf(fk + fkv * dt, -8, 9); cam.fov = clampf(fov + fk, 15, 110)
func _shake(k: float) -> void:
	var q := view.shake * view.shake * 0.5 * k; if q > 0.001: var t := Time.get_ticks_msec() / 1000.0; cam.rotate_object_local(Vector3.RIGHT, sin(t * 61) * q * 0.06); cam.rotate_object_local(Vector3.UP, sin(t * 53 + 1) * q * 0.06); cam.rotate_object_local(Vector3.BACK, sin(t * 47 + 2) * q * 0.07)
# Ich-Sicht zu Fuß: Kopf wippt leicht mit, Landen und Rolle ziehen ihn kurz nach unten
var ducks := 0.0; var fpv := 0.0; var fpair := 0.0; var fpr := 0.0; var fps := 0.0
func _fp_cam(dt: float, a: float) -> void:
	var sp := Vector2(me.vel.x, me.vel.z).length() if me.roof < 0 else me.mv.length() * me.speed(); var mvk := clampf(sp / 9.0, 0, 1) if me.grounded else 0.0; fps += dt * lerpf(7.0, 15.0, mvk)
	if me.grounded and fpair < -5.0: fpv -= clampf(-fpair * 0.22, 0.8, 2.6)
	fpair = me.vel.y if not me.grounded else 0.0
	fpr = lerpf(fpr, 1.0 if me.roll > 0 else 0.0, 1 - exp(-13 * dt)); fpv += (-fpdip * 190 - fpv * 19) * dt; fpdip += fpv * dt
	var loc := me.vel.rotated(Vector3.UP, -yaw); var p := view.cpos(me, a); var y := 1.58 - 0.55 * ducks - 0.62 * fpr + fpdip + absf(sin(fps)) * 0.045 * mvk
	var c := p + Vector3(0, y, 0) + D.right(yaw) * sin(fps) * 0.02 * mvk; var cl: float = s.city.ceil_y(p, p.y + 0.9); c.y = minf(c.y, cl - 0.15)
	# Die Theke am Verkaufsfenster ragt auf Augenhöhe aus dem Wagen: Augen davor halten
	for v in s.vehs:
		if v.kind != "truck" or v.pos.distance_squared_to(c) > 25.0: continue
		var l: Vector3 = v.to_local(c); if l.x > 1.28 and l.x < 1.82 and l.z > -0.75 and l.z < 1.95 and l.y > 1.3 and l.y < 1.95: l.x = 1.82; c = v.to_world(l)
	var want := 80.0
	if me.aim and me.held == "": want = 60.0 if me.weapon != "rifle" else lerpf(62.0, 24.0, vm.scope); mvk *= 0.35
	elif sp > 7: want = 88.0
	cam.global_position = c; cam.global_basis = Basis.from_euler(Vector3(pitch - fpr * 0.25, yaw, 0)); fov = lerpf(fov, want, 1 - exp(-15 * dt)); snapcam = true
	croll = lerpf(croll, clampf(-loc.x * 0.0035, -0.03, 0.03) + fpr * 0.12, 1 - exp(-9 * dt)); _punch(dt); cam.rotate_object_local(Vector3.BACK, croll); _shake(0.8)
	rig.fade(cam.global_position, me.id, true, -1); vm.wheel = null; vm.walk = sp; vm.scale = Vector3.ONE * 0.3;   # klein und nah, damit die Waffe nicht in Wänden steckt
	vm.update(dt, me, me.roll <= 0, false, yaw, pitch, theke); view.set_meta("seat", -1)
func _camera(dt: float, a: float) -> void:
	var ev := ego_veh()
	if ev >= 0: vm.scale = Vector3.ONE
	if ev >= 0: hud.watching = null; view.set_meta("seat", me.seat); _ego_cam(dt, ev); return
	if ego >= 0:
		var el: Vector3 = s.vehs[ego].to_local(me.pos)
		if me.alive and me.veh < 0 and me.roof < 0 and el.z < s.vehs[ego].hl: yaw = s.vehs[ego].yaw + (-0.3 if el.x < 0 else 0.12); pitch = -0.12   # neben der Tür: am Wagen entlang nach vorn schauen, dann hat die Kamera Platz
		elif me.veh >= 0: yaw = s.vehs[ego].yaw
		ego = -1; egoseat = -9; hud.blink = 1.0; snapcam = true; vm.visible = false; campos = Vector3.ZERO
	if not fpnow(): vm.visible = false
	if me: ducks = lerpf(ducks, 1.0 if me.duck else 0.0, 1 - exp(-14 * dt))
	look_t += dt; var foc := Vector3.ZERO; var d := 4.0; var side := 0.0; var want := 70.0; var y := yaw; var p := pitch; var own := -1; var up := 0.0; var fixed := false; var pos := Vector3.ZERO
	recoil = maxf(0, recoil - dt * 0.25); if recoil > 0: pitch -= dt * 0.25 * 0.8
	if mode == "menu":
		menu_a += dt * 0.05; var tr = null; for i in D.N: if tr == null: tr = s.truck_of((int(menu_a * 0.8) + i) % D.N)
		foc = (view.vpos(tr, a) if tr else Vector3.ZERO) + Vector3(0, 2, 0); y = menu_a; own = tr.id if tr else -1
		# neuer Wagen: harter Schnitt statt Flug quer durch die Häuser
		if own != menu_tr or foc.distance_to(camfoc) > 12.0: menu_tr = own; snapcam = true
	else:
		var c := me
		if not me.alive:
			var ms := s.chrs.filter(func(q): return q.team == me.team and q.alive); if ms.is_empty() and s.out[me.team]: ms = s.chrs.filter(func(q): return q.team < D.N and q.alive)
			if ms.size(): c = ms[posmod(watch, ms.size())]
			hud.watching = c if c != me else null
		else: hud.watching = null
		var ci: int = c.veh if c.veh >= 0 else s.box_of(c) if s.box_of(c) >= 0 else c.in_veh   # auch wer hinten im Wagen läuft oder liegt
		if ci >= 0:
			var v: Veh = s.vehs[ci]; var vp := view.vpos(v, a); var vy: float = lerp_angle(view.prev_v[v.id][1], v.yaw, a)
			if c.at_window() and v.kind == "truck" and c == me:
				var q := func(l: Vector3) -> Vector3: return vp + l.rotated(Vector3.UP, vy)
				if view.has_meta("seat") and view.get_meta("seat") != 1: yaw = vy; pitch = 0.0
				var off := clampf(wrapf(yaw - vy, -PI, PI), -0.7, 0.7); pos = q.call(Vector3(5.6, 3.0 - pitch * 1.5, 4.9 - off * 3)); foc = q.call(Vector3(1.6, 1.35, 0.9)); fixed = true; want = 58
			elif c.seat == 2 and v.kind == "truck": foc = vp + Vector3(0, 5.0, 0) + Vector3(0, 0, 0.3).rotated(Vector3.UP, vy); d = 4.6; want = 72
			else:
				if look_t > 1.2 and v.speed() > 2 and c == me: yaw = lerp_angle(yaw, vy + (PI if v.vel.dot(v.fwd2()) < -3 else 0.0), 1 - exp(-2.6 * dt)); pitch = lerpf(pitch, -0.2, 1 - exp(-2 * dt))
				if c != me: y = vy; p = -0.22
				foc = vp + Vector3(0, 3.5 if v.kind == "truck" else 1.7, 0); d = 9.5 if v.kind in ["truck", "cool"] else 6.5; own = v.id; up = {"truck": 2.4, "cool": 2.4, "moped": 0.6}.get(v.kind, 1.1); want = 72 + clampf(v.speed() * 0.6, 0, 16) + (8 if v.boosting else 0)
			if c == me: view.set_meta("seat", c.seat)
		else:
			view.set_meta("seat", -1); foc = view.cpos(c, a) + Vector3(0, 1.62 - 0.45 * ducks, 0); side = 0.62; d = 3.8
			if c.held_by >= 0 or not c.alive: foc.y = maxf(foc.y, 1.8); d = 6
			if me.aim and c == me: d = 2.7; side = 0.85; want = 54 if me.weapon != "rifle" else 26
			elif c.speed() > 7 and c.vel.length() > 7: want = 78
	if mode == "game" and fpnow(): _fp_cam(dt, a); return
	if fixed: camfoc = camfoc.lerp(foc, 1 if snapcam else 1 - exp(-12 * dt)); campos = rig.clamped(camfoc, campos.lerp(pos, 1 if snapcam else 1 - exp(-9 * dt))); cam.global_position = campos; cam.look_at(camfoc); dist = 5
	elif mode == "menu": camfoc = foc if snapcam else camfoc.lerp(foc, 1 - exp(-3.0 * dt)); cam.global_transform = rig.menu(camfoc, y, -3.5, 15.0, dt, snapcam, own); dist = rig.dist
	else:
		var b := Basis.from_euler(Vector3(p, y, 0)); camfoc = foc
		rig.dach = me.roof if mode == "game" and me and me.veh < 0 and not me.inside() else -1
		campos = rig.orbit(camfoc, b, side, d, dt, snapcam, own, up); dist = rig.dist; cam.global_position = campos; cam.global_basis = b
		# Steht die große Eistüte auf dem Dach zwischen Kamera und Figur, verschwindet sie nur für uns
		if rig.dach >= 0 and view.vv[rig.dach].cone:
			var kn: MeshInstance3D = view.vv[rig.dach].cone; var ax := Vector2(kn.global_position.x, kn.global_position.z); var a1 := Vector2(campos.x, campos.z); var a2 := a1.lerp(Vector2(foc.x, foc.z), 0.75)
			if Geometry2D.get_closest_point_to_segment(ax, a1, a2).distance_to(ax) < 0.75: kn.visible = false
	snapcam = false
	fov = lerpf(fov, want, 1 - exp(-15 * dt)); _punch(dt)
	# in Kurven legt sich die Kamera leicht mit hinein
	var cr := 0.0; if mode == "game" and me and me.alive and me.veh >= 0 and me.seat == 0: var dv: Veh = s.vehs[me.veh]; cr = clampf(-dv.st * dv.speed() * 0.0028 - dv.vel.dot(Vector2(cos(dv.yaw), -sin(dv.yaw))) * 0.004, -0.08, 0.08)
	croll = lerpf(croll, cr, 1 - exp(-5 * dt)); cam.rotate_object_local(Vector3.BACK, croll)
	if mode == "game" and me and me.veh >= 0 and me.seat == 0 and s.vehs[me.veh].speed() > 17: view.shake = maxf(view.shake, 0.16 if not s.vehs[me.veh].boosting else 0.3)
	_shake(1.0)
	rig.fade(cam.global_position, me.id if me else -1, false, own if own >= 0 or fpnow() else rig.dach)
