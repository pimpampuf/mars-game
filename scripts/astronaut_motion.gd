class_name AstronautMotion
extends RefCounted
## Berechnet jede Haltung des Astronauten: stehen, gehen, laufen, springen, landen.
## Grundlage sind echte Gang- und Laufbewegungen (GaitData). Ein aufgesetzter Fuß bleibt
## fest an seiner Stelle in der Welt, Knie und Hüfte richten sich danach. So rutscht nichts,
## egal wie schnell die Figur ist oder wie schräg der Boden.
## Körperkoordinaten: rechts +X, oben +Y, vorn -Z, Füße bei y = 0.

## Ein Fuß setzt auf: Fußballen, Richtung der Fußspitze, 1 rechts oder -1 links, Wucht (gehen 1, landen bis 6).
signal stepped(place: Vector3, yaw: float, side: float, strength: float)

## Rhythmus nach Tempo (m/s): Doppelschritte pro Sekunde und wie lange ein Fuß davon steht.
## Bei 0,38 g sind die Schritte länger und die Flugphasen größer als auf der Erde.
const SPEEDS: Array[float] = [0.0, 0.6, 1.2, 1.8, 2.6, 3.8, 6.0, 8.0]
const RATE: Array[float] = [0.50, 0.66, 0.84, 0.95, 0.98, 1.00, 1.12, 1.25]
const STANCE: Array[float] = [0.66, 0.62, 0.57, 0.47, 0.36, 0.25, 0.185, 0.16]
## Dasselbe in den Aufnahmen: bis hierhin steht der Fuß.
const WALK_STANCE := 0.56
const RUN_STANCE := 0.31
const STEP_TIME := 0.32  # Dauer eines Schritts, mit dem sich die Figur im Stand sortiert

## Maße des Skeletts, rechte Seite.
const HIP := Vector3(0.105, 0.93, 0.0)
const THIGH := 0.42
const SHIN := 0.405
const ANKLE_TO_BALL := Vector3(0.0, -0.075, -0.135)
const BALL_HEIGHT := 0.03
const HEEL_TO_BALL := 0.21
const BALL_TO_TIP := 0.11
const ARM_REST := Vector3(0.34202, -0.93969, 0.0)
const REACH := 0.992 * (THIGH + SHIN)


class Leg:
	var side := 1.0  # 1 rechts, -1 links
	var suffix := "r"
	var shift := 0.0  # Versatz im Doppelschritt
	var planted := true
	var ball := Vector3.ZERO  # Fußballen in der Welt, solange der Fuß steht
	var offset := Vector3.ZERO  # dieselbe Stelle am Boden im Körper-Koordinatensystem
	var height := 0.0  # Fußballen über dem Boden
	var normal := Vector3.UP
	var yaw := 0.0
	var pitch := 0.0  # Fußspitze hoch = plus
	var shown_pitch := 0.0  # dasselbe, nachdem sich die Ferse nötigenfalls gehoben hat
	var toe := 0.0
	var rolling := false  # kam mit der Ferse zuerst auf
	var progress := 0.0  # Schwung: 0 abgehoben, 1 aufgesetzt
	var begin := 0.0  # wo der Schwung begann, nach dem Stehen fehlt das Ausholen
	var from := Vector3.ZERO  # Lage beim Abheben, wie oben
	var from_height := 0.0
	var from_yaw := 0.0
	var from_pitch := 0.0
	var from_toe := 0.0
	var step := -1.0  # Fortschritt eines Schritts im Stand, sonst -1
	var upper := Vector3.DOWN  # Richtung von Ober- und Unterarm
	var lower := Vector3.DOWN


## Ergebnis: Drehung jedes Knochens gegenüber der Grundhaltung und Lage der Hüfte.
var turns := {}
var hips := Vector3(0.0, 0.93, 0.0)

var _legs: Array[Leg] = [Leg.new(), Leg.new()]
var _phase := 0.0
var _speed := 0.0
var _velocity := Vector3.ZERO
var _lean := Vector2.ZERO  # x: zur Seite, y: nach hinten, im Bogenmaß
var _moving := false
var _air := 0.0
var _air_time := 0.0
var _airborne := false
var _fall := 0.0  # senkrechtes Tempo im letzten Bild
var _body_yaw := 0.0
var _lead := 0  # Bein, das beim Sprung vorn ist
var _crouch := 0.0
var _crouch_speed := 0.0
var _grade := 0.0  # Steigung in Laufrichtung
var _drop := 0.0  # Hüfte tiefer, weil ein Bein sonst nicht reicht
var _time := 0.0
var _look := Vector2.ZERO
var _pack := Vector2.ZERO  # Nachfedern des Rucksacks
var _pack_speed := Vector2.ZERO
var _fresh := true


func _init() -> void:
	_legs[1].side = -1.0
	_legs[1].suffix = "l"
	_legs[1].shift = 0.5


