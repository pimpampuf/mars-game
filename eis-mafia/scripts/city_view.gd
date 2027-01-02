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
var wetter: Array = []       # alles draußen, auf dem Schnee liegen kann und dessen Lampen ausfallen (news_view.gd)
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
		var a := i * 0.9 + 0.3 * sin(i * 5.0); var m := D.mi("x_ball", self, City.at(a, 560.0 + 90 * sin(i * 3.0)) + Vector3(0, -8, 0), i); m.scale = Vector3(95 + 30 * sin(i * 2.0), 24 + 9 * sin(i * 4.0), 50); m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; D.tint(m, [Color("5d8f6a")])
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
# Punkt u Meter weit auf der Linie: [Ort, Richtung]
func _along(l: PackedVector3Array, u: float) -> Array:
	for i in l.size() - 1:
		var L := l[i].distance_to(l[i + 1])
		if u <= L or i == l.size() - 2: return [l[i].lerp(l[i + 1], minf(1.0, u / maxf(L, 0.001))), (l[i + 1] - l[i]).normalized()]
		u -= L
	return [l[0], Vector3.FORWARD]
# erster Schnittpunkt zweier Linien: [Meter auf a, Meter auf b, Ort]
func _cross(a: PackedVector3Array, b: PackedVector3Array) -> Array:
	var ua := 0.0
	for i in a.size() - 1:
		var ub := 0.0
		for j in b.size() - 1:
			var q = Geometry2D.segment_intersects_segment(Vector2(a[i].x, a[i].z), Vector2(a[i + 1].x, a[i + 1].z), Vector2(b[j].x, b[j].z), Vector2(b[j + 1].x, b[j + 1].z))
			if q != null: var p := Vector3(q.x, 0, q.y); return [ua + a[i].distance_to(p), ub + b[j].distance_to(p), p]
			ub += b[j].distance_to(b[j + 1])
		ua += a[i].distance_to(a[i + 1])
	return []
