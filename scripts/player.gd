class_name Player
extends CharacterBody3D
## Der Astronaut: laufen, sprinten, springen und Kamera in Ego- oder 3rd-Person-Sicht.
## Tastatur/Maus und Touch wirken gleichzeitig.

const GRAVITY := 3.71  # Mars, m/s²
const WALK_SPEED := 3.8
const SPRINT_SPEED := 8.0
const JUMP_SPEED := 3.6  # ergibt rund 1,7 m Sprunghöhe und 2 s in der Luft
const GROUND_ACCELERATION := 16.0
const AIR_ACCELERATION := 2.5  # in der Luft kann man kaum noch lenken
const TURN_SPEED := 10.0
const ROOM_SPEED := 2.2
## So lange zählt ein Sprung noch, wenn man knapp zu früh oder zu spät drückt.
const JUMP_GRACE := 0.13
## Weiter kommt man nicht, die Karte endet bei 512 m.
const MAP_LIMIT := 500.0

const EYE_HEIGHT := 1.68
const CAMERA_DISTANCE := 4.2
const CAMERA_SHOULDER := 0.45
const CAMERA_CLEARANCE := 0.3
const MOUSE_SENSITIVITY := 0.0025
const TOUCH_SENSITIVITY := 0.0045
## Näher als so weit verschwindet die Figur, sonst schaut man in sie hinein.
const HIDE_DISTANCE := 0.9
const LANDING_DIP := 0.035  # Meter Einfedern je m/s Aufprall
const FOOT_REACH := 0.35  # so hohe Steine zählen für die Füße noch als Boden
const FOV := 70.0
const SPRINT_FOV := 76.0

@export var terrain: Terrain
@export var touch: TouchControls

var first_person := false
## Dann reagiert die Figur auf nichts, auch nicht auf Umsehen.
var frozen := false

var _room: CapsuleInterior = null  # der Raum, in dem man gerade ist, sonst null
var _yaw := deg_to_rad(-9.0)  # Blick auf Kapsel und Berg
var _pitch := deg_to_rad(-8.0)
var _arm := CAMERA_DISTANCE
var _dip := 0.0
var _dip_target := 0.0
var _skip_mouse_motion := false
var _since_jump_pressed := INF
var _since_floor := INF

@onready var _model: AstronautModel = $Model
@onready var _camera: Camera3D = $Camera


func _ready() -> void:
	position.y = terrain.get_height(position.x, position.z) + 0.1
	_model.rotation.y = _yaw
	reset_physics_interpolation()
	_update_camera(0.0)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		# Der Browser gibt die Maus erst nach einem Klick frei, Esc löst sie wieder.
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			_skip_mouse_motion = true
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		# Beim Einfangen meldet der Browser einmal einen Sprung des Zeigers auf (0, 0).
		if _skip_mouse_motion:
			_skip_mouse_motion = false
		else:
			_look(event.relative * MOUSE_SENSITIVITY)
	elif event.is_action_pressed("toggle_camera"):
		toggle_camera()
	elif event.is_action_pressed("jump"):
		request_jump()


func _process(delta: float) -> void:
	_look(touch.take_look() * TOUCH_SENSITIVITY)  # auch wenn sie starr ist, sonst staut sich das Wischen auf
	_update_camera(delta)
	if not _room:
		# Hier statt im Physik-Takt, damit die Füße in jedem Bild genau an ihrer Stelle bleiben.
		var body := _model.get_global_transform_interpolated()
		var look := Vector2(angle_difference(body.basis.get_euler().y, _yaw), _pitch)
		_model.animate(delta, body, velocity, is_on_floor(), look, _ground_at)


func _physics_process(delta: float) -> void:
	var stick := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	stick = Vector2.ZERO if frozen else (stick + touch.move).limit_length(1.0)
	if _room:
		_walk_in_room(Basis(Vector3.UP, _yaw) * Vector3(stick.x, 0.0, stick.y) * ROOM_SPEED, delta)
		return
	var sprinting := Input.is_action_pressed("sprint") or touch.sprint
	var speed := SPRINT_SPEED if sprinting else WALK_SPEED
	var target := Basis(Vector3.UP, _yaw) * Vector3(stick.x, 0.0, stick.y) * speed

	var on_floor := is_on_floor()
	var acceleration := GROUND_ACCELERATION if on_floor else AIR_ACCELERATION
	var flat := Vector3(velocity.x, 0.0, velocity.z)
	if on_floor or not stick.is_zero_approx():
		flat = flat.move_toward(target, acceleration * delta)
	velocity.x = flat.x
	velocity.z = flat.z

	_since_floor = 0.0 if on_floor else _since_floor + delta
	_since_jump_pressed += delta
	if _since_jump_pressed < JUMP_GRACE and _since_floor < JUMP_GRACE:
		velocity.y = JUMP_SPEED
		_since_jump_pressed = INF
		_since_floor = INF
	elif not on_floor:
		velocity.y -= GRAVITY * delta

	var fall_speed := -velocity.y
	move_and_slide()
	if is_on_floor() and not on_floor and fall_speed > 1.5:
		_dip_target = minf(fall_speed * LANDING_DIP, 0.25)
	_keep_on_map()

	if first_person:
		_model.rotation.y = _yaw
	elif flat.length() > 0.3:
		var facing := atan2(-flat.x, -flat.z)
		_model.rotation.y = lerp_angle(_model.rotation.y, facing, minf(TURN_SPEED * delta, 1.0))


