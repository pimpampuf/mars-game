extends Node
## Alle Töne im Spiel, überall erreichbar als `Sound`. Erzeugt werden sie von tools/audio/make_sounds.py.
## Im Browser spielt Godot sie als fertige Stücke ab, deshalb gibt es hier keine Klangeffekte.

## Lautstärke jedes Tons in der Mischung, in Dezibel. Was hier steht, läuft als Schleife ...
const LOOPS := {
	"alarm": -7.0, "hiss": -2.0, "rush": -5.0, "emergency": -10.0, "breath_calm": -13.0, "breath_heavy": -4.0,
	"heartbeat": -6.0, "capsule_hum": -15.0, "habitat_hum": -16.0, "wind": -11.0, "work": -8.0, "machine": -12.0,
	"oven": -11.0, "radio_talk": -3.0, "music_mars": -15.0,
}
## ... und was hier steht, einmal.
const ONCE := {
	"creak1": -4.0, "creak2": -4.0, "spark1": -6.0, "spark2": -6.0, "gasp": 0.0, "patch_take": -3.0, "patch_slap": 0.0,
	"patch_seal": 0.0, "power_up": -3.0, "power_down": -3.0, "wind_gust": -10.0, "step1": -12.0, "step2": -12.0,
	"step3": -12.0, "step4": -12.0, "step_in1": -13.0, "step_in2": -13.0, "land": -7.0, "jump": -12.0, "hatch": -5.0,
	"crate_open": -4.0, "pickup": -6.0, "drop": -4.0, "place": -3.0, "connect": -5.0, "inflate": -2.0,
	"radio_on": -8.0, "radio_off": -10.0, "goal": -7.0, "ui": -10.0, "air_low": -7.0, "faint": -2.0, "air_fill": -7.0,
	"music_home": -8.0,
}
const VOICES := 10
const SILENT := -60.0


class Loop:
	var player := AudioStreamPlayer.new()
	var level := 0.0  # 0 bis 1, wird mit der Zeit zu `goal`
	var goal := 0.0
	var speed := 1.0
	var extra := 0.0  # Dezibel zusätzlich zur Mischung


var _streams: Dictionary[String, AudioStream] = {}
var _voices: Array[AudioStreamPlayer] = []
var _next := 0
var _loops: Dictionary[String, Loop] = {}


func _ready() -> void:
	for key: String in ONCE:
		_streams[key] = load("res://sounds/%s.wav" % key)
	for key: String in LOOPS:
		var stream: AudioStreamWAV = load("res://sounds/%s.wav" % key)
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_begin = 0
		stream.loop_end = roundi(stream.get_length() * stream.mix_rate)
		_streams[key] = stream
	for k in VOICES:
		_voices.append(AudioStreamPlayer.new())
		add_child(_voices[k])


func _process(delta: float) -> void:
	for key: String in _loops:
		var item := _loops[key]
		if item.level == item.goal and not item.player.playing:
			continue
		item.level = move_toward(item.level, item.goal, delta * item.speed)
		item.player.volume_db = LOOPS[key] + item.extra + maxf(linear_to_db(item.level), SILENT)
		if item.level <= 0.0:
			item.player.stop()


func play(key: String, extra := 0.0, pitch := 1.0) -> void:
	var voice := _voices[_next]
	_next = (_next + 1) % VOICES
	voice.stop()
	voice.stream = _streams[key]
	voice.volume_db = ONCE[key] + extra
	voice.pitch_scale = pitch
	voice.play()


## Startet eine Schleife oder ändert ihre Lautstärke (`level` 0 bis 1, dazu `extra` Dezibel).
func loop(key: String, level := 1.0, fade := 0.5, extra := 0.0) -> void:
	if not _loops.has(key):
		if level <= 0.0:
			return
		_loops[key] = Loop.new()
		_loops[key].player.stream = _streams[key]
		add_child(_loops[key].player)
	var item := _loops[key]
	item.goal = level
	item.speed = 1.0 / maxf(fade, 0.01)
	item.extra = extra
	if level > 0.0 and not item.player.playing:
		item.player.volume_db = SILENT
		item.player.play()


func stop(key: String, fade := 0.5) -> void:
	loop(key, 0.0, fade)


func stop_all(fade := 0.5) -> void:
	for key: String in _loops:
		stop(key, fade)
