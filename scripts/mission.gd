class_name Mission
extends Node3D
## Der Ablauf nach der Startszene: Strom, Funk, Luft, Wasser, Zuhause. Kennt die Orte, die Fracht und das
## aktuelle Ziel. Wie es aussieht, steht in scripts/prop.gd und scripts/hud.gd.

signal finished
## Etwas Wichtiges ist passiert, jetzt speichern.
signal progressed

## Die Reihenfolge der Demo. Die Zahl steht im Spielstand.
enum Step { LEAK, POWER, RADIO, AIR, WATER, HOME, NIGHT, DONE }

## Strom: zwei Solarflügel nebeneinander, dahinter die Batterie. Alle Orte sind (x, z).
const POWER_SITE := Vector2(23.0, -7.0)
const OXYGEN_SITE := Vector2(27.5, -12.0)
const WATER_SITE := Vector2(29.0, -10.2)
const OVEN_SITE := Vector2(-326.0, -30.0)
## Frachtkisten: Hügel, Dünen, Berg.
const CRATES := {
	"oxygen": Vector2(182.0, 0.0), "oven": Vector2(-340.0, -21.0), "module": Vector2(-55.0, -227.0),
}
## Geradeaus geht es nicht auf den Berg, dort ist eine Stufe zu steil. Dieser Bogen ist begehbar.
const CLIMB: Array[Vector2] = [Vector2(-25, -48), Vector2(-56, -88), Vector2(-85, -128), Vector2(-75, -154),
		Vector2(-98, -190), Vector2(-98, -230)]
## Wrackteile, die herumliegen: Modell, Ort, Drehung in Grad.
const WRECKS := [["WreckHull", Vector2(-45.5, -15.5), 200.0], ["WreckTank", Vector2(-20.5, 26.0), 40.0],
		["WreckStrut", Vector2(48.0, -46.5), 110.0], ["WreckStrut", Vector2(-3.5, -24.0), 20.0],
		["WreckHull", Vector2(16.5, -27.5), 300.0]]
const BAKE_TIME := 38.0
## So nah muss man einem Wegpunkt kommen, damit der nächste angezeigt wird.
const NEAR_WAYPOINT := 14.0
const SOURCE_REACH := 4.0
const CABLE_COUNT := 260

@export var terrain: Terrain
@export var player: Player
@export var suit: Suit
@export var radio: Radio
@export var hud: Hud
@export var habitat: Habitat
@export var lander: Lander

var step := Step.LEAK

var _cargo: Dictionary[String, Cargo] = {}
var _crates: Dictionary[String, Prop] = {}
var _lids: Dictionary[String, Prop] = {}
var _open := {}  # Schlüssel der Kisten, die schon offen sind
var _crate_spots: Dictionary[String, Interactable] = {}
var _connect_power := Interactable.create("Anschließen", 2.6, 2.4)
var _connect_oxygen := Interactable.create("Anschließen", 2.4, 2.0)
var _fill_oven := Interactable.create("Sand einfüllen", 2.4, 2.6)
var _inflate := Interactable.create("Aufblasen", 2.6, 1.6)
var _use_radio := Interactable.create("Funken", 1.75)
var _baking := -1.0  # Sekunden, seit der Ofen läuft
var _building := false
var _said_summit := false
var _carried: Cargo = null
var _materials: Array[ShaderMaterial] = []
## Eigenes Material ohne den Schatten der Figur: Das getragene Teil ist selbst in diesem Schattenbild, und
## ein Bild zu lesen, während man es zeichnet, verbietet der Browser.
var _carry_look := Prop.make_material()
var _props: Array[Prop] = []
var _cables: MultiMesh


