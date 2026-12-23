extends RefCounted
## Verteilt Felsen auf dem Gelände und berechnet ihre Schatten.
## Wird von tools/bake_terrain.gd aufgerufen.

const MAP := 1024.0
const EDGE := 505.0
const SHADOW_SIZE := 4096
const VARIANTS := 5

const COUNT: Array[int] = [26000, 4200, 260]
const RADIUS_MIN: Array[float] = [0.06, 0.22, 0.75]
const RADIUS_MAX: Array[float] = [0.24, 0.75, 2.6]
const CELL: Array[float] = [64.0, 128.0, 256.0]
## Formen pro Kartenquadrat. Weniger Formen heißt weniger Zeichenaufrufe.
const VARIANTS_PER_CELL: Array[int] = [2, 3, 5]
## So viel Platz bleibt um das Landemodul und um den Startpunkt frei.
const CLEAR_LANDER: Array[float] = [6.0, 13.0, 34.0]
const CLEAR_START: Array[float] = [2.0, 6.0, 25.0]

var _h: PackedFloat32Array
var _n: int
var _rng := RandomNumberGenerator.new()
var _shadow := PackedByteArray()


func bake(heights: PackedFloat32Array, craters: Array[Vector3], seed_value: int) -> void:
	_h = heights
	_n = roundi(sqrt(heights.size()))
	_rng.seed = seed_value
	_shadow.resize(SHADOW_SIZE * SHADOW_SIZE)
	_shadow.fill(255)

	var field := RockField.new()
	for v in VARIANTS:
		field.meshes.append(_make_mesh(seed_value + v))
	var placed_large: Array[Vector3] = []
	for size in [RockField.Size.LARGE, RockField.Size.MEDIUM, RockField.Size.SMALL]:
		_scatter(field, size, craters, placed_large)
	var err := ResourceSaver.save(field, "res://terrain/rocks.res", ResourceSaver.FLAG_COMPRESS)
	assert(err == OK)
	err = Image.create_from_data(SHADOW_SIZE, SHADOW_SIZE, false, Image.FORMAT_L8,
			_shadow).save_png("res://terrain/rock_shadows.png")
	assert(err == OK)
	print("rocks: ", field.group_mesh.size(), " Gruppen")


