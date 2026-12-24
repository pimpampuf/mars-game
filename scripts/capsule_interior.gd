class_name CapsuleInterior
extends Node3D
## Innenraum der Landekapsel. Der Boden ist bei y = 0, die Luke zeigt nach -Z.
## Die Fenster sind echte Öffnungen: Dahinter sieht man das Gelände.

const RADIUS := 2.0
const WALL_HEIGHT := 2.3
const CEILING_HEIGHT := 2.95
const DOME_TOP := 0.75
## Fenster links und rechts der Luke, Winkel ab -Z. Dieselben Werte nutzt der Shader,
## um die Sonne hereinscheinen zu lassen.
const WINDOW_ANGLE := deg_to_rad(35.0)
const WINDOW_HALF := deg_to_rad(15.0)
const WINDOW_LOW := 1.2
const WINDOW_HIGH := 2.05
## So weit kann man sich von der Mitte entfernen, ohne in Möbeln zu stehen.
const WALK_RADIUS := 1.2
## Hier steht man nach dem Einsteigen, mit Blick zu Luke und Fenstern.
const START := Vector3(0, 0, 0.9)

const SHADER := preload("res://shaders/interior.gdshader")
const SCREEN_SHADER := preload("res://shaders/screen.gdshader")

const WALL := Color(0.80, 0.79, 0.76)
const FLOOR := Color(0.40, 0.40, 0.42)
const METAL := Color(0.45, 0.45, 0.47)
const DARK := Color(0.13, 0.13, 0.15)
const ORANGE := Color(0.85, 0.36, 0.10)
const PADDING := Color(0.30, 0.33, 0.38)
const TANK := Color(0.55, 0.68, 0.78)
const LEAF := Color(0.25, 0.55, 0.18)
const LAMP := Color(1.0, 0.93, 0.80)
const LED_GREEN := Color(0.3, 0.95, 0.45)
const LED_AMBER := Color(1.0, 0.6, 0.15)
const GLOW := {LAMP: 1.6, LED_GREEN: 1.1, LED_AMBER: 1.1}

var _kit := MeshKit.new()


func _ready() -> void:
	_add_mesh(_wall_mesh(), WALL, 1)
	_add_mesh(_reveal_mesh(), METAL, 0)
	var floor_mesh := CylinderMesh.new()
	floor_mesh.top_radius = RADIUS
	floor_mesh.bottom_radius = RADIUS
	floor_mesh.height = 0.05
	_add_mesh(floor_mesh, FLOOR, 2, Vector3(0, -0.025, 0))
	_build_ceiling()
	_build_hatch()
	for side: float in [-1.0, 1.0]:
		_build_console(side)
		_build_bench(side)
	_build_back_wall()
	_kit.build(self, _make_material.bind(0), 1)


func _build_ceiling() -> void:
	_add_mesh(_dome_mesh(), WALL, 0)
	_kit.ring(METAL, RADIUS - 0.03, 0.05, Vector3(0, WALL_HEIGHT, 0))
	_kit.ring(LAMP, 1.12, 0.035, Vector3(0, CEILING_HEIGHT - 0.24, 0))
	_kit.ring(METAL, 0.62, 0.05, Vector3(0, CEILING_HEIGHT - 0.03, 0))
	_kit.cylinder(METAL, DOME_TOP + 0.03, DOME_TOP + 0.03, 0.05, Vector3(0, CEILING_HEIGHT, 0), 48)
	_kit.ring(ORANGE, 0.2, 0.022, Vector3(0, CEILING_HEIGHT - 0.1, 0))


func _build_hatch() -> void:
	_kit.box(METAL, Vector3(1.02, 2.0, 0.12), Vector3(0, 1.0, -1.94))
	_kit.box(WALL, Vector3(0.84, 1.84, 0.12), Vector3(0, 0.98, -1.90))
	_kit.box(DARK, Vector3(0.62, 0.025, 0.02), Vector3(0, 0.5, -1.835))
	_kit.box(DARK, Vector3(0.62, 0.025, 0.02), Vector3(0, 1.62, -1.835))
	var upright := Basis(Vector3.RIGHT, PI / 2.0)
	_kit.ring(ORANGE, 0.17, 0.02, Vector3(0, 1.06, -1.75), upright)
	_kit.cylinder(METAL, 0.045, 0.045, 0.12, Vector3(0, 1.06, -1.8), 16, upright)
	for k in 3:
		var spoke := Vector3(cos(k * PI / 3.0), sin(k * PI / 3.0), 0) * 0.17
		_kit.strut(METAL, 0.012, Vector3(0, 1.06, -1.75) - spoke, Vector3(0, 1.06, -1.75) + spoke)
	for side: float in [-1.0, 1.0]:
		_kit.strut(ORANGE, 0.018, Vector3(0.58 * side, 0.85, -1.80), Vector3(0.58 * side, 1.5, -1.80))
	_kit.box(LED_GREEN, Vector3(0.34, 0.035, 0.03), Vector3(0, 2.08, -1.92))
	var sign_text := Label3D.new()
	sign_text.text = "AUSSTIEG"
	sign_text.font_size = 48
	sign_text.pixel_size = 0.0016
	sign_text.outline_size = 0
	sign_text.modulate = Color(0.16, 0.16, 0.18)
	sign_text.position = Vector3(0, 1.74, -1.838)
	add_child(sign_text)


