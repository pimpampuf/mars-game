class_name City
extends RefCounted
# Die Stadt: runde Insel. In der Mitte der Marktplatz, darum acht Viertel wie Tortenstücke, wellige Ringstraßen und krumme Gassen.
# Berechnet Straßen, Häuser, Hindernisse und Wege. Kein Bild, das macht city_view.gd.
# Winkel a: 0 = Norden (-Z), im Uhrzeigersinn. Hindernisse sind Kästen, die beliebig gedreht sein dürfen.
const R := 186.0        # so weit kann man laufen und fahren
const ROAD := 5.5       # halbe Straßenbreite
const LOT := 8.3        # ab hier darf gebaut werden (Straßenmitte + Gehweg)
const CELL := 10.0
const GN := 44
const ORD := [1, 2, 5, 8, 7, 6, 3, 0]                      # Tortenstück -> Viertel
const SEC := [7, 0, 1, 6, -1, 2, 5, 4, 3]                  # Viertel -> Tortenstück
const AMP := [0.12, -0.10, 0.15, -0.13, 0.10, -0.15, 0.12, -0.11]   # Schwung der Radialstraßen
const PHA := [0.3, 1.1, -0.4, 0.8, 0.2, -0.7, 1.3, 0.5]
const LAN := [1, -1, 1, 1, -1, 1, -1, -1]                  # Richtung der Gassen
var bx := PackedFloat32Array(); var bz := PackedFloat32Array(); var hx := PackedFloat32Array(); var hz := PackedFloat32Array()
var bc := PackedFloat32Array(); var bs := PackedFloat32Array(); var y0 := PackedFloat32Array(); var y1 := PackedFloat32Array()
var on := PackedByteArray()
var grid: Array = []
var props: Array = []            # [Modell, Ort, Drehung, Farben, Größe]
var shops: Array = []            # {kind, pos, d, yaw}
var lager: Array = range(D.N).map(func(_i): return {})
var loot: Array = []             # Fundorte
var spares: Array = []           # Ersatzwagen {pos, yaw, d}
var parked: Array = []           # Bürgerautos {pos, yaw, kind}
var nodes := PackedVector3Array()
var roads: Array = []            # {pts, a, b, len}
var houses: Array = []           # [Mitte, Drehung, halbe Größe, Höhe]
var spots: Array = []            # {p, yaw, d}
var start_police: Array = []
var start_cool := {}
var pond := {}                   # Teich im Park {pos, r}
var astar := AStarGrid2D.new()
var road := AStar2D.new()
var rng := RandomNumberGenerator.new()
var _late: Array = []            # genaue Kästen, die erst am Ende dazukommen: [Mitte, Drehung, x, z, Breite, Tiefe, Höhe]
var _block: Array = []           # nur beim Aufbau: Flächen, die frei bleiben müssen
var _sa := PackedVector2Array(); var _sb := PackedVector2Array(); var _se := PackedInt32Array(); var _si := PackedInt32Array()   # Straßenstücke
var _sg: Array = []              # Raster -> Straßenstücke in der Nähe
const WALLS := [["ff9e80", "ffd27a", "f7a8bd", "8fd6c4", "fff0cf"], ["f0c08a", "e8a07a", "f3d9a8", "d98f78", "fbe6c8"], ["8fb6d8", "c8d8e0", "7fa8b8", "e8e0d0", "a8c0c8"], ["b8dca0", "f3e8b8", "a0d0b0", "f8d8b0", "fff4dc"], ["ffd27a", "f7a8bd", "a9c9f2", "ff9e80", "fff0cf"], ["8fe0e0", "ffe9a8", "ffb8a0", "b8e8f8", "fffaf0"], ["fffaf0", "f3e4c8", "e0ecd8", "f8dcc8", "e8e0f0"], ["d8b89a", "c89a88", "e8d0b0", "b8a8a0", "f0dcc0"], ["b8b0a8", "a89a90", "c8b8a0", "98a0a8", "d0c4b4"]]
const ROOFS := ["d8553a", "b8483a", "3f7f8f", "6a4a5a", "4a7a5a"]
const SHUT := ["3f7f8f", "8a4a5a", "4a7a4a", "d8553a", "fffaf0"]

static var _one: City
static func get_city() -> City:
	if _one == null: _one = City.new()
	for t in D.N: _one.set_gate(t, false)
	return _one

func _init() -> void:
	rng.seed = 77; grid.resize(GN * GN); _sg.resize(GN * GN)
	for i in GN * GN: grid[i] = PackedInt32Array(); _sg[i] = PackedInt32Array()
	_streets(); _make_spots()
	for k in 8: _landmarks(k)
	_landmarks(-1)
	for i in roads.size(): for sg in [1.0, -1.0]: _row(roads[i], sg)
	for d in 9: _yard(d)
	_furniture(); _shoreline(); _cars()
	for i in _block: _gone(i)
	_more()
	_nav()

# ================================================================ Form der Insel (auch in shaders/ground.gdshader)
static func at(a: float, r: float) -> Vector3: return Vector3(sin(a) * r, 0, -cos(a) * r)
static func ang(p: Vector3) -> float: return atan2(p.x, -p.z)
static func ring_a(a: float) -> float: return 56.0 + 3.5 * sin(2 * a + 0.5) + 2.0 * sin(3 * a + 1)
static func ring_b(a: float) -> float: return 114.0 + 5.5 * sin(3 * a + 1) + 3.0 * sin(5 * a + 0.7)
static func ring_c(a: float) -> float: return 170.0 + 2.5 * sin(4 * a) + 1.2 * sin(7 * a)
static func shore(a: float) -> float: return 197.0 + 3.0 * sin(3 * a + 2) + 1.6 * sin(8 * a)
# Winkel der Radialstraße k (Grenze zwischen Tortenstück k-1 und k) beim Radius r
static func border(k: int, r: float) -> float: return deg_to_rad(k * 45.0 - 22.5) + AMP[k] * sin((clampf(r, 50, 178) - 52.0) / 118.0 * TAU * 0.7 + PHA[k])
static func dist_at(p: Vector3) -> int:
	var r := sqrt(p.x * p.x + p.z * p.z); var a := atan2(p.x, -p.z)
	if r < 62.0 and r < ring_a(a): return 4
	var g := fposmod(a + PI / 8, TAU); var k := int(g / (PI / 4)) % 8
	if wrapf(a - border(k, r), -PI, PI) < 0: k = (k + 7) % 8
	elif wrapf(a - border((k + 1) % 8, r), -PI, PI) >= 0: k = (k + 1) % 8
	return ORD[k]
static func center(d: int) -> Vector3:
	if d == 4: return at(0.9, 12.0)
	var a: float = SEC[d] * PI / 4; return at(a, ring_b(a))
