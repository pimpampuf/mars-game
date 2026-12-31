class_name CamWelt
extends RefCounted
# Eigene kleine Welt nur für die Kamera: die echten Netze von Häusern, Bäumen, Einrichtung und Wagen als Hindernisse.
# Sie liegt in einem eigenen Raum, der nie rechnet, sondern nur abgefragt wird. Schüsse, Bots und Figuren merken davon nichts.
const FEST := 1          # dahinter darf die Kamera nicht: Wände, Dächer, Markisen, Wagen
const DUENN := 2         # Laternen, Stämme, Bänke: nur hinein darf sie nicht, dahinter schon
const GLAS := 4          # Scheiben
const ALLES := 7
const NAH := 24.0        # so weit um den Blickpunkt werden Wagen mitgeführt
static var space: RID
static var shapes := {}          # Netz -> [[Form, Schicht, Dreiecke], ...]
static var info := {}            # Körper -> Dreiecke, für die Prüfung in tools/kameratest.gd
static var _built := false
var view: View
var movers: Array = []           # [Knoten, Körper, Fahrzeug oder -1]
var cars := {}                   # Fahrzeug -> [Schlüssel, [[Knoten, Körper]...], [Körper]]
var q := PhysicsShapeQueryParameters3D.new(); var ball := PhysicsServer3D.sphere_shape_create(); var st: PhysicsDirectSpaceState3D
var _r := -1.0

func drop() -> void:
	for e in movers: info.erase(e[1]); PhysicsServer3D.free_rid(e[1])
	for k in cars: _free_car(k)
	movers = []; cars = {}
func _free_car(k: int) -> void: for e in cars[k][1]: info.erase(e[1]); PhysicsServer3D.free_rid(e[1])
# beim Beenden des Spiels
func finish() -> void:
	drop(); PhysicsServer3D.free_rid(ball)
	for b in info: PhysicsServer3D.free_rid(b)
	for m in shapes: for f in shapes[m]: PhysicsServer3D.free_rid(f[0])
	if space.is_valid(): PhysicsServer3D.free_rid(space)
	info = {}; shapes = {}; space = RID(); _built = false
static func forms(m: Mesh, n: String) -> Array:
	if shapes.has(m): return shapes[m]
	var fest := PackedVector3Array(); var thin := PackedVector3Array(); var pane := PackedVector3Array()
	var low: bool = n in ["d_bench", "d_hedge", "d_fence", "d_trash", "d_hydrant", "i_crate", "i_lootbox", "v_moped"]; var post: bool = n in ["d_tree", "d_tree2", "d_palm", "d_umbrella"]
	for i in m.get_surface_count():
		var a := m.surface_get_arrays(i); var V: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var I: PackedInt32Array = a[Mesh.ARRAY_INDEX]; var mt := m.surface_get_material(i); var glass := mt != null and mt.resource_path.ends_with("glass.tres")
		for k in range(0, I.size(), 3):
			var t := PackedVector3Array([V[I[k]], V[I[k + 1]], V[I[k + 2]]])
			if glass: pane.append_array(t)
			elif low or n == "d_lamp" or (post and maxf(t[0].x * t[0].x + t[0].z * t[0].z, maxf(t[1].x * t[1].x + t[1].z * t[1].z, t[2].x * t[2].x + t[2].z * t[2].z)) < 0.2): thin.append_array(t)
			else: fest.append_array(t)
	var o := []; var part := {FEST: fest, DUENN: thin, GLAS: pane}
	for l in part:
		if part[l].is_empty(): continue
		var s := PhysicsServer3D.concave_polygon_shape_create(); PhysicsServer3D.shape_set_data(s, {"faces": part[l], "backface_collision": true}); o.append([s, l, part[l]])
	if n.begins_with("t_cone") or n.begins_with("u_") or n.ends_with("_wheel"):
		# Rundes und Kleines am Wagen: eine einfache Hülle reicht
		for x in o: PhysicsServer3D.free_rid(x[0])
		var V := {}; for v in fest: V[v.snapped(Vector3.ONE * 0.04)] = true
		var h := PhysicsServer3D.convex_polygon_shape_create(); PhysicsServer3D.shape_set_data(h, PackedVector3Array(V.keys())); o = [[h, FEST, PackedVector3Array()]]
	shapes[m] = o; return o
static func _body(f: Array, t: Transform3D) -> RID:
	var b := PhysicsServer3D.body_create(); PhysicsServer3D.body_set_mode(b, PhysicsServer3D.BODY_MODE_STATIC); PhysicsServer3D.body_add_shape(b, f[0]); PhysicsServer3D.body_set_collision_layer(b, f[1]); PhysicsServer3D.body_set_collision_mask(b, 0)
	PhysicsServer3D.body_set_state(b, PhysicsServer3D.BODY_STATE_TRANSFORM, t); PhysicsServer3D.body_set_space(b, space); info[b] = f[2]; return b
