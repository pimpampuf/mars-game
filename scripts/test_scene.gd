extends Node3D
## Testszene für den Weg Cloud -> GitHub Pages -> iPad.
## Ein Tipp (oder Mausklick) wechselt die Farbe des Würfels.

const COLORS: Array[Color] = [
	Color(0.76, 0.33, 0.18),
	Color(0.25, 0.55, 0.85),
	Color(0.35, 0.7, 0.35),
]

var _taps := 0

@onready var _cube: MeshInstance3D = $Cube
@onready var _info: Label = $UI/Info


func _ready() -> void:
	print("MARS_READY")


func _process(delta: float) -> void:
	_cube.rotate_y(delta)
	_info.text = "Mars-Game Testszene\nFPS: %d\nTipps: %d" % [Engine.get_frames_per_second(), _taps]


# Godot macht aus Touch-Eingaben standardmäßig auch Mausklicks,
# deshalb reicht hier die Maus für iPad und PC.
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_taps += 1
		var material := _cube.mesh.surface_get_material(0) as StandardMaterial3D
		material.albedo_color = COLORS[_taps % COLORS.size()]
