extends SceneTree
## Berechnet das Gelände vor und speichert es unter res://terrain/.
## Aufruf: godot --headless --path . -s tools/bake_terrain.gd
## Danach einmal: godot --headless --path . --import

const SEED := 4711
const INNER_SIZE := 1024.0
const INNER_SPACING := 1.0
const INNER_CHUNK := 64.0
# Grobes Umland, damit man am Horizont keine Kartenkante sieht.
const OUTER_SIZE := 5120.0
const OUTER_NORMAL_SPACING := 8.0
const OUTER_SPACING := 32.0
const OUTER_CHUNK := 1024.0
# Auf diesem Streifen geht die Karte in das grobe Umland über.
const EDGE_BLEND := 60.0
const DETAIL_SIZE := 512
const DETAIL_METERS := 4.0

var _warp := _noise(1, 1.0 / 260.0, 2)
var _hills := _noise(2, 1.0 / 420.0, 4)
var _ridges := _noise(3, 1.0 / 190.0, 2)
var _ridge_mask := _noise(4, 1.0 / 300.0, 1)
var _small := _noise(5, 1.0 / 38.0, 3)
var _micro := _noise(6, 1.0 / 9.0, 2)
var _mountains := _noise(7, 1.0 / 1300.0, 3)
var _tone := _noise(8, 1.0 / 140.0, 4)
var _rim := _noise(9, 0.9, 2)
var _craters: Array[Vector3] = []  # x, z, Radius


func _init() -> void:
	_place_craters()

	var outer := _bake_grid(OUTER_SIZE, OUTER_NORMAL_SPACING)
	var outer_coarse := _thin_out(outer[0], int(OUTER_SPACING / OUTER_NORMAL_SPACING))
	var outer_shadow := _shadow_heights(outer[0], OUTER_NORMAL_SPACING, PackedFloat32Array())
	var outer_surface := _make_surface(outer[0], outer[1], outer_shadow, OUTER_NORMAL_SPACING)
	_save_png(outer_surface, "res://terrain/outer_surface.png")
	_save_data(outer_coarse, OUTER_SPACING, OUTER_CHUNK, "res://terrain/outer.res")

	var inner := _bake_grid(INNER_SIZE, INNER_SPACING)
	_blend_edge(inner[0], outer_coarse)
	_level_landing_site(inner[0], inner[1])
	_save_data(inner[0], INNER_SPACING, INNER_CHUNK, "res://terrain/inner.res")
	var inner_shadow := _shadow_heights(inner[0], INNER_SPACING, outer_shadow)
	var inner_surface := _make_surface(inner[0], inner[1], inner_shadow, INNER_SPACING)
	_blend_surface_edge(inner_surface, outer_surface)
	_save_png(inner_surface, "res://terrain/inner_surface.png")

	preload("res://tools/bake_rocks.gd").new().bake(inner[0], _craters, SEED)
	_save_detail("res://terrain/detail.png")
	print("BAKE_OK craters=", _craters.size())
	quit()


func _noise(offset: int, frequency: float, octaves: int) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.seed = SEED + offset
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = frequency
	n.fractal_type = FastNoiseLite.FRACTAL_FBM
	n.fractal_octaves = octaves
	return n


func _place_craters() -> void:
	# Große Krater von Hand gesetzt, damit sie als Landmarken taugen.
	_craters = [
		Vector3(265, -190, 115), Vector3(-310, -270, 78),
		Vector3(335, 300, 62), Vector3(-215, 255, 54),
	]
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	_scatter(rng, 40, 60.0, 240.0, OUTER_SIZE * 0.5, INNER_SIZE * 0.5)
	_scatter(rng, 16, 14.0, 32.0, INNER_SIZE * 0.5, 0.0)
	_scatter(rng, 110, 3.5, 11.0, INNER_SIZE * 0.5, 0.0)


