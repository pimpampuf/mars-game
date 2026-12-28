class_name Patch
extends MeshInstance3D
## Der Flicken für das Loch. Er steckt im Reparaturkasten, liegt in der Hand oder klebt auf dem Loch
## und gleitet dazwischen von selbst an seinen neuen Platz.

enum Place { CASE, HAND, HOLE }

const SHADER := preload("res://shaders/patch.gdshader")

const HALF := Vector2(0.305, 0.215)
const CORNER := 0.03
## So weit reicht das Gitter über den Flicken hinaus, dort quillt der Schaum.
const FOAM_RIM := 0.024
const THICKNESS := 0.006
## So schief klebt er auf dem Loch.
const TURN := 0.14
## Im Kasten ist er zusammengelegt und deshalb kleiner.
const FOLDED := 0.55
## Lage in der Hand, von der Kamera aus gemessen.
const HAND := Vector3(-0.03, -0.52, -0.72)
const HAND_TILT := Vector3(-0.62, -0.04, 0.05)
const MOVE_TIME := 0.4
## Danach zieht ihn der Unterdruck in das Loch.
const SAG_TIME := 0.35
## Danach quillt der Schaum, zuletzt springt die Leiste auf Grün. Passt zum Ton patch_seal.
const FOAM_TIME := 0.8
const TIGHT_TIME := 1.6

var place := Place.CASE

var _player: Player
var _time := 0.0
var _step := 0.0
## Lage, Biegung und Vordergrund, dazu dieselben Werte vor der letzten Bewegung.
var _bend := 0.0
var _front := 0.0
var _old_transform := Transform3D.IDENTITY
var _old_bend := 0.0
var _old_front := 0.0
var _material := ShaderMaterial.new()


func _init(player: Player) -> void:
	_player = player


func _ready() -> void:
	# Erst nach der Kamera bewegen, sonst zittert er in der Hand.
	process_priority = 1
	physics_interpolation_mode = PHYSICS_INTERPOLATION_MODE_OFF
	mesh = _build()
	_material.shader = SHADER
	_material.set_shader_parameter("color_map", preload("res://models/patch_color.png"))
	_material.set_shader_parameter("detail_map", preload("res://models/patch_normal.png"))
	_material.set_shader_parameter("hole_map", CapsuleInterior.HOLE_MAP)
	_material.set_shader_parameter("half_size", HALF)
	_material.set_shader_parameter("turn", TURN)
	_material.set_shader_parameter("wall_radius", CapsuleInterior.WALL_RADIUS - THICKNESS - 0.001)
	material_override = _material
	put(Place.CASE, true)


## Legt ihn an einen anderen Platz, auf Wunsch sofort statt mit Bewegung.
func put(where: Place, at_once := false) -> void:
	place = where
	_old_transform = global_transform
	_old_bend = _bend
	_old_front = _front
	_time = 10.0 if at_once else 0.0
	_update()
	set_process(true)


func is_moving() -> bool:
	return _time < TIGHT_TIME + 0.2


func _process(delta: float) -> void:
	_time += delta
	_step += _player.velocity.length() * delta * 3.2
	_update()
	if place != Place.HAND and not is_moving():
		set_process(false)


func _update() -> void:
	var share := smoothstep(0.0, MOVE_TIME, _time)
	global_transform = _old_transform.interpolate_with(_goal(), share) if share < 1.0 else _goal()
	_bend = lerpf(_old_bend, 1.0 if place == Place.HOLE else 0.0, share)
	_front = lerpf(_old_front, 1.0 if place == Place.HAND else 0.0, share)
	_material.set_shader_parameter("bend", _bend)
	_material.set_shader_parameter("front", _front)
	_material.set_shader_parameter("sag", smoothstep(MOVE_TIME, MOVE_TIME + SAG_TIME, _time) if place == Place.HOLE else 0.0)
	_material.set_shader_parameter("foam", smoothstep(MOVE_TIME, MOVE_TIME + FOAM_TIME, _time) if place == Place.HOLE else 0.0)
	_material.set_shader_parameter("tight", float(place == Place.HOLE and _time > TIGHT_TIME))


func _goal() -> Transform3D:
	var room: Node3D = get_parent()
	match place:
		Place.CASE:
			var spot := CapsuleInterior.at_wall(CapsuleInterior.CASE_ANGLE, CapsuleInterior.CASE_HEIGHT - 0.012,
					CapsuleInterior.WALL_RADIUS - 0.058)
			return room.global_transform * spot * Transform3D(Basis(Vector3.RIGHT, -0.06).scaled(Vector3.ONE * FOLDED), Vector3.ZERO)
		Place.HOLE:
			var spot := CapsuleInterior.at_wall(CapsuleInterior.HOLE_ANGLE, CapsuleInterior.HOLE_HEIGHT,
					CapsuleInterior.WALL_RADIUS - THICKNESS - 0.001)
			return room.global_transform * spot * Transform3D(Basis(Vector3.BACK, TURN), Vector3.ZERO)
	var sway := Vector3(sin(_step) * 0.010, absf(cos(_step)) * 0.012, 0.0)
	return _player.view() * Transform3D(Basis.from_euler(HAND_TILT), HAND + sway)


## Platte mit runden Ecken, fein unterteilt, damit sie sich biegen kann. Dazu die Kante nach hinten.
func _build() -> ArrayMesh:
	var columns := 40
	var reach := HALF + Vector2.ONE * FOAM_RIM
	var corner_size := CORNER + FOAM_RIM
	var rows := 28
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in columns + 1:
		var x := -reach.x * cos(PI * i / columns)  # an den Ecken enger
		var over := maxf(absf(x) - reach.x + corner_size, 0.0)
		var half := reach.y - corner_size + sqrt(maxf(corner_size * corner_size - over * over, 0.0))
		for j in rows + 3:  # erste und letzte Reihe sind die Kante
			var at_edge := j == 0 or j == rows + 2
			var y := half * (2.0 * clampi(j - 1, 0, rows) / rows - 1.0)
			tool.set_normal(Vector3.BACK)
			tool.set_tangent(Plane(1.0, 0.0, 0.0, 1.0))
			tool.add_vertex(Vector3(x, y, -THICKNESS if at_edge else 0.0))
	var width := rows + 3
	for i in columns:
		for j in rows + 2:
			var k := i * width + j
			for corner: int in [k, k + 1, k + width, k + 1, k + width + 1, k + width]:
				tool.add_index(corner)
	return tool.commit()
