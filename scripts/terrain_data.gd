class_name TerrainData
extends Resource
## Vorberechnete Höhen eines quadratischen Geländes, mittig um den Ursprung.
## Berechnet in tools/mars/bake_map.py, eingepackt von tools/pack_terrain.gd.

## Höhen in Metern, Format RF, (Kantenlänge / spacing + 1) Punkte pro Seite.
@export var heights: Image
## Abstand zwischen zwei Höhenpunkten in Metern.
@export var spacing: float
## Kantenlänge einer Kachel in Metern.
@export var chunk_size: float
## Kleinste und größte Höhe je Kachel, zeilenweise.
@export var chunk_bounds: PackedVector2Array


func half_extent() -> float:
	return (heights.get_width() - 1) * spacing * 0.5


func chunks_per_side() -> int:
	return roundi(half_extent() * 2.0 / chunk_size)
