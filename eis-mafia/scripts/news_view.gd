class_name NewsView
extends Node3D
# Wie die Schlagzeile der Runde (news.gd) aussieht: Nacht mit Scheinwerfern, Schneesturm, Hitzeflimmern, Glitzern am goldenen Wagen.
const SPOTS := 8             # so viele Wagen in der Nähe leuchten wirklich auf die Straße, die übrigen zeigen nur helle Lampen
var view = null; var now := ""; var base := {}; var spots: Array = []; var bulbs: Array = []; var hand: OmniLight3D; var flakes: CPUParticles3D; var warm: Array = []
func setup(v) -> void: view = v
func update(dt: float, cam: Vector3) -> void:
	var s: Sim = view.s
	if s.news != now: now = s.news; _apply()
	match now:
		"strom": _lichter(s, cam)
		"schnee":
			flakes.global_position = cam + Vector3(0, 5, 0) - view.cam.global_basis.z * Vector3(7, 0, 7)
			flakes.visible = view.ego < 0 and s.city.in_lager(cam) < 0
		"gold":
			if s.gold >= 0 and s.gold < view.vv.size() and not s.vehs[s.gold].dead:
				var v: Veh = s.vehs[s.gold]
				if randf() < dt * 9 and v.pos.distance_squared_to(cam) < 6400: view.fx.p(v.to_world(Vector3(randf_range(-1.4, 1.4), randf_range(0.8, 3.4), randf_range(-3.4, 3.4))), Vector3(0, 0.5, 0), 0.6, 0.11, 0.01, Color("fff2a0"), -0.2)
func _apply() -> void:
	var c: CityView = view.city; var e := c.env; var sky: ShaderMaterial = e.sky.sky_material
	if base.is_empty(): base = {"se": c.sun.light_energy, "sc": c.sun.light_color, "ac": e.ambient_light_color, "ae": e.ambient_light_energy, "fc": e.fog_light_color, "fd": e.fog_density}
	c.sun.light_energy = base.se; c.sun.light_color = base.sc; e.ambient_light_color = base.ac; e.ambient_light_energy = base.ae; e.fog_light_color = base.fc; e.fog_density = base.fd; e.fog_sky_affect = 0.0
	for q in spots + bulbs + warm: q.queue_free()
	spots = []; bulbs = []; warm = []
	if hand: hand.queue_free(); hand = null
	if flakes: flakes.queue_free(); flakes = null
	sky.set_shader_parameter("nacht", 1.0 if now == "strom" else 0.0); var w := 0.0
	match now:
		"strom":
			w = -1.0; c.sun.light_energy = 0.2; c.sun.light_color = Color("7f9cff"); e.ambient_light_color = Color("5a70c0"); e.ambient_light_energy = 0.28; e.fog_light_color = Color("0a1024"); e.fog_density = 0.006
			for i in SPOTS:
				var l := SpotLight3D.new(); l.spot_range = 30; l.spot_angle = 42; l.spot_angle_attenuation = 0.8; l.light_color = Color("fff0c4"); l.light_energy = 26; l.light_specular = 0.3; l.spot_attenuation = 0.7; l.visible = false; add_child(l); spots.append(l)
				var o := OmniLight3D.new(); o.omni_range = 9; o.light_color = Color("ffc070"); o.light_energy = 2.6; o.visible = false; add_child(o); warm.append(o)
			hand = OmniLight3D.new(); hand.omni_range = 9; hand.light_color = Color("b8c8ff"); hand.light_energy = 0.7; hand.light_specular = 0.0; add_child(hand)
		"schnee":
			w = 1.0; c.sun.light_energy = 0.55; c.sun.light_color = Color("e4ecff"); e.ambient_light_color = Color("dbe6ff"); e.ambient_light_energy = 0.95; e.fog_light_color = Color("c3cfde"); e.fog_density = 0.026; e.fog_sky_affect = 1.0
			flakes = CPUParticles3D.new(); flakes.amount = 2000; flakes.lifetime = 2.2; flakes.preprocess = 2.2; flakes.local_coords = false; flakes.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX; flakes.emission_box_extents = Vector3(15, 6, 15)
			flakes.direction = Vector3(0.75, -0.6, 0.3); flakes.spread = 14; flakes.initial_velocity_min = 7; flakes.initial_velocity_max = 11; flakes.gravity = Vector3.ZERO; flakes.scale_amount_min = 0.5; flakes.scale_amount_max = 1.3; flakes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var q := QuadMesh.new(); q.size = Vector2(0.13, 0.13); var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; m.billboard_keep_scale = true; m.albedo_color = Color(1, 1, 1, 0.95); m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA; m.distance_fade_min_distance = 1.0; m.distance_fade_max_distance = 3.5; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; var g := Gradient.new(); g.set_color(0, Color.WHITE); g.set_color(1, Color(1, 1, 1, 0)); g.set_offset(0, 0.35); var gt := GradientTexture2D.new(); gt.gradient = g; gt.fill = GradientTexture2D.FILL_RADIAL; gt.fill_from = Vector2(0.5, 0.5); gt.fill_to = Vector2(0.5, 0.0); gt.width = 32; gt.height = 32; m.albedo_texture = gt; q.material = m; flakes.mesh = q; add_child(flakes)
		"hitze": c.sun.light_energy = 1.95; c.sun.light_color = Color("ffd08a"); e.ambient_light_color = Color("ffe0c0"); e.fog_light_color = Color("ffb870"); e.fog_density = 0.0024
	# Schnee auf allem draußen, bei Stromausfall gehen Lampen und Leuchtschilder aus
	c.ground.set_shader_parameter("schnee", maxf(0, w)); c.street.set_shader_parameter("schnee", maxf(0, w)); c.street.set_shader_parameter("strom", 0.0 if w < 0 else 1.0)
	for m in c.wetter: m.set_instance_shader_parameter("wetter", w)
	for v in view.vv: v.wetter(maxf(0, w))
	for r in c.signs: r.material_override.emission_energy_multiplier = 0.25 if w < 0 else 0.8