static func poly(d: int) -> PackedVector2Array:
	var o := PackedVector2Array()
	if d == 4:
		for i in 48: var a := i * TAU / 48; var p := at(a, ring_a(a)); o.append(Vector2(p.x, p.z))
		return o
	var k: int = SEC[d]; var k2 := (k + 1) % 8
	var a0 := border(k, 56); var w := fposmod(border(k2, 56) - a0, TAU)
	for i in 8: var a := a0 + w * i / 7.0; var p := at(a, ring_a(a)); o.append(Vector2(p.x, p.z))
	for i in range(1, 12): var r := lerpf(58, 178, i / 11.0); var p := at(border(k2, r), r); o.append(Vector2(p.x, p.z))
	a0 = border(k, 178); w = fposmod(border(k2, 178) - a0, TAU)
	for i in 13: var a := a0 + w * (12 - i) / 12.0; var p := at(a, shore(a)); o.append(Vector2(p.x, p.z))
	for i in range(11, 0, -1): var r := lerpf(58, 178, i / 11.0); var p := at(border(k, r), r); o.append(Vector2(p.x, p.z))
	return o

# ================================================================ Straßen
func _node(p: Vector3) -> int: nodes.append(p); road.add_point(nodes.size() - 1, Vector2(p.x, p.z)); return nodes.size() - 1
func _edge(a: int, b: int, raw: PackedVector3Array) -> void:
	raw[0] = nodes[a]; raw[-1] = nodes[b]
	var n := maxi(2, int(roundf(_len(raw) / 4.0))); var L := _len(raw); var o := PackedVector3Array(); var j := 0; var done := 0.0
	for i in n + 1:
		var t := L * i / n
		while j < raw.size() - 2 and done + raw[j].distance_to(raw[j + 1]) < t: done += raw[j].distance_to(raw[j + 1]); j += 1
		o.append(raw[j].lerp(raw[j + 1], clampf((t - done) / raw[j].distance_to(raw[j + 1]), 0, 1)))
	var e := roads.size(); roads.append({"pts": o, "a": a, "b": b, "len": L}); road.connect_points(a, b)
	for i in o.size() - 1:
		var s := _sa.size(); var p := Vector2(o[i].x, o[i].z); var q := Vector2(o[i + 1].x, o[i + 1].z); _sa.append(p); _sb.append(q); _se.append(e); _si.append(i)
		for gx in range(_g(minf(p.x, q.x) - 26), _g(maxf(p.x, q.x) + 26) + 1):
			for gz in range(_g(minf(p.y, q.y) - 26), _g(maxf(p.y, q.y) + 26) + 1): _sg[gx + gz * GN].append(s)
static func _len(p: PackedVector3Array) -> float:
	var l := 0.0
	for i in p.size() - 1: l += p[i].distance_to(p[i + 1])
	return l
# Schnittwinkel einer Radialkurve mit einem Ring
func _hit(f: Callable, ring: Callable, r: float) -> float:
	for i in 12: r = ring.call(f.call(r))
	return r
func _streets() -> void:
	var on_ring: Array = [[], [], [], []]     # je Ring: [Winkel, Knoten]
	var rings: Array = [ring_a, ring_b, ring_c]
	var inner := func(a: float) -> float: return 17.0 + 1.0 * sin(3 * a)
	for k in 8:
		var f := func(r: float) -> float: return border(k, r)
		var ids := []; var rs := []
		for j in 3:
			var r := _hit(f, rings[j], [56.0, 114.0, 170.0][j]); var id := _node(at(f.call(r), r)); ids.append(id); rs.append(r); on_ring[j].append([fposmod(f.call(r), TAU), id])
		for j in 2:
			var pts := PackedVector3Array()
			for i in 25: var r := lerpf(rs[j], rs[j + 1], i / 24.0); pts.append(at(f.call(r), r))
			_edge(ids[j], ids[j + 1], pts)
		# schräge Gasse durch das äußere Band
		var m := k * PI / 4; var g := func(r: float) -> float: var t := (r - 114.0) / 56.0; return m + LAN[k] * ((t - 0.5) * 0.30 + 0.045 * sin(t * TAU))
		var r1 := _hit(g, ring_b, 114.0); var r2 := _hit(g, ring_c, 170.0); var i1 := _node(at(g.call(r1), r1)); var i2 := _node(at(g.call(r2), r2)); on_ring[1].append([fposmod(g.call(r1), TAU), i1]); on_ring[2].append([fposmod(g.call(r2), TAU), i2])
		var lp := PackedVector3Array()
		for i in 25: var r := lerpf(r1, r2, i / 24.0); lp.append(at(g.call(r), r))
		_edge(i1, i2, lp)
		# krumme Speichen zum Marktplatz
		if k % 2 == 1:
			var a1: float = f.call(rs[0]); var bend := 0.75 if k % 4 == 1 else 0.5; var i3 := _node(at(a1 + bend, inner.call(a1 + bend))); on_ring[3].append([fposmod(a1 + bend, TAU), i3])
			var sp := PackedVector3Array(); var r0: float = inner.call(a1 + bend)
			for i in 25: var t := i / 24.0; sp.append(at(a1 + bend * pow(1 - t, 1.6), lerpf(r0, rs[0], t)))
			_edge(i3, ids[0], sp)
	rings.append(inner)
	for j in 4:
		var l: Array = on_ring[j]; l.sort_custom(func(x, y): return x[0] < y[0])
		for i in l.size():
			var a: Array = l[i]; var b: Array = l[(i + 1) % l.size()]; var w := fposmod(b[0] - a[0], TAU); var pts := PackedVector3Array()
			for q in 33: var x: float = a[0] + w * q / 32.0; pts.append(at(x, rings[j].call(x)))
			_edge(a[1], b[1], pts)
# Entfernung zur nächsten Straßenmitte (ab 26 m ungenau)
func road_dist(p: Vector3) -> float:
	var q := Vector2(p.x, p.z); var best := 700.0
	for i in _sg[_g(p.x) + _g(p.z) * GN]:
		var a := _sa[i]; var d := _sb[i] - a; var v := q - a; best = minf(best, (v - d * clampf(v.dot(d) / d.length_squared(), 0, 1)).length_squared())
	return sqrt(best)
# nächster Punkt auf einer Straße: [Punkt, Straße, Stück, Anteil]
func _on_road(p: Vector3) -> Array:
	var q := Vector2(p.x, p.z); var best := 1e9; var bi := 0; var bt := 0.0; var l: PackedInt32Array = _sg[_g(p.x) + _g(p.z) * GN]
	for z in (l.size() if l.size() else _sa.size()):
		var i := l[z] if l.size() else z; var a := _sa[i]; var d := _sb[i] - a; var v := q - a; var t := clampf(v.dot(d) / d.length_squared(), 0, 1); var e := (v - d * t).length_squared()
		if e < best: best = e; bi = i; bt = t
	var o := _sa[bi].lerp(_sb[bi], bt); return [Vector3(o.x, 0, o.y), _se[bi], _si[bi], bt]
