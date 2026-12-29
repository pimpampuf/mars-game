extends Node3D
# Vergleichsfilm: stil je Datei (jetzt, a, b, c). Aufruf mit --write-movie, Argumente: stil familie
var p: Puppet; var stil := "jetzt"; var T := 0.0; var pos := Vector3.ZERO; var vel := Vector3.ZERO; var yaw := 0.0; var gr := true; var cz := 0.0; var cst := -1.0; var shots := 0; var cam: Camera3D; var cp := Vector3.ZERO; var L: Label; var puffs: Array = []; var fl: MeshInstance3D; var n := 0
const CZ := 1.15
func sim(t: float, dt: float, real: bool) -> Dictionary:
	var want := Vector3.ZERO; var mode := "move"; var q := 0.0; var F := Vector3(0, 0, -1); var k := 16.0
	if t < 0.7: pass
	elif t < 3.0: want = F * 8.2
	elif t < 4.1: k = 7.0
	elif t < 4.5: mode = "aim"
	elif t < 5.6: mode = "aim"; want = Vector3(4.2, 0, 0)
	elif t < 6.7: mode = "aim"; want = Vector3(-4.2, 0, 0)
	elif t < 7.0: mode = "aim"
	elif t < 7.7: want = F * 7.5
	elif t < 8.25: want = F * 9.5; mode = "roll"; q = (t - 7.7) / 0.55
	elif t < 9.0: want = F * 7.5
	elif t < 9.3: k = 10
	elif t < 11.6: want = F * 2.3; mode = "crouch"
	elif t < 12.2: want = F * 6.5
	elif t < 12.85:
		mode = "climb"; q = (t - 12.2) / 0.65; vel = Vector3.ZERO; if cst < 0: cst = pos.z
		pos.y = CZ * smoothstep(0.15, 0.85, q); pos.z = cst - 1.0 * smoothstep(0.55, 1.0, q); gr = q > 0.95; return {"m": mode, "q": q}
	elif t < 14.4: want = F * 6.0
	elif t < 14.7: k = 9
	var hv := Vector3(vel.x, 0, vel.z).lerp(want, 1 - exp(-k * dt)); vel.x = hv.x; vel.z = hv.z
	var fy := CZ if cst <= 0 and cst > -900 and pos.z < cst - 0.4 and pos.z > cst - 2.9 else 0.0
	if t > 13.15 and gr and pos.y > 0.5: vel.y = 5.5; gr = false
	if not gr or pos.y > fy: vel.y -= 21 * dt; gr = false
	pos += vel * dt
	if pos.y <= fy: pos.y = fy; vel.y = 0; gr = true
	if not gr: mode = "air"
	return {"m": mode, "q": q}
func _ready() -> void:
	var a := OS.get_cmdline_user_args(); stil = a[0]; var fam := a[1]
	var sun := DirectionalLight3D.new(); sun.rotation = Vector3(-0.9, 0.9, 0); sun.shadow_enabled = true; sun.light_energy = 1.15; sun.light_color = Color("ffe9c8"); sun.directional_shadow_max_distance = 25; add_child(sun)
	var W := WorldEnvironment.new(); var en := Environment.new(); en.background_mode = Environment.BG_COLOR; en.background_color = Color("7cc4de"); en.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; en.ambient_light_color = Color("dfe8ff"); en.ambient_light_energy = 0.7; en.tonemap_mode = Environment.TONE_MAPPER_FILMIC; W.environment = en; add_child(W)
	for i in 90:   # Boden in Streifen, damit man das Tempo sieht
		var F := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(40, 0.1, 1.0); F.mesh = bm; var fm := StandardMaterial3D.new(); fm.albedo_color = Color("b98d5e") if i % 2 else Color("ab7f52"); F.material_override = fm; F.position = Vector3(0, -0.05, 6 - i); add_child(F)
	# einmal durchrechnen, damit die Kiste an der richtigen Stelle steht
	var tt := 0.0
	while tt < 12.3: sim(tt, 1 / 60.0, false); tt += 1 / 60.0
	cz = cst; pos = Vector3.ZERO; vel = Vector3.ZERO; cst = -1.0; gr = true
	var K := MeshInstance3D.new(); var km := BoxMesh.new(); km.size = Vector3(2.4, CZ, 2.4); K.mesh = km; var kk := StandardMaterial3D.new(); kk.albedo_color = Color("8f5a2c"); K.material_override = kk; K.position = Vector3(0, CZ / 2, cz - 0.42 - 1.2); add_child(K)
	if stil == "jetzt": p = Puppet.new()
	else:
		p = StilPuppet.new(); p.stil = stil
		if stil != "b": var y := Kay.new(); add_child(y); p.kay = y
	add_child(p); p.setup(fam); p.st.weapon = "pistol"
	fl = MeshInstance3D.new(); var sm := SphereMesh.new(); sm.radius = 0.13; sm.height = 0.26; fl.mesh = sm; var mm := StandardMaterial3D.new(); mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; mm.albedo_color = Color("fff0a0"); fl.material_override = mm; fl.visible = false; add_child(fl)
	cam = Camera3D.new(); cam.fov = 34; add_child(cam); cam.make_current(); L = Label.new(); L.position = Vector2(20, 14); L.add_theme_font_size_override("font_size", 52); L.add_theme_color_override("font_outline_color", Color("3a2030")); L.add_theme_constant_override("outline_size", 12); add_child(L)
const NAME := {"jetzt": "Jetzt (3.2)", "a": "A  Vorlage", "b": "B  Trickfilm", "c": "C  Mischung"}
func _process(_d: float) -> void:
	var dt := 1 / 60.0
	for i in 2:
		var r := sim(T, dt, true); T += dt; var s: Puppet.S = p.st; s.pos = pos; s.vel = vel; s.grounded = gr; s.yaw = 0.0
		if stil == "jetzt": s.aim = r.m == "aim"; s.roll = 0.5 * (1 - r.q) if r.m == "roll" else 0.0; s.climb = r.m == "climb"; s.two = false
		else: p.mode = r.m; p.mp = r.q; p.edge = Vector3(pos.x, CZ, cz - 0.42)
		if r.m == "aim" and T > 4.45 and int((T - 4.45) / 0.24) >= shots:
			shots += 1; if stil == "jetzt": p.on_shot("pistol")
			else: p.shot()
			fl.visible = true; n = 2
		p.update(dt)
	n -= 1; if n < 0: fl.visible = false
	fl.global_position = p.gun.global_transform * Vector3(0, 0.03, -0.42)
	var look := Vector3(pos.x * 0.5, pos.y * 0.6, pos.z); cp = look if T < 0.05 else cp.lerp(look, 0.35); cam.position = cp + Vector3(4.9, 1.7, -4.3); cam.look_at(cp + Vector3(0, 0.78, 0))
	var c := ""
	for x in [[0, "Stehen"], [0.7, "Rennen"], [3.0, "Bremsen"], [4.1, "Schießen"], [7.0, "Rennen"], [7.6, "Rolle"], [8.4, "Rennen"], [9.1, "Ducken" if stil != "jetzt" else "Ducken (fehlt noch)"], [11.6, "Rennen"], [12.1, "Klettern"], [13.1, "Springen"], [14.2, "Stehen"]]: if T >= x[0]: c = x[1]
	L.text = NAME[stil] + "\n" + c
	if T > 15.2: get_tree().quit()
