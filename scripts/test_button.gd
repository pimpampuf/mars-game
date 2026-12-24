class_name TestButton
extends Label
## Knopf, den es nur zum Testen gibt. Am PC geht auch Taste T, weil die Maus dort gefangen ist.
## Muss in der Szene hinter allen anderen Bedienelementen stehen, damit er die Berührung zuerst bekommt.

signal pressed


func _input(event: InputEvent) -> void:
	if not visible:
		return
	var hit := false
	if event is InputEventScreenTouch or event is InputEventMouseButton:
		hit = event.pressed and get_global_rect().has_point(event.position)
	elif event is InputEventKey:
		hit = event.pressed and not event.echo and event.physical_keycode == KEY_T
	if hit:
		get_viewport().set_input_as_handled()
		pressed.emit()