func road_near(p: Vector3) -> Vector3: return _on_road(p)[0]
func road_path(a: Vector3, b: Vector3) -> PackedVector3Array:
	var A := _on_road(a); var B := _on_road(b); var best := 1e9; var mid := PackedVector3Array()
	if A[1] == B[1]: mid = _part(A, B); best = _len(mid)
	for ia in 2:
		for ib in 2:
			var na: int = roads[A[1]]["b" if ia else "a"]; var nb: int = roads[B[1]]["b" if ib else "a"]
			var ids := road.get_id_path(na, nb); var m := _to_end(A, ia == 1)
			for i in ids.size() - 1:
				for e in roads:
					if e.a == ids[i] and e.b == ids[i + 1]: m.append_array(e.pts.slice(1)); break
					if e.b == ids[i] and e.a == ids[i + 1]: var r: PackedVector3Array = e.pts.duplicate(); r.reverse(); m.append_array(r.slice(1)); break
			var tail := _to_end(B, ib == 1); tail.reverse(); m.append_array(tail.slice(1)); var l := _len(m)
			if l < best - 0.5: best = l; mid = m
	# doppelte Punkte weg, dann nach rechts versetzen und Kreuzungen abrunden
	var c := PackedVector3Array()
	for p in mid: if c.is_empty() or c[-1].distance_to(p) > 0.8: c.append(p)
	var o := PackedVector3Array()
	for i in c.size():
		var d := c[mini(i + 1, c.size() - 1)] - c[maxi(i - 1, 0)]
		o.append(c[i] + (Vector3(-d.z, 0, d.x) / d.length() * 2.6 if d.length() > 0.1 else Vector3.ZERO))
	for k in 2:
		var q := o.duplicate()
		for i in range(1, o.size() - 1): o[i] = (q[i - 1] + q[i] * 2.0 + q[i + 1]) / 4.0
	return o
func _part(A: Array, B: Array) -> PackedVector3Array:
	var o := PackedVector3Array([A[0]]); var pts: PackedVector3Array = roads[A[1]].pts
	if A[2] + A[3] <= B[2] + B[3]: for i in range(A[2] + 1, B[2] + 1): o.append(pts[i])
	else: for i in range(A[2], B[2], -1): o.append(pts[i])
	o.append(B[0]); return o
func _to_end(A: Array, fwd: bool) -> PackedVector3Array:
	var o := PackedVector3Array([A[0]]); var pts: PackedVector3Array = roads[A[1]].pts
	if fwd: for i in range(A[2] + 1, pts.size()): o.append(pts[i])
	else: for i in range(A[2], -1, -1): o.append(pts[i])
	return o
func node_dist(p: Vector3) -> float:
	var b := 1e9
	for n in nodes: b = minf(b, n.distance_to(p))
	return b
func _make_spots() -> void:
	for e in roads:
		for i in range(1, e.pts.size() - 1):
			if node_dist(e.pts[i]) < 14.0: continue
			var d: Vector3 = (e.pts[i + 1] - e.pts[i - 1]).normalized()
			for q in [d, -d]: var p: Vector3 = e.pts[i] + Vector3(-q.z, 0, q.x) * 2.7; spots.append({"p": p, "yaw": D.yaw_of(q), "d": dist_at(p)})

# ================================================================ Hindernisse
func box(cx: float, cz: float, w: float, d: float, h: float, y := 0.0, yaw := 0.0) -> int:
	var i := bx.size(); var c := cos(yaw); var s := sin(yaw)
	bx.append(cx); bz.append(cz); hx.append(w / 2); hz.append(d / 2); bc.append(c); bs.append(s); y0.append(y); y1.append(y + h); on.append(1)
	var ex := absf(c) * w / 2 + absf(s) * d / 2; var ez := absf(s) * w / 2 + absf(c) * d / 2
	for gx in range(_g(cx - ex), _g(cx + ex) + 1):
		for gz in range(_g(cz - ez), _g(cz + ez) + 1): grid[gx + gz * GN].append(i)
	return i
func _g(v: float) -> int: return clampi(int((v + 220.0) / CELL), 0, GN - 1)
func put(m: String, p: Vector3, yaw := 0.0, cols := [], scale := 1.0) -> void: props.append([m, p, yaw, cols, scale])
static func loc(c: Vector3, yaw: float, x: float, z: float) -> Vector3: return c + Vector3(x, 0, z).rotated(Vector3.UP, yaw)
func lbox(c: Vector3, yaw: float, x: float, z: float, w: float, d: float, h: float, y := 0.0) -> int: var p := loc(c, yaw, x, z); return box(p.x, p.z, w, d, h, y, yaw)
func place(m: String, c: Vector3, yaw: float, w: float, d: float, h: float, cols := [], occ := true) -> void:
	put(m, c, yaw, cols); box(c.x, c.z, w, d, h, 0.0, yaw)
	if occ: houses.append([c, yaw, Vector2(w / 2, d / 2), h])
# Überschneidet sich der Kasten (Mitte c, halbe Größe w/d) mit vorhandenen?
func roomy(c: Vector3, yaw: float, w: float, d: float) -> bool:
	var r := sqrt(w * w + d * d); var cs := cos(yaw); var sn := sin(yaw)
	for i in _near(c, r):
		if y0[i] > 1.5: continue
		var dx := bx[i] - c.x; var dz := bz[i] - c.z; var c2 := bc[i]; var s2 := bs[i]; var cc := absf(cs * c2 + sn * s2); var ss := absf(sn * c2 - cs * s2)
		if absf(dx * cs - dz * sn) > w + hx[i] * cc + hz[i] * ss: continue
		if absf(dx * sn + dz * cs) > d + hx[i] * ss + hz[i] * cc: continue
		if absf(dx * c2 - dz * s2) > hx[i] + w * cc + d * ss: continue
		if absf(dx * s2 + dz * c2) > hz[i] + w * ss + d * cc: continue
		return false
	return true
func fits(c: Vector3, yaw: float, w: float, d: float, gap := 0.15) -> bool:
	if c.length() + minf(w, d) / 2 > R - 1: return false
	var nx := int(ceilf(w / 3.0)); var nz := int(ceilf(d / 3.0))
	for i in nx + 1:
		for j in nz + 1:
			if (i > 0 and i < nx and j > 0 and j < nz): continue
			if road_dist(loc(c, yaw, -w / 2 + w * i / nx, -d / 2 + d * j / nz)) < LOT - 0.4: return false
	return roomy(c, yaw, w / 2 + gap, d / 2 + gap)
func clear(p: Vector3, r: float) -> bool:
	for i in _near(p, r):
		if not on[i] or y0[i] >= 1.5: continue
		var dx := p.x - bx[i]; var dz := p.z - bz[i]
		if absf(dx * bc[i] - dz * bs[i]) < hx[i] + r and absf(dx * bs[i] + dz * bc[i]) < hz[i] + r: return false
	return true
# ---- Zusammenstöße: Kreis gegen alle Kästen, gibt neuen Ort zurück
func push(p: Vector3, r: float, y: float, h: float, step := 0.45) -> Vector3:
	for pass_ in 2:
		for i in grid[_g(p.x) + _g(p.z) * GN] if _inner(p, r) else _near(p, r):
			if not on[i] or y1[i] <= y + step or y0[i] >= y + h: continue
			var dx := p.x - bx[i]; var dz := p.z - bz[i]; var c := bc[i]; var s := bs[i]; var lx := dx * c - dz * s; var lz := dx * s + dz * c; var a := hx[i]; var b := hz[i]
			if lx > a + r or lx < -a - r or lz > b + r or lz < -b - r: continue
			var qx := clampf(lx, -a, a); var qz := clampf(lz, -b, b); var ex := lx - qx; var ez := lz - qz; var l := ex * ex + ez * ez
			if l >= r * r: continue
			if l > 0.000001: l = sqrt(l); lx = qx + ex / l * r; lz = qz + ez / l * r
			elif a - absf(lx) < b - absf(lz): lx = (a + r) * (1.0 if lx >= 0 else -1.0)
			else: lz = (b + r) * (1.0 if lz >= 0 else -1.0)
			p.x = bx[i] + lx * c + lz * s; p.z = bz[i] - lx * s + lz * c
	var q := p.x * p.x + p.z * p.z
	if q > (R - r) * (R - r): var k := (R - r) / sqrt(q); p.x *= k; p.z *= k
	return p
