class_name Lander
extends Node3D
## Landemodul aus einfachen Formen, rund 6 m hoch, dazu ein Mast mit Blinklicht als
## Orientierungspunkt. Die Leiter zeigt nach -Z, der Boden ist bei y = 0.

## Standort (x, z). Das Gelände ist dort eingeebnet: Wer ihn ändert, muss
## tools/bake_terrain.gd neu laufen lassen.
const SITE := Vector2(9.5, -15.0)
const RENDER_LAYER := 4
const LEG_COUNT := 4

const SHADER := preload("res://shaders/mars_object.gdshader")
const SURFACE := preload("res://terrain/inner_surface.png")

const WHITE := Color(0.84, 0.83, 0.80)
const GOLD := Color(0.78, 0.50, 0.16)
const GREY := Color(0.42, 0.42, 0.44)
const DARK := Color(0.10, 0.10, 0.12)
const ORANGE := Color(0.85, 0.36, 0.10)
const GLOSS := {GOLD: 0.45, DARK: 0.6}

@export var terrain: Terrain

var _builders := {}  # Farbe -> SurfaceTool
var _materials: Array[ShaderMaterial] = []
var _body := StaticBody3D.new()


func _ready() -> void:
	position = Vector3(SITE.x, terrain.get_height(SITE.x, SITE.y), SITE.y)
	rotation.y = atan2(SITE.x, SITE.y)  # Leiter zum Startpunkt
	add_child(_body)
	_build_descent_stage()
	_build_cabin()
	for k in LEG_COUNT:
		_build_leg(TAU * (k / float(LEG_COUNT)))
	_build_ladder()
	_finish()


func get_shadow_materials() -> Array[ShaderMaterial]:
	return _materials


func _build_descent_stage() -> void:
	_cylinder(GOLD, 2.0, 2.0, 1.5, Vector3(0, 2.25, 0), 8)
	_cylinder(GOLD, 2.0, 1.45, 0.35, Vector3(0, 1.325, 0), 8)
	_cylinder(GREY, 2.08, 2.08, 0.14, Vector3(0, 3.07, 0), 8)
	_cylinder(GREY, 2.04, 2.04, 0.08, Vector3(0, 1.54, 0), 8)
	_cylinder(DARK, 0.32, 0.78, 0.85, Vector3(0, 0.78, 0), 24)
	for k in 4:
		var around := Basis(Vector3.UP, TAU * (k + 0.5) / 4.0)
		_sphere(WHITE, 0.52, around * Vector3(0, 2.3, -1.72))
	_solid_cylinder(2.05, 2.0, 2.15)
	_solid_cylinder(0.8, 0.8, 0.75)


func _build_cabin() -> void:
	_cylinder(WHITE, 1.45, 1.45, 1.6, Vector3(0, 3.94, 0), 32)
	_cylinder(ORANGE, 1.465, 1.465, 0.13, Vector3(0, 4.52, 0), 32)
	_cylinder(GREY, 1.48, 1.48, 0.1, Vector3(0, 3.2, 0), 32)
	_cylinder(WHITE, 0.72, 1.45, 0.75, Vector3(0, 5.115, 0), 32)
	_cylinder(GREY, 0.6, 0.6, 0.28, Vector3(0, 5.62, 0), 24)
	_cylinder(DARK, 0.48, 0.48, 0.06, Vector3(0, 5.77, 0), 24)
	# Luke, Vorbau und Fenster auf der Leiterseite
	_box(GREY, Vector3(0.95, 1.2, 0.12), Vector3(0, 3.78, -1.42))
	_box(WHITE, Vector3(0.78, 1.03, 0.12), Vector3(0, 3.78, -1.46))
	_box(DARK, Vector3(0.3, 0.2, 0.12), Vector3(0, 4.05, -1.49))
	_box(GREY, Vector3(1.1, 0.07, 1.0), Vector3(0, 3.12, -2.2))
	for side: float in [-1.0, 1.0]:
		var turn := Basis(Vector3.UP, 0.62 * side)
		_box(GREY, Vector3(0.56, 0.5, 0.1), turn * Vector3(0, 4.06, -1.43), turn)
		_box(DARK, Vector3(0.44, 0.38, 0.1), turn * Vector3(0, 4.06, -1.455), turn)
		_strut(GREY, 0.025, Vector3(0.52 * side, 3.12, -2.66), Vector3(0.52 * side, 4.05, -2.66))
		_strut(GREY, 0.025, Vector3(0.52 * side, 4.05, -2.66), Vector3(0.52 * side, 4.05, -1.4))
	# Steuerdüsen
	for k in 4:
		var turn := Basis(Vector3.UP, TAU * (k + 0.5) / 4.0)
		_box(GREY, Vector3(0.3, 0.34, 0.24), turn * Vector3(0, 4.25, -1.55), turn)
		for tilt: float in [-1.0, 1.0]:
			_cylinder(DARK, 0.03, 0.09, 0.16, turn * Vector3(0, 4.25 + 0.24 * tilt, -1.58), 10,
					turn * Basis(Vector3.RIGHT, PI if tilt > 0.0 else 0.0))
	# Schüssel und Mast
	var aim := Basis(Vector3.UP, 2.3) * Basis(Vector3.RIGHT, -0.75)
	_strut(GREY, 0.035, Vector3(0.75, 5.1, 0.7), Vector3(1.15, 5.95, 1.05))
	_cylinder(WHITE, 0.55, 0.08, 0.2, Vector3(1.15, 6.0, 1.05), 24, aim)
	_strut(GREY, 0.03, Vector3(-0.35, 5.5, 0.2), Vector3(-0.35, 8.2, 0.2))
	_strut(GREY, 0.018, Vector3(-0.75, 7.2, 0.2), Vector3(0.05, 7.2, 0.2))
	_sphere(ORANGE, 0.09, Vector3(-0.35, 8.22, 0.2))
	$Beacon.position = Vector3(-0.35, 8.25, 0.2)
	$Beam.position = $Beacon.position
	_solid_cylinder(1.47, 2.7, 4.4)


