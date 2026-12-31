class_name Theke
extends RefCounted
# Eis machen am Verkaufsfenster: anschauen und Maustaste (oder E). Waffel oder Becher nehmen, am Kübel gedrückt halten,
# Streusel drüber, Kunden anklicken. Läuft nur beim Spieler selbst, erst das fertige Eis geht als Befehl an den Gastgeber.
const SCOOP := 0.85          # Sekunden für eine Kugel
const SHAKE := 0.4           # Sekunden für Streusel
const CONES := Vector3(1.2, 1.36, 0.02); const CUPS := Vector3(1.2, 1.36, 0.22); const SHAKER := Vector3(1.2, 1.36, 1.24)
static func tub_at(i: int) -> Vector3: return Vector3(0.94, 1.60, -0.30 + i * 0.30)
var base := -1; var f := ""; var k := 0.0; var spr := false; var sk := 0.0
var tgt := {}                # was man gerade anschaut: {k, a, p, name}
var kf := ""; var doing := ""; var armed := true; var wait := 0.0; var tubp := Vector3.ZERO; var made := 0; var tick := 0.0
func reset() -> void: base = -1; f = ""; k = 0.0; kf = ""; spr = false; sk = 0.0; doing = ""; wait = 0.0
func ready() -> bool: return base >= 0 and f != ""
func update(dt: float, m, v: Veh, frame: Transform3D, press: bool) -> void:
	wait = maxf(0, wait - dt); tgt = {}; doing = ""
	if not press: armed = true
	_look(m, v, frame)
	var go := press and not tgt.is_empty() and wait <= 0; var click := go and armed
	if not (go and tgt.k == "tub" and base >= 0 and f == ""): k = maxf(0, k - dt * 1.5)
	if not (go and tgt.k == "spr"): sk = 0.0
	if not go: return
	match tgt.k:
		"base": if click and f == "" and base != tgt.a: base = tgt.a; k = 0.0; armed = false; m.snd.ui("pick", -4, 1.3 if tgt.a else 1.1)
		"tub":
			if base < 0 or f != "":
				if click: armed = false; m.hud.leise("Nimm erst eine Waffel oder einen Becher." if base < 0 else "Gib das Eis erst raus, oder wirf es weg (%s)." % Tasten.title("drop"), Color("ffd23c"))
			elif armed or doing == "scoop" or k > 0:
				if kf != tgt.a: kf = tgt.a; k = 0.0
				if k == 0.0: m.snd.ui("kugel", -3, randf_range(0.95, 1.08))
				doing = "scoop"; tubp = tgt.p; k += dt / SCOOP; armed = false
				if k >= 1.0: k = 0.0; f = kf; m.snd.ui("plopp", -2); m.punch(0.8); made += 1
		"spr":
			if not ready():
				if click: armed = false; m.hud.leise("Streusel kommen auf das fertige Eis.", Color("ffd23c"))
			elif not spr and (armed or sk > 0):
				if sk == 0.0: m.snd.ui("streusel", -3)
				doing = "shake"; sk += dt / SHAKE; armed = false
				if sk >= 1.0: spr = true; sk = 0.0
		"cust":
			if not click: return
			armed = false
			if m.s.cust.any(func(q): return q.id == tgt.a and q.odd == "suff2"): m.cmd(["wake", tgt.a]); wait = 0.3
			elif ready(): m.cmd(["serve", f, base, spr, tgt.a]); wait = 1.0
			else: m.hud.leise("Erst das Eis machen: Waffel oder Becher, dann am Kübel gedrückt halten.", Color("ffd23c"))
func served() -> void: reset(); wait = 0.25
# Das Nächste an der Bildmitte, für jedes Ding etwas anders großzügig
func _look(m, v: Veh, fr: Transform3D) -> void:
	var o: Vector3 = m.cam.global_position; var d: Vector3 = -m.cam.global_basis.z; var best := 1.0; var l: Array = []
	if v.waffles > 0: l.append(["base", 0, fr * (CONES + Vector3(0, 0.22, 0)), 0.15, "Waffel"])
	if v.cups > 0: l.append(["base", 1, fr * (CUPS + Vector3(0, 0.2, 0)), 0.15, "Becher"])
	if v.spr > 0: l.append(["spr", 0, fr * (SHAKER + Vector3(0, 0.2, 0)), 0.17, "Streusel"])
	var fl: Array = m.flavs(); for i in fl.size(): l.append(["tub", fl[i][0], fr * tub_at(i), 0.2, D.FLAV[fl[i][0]]])
	for q in m.s.at_front(v): l.append(["cust", q.id, q.p + Vector3(0, 1.35, 0), 0.34, "Kunde"])
	for q in l:
		var a: float = d.angle_to(q[2] - o) / q[3]
		if a < best: best = a; tgt = {"k": q[0], "a": q[1], "p": q[2], "name": q[4]}
