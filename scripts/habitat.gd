class_name Habitat
extends Node3D
## Das Wohnmodul, Ziel der Demo: liegt zuerst als Paket da, bläst sich auf und lässt sich dann betreten.
## Außen und innen baut tools/blender/habitat.py. Die Sonne ist für genau diesen Standort eingebacken.

## Standort (x, z), wie SITE in tools/blender/habitat.py. Die Tür zeigt zur Kapsel.
const SITE := Vector2(40.0, 5.0)
const FLOOR := 0.30
const INFLATE_TIME := 6.15  # dann kommt der Schlag im Ton inflate
const WINDOW := deg_to_rad(30.0)

const HULL := preload("res://models/habitat.glb")
const INSIDE := preload("res://models/habitat_interior.glb")
const TEXTURES := {
	"color_map": preload("res://models/habitat_color.png"), "normal_map": preload("res://models/habitat_normal.png"),
	"orm_map": preload("res://models/habitat_orm.png"),
}
## Zylinder [Radius, Höhe, Mitte] und Kästen [Größe, Mitte], die einen aufhalten.
const CYLINDERS := [[3.4, 3.6, Vector3(0, 1.8, 0)], [3.9, 0.45, Vector3(0, 0.2, 0)]]
const BOXES := [[Vector3(1.75, 3.0, 2.2), Vector3(0, 1.35, -3.5)], [Vector3(1.25, 0.2, 0.6), Vector3(0, 0.07, -4.85)],
		[Vector3(0.65, 1.15, 1.15), Vector3(3.98, 0.55, 0)]]

@export var terrain: Terrain

var room := Room.new()
var door_outside := Interactable.create("Eintreten", 2.2)
var door_inside := Interactable.create("Hinausgehen", 1.9)
var bed := Interactable.create("Schlafen", 1.7)
var is_built := false

var _hull: MeshInstance3D
var _hull_material := ShaderMaterial.new()
var _room_material := ShaderMaterial.new()
var _night_material := ShaderMaterial.new()
var _colliders: Array[CollisionShape3D] = []
var _shadow: GroundShadow


func _ready() -> void:
	rotation.y = atan2(SITE.x - Lander.SITE.x, SITE.y - Lander.SITE.y)
	position = Vector3(SITE.x, terrain.get_height(SITE.x, SITE.y), SITE.y)
	_add_hull()
	_add_room()
	_add_colliders()
	_shadow = GroundShadow.new(terrain, 3.6, 10.5, 512)
	add_child(_shadow)
	_shadow.visible = false
	door_outside.position = Vector3(0, 0, -5.3)
	door_inside.position = Vector3(0, FLOOR, -2.4)
	door_inside.needs_look = true
	bed.position = Vector3(-1.95, FLOOR, 0.3)
	bed.needs_look = true
	for thing: Interactable in [door_outside, door_inside, bed]:
		add_child(thing)


func get_shadow_materials() -> Array[ShaderMaterial]:
	return [_hull_material]


## Steht sofort fertig da, beim Laden eines Spielstands.
func build_at_once() -> void:
	is_built = true
	_hull.scale = Vector3.ONE
	_hull.visible = true
	_finish()


## Bläst sich auf und kehrt zurück, wenn es steht.
func inflate() -> void:
	_hull.visible = true
	Sound.play("inflate")
	var time := 0.0
	while time < INFLATE_TIME:
		await get_tree().process_frame
		time += get_process_delta_time()
		var t := minf(time / INFLATE_TIME, 1.0)
		var wide := lerpf(0.18, 1.0, smoothstep(0.0, 0.62, t))
		var high := lerpf(0.05, 1.0, pow(smoothstep(0.10, 1.0, t), 1.35))
		var flutter := sin(time * 11.0) * 0.022 * (1.0 - t)
		_hull.scale = Vector3(wide * (1.0 + flutter), high * (1.0 - flutter * 1.6), wide * (1.0 - flutter))
	is_built = true
	_finish()
	var swell := create_tween()
	swell.tween_property(_hull, "scale", Vector3(1.012, 1.03, 1.012), 0.12)
	swell.tween_property(_hull, "scale", Vector3.ONE, 0.5).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