func _scatter(rng: RandomNumberGenerator, count: int, r_min: float, r_max: float,
		extent: float, keep_out: float) -> void:
	var placed := 0
	for attempt in count * 50:
		if placed == count:
			return
		# Kleine Krater sind häufiger als große.
		var radius := lerpf(r_min, r_max, pow(rng.randf(), 2.2))
		var pos := Vector2(rng.randf_range(-extent, extent), rng.randf_range(-extent, extent))
		if keep_out > 0.0 and maxf(absf(pos.x), absf(pos.y)) < keep_out + radius * 2.5:
			continue
		if pos.length() < 45.0 + radius * 2.4:  # Landeplatz in der Mitte bleibt frei
			continue
		var free := true
		for c in _craters:
			var gap := pos.distance_to(Vector2(c.x, c.y))
			# Nicht auf den Rand eines anderen Kraters setzen, mitten hinein ist erlaubt.
			if gap > c.z * 0.65 - radius and gap < c.z * 1.25 + radius:
				free = false
				break
		if free:
			_craters.append(Vector3(pos.x, pos.y, radius))
			placed += 1


func _base_height(x: float, z: float) -> float:
	var dist := sqrt(x * x + z * z)
	var wx := x + _warp.get_noise_2d(x, z) * 45.0
	var wz := z + _warp.get_noise_2d(x + 900.0, z - 700.0) * 45.0
	var small := _small.get_noise_2d(x, z) * 1.6
	var ridge := 1.0 - absf(_ridges.get_noise_2d(wx, wz))
	var h := _hills.get_noise_2d(wx, wz) * 42.0
	h += ridge * ridge * 9.0 * smoothstep(-0.1, 0.5, _ridge_mask.get_noise_2d(x, z))
	h = lerpf(0.0, h, smoothstep(30.0, 190.0, dist))
	h += small * lerpf(0.25, 1.0, smoothstep(20.0, 90.0, dist))
	h += _micro.get_noise_2d(x, z) * 0.14
	var far := smoothstep(620.0, 2300.0, dist)
	if far > 0.0:
		var m := 1.0 - absf(_mountains.get_noise_2d(x, z))
		h += far * m * m * 230.0
	return h


## Liefert [Höhen, Farbton] als Felder über das ganze Raster.
func _bake_grid(size: float, spacing: float) -> Array:
	var n := int(size / spacing) + 1
	var half := size * 0.5
	var h := PackedFloat32Array()
	var tone := PackedFloat32Array()
	h.resize(n * n)
	tone.resize(n * n)
	for j in n:
		var z := j * spacing - half
		for i in n:
			var x := i * spacing - half
			h[j * n + i] = _base_height(x, z)
			tone[j * n + i] = 0.5 + _tone.get_noise_2d(x, z) * 0.55
	for c in _craters:
		if c.z > spacing * 2.0:
			_stamp_crater(h, tone, n, spacing, half, c)
	return [h, tone]


func _stamp_crater(h: PackedFloat32Array, tone: PackedFloat32Array, n: int,
		spacing: float, half: float, c: Vector3) -> void:
	var radius := c.z
	var reach := radius * 2.4
	var big := smoothstep(12.0, 70.0, radius)
	var depth := radius * lerpf(0.27, 0.2, big)
	var rim := radius * lerpf(0.07, 0.055, big)
	var flat_floor := lerpf(0.0, 0.38, big)
	# Aktuelle Höhe nehmen, damit ein Krater im Krater auf dessen Boden sitzt.
	var center := _base_height(c.x, c.y)
	if maxf(absf(c.x), absf(c.y)) < half:
		center = h[roundi((c.y + half) / spacing) * n + roundi((c.x + half) / spacing)]
	var i0 := maxi(0, ceili((c.x - reach + half) / spacing))
	var i1 := mini(n - 1, floori((c.x + reach + half) / spacing))
	var j0 := maxi(0, ceili((c.y - reach + half) / spacing))
	var j1 := mini(n - 1, floori((c.y + reach + half) / spacing))
	for j in range(j0, j1 + 1):
		for i in range(i0, i1 + 1):
			var dx := i * spacing - half - c.x
			var dz := j * spacing - half - c.y
			var r := sqrt(dx * dx + dz * dz)
			var dir := Vector2(dx, dz) / maxf(r, 0.001)
			# Rand leicht unrund, sonst sieht es nach Zirkel aus.
			var d := r / (radius * (1.0 + 0.13 * _rim.get_noise_3d(dir.x, dir.y, radius)))
			if d >= 2.4:
				continue
			var shape: float
			if d < 1.0:
				var t := clampf((d - flat_floor) / (1.0 - flat_floor), 0.0, 1.0)
				shape = lerpf(-depth, rim, t * t * (1.35 - 0.35 * t))
			else:
				shape = rim * pow(d, -3.5) * (1.0 - smoothstep(1.6, 2.4, d))
			var k := j * n + i
			h[k] = lerpf(h[k], center, 0.7 * (1.0 - smoothstep(0.7, 1.7, d))) + shape
			var ejecta := smoothstep(0.75, 1.0, d) * (1.0 - smoothstep(1.0, 2.2, d))
			tone[k] += 0.16 * ejecta - 0.2 * (1.0 - smoothstep(0.2, 0.8, d))