func _ready() -> void:
	var to_sun := Sun.direction()
	var sun_yaw := atan2(-to_sun.x, -to_sun.z)
	var right := Vector2(cos(sun_yaw), -sin(sun_yaw))
	var behind := -Vector2(to_sun.x, to_sun.z).normalized()
	_add_cargo("panel_a", "den Solarflügel", "PanelFolded", "PanelOpen", Vector2(-42.0, -14.0), POWER_SITE - right * 1.5, sun_yaw)
	_add_cargo("panel_b", "den Solarflügel", "PanelFolded", "PanelOpen", Vector2(-18.0, 28.0), POWER_SITE + right * 1.5, sun_yaw)
	_add_cargo("battery", "die Batterie", "Battery", "Battery", Vector2(46.0, -48.0), POWER_SITE + behind * 2.6, sun_yaw + PI)
	_add_cargo("oxygen", "das Sauerstoffgerät", "Oxygen", "Oxygen", CRATES["oxygen"], OXYGEN_SITE, deg_to_rad(110.0))
	_add_cargo("oven", "den Ofen", "Oven", "Oven", CRATES["oven"], OVEN_SITE, deg_to_rad(200.0))
	_add_cargo("water", "das Wasser", "Canister", "Canister", OVEN_SITE + Vector2(0.75, 0.55), WATER_SITE, deg_to_rad(110.0))
	_add_cargo("module", "das Wohnmodul", "HabPack", "HabPack", CRATES["module"], Habitat.SITE, 0.4)
	for key: String in CRATES:
		_add_crate(key)
	for wreck: Array in WRECKS:
		var prop := _add_prop(wreck[0])
		prop.stand_at(wreck[1].x, wreck[1].y, deg_to_rad(wreck[2]))
	_add_radio()
	_add_cables()
	_connect_power.position = _on_ground(POWER_SITE + behind * 2.6)
	_connect_oxygen.position = _on_ground(OXYGEN_SITE)
	_fill_oven.position = _on_ground(OVEN_SITE)
	_inflate.position = _on_ground(Habitat.SITE)
	for thing: Interactable in [_connect_power, _connect_oxygen, _fill_oven, _inflate]:
		add_child(thing)
	_connect_power.used.connect(_on_power)
	_connect_oxygen.used.connect(_on_oxygen)
	_fill_oven.used.connect(_on_oven)
	_inflate.used.connect(_on_inflate)
	_use_radio.used.connect(_on_radio)
	_refresh()


func _process(delta: float) -> void:
	if step == Step.LEAK:
		return
	if _baking >= 0.0:
		_baking += delta
		if _baking >= BAKE_TIME:
			_finish_water()
	hud.machine = clampf(_baking / BAKE_TIME, 0.0, 1.0) if _baking >= 0.0 else -1.0
	_hear_machines()
	_guide()


## Materialien, auf die der Schatten der Figur fällt.
func get_shadow_materials() -> Array[ShaderMaterial]:
	return _materials


func is_carrying() -> bool:
	return _carried != null


## Die Startszene ist geschafft.
func begin() -> void:
	step = Step.POWER
	for key: String in ["panel_a", "panel_b", "battery"]:
		_lay_down(_cargo[key], _cargo[key].spot)
	_refresh()
	progressed.emit()


## Legt das getragene Teil dort ab, wo die Figur steht.
func drop_carried() -> void:
	if not _carried:
		return
	var ahead := player.global_position + player.look_direction() * 0.9
	Sound.play("drop")
	_lay_down(_carried, ahead)
	_carried = null
	player.carry(null, null)
	_refresh()


## Spielstand: Schritt, offene Kisten und wo jedes Teil ist.
func to_save() -> Dictionary:
	var items := {}
	for key: String in _cargo:
		var item := _cargo[key]
		# Getragenes liegt nach dem Laden wieder dort, wo man es zuletzt aufgehoben hat.
		var state := Cargo.State.LYING if item.state == Cargo.State.CARRIED else item.state
		items[key] = [state, item.spot.x, item.spot.z]
	return {"step": step, "items": items, "open": _open.keys(), "baking": _baking >= 0.0}


func from_save(data: Dictionary) -> void:
	step = int(data["step"]) as Step
	for key: String in data["open"]:
		_open_crate(key, true)
	for key: String in data["items"]:
		var entry: Array = data["items"][key]
		var item := _cargo[key]
		match int(entry[0]):
			Cargo.State.LYING:
				_lay_down(item, Vector3(entry[1], 0.0, entry[2]))
			Cargo.State.PLACED:
				_set_up(item)
	if step > Step.POWER:
		_lay_power_cables()
		_cargo["battery"].placed.set_powered(true)
	if step > Step.AIR:
		suit.capacity = Suit.LARGE_TANK
		_cargo["oxygen"].placed.set_powered(true)
		_lay_cable(POWER_SITE + Vector2(1.0, -3.0), OXYGEN_SITE)
	if data["baking"]:
		_finish_water()
	if step >= Step.NIGHT:
		_cargo["module"].placed.put_away()
		_lay_home_cables()
		habitat.build_at_once()
	_refresh()


# --- Aufbau --------------------------------------------------------------------------------

