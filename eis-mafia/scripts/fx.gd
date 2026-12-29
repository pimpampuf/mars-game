class_name Fx
extends Node3D
# Alle Effekte: Teilchen, Kleckse, Leuchtspuren, schwebende Zahlen. Rechnet selbst, damit alles gleich comicartig aussieht.
const N := 700
const SN := 260
var mm := MultiMesh.new(); var sm := MultiMesh.new()
var P: Array = []            # [pos, vel, alter, dauer, größe0, größe1, farbe, schwerkraft, drehung, bremse]
var S: Array = []; var si := 0
var lights: Array = []; var li := 0
var texts: Array = []
var trails: Array = []
var font: Font
func _ready() -> void:
	font = load("res://fonts/LilitaOne-Regular.ttf")
	var sp := SphereMesh.new(); sp.radius = 0.5; sp.height = 1.0; sp.radial_segments = 10; sp.rings = 6
	var mt := StandardMaterial3D.new(); mt.vertex_color_use_as_albedo = true; mt.vertex_color_is_srgb = true; mt.roughness = 0.55; mt.emission_enabled = true; mt.emission = Color(0.0, 0.0, 0.0); mt.rim_enabled = true; mt.rim = 0.4; sp.material = mt
	mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.mesh = sp; mm.instance_count = N; mm.visible_instance_count = 0
	var a := MultiMeshInstance3D.new(); a.multimesh = mm; a.custom_aabb = AABB(Vector3(-250, -10, -250), Vector3(500, 100, 500)); add_child(a)
	var cy := SphereMesh.new(); cy.radius = 0.5; cy.height = 1.0; cy.radial_segments = 12; cy.rings = 5; var ms := StandardMaterial3D.new(); ms.vertex_color_use_as_albedo = true; ms.vertex_color_is_srgb = true; ms.roughness = 0.25; cy.material = ms
	sm.transform_format = MultiMesh.TRANSFORM_3D; sm.use_colors = true; sm.mesh = cy; sm.instance_count = SN; sm.visible_instance_count = SN
	for i in SN: sm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ZERO), Vector3(0, -50, 0))); S.append(null)
	var b := MultiMeshInstance3D.new(); b.multimesh = sm; b.custom_aabb = a.custom_aabb; b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(b)
	for i in 6: var l := OmniLight3D.new(); l.light_energy = 0; l.omni_range = 9; add_child(l); lights.append([l, 0.0, 1.0])
func p(pos: Vector3, vel: Vector3, life: float, s0: float, s1: float, col: Color, g := 0.0, drag := 0.0) -> void:
	if P.size() < N: P.append([pos, vel, 0.0, life, s0, s1, col, g, randf() * TAU, drag])
func rv(k := 1.0) -> Vector3: return Vector3(randfn(0, 1), randfn(0, 1), randfn(0, 1)) * k
func light(pos: Vector3, col: Color, e: float, d: float, r := 9.0) -> void:
	var q: Array = lights[li]; li = (li + 1) % lights.size(); q[0].position = pos; q[0].light_color = col; q[0].omni_range = r; q[1] = e; q[2] = d
func splat(pos: Vector3, n: Vector3, col: Color, r: float) -> void:
	var y := n.normalized(); var x := y.cross(Vector3(0.3, 0.2, 1)).normalized(); var z := x.cross(y)
	for i in 1 + int(r * 4):
		var o := (x * randfn(0, 1) + z * randfn(0, 1)) * r * (0.0 if i == 0 else 0.75); var q := r * (1.0 if i == 0 else randf_range(0.2, 0.5))
		sm.set_instance_transform(si, Transform3D(Basis(x * q * 1.6, y * minf(0.06, q * 0.2), z * q * 1.6 * randf_range(0.8, 1.2)), pos + o + y * 0.015)); sm.set_instance_color(si, col.lerp(Color.WHITE, randf() * 0.15)); si = (si + 1) % SN
func cream(pos: Vector3, col: Color, n: int, k := 1.0) -> void:
	for i in n: p(pos + rv(0.08 * k), rv(2.4 * k) + Vector3(0, 2.2 * k, 0), randf_range(0.35, 0.8), randf_range(0.10, 0.24) * k, 0.02, col.lerp(Color.WHITE, randf() * 0.35), 13)
func smoke(pos: Vector3, n: int, k := 1.0, col := Color("efe3d2"), up := 1.0) -> void:
	for i in n: p(pos + rv(0.15 * k), rv(0.7 * k) + Vector3(0, up, 0), randf_range(0.5, 1.1), 0.18 * k, 0.75 * k, col, -0.4, 2.0)
func tracer(a: Vector3, b: Vector3, col: Color, w := 0.045, fade := 0.09) -> void:
	var m := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3.ONE; m.mesh = bm; var mt := StandardMaterial3D.new(); mt.albedo_color = col; mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.material_override = mt; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(m); trails.append([m, a, b, 0.0, fade, w]); _trail(trails[-1])
