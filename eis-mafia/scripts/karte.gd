class_name Karte
extends Control
# Minimap (rund, dreht sich mit, zeigt nur Straßen, Farben der Viertel, den eigenen Wagen und Mitspieler) und große Karte (M) mit allem. Das Grundbild aus Insel, Vierteln, Straßen und Häusern wird einmal
# in ein eigenes Bild gezeichnet und nur neu gemacht, wenn ein Viertel den Besitzer wechselt oder blinkt.
const SPAN := 440.0          # so viele Meter zeigt das Grundbild
const PX := 2048
const RAD := 88.0            # Radius der Minimap in Bildpunkten (bei 1600 x 900)
const MID := Vector2(110, 110)
const SEA := Color("4fb4d6"); const SAND := Color("f6dfa6"); const FREE := Color("dccdb4"); const STREET := Color("fff8e8")
const KIND := {"markt": ["Supermarkt", Color("2f9be0")], "dealer": ["Schwarzmarkt", Color("d040b0")], "werkstatt": ["Werkstatt", Color("f08a1c")]}
var hud = null; var s: Sim; var city = null; var ersatz = null; var vp: SubViewport; var root: Node2D; var vp2: SubViewport; var root2: Node2D; var land2: Array = []; var land: Array = []; var disc: ColorRect; var sheet: ColorRect; var over: Control
var cols: Array = []; var c0 := Vector3.ZERO; var yaw := 0.0; var span := 75.0; var t := 0.0; var bigk := 0.0; var popv := {}; var taken: Array = []; var lab := {}
func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT); mouse_filter = MOUSE_FILTER_IGNORE
	vp = SubViewport.new(); vp.size = Vector2i(PX, PX); vp.disable_3d = true; vp.msaa_2d = Viewport.MSAA_4X; vp.render_target_update_mode = SubViewport.UPDATE_DISABLED; add_child(vp)
	vp2 = SubViewport.new(); vp2.size = Vector2i(PX / 2, PX / 2); vp2.size_2d_override = Vector2i(PX, PX); vp2.size_2d_override_stretch = true; vp2.disable_3d = true; vp2.msaa_2d = Viewport.MSAA_4X; vp2.render_target_update_mode = SubViewport.UPDATE_DISABLED; add_child(vp2)
	disc = _view("disc"); sheet = _view("sheet"); over = Control.new(); over.set_anchors_and_offsets_preset(PRESET_FULL_RECT); over.mouse_filter = MOUSE_FILTER_IGNORE; add_child(over); over.draw.connect(_icons)
func _view(_n: String) -> ColorRect:
	var r := ColorRect.new(); r.mouse_filter = MOUSE_FILTER_IGNORE; var m := ShaderMaterial.new(); m.shader = load("res://shaders/karte.gdshader"); m.set_shader_parameter("map", (vp2 if _n == "disc" else vp).get_texture()); r.material = m; r.visible = false; add_child(r); return r
# ---- Grundbild
static func uv(p: Vector3) -> Vector2: return Vector2(p.x, p.z) / SPAN + Vector2(0.5, 0.5)
static func q2(x: float, z: float) -> Vector2: return (Vector2(x, z) / SPAN + Vector2(0.5, 0.5)) * PX
func _build() -> void:
	if root: root.queue_free(); root2.queue_free()
	cols = []; lab = {}; for d in 9: cols.append(Color(0, 0, 0, 0))
	land = []; root = _ground(land, true); vp.add_child(root); land2 = []; root2 = _ground(land2, false); vp2.add_child(root2)