## Nach einem Ortswechsel: beide Füße stehen sofort an ihrem Platz.
func reset() -> void:
	_fresh = true


## `body`: Lage der Figur, wie sie gezeichnet wird. `look`: Blick der Kamera gegenüber der
## Figur (Drehung, Neigung). `ground`: Funktion Ort -> [Höhe, Normale].
func update(delta: float, body: Transform3D, velocity: Vector3, on_floor: bool, look: Vector2,
		ground: Callable) -> void:
	delta = clampf(delta, 0.0001, 0.1)
	_time += delta
	var to_body := body.affine_inverse()
	if _fresh:
		_start(body, ground)
	var flat := Vector3(velocity.x, 0.0, velocity.z)
	var speed := flat.length()
	_follow_speed(delta, to_body.basis * flat, speed)
	_check_air(delta, body, velocity, on_floor, ground)

	var walk := 1.0 - smoothstep(1.5, 2.5, _speed)
	if _airborne:
		_moving = false
		_legs_in_air(delta, velocity.y, speed)
	else:
		var was_moving := _moving
		_moving = speed > (0.25 if _moving else 0.4)
		if _moving:
			if not was_moving:
				_begin_walk(to_body.basis * flat)
			_legs_in_gait(delta, body, to_body, flat, speed, walk, ground)
		else:
			_legs_at_rest(delta, body, to_body, ground)
	_pose_body(delta, body, speed, walk, look, velocity.y)
	_pose_legs(delta, to_body)
	_pose_arms(delta, speed, walk, velocity.y)


func _start(body: Transform3D, ground: Callable) -> void:
	_fresh = false
	_moving = false
	_airborne = false
	_air = 0.0
	_crouch = 0.0
	_crouch_speed = 0.0
	_drop = 0.0
	_velocity = Vector3.ZERO
	_speed = 0.0
	for leg in _legs:
		leg.step = -1.0
		_plant(leg, body * _home(leg), _yaw_of(body) + _home_yaw(leg), ground, 0.0)


func _follow_speed(delta: float, velocity: Vector3, speed: float) -> void:
	_speed = lerpf(_speed, speed, 1.0 - exp(-9.0 * delta))
	# Beschleunigung in Neigung umsetzen: beim Anlaufen nach vorn, beim Bremsen zurück,
	# in Kurven nach innen.
	var before := _velocity
	_velocity = _velocity.lerp(velocity, 1.0 - exp(-10.0 * delta))
	var push := (_velocity - before) / delta
	var target := Vector2(clampf(push.x * 0.022, -0.22, 0.22), clampf(push.z * 0.022, -0.24, 0.16))
	_lean = _lean.lerp(target if not _airborne else Vector2.ZERO, 1.0 - exp(-7.0 * delta))


func _check_air(delta: float, body: Transform3D, velocity: Vector3, on_floor: bool, ground: Callable) -> void:
	_air_time = 0.0 if on_floor else _air_time + delta
	var flying := not on_floor and (_air_time > 0.12 or velocity.y > 1.2)
	if flying and not _airborne:
		_airborne = true
		_lead = 0 if _legs[0].offset.z < _legs[1].offset.z else 1
		_crouch_speed -= 0.5
	elif on_floor and _airborne:
		_airborne = false
		var impact := clampf(-_fall, 0.0, 6.0)
		_crouch_speed += impact * (0.95 if _speed < 1.5 else 0.6)
		var running := _speed > 1.0
		if running:  # im Lauf landen: vorderes Bein trägt, das andere schwingt weiter
			_phase = fposmod(-_legs[_lead].shift, 1.0)
			_moving = true
		for k in 2:
			var leg := _legs[k]
			if running and k != _lead:
				_lift(leg, 0.35)
			else:
				_plant(leg, body * leg.offset, leg.yaw, ground, impact)
	_fall = velocity.y
	_air = lerpf(_air, 1.0 if _airborne else 0.0, 1.0 - exp(-(9.0 if _airborne else 14.0) * delta))
	# Einfedern: gedämpfte Feder
	for k in 2:
		var part := delta * 0.5
		_crouch_speed += (-85.0 * _crouch - 13.0 * _crouch_speed) * part
		_crouch += _crouch_speed * part
	_crouch = clampf(_crouch, -0.05, 0.34)


# --- Beine ---------------------------------------------------------------------------------

func _home(leg: Leg) -> Vector3:
	return Vector3(leg.side * 0.118, 0.0, -0.075 if leg.side < 0.0 else -0.150)


func _home_yaw(leg: Leg) -> float:
	return leg.side * -0.15


