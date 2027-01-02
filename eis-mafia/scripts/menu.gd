class_name Menu
extends Control
# Hauptmenü, Beitreten, Pause, Einstellungen, Hilfe.
var main = null; var box: Control; var lob: VBoxContainer; var gl: VBoxContainer; var page := ""; var gt := 0.0; var codel: Label; var codeb: Label; var waitl: Label; var from := "main"
static func T_(a: String) -> String: return Tasten.title(a)
# Steuerung in Kurzform, immer mit den eingestellten Tasten
static func helps() -> Array: return [
	["Laufen, Rennen", "%s %s %s %s,  %s rennt" % [T_("vor"), T_("links"), T_("back"), T_("rechts"), T_("sprint")]],
	["Springen, Klettern", "%s, auch auf Container, Garagen, Hütten und Wagen" % T_("jump")],
	["Ducken, Rolle", "%s,  %s oder Ducken beim Rennen" % [T_("duck"), T_("roll")]],
	["Schießen, Zielen", "%s,  %s oder %s" % [T_("fire"), T_("aim"), T_("aim2")]],
	["Nachladen, Eislöffel, Bombe", "%s,  %s,  %s" % [T_("reload"), T_("melee"), T_("bomb")]],
	["Sachen aus der Tasche", "%s bis %s nimmt in die Hand,  %s benutzt,  %s lässt fallen" % [T_("item1"), T_("item4"), T_("use"), T_("drop")]],
	["Schnell heilen", T_("heal")],
	["Vorne ein- und aussteigen", "%s an der Tür, ist das Steuer besetzt, wirst du Beifahrer" % T_("use")],
	["Hinten einsteigen", "einfach durch die Hecktür laufen"],
	["Vom Sitz nach hinten", "%s" % T_("jump")],
	["Aufs Wagendach und zurück", "%s im Wagen,  oben %s für die Kanone" % [T_("jump"), T_("use")]],
	["Eis verkaufen", "Mit %s ans Fenster, dann hinschauen und klicken" % T_("melee")],
	["Fahren", "%s driftet,  %s Turbo,  %s Hupe" % [T_("jump"), T_("sprint"), T_("horn")]],
	["Sicht, Karte", "%s,  %s" % [T_("view"), T_("map")]],
	["Bots befehlen, Lagerfalle", "%s,  %s" % [T_("orders"), T_("trap")]]]