func _ground(to: Array, houses: bool) -> Node2D:
	var r := Node2D.new(); var bg := ColorRect.new(); bg.color = SEA; bg.size = Vector2(PX, PX); r.add_child(bg)
	for i in 3: r.add_child(_poly(_coast([26.0, 15.0, 6.0][i]), SEA.lightened(0.14 + 0.14 * i)))
	r.add_child(_poly(_coast(0.0), SAND))
	for d in 9:
		var p := PackedVector2Array()
		if city.has_method("poly"): for q in city.poly(d): p.append(q2(q.x, q.y))
		else: var c: Vector3 = City.center(d); for q in [[-1, -1], [1, -1], [1, 1], [-1, 1]]: p.append(q2(c.x + q[0] * 60, c.z + q[1] * 60))
		var g := _poly(p, FREE); r.add_child(g); to.append(g)
	var n := Node2D.new(); n.draw.connect(_streets.bind(n, houses)); r.add_child(n); return r
func _coast(out_: float) -> PackedVector2Array:
	var o := PackedVector2Array()
	for i in 180: var a := i * TAU / 180.0; var r: float = (city.shore(a) if city.has_method("shore") else 196.0) + out_; o.append(q2(sin(a) * r, -cos(a) * r))
	return o
func _poly(p: PackedVector2Array, c: Color) -> Polygon2D: var g := Polygon2D.new(); g.polygon = p; g.color = c; return g
func _streets(n: Node2D, houses := true) -> void:
	var k := PX / SPAN; var roads: Array = city.get("roads") if city.get("roads") != null else []; var ls: Array = []
	for r in roads:
		var l := PackedVector2Array(); for p in r.pts: l.append(q2(p.x, p.z))
		if l.size() > 1: ls.append(l)
	for w in [[8.3, Color(0.17, 0.08, 0.13, 0.38)], [6.6, STREET]]:
		for l in ls: n.draw_polyline(l, w[1], w[0] * 2 * k); for e in [l[0], l[-1]]: n.draw_circle(e, w[0] * k, w[1]) if w[1].a == 1.0 else null
	var hs = city.get("houses")
	if hs == null or not houses: return
	for h in hs:
		var c: Vector3 = h[0]; var a := PackedVector2Array(); var b := PackedVector2Array()
		for q in [[-1, -1], [1, -1], [1, 1], [-1, 1]]: var x: Vector3 = c + Vector3(q[0] * h[2].x, 0, q[1] * h[2].y).rotated(Vector3.UP, h[1]); a.append(q2(x.x, x.z)); b.append(q2(x.x, x.z) + Vector2(1.5, 5))
		n.draw_colored_polygon(b, Color(0.17, 0.08, 0.13, 0.45)); n.draw_colored_polygon(a, Color(1, 0.97, 0.9, 0.82))
func own(d: int) -> Color: var o: int = s.owner[d]; return D.COL[o].lerp(Color("fff0d8"), 0.22) if o >= 0 else FREE
func attacked(d: int) -> bool: var T: int = hud.me.team; return s.owner[d] == T and s.attack[d][1] >= 0 and s.attack[d][1] != T and s.time - s.attack[d][0] < 12
# ---- je Bild
func update(dt: float, big: bool, on: bool) -> void:
	t += dt; s = hud.s
	if s == null or hud.me == null: visible = false; return
	var cc = ersatz if ersatz else s.city
	if city != cc: city = cc; _build()
	visible = on; bigk = minf(1.0, bigk + dt * 7) if big else 0.0
	if not on: return
	var ch := false
	for d in 9:
		var c := own(d); if attacked(d) and fmod(t, 0.7) < 0.35: c = Color("ff4fa8")
		if c != cols[d]: cols[d] = c; land[d].color = c; land2[d].color = c; ch = true
	if ch: vp.render_target_update_mode = SubViewport.UPDATE_ONCE; vp2.render_target_update_mode = SubViewport.UPDATE_ONCE
	var me: Chr = hud.me; var w: Chr = me if me.alive or hud.watching == null else hud.watching; var v: Veh = s.vehs[w.veh] if w.veh >= 0 else null; yaw = hud.main.yaw
	var pl: Vector3 = hud.main.view.cpos(w, Engine.get_physics_interpolation_fraction()); span = lerpf(span, 72.0 + (clampf(v.speed() * 2.2, 0, 44) + 12 if v else 0.0), 1 - exp(-2.2 * dt)); c0 = pl + D.fwd(yaw) * span * 0.22
	disc.visible = not big and s.news != "strom"; sheet.visible = big
	if not big:
		var z := RAD + 2; disc.position = MID - Vector2(z, z); disc.size = Vector2(z, z) * 2; var m: ShaderMaterial = disc.material; m.set_shader_parameter("mid", uv(c0)); m.set_shader_parameter("half_", span / SPAN * z / RAD); m.set_shader_parameter("rot", yaw); m.set_shader_parameter("round_", 1.0)
	else:
		var r := _big(); sheet.position = r.position; sheet.size = r.size; var m: ShaderMaterial = sheet.material; m.set_shader_parameter("mid", Vector2(0.5, 0.5)); m.set_shader_parameter("half_", 0.5); m.set_shader_parameter("rot", 0.0); m.set_shader_parameter("round_", 1.0)
	over.queue_redraw()
