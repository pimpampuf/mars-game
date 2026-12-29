class_name City
extends RefCounted
# Die Stadt: 3 x 3 Viertel zu je 120 m, Straßen alle 60 m. Berechnet Häuser, Hindernisse, Wege. Kein Bild, das macht city_view.gd.
const HALF := 180.0
const STEP := 60.0
const ROAD := 5.5
const LOT := 8.3
const CELL := 10.0
const GN := 44
var b0 := PackedVector3Array()   # Hindernisse: untere und obere Ecke
var b1 := PackedVector3Array()
var on := PackedByteArray()
var grid: Array = []
var props: Array = []            # [Modell, Ort, Drehung, Farben]
var shops: Array = []            # {kind, pos, front, d, yaw}
var lager: Array = [{}, {}, {}, {}]
var loot: Array = []             # Fundorte
var spares: Array = []           # Ersatzwagen {pos, yaw, d}
var parked: Array = []           # Bürgerautos {pos, yaw, kind}
var astar := AStarGrid2D.new()
var road := AStar2D.new()
var rng := RandomNumberGenerator.new()
const WALLS := [["ff9e80", "ffd27a", "f7a8bd", "8fd6c4", "fff0cf"], ["f0c08a", "e8a07a", "f3d9a8", "d98f78", "fbe6c8"], ["8fb6d8", "c8d8e0", "7fa8b8", "e8e0d0", "a8c0c8"], ["b8dca0", "f3e8b8", "a0d0b0", "f8d8b0", "fff4dc"], ["ffd27a", "f7a8bd", "a9c9f2", "ff9e80", "fff0cf"], ["8fe0e0", "ffe9a8", "ffb8a0", "b8e8f8", "fffaf0"], ["fffaf0", "f3e4c8", "e0ecd8", "f8dcc8", "e8e0f0"], ["d8b89a", "c89a88", "e8d0b0", "b8a8a0", "f0dcc0"], ["b8b0a8", "a89a90", "c8b8a0", "98a0a8", "d0c4b4"]]
const ROOFS := ["d8553a", "b8483a", "3f7f8f", "6a4a5a", "4a7a5a"]
const SHUT := ["3f7f8f", "8a4a5a", "4a7a4a", "d8553a", "fffaf0"]

func _init() -> void:
	rng.seed = 77
	grid.resize(GN * GN)
	for i in GN * GN: grid[i] = PackedInt32Array()
	for dz in 3:
		for dx in 3: _district(dx + dz * 3, dx, dz)
	_border(); _nav()

static func dist_at(p: Vector3) -> int:
	return clampi(int((p.x + HALF) / 120.0), 0, 2) + clampi(int((p.z + HALF) / 120.0), 0, 2) * 3
static func center(d: int) -> Vector3: return Vector3(-120.0 + 120.0 * (d % 3), 0, -120.0 + 120.0 * (d / 3))

func box(cx: float, cz: float, w: float, d: float, h: float, y := 0.0) -> int:
	var i := b0.size(); b0.append(Vector3(cx - w / 2, y, cz - d / 2)); b1.append(Vector3(cx + w / 2, y + h, cz + d / 2)); on.append(1)
	for gx in range(_g(b0[i].x), _g(b1[i].x) + 1):
		for gz in range(_g(b0[i].z), _g(b1[i].z) + 1): grid[gx + gz * GN].append(i)
	return i
func _g(v: float) -> int: return clampi(int((v + 220.0) / CELL), 0, GN - 1)
func put(m: String, p: Vector3, yaw := 0.0, cols := [], scale := 1.0) -> void: props.append([m, p, yaw, cols, scale])
# Haus mit Front zur Straße. s: 0 Nord, 1 Ost, 2 Süd, 3 West
func place(m: String, c: Vector3, s: int, w: float, d: float, h: float, cols := [], solid := true) -> void:
	put(m, c, [0.0, -PI / 2, PI, PI / 2][s], cols)
	if solid: box(c.x, c.z, w if s % 2 == 0 else d, d if s % 2 == 0 else w, h)
