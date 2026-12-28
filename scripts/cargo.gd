class_name Cargo
extends RefCounted
## Ein Teil, das man trägt: Es liegt irgendwo, wird mitgenommen und an seinem festen Platz aufgestellt.

enum State { HIDDEN, LYING, CARRIED, PLACED }

var key: String
## Bezeichnung mit Artikel im vierten Fall, für die Ziele: „die Batterie“.
var title: String
var state := State.HIDDEN
## Wo es gerade liegt.
var spot := Vector3.ZERO
var yaw := 0.0
## Sein fester Platz.
var slot := Vector3.ZERO
var slot_yaw := 0.0
var lying: Prop
var placed: Prop
var take := Interactable.new()
var drop := Interactable.new()
## Fähnchen am Platz, solange man es dorthin trägt.
var flag: Prop


func is_done() -> bool:
	return state == State.PLACED


## Wo man als Nächstes hinmuss.
func target() -> Vector3:
	return slot if state == State.CARRIED else spot