func _big() -> Rect2: var q := minf(size.y - 40, 860.0); return Rect2(size.x / 2 - q / 2 - 150, size.y / 2 - q / 2, q, q)
func mm(p: Vector3) -> Vector2: return MID + Vector2(p.x - c0.x, p.z - c0.z).rotated(yaw) / span * RAD
# ---- Symbole
func _icons() -> void:
	if s == null or hud.me == null: return
	if sheet.visible: _bigicons()
	else: _miniicons()
func _miniicons() -> void:
	var o := over; var T: int = hud.me.team; var me: Chr = hud.me; var lim := RAD - 12; o.draw_arc(MID, RAD + 2, 0, TAU, 96, Color(Ui.INK, 0.85), 6, true)
	if s.news == "strom": _aus(o); return
	taken.clear(); _gold(mm, 1.0, lim, yaw); var tr := s.truck_of(T); if tr and me.veh != tr.id and s.box_of(me) != tr.id: _pin(mm(tr.pos), lim, func(p): _truck(p, tr.yaw - yaw, 11, D.COL[T], true), D.COL[T], tr.pos)
	for c in s.chrs:
		if c.team != T or c == me or (tr and c.alive and (c.veh == tr.id or s.box_of(c) == tr.id)): continue
		_pin(mm(c.pos), lim, (func(p): _me(p, c.yaw - yaw, 8, Ui.MINT)) if c.alive else (func(p): _cross(p, 9)), Ui.MINT if c.alive else Color("ff4a3a"), c.pos)
	var w: Chr = me if me.alive or hud.watching == null else hud.watching; _me(mm(c0 - D.fwd(yaw) * span * 0.22), 0.0 if w == me and me.alive else w.yaw - yaw, 11, Color.WHITE)
	_name(o, w, T)
func _name(o: Control, w: Chr, T: int) -> void:
	# Name des Viertels in der Farbe des Besitzers, dazu die eigene Beliebtheit als dünner Strich
	var d := City.dist_at(w.pos); var ow: int = s.owner[d]; var col: Color = D.COL[ow].lerp(Color.WHITE, 0.25) if ow >= 0 else Ui.CREAM; var hot := attacked(d) and fmod(t, 0.7) < 0.35
	hud.txt_on(o, Vector2(MID.x, MID.y + RAD + 27), D.DIST[d], 18, Color.WHITE if hot else col, 1, true, 7)
	var v: float = lerpf(popv.get(d, s.pop[d][T]), s.pop[d][T], 0.08); popv = {d: v}; if v > 0.5 and v < 99.5: hud.bar_on(o, Rect2(MID.x - 50, MID.y + RAD + 35, 100, 9), v / 100, D.COL[T])
	if s.news != "": var nz := _newszeile(); hud.txt_on(o, Vector2(MID.x, MID.y + RAD + 64), nz[0], 15, nz[1], 1, false, 6)