func _inner(p: Vector3, r: float) -> bool:
	var fx := fposmod(p.x + 220.0, CELL); var fz := fposmod(p.z + 220.0, CELL)
	return fx > r and fx < CELL - r and fz > r and fz < CELL - r
func _near(p: Vector3, r: float) -> PackedInt32Array:
	var ax := _g(p.x - r); var az := _g(p.z - r); var cx := _g(p.x + r); var cz := _g(p.z + r)
	if ax == cx and az == cz: return grid[ax + az * GN]
	var o := PackedInt32Array()
	for gx in range(ax, cx + 1):
		for gz in range(az, cz + 1): o.append_array(grid[gx + gz * GN])
	return o
# Unterkante der Decke über dem Kopf (999 = freier Himmel)
func ceil_y(p: Vector3, head: float, r := 0.25) -> float:
	var y := 999.0
	for i in grid[_g(p.x) + _g(p.z) * GN]:
		if not on[i] or y0[i] < head - 0.05 or y0[i] >= y: continue
		var dx := p.x - bx[i]; var dz := p.z - bz[i]
		if absf(dx * bc[i] - dz * bs[i]) < hx[i] + r and absf(dx * bs[i] + dz * bc[i]) < hz[i] + r: y = y0[i]
	return y
func floor_y(p: Vector3, r := 0.25) -> float:
	var y := 0.0
	for i in grid[_g(p.x) + _g(p.z) * GN]:
		if not on[i] or y1[i] > p.y + 0.5 or y1[i] <= y: continue
		var dx := p.x - bx[i]; var dz := p.z - bz[i]
		if absf(dx * bc[i] - dz * bs[i]) < hx[i] + r and absf(dx * bs[i] + dz * bc[i]) < hz[i] + r: y = y1[i]
	return y
# Strahl gegen die Stadt, Entfernung bis zum Treffer (oder max)
func ray(o: Vector3, dir: Vector3, maxd: float) -> float:
	var best := maxd
	if dir.y < -0.0001: best = minf(best, o.y / -dir.y)
	var ix := 1.0 / dir.x if absf(dir.x) > 1e-6 else 1e9; var iz := 1.0 / dir.z if absf(dir.z) > 1e-6 else 1e9; var iy := 1.0 / dir.y if absf(dir.y) > 1e-6 else 1e9
	var gx := int(floor((o.x + 220.0) / CELL)); var gz := int(floor((o.z + 220.0) / CELL)); var sx := 1 if dir.x > 0 else -1; var sz := 1 if dir.z > 0 else -1
	var tx := (((gx + (1 if sx > 0 else 0)) * CELL - 220.0) - o.x) * ix; var tz := (((gz + (1 if sz > 0 else 0)) * CELL - 220.0) - o.z) * iz
	var ddx := absf(CELL * ix); var ddz := absf(CELL * iz); var t := 0.0
	while t < best and gx >= 0 and gz >= 0 and gx < GN and gz < GN:
		for i in grid[gx + gz * GN]:
			if not on[i]: continue
			var c := bc[i]; var s := bs[i]; var px := o.x - bx[i]; var pz := o.z - bz[i]
			var lx := px * c - pz * s; var dx := dir.x * c - dir.z * s; var n := 0.0; var f := best
			if absf(dx) < 1e-6:
				if absf(lx) > hx[i]: continue
			else:
				var a := (-hx[i] - lx) / dx; var b := (hx[i] - lx) / dx
				if a < b: n = maxf(n, a); f = minf(f, b)
				else: n = maxf(n, b); f = minf(f, a)
				if n >= f: continue
			var lz := px * s + pz * c; var dz := dir.x * s + dir.z * c
			if absf(dz) < 1e-6:
				if absf(lz) > hz[i]: continue
			else:
				var a := (-hz[i] - lz) / dz; var b := (hz[i] - lz) / dz
				if a < b: n = maxf(n, a); f = minf(f, b)
				else: n = maxf(n, b); f = minf(f, a)
				if n >= f: continue
			var ya := (y0[i] - o.y) * iy; var yb := (y1[i] - o.y) * iy
			n = maxf(n, minf(ya, yb)); f = minf(f, maxf(ya, yb))
			if f >= n and n > 0.0 and n < best: best = n
		if tx < tz: t = tx; tx += ddx; gx += sx
		else: t = tz; tz += ddz; gz += sz
	return best
func sees(a: Vector3, b: Vector3) -> bool:
	var d := b - a; var l := d.length()
	return l < 0.1 or ray(a, d / l, l) >= l - 0.05

# ================================================================ Gebäude
# Gebäude mit Front an eine Ringstraße: ring, Seite (+1 außen), Wunschwinkel. Sucht den nächsten freien Platz. Gibt [Mitte, Drehung] zurück
func _front(ring: Callable, sg: float, a0: float, w: float, dep: float, back := 0.0) -> Array:
	for i in 90:
		var a: float = a0 + (0.012 * ((i + 1) / 2)) * (1 if i % 2 else -1); var p := at(a, ring.call(a)); var t := (at(a + 0.01, ring.call(a + 0.01)) - at(a - 0.01, ring.call(a - 0.01))).normalized()
		var n := Vector3(t.z, 0, -t.x) * sg; var yaw := D.yaw_of(-n)
		for q in 14:
			var c: Vector3 = p + n * (LOT + dep / 2 + back + q * 0.35)
			if fits(c, yaw, w, dep, 0.5): return [c, yaw]
	push_error("Kein Platz: %s %s" % [w, dep]); return [at(a0, 100), 0.0]
# freie Kreisfläche im Viertel, möglichst nah am Wunschort
func _open(d: int, want: Vector3, r: float, road_gap := 0.0) -> Vector3:
	for i in 700:
		var p := want + Vector3(cos(i * 2.4), 0, sin(i * 2.4)) * sqrt(i) * 1.35
		if (i == 0 or dist_at(p) == d) and p.length() + r < R - 2 and road_dist(p) > LOT + r + road_gap and roomy(p, 0, r, r): return p
	return Vector3.INF
func _shop(kind: String, p: Vector3, yaw: float, d: int) -> void: shops.append({"kind": kind, "pos": p, "d": d, "yaw": yaw})
func _dealer(d: int, want: Vector3) -> void:
	var p := _open(d, want, 3.0); var yaw := D.yaw_of(road_near(p) - p); place("b_stand", p, yaw, 2.8, 1.8, 2.4, [], false); _shop("dealer", loc(p, yaw, 0, -1.9), yaw, d); _late.append([p, yaw, 0, -1.0, 0.5, 0.5, 1.8])   # der Händler selbst
	var l := maxf(1.0, road_dist(p) - 7.0); _block.append(lbox(p, yaw, 0, -1.0 - l / 2, 2.6, l, 1.0))   # Weg zur Straße