func _scatter(field: RockField, size: int, craters: Array[Vector3], large: Array[Vector3]) -> void:
	var cluster := FastNoiseLite.new()
	cluster.seed = _rng.seed + size
	cluster.frequency = 1.0 / 70.0
	cluster.fractal_octaves = 3
	var big_craters := craters.filter(func(c: Vector3) -> bool:
		return c.z > 8.0 and maxf(absf(c.x), absf(c.y)) < 700.0)
	var groups := {}
	var placed := 0
	while placed < COUNT[size]:
		var x := _rng.randf_range(-EDGE, EDGE)
		var z := _rng.randf_range(-EDGE, EDGE)
		var lump := maxf(cluster.get_noise_2d(x, z) + 0.1, 0.0)
		var chance := 0.1 + lump * lump * 2.2
		for c: Vector3 in big_craters:
			# Auswurf: auf und um Kraterränder liegt am meisten Geröll.
			var d := Vector2(x - c.x, z - c.y).length() / c.z
			if d < 2.2:
				chance += 0.55 * smoothstep(0.75, 1.0, d) * (1.0 - smoothstep(1.05, 2.2, d))
		if _rng.randf() > chance:
			continue
		if Vector2(x, z).distance_to(Lander.SITE) < CLEAR_LANDER[size]:
			continue
		if Vector2(x, z).length() < CLEAR_START[size]:
			continue
		var normal := _normal(x, z)
		if size != RockField.Size.SMALL and normal.y < 0.8:
			continue  # an Steilhängen wären sie längst hinuntergerollt

		var r := lerpf(RADIUS_MIN[size], RADIUS_MAX[size], pow(_rng.randf(), 2.6))
		if size == RockField.Size.LARGE:
			var blocked := large.any(func(o: Vector3) -> bool:
				return Vector2(x - o.x, z - o.y).length() < (r + o.z) * 1.3)
			if blocked:
				continue
			large.append(Vector3(x, z, r))

		var stretch := Vector3(_rng.randf_range(0.85, 1.25), _rng.randf_range(0.62, 1.0),
				_rng.randf_range(0.8, 1.15)) * r
		var up := Vector3.UP.lerp(normal, 0.6).normalized()
		var tilt := Quaternion(Vector3.UP, up)
		tilt *= Quaternion(Vector3.UP, _rng.randf() * TAU)
		tilt *= Quaternion(Vector3.RIGHT, _rng.randf_range(-0.25, 0.25))
		var basis := Basis(tilt) * Basis.from_scale(stretch)
		var pos := Vector3(x, _height(x, z) + stretch.y * _rng.randf_range(0.2, 0.5), z)

		var cell := Vector2i(((Vector2(x, z) + Vector2.ONE * MAP * 0.5) / CELL[size]).floor())
		var variant := (_rng.randi() % VARIANTS_PER_CELL[size] + cell.x * 3 + cell.y * 7) % VARIANTS
		var key := Vector3i(cell.x, cell.y, variant)
		if not groups.has(key):
			groups[key] = []
		groups[key].append(Transform3D(basis, pos))
		if stretch.y > 0.12:
			_cast_shadow(basis, pos, r)
		placed += 1

	for key: Vector3i in groups:
		var buffer := PackedFloat32Array()
		var bounds := AABB(groups[key][0].origin, Vector3.ZERO)
		for t: Transform3D in groups[key]:
			var b := t.basis
			buffer.append_array([b.x.x, b.y.x, b.z.x, t.origin.x, b.x.y, b.y.y, b.z.y, t.origin.y,
					b.x.z, b.y.z, b.z.z, t.origin.z])
			var reach := maxf(b.x.length(), b.z.length())
			bounds = bounds.merge(AABB(t.origin - Vector3.ONE * reach, Vector3.ONE * reach * 2.0))
		field.group_mesh.append(key.z)
		field.group_size.append(size)
		field.group_bounds.append(bounds)
		field.group_buffer.append(buffer)


## Trägt den Schatten eines Felsens in die Schattenkarte ein. Der Fels zählt dabei als
## Ellipsoid; für jeden Bodenpunkt wird geprüft, wie knapp der Sonnenstrahl vorbeigeht.
func _cast_shadow(basis: Basis, pos: Vector3, r: float) -> void:
	var sun := Sun.direction()
	var inverse := basis.inverse()
	var local_sun := inverse * sun
	var length := (basis.y.length() * 1.6 + 0.1) / sun.y * 1.35
	var tip := pos - Vector3(sun.x, 0.0, sun.z).normalized() * length
	var margin := r * 1.4 + 0.3
	var texel := MAP / SHADOW_SIZE
	var i0 := maxi(0, int((minf(pos.x, tip.x) - margin + MAP * 0.5) / texel))
	var i1 := mini(SHADOW_SIZE - 1, int((maxf(pos.x, tip.x) + margin + MAP * 0.5) / texel))
	var j0 := maxi(0, int((minf(pos.z, tip.z) - margin + MAP * 0.5) / texel))
	var j1 := mini(SHADOW_SIZE - 1, int((maxf(pos.z, tip.z) + margin + MAP * 0.5) / texel))
	var side := Vector2(sun.z, -sun.x).normalized()
	# Mindestens gut ein Bildpunkt Übergang, sonst werden die Ränder pixelig.
	var edge := clampf(texel * 0.8 / r, 0.12, 0.6)
	for j in range(j0, j1 + 1):
		var z := (j + 0.5) * texel - MAP * 0.5
		for i in range(i0, i1 + 1):
			var x := (i + 0.5) * texel - MAP * 0.5
			if absf(Vector2(x - pos.x, z - pos.z).dot(side)) > margin:
				continue
			var o := inverse * (Vector3(x, _height(x, z), z) - pos)
			var t := -o.dot(local_sun) / local_sun.length_squared()
			var miss := (o + local_sun * maxf(t, 0.0)).length()
			var light := smoothstep(0.88 - edge, 0.88 + edge, miss)
			var k := j * SHADOW_SIZE + i
			_shadow[k] = mini(_shadow[k], roundi(light * 255.0))