func _plant(leg: Leg, place: Vector3, yaw: float, ground: Callable, strength: float) -> void:
	var hit: Array = ground.call(place)
	leg.ball = Vector3(place.x, hit[0], place.z)
	leg.normal = hit[1]
	leg.yaw = yaw
	leg.planted = true
	leg.rolling = false
	leg.step = -1.0
	if strength > 0.0:
		stepped.emit(leg.ball, yaw, leg.side, strength)


func _lift(leg: Leg, begin: float) -> void:
	leg.planted = false
	leg.begin = begin
	leg.progress = begin
	leg.from = leg.offset
	leg.from_height = leg.height
	leg.from_yaw = leg.yaw
	leg.from_pitch = leg.shown_pitch
	leg.from_toe = maxf(-leg.shown_pitch, 0.0) if leg.toe == 0.0 else leg.toe  # Zehen lagen flach
	leg.step = -1.0


## Der hintere Fuß macht den ersten Schritt, der vordere stößt sich ab.
func _begin_walk(direction: Vector3) -> void:
	var ahead := direction.normalized()
	var push := 0 if _legs[0].offset.dot(ahead) > _legs[1].offset.dot(ahead) else 1
	if not _legs[push].planted:
		push = 1 - push
	_phase = fposmod(0.10 - _legs[push].shift, 1.0)
	_lift(_legs[1 - push], 0.35)


func _legs_in_gait(delta: float, body: Transform3D, to_body: Transform3D, flat: Vector3, speed: float,
		walk: float, ground: Callable) -> void:
	# Am Hang kürzere, schnellere Schritte, bergauf weiter vorn aufgesetzt.
	var way := flat.normalized() * 0.5
	var rise: float = ground.call(body.origin + way)[0] - ground.call(body.origin - way)[0]
	_grade = lerpf(_grade, clampf(rise, -0.8, 0.8), 1.0 - exp(-6.0 * delta))
	var rate := _by_speed(RATE, speed) / (1.0 - 0.35 * absf(_grade))
	var stance := _by_speed(STANCE, speed)
	var length := speed * stance / rate  # Weg, den der Körper über dem stehenden Fuß zurücklegt
	var direction := (to_body.basis * flat).normalized()
	var ahead := length * (lerpf(0.42, 0.56, walk) + clampf(_grade * 0.35, -0.06, 0.20))
	for leg in _legs:
		if leg.planted:
			leg.offset = to_body * leg.ball
	var before := _phase
	_phase = fposmod(_phase + rate * delta * _hurry(direction, ahead, length, stance), 1.0)
	var passed := fposmod(_phase - before, 1.0)

	var body_yaw := _yaw_of(body)
	for leg in _legs:
		var at := fposmod(_phase + leg.shift, 1.0)
		if leg.planted:
			var behind := -leg.offset.dot(direction)
			var twisted := absf(angle_difference(leg.yaw, body_yaw)) > 1.0
			if at >= stance or twisted or behind > length * 0.7 + 0.1:
				_lift(leg, 0.0)
		elif at < stance * 0.7:  # Zeit zum Aufsetzen, wer zu spät dran ist, beeilt sich
			leg.progress = minf(leg.progress + delta / 0.16, 1.0)
			if leg.progress > 0.97:
				var place := body * (direction * (ahead - at / rate * speed) + _beside(leg, direction, walk))
				_plant(leg, place, body_yaw + _home_yaw(leg) * 0.45, ground, clampf(speed * 0.35, 0.2, 2.0))
				leg.offset = to_body * leg.ball
				leg.rolling = true
		else:  # Schwung: genau so schnell, dass der Fuß rechtzeitig ankommt
			leg.progress += (1.0 - leg.progress) * clampf(passed / maxf(1.0 - at + passed, 0.02), 0.0, 1.0)
		if leg.planted:
			var p := minf(at / stance, 1.0)
			var pitch := deg_to_rad(_blend("foot", p * WALK_STANCE, p * RUN_STANCE, walk))
			if not leg.rolling:
				pitch = lerpf(leg.pitch, minf(pitch, 0.0), 1.0 - exp(-16.0 * delta))
			leg.pitch = pitch
			leg.height = _heel_height(pitch)
			leg.toe = 0.0
			continue

		var u := leg.progress
		var walk_at := lerpf(WALK_STANCE, 1.0, u)
		var run_at := lerpf(RUN_STANCE, 1.0, u)
		var target := direction * ahead + _beside(leg, direction, walk)
		var share := _swing_share(walk_at, run_at, walk) / maxf(_swing_share(
				lerpf(WALK_STANCE, 1.0, leg.begin), lerpf(RUN_STANCE, 1.0, leg.begin), walk), 0.25)
		var place := target.lerp(leg.from, share)
		var settle := smoothstep(leg.begin, 0.85, u)
		# Quer zur Laufrichtung ohne Ausholen.
		var side_way := direction.cross(Vector3.UP)
		place += side_way * (lerpf(leg.from.dot(side_way), target.dot(side_way), settle) - place.dot(side_way))
		var here: Array = ground.call(body * place)
		place.y = lerpf(here[0], ground.call(body * target)[0], smoothstep(0.6, 1.0, u)) - body.origin.y
		leg.offset = place
		leg.normal = leg.normal.lerp(Vector3.UP.lerp(here[1], u), 1.0 - exp(-12.0 * delta)).normalized()
		leg.yaw = lerp_angle(leg.from_yaw, body_yaw + _home_yaw(leg) * 0.45, settle)
		var ease := smoothstep(leg.begin, leg.begin + 0.28, u)
		leg.pitch = lerpf(leg.from_pitch, deg_to_rad(_blend("foot", walk_at, run_at, walk)), ease)
		var lift := _blend("ball_y", walk_at, run_at, walk) * (THIGH + SHIN) * lerpf(1.0, 1.18, smoothstep(4.0, 8.0, speed))
		lift = lerpf(lift, _heel_height(leg.pitch), smoothstep(0.75, 1.0, u))
		leg.toe = lerpf(leg.from_toe, deg_to_rad(-14.0) * sin(u * PI), smoothstep(leg.begin, leg.begin + 0.35, u))
		lift = maxf(lift, 0.0)
		# Am Hang nicht den ganzen Bogen über dem Boden ausholen, nur drüberkommen.
		lift = maxf(lift - place.y * 0.75 * sin(u * PI), minf(lift, 0.07))
		leg.height = maxf(lerpf(leg.from_height, lift, ease), _tip_height(leg))


