class_name StartScreen
extends Control
## Beginn auf schwarzem Bild. Gibt es einen Spielstand, kann man weiterspielen oder neu beginnen.
## Reagiert beim Loslassen, weil Safari erst dann Ton erlaubt.

signal started(resume: bool)

const BUTTON := Vector2(330.0, 74.0)

var _can_resume := false
var _touched := false


func open(can_resume: bool) -> void:
	_can_resume = can_resume
	visible = true
	queue_redraw()


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			_touched = true
		elif _touched:
			_touched = false
			_choose(event.position)
	elif event is InputEventMouseButton and event.pressed and not DisplayServer.is_touchscreen_available():
		_choose(event.position)
	elif event is InputEventKey and event.pressed and not event.echo:
		if not _can_resume or event.physical_keycode in [KEY_ENTER, KEY_SPACE, KEY_E]:
			_start(_can_resume)
		elif event.physical_keycode == KEY_N:
			_start(false)


func _choose(at: Vector2) -> void:
	if not _can_resume:
		_start(false)
	elif _button(0).grow(12.0).has_point(at):
		_start(true)
	elif _button(1).grow(12.0).has_point(at):
		_start(false)


func _start(resume: bool) -> void:
	visible = false
	get_viewport().set_input_as_handled()
	started.emit(resume)


func _button(k: int) -> Rect2:
	return Rect2(size * 0.5 + Vector2(-BUTTON.x * 0.5, 14.0 + k * (BUTTON.y + 20.0)), BUTTON)


func _draw() -> void:
	var font := get_theme_default_font()
	var pale := Color(0.92, 0.86, 0.8)
	draw_string(font, Vector2(0.0, size.y * 0.5 - 70.0), "M A R S", HORIZONTAL_ALIGNMENT_CENTER, size.x, 76, Hud.ACCENT)
	if not _can_resume:
		var touch := DisplayServer.is_touchscreen_available()
		draw_string(font, Vector2(0.0, size.y * 0.5 + 44.0), "Tippen zum Starten" if touch else "Klicken zum Starten",
				HORIZONTAL_ALIGNMENT_CENTER, size.x, 32, pale)
	else:
		for k in 2:
			var box := _button(k)
			var style := StyleBoxFlat.new()
			style.bg_color = Color(1, 1, 1, 0.06) if k else Color(Hud.ACCENT, 0.24)
			style.border_color = Color(Hud.ACCENT, 0.35 if k else 0.9)
			style.set_border_width_all(2)
			style.set_corner_radius_all(37)
			draw_style_box(style, box)
			draw_string(font, box.position + Vector2(0.0, 47.0), "Neues Spiel" if k else "Weiterspielen",
					HORIZONTAL_ALIGNMENT_CENTER, box.size.x, 28, pale)
	draw_string(font, Vector2(0.0, size.y - 46.0), "Am besten mit Ton spielen", HORIZONTAL_ALIGNMENT_CENTER, size.x, 18, Color(pale, 0.5))