func _height(x: float, z: float) -> float:
	var fx := clampf(x + MAP * 0.5, 0.0, _n - 1.001)
	var fz := clampf(z + MAP * 0.5, 0.0, _n - 1.001)
	var k := int(fz) * _n + int(fx)
	fx -= int(fx)
	fz -= int(fz)
	return lerpf(lerpf(_h[k], _h[k + 1], fx), lerpf(_h[k + _n], _h[k + _n + 1], fx), fz)


func _normal(x: float, z: float) -> Vector3:
	return Vector3(_height(x - 1.0, z) - _height(x + 1.0, z), 2.0,
			_height(x, z - 1.0) - _height(x, z + 1.0)).normalized()


## Kantiger Brocken: eine Kugel, von zufälligen Ebenen beschnitten und leicht verrauscht.
func _make_mesh(seed_value: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var planes: Array[Plane] = []
	for k in 13:
		var normal := Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized()
		planes.append(Plane(normal, rng.randf_range(0.62, 0.92)))
	var noise := FastNoiseLite.new()
	noise.seed = seed_value
	noise.frequency = 1.1
	noise.fractal_octaves = 3

	var sphere := _icosphere(3)
	var vertices: PackedVector3Array = sphere[0]
	var indices: PackedInt32Array = sphere[1]
	for k in vertices.size():
		var d := vertices[k]
		var radius := 1.0
		for plane in planes:
			var facing := d.dot(plane.normal)
			if facing > 0.05:
				radius = minf(radius, plane.d / facing)
		vertices[k] = d * radius * (1.0 + noise.get_noise_3dv(d * 1.4) * 0.16)

	var normals := PackedVector3Array()
	normals.resize(vertices.size())
	for k in range(0, indices.size(), 3):
		var a := vertices[indices[k]]
		var n := (vertices[indices[k + 2]] - a).cross(vertices[indices[k + 1]] - a)
		for m in 3:
			normals[indices[k + m]] += n
	for k in normals.size():
		normals[k] = normals[k].normalized()

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var importer := ImporterMesh.new()
	importer.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays)
	importer.generate_lods(60.0, 25.0, [])
	return importer.get_mesh()


func _icosphere(steps: int) -> Array:
	var t := (1.0 + sqrt(5.0)) / 2.0
	var vertices := PackedVector3Array()
	for v: Vector3 in [Vector3(-1, t, 0), Vector3(1, t, 0), Vector3(-1, -t, 0), Vector3(1, -t, 0),
			Vector3(0, -1, t), Vector3(0, 1, t), Vector3(0, -1, -t), Vector3(0, 1, -t),
			Vector3(t, 0, -1), Vector3(t, 0, 1), Vector3(-t, 0, -1), Vector3(-t, 0, 1)]:
		vertices.append(v.normalized())
	# Godot erwartet Dreiecke im Uhrzeigersinn.
	var indices := PackedInt32Array([0, 5, 11, 0, 1, 5, 0, 7, 1, 0, 10, 7, 0, 11, 10, 1, 9, 5, 5, 4, 11,
			11, 2, 10, 10, 6, 7, 7, 8, 1, 3, 4, 9, 3, 2, 4, 3, 6, 2, 3, 8, 6, 3, 9, 8, 4, 5, 9, 2, 11, 4,
			6, 10, 2, 8, 7, 6, 9, 1, 8])
	for step in steps:
		var middle := {}
		var finer := PackedInt32Array()
		for k in range(0, indices.size(), 3):
			var m: Array[int] = []
			for e in 3:
				var a := indices[k + e]
				var b := indices[k + (e + 1) % 3]
				var key := Vector2i(mini(a, b), maxi(a, b))
				if not middle.has(key):
					middle[key] = vertices.size()
					vertices.append((vertices[a] + vertices[b]).normalized())
				m.append(middle[key])
			finer.append_array([indices[k], m[0], m[2], indices[k + 1], m[1], m[0],
					indices[k + 2], m[2], m[1], m[0], m[1], m[2]])
		indices = finer
	return [vertices, indices]