func _market(d: int, ring: Callable, sg: float, a: float) -> void:
	var q := _front(ring, sg, a, 16, 11); place("b_supermarkt", q[0], q[1], 16, 11, 5); _shop("markt", loc(q[0], q[1], 0, -7.2), q[1], d)
const WERK := 1        # Werkstätten stehen in jedem zweiten Viertel
func _landmarks(k: int) -> void:
	if k < 0:
		put("b_brunnen", Vector3.ZERO); for i in 4: box(0, 0, 6.6, 2.8, 0.7, 0.0, i * PI / 4)
		box(0, 0, 1.4, 1.4, 4)
		for i in 8: var p := at(i * PI / 4 + 0.2, 6.6); put("d_bench", p, D.yaw_of(p)); box(p.x, p.z, 1.6, 0.5, 0.5, 0.0, D.yaw_of(p))
		_market(4, ring_a, -1.0, 0.0); _dealer(4, at(PI * 0.5, 34)); return
	var d: int = ORD[k]; var m := k * PI / 4; var g: float = LAN[k]; var ra := ring_a; var rb := ring_b; var rc := ring_c
	var home := HOME_TEAM(d)
	var ql := _front(rb, 1.0, m + g * 0.09, LagerPlan.W, LagerPlan.D_, 0.6); _lager(home, ql[0], ql[1])
	if k % 2 == WERK:
		var q := _front(rc, -1.0, m - g * 0.06, 14, 10); var p: Vector3 = q[0]; var y: float = q[1]; put("b_werkstatt", p, y)
		lbox(p, y, 0, 2.75, 14, 4.5, 6); lbox(p, y, -6.7, -2.2, 0.6, 5.5, 6); lbox(p, y, 6.7, -2.2, 0.6, 5.5, 6); houses.append([loc(p, y, 0, 2.75), y, Vector2(7, 2.25), 6.0])
		_block.append(lbox(p, y, 0, -1.5, 14, 8, 1.0)); _shop("werkstatt", loc(p, y, 0, -6.5), y, d)
	match d:
		0:
			var p := _open(d, at(m - g * 0.12, 146), 7.5); put("b_zelt", p, D.yaw_of(road_near(p) - p)); for i in 4: box(p.x, p.z, 13.4, 5.6, 7, 0.0, i * PI / 4)
			p = _open(d, at(m, 86), 6.5); var y := D.yaw_of(road_near(p) - p); put("b_rad", p, y); put("b_rad_rad", p + Vector3(0, 11, 0), y); lbox(p, y, -5, 0, 1, 4.5, 8); lbox(p, y, 5, 0, 1, 4.5, 8)
		1: var q := _front(rb, -1.0, m + 0.1, 6, 6); place("b_turm", q[0], q[1], 6, 6, 25)
		2:
			var q := _front(rc, -1.0, m - g * 0.1, 18, 12); place("b_halle", q[0], q[1], 18, 12, 6, [Color("4a7a9a")])
			var p := _open(d, at(m + g * 0.2, 150), 6.0); if p != Vector3.INF: put("b_kran", p, 0.4); for x in [-2.7, 2.7]: for z in [-2.7, 2.7]: lbox(p, 0.4, x, z, 0.7, 0.7, 10)
			_containers(d, at(m - g * 0.16, 140), 5); _containers(d, at(m + 0.06, 86), 3)
		3:
			var p := _open(d, at(m - g * 0.10, 146), 9.5)
			if p != Vector3.INF: pond = {"pos": p, "r": 8.5}; for i in 4: box(p.x, p.z, 16.2, 6.8, 0.6, 0.0, i * PI / 4)
		5:
			var q := _front(rc, -1.0, m, 8, 8); _late.append([q[0], q[1], 0, 0, 8.8, 8.2, 7]); place("h_s1", q[0], q[1], 8, 8, 7, [Color("8fe0e0"), Color("fffaf0"), Color("d8553a")])
		7: var q := _front(rb, -1.0, m, 24, 13); place("b_bahnhof", q[0], q[1], 24, 13, 9)
		8:
			var q := _front(rb, -1.0, m, 20, 13); place("b_fabrik", q[0], q[1], 20, 13, 7); q = _front(rc, -1.0, m - g * 0.12, 20, 13); place("b_fabrik", q[0], q[1], 20, 13, 7)
			for i in 2: var p := _open(d, at(m + 0.1, 145), 2.6); put("b_silo", p); box(p.x, p.z, 4.4, 4.4, 9)
			_containers(d, at(m - 0.12, 142), 3)
	_market(d, ra if k % 2 else rb, 1.0 if k % 2 else -1.0, m - 0.13)
	_dealer(d, at(m + g * 0.16, 144))
func HOME_TEAM(d: int) -> int: return D.HOME.find(d)
func _containers(d: int, w: Vector3, n: int) -> void:
	var c := _open(d, w, 5.6 if n < 5 else 6.4)
	if c == Vector3.INF: return
	var yaw := D.yaw_of(road_near(c) - c)
	for i in n:
		var x := (i % 2) * 6.2 - 3.1; var z := (i / 2) * 3.4 - 3.4
		if n < 5: x = 0.0; z = i * 3.2 - 3.2
		var p := loc(c, yaw, x, z); put("d_container%d" % (i % 3), p, yaw); lbox(c, yaw, x, z, 6, 2.4, 2.5)
		if i % 2 == 0: put("d_container%d" % ((i + 1) % 3), p + Vector3(0, 2.5, 0), yaw); lbox(c, yaw, x, z, 6, 2.4, 2.5, 2.5)
	loot.append({"pos": loc(c, yaw, 0, -6.2), "rich": true})
func _lager(t: int, c: Vector3, yaw: float) -> void:
	# Tor zeigt zur Straße. Innen begehbar, Maße stehen in lager_plan.gd
	put("b_lager", c, yaw, [Color(D.COL[t]).lightened(0.35), D.COLD[t]])
	for b in LagerPlan.BOXES: lbox(c, yaw, b[0], b[1], b[2], b[3], b[4], b[5])
	var g: Array = LagerPlan.GATE; var L := {"pos": c, "yaw": yaw, "gate": lbox(c, yaw, g[0], g[1], g[2], g[3], g[4], g[5])}
	for k in LagerPlan.POINTS: L[k] = c + LagerPlan.POINTS[k].rotated(Vector3.UP, yaw)
	_block.append(lbox(c, yaw, 0, -1.5, LagerPlan.W, LagerPlan.D_ + 3.0, 1.0))
	lager[t] = L; houses.append([c, yaw, Vector2(LagerPlan.W / 2, LagerPlan.D_ / 2), 0.0])
func lloc(t: int, l: Vector3) -> Vector3: return lager[t].pos + l.rotated(Vector3.UP, lager[t].yaw)
func to_lager(t: int, p: Vector3) -> Vector3: return (p - lager[t].pos).rotated(Vector3.UP, -lager[t].yaw)
func in_lager(p: Vector3) -> int:
	for t in D.N:
		var l := to_lager(t, p)
		if absf(l.x) < LagerPlan.W / 2 - 0.3 and absf(l.z) < LagerPlan.D_ / 2 - 0.3 and p.y < LagerPlan.H: return t
	return -1

