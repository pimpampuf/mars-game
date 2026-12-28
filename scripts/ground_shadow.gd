class_name GroundShadow
extends Node3D
## Schatten eines stehenden Gegenstands auf dem Boden. Eine kleine Kamera nimmt einmal aus Richtung der Sonne
## seinen Umriss auf, ein Gitter knapp über dem Gelände dunkelt den Boden ab.

const SHADER := preload("res://shaders/ground_shadow.gdshader")
## Nur Dinge auf dieser Render-Ebene werfen so einen Schatten.
const LAYER := 8
const VIEW_DISTANCE := 160.0

var _camera := Camera3D.new()
var _picture := SubViewport.new()
var _patch := MeshInstance3D.new()
var _material := ShaderMaterial.new()
var _height := 1.0
var _extent := 1.0


## `height`: Höhe des Gegenstands, `extent`: Kantenlänge der Aufnahme. Beide in Metern.
func _init(terrain: Terrain, height: float, extent: float, resolution := 128) -> void:
	_height = height
	_extent = extent
	top_level = true
	_picture.size = Vector2i(resolution, resolution)
	_picture.transparent_bg = true
	_picture.render_target_update_mode = SubViewport.UPDATE_DISABLED
	var environment := Environment.new()
	environment.background_mode = Environment.BG_CLEAR_COLOR
	_camera.environment = environment
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.size = extent
	_camera.near = 0.1
	_camera.far = extent * 2.0
	_camera.cull_mask = LAYER
	_camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_camera.basis = Basis.looking_at(-Sun.direction())
	_picture.add_child(_camera)
	add_child(_picture)
	_material.shader = SHADER
	terrain.describe_ground(_material)
	# Die Sonne steht tief: So weit reicht der Schatten vom Fuß des Gegenstands aus.
	var length := height / tan(deg_to_rad(Sun.ELEVATION_DEG)) + extent * 0.6
	var grid := PlaneMesh.new()
	grid.size = Vector2(extent, length + extent * 0.5)
	grid.center_offset = Vector3(0.0, 0.0, -length * 0.5 + extent * 0.25)
	grid.subdivide_width = ceili(grid.size.x / 0.5)
	grid.subdivide_depth = ceili(grid.size.y / 0.5)
	_patch.mesh = grid
	_patch.material_override = _material
	_patch.extra_cull_margin = 6.0
	_patch.visibility_range_end = VIEW_DISTANCE
	_patch.basis = Basis(Vector3.UP, atan2(Sun.direction().x, Sun.direction().z))
	add_child(_patch)
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


## Nimmt den Umriss an dieser Stelle auf. Der Gegenstand muss dort schon stehen und sichtbar sein.
func capture(foot: Vector3) -> void:
	var center := foot + Vector3.UP * _height * 0.5
	_camera.position = center + Sun.direction() * _extent
	_patch.position = foot
	_material.set_shader_parameter("mask", _picture.get_texture())
	_material.set_shader_parameter("center", center)
	_material.set_shader_parameter("to_sun", _camera.basis)
	_material.set_shader_parameter("extent", _extent)
	_picture.render_target_update_mode = SubViewport.UPDATE_ONCE


## 0 = kein Schatten, 1 = voller Schatten.
func set_strength(strength: float) -> void:
	_material.set_shader_parameter("strength", strength)
