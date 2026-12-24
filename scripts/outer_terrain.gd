class_name OuterTerrain
extends Resource
## Umland rund um die begehbare Karte als fertige Dreiecksnetze, dazu die Maße des
## Horizontbilds. Berechnet von tools/mars/bake_map.py, eingepackt von tools/pack_terrain.gd.

@export var meshes: Array[ArrayMesh]
## Kacheln, die direkt an die Karte grenzen. Nur sie brauchen Nahstruktur.
@export var near_count: int
## Unterkante und Oberkante des Horizontbilds in Metern.
@export var horizon_low: float
@export var horizon_high: float