func _row(e: Dictionary, sg: float) -> void:
	var pts: PackedVector3Array = e.pts; var L: float = e.len; var s := 6.0; var run := 0
	while s < L - 5.0:
		var j := clampi(int(s / L * (pts.size() - 1)), 0, pts.size() - 2); var p := pts[j].lerp(pts[j + 1], s / L * (pts.size() - 1) - j); var t := (pts[j + 1] - pts[j]).normalized(); var n := Vector3(-t.z, 0, t.x) * sg
		var mid := p + n * 13.0; var d := dist_at(mid); var r := mid.length(); var ro := p.length()
		if r > ring_c(ang(mid)): return            # Küstenseite bleibt frei
		var x := rng.randf(); var m := ""; var h := 0.0; var w := 8.0; var dep := 8.0; var back := 0.0; var skip := 0.0
		if d == 3 and r > 126: skip = 3.0           # Park
		elif d == 5 and r > 150 and x < 0.3: skip = 5.0
		elif d == 0 and r > 126 and x < 0.45: m = "b_huette"; w = 2.7; dep = 2.7; h = 3
		elif d == 6: m = "h_villa"; h = 6.5; dep = 10; w = 12; back = 3.0
		elif d == 8 and x < 0.4 or d == 2 and x < 0.2: m = "b_garage"; h = 3.1; dep = 5; w = 4.6
		elif x < (0.55 if d in [1, 4] else 0.35 if d in [0, 5, 7] else 0.15): m = "h_s%d" % (rng.randi() % 5); h = 7; w = 8.6
		else:
			var i := rng.randi() % 5; m = "h_%d" % i; h = [6.2, 9.1, 6.2, 12.0, 9.1][i]; dep = [8.0, 8.0, 8.5, 8.0, 8.0][i]; w = [8.0, 8.6, 9.0, 8.6, 8.0][i]
		if skip == 0 and run > 5 and rng.randf() < 0.4: skip = rng.randf_range(2.6, 4.0); run = 0   # Durchgang in den Hof
		if skip > 0: s += skip; continue
		var yaw := D.yaw_of(-n); var ok := false
		for tr in 5:
			var c := p + n * (LOT + dep / 2 + back + tr * 0.5)
			if not fits(c, yaw, w, dep, 0.02 if m != "h_villa" else 0.6): continue
			var pal: Array = WALLS[d]; var cols := [Color(pal[rng.randi() % 5]), Color(SHUT[rng.randi() % 5]), Color(ROOFS[rng.randi() % 5])]
			place(m, c, yaw, w, dep, h, cols if m != "b_huette" else [cols[2]], h > 5); ok = true; run += 1
			if m == "h_villa":
				for q in [-4.2, 4.2]: put("d_hedge", loc(c, yaw, q, -7.2), yaw); lbox(c, yaw, q, -7.2, 3, 0.7, 1.0)
				if rng.randf() < 0.5: loot.append({"pos": loc(c, yaw, 4.6, -5.9), "rich": false})
			elif m == "b_garage" and rng.randf() < 0.6: loot.append({"pos": loc(c, yaw, 0, -3.4), "rich": true, "gar": true})
			break
		if not ok: s += 1.2; continue
		# auf der Innenseite einer Kurve rücken die Fronten zusammen, dort mehr Abstand auf der Straße
		s += (w + rng.randf_range(0.05, 0.5)) * clampf(ro / maxf(1.0, (p + n * LOT).length()) if e.len > 0 and absf(t.dot(p.normalized())) < 0.5 else 1.0, 0.85, 1.6)
func tree(p: Vector3, m := "") -> void:
	if not clear(p, 1.2) or road_dist(p) < LOT + 0.6: return
	put(m if m != "" else "d_tree" if rng.randf() < 0.6 else "d_tree2", p, rng.randf() * TAU, [], maxf(1.15, rng.randf_range(0.85, 1.3))); box(p.x, p.z, 0.5, 0.5, 3)   # Krone beginnt über Kopfhöhe
func _pt(d: int, r0: float, r1: float, gap: float, cl: float) -> Vector3:
	for i in 60:
		var a: float = rng.randf() * TAU if d == 4 else SEC[d] * PI / 4 + rng.randf_range(-0.5, 0.5); var p := at(a, rng.randf_range(r0, r1))
		if dist_at(p) == d and road_dist(p) > LOT + gap and clear(p, cl): return p
	return Vector3.INF
func _yard(d: int) -> void:
	# Höfe: Garagen, Bäume, Zäune, Fundkisten
	var r0 := 20.0 if d == 4 else 62.0; var r1 := 50.0 if d == 4 else 166.0; var home := HOME_TEAM(d)
	# Mitte großer Blöcke füllen: Hinterhäuser, im Gewerbe Hallen und Container
	if d == 8 or d == 2:
		for i in 7:
			var p := _pt(d, r0, r1, 6.0, 7.0); if p == Vector3.INF: break
			if i % 2: _containers(d, p, 6 if i % 4 == 1 else 3)
			else:
				var y := D.yaw_of(road_near(p) - p)
				if roomy(p, y, 9.4, 6.4): place("b_halle" if d == 2 else "b_fabrik", p, y, 18.0 if d == 2 else 20.0, 12.0 if d == 2 else 13.0, 6.0, [Color(["4a7a9a", "9a5a4a", "5a8a7a"][i / 2 % 3])] if d == 2 else [])
				elif d == 8: put("b_silo", p); box(p.x, p.z, 4.4, 4.4, 9)
				else: _containers(d, p, 3)
	elif d != 3:
		for i in 3 if d == 4 else 5:
			var p := _pt(d, r0, r1, 4.0, 6.2); if p == Vector3.INF: break
			var y := D.yaw_of(road_near(p) - p); var m := rng.randi() % 5; if not fits(p, y, 8.8, 8.8, 1.6): continue
			_late.append([p, y, 0, 0, [8.2, 8.8, 9.2, 8.8, 8.2][m], 8.8 if m == 2 else 8.2, 6.2])
			place("h_%d" % m, p, y, 8.4, 8.2, [6.2, 9.1, 6.2, 12.0, 9.1][m], [Color(WALLS[d][rng.randi() % 5]), Color(SHUT[rng.randi() % 5]), Color(ROOFS[rng.randi() % 5])])
	for i in 2 if d == 4 else 4:
		for q in 30:
			var p := _pt(d, r0, r1, 6.0, 3.4); if p == Vector3.INF: break
			var yaw := rng.randf() * TAU; var f := loc(p, yaw, 0, -4.2)
			if not roomy(p, yaw, 2.6, 3.0) or not clear(f, 1.0): continue
			place("b_garage", p, yaw, 4.6, 5.2, 3.1, [Color(WALLS[d][1])], false); loot.append({"pos": f, "rich": true, "gar": true}); break
	for i in (3 if d == 4 else 9):
		var p := _pt(d, r0, r1, 3.0, 1.0); if p != Vector3.INF: loot.append({"pos": p, "rich": i % 5 == 0})
	for i in (90 if d == 3 else 10 if d == 4 else 12 if d in [2, 8] else 38):
		var p := _pt(d, r0, r1, 1.0, 1.6); if p != Vector3.INF: tree(p, "d_palm" if d == 5 and i % 2 else "")
	for i in (12 if d == 3 else 4):
		var p := _pt(d, r0, r1, 1.5, 1.6); if p != Vector3.INF: var y := rng.randf() * TAU; put("d_bench", p, y); box(p.x, p.z, 1.6, 0.5, 0.5, 0.0, y)
	for i in 5:
		var p := _pt(d, r0, r1, 4.0, 1.9); if p == Vector3.INF: continue
		var y := rng.randf() * TAU
		if i < 3: put("d_fence", p, y); box(p.x, p.z, 3, 0.15, 0.95, 0.0, y)
		else: put("i_crate", p, y, [], 1.6); box(p.x, p.z, 1.3, 1.1, 0.8, 0.0, y)