## Pult unter dem Fenster mit zwei Bildschirmen und Knöpfen.
func _build_console(side: float) -> void:
	var turn := Basis(Vector3.UP, -WINDOW_ANGLE * side)
	var tilt := turn * Basis(Vector3.RIGHT, 0.45)
	_kit.box(METAL, Vector3(0.98, 0.86, 0.26), turn * Vector3(0, 0.43, -1.76), turn)
	_kit.box(DARK, Vector3(1.0, 0.05, 0.46), turn * Vector3(0, 0.93, -1.70), tilt)
	_kit.box(ORANGE, Vector3(1.0, 0.03, 0.03), turn * Vector3(0, 0.815, -1.485), turn)
	for k in 2:
		var x := -0.24 + 0.48 * k
		var screen := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2(0.42, 0.24)
		var material := ShaderMaterial.new()
		material.shader = SCREEN_SHADER
		material.set_shader_parameter("mode", k if side < 0.0 else 1 - k)
		material.set_shader_parameter("tint", Color(0.35, 0.9, 1.0) if k == 0 else Color(1.0, 0.65, 0.25))
		quad.material = material
		screen.mesh = quad
		screen.transform = Transform3D(tilt * Basis(Vector3.RIGHT, -PI / 2.0),
				turn * Vector3(x, 0.93, -1.70) + tilt * Vector3(0, 0.028, -0.06))
		add_child(screen)
		for b in 6:
			var color: Color = [LED_GREEN, METAL, LED_AMBER, METAL, METAL, LED_GREEN][(b + k * 2) % 6]
			_kit.box(color, Vector3(0.035, 0.02, 0.035), turn * Vector3(x, 0.93, -1.70)
					+ tilt * Vector3(-0.17 + 0.068 * b, 0.03, 0.14), tilt)


func _build_bench(side: float) -> void:
	var turn := Basis(Vector3.UP, -deg_to_rad(94.0) * side)
	_kit.box(METAL, Vector3(1.1, 0.36, 0.34), turn * Vector3(0, 0.18, -1.74), turn)
	_kit.box(PADDING, Vector3(1.14, 0.1, 0.42), turn * Vector3(0, 0.42, -1.70), turn)
	_kit.box(PADDING, Vector3(1.1, 0.42, 0.09), turn * Vector3(0, 0.78, -1.87), turn)
	for k: float in [-1.0, 1.0]:
		_kit.box(ORANGE, Vector3(0.05, 0.43, 0.1), turn * Vector3(0.28 * k, 0.78, -1.862), turn)
	# Ablage darüber
	_kit.box(METAL, Vector3(1.0, 0.03, 0.26), turn * Vector3(0, 1.45, -1.80), turn)
	if side > 0.0:
		_kit.cylinder(WALL, 0.075, 0.055, 0.11, turn * Vector3(-0.25, 1.52, -1.78), 20)
		for k in 7:
			var lean := Vector3(cos(k * 2.4), 0, sin(k * 2.4)) * (0.02 + 0.012 * k)
			_kit.sphere(LEAF, 0.045, turn * Vector3(-0.25, 1.72 - 0.018 * k, -1.78) + lean,
					Vector3(0.8, 0.5, 0.8))
		_kit.strut(LEAF, 0.006, turn * Vector3(-0.25, 1.56, -1.78), turn * Vector3(-0.25, 1.72, -1.78))
	else:
		for k in 3:
			_kit.box([WALL, ORANGE, METAL][k], Vector3(0.2, 0.15, 0.17),
					turn * Vector3(-0.3 + 0.27 * k, 1.54, -1.79), turn)


## Schränke und Sauerstoffflaschen gegenüber der Luke.
func _build_back_wall() -> void:
	for k: float in [-1.0, 1.0]:
		var turn := Basis(Vector3.UP, PI - 0.17 * k)
		_kit.box(METAL, Vector3(0.62, 1.95, 0.3), turn * Vector3(0, 0.98, -1.78), turn)
		for part in 2:
			var y := 0.5 + 0.95 * part
			_kit.box(WALL, Vector3(0.55, 0.88, 0.03), turn * Vector3(0, y, -1.62), turn)
			_kit.box(ORANGE, Vector3(0.16, 0.025, 0.035), turn * Vector3(0, y + 0.3, -1.595), turn)
		var tank_turn := Basis(Vector3.UP, PI - deg_to_rad(33.0) * k)
		var tank := tank_turn * Vector3(0, 0, -1.78)
		_kit.cylinder(TANK, 0.13, 0.13, 1.1, tank + Vector3.UP * 0.65, 24)
		_kit.sphere(TANK, 0.13, tank + Vector3.UP * 1.2)
		_kit.cylinder(METAL, 0.03, 0.04, 0.12, tank + Vector3.UP * 1.36, 12)
		_kit.ring(METAL, 0.135, 0.012, tank + Vector3.UP * 0.4)
		_kit.ring(METAL, 0.135, 0.012, tank + Vector3.UP * 0.95)


