class_name Gang
extends Resource
# Grundhaltungen aus den KayKit-Animationen (CC0, Kay Lousberg), auf unsere Figuren umgerechnet. Erzeugt von tools/bake_gang.gd
const N := 24; const W := 29
@export var clips := {}
class P:
	var b := Basis.IDENTITY; var hb := Basis.IDENTITY; var y := 0.62; var f := [Vector3(0.18, 0.1, -0.03), Vector3(-0.18, 0.1, 0.05)]; var fr := [0.0, 0.0]; var h := [Vector3(0.44, 0.12, -0.05), Vector3(-0.44, 0.12, -0.05)]; var pole := [Vector3(0.7, -0.4, 0.8), Vector3(-0.7, -0.4, 0.8)]
	func mix(o: P, k: float) -> P:
		if k <= 0.001: return self
		b = b.slerp(o.b, k); hb = hb.slerp(o.hb, k); y = lerpf(y, o.y, k)
		for i in 2: f[i] = f[i].lerp(o.f[i], k); fr[i] = lerpf(fr[i], o.fr[i], k); h[i] = h[i].lerp(o.h[i], k); pole[i] = pole[i].lerp(o.pole[i], k)
		return self
static var _g: Gang
static func pose(c: String, q: float) -> P:
	if _g == null: _g = load("res://assets/gang.res")
	var d: PackedFloat32Array = _g.clips[c]; var x := fposmod(q, 1.0) * N; var i := int(x) % N; var k := x - floorf(x); var a := i * W; var e := ((i + 1) % N) * W; var p := P.new()
	p.b = Basis(Quaternion(d[a], d[a + 1], d[a + 2], d[a + 3]).normalized().slerp(Quaternion(d[e], d[e + 1], d[e + 2], d[e + 3]).normalized(), k)); p.hb = Basis(Quaternion(d[a + 4], d[a + 5], d[a + 6], d[a + 7]).normalized().slerp(Quaternion(d[e + 4], d[e + 5], d[e + 6], d[e + 7]).normalized(), k))
	p.y = lerpf(d[a + 8], d[e + 8], k)
	for s in 2:
		p.fr[s] = lerpf(d[a + 9 + s], d[e + 9 + s], k); var o := 11 + s * 3; p.f[s] = Vector3(d[a + o], d[a + o + 1], d[a + o + 2]).lerp(Vector3(d[e + o], d[e + o + 1], d[e + o + 2]), k)
		o += 6; p.h[s] = Vector3(d[a + o], d[a + o + 1], d[a + o + 2]).lerp(Vector3(d[e + o], d[e + o + 1], d[e + o + 2]), k)
		o += 6; p.pole[s] = Vector3(d[a + o], d[a + o + 1], d[a + o + 2]).lerp(Vector3(d[e + o], d[e + o + 1], d[e + o + 2]), k)
	return p
