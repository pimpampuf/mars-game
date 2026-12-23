class_name SilhouetteShadow
extends SubViewport
## Schatten für ein bewegtes Objekt. Eine kleine Kamera nimmt aus Richtung der Sonne
## die Silhouette auf, der Gelände-Shader legt sie als Schatten auf den Boden.
## Godots Echtzeit-Schatten zeichnen im Compatibility-Renderer das Gelände doppelt und
## verfälschen dabei die Farben, deshalb dieser Weg.

## Nur Objekte auf dieser Render-Ebene werfen den Schatten.
const LAYER := 2
const RESOLUTION := 256

@export var target: Node3D
@export var terrain: Terrain
## Mitte des Objekts über seinem Ursprung und Kantenlänge des Bildausschnitts in Metern.
@export var center_height := 0.95
@export var extent := 3.2

var _camera := Camera3D.new()


func _ready() -> void:
	size = Vector2i(RESOLUTION, RESOLUTION)
	transparent_bg = true
	render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var environment := Environment.new()
	environment.background_mode = Environment.BG_CLEAR_COLOR
	_camera.environment = environment
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.size = extent
	_camera.near = 0.1
	_camera.far = 10.0
	_camera.cull_mask = LAYER
	_camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_camera.basis = Basis.looking_at(-Sun.direction())
	add_child(_camera)
	terrain.set_shadow_source(get_texture(), _camera.basis, extent)


func _process(_delta: float) -> void:
	var center := target.get_global_transform_interpolated().origin + Vector3.UP * center_height
	_camera.position = center + Sun.direction() * 5.0
	terrain.move_shadow(center)
