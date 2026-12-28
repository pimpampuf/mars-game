class_name Suit
extends Node
## Die Luft im Anzug: wird draußen weniger, füllt sich in Räumen und am Sauerstoffgerät. Dazu gehören Atem,
## Warnung und trübe Sicht. Ist sie alle, wird man ohnmächtig (scripts/main.gd bringt einen zurück).

signal fainted

## Sekunden, die ein voller Tank im Gehen reicht: am Anfang und mit dem Sauerstoffgerät.
const SMALL_TANK := 180.0
const LARGE_TANK := 360.0
const SPRINT_USE := 2.0
const REFILL_TIME := 2.0
const WARN := 60.0
const DANGER := 25.0

@export var player: Player
@export var vision: Vision

var capacity := SMALL_TANK
var air := SMALL_TANK
## Draußen im Freien. Sonst füllt sich der Tank.
var outside := false
## Steht am Sauerstoffgerät.
var at_source := false
## Vorher ist die Luft noch kein Thema (Startszene).
var active := false

var _next_beep := 0.0
var _filling := false


func _process(delta: float) -> void:
	if not active:
		return
	if outside and not at_source:
		_filling = false
		if not player.frozen:
			air = maxf(air - delta * (SPRINT_USE if player.is_sprinting() else 1.0), 0.0)
	elif air < capacity:
		if not _filling and air < capacity - 5.0:
			Sound.play("air_fill")
		_filling = true
		air = minf(air + capacity / REFILL_TIME * delta, capacity)
	_warn(delta)
	if air <= 0.0:
		active = false
		Sound.stop("breath_heavy", 0.4)
		Sound.stop("heartbeat", 1.5)
		Sound.play("faint")
		fainted.emit()


func refill() -> void:
	air = capacity
	active = true
	_next_beep = 0.0


func share() -> float:
	return air / capacity


func _warn(delta: float) -> void:
	var need := clampf(1.0 - air / DANGER, 0.0, 1.0) if outside else 0.0
	vision.blur = need * need * 0.8
	vision.dark = need * 0.85
	player.sway = need * 0.7
	player.pace = lerpf(1.0, 0.75, need)
	Sound.loop("breath_heavy", float(need > 0.0), 1.0)
	Sound.loop("heartbeat", need, 0.5)
	if not outside or air > WARN:
		_next_beep = 0.0
		return
	_next_beep -= delta
	if _next_beep <= 0.0:
		_next_beep = 3.0 if air < DANGER else 10.0
		Sound.play("air_low")