func _ready() -> void: set_anchors_and_offsets_preset(PRESET_FULL_RECT); mouse_filter = MOUSE_FILTER_STOP
func open(p: String, msg := "") -> void:
	visible = true; page = p; lob = null; gl = null; codel = null; codeb = null; waitl = null
	if box: box.queue_free()
	box = Control.new(); box.set_anchors_and_offsets_preset(PRESET_FULL_RECT); add_child(box)
	if p in ["pause", "main"]: from = p
	if p == "main": _title()
	var c := VBoxContainer.new(); c.add_theme_constant_override("separation", 13); var pn := Ui.panel(); pn.add_child(c)
	var wide := p in ["help", "settings", "keys"]; wait_key = ""
	if p == "main": pn.position = Vector2(90, 256); pn.custom_minimum_size.x = 760; box.add_child(pn)
	else: var cc := CenterContainer.new(); cc.set_anchors_and_offsets_preset(PRESET_FULL_RECT); box.add_child(cc); pn.custom_minimum_size.x = 860 if wide else 560; cc.add_child(pn); var dim := ColorRect.new(); dim.color = Color(0.15, 0.05, 0.1, 0.45); dim.set_anchors_and_offsets_preset(PRESET_FULL_RECT); box.add_child(dim); box.move_child(dim, 0); dim.mouse_filter = MOUSE_FILTER_IGNORE
	match p:
		"main":
			if msg != "": var l := Ui.label(msg, 20, Color("c02a3a")); l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.custom_minimum_size.x = 400; c.add_child(l)
			var h := HBoxContainer.new(); c.add_child(h); h.add_child(Ui.label("Dein Name  ", 20)); var n := LineEdit.new(); n.text = main.my_name; n.max_length = 14; n.size_flags_horizontal = SIZE_EXPAND_FILL; _edit(n); n.text_changed.connect(func(t): main.my_name = t if t.strip_edges() != "" else "Boss"; main.save_cfg()); h.add_child(n)
			c.add_child(Ui.label("Deine Familie", 20)); var g := GridContainer.new(); g.columns = 4; g.add_theme_constant_override("h_separation", 8); g.add_theme_constant_override("v_separation", 10); c.add_child(g)
			for t in D.N: var b := Ui.button(D.TEAM[t], D.COL[t] if t == main.my_team else D.COL[t].lerp(Color("cbbcb0"), 0.72), 17); b.custom_minimum_size.x = 172; b.pressed.connect(func(): main.my_team = t; main.save_cfg(); open("main")); g.add_child(b)
			var sk := HBoxContainer.new(); sk.add_theme_constant_override("separation", 8); c.add_child(sk); sk.add_child(Ui.label("Bots ", 20))
			for i in 3: var b := Ui.button(["Leicht", "Mittel", "Schwer"][i], Ui.GOLD if i == main.skill else Color("e6d6c0"), 18); b.size_flags_horizontal = SIZE_EXPAND_FILL; b.pressed.connect(func(): main.skill = i; main.save_cfg(); open("main")); sk.add_child(b)
			var fi := HBoxContainer.new(); fi.add_theme_constant_override("separation", 8); c.add_child(fi); fi.add_child(Ui.label("Euer Team ", 20))
			for i in 2: var b := Ui.button(["Mit Bots auffüllen", "Nur wir"][i], Ui.GOLD if (i == 0) == main.fill else Color("e6d6c0"), 18); b.size_flags_horizontal = SIZE_EXPAND_FILL; b.pressed.connect(func(): main.fill = i == 0; main.save_cfg(); open("main")); fi.add_child(b)
			var zn := HBoxContainer.new(); zn.add_theme_constant_override("separation", 8); c.add_child(zn); zn.add_child(Ui.label("Schlagzeile ", 20)); var zl := ["zufall"] + News.LIST.keys() + ["aus"]
			for i in 3:
				# zurück, was gewählt ist, weiter
				var b := Ui.button(["<", {"zufall": "Zufällig, jede Runde anders", "aus": "Keine"}.get(main.schlag, News.LIST.get(main.schlag, {}).get("name", "")), ">"][i], Ui.GOLD if i == 1 else Color("e6d6c0"), 18); if i == 1: b.size_flags_horizontal = SIZE_EXPAND_FILL
				b.pressed.connect(func(): main.schlag = zl[posmod(zl.find(main.schlag) + (-1 if i == 0 else 1), zl.size())]; main.save_cfg(); open("main")); zn.add_child(b)
			_b(c, "Allein losspielen", func(): main.play(), Ui.PINK, 34)
			var fr := HBoxContainer.new(); fr.add_theme_constant_override("separation", 10); c.add_child(fr)
			for z in [["Mit Freunden: Spiel öffnen", func(): _host()], ["Einem Freund beitreten", func(): open("join")]]: var b := Ui.button(z[0], Ui.MINT, 22); b.size_flags_horizontal = SIZE_EXPAND_FILL; b.pressed.connect(func(): main.snd.ui("pick", -6); z[1].call()); fr.add_child(b)
			var q := HBoxContainer.new(); q.add_theme_constant_override("separation", 8); c.add_child(q)
			for z in [["Steuerung", "help"], ["Einstellungen", "settings"]]: var b := Ui.button(z[0], Ui.CREAM, 19); b.size_flags_horizontal = SIZE_EXPAND_FILL; b.pressed.connect(func(): open(z[1])); q.add_child(b)
			var e := Ui.button("Beenden", Ui.CREAM, 19); e.pressed.connect(func(): get_tree().quit()); q.add_child(e)
		"host":
			c.add_child(Ui.label("Warte auf Freunde", 38, Ui.INK, true)); _code(c)
			lob = VBoxContainer.new(); c.add_child(lob); _b(c, "Runde starten", func(): main.play(true), Ui.PINK, 32); c.add_child(Ui.label("Freunde können auch später noch dazukommen.", 17, Color("7a5a5a"))); _b(c, "Zurück", func(): main.to_menu())
		"wait": waitl = Ui.label("Verbinde …", 38, Ui.INK, true); c.add_child(waitl); lob = VBoxContainer.new(); c.add_child(lob); _b(c, "Zurück", func(): main.to_menu())
		"again":
			c.add_child(Ui.label("Verbindung kurz weg", 38, Ui.INK, true)); var l := Ui.label("Ich verbinde dich neu, deine Figur wartet auf dich. Das kann ein paar Sekunden dauern.", 21); l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.custom_minimum_size.x = 500; c.add_child(l); lob = VBoxContainer.new(); c.add_child(lob); _b(c, "Aufgeben", func(): main.to_menu())
		"join":
			c.add_child(Ui.label("Beitreten", 38, Ui.INK, true)); c.add_child(Ui.label("Spiele in deinem WLAN", 21)); gl = VBoxContainer.new(); c.add_child(gl); c.add_child(Ui.label("Oder Code vom Gastgeber eingeben", 21))
			var n := LineEdit.new(); n.placeholder_text = "ABCD-EFGH"; _edit(n); n.add_theme_font_size_override("font_size", 32); n.alignment = HORIZONTAL_ALIGNMENT_CENTER; c.add_child(n); var err := Ui.label("", 18, Color("c02a3a"))
			var go := func(): var ip: String = Net.decode(n.text); if ip == "": err.text = "Der Code stimmt nicht. Er hat 8 Zeichen."
			else: _join(ip)
			n.text_submitted.connect(func(_t): go.call()); _b(c, "Verbinden", go, Ui.PINK); c.add_child(err); _b(c, "Zurück", func(): open("main"))
		"pause":
			c.add_child(Ui.label("Pause", 42, Ui.INK, true)); if main.net.online() and main.s and main.s.host: _code(c)
			_b(c, "Weiter", func(): main.resume(), Ui.PINK, 32)
			if not main.net.online(): _b(c, "Freunde dazuholen", func(): main.open_online(), Ui.MINT)
			_b(c, "Steuerung", func(): open("help")); _b(c, "Einstellungen", func(): open("settings")); _b(c, "Runde verlassen", func(): main.to_menu())
		"help":
			c.add_child(Ui.label("Steuerung", 38, Ui.INK, true)); var g := GridContainer.new(); g.columns = 2; g.add_theme_constant_override("h_separation", 26); g.add_theme_constant_override("v_separation", 7); c.add_child(g)
			for z in helps(): g.add_child(Ui.label(z[0], 19)); var l := Ui.label(z[1], 19, Color("a0305a")); l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.custom_minimum_size.x = 450; g.add_child(l)
			var l := Ui.label("Ziel: Verkauft Eis, bis ein Viertel euch gehört. Wer alle 9 Viertel hat oder als Letzter übrig ist, gewinnt. Gefallene Freunde könnt ihr wiederbeleben. Viertel sind eure Leben: Liegt ihr alle gleichzeitig, kommt ihr zurück, verliert aber eins. Ohne Viertel seid ihr raus. Im eigenen Viertel liegt am Anfang eine Schrotflinte in einer Garage.", 19); l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.custom_minimum_size.x = 780; c.add_child(l); _b(c, "Zurück", func(): open(from))
		"settings":
			c.add_child(Ui.label("Einstellungen", 38, Ui.INK, true)); _sl(c, "Maus-Tempo", 0.2, 3.0, main.sens, func(x): main.sens = x); _sl(c, "Lautstärke", 0.0, 1.0, main.vol, func(x): main.vol = x; main.apply_cfg())
			var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 8); c.add_child(h); var gl2 := Ui.label("Grafik", 21); gl2.custom_minimum_size.x = 200; h.add_child(gl2)
			for i in 3: var b := Ui.button(Quality.NAMES[i], Ui.GOLD if i == main.gfx else Color("e6d6c0"), 20); b.size_flags_horizontal = SIZE_EXPAND_FILL; b.pressed.connect(func(): main.gfx = i; main.apply_cfg(); main.save_cfg(); open("settings")); h.add_child(b)
			c.add_child(Ui.label(["Am flüssigsten, dafür etwas unschärfer.", "Empfohlen. Das Spiel stellt die Schärfe selbst so ein, dass es flüssig bleibt.", "Am schärfsten, mit feineren Schatten. Kann auf großen Bildschirmen ruckeln."][main.gfx], 17, Color("7a5a5a")))
			_b(c, "Bildrate oben rechts ausblenden" if main.quality.show_fps else "Bildrate oben rechts anzeigen", func(): main.quality.show_fps = not main.quality.show_fps; main.save_cfg(); open.call_deferred("settings"), Color("e6d6c0"), 20)
			_two(c, "Zielen", ["Taste halten", "An und aus"], main.aimtog, func(x): main.aimtog = x)
			_two(c, "Tipps im Spiel", ["Aus", "An"], main.tipps, func(x): main.tipps = x)
			if main.s != null and not main.s.host and main.mode == "game": c.add_child(Ui.label("Entwicklermodus: Den schaltet der Gastgeber ein.", 17, Color("7a5a5a")))
			else: _two(c, "Entwicklermodus", ["Aus", "An, Menü mit %s" % Tasten.title("dev")], main.devon, func(x): _dev(x))
			_b(c, "Tasten ändern", func(): open("keys"), Ui.MINT)
			var fs := DisplayServer.window_get_mode() >= DisplayServer.WINDOW_MODE_FULLSCREEN; _b(c, "Fenster statt Vollbild" if fs else "Vollbild", func(): DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if fs else DisplayServer.WINDOW_MODE_FULLSCREEN); open.call_deferred("settings")); _b(c, "Zurück", func(): main.save_cfg(); open(from))
		"keys":
			c.add_child(Ui.label("Tasten ändern", 38, Ui.INK, true)); c.add_child(Ui.label("Klick auf eine Taste und drück die neue. Maustasten gehen auch. Ist sie schon vergeben, tauschen die beiden.", 17, Color("7a5a5a")))
			var sc := ScrollContainer.new(); sc.custom_minimum_size = Vector2(800, 520); sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; c.add_child(sc); var g := GridContainer.new(); g.columns = 4; g.size_flags_horizontal = SIZE_EXPAND_FILL; g.add_theme_constant_override("h_separation", 12); g.add_theme_constant_override("v_separation", 8); sc.add_child(g); scroll = sc
			for q in Tasten.LIST:
				var l := Ui.label(q[1], 17); l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.custom_minimum_size.x = 200; l.size_flags_vertical = SIZE_SHRINK_CENTER; g.add_child(l)
				var b := Ui.button(Tasten.title(q[0]), Color("ffe3a8") if Tasten.code(q[0]) == q[2] else Ui.MINT, 17); b.custom_minimum_size.x = 172; b.focus_mode = FOCUS_NONE; b.pressed.connect(_wait.bind(q[0], b)); g.add_child(b)
			_b(c, "Alles zurücksetzen", func(): Tasten.reset(); main.save_cfg(); open("keys"), Color("e6d6c0"), 19); _b(c, "Zurück", func(): open("settings"))
