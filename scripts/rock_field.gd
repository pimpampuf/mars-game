class_name RockField
extends Resource
## Vorberechnete Felsen aus tools/mars/bake_rocks.py, eingepackt von tools/pack_terrain.gd.
## Kleine Steine kommen aus wenigen Mustern, die sich über die Karte wiederholen. Mittlere und
## große haben feste Plätze: Jede Gruppe ist ein Kartenquadrat voller Felsen gleicher Form.

enum Size { MEDIUM = 1, LARGE = 2 }

## So viele Feinheitsstufen gibt es je Form, die feinste zuerst.
const DETAIL_LEVELS := 4

## Form 0 in allen Feinheitsstufen, dann Form 1 und so weiter.
@export var meshes: Array[ArrayMesh]
## Ein Muster je Form, 12 Werte pro Stein, genau das Format von MultiMesh.buffer.
@export var small_patterns: Array[PackedFloat32Array]
@export var pebble_patterns: Array[PackedFloat32Array]
@export var group_shape: PackedInt32Array
@export var group_size: PackedInt32Array
@export var group_bounds: Array[AABB]
@export var group_buffer: Array[PackedFloat32Array]
## Wie weit jeder Fels aus dem Boden ragt, in Metern.
@export var group_height: Array[PackedFloat32Array]


func get_mesh(shape: int, detail: int) -> ArrayMesh:
	return meshes[shape * DETAIL_LEVELS + detail]