func _streets() -> void:
	street = ShaderMaterial.new(); street.shader = load("res://shaders/road.gdshader"); var C := s.city
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); st.set_normal(Vector3.UP); var at_node := {}; var geo := []
	for e in C.roads:
		var P: PackedVector3Array = e.pts; var n := P.size(); var side := PackedVector3Array()
		for i in n: var d := (P[mini(i + 1, n - 1)] - P[maxi(i - 1, 0)]).normalized(); side.append(Vector3(-d.z, 0, d.x))
		# cut[Seite][Ende]: so viele Meter Bordstein fehlen an der Kreuzung
		var G := {"e": e, "side": side, "cut": [[0.0, 0.0], [0.0, 0.0]]}; geo.append(G)
		for q in [[e.a, 0], [e.b, 1]]:
			var leg := {"g": G, "end": q[1], "d": ((P[1] - P[0]) if q[1] == 0 else (P[n - 2] - P[n - 1])).normalized(), "line": {}}
			for g in 2:
				var l := PackedVector3Array(); for i in n: l.append(P[i] + side[i] * (g * 2 - 1) * 5.35)
				if q[1] == 1: l.reverse()
				leg.line[g] = l
			if not at_node.has(q[0]): at_node[q[0]] = []
			at_node[q[0]].append(leg)
	for id in at_node:
		var c: Vector3 = C.nodes[id]; var l: Array = at_node[id]; var disc := []; var disc2 := []
		for i in 25: var v := Vector3(cos(i * TAU / 24), 0, sin(i * TAU / 24)); disc.append(c + v * 5.35); disc2.append(c + v * City.LOT)
		_fan(st, c, disc2, 0, 0); _fan(st, c, disc, 2, 0); l.sort_custom(func(a, b): return atan2(a.d.x, a.d.z) < atan2(b.d.x, b.d.z))
		for i in l.size():
			var A: Dictionary = l[i]; var B: Dictionary = l[(i + 1) % l.size()]; if l.size() < 2: break
			var w := fposmod(atan2(B.d.x, B.d.z) - atan2(A.d.x, A.d.z), TAU); if w > 3.6 or w < 0.2: continue
			# welche Seite von A zeigt zu B (Seite 1 ist rechts in Bauchrichtung der Straße)
			var ga: int = 0 if A.end == 0 else 1; var gb: int = 1 if B.end == 0 else 0
			var X := _cross(A.line[ga], B.line[gb]); if X.is_empty(): continue
			var k := minf(4.0, 1.6 + w * 1.6); var pa := _along(A.line[ga], X[0] + k); var pb := _along(B.line[gb], X[1] + k); var I: Vector3 = X[2]
			A.g.cut[ga][A.end] = X[0] + k; B.g.cut[gb][B.end] = X[1] + k
			var arc := []; var arc2 := []; var out: Vector3 = ((pa[0] + pb[0]) / 2 - c).normalized(); var dd := City.dist_at(I + out * 4.0)
			for j in 9: var x := j / 8.0; arc.append(pa[0] * (1 - x) * (1 - x) + I * 2 * x * (1 - x) + pb[0] * x * x)
			for j in 9: var tg: Vector3 = (arc[mini(j + 1, 8)] - arc[maxi(j - 1, 0)]).normalized(); var nn := Vector3(-tg.z, 0, tg.x); arc2.append(arc[j] + nn * (0.42 if nn.dot(out) > 0 else -0.42))
			_fan(st, I, arc, 2, 0)
			for j in 8: _fan(st, arc[j], [arc2[j], arc2[j + 1]], 1, dd); _fan(st, arc[j], [arc2[j + 1], arc[j + 1]], 1, dd)
	for G in geo:
		var e: Dictionary = G.e; var P: PackedVector3Array = e.pts; var n := P.size(); var side: PackedVector3Array = G.side; var u := 0.0
		for g in 2:
			# Bordstein, an den Kreuzungen gekürzt
			var l := PackedVector3Array(); var tot := 0.0; var sg: float = g * 2 - 1.0
			for i in n: l.append(P[i] + side[i] * sg * 5.35); if i: tot += l[i].distance_to(l[i - 1])
			var from: float = G.cut[g][0]; var to: float = tot - G.cut[g][1]; var x := 0.0
			for i in n - 1:
				var L := l[i].distance_to(l[i + 1]); var t0 := clampf((from - x) / L, 0, 1); var t1 := clampf((to - x) / L, 0, 1); x += L
				if t1 - t0 < 0.001: continue
				var a := l[i].lerp(l[i + 1], t0); var b := l[i].lerp(l[i + 1], t1); var na := side[i].lerp(side[i + 1], t0) * sg * 0.42; var nb := side[i].lerp(side[i + 1], t1) * sg * 0.42; var dd := City.dist_at((a + b) / 2 + na * 5)
				if g: _quad(st, a, a + na, b, b + nb, 1, dd)
				else: _quad(st, a + na, a, b + nb, b, 1, dd)
		for i in n - 1:
			var L := P[i].distance_to(P[i + 1]); var a := P[i]; var b := P[i + 1]; var x := side[i]; var y := side[i + 1]
			for g in [-1.0, 1.0]:
				var o0: float = 5.2 if g > 0 else -City.LOT; var o1: float = City.LOT if g > 0 else -5.2; _quad(st, a + x * o0, a + x * o1, b + y * o0, b + y * o1, 0, 0, u, u + L, o0, o1)
			_quad(st, a - x * 5.35, a + x * 5.35, b - y * 5.35, b + y * 5.35, 2, 0)
			if u > maxf(G.cut[0][0], G.cut[1][0]) + 4.5 and u + L < e.len - maxf(G.cut[0][1], G.cut[1][1]) - 4.5: _quad(st, a - x * 0.09, a + x * 0.09, a.lerp(b, 0.5) - x * 0.09, a.lerp(b, 0.5) + x * 0.09, 3, 0)
			u += L
		if e.len < 26 or P[0].length() < 30: continue
		for q in 2:
			# Zebrastreifen gleich hinter der abgerundeten Ecke
			var l := P.duplicate(); if q: l.reverse()
			var at := maxf(G.cut[0][q], G.cut[1][q]) + 1.7; if at > e.len * 0.42: continue
			var h := _along(l, at); var c: Vector3 = h[0]; var f: Vector3 = h[1]; var r := Vector3(-f.z, 0, f.x)
			for z in 9: var o := c + r * (-4.6 + z * 1.15); _quad(st, o - r * 0.29 - f * 1.3, o + r * 0.29 - f * 1.3, o - r * 0.29 + f * 1.3, o + r * 0.29 + f * 1.3, 3, 0)
	_mesh(st, street)
