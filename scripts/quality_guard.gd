class_name QualityGuard
extends Node
## Misst die echte Bilddauer und schaltet die Kantenglättung ab, wenn das Spiel länger
## ruckelt. Hilft das nichts (z. B. begrenzt der Stromsparmodus Safari auf 30 Bilder),
## kommt sie zurück.
## Nicht über scaling_3d_scale sparen: Im Compatibility-Renderer wird die Sonne dann grau.

const TARGET_FPS := 52.0
const WARM_UP := 6.0
const WINDOW := 4.0
const PAUSE_TIME := 1.0

var smooth_edges := true
## Echte Dauer des letzten Bilds in Sekunden. Godots delta ist bei rund 0,14 s gedeckelt.
var frame_time := 0.0
## Der Tab war im Hintergrund, das letzte Bild ist kein Ruckler.
var was_paused := false

var _last_tick := 0
var _time := -WARM_UP
var _frames := 0
var _fps_with_smoothing := 0.0
var _done := false


func _ready() -> void:
	_last_tick = Time.get_ticks_usec()
	_set_smooth_edges(true)


func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	frame_time = (now - _last_tick) / 1e6
	_last_tick = now
	was_paused = frame_time > PAUSE_TIME
	if was_paused:
		_restart()
	elif not _done:
		_measure()


func _measure() -> void:
	_time += frame_time
	if _time < 0.0:
		return
	_frames += 1
	if _time < WINDOW:
		return
	var fps := _frames / _time
	_restart()
	if smooth_edges:
		if fps < TARGET_FPS:
			_fps_with_smoothing = fps
			_set_smooth_edges(false)
	else:
		if fps < _fps_with_smoothing * 1.1:
			_set_smooth_edges(true)
		_done = true


func _restart() -> void:
	_time = -1.0
	_frames = 0


func _set_smooth_edges(enabled: bool) -> void:
	smooth_edges = enabled
	get_viewport().msaa_3d = Viewport.MSAA_2X if enabled else Viewport.MSAA_DISABLED