func _newszeile() -> Array:
	var q: Dictionary = News.LIST[s.news]; var T: int = hud.me.team
	if s.news == "kopf" and s.jagdteam >= 0: return ["Kopfgeld auf euch!", Color("ff7a6a")] if s.jagdteam == T else ["Kopfgeld: " + D.TEAM[s.jagdteam], D.COL[s.jagdteam].lerp(Color.WHITE, 0.35)]
	if s.news == "gold" and News.gold_team(s) >= 0: var g := News.gold_team(s); return ["Ihr habt den goldenen Wagen" if g == T else "Gold: " + D.TEAM[g], q.col]
	return [q.name, q.col.lerp(Color.WHITE, 0.25)]
# Stromausfall: Die Minimap ist schwarz, nur der Name des Viertels bleibt
func _aus(o: Control) -> void:
	o.draw_circle(MID, RAD, Color(0.05, 0.05, 0.09, 0.82), true, -1, true); var b := Color(Ui.GOLD, 0.35 if fmod(t, 3.1) < 2.9 else 0.9)
	o.draw_colored_polygon(PackedVector2Array([MID + Vector2(8, -34), MID + Vector2(-18, 6), MID + Vector2(-2, 6)]), b); o.draw_colored_polygon(PackedVector2Array([MID + Vector2(-8, 34), MID + Vector2(18, -6), MID + Vector2(2, -6)]), b)
	_name(o, hud.me if hud.me.alive or hud.watching == null else hud.watching, hud.me.team)
# Goldener Wagen: Sobald er einem Team gehört, sehen ihn alle
func _gold(at: Callable, k: float, lim: float, up: float) -> void:
	if News.gold_team(s) < 0 or s.winner >= 0: return
	var v: Veh = s.vehs[s.gold]; var w := fmod(t * 0.7, 1.0)
	_pin(at.call(v.pos), lim, func(p): over.draw_arc(p, (12 + 13 * w) * k, 0, TAU, 32, Color("ffd23c", 1 - w), 4 * k, true); _truck(p, v.yaw - up, 12 * k, Color("ffc21a"), true), Color("ffc21a"), v.pos)