func loc(c: Vector3, s: int, x: float, z: float) -> Vector3:
	return c + Vector3(x, 0, z).rotated(Vector3.UP, [0.0, -PI / 2, PI, PI / 2][s])

func _district(d: int, dx: int, dz: int) -> void:
	var ox := -HALF + dx * 120.0; var oz := -HALF + dz * 120.0
	for bz in 2:
		for bx in 2:
			var k := bx + bz * 2
			var c := Vector3(ox + 30 + bx * 60, 0, oz + 30 + bz * 60)
			_block(d, k, c)
	# Ersatzwagen steht in jedem Viertel an der inneren Straße
	var sp := Vector3(ox + 60 + 3.9, 0, oz + 34)
	spares.append({"pos": sp, "yaw": 0.0, "d": d})
	for q in [[Vector3(ox + 34, 0, oz + 60 + 3.9), PI / 2, "car"], [Vector3(ox + 60 - 3.9, 0, oz + 88), PI, "car"], [Vector3(ox + 92, 0, oz + 60 - 3.9), -PI / 2, "moped"], [Vector3(ox + 60 + 3.9, 0, oz + 96), 0.0, "car" if d % 2 else "moped"]]:
		parked.append({"pos": q[0], "yaw": q[1], "kind": q[2]})

func _block(d: int, k: int, c: Vector3) -> void:
	var lot := 30.0 - LOT   # halbe Kantenlänge
	var home := HOME_TEAM(d)
	var full := {}          # Seite -> schon belegt
	# Besondere Häuser
	if k == 3:
		var p := c + Vector3(-6, 0, -(lot - 5.6)); place("b_supermarkt", p, 0, 16, 11, 5)
		shops.append({"kind": "markt", "pos": p + Vector3(0, 0, -7.2), "d": d}); full["n"] = [2.5, lot]
	if home >= 0 and k == 0: _lager(home, c + Vector3(0, 0, lot - 6)); full["s"] = [99, 99]
	if d in [1, 3, 5, 7] and k == 0:
		var p := c + Vector3(0, 0, lot - 5); put("b_werkstatt", p, PI)
		box(p.x, p.z - 2.75, 14, 4.5, 6); box(p.x - 6.7, p.z + 2.2, 0.6, 5.5, 6); box(p.x + 6.7, p.z + 2.2, 0.6, 5.5, 6)
		shops.append({"kind": "werkstatt", "pos": p + Vector3(0, 0, 6.5), "d": d}); full["s"] = [99, 99]
	if k == 1:
		var p := c + Vector3(6, 0, 4); place("b_stand", p, 0, 2.8, 1.8, 2.4); shops.append({"kind": "dealer", "pos": p + Vector3(0, 0, -1.9), "d": d})
	# Wahrzeichen
	var yard := true
	match [d, k]:
		[0, 1]:
			put("b_rad", c + Vector3(-2, 0, 10)); put("b_rad_rad", c + Vector3(-2, 11, 10)); box(c.x - 7, c.z + 10, 1, 4.5, 8); box(c.x + 3, c.z + 10, 1, 4.5, 8); full["s"] = [99, 99]
		[0, 2]: place("b_zelt", c, 0, 12, 12, 7); yard = false; full["w"] = [99, 99]
		[1, 1]: place("b_turm", c + Vector3(-9, 0, -lot + 3.2), 0, 6, 6, 25); full["n"] = [-5.5, lot]
		[2, 1]: put("b_kran", c + Vector3(9, 0, 10)); full["e"] = [99, 99]; full["s"] = [99, 99]; _containers(c + Vector3(-6, 0, 12), 3)
		[2, 2]: place("b_halle", c + Vector3(0, 0, -lot + 6.2), 0, 18, 12, 6, [Color("4a7a9a")]); full["n"] = [99, 99]; _containers(c + Vector3(0, 0, 6), 5); yard = false
		[4, 0]: full["s"] = [99, 99]; full["e"] = [99, 99]; put("b_brunnen", c + Vector3(10, 0, 10)); box(c.x + 10, c.z + 10, 6, 6, 0.7); box(c.x + 10, c.z + 10, 1.4, 1.4, 4)
		[3, 0], [3, 1], [3, 2]:
			if k != 0: full["n"] = [99, 99]
			full["e"] = [99, 99]
			if k != 0: full["s"] = [99, 99]
			for i in 14: tree(c + Vector3(rng.randf_range(-16, 18), 0, rng.randf_range(-18, 6)))
			for i in 4: bench(c + Vector3(rng.randf_range(-12, 12), 0, rng.randf_range(-12, 4)), rng.randi() % 4)
			yard = false
		[5, 1], [5, 3]:
			full["e"] = [99, 99]
			for i in 5:
				var p := c + Vector3(18, 0, -18 + i * 9.0)
				if k == 1 or i > 1: put("b_huette", p, -PI / 2, [Color(ROOFS[i % 5])]); box(p.x, p.z, 2.7, 2.7, 3)
			for i in 6: put("d_palm", c + Vector3(rng.randf_range(6, 20), 0, rng.randf_range(-14, 18)), rng.randf() * TAU, [], rng.randf_range(0.8, 1.2))
		[7, 2]: place("b_bahnhof", c + Vector3(0, 0, -lot + 6.6), 0, 24, 13, 9); full["n"] = [99, 99]
		[8, 1]: place("b_fabrik", c + Vector3(0, 0, -lot + 6.6), 0, 20, 13, 7); full["n"] = [99, 99]; put("b_silo", c + Vector3(-14, 0, 12)); box(c.x - 14, c.z + 12, 4.4, 4.4, 9); full["w"] = [99, 99]
		[8, 2]: place("b_fabrik", c + Vector3(0, 0, lot - 6.6), 2, 20, 13, 7); full["s"] = [99, 99]; _containers(c + Vector3(0, 0, -2), 3)
	# Häuserreihen
	_row(d, c, 0, lot, full.get("n", [])); _row(d, c, 2, lot, full.get("s", [])); _row(d, c, 1, lot, full.get("e", [])); _row(d, c, 3, lot, full.get("w", []))
	if yard: _yard(d, c)
	# Straßenrand
	for i in 2:
		for s in 4:
			var p := loc(c, s, -14 + i * 28, -(30 - 6.6)); put("d_lamp", p, [0.0, -PI / 2, PI, PI / 2][s] + 0.0); box(p.x, p.z, 0.3, 0.3, 4)
	for s in 4:
		var p := loc(c, s, rng.randf_range(-6, 6), -(30 - 7.0))
		var m: String = ["d_trash", "d_hydrant", "d_bench", "d_trash"][rng.randi() % 4]; put(m, p, [0.0, -PI / 2, PI, PI / 2][s] + PI)
		if m != "d_bench": box(p.x, p.z, 0.6, 0.6, 0.9)

