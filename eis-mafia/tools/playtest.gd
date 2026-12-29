extends Node
# Automatischer Spieltest: spielt als Mensch und macht Bilder. xvfb-run godot --path . -- --test=<Ablauf> --out=<Ordner>
var m; var t := 0.0; var n := 0; var out := "/tmp/shots"; var step := 0
func _ready() -> void: m = get_parent(); out = m.autotest.get("out", out); DirAccess.make_dir_recursive_absolute(out); run()
# Zwischen den Bildern wird kein 3D gezeichnet, das spart in der Cloud viel Zeit (braucht --fixed-fps 60)
func shot(nm: String) -> void:
	get_viewport().disable_3d = false; for i in 4: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	_save(nm); get_viewport().disable_3d = true
func _save(nm: String) -> void: print(nm, " ", Time.get_ticks_msec()); get_viewport().get_texture().get_image().save_jpg("%s/%02d_%s.jpg" % [out, n, nm], 0.88); n += 1
func w(x: float) -> void: await get_tree().create_timer(x).timeout
func inp(d: Dictionary) -> void: m.set_meta("bot_in", d)
func skip(sec: float) -> void:   # Zeit vorspulen
	for i in int(sec * 30): m.s.tick(1 / 30.0); m.s.events.clear()
	m.view.before_tick()
func run() -> void:
	get_viewport().disable_3d = true; await w(1.0); var k: String = m.autotest.test
	if k == "menu": await shot("menue"); m.menu.open("help"); await w(0.3); await shot("hilfe"); m.menu.open("settings"); await w(0.3); await shot("einst"); m.menu.open("join"); await w(0.3); await shot("join")
	if k == "look":
		m.play(); await w(1.0); await shot("start"); inp({"f": 1.0, "sprint": true}); m.yaw = 0.8; await w(0.7); await shot("rennen"); inp({"aim": true, "fire": true}); await w(0.6); await shot("schuss"); inp({})
		var v = m.s.truck_of(m.my_team); m.me.pos = v.pos + Vector3(0, 0, 2.2); await w(0.4); await shot("amwagen"); m.press(KEY_E); await w(0.3)
		if m.me.veh < 0: print("FEHLER nicht eingestiegen ", m.s.options(m.me))
		inp({"f": 1.0}); await w(1.6); await shot("fahren"); inp({"f": 1.0, "r": 1.0}); await w(1.0); await shot("kurve"); inp({}); m.hud.bigmap = true; await w(0.4); await shot("karte"); m.hud.bigmap = false
		v.pos = Vector3(-2.7, 0, -140); v.yaw = 0; v.vel = Vector2.ZERO; m.s.swap_seat(m.me, 0); await w(0.5); m.press(KEY_F); m.s.swap_seat(m.me, 1); await w(9.0); await shot("verkauf"); m.serve(0); await w(0.25); await shot("verkauf2")
	print("FERTIG ", Time.get_ticks_msec()); get_tree().quit()