## Wie viel schneller oder langsamer die Schritte gerade laufen, damit sie zum Weg passen: Beim
## Anlaufen und Bremsen bestimmt der stehende Fuß den Takt.
func _hurry(direction: Vector3, ahead: float, length: float, stance: float) -> float:
	var best := INF
	var error := 0.0
	for leg in _legs:
		var at := fposmod(_phase + leg.shift, 1.0)
		if leg.planted and at < stance and at < best:
			best = at
			error = clampf((ahead - leg.offset.dot(direction)) / maxf(length, 0.1), 0.0, 1.15) * stance - at
	return clampf(1.0 + error * 14.0, 0.4, 2.6)


## Beim Aufsetzen mit der Ferse ist der Ballen noch in der Luft.
func _heel_height(pitch: float) -> float:
	return HEEL_TO_BALL * sin(maxf(pitch, 0.0))


## So hoch muss der Ballen mindestens sein, damit die Zehen nicht im Boden stecken.
func _tip_height(leg: Leg) -> float:
	return BALL_TO_TIP * sin(maxf(-leg.pitch - leg.toe, 0.0)) - 0.02


## Seitlicher Platz eines Fußes: beim Laufen fast auf einer Linie, beim Seitwärtsgehen nicht über Kreuz.
func _beside(leg: Leg, direction: Vector3, walk: float) -> Vector3:
	return Vector3(leg.side * (lerpf(0.062, 0.088, walk) + 0.04 * absf(direction.x)), 0.0, -0.055)


## 1 beim Abheben, 0 beim Aufsetzen, dazwischen wie in den Aufnahmen.
func _swing_share(walk_at: float, run_at: float, walk: float) -> float:
	var w := _swing_part(GaitData.WALK["ball_z"], walk_at, WALK_STANCE)
	var r := _swing_part(GaitData.RUN["ball_z"], run_at, RUN_STANCE)
	return lerpf(r, w, walk)


func _swing_part(table: Array, at: float, stance: float) -> float:
	var landing: float = _sample(table, 1.0)
	var lifting: float = _sample(table, stance)
	return (_sample(table, at) - landing) / (lifting - landing)


func _legs_at_rest(delta: float, body: Transform3D, to_body: Transform3D, ground: Callable) -> void:
	for k in 2:
		var leg := _legs[k]
		var other := _legs[1 - k]
		var home := _home(leg)
		var yaw := _yaw_of(body) + _home_yaw(leg)
		if leg.planted:
			leg.offset = to_body * leg.ball
			var away := Vector2(leg.offset.x - home.x, leg.offset.z - home.z).length()
			if other.planted and (away > 0.10 or absf(angle_difference(leg.yaw, yaw)) > 0.55):
				_lift(leg, 0.0)
				leg.step = 0.0
			leg.pitch = lerpf(leg.pitch, 0.0, 1.0 - exp(-14.0 * delta))
			leg.height = _heel_height(leg.pitch)
			leg.toe = 0.0
		if not leg.planted:
			if leg.step < 0.0:
				_lift(leg, 0.0)
				leg.step = 0.0
			leg.step = minf(leg.step + delta / STEP_TIME, 1.0)
			var t := smoothstep(0.0, 1.0, leg.step)
			var arc := sin(leg.step * PI)
			var place := leg.from.lerp(home, t)
			place.y = ground.call(body * place)[0] - body.origin.y
			leg.offset = place
			leg.height = lerpf(leg.from_height, 0.0, t) + arc * clampf(leg.from.distance_to(home) * 0.25, 0.03, 0.09)
			leg.yaw = lerp_angle(leg.from_yaw, yaw, t)
			leg.pitch = lerpf(leg.from_pitch, 0.0, t) - arc * 0.22
			leg.toe = lerpf(leg.from_toe, 0.0, t)
			leg.height = maxf(leg.height, _tip_height(leg))
			if leg.step >= 1.0:
				_plant(leg, body * home, yaw, ground, 0.15)
				leg.offset = to_body * leg.ball