var wait_key := ""; var wait_b: Button = null; var scroll: ScrollContainer = null
func _input(e: InputEvent) -> void:
	if not visible or page != "keys" or wait_key == "": return
	var c := 0
	if e is InputEventKey and e.pressed and not e.echo: c = e.physical_keycode
	elif e is InputEventMouseButton and e.pressed and not e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]: c = -e.button_index
	if c == 0: return
	get_viewport().set_input_as_handled(); var y := scroll.scroll_vertical; if c != KEY_ESCAPE and c != KEY_TAB: Tasten.set_key(wait_key, c); main.save_cfg()
	open("keys"); await get_tree().process_frame; if scroll and is_instance_valid(scroll): scroll.scroll_vertical = y
func _wait(a: String, b: Button) -> void:
	if wait_b and is_instance_valid(wait_b): wait_b.text = Tasten.title(wait_key)
	wait_key = a; wait_b = b; b.text = "Taste drücken …"
func _dev(x: bool) -> void:
	main.devon = x
	if main.s == null or not main.s.host or main.mode != "game": return
	main.s.dev = x
	if not x:
		main.s.still = false
		for q in main.s.chrs: q.dv = 0
func _two(c: Control, t: String, n: Array, v: bool, f: Callable) -> void:
	var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 8); c.add_child(h); var l := Ui.label(t, 21); l.custom_minimum_size.x = 200; h.add_child(l)
	for i in 2: var b := Ui.button(n[i], Ui.GOLD if v == (i == 1) else Color("e6d6c0"), 18); b.size_flags_horizontal = SIZE_EXPAND_FILL; b.pressed.connect(func(): f.call(i == 1); main.save_cfg(); open.call_deferred("settings")); h.add_child(b)