func _things(at: Callable, k: float, lim: float, up: float) -> void:
	taken.clear()
	var T: int = hud.me.team; var o := over; var big := lim <= 0
	var inside := func(p: Vector2, m := 0.0) -> bool: return big or p.distance_to(MID) < lim - m
	for q in s.city.shops: var p: Vector2 = at.call(q.pos); if inside.call(p): _badge(p, 10.5 * k, KIND[q.kind][1]); _glyph(p, q.kind, 10.5 * k)
	for i in D.N:
		if i == T or s.out[i]: continue
		var p: Vector2 = at.call(s.city.lager[i].pos); if inside.call(p): _house(p, 11 * k, D.COL[i])
	for v in s.vehs:
		if v.dead: continue
		var p: Vector2 = at.call(v.pos); var a: float = v.yaw - up - (yaw if not big else 0.0)
		if v.kind == "truck" and v.team < 0:
			if inside.call(p): _truck(p, a, 8 * k, Color("cfc4b8"))
		elif v.kind == "cool":
			if inside.call(p): _truck(p, a, 9 * k, Color("bff2ff"))
		elif v.team != T and (not v.sell.is_empty() or (v.seats[0] >= 0 and s.spotted.has(v.seats[0]))):
			var c: Color = D.COL[clampi(v.team, 0, D.POL)]
			if inside.call(p):
				if not v.sell.is_empty(): var w := fmod(t * 0.8, 1.0); o.draw_arc(p, (10 + 16 * w) * k, 0, TAU, 32, Color(c, 1 - w), 3 * k, true)
				_truck(p, a, 11 * k, c)
	for c in s.chrs:
		if c.team != T and c.alive and c.team <= D.POL and s.spotted.has(c.id) and c.veh < 0: var p: Vector2 = at.call(c.pos); if inside.call(p): o.draw_circle(p, 7 * k, Ui.INK, true, -1, true); o.draw_circle(p, 5 * k, D.COL[c.team].lightened(0.1), true, -1, true); o.draw_circle(p, 2 * k, Ui.CREAM, true, -1, true)
	# eigene Ziele bleiben am Rand stehen
	var L: Vector2 = at.call(s.city.lager[T].pos); var alarm: bool = s.lager[T].by >= 0 or s.lager[T].alarm > s.time; var col: Color = D.COL[T] if not (alarm and fmod(t, 0.5) < 0.25) else Color.WHITE
	_pin(L, lim, func(p): _house(p, 13 * k, col), col, s.city.lager[T].pos)
	if not big: for d in 9: if attacked(d): var p: Vector2 = at.call(City.center(d)); if not inside.call(p): _pin(p, lim, func(q): _badge(q, 12, Color("ff4a3a")); hud.txt_on(over, q + Vector2(0, 8), "!", 22, Ui.CREAM, 1, true, 0), Color("ff4a3a"), City.center(d))
	var tr := s.truck_of(T); var me: Chr = hud.me
	if tr: var a: float = tr.yaw - (yaw if not big else 0.0); _pin(at.call(tr.pos), lim, func(p): _truck(p, a, 13 * k, D.COL[T], true), D.COL[T], tr.pos)
	# vom Spion verraten
	if s.tips.has(T): var e: Veh = s.vehs[s.tips[T].v]; if e.team >= 0 and e.team < D.N: var a: float = e.yaw - (yaw if not big else 0.0); _pin(at.call(e.pos), lim, func(p): over.draw_arc(p, (14 + 10 * fmod(t, 1.0)) * k, 0, TAU, 32, Color(Ui.GOLD, 1 - fmod(t, 1.0)), 4 * k, true); _truck(p, a, 13 * k, D.COL[e.team], true), Ui.GOLD, e.pos)
	for c in s.chrs:
		if c.team != T or c == me: continue
		var p: Vector2 = at.call(c.pos)
		if not c.alive: _pin(p, lim, func(q): _cross(q, 12 * k), Color("ff4a3a"), c.pos)
		elif inside.call(p) and (tr == null or c.veh != tr.id): _me(p, c.yaw - (yaw if not big else 0.0), 9 * k, Ui.MINT)
	var w: Chr = me if me.alive or hud.watching == null else hud.watching; var mp: Vector2 = at.call(hud.main.view.cpos(w, 1.0) if big else c0 - D.fwd(yaw) * span * 0.22)
	if me.alive or big or true: _me(mp, (yaw if w == me and me.alive else w.yaw) - (yaw if not big else 0.0), 13 * k, Color.WHITE)
func _pin(p: Vector2, lim: float, f: Callable, c: Color, w: Vector3) -> void:
	if lim > 0 and p.distance_to(MID) > lim:
		var d := (p - MID).normalized(); var a0 := d.angle(); var an := a0; var k := 0
		while k < 9 and taken.any(func(x): return absf(angle_difference(x, an)) < 0.27): k += 1; an = a0 + 0.14 * ((k + 1) / 2) * (1 if k % 2 else -1)
		taken.append(an); d = Vector2.from_angle(an); var e := MID + d * (RAD + 4); var r := d.orthogonal(); over.draw_colored_polygon(PackedVector2Array([e + d * 13, e + r * 10 - d * 3, e - r * 10 - d * 3]), Ui.INK); over.draw_colored_polygon(PackedVector2Array([e + d * 8, e + r * 6 - d, e - r * 6 - d]), c); f.call(MID + d * (lim - 2))
		pass
	else: f.call(p)
func _tri(p: Vector2, a: float, pts: Array, k: float, c: Color) -> void:
	var o := PackedVector2Array(); for q in pts: o.append(p + (q as Vector2).rotated(-a) * k)
	over.draw_colored_polygon(o, c)
