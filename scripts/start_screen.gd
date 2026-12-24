class_name StartScreen
extends Label
## „Tippen zum Starten“ auf schwarzem Bild. Die Zeit in der Startszene läuft erst, wenn jemand da ist, und
## Safari erlaubt Ton erst nach einer Berührung. Die zählt dort beim Loslassen, deshalb auch hier.

signal started

var _touched := false


func open() -> void:
	text = "Tippen zum Starten" if DisplayServer.is_touchscreen_available() else "Klicken zum Starten"
	visible = true


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			_touched = true
		elif _touched:
			_start()
	elif (event is InputEventMouseButton or event is InputEventKey) and event.pressed:
		_start()


func _start() -> void:
	visible = false
	started.emit()
