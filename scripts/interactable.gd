class_name Interactable
extends Node3D
## Etwas, das man aus der Nähe benutzen kann. Die Hauptszene zeigt dazu einen Knopf.

signal used

const GROUP := "interactable"

@export var text := "Benutzen"
@export var reach := 2.0

var enabled := true


func _ready() -> void:
	add_to_group(GROUP)


## Das nächste benutzbare Ding in Reichweite, sonst null.
static func nearest(tree: SceneTree, from: Vector3) -> Interactable:
	var best: Interactable = null
	var best_distance := INF
	for node: Interactable in tree.get_nodes_in_group(GROUP):
		var distance := node.global_position.distance_to(from)
		if node.enabled and distance < node.reach and distance < best_distance:
			best = node
			best_distance = distance
	return best