func show_interior(inside: bool) -> void:
	_hull.visible = is_built and not inside
	_shadow.visible = is_built and not inside
	room.visible = inside
	door_inside.enabled = inside
	door_outside.enabled = is_built and not inside


func exit_position() -> Vector3:
	var spot := to_global(Vector3(0, 0, -7.2))
	spot.y = terrain.get_height(spot.x, spot.z) + 0.1
	return spot


## 0 = Tag, 1 = Nacht. Gilt nur innen.
func set_night(share: float) -> void:
	_room_material.set_shader_parameter("night", share)
	_night_material.set_shader_parameter("night", smoothstep(0.0, 0.7, share))
	room.get_node("Night").visible = share > 0.0


## Kopf auf dem Kissen, Blick über das Fußende in den Raum.
func bed_view() -> Transform3D:
	return room.global_transform * Transform3D(Basis.IDENTITY, Vector3(-2.02, 0.92, -0.34)).looking_at(Vector3(-0.7, 1.12, 2.0))


func _finish() -> void:
	for collider in _colliders:
		collider.set_deferred("disabled", false)
	_shadow.visible = true
	_shadow.capture(position)
	door_outside.enabled = true


func _add_hull() -> void:
	var scene := HULL.instantiate()
	add_child(scene)
	_hull = scene.find_children("*", "MeshInstance3D", true, false)[0]
	_hull_material.shader = Prop.SHADER
	_hull_material.set_shader_parameter("info_map", Terrain.GROUND_INFO)
	_hull_material.set_shader_parameter("rock_shadow_map", Terrain.ROCK_SHADOWS)
	_hull_material.set_shader_parameter("to_sun", Sun.direction())
	_hull_material.set_shader_parameter("ground_height", position.y)
	for key: String in TEXTURES:
		_hull_material.set_shader_parameter(key, TEXTURES[key])
	_hull.material_override = _hull_material
	_hull.layers = GroundShadow.LAYER
	_hull.visible = false


func _add_room() -> void:
	room.position.y = FLOOR
	room.walk_radius = 1.45
	room.start = Vector3(0, 0, -1.2)
	room.start_turn = PI  # Blick in den Raum, nicht zur Tür
	add_child(room)
	var scene := INSIDE.instantiate()
	room.add_child(scene)
	_room_material.shader = preload("res://shaders/habitat_interior.gdshader")
	_room_material.set_shader_parameter("light_map", preload("res://models/habitat_interior_light.png"))
	_room_material.set_shader_parameter("night_map", preload("res://models/habitat_interior_night.png"))
	for mesh: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = _room_material
	_add_night()
	room.visible = false


## Gebogene Scheibe außen vor beiden Fenstern, nur nachts zu sehen.
func _add_night() -> void:
	const STEPS := 16
	const RADIUS := 3.7
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in STEPS + 1:
		var u := float(k) / STEPS
		var angle := lerpf(-WINDOW - 0.4, WINDOW + 0.4, u)
		for v in 2:
			tool.set_uv(Vector2(u, v))
			tool.add_vertex(Vector3(sin(angle) * RADIUS, lerpf(2.7, 0.4, v), -cos(angle) * RADIUS))
	for k in STEPS:
		for corner: int in [0, 1, 2, 2, 1, 3]:
			tool.add_index(k * 2 + corner)
	var pane := MeshInstance3D.new()
	pane.name = "Night"
	pane.mesh = tool.commit()
	_night_material.shader = preload("res://shaders/night_pane.gdshader")
	pane.material_override = _night_material
	pane.visible = false
	room.add_child(pane)


func _add_colliders() -> void:
	var body := StaticBody3D.new()
	add_child(body)
	for entry: Array in CYLINDERS:
		var shape := CylinderShape3D.new()
		shape.radius = entry[0]
		shape.height = entry[1]
		_add_collider(body, shape, entry[2])
	for entry: Array in BOXES:
		var shape := BoxShape3D.new()
		shape.size = entry[0]
		_add_collider(body, shape, entry[1])


func _add_collider(body: StaticBody3D, shape: Shape3D, at: Vector3) -> void:
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position = at
	collider.disabled = true
	body.add_child(collider)
	_colliders.append(collider)
