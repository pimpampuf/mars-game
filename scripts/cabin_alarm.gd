class_name CabinAlarm
extends Node3D
## Licht, Bildschirme, Luftzug, Funken und Ton der Startszene. Gehört in den Innenraum der Kapsel.
## Den Ablauf bestimmt scripts/leak_scene.gd, hier steht nur, wie er aussieht und klingt.

## Die drei Phasen: Alarm, Notsystem, Atemnot (Sekunden seit dem Aufwachen).
const EMERGENCY := 10.0
const CHOKING := 20.0
## Eine Umdrehung zeigt zwei Lichtkegel, das ergibt rund ein Blinken je Sekunde.
const BEACON_SPEED := 3.1
## Nach dem Abdichten: Wann der Alarm verstummt und wie lange die Lampen zum Angehen brauchen.
const QUIET_AFTER := 1.15
const LAMP_TIME := 1.3
const REFILL_TIME := 5.0
## Offene Kabelenden, wie in damage() von tools/blender/interior.py (Winkel, Radius, Höhe).
const SPARKS: Array[Vector3] = [Vector3(278.0, 1.70, 1.64), Vector3(293.0, 1.67, 1.72)]
const DRAFT_COUNT := 90

enum Mode { OFF, ALARM, RECOVERING }

var _mode := Mode.OFF
var _time := 0.0
var _limit := 30.0
var _turn := 0.0
var _pressure := 1.0
var _next_spark := 1.0
var _next_creak := 4.0
var _screens: Array[ShaderMaterial] = []
var _value := Label3D.new()
var _title := Label3D.new()
var _beam := ShaderMaterial.new()
var _draft := ShaderMaterial.new()
var _parts: Array[Node3D] = []
var _sparks: Array[CPUParticles3D] = []


func _ready() -> void:
	_add_draft()
	for spot in SPARKS:
		_add_sparks(CapsuleInterior.at_wall(deg_to_rad(spot.x), spot.z, spot.y).origin)
	_show_state(Vector4(1, 0, 0, 0), 0.0)


## Die Bildschirme auf den Pulten, `gauge` ist der mit der Druckanzeige.
func use_screens(materials: Array[ShaderMaterial], gauge: MeshInstance3D) -> void:
	_screens = materials
	for label: Label3D in [_title, _value]:
		label.pixel_size = 0.0005
		label.shaded = false
		label.double_sided = false
		label.outline_size = 0
		gauge.add_child(label)
	_title.text = "DRUCK"
	_title.font_size = 100
	_title.position = Vector3(-0.09, 0.052, 0.002)
	_value.font_size = 118
	_value.position = Vector3(0.10, 0.052, 0.002)


## Beginn: Alles ist schon in Aufruhr.
func start(limit: float) -> void:
	_mode = Mode.ALARM
	_time = 0.0
	_limit = limit
	_next_spark = 0.8
	_next_creak = 3.5
	if _parts.size() == 1:
		_add_beam()
	# Erst hier, beim Laden steht die Kapsel noch nicht an ihrem Platz.
	_draft.set_shader_parameter("hole", to_global(CapsuleInterior.at_wall(CapsuleInterior.HOLE_ANGLE,
			CapsuleInterior.HOLE_HEIGHT, CapsuleInterior.WALL_RADIUS).origin))
	Sound.stop("capsule_hum", 0.1)
	Sound.loop("alarm", 1.0, 0.3)
	Sound.loop("hiss", 1.0, 0.2)
	Sound.loop("breath_calm", 1.0, 1.0, 5.0)
	Sound.play("creak1")


## Zurück auf Anfang, ohne Ton. Das Bild ist dabei schwarz.
func reset() -> void:
	_mode = Mode.OFF
	_time = 0.0
	_show_state(Vector4(0, 1, 0, 0), 1.0)
	_set_pressure(1.0)


## Das Loch ist zu. `at_once`: ohne Übergang, zum Testen und beim Laden eines Spielstands.
func recover(at_once: bool) -> void:
	_mode = Mode.RECOVERING
	_time = 100.0 if at_once else 0.0
	Sound.stop("hiss", 0.9)
	if at_once:
		for key: String in ["alarm", "rush", "emergency", "breath_heavy", "breath_calm", "heartbeat"]:
			Sound.stop(key, 0.2)
	_process(0.0)


