class_name CityView
extends Node3D
# Zeigt die Stadt: Insel, Meer, Himmel, Straßen, Häuser, Tore, Läden, Fundkisten, Lager innen.
var s: Sim
var ground: ShaderMaterial
var street: ShaderMaterial
var wheel: MeshInstance3D
var gates: Array = []
var boxes: Array = []
var signs: Array = []
var sun: DirectionalLight3D
var env: Environment
var t := 0.0
var dealers: Array = []
var stock: Array = []        # je Lager {node, key, lamps}
var _own := []
func setup(sim: Sim) -> void:
	s = sim
	sun = DirectionalLight3D.new(); sun.rotation = Vector3(-0.72, 0.75, 0); sun.light_color = Color("ffe2b4"); sun.light_energy = 1.55; sun.shadow_enabled = true; sun.directional_shadow_max_distance = 75; sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS; sun.directional_shadow_split_1 = 0.28; sun.directional_shadow_fade_start = 0.85; sun.shadow_blur = 1.2; add_child(sun)
	env = Environment.new(); env.background_mode = Environment.BG_SKY; var sk := Sky.new(); var sm := ShaderMaterial.new(); sm.shader = load("res://shaders/sky.gdshader"); sk.sky_material = sm; sk.process_mode = Sky.PROCESS_MODE_INCREMENTAL; env.sky = sk
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color("c9d6ff"); env.ambient_light_energy = 0.85; env.tonemap_mode = Environment.TONE_MAPPER_AGX; env.tonemap_white = 5.0; env.tonemap_exposure = 1.12; env.adjustment_enabled = true; env.adjustment_saturation = 1.22; env.adjustment_contrast = 1.06
	env.fog_enabled = true; env.fog_light_color = Color("f7cfa2"); env.fog_density = 0.0011; env.fog_sky_affect = 0.0; env.glow_enabled = true; env.glow_intensity = 0.5; env.glow_bloom = 0.04; env.glow_hdr_threshold = 1.3; env.ssao_enabled = false; env.ssao_radius = 1.1; env.ssao_intensity = 1.6
	var we := WorldEnvironment.new(); we.environment = env; add_child(we)
	_island(); _streets(); _props(); _occluder(); _lagers()
	for i in s.city.loot.size():
		var b := D.mi("i_lootbox" if s.city.loot[i].rich else "i_crate", self, s.city.loot[i].pos, float(i) * 1.7); b.scale = Vector3.ONE * 1.25; b.visibility_range_end = 70; boxes.append(b)
	for i in s.city.shops.size():
		var q: Dictionary = s.city.shops[i]; var ring := MeshInstance3D.new(); var tm := TorusMesh.new(); tm.inner_radius = 1.5 if q.kind != "werkstatt" else 4.2; tm.outer_radius = tm.inner_radius + 0.18; tm.rings = 32; tm.ring_segments = 4; ring.mesh = tm; ring.position = q.pos + Vector3(0, 0.03, 0); ring.scale.y = 0.15
		var mt := StandardMaterial3D.new(); mt.albedo_color = {"markt": Color("4fd0ff"), "dealer": Color("ff5ad0"), "werkstatt": Color("ffd23c")}[q.kind]; mt.emission_enabled = true; mt.emission = mt.albedo_color; mt.emission_energy_multiplier = 0.8; ring.material_override = mt; ring.visibility_range_end = 70; ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(ring); signs.append(ring)
		if q.kind == "dealer":
			var pu := Puppet.new(); add_child(pu); pu.setup("dealer"); pu.st.pos = q.pos - D.fwd(q.yaw) * 0.9; pu.st.yaw = q.yaw; pu.st.weapon = ""; dealers.append(pu)
func _mesh(st: SurfaceTool, m: Material) -> MeshInstance3D:
	var n := MeshInstance3D.new(); n.mesh = st.commit(); n.material_override = m; n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(n); return n