func request_jump() -> void:
	if not _room:
		_since_jump_pressed = 0.0


## Innen gilt immer die Ego-Sicht, die Wahl für draußen bleibt gemerkt. Ohne Drehung schaut man zur Luke.
func enter_room(room: CapsuleInterior, spot := CapsuleInterior.START, turn := 0.0) -> void:
	_room = room
	_model.visible = false
	_place(room.to_global(spot), room.global_rotation.y + turn)


func leave_room(to: Vector3, yaw: float) -> void:
	_room = null
	_model.visible = true
	_model.rotation.y = yaw
	_place(to, yaw)


func toggle_camera() -> void:
	if _room:
		return
	first_person = not first_person
	if not first_person:
		_arm = HIDE_DISTANCE  # fährt von der Figur aus nach hinten


## Lage der Augen, für Dinge in der Hand.
func view() -> Transform3D:
	return _camera.global_transform


## Blickrichtung ohne Neigung.
func look_direction() -> Vector3:
	return Vector3(-sin(_yaw), 0.0, -cos(_yaw))


func _place(to: Vector3, yaw: float) -> void:
	position = to
	velocity = Vector3.ZERO
	_yaw = yaw
	_pitch = deg_to_rad(-4.0)
	_dip = 0.0
	_dip_target = 0.0
	_arm = CAMERA_DISTANCE
	_since_jump_pressed = INF
	_model.motion.reset()
	reset_physics_interpolation()


## Boden unter einem Fuß als [Höhe, Normale]: Gelände oder ein Fels, auf dem man steht.
func _ground_at(place: Vector3) -> Array:
	var height := terrain.get_height(place.x, place.z)
	var normal := terrain.get_normal(place.x, place.z)
	var from := Vector3(place.x, maxf(position.y, height) + FOOT_REACH, place.z)
	var query := PhysicsRayQueryParameters3D.create(from, Vector3(place.x, height, place.z), collision_mask, [get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty() and hit.position.y > height + 0.02:
		return [hit.position.y, Vector3.UP.slerp(hit.normal, 0.5)]
	return [height, normal]


## Der Raum ist rund und eben, dafür genügt ein Kreis statt der Physik.
func _walk_in_room(target: Vector3, delta: float) -> void:
	velocity = velocity.move_toward(target, GROUND_ACCELERATION * delta)
	var center := _room.global_position
	var offset := position + velocity * delta - center
	offset.y = 0.0
	position = center + offset.limit_length(CapsuleInterior.WALK_RADIUS)


func _look(angles: Vector2) -> void:
	if frozen:
		return
	_yaw = wrapf(_yaw - angles.x, -PI, PI)
	_pitch = clampf(_pitch - angles.y, deg_to_rad(-80.0), deg_to_rad(75.0))


func _update_camera(delta: float) -> void:
	_dip = lerpf(_dip, _dip_target, 1.0 - exp(-22.0 * delta))
	_dip_target = lerpf(_dip_target, 0.0, 1.0 - exp(-9.0 * delta))
	var feet := get_global_transform_interpolated().origin
	var eye := feet + Vector3.UP * (EYE_HEIGHT - _dip)
	_model.set_ground_height(minf(terrain.get_height(feet.x, feet.z), feet.y))
	var view := Basis.from_euler(Vector3(_pitch, _yaw, 0.0))
	if first_person or _room:
		_camera.global_transform = Transform3D(view, eye)
	else:
		var offset := view * Vector3(CAMERA_SHOULDER, 0.0, CAMERA_DISTANCE)
		var free := _free_distance(eye, offset.normalized(), offset.length())
		# Bei Hindernissen sofort heran, danach sanft wieder zurück.
		_arm = minf(lerpf(_arm, CAMERA_DISTANCE, 1.0 - exp(-7.0 * delta)), free)
		var pos := eye + offset.normalized() * _arm
		pos.y = maxf(pos.y, terrain.get_height(pos.x, pos.z) + CAMERA_CLEARANCE)
		_camera.global_transform = Transform3D(view, pos)

	# Der Schatten bleibt auch dann, wenn der Körper ausgeblendet ist.
	_camera.set_cull_mask_value(2, not first_person and _arm > HIDE_DISTANCE)

	var fast := Vector2(velocity.x, velocity.z).length() > WALK_SPEED * 1.3
	_camera.fov = lerpf(_camera.fov, SPRINT_FOV if fast else FOV, 1.0 - exp(-5.0 * delta))


func _free_distance(from: Vector3, direction: Vector3, length: float) -> float:
	var query := PhysicsRayQueryParameters3D.create(
			from, from + direction * (length + CAMERA_CLEARANCE), collision_mask, [get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return length
	return maxf(from.distance_to(hit.position) - CAMERA_CLEARANCE, 0.3)


func _keep_on_map() -> void:
	position.x = clampf(position.x, -MAP_LIMIT, MAP_LIMIT)
	position.z = clampf(position.z, -MAP_LIMIT, MAP_LIMIT)
	# Notnagel, falls die Figur doch einmal durch den Boden rutscht.
	var ground := terrain.get_height(position.x, position.z)
	if position.y < ground - 1.0:
		position.y = ground + 0.1
		velocity = Vector3.ZERO
		reset_physics_interpolation()
