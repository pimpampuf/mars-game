class_name QualityGuard
extends Node
## Misst die echte Bilddauer und spart der Reihe nach an der Grafik, wenn das Spiel länger ruckelt:
## erst die Kantenglättung, dann die Auflösung. Was nichts bringt, kommt zurück (z. B. begrenzt
## der Stromsparmodus Safari auf 30 Bilder).
## Nicht über scaling_3d_scale sparen: Im Compatibility-Renderer wird die Sonne dann grau.

const TARGET_FPS := 52.0
const WARM_UP := 6.0
const WINDOW := 4.0
const PAUSE_TIME := 1.0
const FEATURES: Array[String] = ["Kantenglättung", "volle Auflösung"]
## So viel kleiner wird das Bild je Richtung, wenn gespart werden muss.
const LOW_RESOLUTION := 0.7

## Echte Dauer des letzten Bilds in Sekunden. Godots delta ist bei rund 0,14 s gedeckelt.
var frame_time := 0.0
## Der Tab war im Hintergrund, das letzte Bild ist kein Ruckler.
var was_paused := false

## Solange nicht messen, zum Beispiel wenn kurz etwas Teures zu sehen ist.
var paused := false

var _last_tick := 0
var _time := -WARM_UP
var _frames := 0
var _off: Array[String] = []
var _next := 0  # daran wird als Nächstes gespart
var _trying := false
var _fps_before := 0.0


func _ready() -> void:
	_last_tick = Time.get_ticks_usec()
	_switch(0, true)


func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	frame_time = (now - _last_tick) / 1e6
	_last_tick = now
	was_paused = frame_time > PAUSE_TIME
	if was_paused or paused:
		_restart()
	elif _next < FEATURES.size():
		_measure()


## Für die Anzeige oben links.
func describe() -> String:
	return "Grafik voll" if _off.is_empty() else "ohne " + ", ".join(_off)


func _measure() -> void:
	_time += frame_time
	if _time < 0.0:
		return
	_frames += 1
	if _time < WINDOW:
		return
	var fps := _frames / _time
	_restart()
	if _trying:
		_trying = false
		if fps < _fps_before * 1.1:
			_switch(_next, true)
		_next += 1
	elif fps < TARGET_FPS:
		_trying = true
		_fps_before = fps
		_switch(_next, false)


func _restart() -> void:
	_time = -1.0
	_frames = 0


func _switch(feature: int, enabled: bool) -> void:
	_off.erase(FEATURES[feature])
	if not enabled:
		_off.append(FEATURES[feature])
	match feature:
		0: get_viewport().msaa_3d = Viewport.MSAA_2X if enabled else Viewport.MSAA_DISABLED
		1: _set_resolution(1.0 if enabled else LOW_RESOLUTION)


## Godot fragt den Browser in jedem Bild, wie viele Bildpunkte auf einen Punkt der Seite kommen,
## und passt das Bild daran an. Hier antwortet stattdessen das Spiel.
func _set_resolution(share: float) -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("""
			window.realPixelRatio = window.realPixelRatio || window.devicePixelRatio;
			Object.defineProperty(window, 'devicePixelRatio',
					{configurable: true, get: () => window.realPixelRatio * %f});
		""" % share, true)