func _build_leg(angle: float) -> void:
	var turn := Basis(Vector3.UP, angle)
	var foot := Vector3(0, 0.12, -3.7)
	var top := Vector3(0, 2.75, -1.95)
	var knee := top.lerp(foot, 0.55)
	_strut(WHITE, 0.10, turn * top, turn * knee)
	_strut(GREY, 0.065, turn * knee, turn * foot)
	for side: float in [-1.0, 1.0]:
		_strut(GREY, 0.045, turn * Vector3(0.95 * side, 1.6, -1.7), turn * knee)
	_cylinder(GREY, 0.36, 0.5, 0.14, turn * Vector3(0, 0.07, -3.7), 20)
	_solid_strut(turn * top, turn * foot, 0.12)


func _build_ladder() -> void:
	var top := Vector3(0, 3.1, -2.72)
	var bottom := Vector3(0, 0.75, -3.62)
	for side: float in [-0.24, 0.24]:
		_strut(WHITE, 0.03, top + Vector3.RIGHT * side, bottom + Vector3.RIGHT * side)
	for k in 8:
		var pos := top.lerp(bottom, (k + 0.5) / 8.0)
		_strut(WHITE, 0.022, pos + Vector3.LEFT * 0.24, pos + Vector3.RIGHT * 0.24)


## Alles gleicher Farbe wird ein einziges Mesh, das spart Zeichenaufrufe.
func _finish() -> void:
	for color: Color in _builders:
		var material := ShaderMaterial.new()
		material.shader = SHADER
		material.set_shader_parameter("surface_map", SURFACE)
		material.set_shader_parameter("ground_height", position.y)
		material.set_shader_parameter("to_sun", Sun.direction())
		material.set_shader_parameter("albedo", color)
		material.set_shader_parameter("gloss", GLOSS.get(color, 0.0))
		_materials.append(material)
		var instance := MeshInstance3D.new()
		instance.mesh = _builders[color].commit()
		instance.material_override = material
		instance.layers = RENDER_LAYER
		add_child(instance)
	_builders.clear()


func _add(color: Color, mesh: Mesh, xform: Transform3D) -> void:
	if not _builders.has(color):
		_builders[color] = SurfaceTool.new()
	_builders[color].append_from(mesh, 0, xform)


func _cylinder(color: Color, top: float, bottom: float, height: float, pos: Vector3,
		segments: int, turn := Basis.IDENTITY) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = segments
	mesh.rings = 0
	_add(color, mesh, Transform3D(turn, pos))


func _sphere(color: Color, radius: float, pos: Vector3) -> void:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 24
	mesh.rings = 12
	_add(color, mesh, Transform3D(Basis.IDENTITY, pos))


func _box(color: Color, size: Vector3, pos: Vector3, turn := Basis.IDENTITY) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	_add(color, mesh, Transform3D(turn, pos))


func _strut(color: Color, radius: float, from: Vector3, to: Vector3) -> void:
	_cylinder(color, radius, radius, from.distance_to(to), (from + to) * 0.5, 10, _along(to - from))


func _along(direction: Vector3) -> Basis:
	return Basis(Quaternion(Vector3.UP, direction.normalized()))


func _solid_cylinder(radius: float, height: float, center_y: float) -> void:
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = height
	_add_shape(shape, Transform3D(Basis.IDENTITY, Vector3(0, center_y, 0)))


func _solid_strut(from: Vector3, to: Vector3, radius: float) -> void:
	var shape := CapsuleShape3D.new()
	shape.radius = radius
	shape.height = from.distance_to(to) + radius * 2.0
	_add_shape(shape, Transform3D(_along(to - from), (from + to) * 0.5))


func _add_shape(shape: Shape3D, xform: Transform3D) -> void:
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.transform = xform
	_body.add_child(collider)
