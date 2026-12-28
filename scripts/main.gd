extends Node3D
## Hauptszene. Verbindet Touch-Steuerung und Figur, blendet zwischen den Orten um, lädt und speichert und
## zeigt Version und Bildrate an.

## Erst einschwingen lassen, bevor Ruckler zählen.
const SETTLE_TIME := 4.0
const FADE_TIME := 0.25
## So lange bleibt es nach dem Tod schwarz.
const DEATH_TIME := 1.1
const FAINT_TIME := 1.6

var _version: String = ProjectSettings.get_setting("application/config/version")
var _time := 0.0
var _longest_frame := 0.0
var _target: Interactable = null
## Wie lange der Knopf schon gehalten wird.
var _held := 0.0
var _used_up := false  # erst loslassen, bevor er wieder zählt
## Das Bild ist gerade schwarz oder wird es, so lange lässt sich nichts benutzen.
var _switching := true
## Der Raum, in dem man ist: Lander oder Habitat, sonst null.
var _building: Node3D = null
var _played := 0.0
var _faints := 0

@onready var _player: Player = $Player
@onready var _touch: TouchControls = $UI/Touch
@onready var _info: Label = $UI/Info
@onready var _hint: Label = $UI/Hint
@onready var _fade: ColorRect = $UI/Fade
@onready var _start: StartScreen = $UI/Start
@onready var _end: EndScreen = $UI/End
@onready var _skip: TestButton = $UI/Skip
@onready var _hud: Hud = $UI/Hud
@onready var _radio: Radio = $Radio
@onready var _suit: Suit = $Suit
@onready var _lander: Lander = $Lander
@onready var _habitat: Habitat = $Habitat
@onready var _leak: LeakScene = $Leak
@onready var _mission: Mission = $Mission
@onready var _quality: QualityGuard = $QualityGuard


func _ready() -> void:
	_touch.jump_pressed.connect(_player.request_jump)
	_touch.camera_pressed.connect(_player.toggle_camera)
	$Lander/DoorOutside.used.connect(_pass_door.bind(_lander, true))
	$Lander/DoorInside.used.connect(_pass_door.bind(_lander, false))
	_habitat.door_outside.used.connect(_pass_door.bind(_habitat, true))
	_habitat.door_inside.used.connect(_pass_door.bind(_habitat, false))
	_habitat.bed.used.connect(_sleep)
	_start.started.connect(_begin)
	_leak.failed.connect(_die)
	_leak.sealed.connect(_on_sealed)
	_suit.fainted.connect(_faint)
	_mission.progressed.connect(_save)
	_skip.pressed.connect(_skip_leak)
	_prepare()


func _process(delta: float) -> void:
	_find_target()
	_use_target(delta)
	_quality.paused = $Vision/Rect.is_active()
	if not _switching:
		_played += delta
	_suit.outside = _building == null
	# Beim Umschalten ist das Bild schwarz, ein Ruckler fällt dort nicht auf.
	_time = 0.0 if _quality.was_paused or _switching else _time + delta
	if _time > SETTLE_TIME:
		_longest_frame = maxf(_longest_frame, _quality.frame_time)
	_info.text = "%s  |  %d FPS  |  Ruckler %d ms  |  %s" % [
		_version, Engine.get_frames_per_second(), roundi(_longest_frame * 1000.0), _quality.describe()]


func _find_target() -> void:
	var before := _target
	_target = null if _switching or _player.frozen else Interactable.nearest(get_tree(), _player.global_position, _player.look_direction())
	if _target != before:
		_held = 0.0
	var text := _target.text if _target else ""
	_touch.action_needs_hold = _target != null and _target.hold > 0.0
	if _touch.action != text:
		_touch.action = text
	_hint.text = "[E]  " + text + ("  (halten)" if _target and _target.hold > 0.0 else "")
	_hint.visible = text != "" and not _touch.visible


## Manches geht mit einmal Drücken, für anderes muss man den Knopf halten.
func _use_target(delta: float) -> void:
	var pressing := Input.is_action_pressed("interact") or _touch.action_held
	# Ein sehr kurzes Tippen zählt auch dann, wenn es zwischen zwei Bilder fällt.
	if _touch.take_tap() or Input.is_action_just_pressed("interact"):
		pressing = true
	if not pressing:
		_used_up = false
	var working := false
	if pressing and _target and not _used_up:
		_held += delta
		working = _target.hold > 0.0
		if _held >= _target.hold:
			_held = 0.0
			_used_up = true
			_target.used.emit()
	else:
		_held = 0.0
	_hud.progress = _held / _target.hold if working and _target else 0.0
	Sound.loop("work", float(working and _held > 0.0), 0.08)


## Zeichnet hinter dem schwarzen Bild erst draußen, dann beide Räume. So entstehen der Schatten der Kapsel
## und alle Shader schon beim Laden, nicht erst beim Aussteigen.
func _prepare() -> void:
	_player.frozen = true
	_fade.color.a = 1.0
	_hud.visible = false
	await _wait_frames(3)
	_habitat.show_interior(true)
	_player.enter_room(_habitat.room)
	await _wait_frames(3)
	_habitat.show_interior(false)
	_enter(_lander, true)
	_lie_down()
	await _wait_frames(3)
	_start.open(not SaveGame.read().is_empty())
	_skip.visible = _is_testing()
	print("MARS_READY")