func _add_prop(mesh_name: String, solid := true, shaded := true) -> Prop:
	var prop := Prop.new(terrain, mesh_name, solid, shaded)
	add_child(prop)
	_materials.append(prop.material)
	_props.append(prop)
	return prop


func _add_cargo(key: String, title: String, mesh_name: String, placed_name: String, spot: Vector2, slot: Vector2, yaw: float) -> void:
	var item := Cargo.new()
	item.key = key
	item.title = title
	item.spot = _on_ground(spot)
	item.slot = _on_ground(slot)
	item.slot_yaw = yaw
	item.yaw = randf() * TAU
	item.lying = _add_prop(mesh_name, false)
	item.placed = _add_prop(placed_name)
	item.placed.set_powered(false)
	item.flag = _add_prop("Stake", false)
	item.take = Interactable.create("Nehmen", 2.1)
	item.drop = Interactable.create("Aufstellen", 2.8)
	item.drop.position = item.slot
	item.take.used.connect(_take.bind(item))
	item.drop.used.connect(_put_down.bind(item))
	add_child(item.take)
	add_child(item.drop)
	_cargo[key] = item


func _add_crate(key: String) -> void:
	var at: Vector2 = CRATES[key]
	var yaw := atan2(at.x, at.y)  # Vorderseite zum Startpunkt
	var crate := _add_prop("Crate")
	crate.stand_at(at.x, at.y, yaw, 0.05)
	var lid := _add_prop("CrateLid", false, false)
	lid.material.set_shader_parameter("ground_height", crate.position.y)
	_crates[key] = crate
	_lids[key] = lid
	_turn_lid(0.0, key)
	var chute := _add_prop("Chute", false, false)
	var beside := at + Vector2(3.6, 3.2).rotated(-yaw)
	chute.stand_at(beside.x, beside.y, yaw + 0.5)
	var spot := Interactable.create("Öffnen", 2.4, 1.2)
	spot.position = _on_ground(at)
	spot.used.connect(_open_crate.bind(key, false))
	add_child(spot)
	_crate_spots[key] = spot


## Das Funkgerät hängt in der Kapsel an der Wand rechts neben dem Fenster.
func _add_radio() -> void:
	var room: CapsuleInterior = lander.get_node("Interior")
	var set_up := MeshInstance3D.new()
	set_up.mesh = Prop.get_mesh("Radio")
	var look := ShaderMaterial.new()
	look.shader = preload("res://shaders/indoor_prop.gdshader")
	for key: String in Prop.TEXTURES:
		look.set_shader_parameter(key, Prop.TEXTURES[key])
	set_up.material_override = look
	var place := CapsuleInterior.at_wall(deg_to_rad(59.5), 1.33, 1.87)
	set_up.transform = place * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
	room.add_child(set_up)
	var shelf := MeshInstance3D.new()
	var board := BoxMesh.new()
	board.size = Vector3(0.40, 0.018, 0.21)
	shelf.mesh = board
	var plain := StandardMaterial3D.new()
	plain.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	plain.albedo_color = Color(0.30, 0.295, 0.29)
	shelf.material_override = plain
	shelf.transform = place.translated_local(Vector3(0, -0.009, 0.0))
	room.add_child(shelf)
	_use_radio.position = CapsuleInterior.at_wall(deg_to_rad(59.5), 0.0, 1.87).origin
	_use_radio.needs_look = true
	room.add_child(_use_radio)


func _add_cables() -> void:
	_cables = MultiMesh.new()
	_cables.transform_format = MultiMesh.TRANSFORM_3D
	_cables.mesh = Prop.get_mesh("Cable")
	_cables.instance_count = CABLE_COUNT
	_cables.visible_instance_count = 0
	var lines := MultiMeshInstance3D.new()
	lines.multimesh = _cables
	lines.material_override = Prop.make_material()
	lines.custom_aabb = AABB(Vector3(-5, -5, -30), Vector3(60, 12, 60))
	add_child(lines)
	_materials.append(lines.material_override)


func _on_ground(at: Vector2) -> Vector3:
	return Vector3(at.x, terrain.get_height(at.x, at.y), at.y)