## Ebener Boden unter dem Landemodul, vom Triebwerk dunkel freigeblasen.
func _level_landing_site(h: PackedFloat32Array, tone: PackedFloat32Array) -> void:
	var n := roundi(sqrt(h.size()))
	var ci := roundi(Lander.SITE.x + INNER_SIZE * 0.5)
	var cj := roundi(Lander.SITE.y + INNER_SIZE * 0.5)
	var level := h[cj * n + ci]
	for j in range(cj - 14, cj + 15):
		for i in range(ci - 14, ci + 15):
			var offset := Vector2(i - INNER_SIZE * 0.5, j - INNER_SIZE * 0.5) - Lander.SITE
			var d := offset.length()
			var k := j * n + i
			h[k] = lerpf(level, h[k], smoothstep(5.0, 11.0, d))
			var streaks := 0.75 + 0.25 * _rim.get_noise_2d(offset.angle() * 6.0, 0.0)
			tone[k] -= 0.34 * streaks * (1.0 - smoothstep(1.5, 10.0, d))


## Zieht den Kartenrand auf die Höhe des Umlands, sonst entsteht dort eine Stufe.
func _blend_edge(h: PackedFloat32Array, outer: PackedFloat32Array) -> void:
	var n := roundi(sqrt(h.size()))
	var m := roundi(sqrt(outer.size()))
	for j in n:
		for i in n:
			var edge := mini(mini(i, j), mini(n - 1 - i, n - 1 - j)) * INNER_SPACING
			if edge >= EDGE_BLEND:
				continue
			var fx := (i * INNER_SPACING + (OUTER_SIZE - INNER_SIZE) * 0.5) / OUTER_SPACING
			var fz := (j * INNER_SPACING + (OUTER_SIZE - INNER_SIZE) * 0.5) / OUTER_SPACING
			var a := int(fx)
			var b := int(fz)
			var top := lerpf(outer[b * m + a], outer[b * m + a + 1], fx - a)
			var bottom := lerpf(outer[(b + 1) * m + a], outer[(b + 1) * m + a + 1], fx - a)
			h[j * n + i] = lerpf(lerpf(top, bottom, fz - b), h[j * n + i],
					smoothstep(0.0, EDGE_BLEND, edge))


func _thin_out(h: PackedFloat32Array, step: int) -> PackedFloat32Array:
	var n := roundi(sqrt(h.size()))
	var m := (n - 1) / step + 1
	var out := PackedFloat32Array()
	out.resize(m * m)
	for j in m:
		for i in m:
			out[j * m + i] = h[j * step * n + i * step]
	return out