static func name_of(m: Mesh) -> String:
	var k = D._lib.find_key(m); return k if k != null else ""

func setup(v: View) -> void:
	drop(); view = v
	if not space.is_valid(): space = PhysicsServer3D.space_create()
	st = PhysicsServer3D.space_get_direct_state(space); q.shape_rid = ball; q.collide_with_areas = false
	if not _built:
		_built = true; var names := {}
		for k in D._lib: names[D._lib[k]] = k
		for m in v.city.get_children():
			if not m is MeshInstance3D or not names.has(m.mesh) or m == v.city.wheel or v.city.boxes.has(m) or m.position.length() > 400: continue
			for f in forms(m.mesh, names[m.mesh]): _body(f, m.transform)
		for k in D._lib: if (k[0] == "v" or k.left(2) in ["t_", "u_"]) and k != "t_steer": forms(D._lib[k], k)
	for n in [v.city.wheel] + v.city.boxes: for f in forms(n.mesh, name_of(n.mesh)): movers.append([n, _body(f, n.transform)])
	for g in v.city.gates: for n in g.get_children(): for f in forms(n.mesh, "x_cube"): movers.append([n, _body(f, n.global_transform)])
# Bewegliches in der Nähe an die Stelle rücken, an der es gerade gezeichnet wird
func sync(p: Vector3) -> void:
	for e in movers: if e[0].global_position.distance_squared_to(p) < 900: _move(e[0], e[1])
	for w in view.vv:
		var id: int = w.v.id
		if w.global_position.distance_squared_to(p) > NAH * NAH or not w.visible:
			if cars.has(id): _free_car(id); cars.erase(id)
			continue
		var key := "%d%s%s" % [w.parts.size(), w.fam, w.cone != null and is_instance_valid(w.cone)]
		if not cars.has(id) or cars[id][0] != key:
			if cars.has(id): _free_car(id)
			var l: Array = []
			for n in w.find_children("*", "MeshInstance3D", true, false):
				if n.is_queued_for_deletion() or n.get_parent() == w.store or n == w.steer: continue
				for f in forms(n.mesh, name_of(n.mesh)): l.append([n, _body(f, n.global_transform)])
			cars[id] = [key, l, l.map(func(x): return x[1])]
		for e in cars[id][1]: if is_instance_valid(e[0]): _move(e[0], e[1])
func _move(n: Node3D, b: RID) -> void:
	PhysicsServer3D.body_set_state(b, PhysicsServer3D.BODY_STATE_TRANSFORM, n.global_transform if n.is_visible_in_tree() else Transform3D(Basis.IDENTITY, Vector3(0, -500, 0)))
func deko(id: int) -> Array:
	if not cars.has(id): return []
	return cars[id][1].filter(func(e): return is_instance_valid(e[0]) and (name_of(e[0].mesh).begins_with("t_cone") or name_of(e[0].mesh).begins_with("u_"))).map(func(e): return e[1])
func bodies(id: int) -> Array: return cars[id][2] if cars.has(id) else []

func free_at(p: Vector3, r: float, mask := ALLES) -> bool:
	if r != _r: _r = r; PhysicsServer3D.shape_set_data(ball, r)
	q.transform.origin = p; q.collision_mask = mask; q.motion = Vector3.ZERO; return st.intersect_shape(q, 1).is_empty()
# Wie weit kommt eine Kugel von o in Richtung dir? Steckt der Anfang schon fest, wird sie kleiner.
func sweep(o: Vector3, dir: Vector3, d: float, r := 0.22, mask := FEST | GLAS) -> float:
	if d < 0.001: return 0.0
	for k: float in [1.0, 0.6, 0.3, 0.12]:
		if not free_at(o, r * k, mask): continue
		# In Schritten, die kürzer sind als die Kugel dick: viel billiger als ein langer Wurf durch dichte Netze
		var good := 0.0; var rk := r * k; var n := ceili(d / maxf(rk * 1.15, 0.05)); var bad := -1.0
		for i in range(1, n + 1):
			var t := d * i / n
			if free_at(o + dir * t, rk, mask): good = t
			else: bad = t; break
		if bad < 0.0: return d
		for i in 4:
			var t := (good + bad) * 0.5
			if free_at(o + dir * t, rk, mask): good = t
			else: bad = t
		return maxf(0.0, good - r * (1.0 - k))
	return 0.0
