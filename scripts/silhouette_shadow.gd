class_name SilhouetteShadow
extends SubViewport
## Schatten für ein einzelnes Objekt (Astronaut, Landemodul). Eine kleine Kamera nimmt aus Richtung der Sonne
## die Silhouette auf, der Gelände-Shader legt sie als Schatten auf den Boden.
## Godots Echtzeit-Schatten zeichnen im Compatibility-Renderer das Gelände doppelt und
## verfälschen dabei die Farben, deshalb dieser Weg.

## Anfang der Shader-Parameter, z. B. "player" für player_mask, player_center, ...
@export var parameter_prefix := "player"
@export var target: Node3D
## Knoten mit get_shadow_materials(), auf die der Schatten fällt.
@export var receivers: Array[Node]
## Nur Objekte auf dieser Render-Ebene werfen den Schatten.
@export_flags_3d_render var caster_layer := 2
@export var resolution := 256
## Mitte des Objekts über seinem Ursprung und Kantenlänge des Bildausschnitts in Metern.
@export var center_height := 0.95
@export var extent := 3.2
## Für Dinge, die sich nie bewegen, reicht eine einzige Aufnahme.
@export var is_static := false

var _materials: Array[ShaderMaterial] = []
var _camera := Camera3D.new()


func _ready() -> void:
	size = Vector2i(resolution, resolution)
	transparent_bg = true
	render_target_update_mode = SubViewport.UPDATE_ONCE if is_static else SubViewport.UPDATE_ALWAYS
	var environment := Environment.new()
	environment.background_mode = Environment.BG_CLEAR_COLOR
	_camera.environment = environment
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.size = extent
	_camera.near = 0.1
	_camera.far = extent * 3.0
	_camera.cull_mask = caster_layer
	_camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_camera.basis = Basis.looking_at(-Sun.direction())
	add_child(_camera)
	for receiver in receivers:
		_materials.append_array(receiver.get_shadow_materials())
	_set_parameter("mask", get_texture())
	_set_parameter("to_sun", _camera.basis)
	_set_parameter("extent", extent)
	_follow()
	set_process(not is_static)


func _process(_delta: float) -> void:
	_follow()


func _follow() -> void:
	var center := target.get_global_transform_interpolated().origin + Vector3.UP * center_height
	_camera.position = center + Sun.direction() * extent * 1.5
	_set_parameter("center", center)


func _set_parameter(parameter: String, value: Variant) -> void:
	for material in _materials:
		material.set_shader_parameter(parameter_prefix + "_" + parameter, value)