func _title() -> void:
	var t := Ui.label("EIS-MAFIA", 130, Ui.CREAM, true); t.add_theme_constant_override("outline_size", 40); t.add_theme_color_override("font_outline_color", Ui.INK); t.position = Vector2(84, 24); t.rotation = -0.035; t.pivot_offset = Vector2(0, 80); box.add_child(t)
	var u := Ui.label("8 Familien.  9 Viertel.  1 Eiswagen für jeden.", 30, Ui.GOLD, true); u.add_theme_constant_override("outline_size", 14); u.add_theme_color_override("font_outline_color", Ui.INK); u.position = Vector2(100, 192); u.rotation = -0.035; box.add_child(u)
func _edit(n: LineEdit) -> void: n.add_theme_font_override("font", Ui.B); n.add_theme_font_size_override("font_size", 22); n.add_theme_color_override("font_color", Ui.INK); n.add_theme_color_override("caret_color", Ui.INK); n.add_theme_color_override("font_placeholder_color", Color("b8a090")); n.add_theme_stylebox_override("normal", Ui.box(Color.WHITE, 10, 3, Ui.INK, 8)); n.add_theme_stylebox_override("focus", Ui.box(Color.WHITE, 10, 3, Ui.PINK, 8))
func _b(c: Control, t: String, f: Callable, col := Ui.CREAM, size := 25) -> void: var b := Ui.button(t, col, size); b.pressed.connect(func(): main.snd.ui("pick", -6); f.call()); c.add_child(b)
func _sl(c: Control, t: String, a: float, b: float, v: float, f: Callable) -> void:
	var h := HBoxContainer.new(); c.add_child(h); var l := Ui.label(t, 21); l.custom_minimum_size.x = 200; h.add_child(l); var s := HSlider.new(); s.min_value = a; s.max_value = b; s.step = 0.01; s.value = v; s.size_flags_horizontal = SIZE_EXPAND_FILL; s.size_flags_vertical = SIZE_SHRINK_CENTER; s.value_changed.connect(f); h.add_child(s)
