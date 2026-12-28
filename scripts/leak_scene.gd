class_name LeakScene
extends Node
## Startszene „Das Leck“: Man wacht in der Kapsel auf, in der Wand ist ein Loch. Wer es rechtzeitig mit
## dem Flicken aus dem Reparaturkasten abdeckt, überlebt. Sonst beginnt alles von vorn.
## Licht, Ton und Schäden macht scripts/cabin_alarm.gd, das Schwarzblenden scripts/main.gd.

signal failed
signal sealed

## So viele Sekunden hat man, bis die Luft weg ist.
const TIME_LIMIT := 30.0
## Platz und Blickrichtung beim Aufwachen: Das Loch ist von Anfang an im Bild.
const WAKE_PLACE := Vector3(0.2, 0, 0.7)
const WAKE_TURN := deg_to_rad(24.0)
## So nah muss man an Kasten und Loch heran. Vom Platz beim Aufwachen aus reicht es noch nicht.
const REACH := 1.5
## Zum Schluss verschwimmt die Sicht, und man wird bis auf dieses Tempo langsamer.
const SLOWEST := 0.5
## So lange bleibt die Luke nach dem Abdichten noch zu, sonst trifft ein doppeltes Tippen gleich den Ausstieg.
const DOOR_DELAY := 2.5

enum State { WAITING, LEAKING, DEAD, SEALED }

@export var interior: CapsuleInterior
@export var player: Player
@export var vision: Vision
## Die Luke bleibt zu, bis das Loch dicht ist.
@export var door: Interactable

var state := State.WAITING

var _time := 0.0
var _tries := 0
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
	interior.alarm.hear_from(player.global_position)
	var fading := smoothstep(CabinAlarm.CHOKING, TIME_LIMIT, _time)
	vision.blur = fading
	vision.dark = 0.12 + 0.75 * fading * fading + 0.06 * sin(_time * 5.0) * fading
	player.pace = lerpf(1.0, SLOWEST, minf(fading * 1.6, 1.0))
	player.sway = fading
	if _time >= TIME_LIMIT:
		state = State.DEAD
		_refresh()
		Sound.stop_all(0.3)
		Sound.play("gasp")
		failed.emit()


## Alles zurück auf Anfang, die Zeit steht noch.
func reset() -> void:
	if state == State.SEALED:
		return
	state = State.WAITING
	_time = 0.0
	_patch.put(Patch.Place.CASE, true)
	interior.alarm.reset()
	_clear_senses()
	_refresh()


## Ab jetzt läuft die Zeit.
func start() -> void:
	if state == State.SEALED:
		return
	state = State.LEAKING
	_tries += 1
	interior.alarm.start(TIME_LIMIT)
	vision.wake_up()
	player.shake(0.8)
	_refresh()


## Nur zum Testen: Das Loch ist sofort dicht.
func skip() -> void:
	if state == State.SEALED:
		return
	_seal(true)


## Wie oft man aufgewacht ist, bis das Loch dicht war.
func tries() -> int:
	return _tries


## Beim Laden eines Spielstands: Das Loch ist schon lange dicht.
func restore(count: int) -> void:
	_tries = count
	state = State.SEALED
	_patch.put(Patch.Place.HOLE, true)
	interior.alarm.recover(true)
	_clear_senses()
	_refresh()
	door.enabled = true


func _take_patch() -> void:
	_patch.put(Patch.Place.HAND)
	Sound.play("patch_take")
	_refresh()


func _seal(at_once: bool) -> void:
	state = State.SEALED
	_patch.put(Patch.Place.HOLE, at_once)
	interior.alarm.recover(at_once)
	_clear_senses()
	if not at_once:
		Sound.play("patch_slap")
		Sound.play("patch_seal")
		player.shake(0.35)
	_refresh()
	sealed.emit()
	if not at_once:
		await get_tree().create_timer(DOOR_DELAY).timeout
	door.enabled = true


func _clear_senses() -> void:
	vision.blur = 0.0
	vision.dark = 0.0
	player.pace = 1.0
	player.sway = 0.0


func _refresh() -> void:
	_case.enabled = state == State.LEAKING and _patch.place == Patch.Place.CASE
	_hole.enabled = state == State.LEAKING and _patch.place == Patch.Place.HAND
	door.enabled = false