func _save_data(h: PackedFloat32Array, spacing: float, chunk: float, path: String) -> void:
	var n := roundi(sqrt(h.size()))
	for k in h.size():
		h[k] = snappedf(h[k], 1.0 / 256.0)  # lässt sich viel besser komprimieren
	var cells := int(chunk / spacing)
	var chunks := (n - 1) / cells
	var bounds := PackedVector2Array()
	for cj in chunks:
		for ci in chunks:
			var lo := INF
			var hi := -INF
			for j in range(cj * cells, (cj + 1) * cells + 1):
				for i in range(ci * cells, (ci + 1) * cells + 1):
					lo = minf(lo, h[j * n + i])
					hi = maxf(hi, h[j * n + i])
			bounds.append(Vector2(lo, hi))
	var data := TerrainData.new()
	data.heights = Image.create_from_data(n, n, false, Image.FORMAT_RF, h.to_byte_array())
	data.spacing = spacing
	data.chunk_size = chunk
	data.chunk_bounds = bounds
	var err := ResourceSaver.save(data, path, ResourceSaver.FLAG_COMPRESS)
	assert(err == OK)
	print(path, " ", n, "x", n)


## Bis zu welcher Höhe an jedem Punkt Schatten liegt. Läuft Reihe für Reihe von der
## Sonne weg und reicht die Schattengrenze weiter, die dabei mit dem Sonnenwinkel sinkt.
## `around` sind die Schattenhöhen des Umlands für Punkte am Kartenrand.
func _shadow_heights(h: PackedFloat32Array, spacing: float,
		around: PackedFloat32Array) -> PackedFloat32Array:
	var n := roundi(sqrt(h.size()))
	var sun := Sun.direction()
	var along_z := absf(sun.z) >= absf(sun.x)
	var main := sun.z if along_z else sun.x
	var side := sun.x if along_z else sun.z
	var forward := 1 if main > 0.0 else -1
	var shift := side / absf(main)
	var drop := spacing * sun.y / absf(main)
	var out := PackedFloat32Array()
	out.resize(n * n)
	for step in n:
		var a := n - 1 - step if forward > 0 else step
		for b in n:
			var pa := a + forward
			var pb := b + shift
			var above := -1000.0
			if pa >= 0 and pa < n and pb >= 0.0 and pb < n - 1:
				var b0 := int(pb)
				var k0 := pa * n + b0 if along_z else b0 * n + pa
				var k1 := k0 + (1 if along_z else n)
				above = lerpf(maxf(out[k0], h[k0]), maxf(out[k1], h[k1]), pb - b0) - drop
			elif not around.is_empty():
				var x := (b if along_z else a) * spacing - INNER_SIZE * 0.5
				var z := (a if along_z else b) * spacing - INNER_SIZE * 0.5
				var m := roundi(sqrt(around.size()))
				var i := roundi((x + OUTER_SIZE * 0.5) / OUTER_NORMAL_SPACING)
				var j := roundi((z + OUTER_SIZE * 0.5) / OUTER_NORMAL_SPACING)
				above = around[j * m + i]
			out[a * n + b if along_z else b * n + a] = above
	return out


## Rot/Grün: Normale (x, z), Blau: Farbton, Alpha: 1 = Sonne, 0 = Schatten.
func _make_surface(h: PackedFloat32Array, tone: PackedFloat32Array,
		shadow: PackedFloat32Array, spacing: float) -> Image:
	var n := roundi(sqrt(h.size()))
	var bytes := PackedByteArray()
	bytes.resize(n * n * 4)
	var softness := 0.45 * sqrt(spacing)
	var wide := maxi(1, int(3.0 / spacing))
	for j in n:
		for i in n:
			var k := j * n + i
			var il := maxi(i - 1, 0)
			var ir := mini(i + 1, n - 1)
			var jl := maxi(j - 1, 0)
			var jr := mini(j + 1, n - 1)
			var normal := Vector3(
				-(h[j * n + ir] - h[j * n + il]) / ((ir - il) * spacing), 1.0,
				-(h[jr * n + i] - h[jl * n + i]) / ((jr - jl) * spacing)).normalized()
			# Kuppen heller, Mulden dunkler.
			var around := (h[j * n + maxi(i - wide, 0)] + h[j * n + mini(i + wide, n - 1)]
					+ h[maxi(j - wide, 0) * n + i] + h[mini(j + wide, n - 1) * n + i]) * 0.25
			var cavity := clampf((h[k] - around) / (wide * spacing) * 1.2, -0.25, 0.25)
			bytes[k * 4] = roundi((normal.x * 0.5 + 0.5) * 255.0)
			bytes[k * 4 + 1] = roundi((normal.z * 0.5 + 0.5) * 255.0)
			bytes[k * 4 + 2] = roundi(clampf(tone[k] + cavity, 0.0, 1.0) * 255.0)
			bytes[k * 4 + 3] = roundi((1.0 - smoothstep(-softness, softness, shadow[k] - h[k])) * 255.0)
	return Image.create_from_data(n, n, false, Image.FORMAT_RGBA8, bytes)