func _island() -> void:
	# Scheibe, die am Ufer ins Meer abfällt
	ground = ShaderMaterial.new(); ground.shader = load("res://shaders/ground.gdshader"); ground.set_shader_parameter("amp", PackedFloat32Array(City.AMP)); ground.set_shader_parameter("pha", PackedFloat32Array(City.PHA))
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); st.set_normal(Vector3.UP); var N := 128; var pr := [0.0, 0.5, 0.93, 1.0, 1.0, 1.0]; var ad := [0.0, 0.0, 0.0, -5.0, 0.0, 9.0]; var ys := [-0.04, -0.04, -0.04, -0.05, -0.32, -1.6]
	for j in pr.size():
		for i in N + 1: var a := i * TAU / N; st.add_vertex(City.at(a, City.shore(a) * pr[j] + ad[j]) + Vector3(0, ys[j], 0))
	for j in pr.size() - 1:
		for i in N: var o := j * (N + 1) + i; for q in [o, o + N + 1, o + 1, o + 1, o + N + 1, o + N + 2]: st.add_index(q)
	_mesh(st, ground)
	var se := MeshInstance3D.new(); var sp := PlaneMesh.new(); sp.size = Vector2(3000, 3000); se.mesh = sp; se.position = Vector3(0, -0.28, 0); var smm := ShaderMaterial.new(); smm.shader = load("res://shaders/sea.gdshader"); se.material_override = smm; se.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(se)
	# ferne Inseln am Horizont
	for i in 7:
		var a := i * 0.9 + 0.3 * sin(i * 5.0); var m := D.mi("x_ball", self, City.at(a, 560.0 + 90 * sin(i * 3.0)) + Vector3(0, -8, 0), i); m.scale = Vector3(90 + 30 * sin(i * 2.0), 34 + 16 * sin(i * 4.0), 50); m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; D.tint(m, [Color("6f9a5a")])
	if not s.city.pond.is_empty():
		var p: Dictionary = s.city.pond; var cy := CylinderMesh.new(); cy.top_radius = p.r - 0.4; cy.bottom_radius = p.r; cy.height = 0.1; cy.radial_segments = 40; cy.rings = 0; var m := MeshInstance3D.new(); m.mesh = cy; m.position = p.pos + Vector3(0, 0.02, 0); var mt := StandardMaterial3D.new(); mt.albedo_color = Color("3f9fb0"); mt.roughness = 0.08; m.material_override = mt; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(m)
		for i in 30: var a := i * TAU / 30; var b := D.mi("x_ball", self, p.pos + Vector3(cos(a), 0, sin(a)) * (p.r - 0.2) + Vector3(0, 0.08, 0), i); b.scale = Vector3(0.95, 0.38 + 0.12 * sin(i * 7.0), 0.6); D.tint(b, [Color("b8ada0").darkened(0.15 * absf(sin(i * 3.0)))]); b.visibility_range_end = 90
# ---- Straßen als flache Bänder übereinander: Gehweg, Bordstein, Asphalt, Markierung
const LAY := [-0.02, -0.012, -0.004, 0.004]
func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, k: int, dd: int, u0 := 0.0, u1 := 0.0, v0 := 0.0, v1 := 0.0) -> void:
	# a,b vorne links/rechts, c,d hinten links/rechts
	st.set_uv2(Vector2(k, dd)); var y := Vector3(0, LAY[k], 0)
	for q in [[a, u0, v0], [c, u1, v0], [b, u0, v1], [b, u0, v1], [c, u1, v0], [d, u1, v1]]: st.set_uv(Vector2(q[1], q[2])); st.add_vertex(q[0] + y)
func _fan(st: SurfaceTool, c: Vector3, l: Array, k: int, dd: int) -> void:
	var y := Vector3(0, LAY[k], 0); st.set_uv2(Vector2(k, dd))
	for i in l.size() - 1:
		var tri := [c, l[i], l[i + 1]]; if (l[i] - c).cross(l[i + 1] - c).y > 0: tri = [c, l[i + 1], l[i]]
		for q in tri: st.set_uv(Vector2(q.x, q.z)); st.add_vertex(q + y)
