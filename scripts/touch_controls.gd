class_name TouchControls
extends Control
## Touch-Steuerung: links Joystick, rechts wischen zum Umsehen, dazu Knöpfe.
## Wer mit dem Daumen auf einem Knopf bleibt, kann sich damit trotzdem umsehen.

signal jump_pressed
signal camera_pressed

const STICK_RADIUS := 95.0
const KNOB_RADIUS := 42.0
const STICK_DEAD_ZONE := 0.12
const STICK_AREA := 0.42  # linker Anteil des Bildschirms
const NO_FINGER := -0x7FFFFFFF  # Safari vergibt beliebige Fingernummern

const FILL := Color(1, 1, 1, 0.14)
const FILL_ACTIVE := Color(1, 0.62, 0.3, 0.5)
const LINE := Color(1, 1, 1, 0.55)

## Laufrichtung, Länge 0 bis 1. y = -1 heißt vorwärts.
var move := Vector2.ZERO
var sprint := false
## Aufschrift des Knopfs zum Benutzen. Leer heißt, dass es ihn gerade nicht gibt.
var action := "":
	set(value):
		action = value
		queue_redraw()
## Dieser Knopf wirkt erst, wenn man ihn hält.
var action_needs_hold := false
## In Räumen gibt es kein Springen, Sprinten und keinen Kamerawechsel.
var indoors := false:
	set(value):
		indoors = value
		sprint = false
		queue_redraw()

## Der Finger liegt noch auf dem Knopf zum Benutzen.
var action_held := false
## Seit dem letzten Bild angetippt, auch wenn der Finger schon wieder weg ist.
var _action_tapped := false
## Mit einem Teil in den Händen kann man nicht sprinten.
var loaded := false:
	set(value):
		loaded = value
		sprint = false
		queue_redraw()

var _action_finger := NO_FINGER
var _look := Vector2.ZERO
var _stick_finger := NO_FINGER
var _stick_center := Vector2.ZERO
var _look_fingers := {}  # Finger -> letzte Position
var _jump_finger := NO_FINGER
var _last_size := Vector2.ZERO


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	visible = DisplayServer.is_touchscreen_available()
	_last_size = size
	resized.connect(_on_resized)
	_release_all()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_release_all()


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		visible = true
		if event.pressed:
			_press(event.index, event.position)
		else:
			_release(event.index)
		queue_redraw()
	elif event is InputEventScreenDrag:
		if event.index == _stick_finger:
			_move_stick(event.position)
			queue_redraw()
		elif _look_fingers.has(event.index):
			# event.relative vermischt im Browser die Finger, deshalb selbst rechnen.
			_look += event.position - _look_fingers[event.index]
			_look_fingers[event.index] = event.position
	elif event is InputEventKey or event is InputEventMouseButton:
		visible = false  # am PC stören die Knöpfe nur


## Beim Drehen des Geräts alle Finger loslassen. Senkt QualityGuard die Auflösung, ändert sich die
## Größe durch Runden nur um ein paar Punkte, dann läuft die Figur weiter.
func _on_resized() -> void:
	if size.distance_to(_last_size) > 20.0:
		_release_all()
	_last_size = size
	queue_redraw()


## Liefert die Wischbewegung seit dem letzten Aufruf.
func take_look() -> Vector2:
	var result := _look
	_look = Vector2.ZERO
	return result


## Ob seit dem letzten Aufruf auf den Knopf getippt wurde.
func take_tap() -> bool:
	var result := _action_tapped
	_action_tapped = false
	return result


func _press(finger: int, pos: Vector2) -> void:
	if action != "" and _hits(pos, _action_center(), 66.0):
		_action_finger = finger
		action_held = true
		_action_tapped = true
		_look_fingers[finger] = pos
	elif not indoors and _hits(pos, _camera_center(), 48.0):
		camera_pressed.emit()
	elif not indoors and _hits(pos, _jump_center(), 72.0):
		_jump_finger = finger
		_look_fingers[finger] = pos
		jump_pressed.emit()
	elif not indoors and not loaded and _hits(pos, _sprint_center(), 56.0):
		sprint = not sprint
		_look_fingers[finger] = pos
	elif pos.x < size.x * STICK_AREA:
		if _stick_finger == NO_FINGER:
			_stick_finger = finger
			_stick_center = pos  # der Joystick kommt zum Daumen
	else:
		_look_fingers[finger] = pos


func _release(finger: int) -> void:
	_look_fingers.erase(finger)
	if finger == _action_finger:
		_action_finger = NO_FINGER
		action_held = false
	if finger == _jump_finger:
		_jump_finger = NO_FINGER
	if finger == _stick_finger:
		_stick_finger = NO_FINGER
		_stick_center = _stick_rest()
		move = Vector2.ZERO
		sprint = false


func _release_all() -> void:
	_look_fingers.clear()
	_look = Vector2.ZERO
	_jump_finger = NO_FINGER
	_action_finger = NO_FINGER
	action_held = false
	_release(_stick_finger)
	_stick_center = _stick_rest()
	queue_redraw()


func _move_stick(pos: Vector2) -> void:
	var offset := ((pos - _stick_center) / STICK_RADIUS).limit_length(1.0)
	var strength := inverse_lerp(STICK_DEAD_ZONE, 1.0, offset.length())
	move = offset.normalized() * maxf(strength, 0.0)


func _hits(pos: Vector2, center: Vector2, radius: float) -> bool:
	return pos.distance_to(center) < radius * 1.15


func _stick_rest() -> Vector2:
	return Vector2(190.0, size.y - 200.0)


func _jump_center() -> Vector2:
	return size - Vector2(150.0, 175.0)


func _sprint_center() -> Vector2:
	return size - Vector2(310.0, 120.0)


func _action_center() -> Vector2:
	return size - Vector2(330.0, 285.0)


func _camera_center() -> Vector2:
	return Vector2(size.x - 100.0, 100.0)


func _draw() -> void:
	draw_circle(_stick_center, STICK_RADIUS, FILL, true, -1.0, true)
	draw_circle(_stick_center, STICK_RADIUS, LINE, false, 2.5, true)
	draw_circle(_stick_center + move * STICK_RADIUS, KNOB_RADIUS,
			FILL_ACTIVE if _stick_finger != NO_FINGER else LINE, true, -1.0, true)
	if action != "":
		_draw_button(_action_center(), 66.0, action, true)
		if action_needs_hold:
			draw_string(get_theme_default_font(), _action_center() + Vector2(-66.0, 30.0), "halten",
					HORIZONTAL_ALIGNMENT_CENTER, 132.0, 16, Color(1, 1, 1, 0.8))
	if indoors:
		return
	_draw_button(_jump_center(), 72.0, "Springen", _jump_finger != NO_FINGER)
	if not loaded:
		_draw_button(_sprint_center(), 56.0, "Sprint", sprint)
	_draw_button(_camera_center(), 48.0, "Kamera", false)


func _draw_button(center: Vector2, radius: float, text: String, active: bool) -> void:
	draw_circle(center, radius, FILL_ACTIVE if active else FILL, true, -1.0, true)
	draw_circle(center, radius, LINE, false, 2.5, true)
	var font := get_theme_default_font()
	var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
	var font_size := mini(20, int(20.0 * (radius * 2.0 - 14.0) / wide))
	draw_string(font, center + Vector2(-radius, 7.0), text, HORIZONTAL_ALIGNMENT_CENTER, radius * 2.0, font_size)