func HOME_TEAM(d: int) -> int: return D.HOME.find(d)
func tree(p: Vector3) -> void:
	if not clear(p, 1.2): return
	put("d_tree" if rng.randf() < 0.6 else "d_tree2", p, rng.randf() * TAU, [], rng.randf_range(0.85, 1.25)); box(p.x, p.z, 0.5, 0.5, 3)
func bench(p: Vector3, s: int) -> void:
	if clear(p, 1.5): put("d_bench", p, s * PI / 2); box(p.x, p.z, 1.6 if s % 2 == 0 else 0.5, 0.5 if s % 2 == 0 else 1.6, 0.5)
func _containers(c: Vector3, n: int) -> void:
	for i in n:
		var p := c + Vector3((i % 2) * 8 - 4, 0, (i / 2) * 5 - 4); put("d_container%d" % (i % 3), p); box(p.x, p.z, 6, 2.4, 2.5)
		if i % 2 == 0: put("d_container%d" % ((i + 1) % 3), p + Vector3(0, 2.5, 0)); box(p.x, p.z, 6, 2.4, 2.5, 2.5)
	loot.append({"pos": c + Vector3(0, 0, 3.6), "rich": true})

func _row(d: int, c: Vector3, s: int, lot: float, blk: Array) -> void:
	if blk.size() and blk[0] == 99: return
	var end := lot if s % 2 == 0 else lot - 11.0
	var x := -end
	if blk.size(): x = blk[0]
	var villa := d == 6
	while x < end - 8.0:
		if x < end - 21 and rng.randf() < 0.16: x += rng.randf_range(3, 5)   # Lücke als Durchgang
		var w := 13.0 if villa else 9.0
		if x + w > end + 0.4: break
		var m: String; var h: float; var dep := 8.0; var r := rng.randf()
		if villa: m = "h_villa"; h = 6.5; dep = 10.0; w = 13
		elif d == 8 and r < 0.5: m = "b_garage"; h = 3.1; dep = 5.0; w = 6
		elif r < (0.45 if d in [1, 4, 0] else 0.2): m = "h_s%d" % (rng.randi() % 5); h = 7
		else:
			var i := rng.randi() % 5; m = "h_%d" % i; h = [6.2, 9.1, 6.2, 12.0, 9.1][i]; dep = [8.0, 8.0, 8.5, 8.0, 8.0][i]
		var set_back := 3.5 if villa else 0.0
		var p := loc(c, s, x + w / 2, -(lot - dep / 2 - set_back))
		var pal: Array = WALLS[d]; var cols := [Color(pal[rng.randi() % 5]), Color(SHUT[rng.randi() % 5]), Color(ROOFS[rng.randi() % 5])]
		place(m, p, s, w - 1.0 if m != "b_garage" else 4.6, dep, h, cols)
		if villa:
			for q in [-4.2, 4.2]:
				var hp := loc(c, s, x + w / 2 + q, -(lot - 0.5)); put("d_hedge", hp, [0.0, PI / 2][s % 2]); box(hp.x, hp.z, 3.0 if s % 2 == 0 else 0.7, 0.7 if s % 2 == 0 else 3.0, 1.0)
			if rng.randf() < 0.5: loot.append({"pos": loc(c, s, x + w / 2 + 4.6, -(lot - 2.2)), "rich": false})
		if m == "b_garage": loot.append({"pos": loc(c, s, x + w / 2, -(lot + 0.4)), "rich": true})
		x += w + rng.randf_range(0.2, 1.4)