## Runde Wand mit ausgesparten Fenstern, in Streifen von 5 Grad.
func _wall_mesh() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows: Array[float] = [0.0, WINDOW_LOW, WINDOW_HIGH, WALL_HEIGHT]
	for k in 72:
		var a := deg_to_rad(5.0 * k - 180.0)
		var b := a + deg_to_rad(5.0)
		var is_window := absf(absf((a + b) * 0.5) - WINDOW_ANGLE) < WINDOW_HALF
		for row in 3:
			if not (is_window and row == 1):
				_quad(tool, _at(a, rows[row]), _at(b, rows[row]), _at(b, rows[row + 1]),
						_at(a, rows[row + 1]), -_at(a, 0.0).normalized(), -_at(b, 0.0).normalized())
	return tool.commit()


## Schräge Decke von der Wand bis zum Deckel in der Mitte.
func _dome_mesh() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rise := CEILING_HEIGHT - WALL_HEIGHT
	for k in 72:
		var a := deg_to_rad(5.0 * k)
		var b := a + deg_to_rad(5.0)
		_quad(tool, _at(a, WALL_HEIGHT), _at(b, WALL_HEIGHT), _at(b, CEILING_HEIGHT, DOME_TOP),
				_at(a, CEILING_HEIGHT, DOME_TOP), (-_at(a, RADIUS - DOME_TOP, rise)).normalized(),
				(-_at(b, RADIUS - DOME_TOP, rise)).normalized())
	return tool.commit()


## Laibungen, die den Fenstern Tiefe geben.
func _reveal_mesh() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var outer := RADIUS + 0.14
	for side: float in [-1.0, 1.0]:
		var from := WINDOW_ANGLE * side - WINDOW_HALF
		for edge: float in [-1.0, 1.0]:
			var angle := WINDOW_ANGLE * side + WINDOW_HALF * edge
			var normal := Vector3(-cos(angle), 0, -sin(angle)) * edge
			_quad(tool, _at(angle, WINDOW_LOW), _at(angle, WINDOW_LOW, outer),
					_at(angle, WINDOW_HIGH, outer), _at(angle, WINDOW_HIGH), normal, normal)
		for k in 6:
			var a := from + deg_to_rad(5.0 * k)
			var b := a + deg_to_rad(5.0)
			_quad(tool, _at(a, WINDOW_LOW), _at(b, WINDOW_LOW), _at(b, WINDOW_LOW, outer),
					_at(a, WINDOW_LOW, outer), Vector3.UP, Vector3.UP)
			_quad(tool, _at(a, WINDOW_HIGH), _at(b, WINDOW_HIGH), _at(b, WINDOW_HIGH, outer),
					_at(a, WINDOW_HIGH, outer), Vector3.DOWN, Vector3.DOWN)
	return tool.commit()


func _at(angle: float, y: float, radius := RADIUS) -> Vector3:
	return Vector3(sin(angle) * radius, y, -cos(angle) * radius)


func _quad(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3,
		normal_a: Vector3, normal_b: Vector3) -> void:
	for corner: Array in [[a, normal_a], [b, normal_b], [c, normal_b], [a, normal_a],
			[c, normal_b], [d, normal_a]]:
		tool.set_normal(corner[1])
		tool.add_vertex(corner[0])


func _add_mesh(mesh: Mesh, color: Color, pattern: int, offset := Vector3.ZERO) -> void:
	# Alle Punkte müssen in Raumkoordinaten vorliegen, deshalb wird der Versatz eingerechnet.
	var tool := SurfaceTool.new()
	tool.append_from(mesh, 0, Transform3D(Basis.IDENTITY, offset))
	var instance := MeshInstance3D.new()
	instance.mesh = tool.commit()
	instance.material_override = _make_material(color, pattern)
	add_child(instance)


func _make_material(color: Color, pattern: int) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = SHADER
	material.set_shader_parameter("albedo", color)
	material.set_shader_parameter("glow", GLOW.get(color, 0.0))
	material.set_shader_parameter("pattern", pattern)
	material.set_shader_parameter("room_radius", RADIUS)
	material.set_shader_parameter("window", Vector4(WINDOW_ANGLE, WINDOW_HALF, WINDOW_LOW, WINDOW_HIGH))
	material.set_shader_parameter("to_sun", global_basis.inverse() * Sun.direction())
	return material
