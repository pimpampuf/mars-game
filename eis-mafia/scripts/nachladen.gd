class_name Nachladen
# Nachladen als Ablauf statt als Wackeln: Waffe kippen, Altes raus, Hand holt Neues, hineinschieben, zuklappen, wieder anlegen.
# Ich-Sicht (Ego) und Figur (Puppet) benutzen dieselbe Vorlage. k läuft von 0 bis 1, alle Stellen gelten an der Waffe (vorn ist -Z).
# tilt/off: Haltung der Waffe, prop: was die linke Hand holt, from -> at: Weg hinein, bolt: letzter Handgriff, snd: Ton beim Einrasten
const W := {
	"pistol": {"tilt": Vector3(0.12, 0.5, 0.28), "off": Vector3(-0.12, 0.0, 0.0), "prop": ["i_sprinkles"], "size": 0.85, "rot": Vector3(0.35, 0, 2.7), "from": Vector3(-0.3, 0.52, -0.06), "at": Vector3(-0.05, 0.5, -0.08), "bolt": Vector3(-0.02, 0.36, -0.07), "pull": Vector3(0, -0.07, 0), "snd": "streusel", "end": "clank", "pour": true},
	"shotgun": {"tilt": Vector3(0.95, 0.35, 0.1), "off": Vector3(-0.16, -0.16, 0.02), "prop": ["i_cone", "i_cone"], "size": 1.35, "hand": Vector3(-0.07, -0.13, 0.03), "rot": Vector3(-1.57, 0, 0), "from": Vector3(-0.3, 0.16, -1.2), "at": Vector3(-0.06, 0.1, -0.88), "bolt": Vector3(-0.04, 0.0, -0.36), "pull": Vector3(0, 0, 0.16), "snd": "plopp", "end": "clank"},
	"smg": {"tilt": Vector3(0.18, -0.55, -0.45), "off": Vector3(-0.1, 0.06, 0.0), "prop": ["i_cup"], "ball": true, "size": 1.0, "rot": Vector3(0, 0, -0.9), "from": Vector3(-0.42, -0.18, -0.26), "at": Vector3(-0.12, -0.2, -0.24), "bolt": Vector3(-0.03, 0.22, 0.02), "pull": Vector3(0, 0, 0.13), "snd": "plopp", "end": "clank"},
	"rifle": {"tilt": Vector3(0.2, 0.45, 0.5), "off": Vector3(-0.12, 0.02, 0.0), "prop": ["zapfen"], "size": 1.0, "rot": Vector3(0, 0.0, 0), "from": Vector3(-0.32, 0.2, -0.12), "at": Vector3(-0.03, 0.08, -0.2), "bolt": Vector3(0.1, 0.05, 0.02), "pull": Vector3(0, 0, 0.16), "snd": "pick", "end": "clank"},
	"launcher": {"tilt": Vector3(0.1, 0.4, 0.55), "off": Vector3(-0.1, -0.04, 0.0), "prop": ["x_ball", "x_ball", "x_ball"], "size": 0.1, "rot": Vector3.ZERO, "from": Vector3(-0.3, 0.5, -0.16), "at": Vector3(-0.05, 0.2, -0.16), "bolt": Vector3(-0.14, 0.22, -0.12), "pull": Vector3(0.05, -0.06, 0), "snd": "plopp", "end": "clank"},
}
const A := 0.13; const B := 0.68; const C := 0.88      # bis A kippen, bis B laden, bis C schließen
const BALLS := [Color("ff6a9a"), Color("7fe0b0"), Color("fff0c0")]
static func e(a: float, b: float, x: float) -> float: x = clampf((x - a) / (b - a), 0, 1); return x * x * (3 - 2 * x)
static func snaps(w: String) -> Array:
	var n: int = W[w].prop.size(); var o := [0.07]
	for i in n: o.append(A + (B - A) * (i + 0.72) / n)
	return o + [B + (C - B) * 0.62]
# Töne und Effekte zwischen zwei Bildern: "raus", "rein" oder "zu"
static func events(w: String, a: float, b: float) -> Array:
	var o := []; var s := snaps(w)
	for i in s.size(): if a < s[i] and b >= s[i]: o.append("raus" if i == 0 else "zu" if i == s.size() - 1 else "rein")
	return o
# [Versatz der Waffe, Drehung, Stelle der Sache, Weg 0 Tasche bis 1 Waffe, Griff 0..1, Nummer der Sache oder -1]
static func pose(w: String, k: float) -> Array:
	var q: Dictionary = W[w]; var n: int = q.prop.size(); var t := e(0, A, k) - e(C, 1.0, k); var kick := 0.0
	for s in snaps(w): if k > s: var x: float = (k - s) * 34.0; kick += exp(-x * 0.7) * sin(x * 1.4)
	var rot: Vector3 = q.tilt * t + Vector3(-0.1 * kick, 0, 0.05 * kick); var off: Vector3 = q.off * t + Vector3(0, -0.035 * kick, 0.0); var p: Vector3 = q.from; var reach := 0.0; var grip := 1.0 - e(0.03, 0.1, k) + e(C, 0.97, k); var i := -1
	if k > A - 0.02 and k < B:
		var u := clampf((k - A) / (B - A), 0, 0.999) * n; i = int(u); u -= i
		reach = e(0.0 if i == 0 else 0.1, 0.34, u) - (e(0.76, 0.98, u) if i < n - 1 else 0.0); p = (q.from as Vector3).lerp(q.at, e(0.42, 0.72, u))
		if q.has("pour") and u > 0.42 and u < 0.95: p += Vector3(0, absf(sin(u * 40)) * 0.04, 0)
		if u > (0.95 if q.has("pour") else 0.72): i = -1
	elif k >= B:
		var u := (k - B) / (C - B); reach = 1.0; p = (q.at as Vector3).lerp(q.bolt, e(0.0, 0.25, u)) + q.pull * (e(0.3, 0.55, u) - e(0.58, 0.68, u))
	return [off, rot, p, reach, clampf(grip, 0, 1), i]
# Baut die Sache, die die Hand holt
static func build(w: String, i: int, to: Node3D) -> void:
	var q: Dictionary = W[w]; var n: String = q.prop[i]
	if n == "zapfen":
		var m := MeshInstance3D.new(); var c := CylinderMesh.new(); c.top_radius = 0.0; c.bottom_radius = 0.035; c.height = 0.34; c.radial_segments = 7; c.rings = 1; m.mesh = c; var mt := StandardMaterial3D.new(); mt.albedo_color = Color("a8ecff"); mt.roughness = 0.1; mt.emission_enabled = true; mt.emission = Color("4aa8c8"); mt.emission_energy_multiplier = 0.35; m.material_override = mt; m.rotation.x = -PI / 2; to.add_child(m); return
	var m := D.mi(n, to); m.scale = Vector3.ONE * q.size
	if n == "x_ball": D.tint(m, [BALLS[i % 3]])
	if q.has("ball") or n == "i_cone": var b := D.mi("x_ball", to); b.scale = Vector3.ONE * 0.075; b.position = Vector3(0, 0.12, 0); D.tint(b, [BALLS[i % 3]])
