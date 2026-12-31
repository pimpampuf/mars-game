class_name Hud
extends Control
# Alle Anzeigen im Spiel. Fast alles wird direkt gezeichnet, nur Läden und Befehle sind echte Knöpfe.
var main = null; var watching: Chr = null; var bigmap := false; var panel: Control = null; var pkeys: Array = []
var toasts: Array = []; var feeds: Array = []; var hm := 0.0; var hmh := false; var dmg: Array = []; var red := 0.0; var kick_ := 0.0; var tut := {}; var hpv := 100.0; var moneyv := 0.0; var moneyb := 0.0; var t := 0.0; var popv := {}; var fin := 0.0; var shopi := -1; var pk := ""; var ibig := 0.0; var blink := 0.0
var karte: Karte
var s: Sim; var me: Chr; var F: Font; var B: Font
const INK := Ui.INK; const CR := Ui.CREAM
func _ready() -> void: Ui.fonts(); F = Ui.F; B = Ui.B; set_anchors_and_offsets_preset(PRESET_FULL_RECT); mouse_filter = MOUSE_FILTER_IGNORE; process_mode = PROCESS_MODE_ALWAYS; karte = Karte.new(); karte.hud = self; add_child(karte)
func start() -> void: toasts = []; feeds = []; dmg = []; red = 0; tut = {}; close_panel(); bigmap = false; fin = 0; watching = null; hpv = 100; for k in ["e"]: popv = {}
func did(k: String) -> void: tut[k] = true
func toast(m: String, c := Ui.CREAM) -> void:
	if toasts.size() and toasts[-1][0] == m and toasts[-1][2] < 1.0: return
	toasts.append([m, c, 0.0]); if toasts.size() > 4: toasts.pop_front()
func feed(e: Array) -> void:
	if s == null: return
	var m := ""; var c := CR
	match e[0]:
		"die": var a: Chr = s.chrs[e[1]]; var b: Chr = s.chrs[e[2]] if e[2] >= 0 else null; m = "%s  %s  %s" % [b.name, {"scoop": "löffelt weg:", "car": "überfährt", "boom": "sprengt"}.get(e[3], "erwischt"), a.name] if b else "%s ist umgekippt" % a.name; c = D.col(b.team).lightened(0.35) if b else CR
		"boom":
			var v: Veh = s.vehs[e[1]]
			if v.kind != "truck" or v.team < 0 or v.team >= D.N: return
			else: m = "Wagen der %s explodiert!" % D.TEAM[v.team].trim_prefix("Die "); c = D.COL[v.team].lightened(0.3)
		"revive": var a: Chr = s.chrs[e[1]]; m = "%s steht wieder auf" % a.name; c = Ui.MINT
	feeds.append([m, c, 0.0]); if feeds.size() > 6: feeds.pop_front()