func _trail(q: Array) -> void:
	var a: Vector3 = q[1]; var b: Vector3 = q[2]; var k: float = q[3] / q[4]; var l := a.distance_to(b); if l < 0.1: return
	var d := (b - a) / l; var s := a + d * l * clampf(k * 1.1, 0, 0.95); var e := a + d * l * clampf(k * 1.1 + 0.4, 0, 1); var ll := maxf(0.05, s.distance_to(e)); var x := d.cross(Vector3.UP).normalized() if absf(d.y) < 0.98 else Vector3.RIGHT
	q[0].transform = Transform3D(Basis(x * q[5] * (1 - k * 0.6), x.cross(d) * q[5] * (1 - k * 0.6), -d * ll), (s + e) / 2)
func boom(pos: Vector3, r: float, col: Color) -> void:
	light(pos + Vector3(0, 1, 0), Color("ffb060"), 7.0 if r > 2.5 else 2.5, 0.35, r * 3.5)
	if r > 2.5:
		for i in 14: p(pos + rv(0.3), rv(4.5) + Vector3(0, 2, 0), randf_range(0.18, 0.4), r * 0.32, 0.05, [Color("ffe9a0"), Color("ffb03a"), Color("ff6a2a")][i % 3], 0, 4)
		for i in 10: p(pos + rv(r * 0.12), rv(1.6) + Vector3(0, 1.5, 0), randf_range(0.35, 0.75), r * 0.2, r * 0.42, [Color("fff2b0"), Color("ffc04a"), Color("ff7a2a")][i % 3], -1, 2)
		for i in 26: p(pos, Vector3(randfn(0, 1), absf(randfn(0.4, 0.8)), randfn(0, 1)).normalized() * randf_range(6, 15), randf_range(0.6, 1.3), 0.2, 0.03, Color("ffcf50"), 14, 0.6)
		smoke(pos, 16, r * 0.42, Color("6a5a5a"), 2.2); smoke(pos, 8, r * 0.3, Color("f3e6d6"), 1.0)
	cream(pos, col, int(8 + r * 5), 0.7 + r * 0.32)
	if pos.y < 1.5: splat(Vector3(pos.x, 0, pos.z), Vector3.UP, col, 0.3 + r * 0.24)
func text(pos: Vector3, s: String, col: Color, size := 1.0) -> void:
	var l := Label3D.new(); l.text = s; l.font = font; l.font_size = 64; l.outline_size = 18; l.modulate = col; l.outline_modulate = Color(0.13, 0.06, 0.1); l.billboard = BaseMaterial3D.BILLBOARD_ENABLED; l.no_depth_test = true; l.fixed_size = true; l.pixel_size = 0.0009 * size; l.position = pos; add_child(l); texts.append([l, 0.0, Vector3(randf_range(-0.6, 0.6), 1.9, 0)])
func hearts(pos: Vector3) -> void:
	for i in 7: p(pos + rv(0.25), Vector3(randfn(0, 0.5), 1.6 + randf(), randfn(0, 0.5)), 0.9, 0.16, 0.03, Color("ff5a8a"), -0.5, 1)
func update(dt: float) -> void:
	var i := 0; var vc := get_viewport().get_camera_3d(); var cp := vc.global_position if vc else Vector3.ZERO
	while i < P.size():
		var q: Array = P[i]; q[2] += dt
		if q[2] >= q[3]: P[i] = P[-1]; P.pop_back(); continue
		q[1].y -= q[7] * dt
		if q[9] > 0: q[1] *= exp(-q[9] * dt)
		q[0] += q[1] * dt
		if q[0].y < 0.04 and q[7] > 0: q[0].y = 0.04; q[1] = Vector3.ZERO
		var k: float = q[2] / q[3]; var z: float = lerpf(q[4], q[5], k) if q[5] < q[4] else lerpf(q[4], q[5], 1 - (1 - k) * (1 - k)) * (1.0 - smoothstep(0.65, 1.0, k))
		var cd: float = q[0].distance_squared_to(cp)
		if cd < 9: z *= maxf(0, cd / 9 - 0.25)
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, q[8]).scaled(Vector3(z, z, z)), q[0])); mm.set_instance_color(i, q[6]); i += 1
	mm.visible_instance_count = P.size()
	for q in lights: q[1] = maxf(0, q[1] - dt * q[1] / q[2] * 3.0 - dt); q[0].light_energy = q[1]; q[0].visible = q[1] > 0.02
	for q in trails.duplicate():
		q[3] += dt
		if q[3] >= q[4]: q[0].queue_free(); trails.erase(q)
		else: _trail(q)
	for q in texts.duplicate():
		q[1] += dt; q[0].position += q[2] * dt; q[2] *= exp(-2.5 * dt); var k: float = q[1] / 0.95; var sc := 1.0 + 0.7 * maxf(0, 1 - k * 7); q[0].font_size = int(64 * sc); q[0].modulate.a = 1.0 - smoothstep(0.6, 1.0, k); q[0].outline_modulate.a = q[0].modulate.a
		if k >= 1: q[0].queue_free(); texts.erase(q)
