class_name EndScreen
extends Control
## Ende der Demo: Sternenhimmel mit ein paar Zahlen. Danach kann man frei weiterspielen.

signal closed

const LINGER := 5.0  # vorher lässt es sich nicht wegtippen

var _lines: Array[String] = []
var _time := 0.0
var _stars: Array[Vector3] = []


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	var random := RandomNumberGenerator.new()
	random.seed = 12
	for k in 260:
		_stars.append(Vector3(random.randf(), random.randf(), random.randf()))


func open(played: float, faints: int, tries: int) -> void:
	var minutes := roundi(played / 60.0)
	_lines = ["Gespielt: %d Minuten" % maxi(minutes, 1),
			"Versuche bis das Loch dicht war: %d" % tries,
			"Ohnmächtig geworden: %s" % ("nie" if faints == 0 else "%d-mal" % faints)]
	_time = 0.0
	visible = true


func _process(delta: float) -> void:
	if visible:
		_time += delta
		queue_redraw()


func _input(event: InputEvent) -> void:
	if not visible or _time < LINGER:
		return
	if (event is InputEventScreenTouch and not event.pressed) or (event is InputEventMouseButton and event.pressed) \
			or (event is InputEventKey and event.pressed and not event.echo):
		visible = false
		get_viewport().set_input_as_handled()
		closed.emit()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.012, 0.014, 0.03))
	for star in _stars:
		var blink := 0.65 + 0.35 * sin(_time * (0.6 + star.z * 1.7) + star.x * 40.0)
		draw_circle(Vector2(star.x, star.y) * size, 0.7 + star.z * star.z * 1.5, Color(0.92, 0.93, 1.0, (0.15 + 0.75 * star.z) * blink * smoothstep(0.0, 2.0, _time)))
	var middle := size.y * 0.5
	_line("SOL 1", middle - 118.0, 24, Hud.ACCENT, 0.8)
	_line("Du hast überlebt.", middle - 52.0, 54, Color(0.97, 0.94, 0.90), 1.4)
	for k in _lines.size():
		_line(_lines[k], middle + 14.0 + k * 34.0, 21, Color(0.85, 0.80, 0.76), 2.4 + k * 0.4)
	_line("Ende der Demo. Danke fürs Spielen!", middle + 152.0, 24, Color(0.97, 0.94, 0.90), 4.0)
	_line("Tippen, um dich weiter umzusehen", size.y - 50.0, 18, Color(0.85, 0.80, 0.76, 0.7), LINGER)


func _line(text: String, y: float, font_size: int, color: Color, after: float) -> void:
	color.a *= smoothstep(after, after + 0.9, _time)
	draw_string(get_theme_default_font(), Vector2(0.0, y), text, HORIZONTAL_ALIGNMENT_CENTER, size.x, font_size, color)
