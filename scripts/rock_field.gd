class_name RockField
extends Resource
## Vorberechnete Felsen, erzeugt von tools/bake_rocks.gd. Jede Gruppe ist ein
## Kartenquadrat voller Felsen gleicher Form und Größenklasse.

enum Size { SMALL, MEDIUM, LARGE }

@export var meshes: Array[ArrayMesh]
@export var group_mesh: PackedInt32Array
@export var group_size: PackedInt32Array
@export var group_bounds: Array[AABB]
## 12 Werte pro Fels, genau das Format von MultiMesh.buffer.
@export var group_buffer: Array[PackedFloat32Array]
