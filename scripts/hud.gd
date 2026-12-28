class_name Hud
extends Control
## Anzeigen im Visier: Ziel mit Richtung und Entfernung, Luft, Funk und Fortschritt beim Halten.
## Zeichnet alles selbst. Vor dem Ende der Startszene ist nichts davon zu sehen.

const ACCENT := Color(1.0, 0.66, 0.34)
const PALE := Color(0.97, 0.94, 0.90)
const PANEL := Color(0.05, 0.035, 0.03, 0.55)
const GOOD := Color(0.55, 0.90, 1.0)
const DANGER := Color(1.0, 0.27, 0.16)
## So weit bleibt die Markierung vom Rand des Bildschirms weg.
const MARGIN := Vector2(90.0, 110.0)

@export var suit: Suit
@export var radio: Radio
@export var player: Player

var goal := ""
var detail := ""
## Ort des Ziels, Vector3.INF = keine Markierung.
var target := Vector3.INF
var show_air := false
## Fortschritt beim Halten, 0 bis 1.
var progress := 0.0
## Fortschritt eines Geräts, -1 = keiner.
var machine := -1.0

var _goal_age := 0.0
var _last_goal := ""
var _done_text := ""
var _done_age := 10.0
var _time := 0.0


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE


## Kurze Bestätigung, wenn ein Ziel geschafft ist.
func celebrate(text: String) -> void:
	_done_text = text
	_done_age = 0.0
	Sound.play("goal")


func _input(event: InputEvent) -> void:
	if visible and radio.text != "" and event is InputEventScreenTouch and event.pressed and _radio_box().has_point(event.position):
		radio.skip()
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	_time += delta
	_done_age += delta
	_goal_age += delta
	if goal != _last_goal:
		_last_goal = goal
		_goal_age = 0.0
	queue_redraw()


func _draw() -> void:
	if goal != "":
		_draw_goal()
		if target != Vector3.INF:
			_draw_marker()
	if show_air:
		_draw_air()
	if _done_age < 3.2:
		_draw_done()
	if radio.text != "":
		_draw_radio()
	if progress > 0.0:
		var middle := size * Vector2(0.5, 0.5)
		draw_arc(middle, 34.0, 0.0, TAU, 48, Color(0, 0, 0, 0.35), 8.0, true)
		draw_arc(middle, 34.0, -PI / 2.0, -PI / 2.0 + TAU * progress, 48, ACCENT, 6.0, true)


func _draw_goal() -> void:
	var fade := smoothstep(0.0, 0.5, _goal_age)
	var line := goal if detail == "" else goal + "  ·  " + detail
	var wide := _width(line, 21) + 56.0
	var box := Rect2(size.x * 0.5 - wide * 0.5, 16.0 - 10.0 * (1.0 - fade), wide, 40.0)
	_panel(box, 20.0, PANEL * Color(1, 1, 1, fade))
	_diamond(Vector2(box.position.x + 21.0, box.get_center().y), 6.0, ACCENT * Color(1, 1, 1, fade))
	_text(line, Vector2(box.position.x + 38.0, box.position.y + 27.0), 21, PALE * Color(1, 1, 1, fade))


func _draw_marker() -> void:
	var camera := get_viewport().get_camera_3d()
	var here := player.global_position
	var far := Vector2(target.x - here.x, target.z - here.z).length()
	if far < 2.2:
		return
	var place := target + Vector3.UP * 1.5
	var local := camera.global_transform.affine_inverse() * place
	var middle := size * 0.5
	var at := middle
	var on_screen := local.z < -0.1
	if on_screen:
		at = camera.unproject_position(place)
	var room := Rect2(MARGIN, size - MARGIN * 2.0)
	if not on_screen or not room.has_point(at):
		# Außerhalb des Bilds: Pfeil am Rand, in die Richtung, in die man sich drehen muss.
		var way := Vector2(local.x, -local.y * 0.35)
		if local.z > 0.0:
			way = Vector2(signf(local.x) * maxf(absf(local.x), 1.0), 0.0)
		way = way.normalized()
		var reach := minf(room.size.x * 0.5 / maxf(absf(way.x), 0.001), room.size.y * 0.5 / maxf(absf(way.y), 0.001))
		at = middle + way * reach
		var side := way.orthogonal()
		var tip := at + way * 26.0
		draw_colored_polygon(PackedVector2Array([tip, at + way * 10.0 + side * 10.0, at + way * 10.0 - side * 10.0]), ACCENT)
	var beat := 1.0 + 0.08 * sin(_time * 3.0)
	_diamond(at, 12.0 * beat, Color(0, 0, 0, 0.4))
	_diamond(at, 9.0 * beat, ACCENT)
	_diamond(at, 4.0 * beat, Color(0.15, 0.07, 0.03, 0.9))
	var label := "%d m" % roundi(far)
	_text(label, at + Vector2(-_width(label, 18) * 0.5, 32.0), 18, PALE, true)


