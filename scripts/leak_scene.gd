class_name LeakScene
extends Node
## Startszene „Das Leck“: Man wacht in der Kapsel auf, in der Wand ist ein Loch. Wer es rechtzeitig mit
## dem Flicken aus dem Reparaturkasten abdeckt, überlebt. Sonst beginnt alles von vorn.
## Das Schwarzblenden übernimmt scripts/main.gd.

signal failed
signal sealed

## So viele Sekunden hat man, bis die Luft weg ist.
const TIME_LIMIT := 30.0
## Platz und Blickrichtung beim Aufwachen: Das Loch ist von Anfang an im Bild.
const WAKE_PLACE := Vector3(0.2, 0, 0.7)
const WAKE_TURN := deg_to_rad(24.0)
## So nah muss man an Kasten und Loch heran. Vom Platz beim Aufwachen aus reicht es noch nicht.
const REACH := 1.5
## So lange bleibt die Luke nach dem Abdichten noch zu, sonst trifft ein doppeltes Tippen gleich den Ausstieg.
const DOOR_DELAY := 1.5

enum State { WAITING, LEAKING, DEAD, SEALED }

@export var interior: CapsuleInterior
@export var player: Player
## Die Luke bleibt zu, bis das Loch dicht ist.
@export var door: Interactable

var state := State.WAITING

var _time := 0.0
var _tries := 0
var _skipped := false
var _patch: Patch
var _case := Interactable.new()
var _hole := Interactable.new()


func _ready() -> void:
	_patch = Patch.new(player)
	interior.add_child(_patch)
	for spot: Array in [[_case, CapsuleInterior.CASE_ANGLE], [_hole, CapsuleInterior.HOLE_ANGLE]]:
		var thing: Interactable = spot[0]
		thing.reach = REACH
		thing.needs_look = true
		thing.position = CapsuleInterior.at_wall(spot[1], 0.0, CapsuleInterior.WALL_RADIUS).origin
		interior.add_child(thing)
	_case.used.connect(_take_patch)
	_hole.used.connect(_seal.bind(false))
	_refresh()


func _process(delta: float) -> void:
	if state != State.LEAKING:
		return
	_time += delta
	if _time >= TIME_LIMIT:
		state = State.DEAD
		_refresh()
		failed.emit()


## Alles zurück auf Anfang, die Zeit steht noch.
func reset() -> void:
	if state == State.SEALED:
		return
	state = State.WAITING
	_time = 0.0
	_patch.put(Patch.Place.CASE, true)
	_refresh()


## Ab jetzt läuft die Zeit.
func start() -> void:
	if state == State.SEALED:
		return
	state = State.LEAKING
	_tries += 1
	_refresh()


## Nur zum Testen: Das Loch ist sofort dicht.
func skip() -> void:
	if state == State.SEALED:
		return
	_skipped = true
	_seal(true)


## Für die Anzeige oben links, nur zum Testen.
func describe() -> String:
	match state:
		State.LEAKING, State.DEAD:
			return "Versuch %d, noch %d s" % [_tries, ceili(maxf(TIME_LIMIT - _time, 0.0))]
		State.SEALED when _skipped:
			return "Startszene übersprungen"
		State.SEALED:
			return ("Versuch %d, Loch dicht nach %.1f s" % [_tries, _time]).replace(".", ",")
	return ""


func _take_patch() -> void:
	_patch.put(Patch.Place.HAND)
	_refresh()


func _seal(at_once: bool) -> void:
	state = State.SEALED
	_patch.put(Patch.Place.HOLE, at_once)
	_refresh()
	sealed.emit()
	if not at_once:
		await get_tree().create_timer(DOOR_DELAY).timeout
	door.enabled = true


func _refresh() -> void:
	_case.enabled = state == State.LEAKING and _patch.place == Patch.Place.CASE
	_hole.enabled = state == State.LEAKING and _patch.place == Patch.Place.HAND
	door.enabled = false