func _streets() -> void:
	street = ShaderMaterial.new(); street.shader = load("res://shaders/road.gdshader"); var C := s.city
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); st.set_normal(Vector3.UP); var at_node := {}
	for e in C.roads:
		var P: PackedVector3Array = e.pts; var n := P.size(); var u := 0.0; var side := PackedVector3Array()
		for i in n: var d := (P[mini(i + 1, n - 1)] - P[maxi(i - 1, 0)]).normalized(); side.append(Vector3(-d.z, 0, d.x))
		for i in n - 1:
			var L := P[i].distance_to(P[i + 1]); var a := P[i]; var b := P[i + 1]; var x := side[i]; var y := side[i + 1]
			for g in [-1.0, 1.0]:
				var dd := City.dist_at((a + b) / 2 + x * g * 7.0)
				var o0: float = 5.2 if g > 0 else -City.LOT; var o1: float = City.LOT if g > 0 else -5.2; _quad(st, a + x * o0, a + x * o1, b + y * o0, b + y * o1, 0, dd, u, u + L, o0, o1)
				o0 = 5.25 if g > 0 else -5.8; o1 = 5.8 if g > 0 else -5.25; _quad(st, a + x * o0, a + x * o1, b + y * o0, b + y * o1, 1, dd)
			_quad(st, a - x * 5.35, a + x * 5.35, b - y * 5.35, b + y * 5.35, 2, 0)
			var mid := (a + b) / 2
			if C.node_dist(mid) > 14.0: _quad(st, a - x * 0.09, a + x * 0.09, a.lerp(b, 0.5) - x * 0.09, a.lerp(b, 0.5) + x * 0.09, 3, 0)
			u += L
		for q in [[e.a, 1], [e.b, -1]]:
			var i0: int = 0 if q[1] > 0 else n - 1; var d := (P[i0 + q[1]] - P[i0]).normalized()
			if not at_node.has(q[0]): at_node[q[0]] = []
			at_node[q[0]].append(d)
			if e.len > 26 and P[0].length() > 30:
				# Zebrastreifen: Ort 9 m hinter der Kreuzung
				var acc := 0.0; var i: int = i0
				while acc < 9.5: acc += P[i].distance_to(P[i + q[1]]); i += q[1]
				var c := P[i]; var f := (P[i] - P[i - q[1]]).normalized(); var r := Vector3(-f.z, 0, f.x)
				for z in 9: var o := c + r * (-4.6 + z * 1.15); _quad(st, o - r * 0.29 - f * 1.3, o + r * 0.29 - f * 1.3, o - r * 0.29 + f * 1.3, o + r * 0.29 + f * 1.3, 3, 0)
	for id in at_node:
		var c: Vector3 = C.nodes[id]; var l: Array = at_node[id]; var disc := []; var disc2 := []
		for i in 25: var v := Vector3(cos(i * TAU / 24), 0, sin(i * TAU / 24)); disc.append(c + v * 5.35); disc2.append(c + v * City.LOT)
		_fan(st, c, disc2, 0, 0); _fan(st, c, disc, 2, 0); l.sort_custom(func(a, b): return atan2(a.x, a.z) < atan2(b.x, b.z))
		for i in l.size():
			# abgerundete Ecke
			var a: Vector3 = l[i]; var b: Vector3 = l[(i + 1) % l.size()]; var w := fposmod(atan2(b.x, b.z) - atan2(a.x, a.z), TAU)
			if w > 2.75 or w < 0.3: continue
			var I := c + (a + b) * (5.35 / sin(w)); var k := 3.4; var arc := []; var arc2 := []; var out := (a + b).normalized(); var dd := City.dist_at(I + out * 4.0)
			for j in 9: var x := j / 8.0; arc.append(I + a * k * (1 - x) * (1 - x) + b * k * x * x)
			for j in 9: var tg: Vector3 = (arc[mini(j + 1, 8)] - arc[maxi(j - 1, 0)]).normalized(); var nn := Vector3(-tg.z, 0, tg.x); arc2.append(arc[j] + nn * (0.45 if nn.dot(out) > 0 else -0.45))
			_fan(st, I, arc, 2, 0)
			for j in 8: _fan(st, arc[j], [arc2[j], arc2[j + 1]], 1, dd); _fan(st, arc[j], [arc2[j + 1], arc[j + 1]], 1, dd)
	_mesh(st, street)
func _props() -> void:
	for p in s.city.props:
		var n: String = p[0]; var m := D.mi(n, self, p[1], p[2]); m.scale = Vector3.ONE * p[4]; D.tint(m, p[3])
		if n == "b_rad_rad": wheel = m
		if n.begins_with("h_"): m.lod_bias = 0.5
		elif n.begins_with("d_container") or n.begins_with("b_"): m.lod_bias = 0.6; if n in ["b_huette", "b_garage", "b_stand"]: m.visibility_range_end = 150
		elif n in ["d_tree", "d_tree2", "d_palm"]: m.lod_bias = 0.6; m.visibility_range_end = 170
		else:
			m.visibility_range_end = 80
			if n != "d_lamp" and n != "d_umbrella": m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; m.visibility_range_end = 60
	# Steg im Hafen
	var a := PI / 4; var f := City.at(a, 1.0); var y := D.yaw_of(f)
	for q in [[204.0, 0.0, 5.0, 24.0], [214.0, -13.0, 26.0, 3.5]]: var m := D.mi("x_cube", self, City.loc(City.at(a, q[0]), y, q[1], 0) + Vector3(0, 0.12, 0), y); m.scale = Vector3(q[2], 0.3, q[3]); D.tint(m, [Color("a8794a")])
	for i in 14: var m := D.mi("x_cube", self, City.loc(City.at(a, 193.0 + i / 2 * 3.6), y, -2.5 if i % 2 else 2.5, 0), y); m.scale = Vector3(0.35, 2.0, 0.35); D.tint(m, [Color("6a4a30")])