## Wie laut es am Loch zischt, je nach Entfernung.
func hear_from(place: Vector3) -> void:
	if _mode == Mode.ALARM:
		var spot := CapsuleInterior.at_wall(CapsuleInterior.HOLE_ANGLE, CapsuleInterior.HOLE_HEIGHT, 1.9).origin
		Sound.loop("hiss", 1.0, 0.3, remap(clampf(to_global(spot).distance_to(place), 0.5, 3.2), 0.5, 3.2, 3.0, -7.0))


func _process(delta: float) -> void:
	if _mode == Mode.OFF:
		return
	_time += delta
	_turn = wrapf(_turn + delta * BEACON_SPEED, 0.0, TAU)
	if _mode == Mode.ALARM:
		_run_alarm(delta)
	else:
		_run_recovery()


func _run_alarm(delta: float) -> void:
	var before := _time - delta
	if before < EMERGENCY and _time >= EMERGENCY:
		Sound.play("power_down", 0.0)
		Sound.loop("emergency", 1.0, 1.0)
		Sound.loop("rush", 0.8, 3.0)
	if before < CHOKING and _time >= CHOKING:
		Sound.stop("breath_calm", 0.6)
		Sound.loop("breath_heavy", 1.0, 0.6)
		Sound.loop("heartbeat", 1.0, 2.0)
		Sound.loop("rush", 1.0, 4.0, 3.0)
	var low := 0.0
	if _time > EMERGENCY:  # flackert erst, bevor es brennt
		var since := _time - EMERGENCY
		low = 1.0 if since > 1.1 else float(fmod(since * 7.0, 1.0) > 0.55 - since * 0.4)
	# Die Deckenlampen zucken am Anfang noch ein paarmal.
	var lamps := 0.35 if _time < 2.6 and fmod(_time * 3.7, 1.0) < 0.12 else 0.0
	_show_state(Vector4(lamps, 1.0, low, _turn), 1.0)
	_set_pressure(1.0 - _time / _limit)
	_next_spark -= delta
	if _next_spark < 0.0:
		_next_spark = randf_range(0.9, 3.2)
		_sparks[randi() % _sparks.size()].restart()
		Sound.play("spark1" if randf() < 0.6 else "spark2", randf_range(-6.0, 0.0), randf_range(0.9, 1.15))
	_next_creak -= delta
	if _next_creak < 0.0:
		_next_creak = randf_range(5.0, 9.0)
		Sound.play("creak1" if randf() < 0.5 else "creak2", randf_range(-5.0, 0.0), randf_range(0.8, 1.1))


func _run_recovery() -> void:
	var since := _time - QUIET_AFTER
	var lamps := 0.0
	if since > 0.0:
		for key: String in ["alarm", "rush", "emergency", "breath_heavy", "heartbeat"]:
			Sound.stop(key, 0.25)
		# Kurzes Zucken, dann brennen sie.
		lamps = smoothstep(0.55, LAMP_TIME, since)
		if since < 0.75 and fmod(since * 6.0, 1.0) < 0.3:
			lamps = 0.6
	if since > 0.0 and since < 0.1 and lamps < 0.99 and not _value.has_meta("up"):
		_value.set_meta("up", true)
		Sound.play("power_up")
		Sound.loop("capsule_hum", 1.0, 2.5)
	var red := 1.0 - smoothstep(-0.05, 0.05, since)
	var low := (1.0 - smoothstep(0.2, 1.0, since)) if _pressure < 0.67 else 0.0
	_show_state(Vector4(lamps, red, low * (1.0 - lamps), _turn), 1.0 - smoothstep(-1.0, -0.4, since))
	if since > 0.0:
		_set_pressure(move_toward(_pressure, 1.0, get_process_delta_time() / REFILL_TIME))
	if _time > 90.0:
		_set_pressure(1.0)
	if since > REFILL_TIME + 1.0 and _pressure >= 1.0:
		_show_state(Vector4(1, 0, 0, 0), 0.0)
		_mode = Mode.OFF


func _show_state(light: Vector4, leak: float) -> void:
	RenderingServer.global_shader_parameter_set("cabin_light", light)
	_beam.set_shader_parameter("strength", leak * (1.0 - 0.7 * light.x))
	_draft.set_shader_parameter("strength", leak)
	for part in _parts:
		part.visible = leak > 0.0
	for material in _screens:
		material.set_shader_parameter("trouble", leak)