func _furniture() -> void:
	# Laternen, Bänke, Mülleimer am Straßenrand
	var i := 0
	for e in roads:
		var acc := 9.0; var pts: PackedVector3Array = e.pts
		for j in range(1, pts.size() - 1):
			acc += 4.0
			if acc < 12.0 or node_dist(pts[j]) < 8.6: continue
			acc = 0.0; i += 1; var t := (pts[j + 1] - pts[j - 1]).normalized(); var n := Vector3(-t.z, 0, t.x) * (1.0 if i % 2 else -1.0); var p := pts[j] + n * 6.6
			if i % 2 == 0 or i % 4 == 1: if clear(p, 0.4) and road_dist(p) > 6.3 and shops.all(func(q): return q.pos.distance_to(p) > (7.5 if q.kind == "werkstatt" else 2.0)) and lager.all(func(L): return L.door.distance_to(p) > 5.5): lamps.append(p); put("d_lamp", p, D.yaw_of(-n)); box(p.x, p.z, 0.3, 0.3, 4)
			var p2 := pts[j] - n * 7.0 + t * 2.0; var m: String = ["d_trash", "d_hydrant", "d_bench", ""][rng.randi() % 4]
			if m == "" or not clear(p2, 0.8) or road_dist(p2) < 6.4 or shops.any(func(q): return q.pos.distance_to(p2) < (8.0 if q.kind == "werkstatt" else 2.5)) or lager.any(func(L): return L.door.distance_to(p2) < 5.5): continue
			put(m, p2, D.yaw_of(n)); box(p2.x, p2.z, 1.6 if m == "d_bench" else 0.6, 0.5 if m == "d_bench" else 0.6, 0.9 if m != "d_bench" else 0.5, 0.0, D.yaw_of(n))
var lamps: Array = []   # Laternen
func _shoreline() -> void:
	for i in 150:
		var a := i * TAU / 150 + rng.randf_range(-0.01, 0.01); var d := dist_at(at(a, 180)); var rs := shore(a); var p := at(a, ring_c(a) + rng.randf_range(10.5, 13.5))
		match d:
			5:
				if i % 3 == 0: p = at(a, 182.2); put("b_huette", p, D.yaw_of(p), [Color(ROOFS[i / 3 % 5])]); box(p.x, p.z, 2.7, 2.7, 3, 0.0, D.yaw_of(p))
				else: put("d_umbrella", at(a, rs - rng.randf_range(4, 8)), rng.randf() * TAU); if i % 3 == 1: tree(p, "d_palm")
			2: if i % 3 == 0: put("d_container%d" % (i / 3 % 3), p, a, []); box(p.x, p.z, 6, 2.4, 2.5, 0.0, a)
			3, 6: tree(p); tree(at(a + 0.02, ring_c(a) + 13))
			_: if i % 2: tree(p, "d_palm" if d in [0, 1] or i % 4 == 1 else "")
		if i % 7 == 3 and d != 2: put("b_boot", at(a, rs + rng.randf_range(16, 60)) + Vector3(0, -0.55, 0), rng.randf() * TAU)
	for i in 7: put("b_boot", at(PI / 4 - 0.16 + i * 0.055, 216 + (i % 2) * 9.0) + Vector3(0, -0.55, 0), PI / 4 + (PI if i % 2 else 0.0))
func _cars() -> void:
	# Ersatzwagen und Bürgerautos stehen am Straßenrand
	var used: Array = []
	for t in D.N: used.append(lager[t].park)
	for q in shops: used.append(q.pos)
	for d in 9:
		var l := spots.filter(func(q): return q.d == d and q.p.length() < 160); var n := 0
		for i in 400:
			var q: Dictionary = l[rng.randi() % l.size()]; var side := Vector3(cos(q.yaw), 0, -sin(q.yaw)); var p: Vector3 = q.p + side * 1.35
			if used.any(func(u): return u.distance_to(p) < 15.0): continue
			used.append(p)
			if n == 0: spares.append({"pos": p, "yaw": q.yaw, "d": d})
			else: parked.append({"pos": p, "yaw": q.yaw, "kind": "moped" if n == 3 or (n == 4 and d % 2 == 0) else "car"})
			n += 1
			if n == 5: break
	for k in 4: var a := k * PI / 2 + 0.05; var p := road_near(at(a, 170)); start_police.append({"pos": p, "yaw": D.yaw_of(at(a + 0.02, ring_c(a + 0.02)) - at(a - 0.02, ring_c(a - 0.02)))})
	var s0: Dictionary = spots.filter(func(q): return q.d == 4 and used.all(func(u): return u.distance_to(q.p) > 10.0))[0]; start_cool = {"pos": s0.p, "yaw": s0.yaw}
	# Plätze neben geparkten Wagen und Lagertoren nicht zum Verkaufen nehmen
	spots = spots.filter(func(q): return used.all(func(u): return u.distance_to(q.p) > 8.0))

# ================================================================ Wege
func _nav() -> void:
	astar.region = Rect2i(0, 0, 252, 252); astar.cell_size = Vector2(1.5, 1.5); astar.offset = Vector2(-189, -189) + Vector2(0.75, 0.75)
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES; astar.update()
	for x in 252:
		for z in 252: if Vector2(-188.25 + x * 1.5, -188.25 + z * 1.5).length() > R - 1.0: astar.set_point_solid(Vector2i(x, z))
	for i in bx.size():
		if y0[i] >= 1.5: continue
		var mg := 0.42 if lager.any(func(L): return Vector2(L.pos.x - bx[i], L.pos.z - bz[i]).length() < 10.5) else 0.62
		if mg < 0.5 and minf(hx[i], hz[i]) < 0.25 and y1[i] > 3.5: mg = 0.6       # Außenwand und Tor: dick genug, dass kein Raster hindurchschlüpft
		var ex := absf(bc[i]) * hx[i] + absf(bs[i]) * hz[i] + 0.7; var ez := absf(bs[i]) * hx[i] + absf(bc[i]) * hz[i] + 0.7; var a := _cell(Vector3(bx[i] - ex, 0, bz[i] - ez)); var b := _cell(Vector3(bx[i] + ex, 0, bz[i] + ez))
		for x in range(a.x, b.x + 1):
			for z in range(a.y, b.y + 1):
				var dx := -188.25 + x * 1.5 - bx[i]; var dz := -188.25 + z * 1.5 - bz[i]
				if absf(dx * bc[i] - dz * bs[i]) < hx[i] + mg and absf(dx * bs[i] + dz * bc[i]) < hz[i] + mg: astar.set_point_solid(Vector2i(x, z))
	var ok: Array = []; var c := center(4)
	for l in loot:
		var q := astar.get_point_position(open_cell(l.pos)); var p := Vector3(q.x, 0, q.y); var w := walk_path(p, c)
		if w.size() > 1 and w[-1].distance_to(c) < 4 and p.distance_to(l.pos) < 4 and in_lager(p) < 0 and ok.all(func(o): return o.pos.distance_to(p) > 2.5): l.pos = p; ok.append(l)
	loot = ok
	# Fundkisten sind fest, solange etwas drin ist. Versperrt eine den einzigen Durchgang, rückt sie daneben
	ok = []
	for l in loot:
		var at := _cell(l.pos)
		for o in [Vector2i.ZERO, Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(-1, -1), Vector2i(1, -1), Vector2i(2, 0), Vector2i(0, 2), Vector2i(-2, 0), Vector2i(0, -2)]:
			var q: Vector2i = at + o
			if astar.is_point_solid(q) or astar.get_id_path(q, at).is_empty(): continue
			astar.set_point_solid(q)
			if _round(q): var g := astar.get_point_position(q); l.pos = Vector3(g.x, 0, g.y); ok.append(l); break
			astar.set_point_solid(q, false)
	loot = ok
	for i in loot.size(): loot[i].box = box(loot[i].pos.x, loot[i].pos.z, 1.06, 0.82, 0.68, 0.0, i * 1.7)
