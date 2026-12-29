extends Node
# Bilder von Minimap, großer Karte und Einstellungen: --test=karte --out=<Ordner>
var m; var n := 0; var out := "/tmp/karte"
func w(x: float) -> void: await get_tree().create_timer(x).timeout
func shot(nm: String) -> void:
	get_viewport().disable_3d = false; for i in 2: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	print(nm); get_viewport().get_texture().get_image().save_png("%s/%02d_%s.png" % [out, n, nm]); n += 1; get_viewport().disable_3d = true
func _ready() -> void:
	m = get_parent(); out = m.autotest.get("out", out); DirAccess.make_dir_recursive_absolute(out); get_viewport().disable_3d = true; await w(0.6); m.play(); var S: Sim = m.s; S.time = 200.0
	if not "roads" in S.city: m.hud.karte.ersatz = load("res://tools/ersatzstadt.gd").new()
	S.owner[1] = 0; S.pop[1] = [100.0, 0.0, 0.0, 0.0]; S.pop[4] = [35.0, 60.0, 0.0, 12.0]; S.spotted[4] = 1e9; S.spotted[7] = 1e9
	if m.autotest.has("b"): await teil_b(S); return
	await w(0.4); m.yaw = 0.6; await w(0.3); await shot("start"); var me: Chr = m.me; var v := S.truck_of(m.my_team); me.pos = City.center(4) + Vector3(20, 0, 24); m.yaw = 2.2; S.attack[1] = [S.time, 2]; S.chrs[4].pos = me.pos + Vector3(20, 0, -14); S.chrs[4].veh = -1
	var mate: Chr = S.chrs[1]; S.leave(mate); S.die(mate, S.chrs[7], "x"); await w(1.6); await shot("mitte"); m.hud.bigmap = true; await w(0.5); await shot("gross"); print("FERTIG"); get_tree().quit()
func teil_b(S: Sim) -> void:
	n = 10; var me: Chr = m.me; var v := S.truck_of(m.my_team); S.enter(me, v, 0); v.vel = v.fwd2() * 17.0; await w(1.0); v.vel = v.fwd2() * 17.0; await w(0.9); await shot("wagen"); S.leave(me); me.pos = Vector3(176, 0, 30); me.roof = -1; m.yaw = -1.6; await w(0.6); await shot("rand")
	m.menu.open("settings"); await w(0.3); await shot("einstellungen"); print("FERTIG"); get_tree().quit()