# Scheinwerfer: wer fährt, leuchtet. Das sieht man weit, aber nur die nächsten Wagen werfen echtes Licht
func _lichter(s: Sim, cam: Vector3) -> void:
	hand.global_position = cam - view.cam.global_basis.z * 3.5; hand.visible = view.ego < 0
	var l := s.vehs.filter(func(v): return not v.dead and (v.seats[0] >= 0 or not v.sell.is_empty()))
	l.sort_custom(func(a, b): return a.pos.distance_squared_to(cam) < b.pos.distance_squared_to(cam))
	while bulbs.size() < l.size():
		var n := Node3D.new(); add_child(n); bulbs.append(n)
		for x in [-1, 1]:
			for z in 2:
				var b := MeshInstance3D.new(); var sp := SphereMesh.new(); sp.radius = 0.17 if z == 0 else 0.1; sp.height = sp.radius * 2; sp.radial_segments = 8; sp.rings = 4; b.mesh = sp; b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.disable_fog = true; m.albedo_color = Color(3.2, 2.8, 1.9) if z == 0 else Color(2.2, 0.15, 0.1); b.material_override = m; b.set_meta("at", Vector2(x, z)); n.add_child(b)
	for i in bulbs.size():
		bulbs[i].visible = i < l.size(); if i >= l.size(): continue
		var v: Veh = l[i]; var fr: Transform3D = view.vv[v.id].global_transform; bulbs[i].global_transform = fr; var hw: float = 0.0 if v.kind == "moped" else v.hw * 0.72; var y := 0.95 if v.kind in ["truck", "cool"] else 0.75
		for b in bulbs[i].get_children(): var a: Vector2 = b.get_meta("at"); b.position = Vector3(a.x * hw, y, (-v.hl - 0.02) if a.y == 0 else v.hl + 0.02)
	for i in SPOTS:
		var on: bool = i < l.size() and l[i].pos.distance_squared_to(cam) < 8100; spots[i].visible = on; warm[i].visible = on and not l[i].sell.is_empty()
		if not on: continue
		var v: Veh = l[i]; var fr: Transform3D = view.vv[v.id].global_transform; spots[i].global_transform = fr * Transform3D(Basis(Vector3.RIGHT, -0.2), Vector3(0, 1.7, -v.hl - 0.1)); warm[i].global_position = fr * Vector3(2.3, 2.4, 0.6)
