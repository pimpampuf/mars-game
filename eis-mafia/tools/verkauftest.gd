extends Node
# Eis verkaufen nur mit echten Tasten und Mausklicks: --test=verkauf [--bilder=<Ordner>]
var m; var err := 0; var dir := ""; var n := 0
func _ready() -> void: m = get_parent(); m.my_team = int(m.autotest.get("team", "0")); m.fill = m.autotest.has("voll"); dir = m.autotest.get("bilder", ""); run()
func w(x: float) -> void: await get_tree().create_timer(x).timeout
func ok(b: bool, t: String) -> void: print("ok     " if b else "FEHLER ", t); err += 0 if b else 1
func until(f: Callable, sec: float) -> bool:
	for i in int(sec * 20):
		if f.call(): return true
		await w(0.05)
	return f.call()
func key(k: Key) -> void:
	for d in [true, false]: var e := InputEventKey.new(); e.physical_keycode = k; e.keycode = k; e.pressed = d; Input.parse_input_event(e); await w(0.06)
func click(b: MouseButton) -> void:
	for d in [true, false]: var e := InputEventMouseButton.new(); e.button_index = b; e.pressed = d; e.position = Vector2(400, 300); Input.parse_input_event(e); await w(0.06)
func pic(t: String) -> void:
	if dir == "": return
	n += 1; await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_jpg("%s/%d_%s.jpg" % [dir, n, t], 0.85)
func opts() -> Array: return m.s.options(m.me).map(func(o): return o.label)
func run() -> void:
	await w(0.5); var role: String = m.autotest.get("role", "")
	if role == "host":
		m.net.host(); await until(func(): return m.net.peers.size() > 0, 20); m.play(true); await until(func(): return m.net.peers.is_empty(), 100); get_tree().quit(); return
	if role == "client": await w(1.0); m.menu._join("127.0.0.1"); await until(func(): return m.mode == "game", 25)
	else: m.play()
	await w(1.0); var s: Sim = m.s; var v: Veh = s.truck_of(m.me.team); await pic("start")
	for i in 60:
		if opts().has("Hinten einsteigen"): break
		m.me.pos = m.me.pos.move_toward(v.to_world(Vector3(2, 0, 1)), 0.2); await w(0.05)
	await key(KEY_F if opts().find("Hinten einsteigen") == 1 else KEY_E); await until(func(): return m.me.inside(), 3); ok(m.me.inside(), "hinten im Wagen"); await w(0.4); await pic("hinten")
	await key(KEY_Q); ok(await until(func(): return m.me.seat == 1, 2), "Q von hinten: am Fenster"); await w(0.4); await pic("fenster_ohne_musik")
	await key(KEY_Q); ok(await until(func(): return m.me.seat == 0, 2), "Q vom Fenster: am Steuer")
	await key(KEY_Q); ok(await until(func(): return m.me.inside(), 2), "Q am Steuer: aufgestanden, hinten bei z %.1f" % m.me.lp.z); await w(0.3); await pic("aufgestanden")
	await key(KEY_Q); await until(func(): return m.me.seat == 1, 2); await key(KEY_Q); await until(func(): return m.me.seat == 0, 2)
	await until(func(): return v.speed() < 1.0, 6)
	print("Steuer? Platz ", m.me.seat, " Plätze ", v.seats, " Verkauf ", v.sell, " Tempo ", v.speed(), " ", s.options(m.me).map(func(o): return o.k), " ", m.me.act)
	if v.sell.is_empty(): await key(KEY_F)
	ok(await until(func(): return not v.sell.is_empty(), 2), "Musik an (%s)" % s.sell_block(v)); await w(0.5)
	if m.me.seat == 0: await key(KEY_Q); await w(0.4); await pic("musik_hinten"); await key(KEY_Q)
	ok(await until(func(): return m.me.seat == 1, 2), "am Fenster"); await w(0.3); var sold := 0; var g0: int = s.money[m.me.team]
	for i in int(m.autotest.get("kunden", "5")):
		if not await until(func(): return not s.front_cust(v).is_empty() or v.sell.is_empty(), 30) or v.sell.is_empty(): print("kein Kunde mehr"); break
		await w(0.3); var k := s.front_cust(v); if k.is_empty(): continue
		await pic("kunde"); var fl: Array = m.flavs().map(func(x): return x[0]); var idx: int = fl.find(k.want[0]); var c0: int = m.me.served
		if idx < 0: print("Sorte fehlt, ", k.want); await key(KEY_E); await w(1.2); continue
		await key((KEY_1 + idx) as Key); await w(0.2); await pic("sorte")
		if i == 1 and DisplayServer.get_name() != "headless": await click(MOUSE_BUTTON_RIGHT if k.want[1] else MOUSE_BUTTON_LEFT)
		else: await key(KEY_F if k.want[1] else KEY_E)
		var good := await until(func(): return m.me.served > c0, 2); sold += 1 if good else 0; ok(good, "Kunde %d bedient" % i); await pic("bedient"); await w(0.7)
	ok(sold >= 2, "%d verkauft, Geld %d -> %d" % [sold, g0, s.money[m.me.team]]); print(role, " FERTIG Fehler: ", err); get_tree().quit()
