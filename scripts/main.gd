extends Node3D
## Hauptszene. Verbindet Touch-Steuerung und Figur und zeigt Version und Bildrate an.

## Erst einschwingen lassen, bevor Ruckler zählen.
const SETTLE_TIME := 4.0
const FADE_TIME := 0.25

var _version: String = ProjectSettings.get_setting("application/config/version")
var _time := 0.0
var _longest_frame := 0.0
var _target: Interactable = null
var _switching := false

@onready var _player: Player = $Player
@onready var _touch: TouchControls = $UI/Touch
@onready var _info: Label = $UI/Info
@onready var _hint: Label = $UI/Hint
@onready var _fade: ColorRect = $UI/Fade
@onready var _lander: Lander = $Lander
@onready var _quality: QualityGuard = $QualityGuard


func _ready() -> void:
	_touch.jump_pressed.connect(_player.request_jump)
	_touch.camera_pressed.connect(_player.toggle_camera)
	_touch.action_pressed.connect(_use)
	$Lander/DoorOutside.used.connect(_pass_door.bind(true))
	$Lander/DoorInside.used.connect(_pass_door.bind(false))
	print("MARS_READY")


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact"):
		_use()


func _process(delta: float) -> void:
	_find_target()
	# Beim Umschalten ist das Bild schwarz, ein Ruckler fällt dort nicht auf.
	_time = 0.0 if _quality.was_paused or _switching else _time + delta
	if _time > SETTLE_TIME:
		_longest_frame = maxf(_longest_frame, _quality.frame_time)
	_info.text = "Version %s  |  %d FPS  |  längster Ruckler %d ms  |  Kantenglättung %s" % [
		_version, Engine.get_frames_per_second(), roundi(_longest_frame * 1000.0),
		"an" if _quality.smooth_edges else "aus"]


func _find_target() -> void:
	_target = null if _switching else Interactable.nearest(get_tree(), _player.global_position)
	var text := _target.text if _target else ""
	if _touch.action != text:
		_touch.action = text
	_hint.text = "[E]  " + text
	_hint.visible = text != "" and not _touch.visible


func _use() -> void:
	if _target:
		_target.used.emit()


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
	for k in 3:  # der erste Aufbau des neuen Raums dauert länger
		await get_tree().process_frame
	await _fade_to(0.0)
	_switching = false


func _fade_to(alpha: float) -> void:
	var tween := create_tween()
	tween.tween_property(_fade, "color:a", alpha, FADE_TIME)
	await tween.finished