# Häuser werfen ihren Schatten über einen einfachen Körper mit Dach, alle zusammen in einem Netz. Spart die Hälfte der Dreiecke.
var _shade_st := SurfaceTool.new()
var _shape := {}
func _shade(m: MeshInstance3D) -> void:
	if not _shape.has(m.mesh):
		if _shape.is_empty(): _shade_st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var X := 0.0; var Z := 0.0; var yx := 0.0; var yz := 0.0; var ym := 0.0; var V := PackedVector3Array()
		for q in m.mesh.get_surface_count(): V.append_array(m.mesh.surface_get_arrays(q)[Mesh.ARRAY_VERTEX])
		for v in V: if v.y < 4.0 and v.y > 1.5: X = maxf(X, absf(v.x)); Z = maxf(Z, v.z)
		for v in V:
			if absf(v.x) > X * 0.93: yx = maxf(yx, v.y)
			if v.z > Z * 0.93: yz = maxf(yz, v.y)
		_shape[m.mesh] = [X - 0.18, Z - 0.18, yx - 0.25, yz - 0.25]
	var h: Array = _shape[m.mesh]; var x: float = h[0]; var z: float = h[1]; var y := minf(h[2], h[3]); var top := maxf(h[2], h[3]); if top - y < 0.7: top = y
	var c := [Vector3(-x, 0, -z), Vector3(x, 0, -z), Vector3(x, 0, z), Vector3(-x, 0, z), Vector3(-x, y, -z), Vector3(x, y, -z), Vector3(x, y, z), Vector3(-x, y, z)]
	c.append_array([Vector3(0, top, -z), Vector3(0, top, z)] if h[3] >= h[2] else [Vector3(-x, top, 0), Vector3(x, top, 0)])
	var f := [0, 4, 5, 0, 5, 1, 1, 5, 6, 1, 6, 2, 2, 6, 7, 2, 7, 3, 3, 7, 4, 3, 4, 0]
	f.append_array([4, 8, 5, 6, 9, 7, 4, 7, 9, 4, 9, 8, 5, 8, 9, 5, 9, 6] if h[3] >= h[2] else [4, 7, 8, 5, 9, 6, 4, 8, 9, 4, 9, 5, 7, 6, 9, 7, 9, 8])
	for i in f: _shade_st.add_vertex(m.transform * c[i])
func _props() -> void:
	for p in s.city.props:
		var n: String = p[0]; var m := D.mi(n, self, p[1], p[2]); m.scale = Vector3.ONE * p[4]; D.tint(m, p[3]); wetter.append(m)
		if n == "b_rad_rad": wheel = m
		if n == "b_huette": m.position.y = -0.27
		if n.begins_with("h_"): m.lod_bias = 0.35; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _shade(m)
		elif n.begins_with("d_container") or n.begins_with("b_"): m.lod_bias = 0.6; m.visibility_range_end = 150.0 if n in ["b_huette", "b_garage", "b_stand"] else 0.0
		elif n in ["d_tree", "d_tree2", "d_palm"]: m.lod_bias = 0.6; m.visibility_range_end = 170
		else:
			m.visibility_range_end = 80
			if n != "d_lamp" and n != "d_umbrella": m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; m.visibility_range_end = 60
	_shade_st.generate_normals(); var sh := _mesh(_shade_st, null); sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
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
	for i in D.N:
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
	for i in D.N:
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