func _me(p: Vector2, a: float, k: float, c: Color) -> void: _tri(p, a, [Vector2(0, -1.45), Vector2(1.18, 1.18), Vector2(0, 0.62), Vector2(-1.18, 1.18)], k, Ui.INK); _tri(p, a, [Vector2(0, -0.92), Vector2(0.72, 0.72), Vector2(0, 0.34), Vector2(-0.72, 0.72)], k, c)
func _badge(p: Vector2, r: float, c: Color) -> void: over.draw_circle(p, r + 2.5, Ui.INK, true, -1, true); over.draw_circle(p, r, c, true, -1, true)
func _house(p: Vector2, k: float, c: Color) -> void:
	_tri(p, 0, [Vector2(0, -1.45), Vector2(1.45, -0.2), Vector2(1.12, -0.2), Vector2(1.12, 1.15), Vector2(-1.12, 1.15), Vector2(-1.12, -0.2), Vector2(-1.45, -0.2)], k, Ui.INK); _tri(p, 0, [Vector2(0, -1.12), Vector2(0.95, -0.28), Vector2(0.85, 0.9), Vector2(-0.85, 0.9), Vector2(-0.95, -0.28)], k, c.lightened(0.12)); _tri(p, 0, [Vector2(-0.42, 0.0), Vector2(0.42, 0.0), Vector2(0.42, 0.9), Vector2(-0.42, 0.9)], k, Ui.CREAM)
func _truck(p: Vector2, a: float, k: float, c: Color, cone := false) -> void:
	_tri(p, a, [Vector2(-0.78, -1.05), Vector2(-0.45, -1.45), Vector2(0.45, -1.45), Vector2(0.78, -1.05), Vector2(0.78, 1.4), Vector2(-0.78, 1.4)], k, Ui.INK); _tri(p, a, [Vector2(-0.5, -0.95), Vector2(-0.3, -1.2), Vector2(0.3, -1.2), Vector2(0.5, -0.95), Vector2(0.5, 1.13), Vector2(-0.5, 1.13)], k, c); _tri(p, a, [Vector2(-0.38, -0.72), Vector2(0.38, -0.72), Vector2(0.38, -0.36), Vector2(-0.38, -0.36)], k, Color("2b4a5e"))
	if cone: over.draw_circle(p + Vector2(0, 0.42).rotated(-a) * k, 0.36 * k, Ui.CREAM, true, -1, true)
func _cross(p: Vector2, k: float) -> void: _badge(p, k * (1.0 + 0.1 * sin(t * 7)), Color("ff4a3a")); over.draw_rect(Rect2(p - Vector2(0.2, 0.65) * k, Vector2(0.4, 1.3) * k), Ui.CREAM); over.draw_rect(Rect2(p - Vector2(0.65, 0.2) * k, Vector2(1.3, 0.4) * k), Ui.CREAM)
func _glyph(p: Vector2, kind: String, r: float) -> void:
	var c := Ui.CREAM; var o := over; var k := r / 10.0
	match kind:
		"markt":   # Einkaufswagen
			o.draw_polyline(PackedVector2Array([p + Vector2(-7, -5) * k, p + Vector2(-4.5, -5) * k, p + Vector2(-2.5, 2) * k, p + Vector2(5, 2) * k]), c, 1.8 * k, true); o.draw_colored_polygon(PackedVector2Array([p + Vector2(-4, -4) * k, p + Vector2(6.5, -4) * k, p + Vector2(5, 0.8) * k, p + Vector2(-2.6, 0.8) * k]), c); for x in [-1.5, 4.0]: o.draw_circle(p + Vector2(x, 5) * k, 1.6 * k, c, true, -1, true)
		"dealer":  # Bombe
			o.draw_circle(p + Vector2(-0.8, 1.6) * k, 5 * k, c, true, -1, true); o.draw_line(p + Vector2(2.4, -2) * k, p + Vector2(5, -5) * k, c, 2 * k, true); o.draw_circle(p + Vector2(5.6, -5.6) * k, 1.8 * k, Ui.GOLD, true, -1, true)
		"werkstatt": o.draw_line(p + Vector2(-5, 5) * k, p + Vector2(2, -2) * k, c, 3.2 * k, true); o.draw_arc(p + Vector2(3.4, -3.4) * k, 3.3 * k, -PI / 4 + 0.75, TAU - PI / 4 - 0.75, 16, c, 2.4 * k, true)