# Kommt man um ein Feld herum?
func _round(q: Vector2i) -> bool:
	var l: Array = []
	for o in [Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1), Vector2i(-1, 1), Vector2i(-1, 0), Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1)]:
		var p: Vector2i = q + o
		if p.x >= 0 and p.y >= 0 and p.x < 252 and p.y < 252 and not astar.is_point_solid(p): l.append(p)
	for i in range(1, l.size()): var n := astar.get_id_path(l[0], l[i]).size(); if n == 0 or n > 16: return false
	return l.size() > 1
# Was an den Modellen übersteht und beim Aufstellen keine Rolle spielt: [x, z, Breite, Tiefe, Höhe, Zusatzdrehung]
const MORE := {
	"h_0": [[0, -4.12, 1.3, 0.3, 2.4]],
	"h_1": [[0, -4.12, 1.3, 0.3, 2.4]],
	"h_2": [[0, -4.37, 1.3, 0.3, 2.4]],
	"h_3": [[0, -4.12, 1.3, 0.3, 2.4]],
	"h_4": [[0, -4.12, 1.3, 0.3, 2.4]],
	"h_villa": [[0, -5.12, 1.3, 0.3, 2.4]],
	"b_lager": [[-10, 0, 0.4, 17.3, 6.6], [10, 0, 0.4, 17.3, 6.6], [-6.35, -8.52, 7.7, 0.36, 6.6], [6.35, -8.52, 7.7, 0.36, 6.6]],
	"b_supermarkt": [[4.5, -6.15, 2.6, 1.3, 0.9], [-4.6, -6.15, 1.2, 1.3, 0.9], [0, -5.55, 12.6, 0.24, 5]],
	"b_werkstatt": [[6.0, -5.55, 2.0, 0.85, 3]],
	"b_halle": [[0, 0, 18.8, 12, 6]],
	"b_kran": [[3.03, 3.03, 0.42, 0.42, 10], [-3.03, 3.03, 0.42, 0.42, 10], [3.03, -3.03, 0.42, 0.42, 10], [-3.03, -3.03, 0.42, 0.42, 10]],
	"b_rad": [[4.45, 1.83, 0.9, 0.55, 8], [-4.45, 1.83, 0.9, 0.55, 8], [4.45, -1.83, 0.9, 0.55, 8], [-4.45, -1.83, 0.9, 0.55, 8]],
	"b_zelt": [[0, 0, 14, 5.8, 7], [0, 0, 14, 5.8, 7, 1], [0, 0, 14, 5.8, 7, 2], [0, 0, 14, 5.8, 7, 3], [0, -6.95, 3, 0.3, 3]],
	"b_brunnen": [[0, 0, 7, 2.9, 0.7], [0, 0, 7, 2.9, 0.7, 1], [0, 0, 7, 2.9, 0.7, 2], [0, 0, 7, 2.9, 0.7, 3]],
	"b_silo": [[0, 0, 4.8, 2, 9], [0, 0, 4.8, 2, 9, 1], [0, 0, 4.8, 2, 9, 2], [0, 0, 4.8, 2, 9, 3]]}
func _gone(i: int) -> void: on[i] = 0; y0[i] = 999.0; y1[i] = 999.0
func _more() -> void:
	for l in _late: lbox(l[0], l[1], l[2], l[3], l[4], l[5], l[6])
	for p in props:
		if p[0] in ["b_silo", "d_palm"]:
			for i in _near(p[1], 0.1): if absf(bx[i] - p[1].x) < 0.01 and absf(bz[i] - p[1].z) < 0.01 and y0[i] < 1.0: _gone(i)
		if p[0] == "d_palm": lbox(p[1], p[2], -0.12 * p[4], 0, 0.62 * p[4], 0.44 * p[4], 3)   # der Stamm ist schief
		for b in MORE.get(p[0], []): lbox(p[1], p[2] + (b[5] * PI / 4 if b.size() > 5 else 0.0), b[0], b[1], b[2], b[3], b[4])
	if not pond.is_empty(): for i in 4: box(pond.pos.x, pond.pos.z, 17.8, 7.4, 0.6, 0.0, i * PI / 4)
func _gate_nav(t: int, open: bool) -> void:
	var g: Array = LagerPlan.GATE; var c := _cell(lager[t].door)
	for x in range(c.x - 6, c.x + 7):
		for z in range(c.y - 6, c.y + 7):
			if x < 0 or z < 0 or x > 251 or z > 251: continue
			var l := to_lager(t, Vector3(-188.25 + x * 1.5, 0, -188.25 + z * 1.5))
			if absf(l.x - g[0]) < g[2] / 2 - 0.62 and absf(l.z - g[1]) < 1.3: astar.set_point_solid(Vector2i(x, z), not open)
func set_gate(t: int, open: bool) -> void: on[lager[t].gate] = 0 if open else 1; _gate_nav(t, open)
func _cell(p: Vector3) -> Vector2i: return Vector2i(clampi(int((p.x + 189) / 1.5), 0, 251), clampi(int((p.z + 189) / 1.5), 0, 251))
func open_cell(p: Vector3) -> Vector2i:
	var c := _cell(p)
	if not astar.is_point_solid(c): return c
	for r in range(1, 7):
		var best := Vector2i(-1, -1); var bd := 1e9
		for x in range(-r, r + 1):
			for z in range(-r, r + 1):
				var q := c + Vector2i(x, z)
				if maxi(absi(x), absi(z)) != r or q.x < 0 or q.y < 0 or q.x > 251 or q.y > 251 or astar.is_point_solid(q): continue
				if x * x + z * z < bd: bd = x * x + z * z; best = q
		if best.x >= 0: return best
	return c
func walk_path(a: Vector3, b: Vector3) -> PackedVector3Array:
	var o := PackedVector3Array()
	for q in astar.get_point_path(open_cell(a), open_cell(b), true): o.append(Vector3(q.x, 0, q.y))
	return o