## Winkel von Hüfte und Knie im Sprung, je nachdem wie weit der Sprung ist (1 Absprung, 0 höchster
## Punkt, -1 Landung). Daraus folgt, wo der Fuß ist.
func _legs_in_air(delta: float, rise: float, speed: float) -> void:
	var t := clampf(rise / Player.JUMP_SPEED, -1.0, 1.0)
	var run := smoothstep(0.8, 3.5, speed)
	for k in 2:
		var leg := _legs[k]
		var front := k == _lead
		var sway := sin(_time * 2.6 + (0.0 if front else PI)) * 4.0 * (1.0 - absf(t))
		var still := _three(t, Vector3(4.0, 8.0, -48.0), Vector3(30.0 if front else 16.0, 52.0 if front else 40.0, -22.0),
				Vector3(20.0 if front else 13.0, 22.0, 3.0))
		var leap := _three(t, Vector3(58.0, 84.0, -14.0) if front else Vector3(-26.0, 16.0, -58.0),
				Vector3(42.0, 62.0, -16.0) if front else Vector3(-6.0, 62.0, -40.0),
				Vector3(30.0, 14.0, 10.0) if front else Vector3(8.0, 34.0, -14.0))
		var angles := still.lerp(leap, run)
		var hip := deg_to_rad(angles.x + sway)
		var shin := hip - deg_to_rad(angles.y)
		var ankle := Vector3(leg.side * 0.115, HIP.y - 0.01 - cos(hip) * THIGH - cos(shin) * SHIN, -sin(hip) * THIGH - sin(shin) * SHIN)
		var pitch := deg_to_rad(angles.z)
		var ball := ankle + Basis(Vector3.RIGHT, pitch) * ANKLE_TO_BALL - Vector3(0.0, BALL_HEIGHT, 0.0)
		var quick := 1.0 - exp(-(11.0 if t > 0.0 else 8.0) * delta)
		leg.planted = false
		leg.step = -1.0
		leg.height = lerpf(leg.height, 0.0, quick)
		leg.offset = leg.offset.lerp(ball, quick)
		leg.pitch = lerpf(leg.pitch, pitch, quick)
		leg.toe = lerpf(leg.toe, 0.0, quick)
		leg.yaw = lerp_angle(leg.yaw, _body_yaw + _home_yaw(leg) * 0.5, quick)
		leg.normal = leg.normal.lerp(Vector3.UP, quick).normalized()


# --- Körper --------------------------------------------------------------------------------

