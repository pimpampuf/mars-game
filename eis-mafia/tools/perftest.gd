extends Node
# Misst Zeichenaufrufe, Dreiecke und Rechenzeit an festen Stellen. Aufruf: -- --test=perf
func _ready() -> void:
	var m = get_parent(); await get_tree().create_timer(0.5).timeout; m.play(); m.s.time = 200.0
	var o: String = m.autotest.get("opt", ""); var env: Environment = m.view.city.env; var vp := get_viewport()
	if "m" in o: vp.msaa_3d = Viewport.MSAA_DISABLED
	if "2" in o: vp.msaa_3d = Viewport.MSAA_2X
	if "a" in o: env.ssao_enabled = false
	if "g" in o: env.glow_enabled = false
	if "s" in o: m.view.city.sun.shadow_enabled = false
	if "h" in o: m.hud.visible = false
	if "k" in o: vp.scaling_3d_scale = 0.5
	var rid := get_viewport().get_viewport_rid(); RenderingServer.viewport_set_measure_render_time(rid, true)
	for i in ([1] if m.autotest.has("eins") else [0, 1, 2, 3]):
		var c = m.s.chrs[i * 3]; m.me.veh = -1; m.me.roof = -1; m.me.pos = c.pos + Vector3(4, 0, 4) if i else m.s.city.spares[4].pos + Vector3(3, 0, 3); m.yaw = i * 1.7
		for k in 6: await get_tree().process_frame
		var cpu := 0.0; var g := 0.0; var phy := 0.0; var pr := 0.0
		for k in 8: await get_tree().process_frame; g += RenderingServer.viewport_get_measured_render_time_gpu(rid) / 8; cpu += RenderingServer.viewport_get_measured_render_time_cpu(rid) / 8; phy += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 125; pr += Performance.get_monitor(Performance.TIME_PROCESS) * 125
		print("PERF %d aufrufe %d dreiecke %dk objekte %d | gpu %.0f ms rendern-cpu %.1f ms takt %.1f ms bild %.1f ms" % [i, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000, Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME), g, cpu, phy, pr])
	print("FERTIG"); get_tree().quit()