# Die beliebtesten Familien im Viertel
func _top(d: int, n: int) -> Array: var l := range(D.N); l.sort_custom(func(a, b): return s.pop[d][a] > s.pop[d][b]); return l.slice(0, n)
# ---- große Karte
# Schiebt den Namen eines Viertels dorthin, wo er keine festen Symbole verdeckt
func _free(d: int, at: Callable, c: Vector2) -> Vector2:
	var key := [d, int(sheet.size.x)]
	if lab.has(key): return lab[key]
	var pts: Array = []; for q in s.city.shops: pts.append(at.call(q.pos))
	for i in D.N: pts.append(at.call(s.city.lager[i].pos))
	var near: Array = []; for e in range(d): if lab.has([e, key[1]]): near.append(at.call(City.center(e)) + lab[[e, key[1]]])
	var best := Vector2(0, -8); var bs := INF
	for ix in range(-6, 7): for iy in range(-8, 9):
		var off := Vector2(ix * 8, iy * 8 - 8); var sc := off.length() * 0.012; var m: Vector2 = c + off + Vector2(4, 4)
		for p in pts: sc += maxf(0, 1 - maxf(absf(p.x - m.x) / 82.0, absf(p.y - m.y) / 38.0)) * 6
		for p in near: sc += 5.0 if absf(p.x - c.x - off.x) < 135 and absf(p.y - c.y - off.y) < 58 else 0.0
		if sc < bs: bs = sc; best = off
	lab[key] = best; return best