func _pose_body(delta: float, body: Transform3D, speed: float, walk: float, look: Vector2, rise: float) -> void:
	_body_yaw = _yaw_of(body)
	var ground := 1.0 - _air
	var move := smoothstep(0.15, 1.1, _speed) * ground
	var fast := smoothstep(4.0, 8.0, _speed)
	var breath := sin(_time * 1.45)
	var leg_length := THIGH + SHIN

	# Höhe der Hüfte: beim Gehen aus der Aufnahme, beim Laufen Wurfbahn und Einfedern.
	var sway := _blend_vector("hips_move", _phase, walk) * leg_length
	var bounce := lerpf(_running_bounce(speed), sway.y, walk)
	var height := HIP.y - 0.012 + (bounce - lerpf(0.05, 0.02, walk)) * move
	var weight := sin(_time * 0.42) + 0.35 * sin(_time * 0.93 + 1.0)  # Gewicht verlagern im Stand
	var idle := (1.0 - move) * ground
	hips = Vector3(sway.x * move + 0.020 * weight * idle, height - _crouch * ground - absf(weight) * 0.004 * idle,
			sway.z * move + 0.012 * idle + _crouch * 0.18 * ground)
	hips += Vector3(_lean.x, 0.0, _lean.y) * 0.32

	var lean := Basis.from_euler(Vector3(_lean.y, 0.0, -_lean.x))
	var pelvis := _blend_vector("hips", _phase, walk) * move
	var chest := _blend_vector("chest", _phase, walk) * move
	var head := _blend_vector("head", _phase, walk) * move
	pelvis += Vector3(-2.0, 0.0, -1.6 * weight) * idle + Vector3(-7.0 * fast * move, 0.0, 0.0)
	chest += Vector3(-1.0 + breath * 0.5, 1.2 * sin(_time * 0.31), 0.9 * weight) * idle + Vector3(-9.0 * fast * move, 0.0, 0.0)
	pelvis.x -= clampf(_grade, -0.25, 0.8) * 12.0 * move
	chest.x -= clampf(_grade, -0.25, 0.8) * 28.0 * move
	hips.y -= absf(_grade) * 0.10 * move
	pelvis.x -= 45.0 * maxf(_crouch, 0.0) * ground
	chest.x -= 85.0 * maxf(_crouch, 0.0) * ground
	# In der Luft: erst aufrecht und gestreckt, vor der Landung nach vorn.
	var t := clampf(rise / Player.JUMP_SPEED, -1.0, 1.0)
	pelvis.x += lerpf(-6.0, 4.0, t * 0.5 + 0.5) * _air
	chest.x += lerpf(-13.0, 3.0, t * 0.5 + 0.5) * _air
	chest.z += sin(_time * 1.7) * 2.0 * _air

	# Der Kopf bleibt ruhig und schaut mit der Kamera mit, so weit es der Anzug erlaubt.
	var turn := clampf(look.x, -1.15, 1.15) if absf(look.x) < 2.0 else 0.0
	var target := Vector2(turn, clampf(look.y + 0.10, -0.35, 0.40)) * lerpf(1.0, 0.35, move) * lerpf(1.0, 0.5, _air)
	_look = _look.lerp(target, 1.0 - exp(-4.5 * delta))
	chest.y += rad_to_deg(_look.x) * 0.22
	head = Vector3(head.x * 0.5 + rad_to_deg(_look.y) * 0.7, head.y + rad_to_deg(_look.x) * 0.80, head.z)
	head.x += chest.x * 0.12 + 1.0 * sin(_time * 0.7) * idle
	head.y += (6.0 * sin(_time * 0.23) + 4.0 * sin(_time * 0.61)) * idle

	turns["hips"] = lean * _euler(pelvis)
	turns["chest"] = lean * _euler(chest)
	turns["spine"] = _halfway(turns["hips"], turns["chest"])
	turns["head"] = _euler(Vector3(clampf(head.x, chest.x - 22.0, chest.x + 24.0), clampf(head.y, chest.y - 55.0, chest.y + 55.0), head.z))

	# Der schwere Rucksack federt ein wenig nach.
	var pull := Vector2(-_lean.y * 0.5 - (bounce * 1.6 + _crouch * 0.4) * ground, _lean.x * 0.4)
	_pack_speed += ((pull - _pack) * 160.0 - _pack_speed * 11.0) * delta
	_pack += _pack_speed * delta
	_pack = _pack.limit_length(0.08)
	turns["pack"] = turns["chest"] * Basis.from_euler(Vector3(_pack.x, 0.0, _pack.y))


## Auf und Ab beim Laufen. In der Flugphase gilt die Wurfbahn mit Mars-Schwerkraft, beim Auftreten
## federt das Bein mit genau dem Schwung ein, mit dem es ankommt.
func _running_bounce(speed: float) -> float:
	var step := 0.5 / _by_speed(RATE, speed)
	var contact := minf(_by_speed(STANCE, speed) * step * 2.0, step * 0.96)
	var flight := step - contact
	var at := fposmod(_phase, 0.5) * 2.0 * step
	var up := Player.GRAVITY * flight * 0.5
	if at < contact:
		return -up * contact / PI * sin(PI * at / contact)
	var t := at - contact
	return up * t - 0.5 * Player.GRAVITY * t * t


