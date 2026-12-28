class_name Vision
extends ColorRect
## Was die Augen der Figur machen: aufwachen, bei wenig Luft verschwimmen, dunkel werden.
## Liegt unter der Bedienung, damit Knöpfe und Anzeigen scharf bleiben.

## Verlauf der Lider beim Aufwachen: Zeit und wie weit sie zu sind.
const WAKING: Array[Vector2] = [Vector2(0.0, 1.0), Vector2(0.5, 0.45), Vector2(0.8, 1.0), Vector2(1.5, 0.12),
		Vector2(1.75, 0.6), Vector2(2.4, 0.0)]

## Beide 0 bis 1, setzt wer gerade zuständig ist.
var blur := 0.0
var dark := 0.0
var tint := Color.BLACK

var _waking := -1.0
var _material := ShaderMaterial.new()


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	_material.shader = preload("res://shaders/vision.gdshader")
	material = _material


## Kostet nur etwas, solange es etwas zu zeigen gibt.
func is_active() -> bool:
	return blur > 0.01


func wake_up() -> void:
	_waking = 0.0


func _process(delta: float) -> void:
	var lids := 0.0
	if _waking >= 0.0:
		_waking += delta
		lids = _lids_at(_waking)
		if _waking > WAKING[-1].x:
			_waking = -1.0
	visible = blur > 0.01 or dark > 0.01 or lids > 0.0
	if visible:
		_material.set_shader_parameter("blur", maxf(blur, lids * 0.5))
		_material.set_shader_parameter("dark", dark)
		_material.set_shader_parameter("lids", lids)
		_material.set_shader_parameter("tint", Vector3(tint.r, tint.g, tint.b))


func _lids_at(time: float) -> float:
	for k in range(1, WAKING.size()):
		if time < WAKING[k].x:
			return lerpf(WAKING[k - 1].y, WAKING[k].y, smoothstep(WAKING[k - 1].x, WAKING[k].x, time))
	return 0.0