func hurt(p: Vector3, d: float) -> void: red = minf(1, red + 0.25 + d * 0.012); dmg.append([p, 1.0]); if dmg.size() > 5: dmg.pop_front()
func hitmark(h: bool) -> void: hm = 1.0; hmh = h
var kt := 0.0; var kn := ""
func killmark(n: String) -> void: kt = 1.0; kn = n
func kick(k: String) -> void: kick_ = minf(1.6, kick_ + 0.6); main.kick(k)
func event(e: Array) -> void:
	s = main.s; me = main.me; if me == null: return
	var snd: Snd = main.snd; var T := me.team
	match e[0]:
		"msg": if e[1] == me.id: toast(e[2]); snd.ui("no", -8)
		"msgt": if e[1] == T: toast(e[2], Ui.GOLD)
		"safe": if e[1] == me.id: toast("In den ersten 3 Minuten sind Startviertel geschützt.")
		"got": if e[1] == me.id: toast(e[2], Ui.MINT)
		"out": toast("%s ist raus!" % D.TEAM[e[1]] if e[1] == 1 else "%s sind raus!" % D.TEAM[e[1]], D.COL[e[1]].lightened(0.3)); snd.ui("lost" if e[1] == T else "take", 0)
		"duel": toast("DUELL! Nur noch zwei Familien. Alle sind auf der Karte zu sehen.", Ui.PINK); snd.ui("take", 2)
		"wipe": toast("%s: alle umgekippt! %s" % [D.TEAM[e[1]], D.DIST[e[2]] + " geht verloren." if e[2] >= 0 else "Extraleben verbraucht."], D.COL[e[1]].lightened(0.3)); if e[1] == T: toast("Euer Extraleben ist weg. Beim nächsten Mal seid ihr raus!", Color("ff5a4a")); snd.ui("lost", 0)
		"take": toast("%s gehört jetzt euch!" % D.DIST[e[1]] if e[2] == T else "%s: %s übernimmt." % [D.DIST[e[1]], D.TEAM[e[2]]], Ui.MINT if e[2] == T else D.COL[e[2]].lightened(0.35)); snd.ui("take" if e[2] == T else "lost" if e[3] == T else "pick", 0)
		"lost": if e[2] == T: toast("Ihr habt %s verloren!" % D.DIST[e[1]], Color("ff7a5a")); snd.ui("lost", 0)
		"attack": if e[1] == T: toast("%s verkaufen Eis in eurem Viertel %s!" % [D.TEAM[e[3]], D.DIST[e[2]]], Color("ff9a5a")); snd.ui("warn", -2)
		"alarm": if e[1] == T: toast("EINBRUCH in eurem Lager!", Color("ff5a4a")); snd.ui("warn", 2)
		"broken": if e[1] == T: toast("Euer Tor ist auf! Drück J für die Falle.", Color("ff5a4a")); snd.ui("warn", 2)
		"trap":
			if e[1] == T: toast("Falle zugeschnappt! Holt sie euch.", Ui.MINT)
			elif me.alive and s.city.in_lager(me.pos) == e[1]: toast("Eingesperrt! In 45 Sekunden geht das Tor auf.", Color("ff7a5a"))
		"steal":
			if e[2] == T: toast("%s haben euren Wagen geklaut!" % D.TEAM[e[1]], Color("ff5a4a")); snd.ui("lost", 0)
			elif e[1] == T: toast("Der Wagen gehört jetzt euch!", Ui.MINT); snd.ui("take", 0)
		"newtruck": if e[1] == T: toast("Ersatzwagen genommen. Eure Signature ist in 2 Minuten da.", Ui.MINT)
		"sigback": if e[1] == T: toast("Eure Signature ist wieder im Wagen.", Ui.MINT)
		"stopdone": var v: Veh = s.vehs[e[1]]; if v.team == T: toast("Alle 5 Kunden bedient. Weiter zum nächsten Platz!", Ui.GOLD)
		"impatient": var k = main.view.cu.get(e[1]); if k and k.pos.distance_to(me.pos) < 12: toast("Dem Kunden hat es zu lange gedauert.", Color("ff9a5a"))
		"reach": if e[1] == T: toast("Hey! Was macht der da?", Ui.GOLD)
		"thief": if e[1] == T: toast("Ein Dieb! Er haut mit eurem Kübel %s ab. Hinterher!" % D.FLAV[e[3]], Color("ff5a4a")); snd.ui("warn", 1)
		"caught": if e[1] == T: toast("Dieb erwischt! Der Kübel ist wieder im Wagen." if e[3] != "" else "Dieb erwischt, bevor er zugreifen konnte!", Ui.MINT); snd.ui("take", -2)
		"escaped": if e[1] == T: toast("Der Dieb ist entwischt. Kübel %s ist weg." % D.FLAV[e[2]], Color("ff9a5a"))
		"sleep": if me.at_window() and s.at_front(s.vehs[me.veh]).any(func(q): return q.id == e[1]): toast("Er ist eingeschlafen! Klick ihn wach.", Ui.GOLD)
		"spy":
			if e[2] == T: toast("Ein Spion verrät euch den Wagen: %s. Schaut auf die Karte!" % D.TEAM[e[1]], Ui.GOLD); snd.ui("take", -2)
		"spysent": if e[1] == T: toast("Ein Spion von euch ist unterwegs zu einem Eiswagen. Entkommt er, greifen zwei Handlanger an!" if e[2] else "Ein Spion ist für euch unterwegs. Gleich verrät er euch einen Eiswagen.", Ui.GOLD); snd.ui("pick", 0)
		"inspect":
			if e[1] == T and e[4] == "influ": toast("Das Video geht viral! Alle wollen euer Eis." if e[3] else "Shitstorm! Der Influencer macht euer Eis im Netz fertig.", Ui.MINT if e[3] else Color("ff5a4a")); snd.ui("take" if e[3] else "lost", 0)
			elif e[1] == T: toast("Das war der Lebensmittelkontrolleur. Alles sauber, das spricht sich rum!" if e[3] else "Das war der Lebensmittelkontrolleur! Fehler gefunden, eure Beliebtheit stürzt ab.", Ui.MINT if e[3] else Color("ff5a4a")); snd.ui("take" if e[3] else "lost", 0)
		"omaweg": if e[1] == T: toast("„Passt schon, Oma!“", Ui.MINT)
		"oma": if e[1] == T: toast("Oma erzählt: „Hier war sonst noch keiner von euch Eisleuten.“" if e[2] < 0 else "Oma erzählt: „%s? Die waren gerade hier: %s!“" % [D.TEAM[e[2]], D.DIST[e[3]]], Ui.GOLD)
		"fake": if e[1] == T: toast("Falschgeld! %d $ sind wieder weg." % e[2], Color("ff5a4a")); snd.ui("lost", -2)
		"killer": if e[1] == T: toast("ACHTUNG! Der Kunde zieht eine Waffe!", Color("ff5a4a")); snd.ui("warn", 2)
		"spyrun": if e[1] == T: toast("Er hat was gemerkt und haut ab! Spion von: %s. Schaltet ihn aus!" % D.TEAM[e[2]], Color("ff5a4a")); snd.ui("warn", 2)
		"spyaway": if e[1] == T: toast("Ein Spion ist entkommen: %s." % D.TEAM[e[2]], Color("ff5a4a"))
		"strike":
			if e[1] == T: toast("Zwei Handlanger greifen euch an! Haltet 45 Sekunden durch.", Color("ff5a4a")); snd.ui("warn", 2)
			elif e[2] == T: toast("Euer Spion hat einen Wagen gefunden: %s. Zwei Handlanger greifen an, kommt mit!" % D.TEAM[e[1]], Ui.GOLD); snd.ui("take", -2)
		"guestdead": if e[1] == T: toast(("Spion ausgeschaltet! +%d $" if e[2] == "spion" else "Killer ausgeschaltet! +%d $") % e[4], Ui.MINT); snd.ui("take", 0)
		"guilty": if e[1] == T: toast({"spion": "Gut erkannt, das war ein Spion!", "falsch2": "Das war der mit dem Falschgeld. Geld gibt es keins, gut tut es trotzdem.", "killer": "Glück gehabt, das war ein Killer!"}[e[2]], Ui.MINT)
		"murder": if e[1] == T: toast("Das war ein harmloser Kunde! Eure Beliebtheit sinkt deutlich.", Color("ff5a4a")); snd.ui("lost", 0)
		"police": toast("DIE POLIZEI KOMMT! Sie jagt alle.", Color("7aa8ff")); snd.ui("warn", 3)
		"coolrob": toast("Kühllaster geknackt! Kübel liegen auf der Straße.", Color("9ae8ff"))
		"open": if e[1] == me.id: open_panel(e[2], e[3])
		"mount": if s.vehs[e[1]].team == T: toast("%s wird angebaut, 10 Sekunden." % D.nice(e[2]), Ui.MINT)
		"vhit": s.vehs[e[1]].set_meta("hot", Time.get_ticks_msec() / 1000.0); if s.vehs[e[1]].team == T and me.veh == e[1]: red = maxf(red, 0.15)
		"away": if s.chrs[e[1]].team == T: toast("Weggeschickt. Die Beliebtheit sinkt ein bisschen.", Color("ff9a5a"))
		"music": if s.vehs[e[1]].team == T: toast("Die Musik lockt Kunden an!", Ui.GOLD)

# ---- Läden
func close_panel() -> void: if panel: panel.queue_free(); panel = null; pkeys = []
func _frame(title: String, w := 760) -> VBoxContainer:
	close_panel(); main.capture(false); panel = CenterContainer.new(); panel.set_anchors_and_offsets_preset(PRESET_FULL_RECT); add_child(panel); var p := Ui.panel(); p.custom_minimum_size.x = w; panel.add_child(p); var c := VBoxContainer.new(); c.add_theme_constant_override("separation", 12); p.add_child(c); c.add_child(Ui.label(title, 38, INK, true)); return c
func open_panel(k: String, a) -> void:
	pk = k; shopi = a if a != null else -1
	if k == "truckmenu": _trunk(s.vehs[a]); return
	var q: Dictionary = s.city.shops[a]; var o: int = s.owner[q.d]; var c := _frame({"markt": "Supermarkt", "dealer": "Schwarzmarkt", "werkstatt": "Werkstatt"}[q.kind])
	var foe := o >= 0 and o != me.team; c.add_child(Ui.label("Feindliches Viertel: alles kostet die Hälfte mehr." if foe else {"markt": "Kübel gehen direkt in den Wagen, wenn er in der Nähe steht.", "dealer": "Ein Angebot je Viertel. Alle 5 Minuten neue Ware.", "werkstatt": "Baut so viel an, wie ihr wollt. Jedes Teil macht den Wagen schwerer."}[q.kind], 18, Color("c02a3a") if foe else Color("7a5a5a")))
	var g := GridContainer.new(); g.columns = 3 if q.kind != "dealer" else 2; g.add_theme_constant_override("h_separation", 10); g.add_theme_constant_override("v_separation", 10); c.add_child(g); var i := 0
	for it in s.stock(a):
		var pr := s.cost(me.team, a, it); var txt := D.nice(it); if D.PARTS.has(it): var v := s.truck_of(me.team); txt += "  %d/%d" % [v.count(it) if v else 0, D.PARTS[it].max]
		if it in ["waffles", "cups"]: var tv := s.truck_of(me.team); if tv: txt += "  (%d/%d)" % [tv.get(it), D.BASE_MAX]
		var b := Ui.button("%d  %s\n%d $" % [i + 1, txt, pr], D.FCOL[it.substr(4)] if it.begins_with("tub:") else Color("ffe3a8"), 19); b.custom_minimum_size = Vector2(236, 74); b.disabled = s.money[me.team] < pr; b.tooltip_text = D.PARTS[it].info if D.PARTS.has(it) else D.ITEMS[it].info if D.ITEMS.has(it) else ""
		if D.PARTS.has(it): b.text += "\n" + D.PARTS[it].info; b.add_theme_font_size_override("font_size", 16); b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var f := func(): main.cmd(["buy", a, it]); _reopen()
		b.pressed.connect(f); pkeys.append(f); g.add_child(b); i += 1
	c.add_child(Ui.label("Zahl oder Klick kauft,  E schließt", 17, Color("7a5a5a")))
