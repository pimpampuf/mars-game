class_name Quality
extends Node
# Sorgt für flüssige Bilder: begrenzt, wie viele Bildpunkte das 3D-Bild hat, und regelt das im Automatik-Modus nach.
# Anzeigen und Schrift bleiben immer in voller Schärfe. Zielgerät: iMac M1 mit 4480 x 2520 Punkten und 60 Hz.
const NAMES := ["Schnell", "Automatisch", "Schön"]
const HEIGHT := [720.0, 1080.0, 1440.0]
const LOW := 600.0; const HIGH := 1440.0

# Die Regel selbst, ohne Bild, damit man sie mit künstlichen Bildzeiten prüfen kann (tools/qualitytest.gd).
# Bei 60 Hz sieht man eine Reserve nicht. Darum: schnell runter, vorsichtig hoch, und merken, wo es zuletzt eng wurde.
class Regler:
	var h := 1080.0; var target := 1.0 / 60.0; var top := 1e9   # top: Höhe, bei der es zuletzt geruckelt hat
	var wait := 40.0; var hold := 0.0; var good := 0.0; var n := 0; var sum := 0.0; var slow := 0; var before := 0.0; var from := 0.0; var bad := 0; var stuck := 0.0; var limit := 1440.0; var quiet := 30.0; var up_from := 0.0; var up_t := 0.0
	func reset(sec := 2.0) -> void: hold = maxf(hold, sec); n = 0; sum = 0.0; slow = 0; bad = 0; before = 0.0
	# gibt true zurück, wenn sich h geändert hat
	func step(dt: float) -> bool:
		if dt > 0.25: reset(1.0); return false      # Ladepause, kein echtes Ruckeln
		stuck = maxf(0, stuck - dt); up_t = maxf(0, up_t - dt)
		if hold > 0: hold -= dt; return false
		n += 1; sum += dt; if dt > target * 1.6: slow += 1
		if sum < 1.0: return false
		var avg := sum / n; var hak := float(slow) / n; n = 0; sum = 0.0; slow = 0; var old := h
		if before > 0.0:
			# Hat das letzte Verkleinern geholfen? Wenn nicht, liegt es nicht an den Bildpunkten: zurück und eine Weile Ruhe.
			var b := before; before = 0.0
			if avg > target * 1.12 and avg > b * 0.965: h = from; stuck = quiet; quiet = minf(quiet * 2.0, 300.0); top = 1e9; bad = 0; return h != old
		if avg > target * 1.12 or hak > 0.2:
			good = 0.0; bad += 1
			if stuck > 0 or h <= LOW or (bad < 2 and avg < target * 1.35 and up_t <= 0): return false
			if h >= top * 0.97: wait = minf(wait * 2.0, 320.0)
			top = h; before = avg; from = h; bad = 0; hold = 0.4
			if up_t > 0: h = up_from; before = 0.0; up_t = 0.0      # das letzte Hochtasten war zu viel
			else: h = maxf(LOW, h * clampf(sqrt(target / avg) * 0.97, 0.7, 0.94))
		else:
			bad = 0; good = good + 1.0 if hak < 0.04 else 0.0
			var up := minf(h * 1.06, limit)
			if up > h + 1 and good >= (wait if up >= top * 0.97 else 5.0): up_from = h; up_t = 3.5; h = up; good = 0.0; hold = 0.4
		h = roundf(h / 8.0) * 8.0; return h != old

var main = null; var mode := 1; var r := Regler.new(); var show_fps := true; var lab: Label; var ft := 0.0; var fn := 0; var worst := 0.0; var fps := 60.0; var last := 0
func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS; process_priority = 100
	var l := CanvasLayer.new(); l.layer = 5; add_child(l); lab = Ui.label("", 14, Ui.CREAM); lab.add_theme_constant_override("outline_size", 6); lab.add_theme_color_override("font_outline_color", Ui.INK); lab.set_anchors_preset(Control.PRESET_TOP_RIGHT); lab.grow_horizontal = Control.GROW_DIRECTION_BEGIN; lab.offset_right = -10; lab.offset_top = 1; lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; l.add_child(lab)
	get_window().size_changed.connect(_scale)
# Einmal nach jeder Änderung der Einstellungen und nach dem Aufbau einer neuen Welt aufrufen
func apply(m: int, view = null) -> void:
	if m != mode: r.top = 1e9; r.wait = 40.0
	mode = clampi(m, 0, 2); if mode != 1: r.h = HEIGHT[mode]
	else: r.h = clampf(r.h, LOW, HIGH)
	r.reset(4.0); last = 0
	var vp := get_viewport(); vp.msaa_3d = Viewport.MSAA_DISABLED if mode == 0 else Viewport.MSAA_2X
	RenderingServer.directional_shadow_atlas_set_size([2048, 3072, 4096][mode], true); RenderingServer.directional_soft_shadow_filter_set_quality([RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW, RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM][mode])
	if view:
		var e: Environment = view.city.env; e.ssao_enabled = mode == 2; e.glow_enabled = mode > 0
		var s: DirectionalLight3D = view.city.sun; s.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if mode == 2 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS; s.directional_shadow_max_distance = [50.0, 75.0, 110.0][mode]; s.directional_shadow_split_1 = 0.08 if mode == 2 else 0.24
	_scale()
func _scale() -> void:
	var wh := maxf(1.0, get_window().size.y); var k := clampf(r.h / wh, 0.25, 1.0); r.limit = minf(HIGH, wh); var vp := get_viewport()
	if absf(vp.scaling_3d_scale - k) > 0.001: vp.scaling_3d_scale = k
	var md := Viewport.SCALING_3D_MODE_BILINEAR if mode == 0 or k > 0.99 else Viewport.SCALING_3D_MODE_FSR
	if vp.scaling_3d_mode != md: vp.scaling_3d_mode = md
func height() -> int: return int(minf(r.h, get_window().size.y))
func _process(_dt: float) -> void:
	var now := Time.get_ticks_usec(); var dt := (now - last) / 1e6 if last else 0.0; last = now
	if dt <= 0: return
	ft += dt; fn += 1; worst = maxf(worst, dt)
	if ft >= 0.5: fps = fn / ft; lab.visible = show_fps; if show_fps: lab.text = "%d FPS   %dp   max %d ms" % [roundi(fps), height(), roundi(worst * 1000)]
	if ft >= 0.5: ft = 0.0; fn = 0; worst = 0.0
	if mode != 1 or main == null or main.mode != "game" or main.paused or main.ui_open() or not get_window().has_focus(): r.reset(1.5); return
	if r.step(dt): _scale()
