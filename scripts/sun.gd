class_name Sun
extends DirectionalLight3D
## Fester Sonnenstand. Licht und Schatten auf Gelände, Felsen und Modellen sind dafür vorberechnet:
## Wer hier etwas ändert, muss alles neu berechnen (tools/mars/ und tools/blender/).

const ELEVATION_DEG := 15.0
const AZIMUTH_DEG := 46.0


func _ready() -> void:
	look_at_from_position(Vector3.ZERO, -direction())


## Richtung zur Sonne hin.
static func direction() -> Vector3:
	var up := deg_to_rad(ELEVATION_DEG)
	var around := deg_to_rad(AZIMUTH_DEG)
	return Vector3(cos(up) * sin(around), sin(up), cos(up) * cos(around))
