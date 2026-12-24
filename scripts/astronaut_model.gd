class_name AstronautModel
extends Node3D
## Der Astronaut: NASA-Marsanzug Z2 mit Skelett, gebaut von tools/blender/astronaut.py.
## Blickrichtung ist -Z, die Füße sind bei y = 0. Alle Bewegungen werden hier berechnet.

const SCENE := preload("res://models/astronaut.glb")
const SHADER := preload("res://shaders/mars_model.gdshader")
const COLOR_MAP := preload("res://models/astronaut_color.png")
const NORMAL_MAP := preload("res://models/astronaut_normal.png")
const ORM_MAP := preload("res://models/astronaut_orm.png")
const SURFACE := preload("res://terrain/inner_surface.png")
const ROCK_SHADOWS := preload("res://terrain/rock_shadows.png")

const RENDER_LAYER := 2
const SIDES: Array[String] = ["l", "r"]

## Gelenkwinkel in Grad über einen Doppelschritt, in Zehnteln. Der erste Wert ist der
## Moment, in dem die Ferse aufsetzt. Hüfte nach vorn, Knie gebeugt, Fußspitze nach oben.
const WALK_HIP: Array[float] = [28.0, 24.0, 15.0, 5.0, -5.0, -12.0, -8.0, 9.0, 24.0, 30.0]
const WALK_KNEE: Array[float] = [6.0, 16.0, 14.0, 8.0, 7.0, 14.0, 38.0, 58.0, 48.0, 16.0]
const WALK_FOOT: Array[float] = [4.0, -4.0, 2.0, 6.0, 9.0, 2.0, -16.0, -8.0, 2.0, 5.0]
const RUN_HIP: Array[float] = [36.0, 26.0, 8.0, -12.0, -24.0, -20.0, -2.0, 24.0, 44.0, 45.0]
const RUN_KNEE: Array[float] = [18.0, 32.0, 28.0, 20.0, 26.0, 52.0, 78.0, 84.0, 62.0, 30.0]
const RUN_FOOT: Array[float] = [4.0, 8.0, 10.0, -8.0, -24.0, -20.0, -12.0, -4.0, 2.0, 5.0]
## Beinlängen des Modells in Metern: Hüfte bis Knie, Knie bis Knöchel.
const THIGH := 0.405
const SHIN := 0.30

var _skeleton: Skeleton3D
var _material := ShaderMaterial.new()
var _bones := {}  # Name -> Nummer
var _phase := 0.0
var _speed := 0.0
var _air := 0.0
var _crouch := 0.0
var _was_on_floor := true
var _time := 0.0


func _ready() -> void:
	var scene := SCENE.instantiate()
	add_child(scene)
	_skeleton = scene.find_children("*", "Skeleton3D", true, false)[0]
	for bone in _skeleton.get_bone_count():
		_bones[_skeleton.get_bone_name(bone)] = bone
	_material.shader = SHADER
	for parameter: Array in [["color_map", COLOR_MAP], ["normal_map", NORMAL_MAP],
			["orm_map", ORM_MAP], ["surface_map", SURFACE], ["rock_shadow_map", ROCK_SHADOWS],
			["to_sun", Sun.direction()]]:
		_material.set_shader_parameter(parameter[0], parameter[1])
	for mesh: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = _material
		mesh.layers = RENDER_LAYER
	animate(0.0, true, 1.0)


func get_shadow_materials() -> Array[ShaderMaterial]:
	return [_material]


## Der Boden unter der Figur, damit Schatten auch im Sprung an der richtigen Stelle liegen.
func set_ground_height(height: float) -> void:
	_material.set_shader_parameter("ground_height", height)