func _draw_air() -> void:
	var share := suit.share()
	var low := suit.air < Suit.WARN
	var color := GOOD if not low else ACCENT if suit.air > Suit.DANGER else DANGER
	if low and suit.outside:
		color.a = 0.8 + 0.2 * sin(_time * (5.0 if suit.air > Suit.DANGER else 10.0))
	var wide := 250.0
	var box := Rect2(size.x * 0.5 - wide * 0.5, size.y - 58.0, wide, 38.0)
	_panel(box, 19.0, PANEL)
	_text("LUFT", box.position + Vector2(18.0, 25.0), 16, PALE)
	var bar := Rect2(box.position + Vector2(66.0, 14.0), Vector2(118.0, 10.0))
	_panel(bar, 5.0, Color(1, 1, 1, 0.16))
	if share > 0.03:
		_panel(Rect2(bar.position, Vector2(bar.size.x * share, bar.size.y)), 5.0, color)
	var seconds := ceili(suit.air)
	_text("%d:%02d" % [seconds / 60, seconds % 60], box.position + Vector2(194.0, 25.0), 18, color if low else PALE)
	if machine >= 0.0:
		var other := Rect2(box.position - Vector2(0.0, 46.0), box.size)
		_panel(other, 19.0, PANEL)
		_text("WASSER", other.position + Vector2(18.0, 25.0), 16, PALE)
		bar = Rect2(other.position + Vector2(92.0, 14.0), Vector2(138.0, 10.0))
		_panel(bar, 5.0, Color(1, 1, 1, 0.16))
		if machine > 0.03:
			_panel(Rect2(bar.position, Vector2(bar.size.x * machine, bar.size.y)), 5.0, GOOD)


func _draw_done() -> void:
	var fade := smoothstep(0.0, 0.3, _done_age) * (1.0 - smoothstep(2.4, 3.2, _done_age))
	var at := Vector2(size.x * 0.5 - _width(_done_text, 34) * 0.5, size.y * 0.27 - 12.0 * (1.0 - smoothstep(0.0, 0.4, _done_age)))
	_text(_done_text, at, 34, PALE * Color(1, 1, 1, fade), true)
	var wide := 90.0 * smoothstep(0.1, 0.7, _done_age)
	draw_rect(Rect2(size.x * 0.5 - wide, at.y + 14.0, wide * 2.0, 2.0), ACCENT * Color(1, 1, 1, fade))


func _radio_box() -> Rect2:
	var wide := minf(660.0, size.x * 0.52)
	return Rect2(size.x * 0.5 - wide * 0.5, 68.0, wide, 104.0)


func _draw_radio() -> void:
	var box := _radio_box()
	_panel(box, 14.0, Color(0.05, 0.035, 0.03, 0.72))
	draw_rect(Rect2(box.position + Vector2(0.0, 16.0), Vector2(3.0, box.size.y - 32.0)), ACCENT)
	_text(radio.speaker, box.position + Vector2(20.0, 26.0), 13, ACCENT)
	for k in 9:  # kleine Aussteuerung
		var high := 2.0 + 9.0 * absf(sin(_time * (7.0 + k * 1.3) + k)) * float(radio.shown < radio.text.length())
		draw_rect(Rect2(box.end.x - 62.0 + k * 5.0, box.position.y + 24.0 - high, 3.0, high), ACCENT)
	draw_multiline_string(get_theme_default_font(), box.position + Vector2(20.0, 52.0), radio.text.left(int(radio.shown)),
			HORIZONTAL_ALIGNMENT_LEFT, box.size.x - 40.0, 19, 3, PALE)


func _panel(box: Rect2, corner: float, color: Color) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(int(corner))
	style.anti_aliasing = true
	draw_style_box(style, box)


func _diamond(at: Vector2, radius: float, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array([at + Vector2(0, -radius), at + Vector2(radius, 0), at + Vector2(0, radius),
			at + Vector2(-radius, 0)]), color)


func _width(text: String, font_size: int) -> float:
	return get_theme_default_font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x


func _text(text: String, at: Vector2, font_size: int, color: Color, outlined := false) -> void:
	var font := get_theme_default_font()
	if outlined:
		draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 6, Color(0, 0, 0, 0.45 * color.a))
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