func _host() -> void:
	main.net.stop(); if main.net.host(): open("host"); main.net.lobby()
	else: open("main", "Das Spiel konnte nicht geöffnet werden. Läuft Eis-Mafia schon einmal auf diesem Mac?")
func _join(ip: String) -> void: main.net.stop(true); if main.net.join(ip): open("wait")
func close() -> void: visible = false; if box: box.queue_free(); box = null
func _code(c: Control) -> void:
	c.add_child(Ui.label("Dein Code für Freunde im gleichen WLAN", 20)); codeb = Ui.label("", 62, Ui.PINK, true); codeb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; c.add_child(codeb)
	codel = Ui.label("", 18); codel.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; codel.custom_minimum_size.x = 540; c.add_child(codel)
func lobby(l: Array) -> void:
	if page == "again": open("wait")
	if waitl: waitl.text = "Du bist dabei!"
	if lob == null: return
	for q in lob.get_children(): q.queue_free()
	for q in l: var b := Ui.label("●  %s  (%s)" % [q[0], D.TEAM[q[1]]], 23, D.COLD[q[1]]); lob.add_child(b)
	if page == "wait": lob.add_child(Ui.label("Der Gastgeber startet gleich die Runde.", 21)); return
	lob.add_child(Ui.label("Alle freien Plätze spielen Bots." if main.fill else "Euer Team bleibt ohne Bots. Die Gegner sind immer zu dritt.", 17, Color("7a5a5a")))
func _process(dt: float) -> void:
	if not visible: return
	if codeb: codeb.text = main.net.code
	if codel: codel.text = "Dein Freund klickt auf „Einem Freund beitreten“ und wählt dein Spiel oder tippt den Code ein.\n" + ({"heim": "Übers Internet: Ich frage gerade deinen Router …", "netz": "Nicht im gleichen WLAN? Dann gilt dieser Code:  %s" % main.net.code_netz, "nurheim": "Übers Internet geht es mit deinem Router leider nicht, nur im gleichen WLAN."}.get(main.net.code_state, ""))
	if gl:
		gt -= dt
		if gt <= 0:
			gt = 1.0; for q in gl.get_children(): q.queue_free()
			var f: Dictionary = main.net.found
			for ip in f: var b := Ui.button("Spiel von %s  (%d dabei)" % [f[ip].name, f[ip].n], Ui.MINT, 24); b.pressed.connect(func(): _join(ip)); gl.add_child(b)
			if f.is_empty():
				gl.add_child(Ui.label("Suche …", 19, Color("7a5a5a")))
				if main.net.searching > 6: var l := Ui.label("Noch nichts gefunden. Der Gastgeber muss „Mit Freunden: Spiel öffnen“ geklickt haben, und ihr müsst im gleichen WLAN sein. Fragt der Mac nach dem lokalen Netzwerk, klickt beide auf „Erlauben“.", 17, Color("a0305a")); l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.custom_minimum_size.x = 500; gl.add_child(l)