func _set_pressure(share: float) -> void:
	_pressure = share
	for material in _screens:
		material.set_shader_parameter("level", share)
	_value.text = "%d %%" % roundi(share * 100.0)
	var color := Color(1.0, 0.16, 0.1).lerp(Color(0.25, 1.0, 0.45), smoothstep(0.55, 0.85, share))
	_value.modulate = color
	_title.modulate = color


## Schlauch vom Loch aus in Richtung des Sonnenlichts. UV.y läuft vom Loch zum Ende.
func _add_beam() -> void:
	const SIDES := 22
	const LENGTH := 3.55
	var wall := CapsuleInterior.at_wall(CapsuleInterior.HOLE_ANGLE, CapsuleInterior.HOLE_HEIGHT, CapsuleInterior.WALL_RADIUS)
	var way := -(global_basis.inverse() * Sun.direction()).normalized() * LENGTH
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ring in 2:
		for k in SIDES + 1:
			var angle := TAU * k / SIDES
			var ragged := 1.0 + 0.16 * sin(angle * 5.0) * float(k % SIDES != 0)
			var flat := Vector2(cos(angle) * 0.19, sin(angle) * 0.075).rotated(0.36) * ragged
			var out := Vector2(cos(angle) / 0.19, sin(angle) / 0.075).normalized().rotated(0.36)
			tool.set_uv(Vector2(float(k) / SIDES, ring))
			tool.set_normal((wall.basis * Vector3(out.x, out.y, 0.0)).normalized())
			tool.add_vertex(wall * Vector3(flat.x, flat.y, 0.0) + way * ring)
	for k in SIDES:
		for corner: int in [k, k + 1, k + SIDES + 1, k + 1, k + SIDES + 2, k + SIDES + 1]:
			tool.add_index(corner)
	_beam.shader = preload("res://shaders/sunbeam.gdshader")
	_add_part(tool.commit(), _beam)


func _add_draft() -> void:
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_custom_data = true
	multi.mesh = QuadMesh.new()
	multi.instance_count = DRAFT_COUNT
	var random := RandomNumberGenerator.new()
	random.seed = 4
	for k in DRAFT_COUNT:
		var angle := random.randf() * TAU
		var place := Vector3(sin(angle) * 1.5, random.randf_range(0.3, 2.3), cos(angle) * 1.5) * Vector3(random.randf_range(0.3, 1.0), 1.0, 1.0)
		multi.set_instance_transform(k, Transform3D(Basis.IDENTITY, place))
		multi.set_instance_custom_data(k, Color(random.randf_range(0.5, 1.0), random.randf(), random.randf(), random.randf()))
	_draft.shader = preload("res://shaders/draft.gdshader")
	var streaks := MultiMeshInstance3D.new()
	streaks.multimesh = multi
	streaks.material_override = _draft
	streaks.custom_aabb = AABB(Vector3(-2.2, 0, -2.2), Vector3(4.4, 3, 4.4))
	add_child(streaks)
	_parts.append(streaks)


func _add_part(mesh: Mesh, material: ShaderMaterial) -> void:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = material
	add_child(part)
	_parts.append(part)


func _add_sparks(place: Vector3) -> void:
	var look := StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	look.vertex_color_use_as_albedo = true
	look.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	var quad := QuadMesh.new()
	quad.size = Vector2(0.007, 0.007)
	quad.material = look
	var fade := Gradient.new()
	fade.set_color(0, Color(1.0, 0.95, 0.8))
	fade.set_color(1, Color(1.0, 0.25, 0.02, 0.0))
	var sparks := CPUParticles3D.new()
	sparks.mesh = quad
	sparks.position = place
	sparks.emitting = false
	sparks.one_shot = true
	sparks.amount = 26
	sparks.lifetime = 0.75
	sparks.explosiveness = 0.92
	sparks.direction = Vector3(-place.x, 0.5, -place.z).normalized()
	sparks.spread = 75.0
	sparks.initial_velocity_min = 0.4
	sparks.initial_velocity_max = 1.9
	sparks.gravity = Vector3(0, -3.71, 0)
	sparks.scale_amount_min = 0.5
	sparks.color_ramp = fade
	add_child(sparks)
	_sparks.append(sparks)
