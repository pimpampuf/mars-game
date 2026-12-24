class_name AstronautModel
extends Node3D
## Der Astronaut im Stil der Kapsel mit Skelett, gebaut von tools/blender/astronaut.py.
## Blickrichtung ist -Z, die Füße sind bei y = 0. Die Haltung berechnet AstronautMotion.

const SCENE := preload("res://models/astronaut.glb")
const SHADER := preload("res://shaders/mars_model.gdshader")
const COLOR_MAP := preload("res://models/astronaut_color.png")
const NORMAL_MAP := preload("res://models/astronaut_normal.png")
const ORM_MAP := preload("res://models/astronaut_orm.png")
const SURFACE := preload("res://terrain/inner_surface.png")
const ROCK_SHADOWS := preload("res://terrain/rock_shadows.png")

const RENDER_LAYER := 2
## Leuchtstärke von Bildschirmen und Lampen am Anzug.
const GLOW := 0.9

var motion := AstronautMotion.new()

var _skeleton: Skeleton3D
var _material := ShaderMaterial.new()
var _names: Array[String] = []
var _parents: Array[int] = []
var _rests: Array[Basis] = []  # Grundhaltung jedes Knochens im Körper-Koordinatensystem
var _hips := 0


func _ready() -> void:
	var scene := SCENE.instantiate()
	add_child(scene)
	_skeleton = scene.find_children("*", "Skeleton3D", true, false)[0]
	for bone in _skeleton.get_bone_count():
		_names.append(_skeleton.get_bone_name(bone))
		_parents.append(_skeleton.get_bone_parent(bone))
		_rests.append(_skeleton.get_bone_global_rest(bone).basis.orthonormalized())
	_hips = _names.find("hips")
	_material.shader = SHADER
	for parameter: Array in [["color_map", COLOR_MAP], ["normal_map", NORMAL_MAP],
			["orm_map", ORM_MAP], ["surface_map", SURFACE], ["rock_shadow_map", ROCK_SHADOWS],
			["to_sun", Sun.direction()], ["glow", GLOW]]:
		_material.set_shader_parameter(parameter[0], parameter[1])
	for mesh: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = _material
		mesh.layers = RENDER_LAYER


func get_shadow_materials() -> Array[ShaderMaterial]:
	return [_material]


## Der Boden unter der Figur, damit Schatten auch im Sprung an der richtigen Stelle liegen.
func set_ground_height(height: float) -> void:
	_material.set_shader_parameter("ground_height", height)


## Berechnet die Haltung für dieses Bild, siehe AstronautMotion.update.
func animate(delta: float, body: Transform3D, velocity: Vector3, on_floor: bool, look: Vector2,
		ground: Callable) -> void:
	motion.update(delta, body, velocity, on_floor, look, ground)
	var poses: Array[Basis] = []
	for bone in _names.size():  # Eltern kommen immer vor ihren Kindern
		var pose: Basis = motion.turns[_names[bone]] * _rests[bone]
		poses.append(pose)
		var parent := _parents[bone]
		var local := pose if parent < 0 else poses[parent].transposed() * pose
		_skeleton.set_bone_pose_rotation(bone, local.get_rotation_quaternion())
	_skeleton.set_bone_pose_position(_hips, motion.hips)