## Kabel auf dem Boden, in leichten Bögen und kurzen Stücken.
func _lay_cable(from: Vector2, to: Vector2) -> void:
	var count := ceili(from.distance_to(to) / 0.3)
	var side := (to - from).orthogonal().normalized()
	var last := Vector3.ZERO
	for k in count + 1:
		var t := float(k) / count
		var bow := sin(t * PI) * (0.35 + 0.18 * sin(t * 5.0 + from.x))
		var here := _on_ground(from.lerp(to, t) + side * bow) + Vector3.UP * 0.02
		if k > 0 and _cables.visible_instance_count < CABLE_COUNT:
			var way := here - last
			var turn := Basis.looking_at(way.normalized())
			_cables.set_instance_transform(_cables.visible_instance_count,
					Transform3D(turn * Basis.from_scale(Vector3(1, 1, way.length() * 1.04)), last))
			_cables.visible_instance_count += 1
		last = here


func _lay_power_cables() -> void:
	var battery := Vector2(_cargo["battery"].slot.x, _cargo["battery"].slot.z)
	for key: String in ["panel_a", "panel_b"]:
		var item := _cargo[key]
		var plug := item.slot + Basis(Vector3.UP, item.slot_yaw) * Vector3(0, 0, 1.0)
		_lay_cable(Vector2(plug.x, plug.z), battery)
	var foot := lander.to_global(Vector3(3.5, 0, 0)) if lander.to_global(Vector3(3.5, 0, 0)).x > lander.to_global(Vector3(-3.5, 0, 0)).x \
			else lander.to_global(Vector3(-3.5, 0, 0))
	_lay_cable(battery, Vector2(foot.x, foot.z))


func _lay_home_cables() -> void:
	var side := habitat.to_global(Vector3(3.6, 0, 0.3))
	_lay_cable(WATER_SITE, Vector2(side.x, side.z))


# --- Fracht --------------------------------------------------------------------------------

func _lay_down(item: Cargo, at: Vector3) -> void:
	item.state = Cargo.State.LYING
	item.spot = _on_ground(Vector2(at.x, at.z))
	item.placed.put_away()
	var in_crate := false
	if CRATES.has(item.key):  # noch in seiner Kiste?
		in_crate = Vector2(at.x, at.z).distance_to(CRATES[item.key]) < 0.3
	item.lying.stand_at(at.x, at.z, item.yaw, -0.09 if in_crate else 0.0)
	if in_crate:
		item.lying.transform = _crates[item.key].transform * Transform3D(Basis.IDENTITY, Vector3(0, 0.09, 0))
	item.take.position = item.spot


func _take(item: Cargo) -> void:
	if _carried:
		return
	_carried = item
	item.state = Cargo.State.CARRIED
	item.lying.put_away()
	player.carry(item.lying.mesh, _carry_look)
	Sound.play("pickup")
	_refresh()
	progressed.emit()


func _put_down(item: Cargo) -> void:
	if _carried != item:
		return
	_carried = null
	player.carry(null, null)
	_set_up(item)
	# Wer genau auf dem Platz steht, wird sanft daneben geschoben.
	player.keep_away_from(item.slot, item.placed.radius() + 0.45, 0.8)
	Sound.play("place")
	if item.key == "water":
		step = Step.HOME
		_lay_cable(OXYGEN_SITE, WATER_SITE)
		hud.celebrate("Wasser")
		radio.say("water")
	_refresh()
	progressed.emit()


func _set_up(item: Cargo) -> void:
	item.state = Cargo.State.PLACED
	item.spot = item.slot
	item.lying.put_away()
	item.placed.stand_at(item.slot.x, item.slot.z, item.slot_yaw)


func _open_crate(key: String, at_once: bool) -> void:
	_open[key] = true
	if at_once:
		_turn_lid(1.0, key)
		return
	Sound.play("crate_open")
	var tween := create_tween()
	tween.tween_method(_turn_lid.bind(key), 0.0, 1.0, 0.9).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_lay_down(_cargo[key], _cargo[key].spot)
	_refresh()
	if key == "module" and not _said_summit:
		_said_summit = true
		radio.say("summit")
	progressed.emit()


func _turn_lid(share: float, key: String) -> void:
	var lid := _lids[key]
	lid.transform = _crates[key].transform * Transform3D(Basis(Vector3.RIGHT, deg_to_rad(112.0) * share), Vector3(0, 0.75, 0.45))
	lid.visible = true


# --- Schritte ------------------------------------------------------------------------------

func _on_power() -> void:
	step = Step.RADIO
	_lay_power_cables()
	_cargo["battery"].placed.set_powered(true)
	Sound.play("connect")
	hud.celebrate("Strom")
	_refresh()
	progressed.emit()


func _on_radio() -> void:
	step = Step.AIR
	radio.say("found")
	_refresh()
	progressed.emit()