## Mit ?test hinter der Adresse gibt es einen Knopf zum Überspringen.
func _is_testing() -> bool:
	if OS.has_feature("web"):
		var found: Variant = JavaScriptBridge.eval("location.search.includes('test') ? 1 : 0", true)
		return found != null and int(found) == 1
	return OS.is_debug_build() and "--skip-button" in OS.get_cmdline_user_args()


func _begin(resume: bool) -> void:
	if resume:
		_resume(SaveGame.read())
	else:
		SaveGame.erase()
		_wake_up()


func _resume(data: Dictionary) -> void:
	_played = data["played"]
	_faints = int(data["faints"])
	_leak.restore(int(data["tries"]))
	_mission.from_save(data)
	_suit.refill()
	_show_hud()
	_player.enter_room(_lander.room())
	_player.frozen = false
	_listen()
	await _fade_to(0.0)
	_switching = false


func _save() -> void:
	var data := _mission.to_save()
	data.merge({"played": _played, "faints": _faints, "tries": _leak.tries()})
	SaveGame.write(data)


## Zurück zum Aufwachen, alles in der Startszene auf Anfang.
func _lie_down() -> void:
	_player.enter_room(_lander.room(), LeakScene.WAKE_PLACE, LeakScene.WAKE_TURN)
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


func _on_sealed() -> void:
	_skip.hide()
	if not _start.visible:
		_mission.begin()
		await get_tree().create_timer(LeakScene.DOOR_DELAY).timeout
		_suit.refill()
		_show_hud()


func _show_hud() -> void:
	_hud.visible = true
	_hud.show_air = true


func _skip_leak() -> void:
	if _start.visible:
		_start.visible = false
		_player.frozen = false
		_fade_to(0.0)
		_switching = false
	_leak.skip()


## Blendet kurz ab, wechselt zwischen drinnen und draußen und blendet wieder auf.
func _pass_door(building: Node3D, going_in: bool) -> void:
	_switching = true
	_mission.drop_carried()
	Sound.play("hatch")
	await _fade_to(1.0)
	_enter(building, going_in)
	if going_in:
		_player.enter_room(building.room if building is Habitat else _lander.room())
	else:
		_player.leave_room(building.exit_position(), building.global_rotation.y)
	await _wait_frames(3)  # der erste Aufbau des neuen Raums dauert länger
	await _fade_to(0.0)
	_switching = false


func _enter(building: Node3D, going_in: bool) -> void:
	building.show_interior(going_in)
	_building = building if going_in else null
	_touch.indoors = going_in
	_listen()


## Geräusche der Umgebung, je nachdem, wo man ist.
func _listen() -> void:
	if _mission.step == Mission.Step.LEAK:
		return
	Sound.loop("wind", float(_building == null), 0.8)
	Sound.loop("breath_calm", float(_building == null), 1.5)
	Sound.loop("music_mars", 1.0 if _building == null else 0.35, 4.0)
	Sound.loop("capsule_hum", float(_building == _lander), 0.8)
	Sound.loop("habitat_hum", float(_building == _habitat), 0.8)


## Keine Luft mehr: Man wacht in der Kapsel wieder auf, das getragene Teil bleibt liegen.
func _faint() -> void:
	_switching = true
	_player.frozen = true
	_faints += 1
	_radio.clear()
	await _fade_to(1.0, 1.2)
	_mission.drop_carried()
	Sound.stop_all(0.6)
	await get_tree().create_timer(FAINT_TIME).timeout
	_enter(_lander, true)
	_player.enter_room(_lander.room())
	_player.frozen = false
	_suit.refill()
	_save()
	$Vision/Rect.wake_up()
	await _fade_to(0.0)
	_switching = false
	_radio.say("faint")


## Ende der Demo: hinlegen, es wird Nacht, Abspann. Danach geht es am Morgen frei weiter.
func _sleep() -> void:
	_switching = true
	_player.frozen = true
	await _fade_to(1.0, 0.5)
	_player.look_from(_habitat.bed_view())
	_hud.goal = ""
	_hud.target = Vector3.INF
	_hud.show_air = false
	_mission.finish()
	for key: String in ["music_mars", "breath_calm", "wind"]:
		Sound.stop(key, 2.0)
	Sound.play("music_home")
	await _fade_to(0.0, 0.8)
	var dusk := create_tween()
	dusk.tween_method(_habitat.set_night, 0.0, 0.9, 5.0)
	_radio.clear()
	_radio.say("night")
	await _radio.finished
	await get_tree().create_timer(1.5).timeout
	await _fade_to(1.0, 2.5)
	_end.open(_played, _faints, _leak.tries())
	await _end.closed
	_habitat.set_night(0.0)
	_player.enter_room(_habitat.room)
	_player.frozen = false
	_hud.show_air = true
	_listen()
	await _fade_to(0.0, 0.8)
	_switching = false


func _wait_frames(count: int) -> void:
	for k in count:
		await get_tree().process_frame


func _fade_to(alpha: float, time := FADE_TIME) -> void:
	var tween := create_tween()
	tween.tween_property(_fade, "color:a", alpha, time)
	await tween.finished
