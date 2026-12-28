class_name Lander
extends Node3D
## Landemodul, rund 6 m hoch, dazu ein Mast mit Blinklicht als Orientierungspunkt.
## Die Leiter zeigt nach -Z, der Boden ist bei y = 0. Das Modell baut tools/blender/lander.py,
## hier kommen Material, Kollision und die Umschaltung zwischen innen und außen dazu.

## Standort (x, z). Das Gelände ist dort eingeebnet: Wer ihn ändert, muss die Karte neu berechnen
## (LANDER in tools/mars/bake_map.py und bake_rocks.py).
const SITE := Vector2(9.5, -15.0)
const RENDER_LAYER := 4
const LEG_COUNT := 4

const MODEL := preload("res://models/lander.glb")
const SHADER := preload("res://shaders/mars_model.gdshader")
## Texturen je Teil: Farbe, Oberfläche, dazu Umgebungsschatten, Rauheit, Metall und Sonne.
const TEXTURES := {
	"Base": [preload("res://models/lander_base_color.png"), preload("res://models/lander_base_normal.png"),
			preload("res://models/lander_base_orm.png")],
	"Cabin": [preload("res://models/lander_cabin_color.png"), preload("res://models/lander_cabin_normal.png"),
			preload("res://models/lander_cabin_orm.png")],
}
const BEACON := Vector3(-0.35, 8.25, 0.2)

@export var terrain: Terrain

var _exterior: Node3D = MODEL.instantiate()
var _materials: Array[ShaderMaterial] = []
var _body := StaticBody3D.new()


func _enter_tree() -> void:
	rotation.y = atan2(SITE.x, SITE.y)  # Leiter zum Startpunkt; der Innenraum braucht das schon


func _ready() -> void:
	position = Vector3(SITE.x, terrain.get_height(SITE.x, SITE.y), SITE.y)
	add_child(_body)
	add_child(_exterior)
	for mesh: MeshInstance3D in _exterior.find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = _make_material(TEXTURES[String(mesh.name)])
		mesh.layers = RENDER_LAYER
	$Beacon.position = BEACON
	$Beam.position = BEACON
	_build_colliders()
	show_interior(false)


## Innen gibt es nur den Innenraum, außen nur die Hülle. So darf der Raum etwas größer
## sein, als er von außen aussieht.
func show_interior(inside: bool) -> void:
	_exterior.visible = not inside
	$Beacon.visible = not inside
	$Beam.visible = not inside
	$Interior.visible = inside
	$DoorOutside.enabled = not inside
	$DoorInside.enabled = inside


## Wo man nach dem Aussteigen steht: vor der Leiter, mit Blick vom Modul weg. So weit
## vorn, dass die Kamera hinter der Figur nicht in der Leiter hängt.
func exit_position() -> Vector3:
	var spot := to_global(Vector3(0, 0, -8.2))
	spot.y = terrain.get_height(spot.x, spot.z) + 0.1
	return spot


func room() -> Room:
	return $Interior


func get_shadow_materials() -> Array[ShaderMaterial]:
	return _materials


func _build_colliders() -> void:
	_solid_cylinder(2.05, 2.0, 2.15)
	_solid_cylinder(0.8, 0.8, 0.75)
	_solid_cylinder(1.47, 2.7, 4.4)
	for k in LEG_COUNT:
		var turn := Basis(Vector3.UP, TAU * k / LEG_COUNT)
		_solid_strut(turn * Vector3(0, 2.75, -1.95), turn * Vector3(0, 0.12, -3.7), 0.12)


func _make_material(textures: Array) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = SHADER
	material.set_shader_parameter("info_map", Terrain.GROUND_INFO)
	material.set_shader_parameter("ground_height", position.y)
	material.set_shader_parameter("to_sun", Sun.direction())
	material.set_shader_parameter("color_map", textures[0])
	material.set_shader_parameter("normal_map", textures[1])
	material.set_shader_parameter("orm_map", textures[2])
	_materials.append(material)
	return material


func _solid_cylinder(radius: float, height: float, center_y: float) -> void:
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = height
	_add_shape(shape, Transform3D(Basis.IDENTITY, Vector3(0, center_y, 0)))


func _solid_strut(from: Vector3, to: Vector3, radius: float) -> void:
	var shape := CapsuleShape3D.new()
	shape.radius = radius
	shape.height = from.distance_to(to) + radius * 2.0
	_add_shape(shape, Transform3D(Basis(Quaternion(Vector3.UP, (to - from).normalized())), (from + to) * 0.5))


func _add_shape(shape: Shape3D, xform: Transform3D) -> void:
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.transform = xform
	_body.add_child(collider)
