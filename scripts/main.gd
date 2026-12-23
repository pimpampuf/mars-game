extends Node3D
## Hauptszene. Verbindet Touch-Steuerung und Figur und zeigt Version und Bildrate an.

## Erst einschwingen lassen, bevor der FPS-Tiefstwert zählt.
const SETTLE_TIME := 4.0

var _version: String = ProjectSettings.get_setting("application/config/version")
var _time := 0.0
var _lowest_fps := 0

@onready var _player: Player = $Player
@onready var _touch: TouchControls = $UI/Touch
@onready var _info: Label = $UI/Info


func _ready() -> void:
	_touch.jump_pressed.connect(_player.request_jump)
	_touch.camera_pressed.connect(_player.toggle_camera)
	print("MARS_READY")


func _process(delta: float) -> void:
	_time += delta
	var fps := int(Engine.get_frames_per_second())
	if _time > SETTLE_TIME:
		_lowest_fps = fps if _lowest_fps == 0 else mini(_lowest_fps, fps)
	_info.text = "Version %s\nFPS: %d (Tiefstwert: %s)" % [
		_version, fps, str(_lowest_fps) if _lowest_fps > 0 else "..."]
