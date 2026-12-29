class_name Eis
extends Node3D
# Ein Eis zum Ansehen: Waffel oder Becher, darauf eine Kugel in der Farbe der Sorte und Streusel.
const TOP := [0.24, 0.18]
const SPR := ["ff3a6a", "3a9aff", "ffd23c", "7be04a", "ffffff"]
static var _spr: ArrayMesh
var base: MeshInstance3D; var ball: MeshInstance3D; var dots: MeshInstance3D; var cur := -1
# cupp: -1 nichts, 0 Waffel, 1 Becher. k: wie viel Kugel schon drauf ist (0 bis 1)
func put(cupp: int, f := "", k := 1.0, spr := false) -> void:
	visible = cupp >= 0
	if cupp < 0: return
	if cur != cupp:
		cur = cupp; for q in get_children(): q.queue_free()
		base = D.mi("i_cup" if cupp else "i_cone", self); ball = D.mi("x_ball", self); dots = MeshInstance3D.new(); dots.mesh = sprinkles(); add_child(dots)
		for q in [base, ball, dots]: q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ball.visible = f != "" and k > 0.02; dots.visible = ball.visible and spr
	if ball.visible:
		var r := 0.088 * k; ball.position = Vector3(0, TOP[cupp] - 0.05 * (1 - k), 0); ball.scale = Vector3(1, 0.94, 1) * r; D.tint(ball, [D.FCOL[f]])
		dots.position = ball.position; dots.scale = Vector3.ONE * r
static func sprinkles() -> ArrayMesh:
	if _spr: return _spr
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var box := BoxMesh.new(); box.size = Vector3(0.09, 0.09, 0.3)
	for i in 26:
		var y := 1.0 - (i + 0.5) / 26.0 * 0.95; var a := i * 2.399; var n := Vector3(cos(a) * sqrt(1 - y * y), y, sin(a) * sqrt(1 - y * y))
		var x := n.cross(Vector3(sin(i * 1.7), 0.3, cos(i * 2.3))).normalized(); var c := Color(SPR[i % 5]); var tr := Transform3D(Basis(x, n, x.cross(n)), n * 1.0); var arr := box.get_mesh_arrays()
		var V: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]; var N: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		for j: int in arr[Mesh.ARRAY_INDEX]: st.set_color(c); st.set_normal(tr.basis * N[j]); st.add_vertex(tr * V[j])
	_spr = st.commit(); var m := StandardMaterial3D.new(); m.vertex_color_use_as_albedo = true; m.vertex_color_is_srgb = true; m.roughness = 0.4; _spr.surface_set_material(0, m); return _spr