func _yard(d: int, c: Vector3) -> void:
	# Hof: Garage, Bäume, Zaun, Fundkisten
	var g := c + Vector3(-7, 0, 6)
	if clear(g, 3.4): place("b_garage", g, 1, 4.6, 5.2, 3.1, [Color(WALLS[d][1])]); loot.append({"pos": g + Vector3(3.6, 0, 0.5), "rich": true})
	for i in 5: tree(c + Vector3(rng.randf_range(-11, 11), 0, rng.randf_range(-10, 10)))
	for i in 2:
		var p := c + Vector3(rng.randf_range(-9, 9), 0, rng.randf_range(-9, 0))
		if clear(p, 1.0): loot.append({"pos": p, "rich": false})
	for i in 2:
		var p := c + Vector3(rng.randf_range(-6, 6), 0, -3 + i * 9)
		if clear(p, 1.8): put("d_fence", p); box(p.x, p.z, 3, 0.15, 0.95)
	var q := c + Vector3(rng.randf_range(-3, 9), 0, 9)
	if clear(q, 1.0): put("i_crate", q, 0.3, [], 1.6); box(q.x, q.z, 1.3, 1.1, 0.8)

func _lager(t: int, c: Vector3) -> void:
	# Tor zeigt nach Süden (Straße). Innen begehbar.
	put("b_lager", c, PI, [Color(D.COL[t]).lightened(0.35), D.COLD[t]])
	box(c.x, c.z - 5.8, 14, 0.4, 5.5); box(c.x - 6.8, c.z, 0.4, 12, 5.5); box(c.x + 6.8, c.z, 0.4, 12, 5.5)
	box(c.x - 4.75, c.z + 5.8, 4.5, 0.4, 5.5); box(c.x + 4.75, c.z + 5.8, 4.5, 0.4, 5.5); box(c.x, c.z + 5.8, 5, 0.4, 1.7, 3.8)
	box(c.x + 4.6, c.z - 5.0, 3.6, 1.1, 2.3); box(c.x - 4.9, c.z - 5.0, 1.4, 1.2, 1.6); box(c.x + 5.6, c.z + 0.6, 1.0, 2.6, 1.0)
	var gate := box(c.x, c.z + 5.8, 5, 0.4, 3.8)
	lager[t] = {"pos": c, "gate": gate, "door": c + Vector3(0, 0, 7.4), "fridge": c + Vector3(4.6, 0, -3.6), "safe": c + Vector3(-4.9, 0, -3.6), "rack": c + Vector3(-1.0, 0, -4.2), "park": c + Vector3(0, 0, 11.6), "in": c}