func _reopen() -> void: await get_tree().create_timer(0.12 if s.host else 0.25).timeout; if panel and me.alive: open_panel(pk, shopi)
func _trunk(v: Veh) -> void:
	var c := _frame("Im Eiswagen", 620); c.add_child(Ui.label("Waffeln %d    Becher %d    Streusel %d" % [v.waffles, v.cups, v.spr], 20)); c.add_child(Ui.label("Waffenschrank", 24, INK, true)); var g := GridContainer.new(); g.columns = 2; g.add_theme_constant_override("h_separation", 10); g.add_theme_constant_override("v_separation", 10); c.add_child(g)
	for i in v.arms.size(): _tb(g, "%d  %s nehmen" % [pkeys.size() + 1, D.nice(v.arms[i].k)], ["truck", "arm", i], Color("ffe3a8"))
	if me.weapon != "pistol": _tb(g, "%d  %s ablegen" % [pkeys.size() + 1, D.nice(me.weapon)], ["truck", "put", 0], Color("e6d6c0"))
	if v.arms.is_empty() and me.weapon == "pistol": g.add_child(Ui.label("leer", 18, Color("7a5a5a")))
	c.add_child(Ui.label("Kübel herausnehmen", 24, INK, true)); var h := GridContainer.new(); h.columns = 2; h.add_theme_constant_override("h_separation", 10); h.add_theme_constant_override("v_separation", 10); c.add_child(h)
	for i in v.tubs.size(): _tb(h, "%d  %s (%d)" % [pkeys.size() + 1, D.FLAV[v.tubs[i].f], v.tubs[i].n], ["truck", "tub", i], D.FCOL[v.tubs[i].f])
	c.add_child(Ui.label("E schließt", 17, Color("7a5a5a")))
func _tb(g: Control, txt: String, a: Array, c: Color) -> void:
	var b := Ui.button(txt, c, 19); b.custom_minimum_size.x = 270
	var f := func(): main.cmd(a); close_panel(); main.capture(true)
	b.pressed.connect(f); pkeys.append(f); g.add_child(b)
func panel_key(i: int) -> void: if i < pkeys.size(): pkeys[i].call()
func orders() -> void:
	pk = "orders"; var c := _frame("Befehl an deine Bots", 520)
	for q in [["Folgt mir", "follow"], ["Los, fahrt ohne mich", "go"], ["Macht euer Ding", ""]]:
		var b := Ui.button("%d  %s" % [pkeys.size() + 1, q[0]], Color("ffe3a8"), 24)
		var f := func(): main.cmd(["order", q[1]]); toast("Befehl: " + q[0]); close_panel(); main.capture(true)
		b.pressed.connect(f); pkeys.append(f); c.add_child(b)
# Entwickler-Menü (dev.gd): bleibt offen, bis man es schließt
var devpage := "Ich"
func dev_panel() -> void:
	pk = "dev"; var pg := Dev.pages(s, me); var c := _frame("Entwickler-Menü", 980); var tabs := HBoxContainer.new(); tabs.add_theme_constant_override("separation", 8); c.add_child(tabs)
	for k in pg:
		var b := Ui.button(k, Ui.PINK if k == devpage else Color("e6d6c0"), 20); b.size_flags_horizontal = SIZE_EXPAND_FILL; b.pressed.connect(func(): devpage = k; dev_panel()); tabs.add_child(b)
	var g := GridContainer.new(); g.columns = 3; g.add_theme_constant_override("h_separation", 10); g.add_theme_constant_override("v_separation", 10); c.add_child(g)
	for q in pg[devpage]:
		var b := Ui.button(q[0], Ui.MINT if q[0].ends_with("  AN") else Color("ffe3a8"), 18); b.custom_minimum_size = Vector2(308, 52); g.add_child(b)
		var f := func(): main.cmd(["dev"] + q.slice(1)); _redev()
		b.pressed.connect(f); pkeys.append(f)
	c.add_child(Ui.label("Wirkt sofort, auch bei Mitspielern.  %s schließt.  Beim Fliegen: %s hoch, %s runter, %s schnell." % [Tasten.title("dev"), Tasten.title("jump"), Tasten.title("duck"), Tasten.title("sprint")], 16, Color("7a5a5a")))
func _redev() -> void: await get_tree().create_timer(0.1 if s.host else 0.25).timeout; if panel and pk == "dev": dev_panel()
func finish() -> void:
	main.snd.ui("take" if s.winner == me.team else "lost", 3); main.snd.play_music("menu", -9); await get_tree().create_timer(3.5).timeout
	if main.mode != "game" or main.s != s: return
	pk = "end"; var win: bool = s.winner == me.team; var c := _frame(("IHR HABT GEWONNEN!" if win else "%s gewinnt" % D.TEAM[s.winner]), 760); c.add_child(Ui.label("Runde: %d Minuten" % int(s.time / 60), 21)); var g := GridContainer.new(); g.columns = 5; g.add_theme_constant_override("h_separation", 30); c.add_child(g)
	for h in ["Spieler", "Erwischt", "Umgekippt", "Gerettet", "Eis verkauft"]: g.add_child(Ui.label(h, 18, Color("7a5a5a")))
	var l := s.chrs.filter(func(q): return q.team < D.N); l.sort_custom(func(a, b): return a.kills * 3 + a.served + a.revives * 3 > b.kills * 3 + b.served + b.revives * 3)
	for q in l: g.add_child(Ui.label(q.name, 21, D.COL[q.team].darkened(0.25))); for x in [q.kills, q.deaths, q.revives, q.served]: g.add_child(Ui.label(str(x), 21))
	var b := Ui.button("Zurück ins Menü", Ui.PINK, 28); b.pressed.connect(func(): main.to_menu()); c.add_child(b)

# ---- Zeichnen
static var _bx := {}; static var _tw := {}
static func sbox(c: Color, rad: int, bw: int, bc: Color) -> StyleBoxFlat:
	var k := [c.to_rgba32(), rad, bw, bc.to_rgba32()]; var b: StyleBoxFlat = _bx.get(k)
	if b == null: if _bx.size() > 500: _bx.clear()
	if b == null: b = Ui.box(c, rad, bw, bc, 0); _bx[k] = b
	return b