func _on_oxygen() -> void:
	step = Step.WATER
	_cargo["oxygen"].placed.set_powered(true)
	_lay_cable(POWER_SITE + Vector2(1.0, -3.0), OXYGEN_SITE)
	suit.capacity = Suit.LARGE_TANK
	Sound.play("connect")
	hud.celebrate("Größerer Tank")
	radio.say("air")
	_refresh()
	progressed.emit()


func _on_oven() -> void:
	_baking = 0.0
	_cargo["oven"].placed.set_powered(true)
	Sound.play("connect")
	radio.say("baking")
	_refresh()
	progressed.emit()


func _finish_water() -> void:
	_baking = -1.0
	_cargo["oven"].placed.set_powered(false)
	_lay_down(_cargo["water"], _cargo["water"].spot)
	Sound.stop("oven", 1.5)
	Sound.play("goal")
	_refresh()
	progressed.emit()


func _on_inflate() -> void:
	_building = true
	_refresh()
	_cargo["module"].placed.put_away()
	player.shake(0.3)
	# Wer auf dem Bauplatz steht, wird sanft nach draußen geschoben.
	player.keep_away_from(habitat.global_position, 6.4, Habitat.INFLATE_TIME)
	await habitat.inflate()
	_building = false
	step = Step.NIGHT
	player.shake(0.5)
	_lay_home_cables()
	hud.celebrate("Modul 1")
	radio.say("home")
	_refresh()
	progressed.emit()


func finish() -> void:
	step = Step.DONE
	_refresh()
	progressed.emit()


## Was gerade benutzbar ist und welche Fähnchen stehen.
func _refresh() -> void:
	for key: String in _cargo:
		var item := _cargo[key]
		item.take.enabled = item.state == Cargo.State.LYING and not _carried
		item.drop.enabled = item.state == Cargo.State.CARRIED
		if item.state == Cargo.State.CARRIED:
			item.flag.stand_at(item.slot.x, item.slot.z, 0.6)
		else:
			item.flag.put_away()
	for key: String in _crate_spots:
		_crate_spots[key].enabled = not _open.has(key) and not _carried and step == _step_of(key)
	_connect_power.enabled = step == Step.POWER and _power_count() == 3
	_use_radio.enabled = step == Step.RADIO
	_connect_oxygen.enabled = step == Step.AIR and _cargo["oxygen"].is_done()
	_fill_oven.enabled = step == Step.WATER and _cargo["oven"].is_done() and _baking < 0.0 \
			and _cargo["water"].state == Cargo.State.HIDDEN
	_inflate.enabled = step == Step.HOME and _cargo["module"].is_done() and not _building
	habitat.bed.enabled = step == Step.NIGHT


func _step_of(key: String) -> Step:
	return {"oxygen": Step.AIR, "oven": Step.WATER, "module": Step.HOME}[key]


func _power_count() -> int:
	return int(_cargo["panel_a"].is_done()) + int(_cargo["panel_b"].is_done()) + int(_cargo["battery"].is_done())


## Ziel, Text und Markierung für die Anzeige.
func _guide() -> void:
	hud.detail = ""
	hud.target = Vector3.INF
	var inside := player.in_room()
	match step:
		Step.POWER:
			hud.goal = "Stell den Strom wieder her"
			if _carried:
				hud.goal = "Bring %s zur Solaranlage" % _carried.title
				hud.target = _carried.slot
			elif _power_count() == 3:
				hud.goal = "Schließ die Batterie an"
				hud.target = _connect_power.position
			else:
				hud.detail = "%d von 3 Teilen" % _power_count()
				hud.target = _nearest_part()
		Step.RADIO:
			hud.goal = "Funk das Raumschiff an" if inside else "Die Kapsel hat Strom. Geh zum Funkgerät"
			hud.target = _use_radio.global_position if inside else lander.get_node("DoorOutside").global_position
		Step.AIR:
			_guide_cargo("oxygen", "Hol das Sauerstoffgerät vom Hügel", "Bring das Sauerstoffgerät zur Basis")
			if _cargo["oxygen"].is_done():
				hud.goal = "Schließ das Sauerstoffgerät an"
				hud.target = _connect_oxygen.position
		Step.WATER:
			_guide_water()
		Step.HOME:
			_guide_cargo("module", "Hol das Wohnmodul vom Berg", "Bring das Wohnmodul zum Bauplatz")
			if _building:
				hud.goal = "Modul 1 richtet sich auf"
			elif _cargo["module"].is_done():
				hud.goal = "Blas das Wohnmodul auf"
				hud.target = _inflate.position
			else:
				hud.target = _by_waypoints(hud.target)
		Step.NIGHT:
			hud.goal = "Leg dich schlafen" if inside and habitat.room.visible else "Betritt dein neues Zuhause"
			hud.target = habitat.bed.global_position if inside and habitat.room.visible else habitat.door_outside.global_position
		Step.DONE:
			hud.goal = ""
	# Steht man im falschen Raum, geht es zuerst zur Tür hinaus.
	var in_lander: bool = inside and lander.get_node("Interior").visible
	if in_lander and step != Step.RADIO and step != Step.DONE:
		hud.target = lander.get_node("DoorInside").global_position
	elif inside and not in_lander and step != Step.NIGHT and step != Step.DONE:
		hud.target = habitat.door_inside.global_position