func in_lager(p: Vector3) -> int:
	for t in 4:
		var c: Vector3 = lager[t].pos
		if absf(p.x - c.x) < 6.7 and absf(p.z - c.z) < 5.8 and p.y < 5: return t
	return -1

func _border() -> void:
	var e := HALF + 8.5
	for s in [[0, -e - 1, 400, 2], [0, e + 1, 400, 2], [-e - 1, 0, 2, 400], [e + 1, 0, 2, 400]]: box(s[0], s[1], s[2], s[3], 30.0)
	for i in 46:
		var a := -HALF + i * 8.0
		if a > HALF: break
		for q in [Vector3(a, 0, -e - 5), Vector3(a, 0, e + 5), Vector3(-e - 5, 0, a)]:
			if i % 3 == 2: put("h_%d" % (rng.randi() % 5), q + (q * Vector3(1, 0, 0) if absf(q.x) > e else q * Vector3(0, 0, 1)).normalized() * 6, 0.0 if q.z > e else PI if q.z < -e else -PI / 2, [Color(WALLS[i % 9][rng.randi() % 5]), Color(SHUT[i % 5]), Color(ROOFS[i % 5])])
			else: put("d_tree", q + Vector3(rng.randf(), 0, rng.randf()), rng.randf() * 6, [], rng.randf_range(1, 1.5))
	for i in 9: put("b_boot", Vector3(e + 14 + rng.randf() * 26, -0.6, -160 + i * 40), rng.randf() * TAU)
	for i in 14: put("d_umbrella", Vector3(e + 3.2 + rng.randf() * 3, 0, -50 + i * 8.0), rng.randf() * TAU)
	for i in 12: put("d_palm", Vector3(e + 2.4, 0, -170 + i * 31.0), rng.randf() * TAU)

func clear(p: Vector3, r: float) -> bool:
	for gx in range(_g(p.x - r), _g(p.x + r) + 1):
		for gz in range(_g(p.z - r), _g(p.z + r) + 1):
			for i in grid[gx + gz * GN]:
				if on[i] and p.x + r > b0[i].x and p.x - r < b1[i].x and p.z + r > b0[i].z and p.z - r < b1[i].z and b0[i].y < 1.5: return false
	return true

