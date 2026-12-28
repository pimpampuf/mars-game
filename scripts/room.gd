class_name Room
extends Node3D
## Ein Innenraum, in dem man laufen kann. Der Boden ist bei y = 0, die Tür zeigt nach -Z.

## So weit kann man sich von der Mitte entfernen, ohne in Möbeln zu stehen.
var walk_radius := 1.2
## Hier steht man nach dem Eintreten, um `start_turn` von der Tür weggedreht.
var start := Vector3.ZERO
var start_turn := 0.0
