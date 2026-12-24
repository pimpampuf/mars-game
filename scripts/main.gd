extends Node3D
## Hauptszene. Verbindet Touch-Steuerung und Figur und zeigt Version und Bildrate an.

## Erst einschwingen lassen, bevor Ruckler zählen.
const SETTLE_TIME := 4.0

var _version: String = ProjectSettings.get_setting("application/config/version")
var _time := 0.0
var _longest_frame := 0.0

@onready var _player: Player = $Player
@onready var _touch: TouchControls = $UI/Touch
@onready var _info: Label = $UI/Info
@onready var _quality: QualityGuard = $QualityGuard


func _ready() -> void:
	_touch.jump_pressed.connect(_player.request_jump)
	_touch.camera_pressed.connect(_player.toggle_camera)
	print("MARS_READY")


func _process(delta: float) -> void:
	_time = 0.0 if _quality.was_paused else _time + delta
	if _time > SETTLE_TIME:
		_longest_frame = maxf(_longest_frame, _quality.frame_time)
	_info.text = "Version %s  |  %d FPS  |  längster Ruckler %d ms  |  Kantenglättung %s" % [
		_version, Engine.get_frames_per_second(), roundi(_longest_frame * 1000.0),
		"an" if _quality.smooth_edges else "aus"]
