class_name Kay
extends Node3D
# Liest Haltungen aus den KayKit-Animationen (CC0, Kay Lousberg) und rechnet sie auf die Maße unserer Figuren um
var aps := {}; var bones := {}; var rest := {}; var len := {}
const F := Basis(Vector3.UP, PI)
func _init() -> void:
	visible = false
	for f in ["general", "movement-basic", "movement-advanced", "combat-ranged"]:
		var d := GLTFDocument.new(); var s := GLTFState.new(); d.append_from_file(ProjectSettings.globalize_path("res://tools/stil/kaykit/rig-medium-%s.glb" % f), s); var n: Node = d.generate_scene(s); add_child(n)
		var ap: AnimationPlayer = n.find_children("*", "AnimationPlayer", true, false)[0]; ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		for c in ap.get_animation_list(): aps[c] = [ap, n]; len[c] = ap.get_animation(c).length
func _ready() -> void:
	rest = raw("T-Pose", 0.0)
func raw(c: String, t: float) -> Dictionary:
	var ap: AnimationPlayer = aps[c][0]; var n: Node = aps[c][1]; ap.play(c); ap.seek(t, true); ap.advance(0); var o := {}
	for b in ["hips", "chest", "head", "upperarm_l", "upperarm_r", "lowerarm_l", "lowerarm_r", "wrist_l", "wrist_r", "hand_l", "hand_r", "upperleg_l", "upperleg_r", "foot_l", "foot_r", "toes_l", "toes_r"]:
		var x: Transform3D = n.find_child(b, true, false).global_transform; o[b] = Transform3D(F * x.basis, F * x.origin)
	return o
# q: 0..1 im Clip. Liefert Körper, Füße, Hände, Kopf im Raum der Figur (Blick nach -Z)
func pose(c: String, q: float, loop := true) -> Dictionary:
	var l: float = len[c]; var r := raw(c, (fposmod(q, 1.0) if loop else clampf(q, 0, 0.999)) * l); var p := {}
	var ch: Basis = r.chest.basis.orthonormalized() * (rest.chest.basis as Basis).orthonormalized().inverse(); p.b = ch
	p.y = 0.62 + (r.hips.origin.y - rest.hips.origin.y) * 1.2; p.x = Vector3(r.hips.origin.x, 0, r.hips.origin.z) * 1.0
	p.head = r.head.basis.orthonormalized() * (rest.head.basis as Basis).orthonormalized().inverse(); p.f = []; p.fr = []; p.h = []; p.hr = []; p.pole = []
	for s in ["r", "l"]:
		var sx := 1.0 if s == "r" else -1.0; var fo: Vector3 = r["foot_" + s].origin; p.f.append(Vector3(fo.x + sx * 0.0, 0.1 + (fo.y - rest["foot_" + s].origin.y) * 1.2, fo.z * 1.2))
		var tb: Basis = r["toes_" + s].basis.orthonormalized() * (rest["toes_" + s].basis as Basis).orthonormalized().inverse(); p.fr.append(tb)
		var a: Vector3 = r["upperarm_" + s].origin; var el: Vector3 = r["lowerarm_" + s].origin; var w: Vector3 = r["wrist_" + s].origin
		var ci := ch.inverse(); p.h.append(Vector3(sx * 0.27, 0.55, 0) + ci * (w - a) * 1.2); p.pole.append(ci * (el - (a + w) * 0.5) + Vector3(sx * 0.02, -0.02, 0.02)); p.hr.append(ci * (r["hand_" + s].basis.orthonormalized() * (rest["hand_" + s].basis as Basis).orthonormalized().inverse()) * Basis(Vector3.BACK, 0.0))
	return p
static func mix(a: Dictionary, b: Dictionary, k: float) -> Dictionary:
	if k <= 0.0: return a
	if k >= 1.0: return b
	var p := {"b": (a.b as Basis).orthonormalized().slerp((b.b as Basis).orthonormalized(), k), "y": lerpf(a.y, b.y, k), "x": a.x.lerp(b.x, k), "head": (a.head as Basis).orthonormalized().slerp((b.head as Basis).orthonormalized(), k), "f": [], "fr": [], "h": [], "hr": [], "pole": []}
	for i in 2:
		p.f.append(a.f[i].lerp(b.f[i], k)); p.h.append(a.h[i].lerp(b.h[i], k)); p.pole.append(a.pole[i].lerp(b.pole[i], k))
		p.fr.append((a.fr[i] as Basis).orthonormalized().slerp((b.fr[i] as Basis).orthonormalized(), k)); p.hr.append((a.hr[i] as Basis).orthonormalized().slerp((b.hr[i] as Basis).orthonormalized(), k))
	return p