func _pose_legs(delta: float, to_body: Transform3D) -> void:
	var pelvis: Basis = turns["hips"]
	var ankles: Array[Vector3] = []
	var feet: Array[Basis] = []
	var drop := 0.0
	for leg in _legs:
		var joint := hips + pelvis * Vector3(leg.side * HIP.x, 0.0, 0.0)
		var facing := Basis(Vector3.UP, angle_difference(_body_yaw, leg.yaw))
		var up := (to_body.basis * leg.normal).normalized()
		var flat := _upright(up, facing * Vector3.FORWARD)
		var foot := flat * Basis(Vector3.RIGHT, leg.pitch)
		var ball := leg.offset + up * (BALL_HEIGHT + leg.height)
		var ankle := ball - foot * ANKLE_TO_BALL
		leg.shown_pitch = leg.pitch
		if leg.planted:
			# Reicht das Bein nicht, hebt sich erst die Ferse, dann sinkt die Hüfte.
			while joint.distance_to(ankle) > REACH and leg.shown_pitch > -1.15 and ankle.z > joint.z:
				leg.shown_pitch -= 0.02
				foot = flat * Basis(Vector3.RIGHT, leg.shown_pitch)
				ankle = ball - foot * ANKLE_TO_BALL
		# Bei einem Fuß, der gleich aufsetzt, sinkt sie schon vorher.
		var share := 1.0 if leg.planted else (smoothstep(0.55, 1.0, leg.progress) if _moving else 0.0)
		if share > 0.0:
			var wide := Vector2(ankle.x - joint.x, ankle.z - joint.z).length()
			var allowed := sqrt(maxf(REACH * REACH - wide * wide, 0.05))
			drop = maxf(drop, (joint.y - ankle.y - allowed) * share)
		ankles.append(ankle)
		feet.append(foot)
	# Sofort weit genug hinunter, aber weich wieder hoch.
	_drop = maxf(minf(drop, 0.30), _drop * exp(-10.0 * delta))
	hips.y -= _drop
	for k in 2:
		var leg := _legs[k]
		var joint := hips + pelvis * Vector3(leg.side * HIP.x, 0.0, 0.0)
		var way := ankles[k] - joint
		var distance := clampf(way.length(), 0.25, THIGH + SHIN - 0.0015)
		var down := way.normalized()
		var toes := feet[k] * Vector3.FORWARD
		# Drehachse des Knies: quer zum Bein, zwischen Becken und Fuß, Knie leicht nach außen.
		var hinge := pelvis * Vector3(1.0, 0.0, leg.side * 0.10) \
				+ Vector3(toes.x, 0.0, toes.z).normalized().cross(Vector3.UP) * 0.5
		hinge = (hinge - down * hinge.dot(down)).normalized()
		var knee_forward := hinge.cross(down)
		var bend := acos(clampf((THIGH * THIGH + distance * distance - SHIN * SHIN) / (2.0 * THIGH * distance), -1.0, 1.0))
		var thigh := down * cos(bend) + knee_forward * sin(bend)
		var shin := (joint + down * distance - joint - thigh * THIGH).normalized()
		turns["thigh_" + leg.suffix] = Basis(hinge, -thigh, hinge.cross(-thigh))
		turns["shin_" + leg.suffix] = Basis(hinge, -shin, hinge.cross(-shin))
		turns["knee_" + leg.suffix] = _halfway(turns["thigh_" + leg.suffix], turns["shin_" + leg.suffix])
		turns["foot_" + leg.suffix] = feet[k]
		# Beim Abrollen bleiben die Zehen am Boden.
		var up := (to_body.basis * leg.normal).normalized()
		var flat := _upright(up, Vector3(toes.x, 0.0, toes.z))
		turns["toe_" + leg.suffix] = flat if leg.planted and feet[k].x.dot(flat.x) > 0.5 and toes.y < 0.0 \
				else feet[k] * Basis(Vector3.RIGHT, leg.toe)


func _pose_arms(delta: float, speed: float, walk: float, rise: float) -> void:
	var ground := 1.0 - _air
	var move := smoothstep(0.15, 1.1, _speed) * ground
	var fast := smoothstep(4.0, 8.0, speed)
	var t := clampf(rise / Player.JUMP_SPEED, -1.0, 1.0)
	var breath := sin(_time * 1.45 - 0.5)
	var lean := Basis.from_euler(Vector3(_lean.y * 0.6, 0.0, -_lean.x * 0.6))
	for leg in _legs:
		var at := _phase + leg.shift + 0.04 * move  # gleicht das Nachziehen unten aus
		var upper := _blend_vector("arm", at, walk)
		var lower := _blend_vector("forearm", at, walk)
		# Der Anzug trägt auf: Arme etwas weiter außen, Ellbogen weniger gebeugt.
		upper = Basis(Vector3.BACK, deg_to_rad(8.0)) * upper
		lower = Basis(Vector3.BACK, deg_to_rad(lerpf(18.0, 9.0, walk))) * lower
		lower = lower.lerp(upper, lerpf(0.16, 0.0, fast) * (1.0 - walk)).normalized()
		upper = (Basis(Vector3.RIGHT, deg_to_rad(8.0) * fast) * upper).normalized()
		var rest_upper := _direction(13.0 + breath * 0.5, 1.0 + 3.0 * leg.side)
		var rest_lower := _direction(5.0, 17.0 + breath * 0.8 + 3.0 * leg.side)
		upper = rest_upper.slerp(upper, move)
		lower = rest_lower.slerp(lower, move)
		if _crouch > 0.0:  # beim Einfedern schwingen die Arme nach
			var swing := minf(_crouch * 5.0, 1.0) * ground
			upper = upper.slerp(_direction(26.0, -8.0), swing * 0.7)
			lower = lower.slerp(_direction(14.0, 48.0), swing * 0.7)
		if _air > 0.001:
			var row := sin(_time * 2.4 + (0.0 if leg.side > 0.0 else 2.1)) * 7.0
			var front := (_legs[_lead] == leg)
			var push := _three(t, Vector3(30.0, -34.0 if front else 40.0, 0.0), Vector3(48.0, row, 0.0), Vector3(40.0, 20.0 + row, 0.0))
			var bend := _three(t, Vector3(20.0, 20.0 if front else 78.0, 0.0), Vector3(40.0, 34.0 + row, 0.0), Vector3(26.0, 58.0, 0.0))
			upper = upper.slerp(_direction(push.x, push.y), _air)
			lower = lower.slerp(_direction(bend.x, bend.y), _air)
		var mirror := Vector3(leg.side, 1.0, 1.0)
		upper = lean * (upper * mirror)
		lower = lean * (lower * mirror)
		var follow := 1.0 - exp(-24.0 * delta)
		leg.upper = leg.upper.lerp(upper, follow).normalized()
		leg.lower = leg.lower.lerp(lower, follow).normalized()
		upper = leg.upper
		lower = leg.lower
		var bend_way := lower - upper * lower.dot(upper) + Vector3(-leg.side * 0.03, 0.0, -0.10)
		var arm := _upright(-upper, bend_way)
		var forearm := Basis(arm.x, -lower, arm.x.cross(-lower)).orthonormalized()
		var rest := _upright(-(ARM_REST * mirror), Vector3.FORWARD).inverse()
		turns["arm_" + leg.suffix] = arm * rest
		turns["forearm_" + leg.suffix] = forearm * rest
		turns["elbow_" + leg.suffix] = _halfway(turns["arm_" + leg.suffix], turns["forearm_" + leg.suffix])
		var relaxed := deg_to_rad(lerpf(6.0, 14.0, move) + 6.0 * sin(TAU * at) * move)
		turns["hand_" + leg.suffix] = forearm * Basis(Vector3.RIGHT, relaxed) * rest