## Gleicht Licht und Farbe am Kartenrand an das Umland an.
func _blend_surface_edge(inner: Image, outer: Image) -> void:
	var n := inner.get_width()
	var offset := (OUTER_SIZE - INNER_SIZE) * 0.5
	for j in n:
		for i in n:
			var edge := mini(mini(i, j), mini(n - 1 - i, n - 1 - j)) * INNER_SPACING
			if edge >= EDGE_BLEND:
				continue
			var fx := (i * INNER_SPACING + offset) / OUTER_NORMAL_SPACING
			var fz := (j * INNER_SPACING + offset) / OUTER_NORMAL_SPACING
			var a := int(fx)
			var b := int(fz)
			var top := outer.get_pixel(a, b).lerp(outer.get_pixel(a + 1, b), fx - a)
			var bottom := outer.get_pixel(a, b + 1).lerp(outer.get_pixel(a + 1, b + 1), fx - a)
			inner.set_pixel(i, j, top.lerp(bottom, fz - b).lerp(inner.get_pixel(i, j),
					smoothstep(0.0, EDGE_BLEND, edge)))


func _save_png(image: Image, path: String) -> void:
	var err := image.save_png(path)
	assert(err == OK)


## Kachelbare Nahstruktur. Rot/Grün: Normale (x, z), Blau: Helligkeit.
func _save_detail(path: String) -> void:
	var n := DETAIL_SIZE
	var grain := _noise(20, 0.09, 3).get_seamless_image(n, n)
	var lumps := _noise(21, 0.018, 3).get_seamless_image(n, n)
	var h := PackedFloat32Array()
	h.resize(n * n)
	for j in n:
		for i in n:
			var g := grain.get_pixel(i, j).r
			var l := lumps.get_pixel(i, j).r
			# Windrippel, durch die Klumpen verbogen; 9 Wellen pro Kachel.
			var ripple := sin(TAU * 9.0 * j / n + l * 9.0) * 0.5 + 0.5
			# Kleine Steinchen: nur die Spitzen des feinen Rauschens.
			var pebbles := smoothstep(0.72, 0.85, g)
			h[j * n + i] = g * 0.012 + l * 0.05 + ripple * 0.016 + pebbles * 0.02
	var texel := DETAIL_METERS / n
	var bytes := PackedByteArray()
	bytes.resize(n * n * 3)
	for j in n:
		for i in n:
			var dx := h[j * n + (i + 1) % n] - h[j * n + (i + n - 1) % n]
			var dz := h[((j + 1) % n) * n + i] - h[((j + n - 1) % n) * n + i]
			var normal := Vector3(-dx / (2.0 * texel), 1.0, -dz / (2.0 * texel)).normalized()
			var light := 0.5 + (grain.get_pixel(i, j).r - 0.5) * 0.5 + (h[j * n + i] - 0.045) * 4.0
			var k := (j * n + i) * 3
			bytes[k] = roundi((normal.x * 0.5 + 0.5) * 255.0)
			bytes[k + 1] = roundi((normal.z * 0.5 + 0.5) * 255.0)
			bytes[k + 2] = roundi(clampf(light, 0.0, 1.0) * 255.0)
	_save_png(Image.create_from_data(n, n, false, Image.FORMAT_RGB8, bytes), path)