func _guide_cargo(key: String, fetch: String, bring: String) -> void:
	var item := _cargo[key]
	if item.state == Cargo.State.HIDDEN:
		hud.goal = fetch
		hud.target = _on_ground(CRATES[key])
	else:
		hud.goal = bring if item.state == Cargo.State.CARRIED else fetch if _open.has(key) and item.spot.distance_to(_on_ground(CRATES[key])) < 1.0 else "Hol %s" % item.title
		hud.target = item.target()


func _guide_water() -> void:
	var oven := _cargo["oven"]
	var water := _cargo["water"]
	if not oven.is_done():
		_guide_cargo("oven", "Hol den Ofen in den Dünen", "Stell den Ofen auf den dunklen Sand")
	elif _baking >= 0.0:
		hud.goal = "Der Ofen holt Wasser aus dem Sand"
		hud.target = oven.slot
	elif water.state == Cargo.State.HIDDEN:
		hud.goal = "Füll Sand in den Ofen"
		hud.target = oven.slot
	else:
		hud.goal = "Bring das Wasser zur Basis" if water.state == Cargo.State.CARRIED else "Nimm das Wasser mit"
		hud.target = water.target()


func _nearest_part() -> Vector3:
	var best := Vector3.INF
	for key: String in ["panel_a", "panel_b", "battery"]:
		var item := _cargo[key]
		if item.state == Cargo.State.LYING and (best == Vector3.INF
				or item.spot.distance_to(player.global_position) < best.distance_to(player.global_position)):
			best = item.spot
	return best


## Auf dem Weg zum Berg und zurück zeigt die Markierung immer den nächsten Punkt des begehbaren Bogens.
func _by_waypoints(end: Vector3) -> Vector3:
	var here := Vector2(player.global_position.x, player.global_position.z)
	var route := CLIMB.duplicate()
	route.append(CRATES["module"])
	route.push_front(Vector2(4.0, -8.0))
	var up := end.distance_to(_on_ground(CRATES["module"])) < end.distance_to(_on_ground(Habitat.SITE))
	# Wo auf dem Bogen man gerade ist
	var best := 0
	var best_distance := INF
	var best_share := 0.0
	for k in route.size() - 1:
		var part: Vector2 = route[k + 1] - route[k]
		var share := clampf((here - route[k]).dot(part) / part.length_squared(), 0.0, 1.0)
		var distance := here.distance_to(route[k] + part * share)
		if distance < best_distance:
			best_distance = distance
			best = k
			best_share = share
	var next := best + 1 if up else best
	var step_on := 1 if up else -1
	while next > 0 and next < route.size() - 1 and here.distance_to(route[next]) < NEAR_WAYPOINT:
		next += step_on
	if (up and next >= route.size() - 1) or (not up and (next <= 0 or best == 0 and best_share < 0.5)):
		return end
	return _on_ground(route[next])


func _hear_machines() -> void:
	var ears := player.global_position
	var outside := not player.in_room()
	var machine := _cargo["oxygen"]
	var runs := step > Step.AIR and outside
	suit.at_source = runs and machine.slot.distance_to(ears) < SOURCE_REACH
	Sound.loop("machine", _loudness(machine.slot, ears) if runs else 0.0, 0.4)
	Sound.loop("oven", _loudness(_cargo["oven"].slot, ears) if _baking >= 0.0 else 0.0, 0.4)


func _loudness(from: Vector3, ears: Vector3) -> float:
	var near := 1.0 - clampf(from.distance_to(ears) / 22.0, 0.0, 1.0)
	return near * near