# --- Hilfen --------------------------------------------------------------------------------

## Richtung eines hängenden Arms: Grad nach außen und nach vorn.
func _direction(outward: float, forward: float) -> Vector3:
	return Basis(Vector3.BACK, deg_to_rad(outward)) * (Basis(Vector3.RIGHT, deg_to_rad(forward)) * Vector3.DOWN)


## Basis mit fester Hochachse, deren Vorderseite möglichst nach `forward` zeigt.
func _upright(up: Vector3, forward: Vector3) -> Basis:
	var right := forward.cross(up).normalized()
	return Basis(right, up, right.cross(up))


func _halfway(a: Basis, b: Basis) -> Basis:
	return Basis(a.get_rotation_quaternion().slerp(b.get_rotation_quaternion(), 0.5))


func _euler(degrees: Vector3) -> Basis:
	return Basis.from_euler(degrees * (PI / 180.0))


func _yaw_of(body: Transform3D) -> float:
	return atan2(body.basis.z.x, body.basis.z.z)


## Verlauf zwischen drei Haltungen, t von 1 über 0 nach -1.
func _three(t: float, start: Vector3, middle: Vector3, end: Vector3) -> Vector3:
	return middle.lerp(start, smoothstep(0.0, 1.0, t)) if t > 0.0 else middle.lerp(end, smoothstep(0.0, 1.0, -t))


func _by_speed(values: Array[float], speed: float) -> float:
	for i in range(1, SPEEDS.size()):
		if speed < SPEEDS[i]:
			return lerpf(values[i - 1], values[i], inverse_lerp(SPEEDS[i - 1], SPEEDS[i], speed))
	return values[-1]


func _blend(key: String, walk_at: float, run_at: float, walk: float) -> float:
	if walk <= 0.0:
		return _sample(GaitData.RUN[key], run_at)
	if walk >= 1.0:
		return _sample(GaitData.WALK[key], walk_at)
	return lerpf(_sample(GaitData.RUN[key], run_at), _sample(GaitData.WALK[key], walk_at), walk)


func _blend_vector(key: String, at: float, walk: float) -> Vector3:
	if walk <= 0.0:
		return _sample(GaitData.RUN[key], at)
	if walk >= 1.0:
		return _sample(GaitData.WALK[key], at)
	return _sample(GaitData.RUN[key], at).lerp(_sample(GaitData.WALK[key], at), walk)


## Weich zwischen den Stützstellen einer Schleife (Catmull-Rom).
func _sample(table: Array, at: float) -> Variant:
	var count := table.size()
	var x := fposmod(at, 1.0) * count
	var i := int(x)
	var t := x - i
	var a: Variant = table[posmod(i - 1, count)]
	var b: Variant = table[i % count]
	var c: Variant = table[(i + 1) % count]
	var d: Variant = table[(i + 2) % count]
	return b + ((c - a) + (a * 2.0 - b * 5.0 + c * 4.0 - d + (b * 3.0 - a - c * 3.0 + d) * t) * t) * (0.5 * t)
