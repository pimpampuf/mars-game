extends SceneTree
# Prüft die Schärfe-Automatik mit künstlichen Bildzeiten: godot --headless --path . -s tools/qualitytest.gd
func sim(nm: String, gpu: Callable, cpu: Callable, sec := 400.0, vs := 1 / 60.0) -> void:
	var r = load("res://scripts/quality.gd").Regler.new(); var t := 0.0; var ch := 0; var bad := 0.0; var log_ := []; var rg := RandomNumberGenerator.new(); rg.seed = 3; var mini := 1e9; var late := 0
	while t < sec:
		var need: float = maxf(gpu.call(r.h, t), cpu.call(t)) * rg.randf_range(0.96, 1.05); var dt := ceilf(need / vs - 0.001) * vs   # Vsync rundet auf
		if cpu.call(t) > 0.25: dt = cpu.call(t)
		t += dt; if dt > 0.018 and dt < 0.25: bad += dt
		mini = minf(mini, r.h)
		if r.step(dt): ch += 1; late += int(t > sec * 0.5); if log_.size() < 16: log_.append("%d:%d" % [t, r.h])
	print("%-26s Ende %4d  kleinste %4d  Wechsel %2d (2. Hälfte %d)  langsam %4.1f%%  %s" % [nm, r.h, mini, ch, late, bad / sec * 100, " ".join(log_)])
func _init() -> void:
	var px := func(ms1080: float) -> Callable: return func(h, _t): return (2.5 + ms1080 * h * h / (1080.0 * 1080.0)) / 1000.0
	var c0 := func(_t): return 0.006
	sim("schnelle Karte", px.call(3.0), c0); sim("M1 geschätzt", px.call(11.0), c0); sim("schwach", px.call(24.0), c0); sim("viel zu schwach", px.call(70.0), c0)
	sim("Prozessor bremst", px.call(5.0), func(_t): return 0.022)
	sim("Kampf bei 60 bis 90 s", func(h, t): return (2.5 + (20.0 if t > 60 and t < 90 else 10.0) * h * h / 1166400.0) / 1000.0, c0)
	sim("Ladepausen", px.call(6.0), func(t): return 0.6 if int(t) % 40 == 20 else 0.006)
	sim("120 Hz", px.call(11.0), c0, 400.0, 1 / 120.0); quit()
