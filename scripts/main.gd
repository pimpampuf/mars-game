extends Node3D
## Vorläufige Hauptszene: Die Kamera fährt von selbst über das Gelände.
## Ein Tipp (oder Mausklick) wechselt zwischen Überblick und Bodennähe.

const EYE_HEIGHT := 1.7
const GROUND_SPEED := 7.0
const ORBIT_SPEED := 0.06
## Erst einschwingen lassen, bevor der FPS-Tiefstwert zählt.
const SETTLE_TIME := 3.0

var _version: String = ProjectSettings.get_setting("application/config/version")
var _ground := false
var _time := 0.0
var _path_angle := 0.0
var _lowest_fps := 0

@onready var _terrain: Terrain = $Terrain
@onready var _camera: Camera3D = $Camera
@onready var _info: Label = $UI/Info


func _ready() -> void:
	_move_camera(0.0)
	print("MARS_READY")


func _process(delta: float) -> void:
	_time += delta
	_move_camera(delta)
	var fps := int(Engine.get_frames_per_second())
	if _time > SETTLE_TIME:
		_lowest_fps = fps if _lowest_fps == 0 else mini(_lowest_fps, fps)
	_info.text = "Version %s - %s\nFPS: %d (Tiefstwert: %s)\nDreiecke: %d Tsd.\nTippen: Kamera wechseln" % [
		_version,
		"Bodennähe" if _ground else "Überblick",
		fps,
		str(_lowest_fps) if _lowest_fps > 0 else "...",
		RenderingServer.get_rendering_info(
				RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000,
	]


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_ground = not _ground
		_time = 0.0
		_lowest_fps = 0
		_move_camera(0.0)


func _move_camera(delta: float) -> void:
	if _ground:
		var radius := _path_radius(_path_angle)
		_path_angle += GROUND_SPEED / radius * delta
		var here := _path_point(_path_angle)
		var ahead := _path_point(_path_angle + 14.0 / radius)
		_camera.look_at_from_position(here, ahead)
	else:
		_path_angle += ORBIT_SPEED * delta
		var pos := Vector3(cos(_path_angle) * 430.0, 0.0, sin(_path_angle) * 430.0)
		pos.y = _terrain.get_height(pos.x, pos.z) + 95.0
		_camera.look_at_from_position(pos, Vector3(0.0, 0.0, 0.0))


func _path_radius(angle: float) -> float:
	return 210.0 + sin(angle * 3.0) * 70.0


func _path_point(angle: float) -> Vector3:
	var radius := _path_radius(angle)
	var x := cos(angle) * radius
	var z := sin(angle) * radius
	return Vector3(x, _terrain.get_height(x, z) + EYE_HEIGHT, z)