func _bigicons() -> void:
	var o := over; var r := _big(); var T: int = hud.me.team; var mid := r.get_center(); var R := r.size.x / 2; o.draw_arc(mid, R - 1, 0, TAU, 160, Ui.INK, 16, true); o.draw_arc(mid, R - 2, 0, TAU, 160, D.COL[T], 6, true)
	var at := func(p: Vector3) -> Vector2: return r.position + uv(p) * r.size
	_things(at, 1.0, 0.0, 0.0); _gold(at, 1.1, 0.0, 0.0)
	for d in 9:
		var c: Vector2 = at.call(City.center(d)); var ow: int = s.owner[d]; var n := 0; for q in D.N: n += int(s.pop[d][q] > 0.5)
		c += _free(d, at, c); hud.txt_on(o, c, D.DIST[d], 23, Ui.CREAM, 1, true, 9); var y := c.y + 7
		for q in _top(d, 3): if s.pop[d][q] > 0.5: hud.bar_on(o, Rect2(c.x - 48, y, 96, 13), s.pop[d][q] / 100, D.COL[q].lightened(0.12), Color(0.17, 0.08, 0.13, 0.9)); y += 15
		var f: String = D.DLIKE[d]; o.draw_circle(Vector2(c.x + hud.F.get_string_size(D.DIST[d], HORIZONTAL_ALIGNMENT_LEFT, -1, 23).x / 2 + 15, c.y - 8), 8.5, Ui.INK, true, -1, true); o.draw_circle(Vector2(c.x + hud.F.get_string_size(D.DIST[d], HORIZONTAL_ALIGNMENT_LEFT, -1, 23).x / 2 + 15, c.y - 8), 6, D.FCOL[f], true, -1, true)
		if attacked(d): hud.txt_on(o, Vector2(c.x, y + 13), "wird angegriffen!", 16, Color("ffe0d0"), 1, false, 7)
	hud.txt_on(o, Vector2(r.position.x + 6, r.position.y + 30), "%d:%02d" % [int(s.time) / 60, int(s.time) % 60], 26, Ui.CREAM, 0, true, 9)
	if s.time < D.SAFE: hud.txt_on(o, Vector2(r.position.x + 6, r.position.y + 54), "Startviertel geschützt: %d s" % int(D.SAFE - s.time), 16, Ui.MINT)
	elif s.time > D.POLICE_VOTE and not s.police: hud.txt_on(o, Vector2(r.position.x + 6, r.position.y + 54), "Ihr seid für die Polizei" if s.votes.has(T) else "%s: für die Polizei stimmen" % Tasten.title("vote"), 16, Color("9ac0ff"))
	if s.news != "": var nz := _newszeile(); hud.txt_on(o, Vector2(r.position.x + 6, r.end.y - 8), nz[0], 20, nz[1], 0, true, 8)
	# Legende rechts
	var x := r.end.x + 26; var w := 268.0; var y2 := maxf(12.0, r.get_center().y - 378); hud.rr_on(o, Rect2(x, y2, w, 756), Ui.CREAM, 22, 5); x += 20; y2 += 38; hud.txt_on(o, Vector2(x, y2), "Familien", 25, Ui.INK, 0, true, 0); y2 += 12
	for q in D.N: hud.rr_on(o, Rect2(x, y2, w - 40, 26), D.COL[q] if not s.out[q] else Color("a89a94"), 9, 3 if q == T else 0); hud.txt_on(o, Vector2(x + 10, y2 + 21), D.TEAM[q], 17, Ui.CREAM, 0, false, 5); hud.txt_on(o, Vector2(x + w - 52, y2 + 21), "raus" if s.out[q] else str(s.districts(q)), 19, Ui.CREAM, 2, true, 5); y2 += 29
	y2 += 28; hud.txt_on(o, Vector2(x, y2), "Zeichen", 25, Ui.INK, 0, true, 0); y2 += 24
	for q in [["Du", func(p): _me(p, 0, 10, Color.WHITE)], ["Mitspieler", func(p): _me(p, 0, 8, Ui.MINT)], ["Umgekippt", func(p): _cross(p, 8)], ["Euer Wagen", func(p): _truck(p, -PI / 2, 10, D.COL[T], true)], ["Ersatzwagen", func(p): _truck(p, -PI / 2, 8, Color("cfc4b8"))], ["Kühllaster", func(p): _truck(p, -PI / 2, 9, Color("bff2ff"))], ["Lager", func(p): _house(p, 9, D.COL[T])], ["Supermarkt", func(p): _badge(p, 9, KIND.markt[1]); _glyph(p, "markt", 9)], ["Schwarzmarkt", func(p): _badge(p, 9, KIND.dealer[1]); _glyph(p, "dealer", 9)], ["Werkstatt", func(p): _badge(p, 9, KIND.werkstatt[1]); _glyph(p, "werkstatt", 9)]]: q[1].call(Vector2(x + 14, y2)); hud.txt_on(o, Vector2(x + 40, y2 + 6), q[0], 18, Ui.INK, 0, false, 0); y2 += 29
	y2 += 22; hud.txt_on(o, Vector2(x, y2), "Lieblingssorte (Kugel)", 19, Ui.INK, 0, true, 0); y2 += 22; var i := 0
	for f in D.NORMAL: var p := Vector2(x + 9 + (i % 2) * 112, y2 + (i / 2) * 25); o.draw_circle(p, 8, Ui.INK, true, -1, true); o.draw_circle(p, 5.6, D.FCOL[f], true, -1, true); hud.txt_on(o, p + Vector2(15, 6), D.FLAV[f], 17, Ui.INK, 0, false, 0); i += 1
