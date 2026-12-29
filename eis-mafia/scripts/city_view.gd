class_name CityView
extends Node3D
# Zeigt die Stadt: Boden, Meer, Himmel, Häuser, Tore, Läden, Fundkisten.
var s: Sim
var ground: ShaderMaterial
var wheel: MeshInstance3D
var gates: Array = []
var boxes: Array = []
var signs: Array = []
var sun: DirectionalLight3D
var env: Environment
var t := 0.0
var dealers: Array = []
func setup(sim: Sim) -> void:
	s = sim
	sun = DirectionalLight3D.new(); sun.rotation = Vector3(-0.72, 0.75, 0); sun.light_color = Color("ffe2b4"); sun.light_energy = 1.55; sun.shadow_enabled = true; sun.directional_shadow_max_distance = 130; sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS; sun.shadow_blur = 1.2; sun.directional_shadow_split_1 = 0.08; sun.directional_shadow_split_2 = 0.2; sun.directional_shadow_split_3 = 0.45; add_child(sun)
	env = Environment.new(); env.background_mode = Environment.BG_SKY; var sk := Sky.new(); var sm := ShaderMaterial.new(); sm.shader = load("res://shaders/sky.gdshader"); sk.sky_material = sm; sk.process_mode = Sky.PROCESS_MODE_INCREMENTAL; env.sky = sk
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color("c9d6ff"); env.ambient_light_energy = 0.85; env.tonemap_mode = Environment.TONE_MAPPER_AGX; env.tonemap_white = 5.0; env.tonemap_exposure = 1.12; env.adjustment_enabled = true; env.adjustment_saturation = 1.22; env.adjustment_contrast = 1.06
	env.fog_enabled = true; env.fog_light_color = Color("f7cfa2"); env.fog_density = 0.0011; env.fog_sky_affect = 0.0; env.glow_enabled = true; env.glow_intensity = 0.5; env.glow_bloom = 0.04; env.glow_hdr_threshold = 1.3; env.ssao_enabled = true; env.ssao_radius = 1.1; env.ssao_intensity = 1.6
	var we := WorldEnvironment.new(); we.environment = env; add_child(we)
	var g := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(410, 440); g.mesh = pm; g.position = Vector3(-8, 0, 0); ground = ShaderMaterial.new(); ground.shader = load("res://shaders/ground.gdshader"); g.material_override = ground; add_child(g)
	var far := MeshInstance3D.new(); var fp := PlaneMesh.new(); fp.size = Vector2(700, 1400); far.mesh = fp; far.position = Vector3(-560, -0.05, 0); var fm := StandardMaterial3D.new(); fm.albedo_color = Color("7d9a4a"); far.material_override = fm; add_child(far)
	var far2 := far.duplicate(); far2.position = Vector3(-10, -0.06, -920); far2.scale = Vector3(0.58, 1, 1); add_child(far2); var far3 := far.duplicate(); far3.position = Vector3(-10, -0.06, 920); far3.scale = Vector3(0.58, 1, 1); add_child(far3)
	var se := MeshInstance3D.new(); var sp := PlaneMesh.new(); sp.size = Vector2(1200, 2400); se.mesh = sp; se.position = Vector3(789, 0.03, 0); var smm := ShaderMaterial.new(); smm.shader = load("res://shaders/sea.gdshader"); se.material_override = smm; add_child(se)
	for p in s.city.props:
		var m := D.mi(p[0], self, p[1], p[2]); m.scale = Vector3.ONE * p[4]; D.tint(m, p[3])
		if p[0] == "b_rad_rad": wheel = m
		if p[0].begins_with("d_") and not p[0] in ["d_tree", "d_tree2", "d_palm"]: m.visibility_range_end = 110
	for i in 4:
		var L: Dictionary = s.city.lager[i]; var gt := Node3D.new(); gt.position = L.pos + Vector3(0, 0, 5.8); add_child(gt); gates.append(gt)
		for k in 6: var m := D.mi("x_cube", gt, Vector3(0, 0.32 + k * 0.63, 0)); m.scale = Vector3(5.0, 0.58, 0.16); D.tint(m, [D.COL[i].darkened(0.15 if k % 2 else 0.0)])
		var fr := D.mi("i_lootbox", self, L.fridge + Vector3(1.6, 0, 0.2)); fr.visible = false
	for i in s.city.loot.size():
		var b := D.mi("i_lootbox" if s.city.loot[i].rich else "i_crate", self, s.city.loot[i].pos, float(i) * 1.7); b.scale = Vector3.ONE * 1.25; b.visibility_range_end = 90; boxes.append(b)
	for i in s.city.shops.size():
		var q: Dictionary = s.city.shops[i]; var ring := MeshInstance3D.new(); var tm := TorusMesh.new(); tm.inner_radius = 1.5 if q.kind != "werkstatt" else 4.2; tm.outer_radius = tm.inner_radius + 0.18; tm.rings = 32; tm.ring_segments = 4; ring.mesh = tm; ring.position = q.pos + Vector3(0, 0.02, 0); ring.scale.y = 0.15
		var mt := StandardMaterial3D.new(); mt.albedo_color = {"markt": Color("4fd0ff"), "dealer": Color("ff5ad0"), "werkstatt": Color("ffd23c")}[q.kind]; mt.emission_enabled = true; mt.emission = mt.albedo_color; mt.emission_energy_multiplier = 0.8; ring.material_override = mt; ring.visibility_range_end = 70; add_child(ring); signs.append(ring)
		if q.kind == "dealer":
			var pu := Puppet.new(); add_child(pu); pu.setup("dealer"); pu.st.pos = q.pos + Vector3(0, 0, 0.9); pu.st.yaw = 0.0; pu.st.weapon = ""; dealers.append(pu)
func update(dt: float, cam: Vector3) -> void:
	t += dt; if wheel: wheel.rotation.x = t * 0.12
	var a: Array = []
	for d in 9: var o: int = s.owner[d]; var c: Color = D.COL[o] if o >= 0 else Color(0, 0, 0, 0); c.a = 1.0 if o >= 0 else 0.0; a.append(c)
	ground.set_shader_parameter("own", a)
	for i in 4: gates[i].position.y = lerpf(gates[i].position.y, 3.7 if s.lager[i].open else 0.0, 1 - exp(-(3.0 if s.lager[i].open else 9.0) * dt)); gates[i].scale.y = 1.0 if gates[i].position.y < 0.3 else maxf(0.12, 1.0 - gates[i].position.y / 4.2)
	for i in boxes.size():
		boxes[i].visible = s.loot[i] != ""; if boxes[i].visible and boxes[i].position.distance_squared_to(cam) < 900: boxes[i].scale = Vector3(1.25, 1.25 + 0.06 * maxf(0, sin(t * 4 + i)), 1.25)
	for i in signs.size(): signs[i].scale = Vector3(1 + 0.04 * sin(t * 3), 0.15, 1 + 0.04 * sin(t * 3))
	for p in dealers:
		p.visible = p.st.pos.distance_squared_to(cam) < 4900
		if p.visible: p.update(dt)