static func tw(f: Font, m: String, sz: int) -> float:
	var k := [f, m, sz]; var w: float = _tw.get(k, -1.0)
	if w < 0: if _tw.size() > 1500: _tw.clear()
	if w < 0: w = f.get_string_size(m, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x; _tw[k] = w
	return w
func txt_on(o: CanvasItem, p: Vector2, m: String, sz: int, c := Ui.CREAM, al := 0, head := false, ol := 7) -> void:
	var f := F if head else B; if al: p.x -= tw(f, m, sz) * (0.5 if al == 1 else 1.0)
	if ol: o.draw_string_outline(f, p, m, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, ol, Color(INK, c.a))
	o.draw_string(f, p, m, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, c)
func txt(p: Vector2, m: String, sz: int, c := Ui.CREAM, al := 0, head := false, ol := 7) -> void: txt_on(self, p, m, sz, c, al, head, ol)
func rr_on(o: CanvasItem, r: Rect2, c: Color, rad := 8, bw := 0, bc := Ui.INK) -> void: o.draw_style_box(sbox(c, rad, bw, bc), r)
func rr(r: Rect2, c: Color, rad := 8, bw := 0, bc := Ui.INK) -> void: draw_style_box(sbox(c, rad, bw, bc), r)
func bar_on(o: CanvasItem, r: Rect2, k: float, c: Color, bg := Color(0.17, 0.08, 0.13, 0.75)) -> void:
	rr_on(o, r, bg, int(r.size.y / 2)); if k > 0.01: rr_on(o, Rect2(r.position + Vector2(3, 3), Vector2(maxf(r.size.y - 6, (r.size.x - 6) * minf(k, 1)), r.size.y - 6)), c, int(r.size.y / 2 - 3))
func bar(r: Rect2, k: float, c: Color, bg := Color(0.17, 0.08, 0.13, 0.75)) -> void: bar_on(self, r, k, c, bg)
func scr(p: Vector3) -> Vector2: return main.cam.unproject_position(p) * size / Vector2(get_viewport().get_visible_rect().size)
func front(p: Vector3) -> bool: return (p - main.cam.global_position).dot(-main.cam.global_basis.z) > 0.3
func _process(dt: float) -> void:
	if main and main.s and main.me: s = main.s; me = main.me; karte.update(dt, bigmap, visible and main.mode == "game" and panel == null and s.winner < 0)
	elif karte: karte.visible = false
func _draw() -> void:
	s = main.s; me = main.me; if s == null or me == null: return
	var dt := get_process_delta_time(); t += dt; var W := size.x; var H := size.y; var T := me.team; var tc: Color = D.COL[T]
	hm = maxf(0, hm - dt * 5); red = maxf(0, red - dt * 1.1); kick_ = maxf(0, kick_ - dt * 5); hpv = lerpf(hpv, me.hp, 1 - exp(-9 * dt))
	if absf(moneyv - s.money[T]) > 0.6: moneyb = 1.0
	moneyv = lerpf(moneyv, s.money[T], 1 - exp(-10 * dt)); moneyb = maxf(0, moneyb - dt * 3)
	# Rand bei Treffern und wenig Leben
	var lo := clampf(0.5 - me.hp / 100, 0, 0.5) * (0.7 + 0.3 * sin(t * 5)) if me.alive else 0.0; var ra := maxf(red * 0.55, lo)
	if ra > 0.01:
		for i in 14: var k := i / 14.0; draw_rect(Rect2(i * 9, i * 9, W - i * 18, H - i * 18), Color(0.9, 0.1, 0.2, ra * (1 - k) * (1 - k)), false, 9)
	blink = maxf(0, blink - dt * 4.5); if blink > 0: draw_rect(Rect2(0, 0, W, H), Color(0.1, 0.03, 0.06, blink * blink))
	_markers(W, H, T)
	if s.winner >= 0:
		fin += dt; var k := minf(1, fin * 2)
		if pk != "end": txt(Vector2(W / 2, H * 0.3), "GEWONNEN!" if s.winner == T else "VORBEI", int(130 * (1.4 - 0.4 * k)), Ui.GOLD if s.winner == T else CR, 1, true, 26)
		return
	if panel: _toasts(W, dt); return
	if bigmap: draw_rect(Rect2(0, 0, W, H), Color(0.12, 0.04, 0.08, 0.72)); return
	if me.alive: _cross(W, H)
	else:
		txt(Vector2(W / 2, H * 0.17), "Du bist umgekippt", 52, CR, 1, true, 14); var left := s.wipe[T] as float
		txt(Vector2(W / 2, H * 0.17 + 36), "Zurück am Lager in %d s" % int(ceil(left)) if s.alive_n(T) == 0 and left > 0 else ("Deine Familie ist raus." + ("  Du schaust %s zu, Klick wechselt." % watching.name if watching else "")) if s.out[T] else "Dein Team kann dich wiederbeleben." + ("  Du schaust %s zu, Klick wechselt." % watching.name if watching else ""), 23, CR, 1)
	_top(W, T, dt); _team(H, T); _gear(W, H); _toasts(W, dt); _feed(W, dt)
	if me.alive: _prompts(W, H); _vehicle(W, H); _tut(W, H)
func _cross(W: float, H: float) -> void:
	var c := Vector2(W, H) / 2; if me.veh >= 0 and not s.gunner(me): return
	var g := 7.0 + kick_ * 14 + (0.0 if me.aim else 5.0) + (8.0 if not me.grounded else 0.0)
	if me.carry.is_empty() and me.act.is_empty():
		for a in 4: var d := Vector2.RIGHT.rotated(a * PI / 2); draw_line(c + d * g, c + d * (g + 9), INK, 5); draw_line(c + d * (g + 1), c + d * (g + 8), CR, 2.4)
		draw_circle(c, 3, INK); draw_circle(c, 1.8, CR)
	if hm > 0: for a in 4: var d := Vector2.RIGHT.rotated(a * PI / 2 + PI / 4); var q := 9 + (1 - hm) * 8; draw_line(c + d * q, c + d * (q + 12), INK, 6); draw_line(c + d * q, c + d * (q + 12), Ui.GOLD if hmh else CR, 3)
	if kt > 0:
		kt -= get_process_delta_time() * 0.7; var z := 1.0 + maxf(0, kt - 0.86) * 9.0; var al := clampf(kt * 3, 0, 1)
		for a in 4: var d := Vector2.RIGHT.rotated(a * PI / 2 + PI / 4); draw_line(c + d * 12 * z, c + d * 32 * z, Color(INK, al), 11); draw_line(c + d * 14 * z, c + d * 30 * z, Color(1, 0.3, 0.3, al), 6)
		txt(c + Vector2(0, 92), "%s erledigt   +25 $" % kn, int(26 * minf(z, 1.3)), Color(Ui.GOLD, al), 1, true, 9)
	for q in dmg.duplicate():
		q[1] -= get_process_delta_time() * 0.9; if q[1] <= 0: dmg.erase(q); continue
		var d: Vector3 = q[0] - me.pos; var a: float = wrapf(D.yaw_of(d) - main.yaw, -PI, PI); draw_arc(c, 120, -PI / 2 - a - 0.28, -PI / 2 - a + 0.28, 12, Color(1, 0.25, 0.25, q[1]), 11)
	var p: Puppet = main.view.pup[me.id]
	if p.rel < 1: draw_arc(c, 30, -PI / 2, -PI / 2 + TAU * p.rel, 30, INK, 9); draw_arc(c, 30, -PI / 2, -PI / 2 + TAU * p.rel, 30, Ui.PINK, 5)
	if not me.act.is_empty():
		var k: float = me.act.t / maxf(0.01, me.act.d); draw_arc(c, 40, 0, TAU, 40, Color(INK, 0.6), 15); draw_arc(c, 40, -PI / 2, -PI / 2 + TAU * k, 40, Ui.GOLD, 9); txt(c + Vector2(0, 80), "%.1f" % maxf(0, me.act.d - me.act.t), 24, CR, 1, true)
func _top(W: float, T: int, _dt: float) -> void:
	# Uhr und Teams oben in der Mitte
	var tm := int(s.time); txt(Vector2(W / 2, 40), "%d:%02d" % [tm / 60, tm % 60], 32, CR, 1, true, 10)
	for q in D.N:
		var x: float = W / 2 + ((q - 3) * 88.0 - 116 if q < 4 else (q - 4) * 88.0 + 116); var o: bool = s.out[q]; rr(Rect2(x - 40, 10, 80, 42), D.COL[q] if not o else Color("6a5a5a"), 14, 5 if q == T else 3, CR if q == T else INK)
		txt(Vector2(x, 41), "raus" if o else "%d" % s.districts(q), 28 if not o else 19, CR, 1, true, 8)
		var tn: int = s.chrs.filter(func(z): return z.team == q).size()
		if not o: for j in tn: var jx := x + (j - (tn - 1) / 2.0) * 18; draw_circle(Vector2(jx, 60), 6, INK); draw_circle(Vector2(jx, 60), 4, CR if j < s.alive_n(q) else Color("7a4a55"))
		if not o: _heart(Vector2(x + 36, 14), 0.8, s.extra[q])
	if s.time < D.SAFE: txt(Vector2(W / 2, 92), "Startviertel geschützt: noch %d s" % int(D.SAFE - s.time), 19, Ui.MINT, 1)
	elif s.time > D.POLICE_VOTE and not s.police: txt(Vector2(W / 2, 92), "P: für die Polizei stimmen" if not s.votes.has(T) else "Ihr seid für die Polizei", 19, Color("9ac0ff"), 1)
	# Geld
	txt(Vector2(W - 28, 66), "%d $" % int(round(moneyv)), int(46 + moneyb * 10), Ui.GOLD, 2, true, 12)
# Extraleben des Teams: rot = noch da, grau und durchgestrichen = verbraucht
func _heart(p: Vector2, z: float, on: bool) -> void:
	for q in [[INK, 1.45], [Color("ff4a6a") if on else Color("6a5a5a"), 1.0]]:
		var r: float = 6.0 * z * (q[1] if q[1] == 1.0 else 1.3); var k: float = z * q[1]
		draw_circle(p + Vector2(-5, -3) * z, r, q[0]); draw_circle(p + Vector2(5, -3) * z, r, q[0]); draw_colored_polygon(PackedVector2Array([p + Vector2(-10.4, -0.5) * k, p + Vector2(10.4, -0.5) * k, p + Vector2(0, 11) * k]), q[0])
	if not on: draw_line(p + Vector2(-10, 9) * z, p + Vector2(10, -9) * z, INK, 6 * z); draw_line(p + Vector2(-9, 8) * z, p + Vector2(9, -8) * z, CR, 2.5 * z)
func _team(H: float, T: int) -> void:
	var y := H - 40.0; var w := 330.0; bar(Rect2(24, y - 12, w, 34), hpv / 100, Color("ff5a5a") if me.hp < 30 else Ui.MINT if me.hp > 60 else Ui.GOLD); draw_line(Vector2(24 + w / 2, y - 8), Vector2(24 + w / 2, y + 18), Color(INK, 0.5), 2); txt(Vector2(24 + w / 2, y + 14), "%d" % int(ceil(me.hp)), 24, CR, 1, true, 7); txt(Vector2(30, y - 22), me.name, 24, D.COL[T].lightened(0.4), 0, true)
	var bx := 24.0
	for k in me.boost: var nm: String = {"speed": "Tempo", "jump": "Sprung", "armor": "Schutz"}[k]; rr(Rect2(bx, y - 82, 84, 26), Ui.GOLD, 10, 3); txt(Vector2(bx + 42, y - 63), nm, 16, INK, 1, false, 0); bx += 92
	y -= 100
	for c in s.chrs:
		if c.team != T or c == me: continue
		txt(Vector2(30, y), c.name + ("" if c.peer else "  (Bot)"), 18, CR if c.alive else Color("ff8a8a")); if c.alive: bar(Rect2(28, y + 6, 170, 13), c.hp / 100, Ui.MINT)
		else: txt(Vector2(30, y + 20), "umgekippt!" if c.held_by < 0 or s.chrs[c.held_by].team == T else "von %s geklaut" % D.TEAM[s.chrs[c.held_by].team], 15, Color("ff8a8a"), 0, false, 5)
		y -= 50
	if not s.out[T]: _heart(Vector2(43, y + 6), 1.3, s.extra[T]); txt(Vector2(66, y + 13), "Extraleben noch da" if s.extra[T] else "Kein Extraleben mehr", 19, CR if s.extra[T] else Color("ff8a8a"))
func _gear(W: float, H: float) -> void:
	if not me.alive: return
	var x := W - 28; var y := H - 34
	if me.veh >= 0 and (me.seat == 0 or (me.seat != 2 and s.vehs[me.veh].kind == "truck")): return
	elif s.gunner(me): txt(Vector2(x, y), "Sahnekanone", 34, CR, 2, true, 10)
	else:
		var w: Dictionary = D.WEAPONS[me.weapon]; txt(Vector2(x, y), "%d" % me.mag, 58, CR if me.mag > w.mag * 0.25 else Color("ff7a5a"), 2, true, 12); txt(Vector2(x - 74, y), "∞ /" if me.weapon == "pistol" else "%d /" % me.res[me.weapon], 26, Color(CR, 0.85), 2, true); txt(Vector2(x, y - 58), w.name, 24, CR, 2, true)
	if me.bombs > 0: txt(Vector2(x, y - 90), "G  Brausebombe x%d" % me.bombs, 18, Color("8fe8ff"), 2)
	if not me.carry.is_empty(): txt(Vector2(W / 2, H - 165), "Du trägst: " + (D.FLAV[me.carry.a] if me.carry.k == "tub" else s.chrs[me.carry.a].name) + "   (X legt ab)", 21, Ui.GOLD, 1)
	if me.veh >= 0 and me.seat != 2 and s.vehs[me.veh].kind == "truck": return
	if me.veh >= 0: return
	var pk_ := me.pockets()
	for i in D.POCKETS:
		if i == 0 and me.veh < 0 and not me.inside() and me.alive and not (tut.has("duck") and tut.has("sicht")): txt(Vector2(W / 2, H - 76), "C ducken, beim Rennen rollen     V Ich-Sicht     Leertaste springen und klettern", 17, CR, 1)
		var r := Rect2(W / 2 - 238 + i * 121, H - 58, 113, 42); var has := i < pk_.size(); rr(r, Color(CR, 0.95) if has else Color(INK, 0.35), 12, 3 if has else 2, INK); if has: txt(r.position + Vector2(9, 27), str(i + 1), 18, Ui.PINK, 0, true, 0); txt(r.position + Vector2(65, 27), {"pills": "Pillen", "medkit": "Medkit", "defi": "Defi", "repair": "Werkzeug", "pick": "Dietrich"}[pk_[i][0]], 17, INK, 1, false, 0); if pk_[i][1] > 1: rr(Rect2(r.end.x - 25, r.position.y - 11, 34, 25), Ui.PINK, 9, 3, INK); txt(Vector2(r.end.x - 8, r.position.y + 8), "x%d" % pk_[i][1], 17, CR, 1, true, 0)
func _prompts(W: float, H: float) -> void:
	if not me.act.is_empty():
		var nm: String = {"revive": "Adrenalinspritze …", "break": "Tor wird geöffnet …", "steal": "Wagen wird geklaut …", "kick": "Raus da!", "loot": "Wühlen …", "board": "Hecktür klemmt …", "robsig": "Signature wird geklaut …", "robtub": "Kübel wird geklaut …", "robarm": "Waffe wird geklaut …", "robspr": "Taschen vollstopfen …"}.get(me.act.k, D.ITEMS[me.act.k].name if D.ITEMS.has(me.act.k) else ""); if nm != "": txt(Vector2(W / 2, H / 2 + 128), nm, 24, CR, 1, true)
		return
	if me.veh >= 0 and me.seat == 0 and s.vehs[me.veh].speed() > 3: return
	var o := s.options(me).filter(func(x): return not x.get("hide", false)); var y := H * 0.62; if me.veh >= 0: y = H - 128
	for i in mini(2, o.size()):
		var m: String = o[i].label; var w := tw(B, m, 23) + 70; var x := W / 2 - w / 2; if me.veh >= 0: x = W / 2 + (-w - 8 if i == 0 else 8)
		rr(Rect2(x, y, w, 42), Color(INK, 0.82), 14); rr(Rect2(x + 6, y + 6, 32, 30), CR if i == 0 else Ui.GOLD, 8); txt(Vector2(x + 22, y + 30), "E" if i == 0 else "F", 23, INK, 1, true, 0); txt(Vector2(x + 50, y + 29), m, 23, CR, 0, false, 0); if me.veh < 0: y += 50
func _vehicle(W: float, H: float) -> void:
	if me.inside():
		var w: Veh = s.vehs[me.roof]; bar(Rect2(W / 2 - 170, H - 92, 340, 22), w.hp / w.maxhp, D.COL[w.team] if w.team >= 0 and w.team < D.N else Color("8ac8ff")); txt(Vector2(W / 2, H - 75), "Euer Wagen" if w.team == me.team else "Wagen der %s" % D.TEAM[w.team].trim_prefix("Die ") if w.team >= 0 and w.team < D.N else "Ersatzwagen", 16, CR, 1, true, 6)
		if w.team == me.team: txt(Vector2(W / 2, H - 106), "Q ans Verkaufsfenster", 19, Ui.GOLD, 1, true)
	if me.veh < 0: return
	var v: Veh = s.vehs[me.veh]; var c := W / 2
	if me.seat == 0:
		txt(Vector2(W - 28, H - 34), "%d" % int(v.speed() * 3.6), 58, CR, 2, true, 12); txt(Vector2(W - 28, H - 88), "km/h", 18, CR, 2)
		if v.count("turbo"): bar(Rect2(W - 228, H - 132, 200, 18), v.nitro / (2.0 * v.count("turbo")), Color("ff9a3a")); txt(Vector2(W - 28, H - 138), "Turbo  Umschalt", 16, CR, 2)
	bar(Rect2(c - 170, H - 58, 340, 26), v.hp / v.maxhp, Color("ff6a5a") if v.hp < v.maxhp * 0.3 else Color("8ac8ff")); txt(Vector2(c, H - 38), "Wagen %d" % int(v.hp), 18, CR, 1, true, 6)
	txt(Vector2(c, H - 14), ("Q Platz wechseln" if v.kind != "truck" else "Q ans Steuer" if me.at_window() else "Q aufstehen, nach hinten") + "    H Hupe" + ("    Leertaste driften" if me.seat == 0 else "") + ("    C nach hinten schauen" if s.box_of(me) >= 0 else "") + ("    V Sicht" if s.box_of(me) >= 0 and not me.at_window() else ""), 16, Color(CR, 0.85), 1, false, 5)
	if v.kind != "truck": return
	if not v.sell.is_empty(): txt(Vector2(c, 128), "Noch %d Kunden kommen" % v.sell.left if v.sell.left > 0 else "Letzte Kunden", 24, Ui.GOLD, 1, true)
	if v.team == me.team and not me.at_window():
		var ice := 0; for q in v.tubs: ice += q.n
		var low: bool = v.waffles <= D.LOW or v.cups <= D.LOW or v.tubs.is_empty(); txt(Vector2(c, H - 68), "Kugeln %d    Waffeln %d    Becher %d" % [ice, v.waffles, v.cups], 18, Color("ff9a7a") if low else CR, 1, true, 6)
	if me.at_window(): _theke(W, H, v)
# Am Verkaufsfenster: kleine Schilder an den Kübeln, in der Mitte der Punkt mit Ring, sonst nichts vor dem Kunden
func _theke(W: float, H: float, v: Veh) -> void:
	var th: Theke = main.theke; var fr: Transform3D = main.view.vv[v.id].frame(); var c := Vector2(W, H) / 2; var g := th.tgt; var fl: Array = main.flavs()
	for i in fl.size():
		var p: Vector3 = fr * (Theke.tub_at(i) + Vector3(-0.09, 0.02, 0)); if not front(p): continue
		var q := scr(p); if q.y > H - 118: continue
		var on: bool = g.get("k", "") == "tub" and g.a == fl[i][0]; if on: q = c + Vector2(0, 60)
		var m: String = D.FLAV[fl[i][0]] + ("" if fl[i][1] < 0 else "  %d" % fl[i][1]); var sz := 22 if on else 17; var w := tw(B, m, sz) + 22
		rr(Rect2(q.x - w / 2, q.y - 15, w, sz + 12), Color(CR, 0.96 if on else 0.8), 10, 4 if on else 2, INK); txt(q + Vector2(0, sz * 0.36 + 0.5 * (sz - 14)), m, sz, INK, 1, false, 0)
	var pr := th.k if th.k > 0 else th.sk
	draw_circle(c, 7, INK); draw_circle(c, 4.5, CR if g.is_empty() else Ui.GOLD)
	if pr > 0: draw_arc(c, 30, 0, TAU, 40, Color(INK, 0.6), 13); draw_arc(c, 30, -PI / 2, -PI / 2 + TAU * pr, 40, D.FCOL[th.kf] if th.k > 0 else Ui.GOLD, 8)
	elif g.get("k", "") in ["base", "spr"]: txt(c + Vector2(0, 44), "%s  %d" % [g.name, v.spr if g.k == "spr" else v.cups if g.a else v.waffles], 22, CR, 1, true)
	elif g.get("k", "") == "cust" and th.ready(): txt(c + Vector2(0, 44), "Geben", 24, Ui.MINT, 1, true)
	var k := s.at_front(v); var need := ""
	if v.sell.is_empty(): need = ""
	elif k.is_empty(): need = "Gleich kommt jemand. Du kannst schon ein Eis vorbereiten." if me.served < 4 else ""
	elif me.served < 4:
		# nur bei den ersten Kunden: sagen, wie es geht
		if th.base < 0: need = "Schau auf die Waffeln oder Becher und klick"
		elif not th.ready(): need = "Schau auf den Kübel und halte die Maustaste gedrückt"
		elif Sim.want_for(k[0], th.f, th.base)[2] and v.spr > 0 and not th.spr: need = "Halte die Maustaste auf der Streuseldose, dann gib das Eis dem Kunden"
		else: need = "Schau den Kunden an und klick"
	if need != "": var w := tw(B, need, 21) + 36; rr(Rect2(W / 2 - w / 2, 142, w, 38), Color(CR, 0.94), 13, 3); txt(Vector2(W / 2, 168), need, 21, INK, 1, false, 0)
	txt(Vector2(W / 2, H - 78), ("R Kunden wegschicken    " if k.size() else "R Passt schon, Oma    " if s.cust.any(func(q): return q.veh == v.id and q.st == 1 and q.odd == "oma2") else "") + ("X Eis wegwerfen    B selbst essen    " if th.base >= 0 else "") + "1 bis %d zum Kübel schauen" % maxi(1, fl.size()), 17, Color(CR, 0.9), 1, false, 5)
func _markers(W: float, H: float, T: int) -> void:
	var cp: Vector3 = main.cam.global_position
	for c in s.chrs:
		if c == me or c.in_veh >= 0 or (c.alive and s.box_of(c) >= 0 and s.box_of(c) == s.box_of(me)): continue
		var d := cp.distance_to(c.pos)
		if c.team == T:
			var p: Vector3 = main.view.pup[c.id].global_position + Vector3(0, 2.45 if c.alive else 1.2, 0); var edge = not c.alive; if not front(p) or (c.alive and d > 90): if not edge: continue
			var q := _edge(p, W, H) if edge else scr(p); txt(q, c.name if c.alive else "%s  %d m" % [c.name, int(d)], 17, Ui.MINT if c.alive else Color("ff7a7a"), 1)
			if not c.alive: draw_circle(q + Vector2(0, -34), 15, Color("ff5a5a")); draw_rect(Rect2(q + Vector2(-3, -43), Vector2(6, 18)), CR); draw_rect(Rect2(q + Vector2(-9, -37), Vector2(18, 6)), CR)
		elif c.alive and d < 32 and c.hp < (100 if c.guest == "" else 69) and c.hit_t < 5 and main.view.pup[c.id].visible and front(c.pos): var q := scr(main.view.pup[c.id].global_position + Vector3(0, 2.4, 0)); bar(Rect2(q.x - 34, q.y, 68, 11), c.hp / 100, Color("ff6a5a"))
	var tr := s.truck_of(T)
	if tr and me.veh != tr.id and me.roof != tr.id and me.alive:
		var d := me.pos.distance_to(tr.pos)
		if d > 14: var q := _edge(tr.pos + Vector3(0, 4.6, 0), W, H); _cone(q, D.FCOL[D.FAMS[T]], 1.0); txt(q + Vector2(0, 36), "%d m" % int(d), 16, CR, 1)
	for c in s.chrs:
		if c.guest.begins_with("spion") and c.mark == T and c.alive and me.alive: var q6 := _edge(main.view.pup[c.id].global_position + Vector3(0, 2.7, 0), W, H); txt(q6, "SPION!", 26, Color("ff5a4a"), 1, true); txt(q6 + Vector2(0, 24), "%d m" % int(me.pos.distance_to(c.pos)), 16, CR, 1)
	for k in s.cust:
		if k.st == 5 and s.vehs[k.veh].team == T and me.alive:
			var c5 = main.view.cu.get(k.id); if c5: var q5 := _edge(c5.pos + Vector3(0, 2.6, 0), W, H); txt(q5, "DIEB!", 26, Color("ff5a4a"), 1, true); txt(q5 + Vector2(0, 24), "%d m" % int(me.pos.distance_to(c5.pos)), 16, CR, 1)
		if k.st != 1: continue
		var cv = main.view.cu.get(k.id); if cv == null: continue
		var p: Vector3 = cv.pos + Vector3(0, 2.7, 0); var d := cp.distance_to(p); if d > 28 or not front(p): continue
		var v: Veh = s.vehs[k.veh]; if v.team != T and d > 14: continue
		var q := scr(p); var z := clampf(9.0 / d, 0.6, 1.25)
		if main.ego >= 0 and me.at_window(): z = 1.35; q = scr(p + Vector3(0, -1.0, 0)) + Vector2(240 if s.sellers(v) < 2 or v.to_local(k.p).z > 0.6 else -240, -60); q = q.clamp(Vector2(330, 316), Vector2(W - 200, H - 360))
		var kk: float = clampf(1.0 - k.t / Sim.patience(k), 0, 1); var r := 40 * z; draw_colored_polygon(PackedVector2Array([q + Vector2(-10, r * 0.8), q + Vector2(10, r * 0.8), q + Vector2(0, r + 22 * z)]), INK)
		if k.odd != "fress": draw_circle(q, r + 5, INK); draw_circle(q, r, CR); draw_arc(q, r - 3, -PI / 2, -PI / 2 + TAU * kk, 40, Ui.MINT if kk > 0.5 else Ui.GOLD if kk > 0.25 else Color("ff5a4a"), 6)
		if k.odd == "oma2": txt(q + Vector2(0, 8), "$ $ $", int(22 * z), INK, 1); txt(q + Vector2(0, -r - 12), "zählt Kleingeld", int(20 * minf(z, 1.0)), CR, 1); continue
		if k.odd == "suff2": txt(q + Vector2(0, 10 + 4 * sin(Time.get_ticks_msec() / 400.0)), "Zzz", int(28 * z), INK, 1); txt(q + Vector2(0, -r - 12), "anklicken zum Wecken", int(20 * minf(z, 1.0)), CR, 1); continue
		if k.odd == "suff":
			# lallt: Buchstaben durcheinander, kein Bild
			var wk := sin(Time.get_ticks_msec() / 260.0); txt(q + Vector2(wk * 6, 12), ["hicks", "zzz?", "hihi"][int(Time.get_ticks_msec() / 1500.0) % 3], int(22 * z), INK, 1); var qu: String = ["du bisch mein Freund...", "wo is mein Auto?", "schööne Musik...", "ich hab nix getrunken"][(k.id + int(k.t / 3.0)) % 4]; txt(q + Vector2(wk * 5, -r - 64), qu, int(18 * minf(z, 1.0)), Color(CR, 0.75), 1); txt(q + Vector2(wk * 9, -r - 12), "%s, %s%s" % [_lall(D.FLAV[k.want[0]], k.id), _lall("Becher" if k.want[1] else "Waffel", k.id + 1), ", " + _lall("Streusel", k.id + 2) if k.want[2] else ""], int(20 * minf(z, 1.0)), CR, 1)
		if k.odd == "fress":
			# alle Bestellungen nebeneinander
			var ws: Array = k.wants; var br := 46 * z
			draw_rect(Rect2(q.x - 5 - br * ws.size() * 0.5, q.y - r * 0.8, br * ws.size() + 10, r * 1.6), INK); draw_rect(Rect2(q.x - br * ws.size() * 0.5, q.y - r * 0.8 + 5, br * ws.size(), r * 1.6 - 10), CR)
			for i in ws.size(): _order(q + Vector2((i - (ws.size() - 1) * 0.5) * br, 0), ws[i], z * 0.85); txt(q + Vector2(0, -r - 12 - 22 * (ws.size() - 1 - i)), "%s, %s%s" % [D.FLAV[ws[i][0]], "Becher" if ws[i][1] else "Waffel", ", Streusel" if ws[i][2] else ""], int(20 * minf(z, 1.0)), CR, 1)
			txt(q + Vector2(0, -r - 16 - 22 * ws.size()), "Vielfraß", int(24 * minf(z, 1.0)), Ui.GOLD, 1, true); draw_rect(Rect2(q.x - 40 * z, q.y + r * 0.8, 80 * z * kk, 7), Ui.MINT if kk > 0.5 else Ui.GOLD if kk > 0.25 else Color("ff5a4a")); continue
		if k.odd != "suff": _order(q, k.want, z); txt(q + Vector2(0, -r - 12), "%s, %s%s" % [D.FLAV[k.want[0]], "Becher" if k.want[1] else "Waffel", ", Streusel" if k.want[2] else ""], int(20 * minf(z, 1.0)), CR, 1)
		var od: Dictionary = D.ODDS.get(k.odd, {}); if od.has("vis"): txt(q + Vector2(0, -r - 38), od.name, int(24 * minf(z, 1.0)), Ui.GOLD, 1, true)
# Buchstaben fest durcheinanderwürfeln, der erste stimmt immer
static func _lall(w: String, sd: int) -> String:
	var a := Array(w.to_lower().split("")); var r := RandomNumberGenerator.new(); r.seed = sd * 7919; var o := w.to_lower()
	for n in 6:
		for i in range(a.size() - 1, 1, -1): var j := r.randi_range(maxi(1, i - 3), i); var x = a[i]; a[i] = a[j]; a[j] = x
		o = "".join(a); if o != w.to_lower(): break
	return o
func _edge(p: Vector3, W: float, H: float) -> Vector2:
	var q := scr(p); if not front(p): q = Vector2(W, H) - q; q.y = H if absf(q.x - W / 2) < W * 0.45 else q.y
	return q.clamp(Vector2(270, 150), Vector2(W - 270, H - 210))
func _cone(q: Vector2, c: Color, z: float) -> void: draw_colored_polygon(PackedVector2Array([q + Vector2(-13, 0) * z, q + Vector2(13, 0) * z, q + Vector2(0, 24) * z]), INK); draw_colored_polygon(PackedVector2Array([q + Vector2(-9, 1) * z, q + Vector2(9, 1) * z, q + Vector2(0, 18) * z]), Color("e8a848")); draw_circle(q + Vector2(0, -4) * z, 14 * z, INK); draw_circle(q + Vector2(0, -4) * z, 11 * z, c)
func _order(q: Vector2, w: Array, z: float) -> void:
	var c: Color = D.FCOL[w[0]]
	if w[1] == 0: _cone(q + Vector2(0, -2) * z, c, 1.15 * z)
	else: draw_circle(q + Vector2(0, -7) * z, 15 * z, INK); draw_circle(q + Vector2(0, -7) * z, 12 * z, c); draw_colored_polygon(PackedVector2Array([q + Vector2(-18, -4) * z, q + Vector2(18, -4) * z, q + Vector2(12, 20) * z, q + Vector2(-12, 20) * z]), INK); draw_colored_polygon(PackedVector2Array([q + Vector2(-14, -1) * z, q + Vector2(14, -1) * z, q + Vector2(9, 16) * z, q + Vector2(-9, 16) * z]), Color("ff8ab8"))
	if w[2]: for i in 6: draw_line(q + Vector2(-9 + i * 3.6, -16 + (i % 3) * 5) * z, q + Vector2(-6 + i * 3.6, -13 + (i % 3) * 5) * z, [Color("ff3a6a"), Color("3a9aff"), Color("ffd23c")][i % 3], 3.5 * z)
func _toasts(W: float, dt: float) -> void:
	var y := 250.0 if not me.alive else 226.0 if me.at_window() else 186.0   # Platz für den Text beim Umkippen
	for q in toasts.duplicate():
		q[2] += dt; if q[2] > 4.2: toasts.erase(q); continue
		var k := minf(1, q[2] * 7); var a := 1 - smoothstep(3.6, 4.2, q[2]); var c: Color = q[1]; c.a = a; var w := tw(F, q[0], 27); rr(Rect2(W / 2 - w / 2 - 20, y - 30 - (1 - k) * 20, w + 40, 42), Color(INK, 0.78 * a), 16); txt(Vector2(W / 2, y - (1 - k) * 20), q[0], 27, c, 1, true, 0); y += 49 * a
func _feed(W: float, dt: float) -> void:
	var y := 104.0
	for q in feeds.duplicate():
		q[2] += dt; if q[2] > 7: feeds.erase(q); continue
		var c: Color = q[1]; c.a = 1 - smoothstep(6, 7, q[2]); txt(Vector2(W - 28, y), q[0], 18, c, 2, false, 6); y += 25
# Nächster Schritt für neue Spieler. Verschwindet nach dem ersten eigenen Viertel.
func _tut(W: float, _H: float) -> void:
	var m := ""; var T := me.team; var v := s.truck_of(T); var d := City.dist_at(me.pos)
	if tut.has("done") or s.time > 900: return
	if s.districts(T) >= 3: tut["done"] = true; return
	if not tut.has("walk") and me.veh < 0: m = "Lauf mit W A S D, schau dich mit der Maus um."
	elif v == null: m = "Euer Wagen ist weg. Holt euch einen Ersatzwagen (grauer Punkt auf der Karte)."
	elif me.inside() and me.roof == v.id: m = "Kunden warten! Mit Q stellst du dich ans Fenster." if not v.sell.is_empty() and s.box_of(me) == v.id else "Du bist hinten drin. Schau etwas an und drück E: Theke, Kühlschrank, Waffenschrank oder Steuer. Mit Q geht es direkt ans Fenster." if s.box_of(me) == v.id else ""
	elif me.inside(): m = "Schnapp dir was: links Waffen, rechts Eis, vorne der Fahrer. Raus geht es hinten."
	elif me.veh != v.id: m = "Geh zu eurem Eiswagen und steig mit E ein, hinten kommst du mit E in den Verkaufsraum."
	elif me.seat == 0:
		if not v.sell.is_empty(): m = "Drück F und geh ans Fenster. Dort gibst du den Kunden ihr Eis." if s.options(me).size() > 1 and s.options(me)[1].k == "window" else ""
		elif s.owner[d] == T and v.speed() < 1.5 and s.pop[d][T] < 99 and not tut.has("music") and s.sell_block(v) == "": m = "Drück F: Musik an, dann kommen Kunden. Oder fahr mit W A S D zum Marktplatz, der gehört noch keinem."
		elif s.owner[d] == T: m = "Fahr mit W A S D zum Marktplatz in der Mitte. Der gehört noch keinem (grau auf der Karte)."
		elif v.speed() < 1.5: m = "Drück F: Die Musik lockt Kunden an." if s.sell_block(v) == "" else s.sell_block(v)
		else: m = "Halt irgendwo am Straßenrand an."
	elif me.at_window() and v.sell.is_empty() and s.sell_block(v) != "": m = "Hier seid ihr fertig. Mit Q ans Steuer und ein Stück weiterfahren."
	if m == "": return
	var w := tw(B, m, 21); rr(Rect2(W / 2 - w / 2 - 18, 104, w + 36, 38), Color(CR, 0.94), 13, 3); txt(Vector2(W / 2, 130), m, 21, INK, 1, false, 0)
