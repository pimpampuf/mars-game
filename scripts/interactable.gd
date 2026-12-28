class_name Interactable
extends Node3D
## Etwas, das man aus der Nähe benutzen kann. Die Hauptszene zeigt dazu einen Knopf.

signal used

const GROUP := "interactable"
## So weit darf es seitlich vom Blick liegen, wenn man hinschauen muss (Kosinus von 45 Grad).
const LOOK_LIMIT := 0.707

@export var text := "Benutzen"
@export var reach := 2.0
## In engen Räumen ist alles nah, dort muss man auch hinschauen.
@export var needs_look := false
## So viele Sekunden muss man den Knopf halten, 0 = einmal tippen genügt.
@export var hold := 0.0

var enabled := true


static func create(label: String, distance: float, hold_time := 0.0) -> Interactable:
	var thing := Interactable.new()
	thing.text = label
	thing.reach = distance
	thing.hold = hold_time
	thing.enabled = false
	return thing


func _ready() -> void:
	add_to_group(GROUP)


## Das nächste benutzbare Ding in Reichweite, sonst null. `look` ist die Blickrichtung.
static func nearest(tree: SceneTree, from: Vector3, look: Vector3) -> Interactable:
	var best: Interactable = null
	var best_distance := INF
	for node: Interactable in tree.get_nodes_in_group(GROUP):
		if not node.enabled:
			continue
		var distance := node.global_position.distance_to(from)
		if distance < node.reach and distance < best_distance \
				and (not node.needs_look or look.dot(from.direction_to(node.global_position)) > LOOK_LIMIT):
			best = node
			best_distance = distance
	return best
