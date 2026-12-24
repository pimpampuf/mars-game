extends Node3D
## Hauptszene. Verbindet Touch-Steuerung und Figur, blendet zwischen den Orten um und zeigt Version und
## Bildrate an.

## Erst einschwingen lassen, bevor Ruckler zählen.
const SETTLE_TIME := 4.0
const FADE_TIME := 0.25
## So lange bleibt es nach dem Tod schwarz.
const DEATH_TIME := 0.6

var _version: String = ProjectSettings.get_setting("application/config/version")
var _time := 0.0
var _longest_frame := 0.0
var _target: Interactable = null
## Das Bild ist gerade schwarz oder wird es, so lange lässt sich nichts benutzen.
var _switching := true

@onready var _player: Player = $Player
@onready var _touch: TouchControls = $UI/Touch
@onready var _info: Label = $UI/Info
@onready var _hint: Label = $UI/Hint
@onready var _fade: ColorRect = $UI/Fade
@onready var _start: StartScreen = $UI/Start
@onready var _skip: TestButton = $UI/Skip
@onready var _lander: Lander = $Lander
@onready var _leak: LeakScene = $Leak
@onready var _quality: QualityGuard = $QualityGuard


func _ready() -> void:
	_touch.jump_pressed.connect(_player.request_jump)
	_touch.camera_pressed.connect(_player.toggle_camera)
	_touch.action_pressed.connect(_use)
	$Lander/DoorOutside.used.connect(_pass_door.bind(true))
	$Lander/DoorInside.used.connect(_pass_door.bind(false))
	_start.started.connect(_wake_up)
	_leak.failed.connect(_die)
	_leak.sealed.connect(_skip.hide)
	_skip.pressed.connect(_skip_leak)
	_prepare()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact"):
		_use()


func _process(delta: float) -> void:
	_find_target()
	# Beim Umschalten ist das Bild schwarz, ein Ruckler fällt dort nicht auf.
	_time = 0.0 if _quality.was_paused or _switching else _time + delta
	if _time > SETTLE_TIME:
		_longest_frame = maxf(_longest_frame, _quality.frame_time)
	_info.text = "Version %s  |  %d FPS  |  längster Ruckler %d ms  |  %s\n%s" % [
		_version, Engine.get_frames_per_second(), roundi(_longest_frame * 1000.0), _quality.describe(), _leak.describe()]


func _find_target() -> void:
	_target = null if _switching else Interactable.nearest(get_tree(), _player.global_position, _player.look_direction())
	var text := _target.text if _target else ""
	if _touch.action != text:
		_touch.action = text
	_hint.text = "[E]  " + text
	_hint.visible = text != "" and not _touch.visible


func _use() -> void:
	if _target and not _switching:
		_target.used.emit()


## Zeichnet hinter dem schwarzen Bild erst draußen, dann drinnen. So entstehen der Schatten der Kapsel
## und alle Shader schon beim Laden, nicht erst beim Aussteigen.
func _prepare() -> void:
	_player.frozen = true
	_fade.color.a = 1.0
	await _wait_frames(3)
	_lander.show_interior(true)
	_touch.indoors = true
	_lie_down()
	await _wait_frames(3)
	_start.open()
	_skip.visible = true
	print("MARS_READY")


## Zurück zum Aufwachen, alles in der Startszene auf Anfang.
func _lie_down() -> void:
	_player.enter_room($Lander/Interior, LeakScene.WAKE_PLACE, LeakScene.WAKE_TURN)
	_leak.reset()


func _wake_up() -> void:
	_player.frozen = false
	_leak.start()
	await _fade_to(0.0)
	_switching = false


func _die() -> void:
	_switching = true
	_player.frozen = true
	await _fade_to(1.0)
	_lie_down()
	await get_tree().create_timer(DEATH_TIME).timeout
	_wake_up()


func _skip_leak() -> void:
	_leak.skip()
	if _start.visible:
		_start.visible = false
		_wake_up()


## Blendet kurz ab, wechselt zwischen Kapsel und draußen und blendet wieder auf.
func _pass_door(going_in: bool) -> void:
	_switching = true
	await _fade_to(1.0)
	_lander.show_interior(going_in)
	_touch.indoors = going_in
	if going_in:
		_player.enter_room($Lander/Interior)
	else:
		_player.leave_room(_lander.exit_position(), _lander.global_rotation.y)
	await _wait_frames(3)  # der erste Aufbau des neuen Raums dauert länger
	await _fade_to(0.0)
	_switching = false


func _wait_frames(count: int) -> void:
	for k in count:
		await get_tree().process_frame


func _fade_to(alpha: float) -> void:
	var tween := create_tween()
	tween.tween_property(_fade, "color:a", alpha, FADE_TIME)
	await tween.finished