func animate(speed: float, on_floor: bool, delta: float) -> void:
	_time += delta
	var blend := 1.0 - exp(-10.0 * delta)
	_air = lerpf(_air, 0.0 if on_floor else 1.0, blend * (1.0 if on_floor else 0.6))
	_speed = lerpf(_speed, speed, blend)
	if on_floor and not _was_on_floor:
		_crouch = 1.0  # federt bei der Landung ein
	_was_on_floor = on_floor
	_crouch = lerpf(_crouch, 0.0, 1.0 - exp(-6.0 * delta))
	if on_floor and speed > 0.2:
		# Doppelschritte pro Sekunde. Größere, langsamere Schritte als auf der Erde.
		_phase = fposmod(_phase + (0.5 + speed * 0.15) * delta, 1.0)

	var ground := 1.0 - _air
	var move := clampf(_speed / 2.2, 0.0, 1.0) * ground
	var run := smoothstep(2.5, Player.SPRINT_SPEED, _speed)
	var breath := sin(_time * 1.5)
	var reach := 0.0  # wie weit das längere Bein nach unten reicht
	for k in 2:
		var side := SIDES[k]
		var outward := -1.0 if k == 0 else 1.0
		var at := _phase + 0.5 * k
		var hip := _curve(WALK_HIP, RUN_HIP, run, at) * move + 2.0 * (1.0 - move)
		var knee := _curve(WALK_KNEE, RUN_KNEE, run, at) * move + 5.0 * (1.0 - move)
		var foot := _curve(WALK_FOOT, RUN_FOOT, run, at) * move + 3.0 * (1.0 - move)
		hip = lerpf(hip, 38.0 if k == 0 else 4.0, _air) + 24.0 * _crouch * ground
		knee = lerpf(knee, 52.0 if k == 0 else 34.0, _air) + 46.0 * _crouch * ground
		foot = lerpf(foot, -14.0, _air) + 20.0 * _crouch * ground
		_turn("thigh_" + side, hip, 2.0 * outward)
		_turn("shin_" + side, -knee)
		_turn("foot_" + side, foot)
		reach = maxf(reach, THIGH * cos(deg_to_rad(hip)) + SHIN * cos(deg_to_rad(hip - knee)))

		# Die Arme schwingen gegen die Beine. In der Ausgangshaltung sind sie weit vorn.
		var swing := -_curve(WALK_HIP, RUN_HIP, run, at) * move * lerpf(0.75, 0.9, run)
		var arm := -24.0 + swing + 6.0 * move + 14.0 * _air + breath * 0.8
		var elbow := 4.0 + 16.0 * move + 28.0 * run * move + 12.0 * _air + maxf(-swing, 0.0) * 0.2
		_turn("arm_" + side, arm, (5.0 + 2.0 * move + 22.0 * _air) * outward)
		_turn("forearm_" + side, elbow)
		_turn("hand_" + side, -6.0)

	# Die Hüfte sinkt so weit, dass der tiefere Fuß am Boden bleibt, beim Laufen hebt sie ab.
	var hop := absf(sin((_phase + 0.12) * TAU)) * lerpf(0.02, 0.10, run) * move
	var twist := cos(_phase * TAU) * lerpf(5.0, 9.0, run) * move
	var lean := -(lerpf(2.0, 11.0, run) * move + 8.0 * _crouch * ground - 3.0 * _air)
	var hips: int = _bones["hips"]
	_skeleton.set_bone_pose_position(hips, _skeleton.get_bone_rest(hips).origin
			+ _skeleton.get_bone_global_rest(hips).basis.inverse()
			* Vector3(0.0, (reach - THIGH - SHIN) * ground + hop, 0.0))
	_turn("hips", lean * 0.4, 0.0, twist)
	_turn("chest", lean * 0.6 + breath * 0.5, 0.0, -twist * 1.7)


## Wert aus beiden Bewegungskurven, weich zwischen den Stützstellen.
func _curve(walk: Array[float], run: Array[float], blend: float, at: float) -> float:
	var x := fposmod(at, 1.0) * walk.size()
	var i := int(x)
	var values: Array[float] = []
	for k in 4:
		var index := posmod(i - 1 + k, walk.size())
		values.append(lerpf(walk[index], run[index], blend))
	return cubic_interpolate(values[1], values[2], values[0], values[3], x - i)


## Dreht einen Knochen um die Achsen des Körpers, in Grad: `forward` schwingt nach vorn,
## `side` nach rechts außen, `around` um die Hochachse.
func _turn(bone_name: String, forward: float, side := 0.0, around := 0.0) -> void:
	var bone: int = _bones[bone_name]
	var turn := Basis.from_euler(Vector3(deg_to_rad(forward), deg_to_rad(around), deg_to_rad(side)))
	var rest := _skeleton.get_bone_global_rest(bone).basis.orthonormalized()
	var local := _skeleton.get_bone_rest(bone).basis.orthonormalized() * rest.inverse() * turn * rest
	_skeleton.set_bone_pose_rotation(bone, local.get_rotation_quaternion())