# ---- Zusammenstöße: Kreis gegen alle Kästen, gibt neuen Ort zurück
func push(p: Vector3, r: float, y: float, h: float, step := 0.45) -> Vector3:
	for pass_ in 2:
		for i in grid[_g(p.x) + _g(p.z) * GN] if _inner(p, r) else _near(p, r):
			if not on[i] or b1[i].y <= y + step or b0[i].y >= y + h: continue
			var qx := clampf(p.x, b0[i].x, b1[i].x); var qz := clampf(p.z, b0[i].z, b1[i].z)
			var dx := p.x - qx; var dz := p.z - qz; var l := dx * dx + dz * dz
			if l >= r * r: continue
			if l > 0.000001:
				l = sqrt(l); p.x = qx + dx / l * r; p.z = qz + dz / l * r
			else:
				var e := [p.x - b0[i].x, b1[i].x - p.x, p.z - b0[i].z, b1[i].z - p.z]; var m := e.find(e.min())
				if m == 0: p.x = b0[i].x - r
				elif m == 1: p.x = b1[i].x + r
				elif m == 2: p.z = b0[i].z - r
				else: p.z = b1[i].z + r
	return p
func _inner(p: Vector3, r: float) -> bool:
	var fx := fposmod(p.x + 220.0, CELL); var fz := fposmod(p.z + 220.0, CELL)
	return fx > r and fx < CELL - r and fz > r and fz < CELL - r
func _near(p: Vector3, r: float) -> PackedInt32Array:
	var o := PackedInt32Array()
	for gx in range(_g(p.x - r), _g(p.x + r) + 1):
		for gz in range(_g(p.z - r), _g(p.z + r) + 1): o.append_array(grid[gx + gz * GN])
	return o
func floor_y(p: Vector3, r := 0.25) -> float:
	var y := 0.0
	for i in grid[_g(p.x) + _g(p.z) * GN]:
		if on[i] and b1[i].y <= p.y + 0.5 and b1[i].y > y and p.x + r > b0[i].x and p.x - r < b1[i].x and p.z + r > b0[i].z and p.z - r < b1[i].z: y = b1[i].y
	return y
# Strahl gegen die Stadt, Entfernung bis zum Treffer (oder max)
func ray(o: Vector3, dir: Vector3, maxd: float) -> float:
	var best := maxd
	if dir.y < -0.0001: best = minf(best, o.y / -dir.y)
	var inv := Vector3(1.0 / dir.x if absf(dir.x) > 1e-6 else 1e9, 1.0 / dir.y if absf(dir.y) > 1e-6 else 1e9, 1.0 / dir.z if absf(dir.z) > 1e-6 else 1e9)
	var gx := int(floor((o.x + 220.0) / CELL)); var gz := int(floor((o.z + 220.0) / CELL)); var sx := 1 if dir.x > 0 else -1; var sz := 1 if dir.z > 0 else -1
	var tx := (((gx + (1 if sx > 0 else 0)) * CELL - 220.0) - o.x) * inv.x; var tz := (((gz + (1 if sz > 0 else 0)) * CELL - 220.0) - o.z) * inv.z
	var ddx := absf(CELL * inv.x); var ddz := absf(CELL * inv.z); var t := 0.0
	while t < best and gx >= 0 and gz >= 0 and gx < GN and gz < GN:
		for i in grid[gx + gz * GN]:
			if not on[i]: continue
			var a := (b0[i] - o) * inv; var b := (b1[i] - o) * inv
			var n := maxf(maxf(minf(a.x, b.x), minf(a.y, b.y)), minf(a.z, b.z)); var f := minf(minf(maxf(a.x, b.x), maxf(a.y, b.y)), maxf(a.z, b.z))
			if f >= maxf(n, 0.0) and n > 0.0 and n < best: best = n
		if tx < tz: t = tx; tx += ddx; gx += sx
		else: t = tz; tz += ddz; gz += sz
	return best
func sees(a: Vector3, b: Vector3) -> bool:
	var d := b - a; var l := d.length()
	return l < 0.1 or ray(a, d / l, l) >= l - 0.05

