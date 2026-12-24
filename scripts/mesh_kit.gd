class_name MeshKit
extends RefCounted
## Setzt Modelle aus einfachen Formen zusammen. Alles gleicher Farbe wird am Ende ein
## einziges Mesh, das spart Zeichenaufrufe.

var _tools := {}  # Farbe -> SurfaceTool


func cylinder(color: Color, top: float, bottom: float, height: float, pos: Vector3,
		segments: int, turn := Basis.IDENTITY) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = segments
	mesh.rings = 0
	add(color, mesh, Transform3D(turn, pos))


func sphere(color: Color, radius: float, pos: Vector3, stretch := Vector3.ONE) -> void:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 24
	mesh.rings = 12
	add(color, mesh, Transform3D(Basis.from_scale(stretch), pos))


func box(color: Color, size: Vector3, pos: Vector3, turn := Basis.IDENTITY) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	add(color, mesh, Transform3D(turn, pos))


func ring(color: Color, radius: float, thickness: float, pos: Vector3,
		turn := Basis.IDENTITY) -> void:
	var mesh := TorusMesh.new()
	mesh.inner_radius = radius - thickness
	mesh.outer_radius = radius + thickness
	mesh.rings = 48
	mesh.ring_segments = 10
	add(color, mesh, Transform3D(turn, pos))


func strut(color: Color, radius: float, from: Vector3, to: Vector3) -> void:
	cylinder(color, radius, radius, from.distance_to(to), (from + to) * 0.5, 10, along(to - from))


func add(color: Color, mesh: Mesh, xform: Transform3D) -> void:
	if not _tools.has(color):
		_tools[color] = SurfaceTool.new()
	_tools[color].append_from(mesh, 0, xform)


## Hängt je Farbe ein Mesh an `parent`. `make_material` bekommt die Farbe.
func build(parent: Node3D, make_material: Callable, layer: int) -> void:
	for color: Color in _tools:
		var instance := MeshInstance3D.new()
		instance.mesh = _tools[color].commit()
		instance.material_override = make_material.call(color)
		instance.layers = layer
		parent.add_child(instance)
	_tools.clear()


static func along(direction: Vector3) -> Basis:
	return Basis(Quaternion(Vector3.UP, direction.normalized()))
