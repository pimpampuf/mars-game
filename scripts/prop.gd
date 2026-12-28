class_name Prop
extends Node3D
## Ein Gegenstand aus models/props.glb auf dem Gelände: Fracht, Geräte, Wrackteile. Das Modell baut
## tools/blender/props.py, hier kommen Material, Kollision und Schatten dazu.

const SCENE := preload("res://models/props.glb")
const SHADER := preload("res://shaders/mars_model.gdshader")
const TEXTURES := {
	"color_map": preload("res://models/props_color.png"), "normal_map": preload("res://models/props_normal.png"),
	"orm_map": preload("res://models/props_orm.png"),
}
const GLOW := 1.5

static var _meshes: Dictionary[String, Mesh] = {}

var material: ShaderMaterial
var mesh: Mesh

var _terrain: Terrain
var _shape: MeshInstance3D
var _collider: CollisionShape3D
var _shadow: GroundShadow


## `solid`: hält einen auf. `shaded`: wirft einen Schatten auf den Boden.
func _init(terrain: Terrain, mesh_name: String, solid := true, shaded := true) -> void:
	_terrain = terrain
	mesh = get_mesh(mesh_name)
	material = make_material()
	_shape = MeshInstance3D.new()
	_shape.mesh = mesh
	_shape.material_override = material
	_shape.layers = GroundShadow.LAYER
	add_child(_shape)
	var box := mesh.get_aabb()
	if solid:
		var body := StaticBody3D.new()
		_collider = CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = box.size
		_collider.shape = shape
		_collider.position = box.get_center()
		body.add_child(_collider)
		add_child(body)
	if shaded:
		_shadow = GroundShadow.new(terrain, maxf(box.end.y, 0.2), box.size.length() * 1.15)
		add_child(_shadow)
	put_away()


static func get_mesh(mesh_name: String) -> Mesh:
	if _meshes.is_empty():
		var scene := SCENE.instantiate()
		for part: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
			_meshes[String(part.name)] = part.mesh
		scene.free()
	return _meshes[mesh_name]


static func make_material() -> ShaderMaterial:
	var result := ShaderMaterial.new()
	result.shader = SHADER
	result.set_shader_parameter("info_map", Terrain.GROUND_INFO)
	result.set_shader_parameter("rock_shadow_map", Terrain.ROCK_SHADOWS)
	result.set_shader_parameter("to_sun", Sun.direction())
	result.set_shader_parameter("glow", GLOW)
	for key: String in TEXTURES:
		result.set_shader_parameter(key, TEXTURES[key])
	return result


## Stellt ihn auf den Boden, `sunk` Meter tiefer als die Oberfläche. Mit `leaning` folgt er dem Hang.
func stand_at(x: float, z: float, yaw: float, sunk := 0.0, leaning := true) -> void:
	var ground := _terrain.get_height(x, z)
	var turn := Basis(Vector3.UP, yaw)
	if leaning:
		turn = Basis(Quaternion(Vector3.UP, _terrain.get_normal(x, z))) * turn
	put_at(Transform3D(turn, Vector3(x, ground - sunk, z)), ground)


func put_at(place: Transform3D, ground: float) -> void:
	transform = place
	visible = true
	material.set_shader_parameter("ground_height", ground)
	if _collider:
		_collider.set_deferred("disabled", false)  # sonst gewinnt ein noch wartendes put_away()
	if _shadow:
		_shadow.visible = true
		_shadow.capture(Vector3(place.origin.x, ground, place.origin.z))


func put_away() -> void:
	visible = false
	if _collider:
		_collider.set_deferred("disabled", true)
	if _shadow:
		_shadow.visible = false


## So weit reicht er von seiner Mitte aus.
func radius() -> float:
	var box := mesh.get_aabb()
	return Vector2(box.size.x, box.size.z).length() * 0.5


## Leuchten an oder aus.
func set_powered(on: bool) -> void:
	material.set_shader_parameter("glow", GLOW if on else 0.02)
