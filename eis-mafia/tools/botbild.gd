extends Node
# Bilder von Bots im Kampf: xvfb-run godot --path . -- --test=bots --out=<Ordner>
var m; var out := "/tmp/shots"
func _ready() -> void: m = get_parent(); out = m.autotest.get("out", out); DirAccess.make_dir_recursive_absolute(out); run()
func pic(n: String) -> void:
	get_viewport().disable_3d = false; for i in 3: await get_tree().process_frame
	await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_jpg(out + "/" + n + ".jpg", 0.85); get_viewport().disable_3d = true
func run() -> void:
	get_viewport().disable_3d = true; await get_tree().create_timer(1.0).timeout; m.play(); await get_tree().create_timer(0.5).timeout
	var s: Sim = m.s; s.time = 300.0; var ct := s.city; var me: Chr = m.me; var T := me.team; var E := (T + 1) % D.N; m.fp = false
	var q: Dictionary = ct.spots.filter(func(z): return ct.node_dist(z.p) > 24 and z.d == 1 and ct.sees(z.p + Vector3.UP, z.p + D.fwd(z.yaw) * 24 + Vector3.UP))[0]; var i := 0
	for c in s.chrs:
		if c.team == T or c.team == E:
			var f := 0.0 if c.team == T else 21.0; c.veh = -1; c.seat = -1; c.roof = -1; c.pos = s.free_spot(q.p + D.fwd(q.yaw) * (f + 2.0) + D.right(q.yaw) * (c.slot * 2.5 - 2.5), 0.4, c); c.yaw = q.yaw + (0.0 if c.team == T else PI); c.hp = 100
	for v in s.vehs: for k in v.seats.size(): if v.seats[k] >= 0 and s.chrs[v.seats[k]].veh < 0: v.seats[k] = -1
	s.truck_of(T).pos = q.p - D.fwd(q.yaw) * 9.0; s.truck_of(T).yaw = q.yaw; s.truck_of(E).pos = q.p + D.fwd(q.yaw) * 32.0; s.truck_of(E).yaw = q.yaw
	me.pos = s.free_spot(q.p - D.fwd(q.yaw) * 2.5 + D.right(q.yaw) * 2.0, 0.4, me); m.yaw = q.yaw; m.pitch = -0.1; me.hp = 40.0; me.items = []; me.hit_t = 5.0; var log := {}
	for k in 12:
		await get_tree().create_timer(0.8).timeout; me.alive = true; me.hp = maxf(me.hp, 40); await pic("kampf%02d" % k)
		for c in s.chrs: if (c.team == T or c.team == E) and c != me and c.bot: var z: String = c.bot.mode + "/" + c.bot.plan; log[z] = log.get(z, 0) + 1
	print("PLAENE ", log); get_tree().quit()