func _occluder() -> void:
	# verdeckt alles, was hinter Häusern liegt
	var V := PackedVector3Array(); var I := PackedInt32Array()
	for h in s.city.houses:
		if h[3] < 4.0: continue
		var b := V.size(); var x: float = h[2].x - 0.45; var z: float = h[2].y - 0.45; var y: float = h[3] * 0.82
		for q in 8: V.append(City.loc(h[0], h[1], x if q & 1 else -x, z if q & 2 else -z) + Vector3(0, y if q & 4 else 0.0, 0))
		for q in [0, 1, 5, 0, 5, 4, 1, 3, 7, 1, 7, 5, 3, 2, 6, 3, 6, 7, 2, 0, 4, 2, 4, 6, 4, 5, 7, 4, 7, 6]: I.append(b + q)
	var o := ArrayOccluder3D.new(); o.set_arrays(V, I); var n := OccluderInstance3D.new(); n.occluder = o; add_child(n); get_viewport().use_occlusion_culling = true
func _lagers() -> void:
	D.mesh("x_cube")
	for i in 4:
		var L: Dictionary = s.city.lager[i]; var g: Array = LagerPlan.GATE; var gt := Node3D.new(); gt.position = s.city.lloc(i, Vector3(g[0], 0, g[1])); gt.rotation.y = L.yaw; add_child(gt); gates.append(gt)
		for k in 6: var m := D.mi("x_cube", gt, Vector3(0, 0.32 + k * 0.63, 0)); m.scale = Vector3(g[2], 0.58, 0.16); D.tint(m, [D.COL[i].darkened(0.15 if k % 2 else 0.0)])
		if D._lib.has("b_lager_in"): var m := D.mi("b_lager_in", self, L.pos, L.yaw); m.visibility_range_end = 48; D.tint(m, [Color(D.COL[i]).lightened(0.35), D.COLD[i]])
		var n := Node3D.new(); n.position = L.pos; n.rotation.y = L.yaw; add_child(n); var tu := Node3D.new(); n.add_child(tu)
		for p in LagerPlan.LAMPS: var l := OmniLight3D.new(); l.position = p; l.omni_range = 9.5; l.light_energy = 1.7; l.light_color = Color("ffdca8"); n.add_child(l)
		stock.append({"node": n, "tubs": tu, "key": ""})
func update(dt: float, cam: Vector3) -> void:
	t += dt; if wheel: wheel.rotation.z = 0.0; wheel.rotation.x = t * 0.12
	if _own != s.owner:
		_own = s.owner.duplicate(); var a: Array = []
		for d in 9: var o: int = s.owner[d]; var c: Color = D.COL[o] if o >= 0 else Color(0, 0, 0, 0); c.a = 1.0 if o >= 0 else 0.0; a.append(c)
		street.set_shader_parameter("own", a)
	for i in 4:
		gates[i].position.y = lerpf(gates[i].position.y, 3.7 if s.lager[i].open else 0.0, 1 - exp(-(3.0 if s.lager[i].open else 9.0) * dt)); gates[i].scale.y = 1.0 if gates[i].position.y < 0.3 else maxf(0.12, 1.0 - gates[i].position.y / 4.2)
		var q: Dictionary = stock[i]; q.node.visible = q.node.position.distance_squared_to(cam) < 1600
		if not q.node.visible: continue
		var key := str(s.lager[i].tubs.map(func(x): return x.f))
		if key != q.key:
			q.key = key; for x in q.tubs.get_children(): x.queue_free()
			for j in mini(s.lager[i].tubs.size(), LagerPlan.TUBS.size()): D.mi("i_tub_" + s.lager[i].tubs[j].f, q.tubs, LagerPlan.TUBS[j])
	for i in boxes.size():
		boxes[i].visible = s.loot[i] != ""; if boxes[i].visible and boxes[i].position.distance_squared_to(cam) < 900: boxes[i].scale = Vector3(1.25, 1.25 + 0.06 * maxf(0, sin(t * 4 + i)), 1.25)
	for i in signs.size(): signs[i].scale = Vector3(1 + 0.04 * sin(t * 3), 0.15, 1 + 0.04 * sin(t * 3))
	for p in dealers:
		p.visible = p.st.pos.distance_squared_to(cam) < 3600
		if p.visible: p.update(dt)
