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
	await w(0.5); m.play(); await w(1.0); var s: Sim = m.s; var v: Veh = s.truck_of(m.me.team)
	print("Start: ", v.to_local(m.me.pos).snapped(Vector3.ONE * 0.1), " ", opts(), "  Sperre: ", s.sell_block(v)); await pic("start")
	for i in 60:
		if opts().has("Einsteigen"): break
		m.me.pos = m.me.pos.move_toward(v.to_world(Vector3(-2, 0, -1)), 0.2); await w(0.05)
	await key(KEY_E); await w(0.6); ok(m.me.veh == v.id and m.me.seat == 0, "am Steuer (Platz %d)" % m.me.seat); print(opts()); await pic("steuer")
	if s.sell_block(v) != "":
		print("gesperrt: ", s.sell_block(v)); var p: Dictionary = {}
		for z in s.city.spots: if z.d == D.HOME[m.me.team]: p = z; break
		if p.is_empty(): p = s.city.spots[0]
		v.pos = p.p; v.yaw = p.get("yaw", v.yaw); await w(0.5); print("umgestellt: ", s.sell_block(v))
	await key(KEY_F); await w(0.5); ok(not v.sell.is_empty(), "Musik an"); await pic("musik")
	if m.me.seat != 1: await key(KEY_F); await w(0.6)
	ok(m.me.seat == 1, "am Fenster (Platz %d)" % m.me.seat); await pic("fenster"); var g: int = s.money[m.me.team]; var sold := 0
	for i in 3:
		ok(await until(func(): return not s.front_cust(v).is_empty(), 25), "Kunde %d da" % i); var k := s.front_cust(v); if k.is_empty(): break
		await w(0.4); await pic("kunde"); var fl: Array = m.flavs().map(func(x): return x[0]); print("will ", k.want, " haben ", fl)
		var idx: int = fl.find(k.want[0]); if idx >= 0: await key((KEY_1 + idx) as Key)
		await w(0.2); await pic("sorte")
		if i == 1: await click(MOUSE_BUTTON_RIGHT if k.want[1] else MOUSE_BUTTON_LEFT)
		else: await key(KEY_F if k.want[1] else KEY_E)
		await w(0.3); ok(k.st == 2 or idx < 0, "bedient, Geld %d -> %d" % [g, s.money[m.me.team]]); await pic("bedient"); await w(0.6)
	print("FERTIG Fehler: ", err); get_tree().quit()