# ---- Wege
func _nav() -> void:
	astar.region = Rect2i(0, 0, 252, 252); astar.cell_size = Vector2(1.5, 1.5); astar.offset = Vector2(-189, -189) + Vector2(0.75, 0.75)
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES; astar.update()
	for x in 252:
		for z in 252:
			var p := Vector3(-189 + x * 1.5 + 0.75, 0, -189 + z * 1.5 + 0.75)
			if absf(p.x) > 187 or absf(p.z) > 187 or not clear(p, 0.62): astar.set_point_solid(Vector2i(x, z))
	for t in 4:   # Tore zählen als offen, wenn sie es gerade sind
		_gate_nav(t, false)
	var ok: Array = []
	for l in loot:
		var q := astar.get_point_position(open_cell(l.pos)); var p := Vector3(q.x, 0, q.y); var w := walk_path(p, Vector3.ZERO)
		if w.size() > 1 and w[-1].length() < 4 and p.distance_to(l.pos) < 4 and in_lager(p) < 0: l.pos = p; ok.append(l)
	loot = ok
	for z in 7:
		for x in 7: road.add_point(x + z * 7, Vector2(-HALF + x * STEP, -HALF + z * STEP))
	for z in 7:
		for x in 7:
			if x < 6: road.connect_points(x + z * 7, x + 1 + z * 7)
			if z < 6: road.connect_points(x + z * 7, x + z * 7 + 7)
func _gate_nav(t: int, open: bool) -> void:
	var c: Vector3 = lager[t].pos
	for x in range(-1, 2):
		for z in range(4, 8): astar.set_point_solid(_cell(c + Vector3(x * 1.2, 0, z)), not open)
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
func road_near(p: Vector3) -> Vector3:
	# nächster Punkt auf einer Straßenmitte
	var x := roundf(p.x / STEP) * STEP; var z := roundf(p.z / STEP) * STEP
	return Vector3(x, 0, p.z) if absf(p.x - x) < absf(p.z - z) else Vector3(p.x, 0, z)
func road_path(a: Vector3, b: Vector3) -> PackedVector3Array:
	# rechts fahren: Punkte 2,7 m rechts der Mitte
	var ra := road_near(a); var rb := road_near(b); var o := PackedVector3Array()
	var ends_a := _ends(ra); var ends_b := _ends(rb); var best := 1e9; var ids := PackedInt64Array()
	if ends_a[0] == ends_b[0] and ends_a[1] == ends_b[1]: ids = PackedInt64Array()
	else:
		for i in ends_a:
			for j in ends_b:
				var path := road.get_id_path(i, j); var l := _pt(i).distance_to(ra) + _pt(j).distance_to(rb) + (path.size() - 1) * STEP
				if l < best: best = l; ids = path
	var mid: Array = [ra]
	for i in ids: mid.append(_pt(i))
	mid.append(rb)
	for i in mid.size():
		var p: Vector3 = mid[i]; var din: Vector3 = (p - mid[i - 1]).normalized() if i > 0 else Vector3.ZERO; var dout: Vector3 = (mid[i + 1] - p).normalized() if i < mid.size() - 1 else Vector3.ZERO
		var off := Vector3.ZERO
		for q in [din, dout]: if q.length() > 0.5: off += Vector3(-q.z, 0, q.x) * 2.7
		if din.length() > 0.5 and din.dot(dout) > 0.5: off *= 0.5
		o.append(p + off)
	return o
func _pt(i: int) -> Vector3: var q := road.get_point_position(i); return Vector3(q.x, 0, q.y)
func _ends(p: Vector3) -> Array:
	var x := (p.x + HALF) / STEP; var z := (p.z + HALF) / STEP
	if absf(x - roundf(x)) < 0.01:
		var i := clampi(int(floor(z)), 0, 5); return [int(roundf(x)) + i * 7, int(roundf(x)) + (i + 1) * 7]
	var k := clampi(int(floor(x)), 0, 5); return [k + int(roundf(z)) * 7, k + 1 + int(roundf(z)) * 7]
