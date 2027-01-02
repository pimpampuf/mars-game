class_name Hud
extends Control
# Alle Anzeigen im Spiel. Fast alles wird direkt gezeichnet, nur Läden und Befehle sind echte Knöpfe.
var main = null; var watching: Chr = null; var bigmap := false; var panel: Control = null; var pkeys: Array = []
var toasts: Array = []; var hm := 0.0; var hmh := false; var dmg: Array = []; var red := 0.0; var kick_ := 0.0; var tut := {}; var hpv := 100.0; var moneyv := 0.0; var moneyb := 0.0; var t := 0.0; var popv := {}; var fin := 0.0; var shopi := -1; var pk := ""; var ibig := 0.0; var blink := 0.0
var karte: Karte
var s: Sim; var me: Chr; var F: Font; var B: Font
const INK := Ui.INK; const CR := Ui.CREAM
func _ready() -> void: Ui.fonts(); F = Ui.F; B = Ui.B; set_anchors_and_offsets_preset(PRESET_FULL_RECT); mouse_filter = MOUSE_FILTER_IGNORE; process_mode = PROCESS_MODE_ALWAYS; karte = Karte.new(); karte.hud = self; add_child(karte)
func start() -> void: zn = ""; zt = 0.0; toasts = []; rufe = {}; votew = false; lt = 9.0; dmg = []; red = 0; tut = {}; close_panel(); bigmap = false; fin = 0; watching = null; hpv = 100; for k in ["e"]: popv = {}
func did(k: String) -> void: tut[k] = true
func toast(m: String, c := Ui.CREAM) -> void:
	if toasts.size() and toasts[0][0] == m and toasts[0][2] < 3.0: return
	toasts = [[m, c, 0.0]]
# Leise Zeile unter der Bildmitte: Antwort auf etwas, das man selbst gerade getan hat
var lm := ""; var lc := Ui.CREAM; var lt := 9.0
func leise(m: String, c := Ui.CREAM) -> void: lm = m; lc = c; lt = 0.0
func hurt(p: Vector3, d: float) -> void: red = minf(1, red + 0.25 + d * 0.012); dmg.append([p, 1.0]); if dmg.size() > 5: dmg.pop_front()
func hitmark(h: bool) -> void: hm = 1.0; hmh = h
var kt := 0.0; var kn := ""
func killmark(n: String) -> void: kt = 1.0; kn = n
func kick(k: String) -> void: kick_ = minf(1.6, kick_ + 0.6); main.kick(k)
func event(e: Array) -> void:
	s = main.s; me = main.me; if me == null: return
	var snd: Snd = main.snd; var T := me.team
	var red_ := Color("ff5a4a")
	match e[0]:
		# Laut, oben: Angriff, Tod, Viertel verloren und was sofort eine Reaktion braucht
		"attack": if e[1] == T: toast("Angriff: %s verkaufen in %s" % [D.TEAM[e[3]], D.DIST[e[2]]], Color("ff9a5a")); snd.ui("warn", -2)
		"alarm": if e[1] == T: toast("Einbruch in eurem Lager!", red_); snd.ui("warn", 2)
		"broken": if e[1] == T: toast("Euer Tor ist auf! %s löst die Falle aus" % Tasten.title("trap"), red_); snd.ui("warn", 2)
		"warnt": if e[1] == T: toast(e[2], red_); snd.ui("warn", -2)
		"knack": if e[3] and s.vehs[e[1]].team == T and (me.veh == e[1] or me.roof == e[1]): toast("Jemand bricht eure Tür auf!", red_)
		"steal":
			if e[2] == T: toast("%s haben euren Wagen geklaut!" % D.TEAM[e[1]], red_); snd.ui("lost", 0)
			elif e[1] == T: snd.ui("take", 0)
		"lost": if e[2] == T: toast("%s verloren!" % D.DIST[e[1]], Color("ff7a5a")); snd.ui("lost", 0)
		"take":
			if e[2] == T: leise("%s gehört jetzt euch" % D.DIST[e[1]], Ui.MINT); snd.ui("take", 0)
			elif e[3] == T: toast("%s verloren!" % D.DIST[e[1]], Color("ff7a5a")); snd.ui("lost", 0)
		"die": if s.chrs[e[1]].team == T and e[1] != me.id: toast("%s ist umgekippt" % s.chrs[e[1]].name, red_)
		"wipe": if e[1] == T: toast("Alle tot! %s ist weg. %s" % [D.DIST[e[2]], "Noch mal, und ihr seid raus!" if s.districts(T) == 0 else "Ihr habt noch %d Viertel" % s.districts(T)], red_); snd.ui("lost", 0)
		"erbe": if e[2] == T: leise("%s gehört euch schon zur Hälfte. Verkauft dort!" % D.DIST[e[1]], Ui.MINT); snd.ui("take", -2)
		"beute": if e[1] == me.id: leise(("%d $ Kopfgeld" if e.size() > 3 else "%d $ geklaut") % e[2], Ui.GOLD)
		"gejagt": if e[1] == T: toast("Kopfgeld auf euch! Alle machen jetzt Jagd", red_); snd.ui("warn", -2)
		"flinte": leise("In einer Garage in eurem Viertel liegt eine Schrotflinte.", Ui.GOLD)
		"jagd": toast("Der Kühllaster ist unterwegs zum Marktplatz. Überfallt ihn!", Ui.GOLD); snd.ui("warn", -2)
		"perk": if e[1] == T: leise("Neuer Vorteil: %s" % D.PERKS[e[2]].info, Ui.MINT); snd.ui("take", -4)
		"out": snd.ui("lost" if e[1] == T else "take", 0)
		"thief": if e[1] == T: toast("Dieb! Er haut mit eurem Kübel %s ab" % D.FLAV[e[3]], red_); snd.ui("warn", 1)
		"killer": if e[1] == T: toast("Achtung, der Kunde zieht eine Waffe!", red_); snd.ui("warn", 2)
		"spyrun": if e[1] == T: toast("Ein Spion haut ab! Schaltet ihn aus", red_); snd.ui("warn", 2)
		"strike":
			if e[1] == T: toast("Zwei Handlanger greifen euch an!", red_); snd.ui("warn", 2)
			elif e[2] == T: toast("Euer Spion hat %s gefunden, zwei Handlanger greifen an" % D.TEAM[e[1]], Ui.GOLD); snd.ui("take", -2)
		"spysent": if e[1] == T: toast("Ein Spion von euch ist unterwegs", Ui.GOLD); snd.ui("pick", 0)
		"spy": if e[2] == T: toast("Der Spion verrät: %s, siehe Karte (%s)" % [D.TEAM[e[1]], Tasten.title("map")], Ui.GOLD); snd.ui("take", -2)
		"police": toast("Die Polizei kommt und jagt alle!", Color("7aa8ff")); snd.ui("warn", 3)
		"trap": if me.alive and s.city.in_lager(me.pos) == e[1] and e[1] != T: toast("Eingesperrt! In 45 Sekunden geht das Tor auf", Color("ff7a5a"))
		# Leise, klein unter der Mitte
		"msg": if e[1] == me.id: leise(e[2]); snd.ui("no", -8)
		"msgt": if e[1] == T: leise(e[2])
		"say": if s.chrs[e[1]].team == T: rufe[e[1]] = [e[2], Time.get_ticks_msec()]   # kurzer Zuruf eines Bots, steht nur über seinem Kopf
		"safe": if e[1] == me.id: leise("Startviertel sind in den ersten %d Sekunden geschützt." % int(D.SAFE))
		"held": if e[1] == me.id and e[2] != "": leise("%s fallen lassen" % Tasten.title("drop") if D.ITEMS[e[2]].t > 0 else "Wird von selbst benutzt.  %s fallen lassen" % Tasten.title("drop"))
		"impatient": var k = main.view.cu.get(e[1]); if k and k.pos.distance_to(me.pos) < 12: leise("Dem Kunden hat es zu lange gedauert.")
		"reach": if e[1] == T: snd.ui("warn", -8)
		"caught": if e[1] == T: leise("Dieb erwischt", Ui.MINT); snd.ui("take", -2)
		"escaped": if e[1] == T: leise("Der Dieb ist entwischt.")
		"sleep": if me.at_window() and s.at_front(s.vehs[me.veh]).any(func(q): return q.id == e[1]): leise("Er ist eingeschlafen, klick ihn wach.")
		"inspect":
			if e[1] == T and e[4] == "influ": leise("Das Video geht viral!" if e[3] else "Shitstorm im Netz, eure Beliebtheit sinkt.", Ui.MINT if e[3] else red_); snd.ui("take" if e[3] else "lost", 0)
			elif e[1] == T: leise("Das war der Kontrolleur: alles sauber!" if e[3] else "Das war der Kontrolleur: Fehler gefunden!", Ui.MINT if e[3] else red_); snd.ui("take" if e[3] else "lost", 0)
		"oma": if e[1] == T: leise("Oma: „Hier war sonst noch keiner.“" if e[2] < 0 else "Oma: „%s? Die waren gerade hier: %s!“" % [D.TEAM[e[2]], D.DIST[e[3]]], Ui.GOLD)
		"fake": if e[1] == T: leise("Falschgeld! %d $ sind wieder weg." % e[2], red_); snd.ui("lost", -2)
		"spyaway": if e[1] == T: leise("Der Spion ist entkommen.")
		"guestdead": if e[1] == T: leise(("Spion ausgeschaltet, +%d $" if e[2] == "spion" else "Killer ausgeschaltet, +%d $") % e[4], Ui.MINT); snd.ui("take", 0)
		"guilty": if e[1] == T: leise({"spion": "Das war ein Spion!", "falsch2": "Das war der mit dem Falschgeld.", "killer": "Das war ein Killer!"}[e[2]], Ui.MINT)
		"murder": if e[1] == T: leise("Das war ein harmloser Kunde.", red_); snd.ui("lost", 0)
		"open": if e[1] == me.id: open_panel(e[2], e[3])
		"vhit": s.vehs[e[1]].set_meta("hot", Time.get_ticks_msec() / 1000.0); if s.vehs[e[1]].team == T and me.veh == e[1]: red = maxf(red, 0.15)

# ---- Läden
func close_panel() -> void: if panel: panel.queue_free(); panel = null; pkeys = []
func _frame(title: String, w := 760) -> VBoxContainer:
	close_panel(); main.capture(false); panel = CenterContainer.new(); panel.set_anchors_and_offsets_preset(PRESET_FULL_RECT); add_child(panel); var p := Ui.panel(); p.custom_minimum_size.x = w; panel.add_child(p); var c := VBoxContainer.new(); c.add_theme_constant_override("separation", 12); p.add_child(c); c.add_child(Ui.label(title, 38, INK, true)); return c
func open_panel(k: String, a) -> void:
	if a is int and a != shopi: cart = []
	pk = k; shopi = a if a != null else -1
	if k == "truckmenu": _trunk(s.vehs[a]); return
	var q: Dictionary = s.city.shops[a]; var o: int = s.owner[q.d]; var c := _frame({"markt": "Supermarkt", "dealer": "Schwarzmarkt", "werkstatt": "Werkstatt"}[q.kind])
	var foe := o >= 0 and o != me.team; c.add_child(Ui.label("Feindliches Viertel: alles kostet die Hälfte mehr." if foe else {"markt": "Kübel gehen direkt in den Wagen, wenn er in der Nähe steht.", "dealer": "Ein Angebot je Viertel. Alle 5 Minuten neue Ware.", "werkstatt": "Sucht alles aus, was ihr wollt, und kauft es auf einmal. Jedes Teil macht das nächste 20 % teurer und den Wagen schwerer."}[q.kind], 18, Color("c02a3a") if foe else Color("7a5a5a")))
	if q.kind == "markt": c.add_child(Ui.label(("Noch %d Kübel da, " % s.vorrat[a] if s.vorrat[a] > 0 else "Kübel sind ausverkauft, ") + ("alle 20 Sekunden kommt einer dazu." if s.news == "hitze" else "jede Minute kommt einer dazu."), 18, INK if s.vorrat[a] > 0 else Color("c02a3a")))
	var g := GridContainer.new(); g.columns = 3 if q.kind != "dealer" else 2; g.add_theme_constant_override("h_separation", 10); g.add_theme_constant_override("v_separation", 10); c.add_child(g); var i := 0
	for it in s.stock(a):
		var pr := s.cost(me.team, a, it, cart.size()); var txt := D.nice(it); if D.PARTS.has(it): var v := s.truck_of(me.team); txt += "  %d/%d" % [v.count(it) if v else 0, D.PARTS[it].max]
		if it in ["waffles", "cups"]: var tv := s.truck_of(me.team); if tv: txt += "  (%d/%d)" % [tv.get(it), D.BASE_MAX]
		var b := Ui.button("%d  %s\n%d $" % [i + 1, txt, pr], D.FCOL[it.substr(4)] if it.begins_with("tub:") else Color("ffe3a8"), 19); b.custom_minimum_size = Vector2(236, 74); b.disabled = s.money[me.team] < pr or s.sold_out(a, it); b.tooltip_text = D.PARTS[it].info if D.PARTS.has(it) else D.ITEMS[it].info if D.ITEMS.has(it) else ""
		if D.PARTS.has(it): b.text += "\n" + D.PARTS[it].info; b.add_theme_font_size_override("font_size", 16); b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var f := func(): main.cmd(["buy", a, it]); _reopen()
		if D.PARTS.has(it):
			var tv := s.truck_of(me.team); var have: int = (tv.count(it) if tv else 0) + cart.count(it)
			b.text = b.text.replace("%d/" % (tv.count(it) if tv else 0), "%d/" % have); b.disabled = tv == null or have >= D.PARTS[it].max or cart_cost(a) + pr > s.money[me.team]
			f = func(): if not b.disabled: cart.append(it); open_panel(pk, a)
		b.pressed.connect(f); pkeys.append(f); g.add_child(b); i += 1
	if q.kind == "werkstatt": _cart_row(c, a)
	c.add_child(Ui.label("Zahl oder Klick %s,  %s schließt" % ["legt dazu" if q.kind == "werkstatt" else "kauft", Tasten.title("use")], 17, Color("7a5a5a")))
# Einkaufswagen der Werkstatt: erst aussuchen, dann alles auf einmal kaufen
var cart: Array = []
func cart_cost(a: int) -> int:
	var x := 0; for i in cart.size(): x += s.cost(me.team, a, cart[i], i)
	return x
func _cart_row(c: Control, a: int) -> void:
	var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 10); c.add_child(h); var sum := cart_cost(a)
	var b := Ui.button("%d  Alles kaufen: %d Teile, %d $" % [pkeys.size() + 1, cart.size(), sum], Ui.MINT, 22); b.size_flags_horizontal = SIZE_EXPAND_FILL; b.disabled = cart.is_empty() or sum > s.money[me.team]
	var f := func(): if cart.size() and cart_cost(a) <= s.money[me.team]: main.cmd(["buyall", a, cart.duplicate()]); cart = []; _reopen()
	b.pressed.connect(f); pkeys.append(f); h.add_child(b)
	var z := Ui.button("%d  Leeren" % (pkeys.size() + 1), Color("e6d6c0"), 22); z.disabled = cart.is_empty(); var g := func(): cart = []; open_panel(pk, a)
	z.pressed.connect(g); pkeys.append(g); h.add_child(z)
func perk_panel() -> void:
	pk = "perk"; var c := _frame("Sucht euch einen Vorteil aus", 620); c.add_child(Ui.label("Er gilt für euer ganzes Team bis zum Ende der Runde.", 18, Color("7a5a5a")))
	for k in D.PERKS:
		var b := Ui.button("%d  %s: %s" % [pkeys.size() + 1, D.PERKS[k].name, D.PERKS[k].info], Color("ffe3a8"), 22); b.disabled = s.perks[me.team].has(k)
		var f := func(): if not s.perks[me.team].has(k): main.cmd(["perk", k]); close_panel(); main.capture(true)
		b.pressed.connect(f); pkeys.append(f); c.add_child(b)
	c.add_child(Ui.label("%s schließt" % Tasten.title("use"), 17, Color("7a5a5a")))
func _reopen() -> void: await get_tree().create_timer(0.12 if s.host else 0.25).timeout; if panel and me.alive: open_panel(pk, shopi)
func _trunk(v: Veh) -> void:
	var c := _frame("Im Eiswagen", 620); c.add_child(Ui.label("Waffeln %d    Becher %d    Streusel %d" % [v.waffles, v.cups, v.spr], 20)); c.add_child(Ui.label("Waffenschrank", 24, INK, true)); var g := GridContainer.new(); g.columns = 2; g.add_theme_constant_override("h_separation", 10); g.add_theme_constant_override("v_separation", 10); c.add_child(g)
	for i in v.arms.size(): _tb(g, "%d  %s nehmen" % [pkeys.size() + 1, D.nice(v.arms[i].k)], ["truck", "arm", i], Color("ffe3a8"))
	if me.weapon != "pistol": _tb(g, "%d  %s ablegen" % [pkeys.size() + 1, D.nice(me.weapon)], ["truck", "put", 0], Color("e6d6c0"))
	if v.arms.is_empty() and me.weapon == "pistol": g.add_child(Ui.label("leer", 18, Color("7a5a5a")))
	c.add_child(Ui.label("Kübel herausnehmen", 24, INK, true)); var h := GridContainer.new(); h.columns = 2; h.add_theme_constant_override("h_separation", 10); h.add_theme_constant_override("v_separation", 10); c.add_child(h)
	for i in v.tubs.size(): _tb(h, "%d  %s (%d)" % [pkeys.size() + 1, D.FLAV[v.tubs[i].f], v.tubs[i].n], ["truck", "tub", i], D.FCOL[v.tubs[i].f])
	c.add_child(Ui.label("%s schließt" % Tasten.title("use"), 17, Color("7a5a5a")))
func _tb(g: Control, txt: String, a: Array, c: Color) -> void:
	var b := Ui.button(txt, c, 19); b.custom_minimum_size.x = 270
	var f := func(): main.cmd(a); close_panel(); main.capture(true)
	b.pressed.connect(f); pkeys.append(f); g.add_child(b)
func panel_key(i: int) -> void: if i < pkeys.size(): pkeys[i].call()
func orders() -> void:
	pk = "orders"; var c := _frame("Befehl an deine Bots", 520)
	for q in [["Folgt mir", "follow"], ["Los, fahrt ohne mich", "go"], ["Macht euer Ding", ""]]:
		var b := Ui.button("%d  %s" % [pkeys.size() + 1, q[0]], Color("ffe3a8"), 24)
		var f := func(): main.cmd(["order", q[1]]); leise("Befehl: " + q[0]); close_panel(); main.capture(true)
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
	if panel: _toasts(W, dt); _leise(W, H, dt); return
	if bigmap: draw_rect(Rect2(0, 0, W, H), Color(0.12, 0.04, 0.08, 0.72)); return
	_zeitung(W, dt)
	if me.alive: _cross(W, H)
	else:
		txt(Vector2(W / 2, H * 0.17), "Du bist umgekippt", 52, CR, 1, true, 14); var left := s.wipe[T] as float
		txt(Vector2(W / 2, H * 0.17 + 36), "Zurück am Lager in %d s" % int(ceil(left)) if s.alive_n(T) == 0 and left > 0 else ("Deine Familie ist raus." + ("  Du schaust %s zu, Klick wechselt." % watching.name if watching else "")) if s.out[T] else "Dein Team kann dich wiederbeleben." + ("  Du schaust %s zu, Klick wechselt." % watching.name if watching else ""), 23, CR, 1)
	_top(W, T, dt); _team(H, T); _gear(W, H); _toasts(W, dt); _leise(W, H, dt)
	if me.alive: _prompts(W, H, dt); _vehicle(W, H); if main.tipps: _tut(W, H)
# Blick durchs Zielfernrohr: runder Ausschnitt, Fadenkreuz und Striche
func _scope(c: Vector2, H: float, W: float, k: float) -> void:
	var r := H * lerpf(0.62, 0.43, k); var b := Color(0.03, 0.05, 0.08, minf(1, k * 1.6)); draw_arc(c, r + W, 0, TAU, 128, b, W * 2)
	for i in 8: draw_arc(c, r - 2 - i * 7, 0, TAU, 96, Color(0.03, 0.05, 0.08, 0.42 * k * (1 - i / 8.0)), 8)
	draw_arc(c, r + 5, 0, TAU, 128, Color("2ab8e8", k), 9, true); draw_arc(c, r + 13, 0, TAU, 128, Color("141a22", k), 9, true)
	var l := Color(0.05, 0.06, 0.1, 0.9 * k)
	for a in 4: var d := Vector2.RIGHT.rotated(a * PI / 2); draw_line(c + d * r * 0.42, c + d * r, l, 5); draw_line(c + d * 9, c + d * r * 0.42, l, 1.6)
	for a in 4: for i in 3: var d := Vector2.RIGHT.rotated(a * PI / 2); var n := d.orthogonal() * 6; var p := c + d * r * 0.105 * (i + 1); draw_line(p - n, p + n, l, 1.6)
	draw_circle(c, 2.6, Color(1, 0.2, 0.25, k))
func _cross(W: float, H: float) -> void:
	var c := Vector2(W, H) / 2; if me.veh >= 0 and not s.gunner(me): return
	var g := 7.0 + kick_ * 14 + (0.0 if me.aim else 5.0) + (8.0 if not me.grounded else 0.0)
	var sk: float = main.vm.scope if main.fpnow() or main.ego >= 0 else 0.0
	if sk > 0.02: _scope(c, H, W, sk)
	elif me.carry.is_empty() and me.act.is_empty() and me.held == "":
		for a in 4: var d := Vector2.RIGHT.rotated(a * PI / 2); draw_line(c + d * g, c + d * (g + 9), INK, 5); draw_line(c + d * (g + 1), c + d * (g + 8), CR, 2.4)
		draw_circle(c, 3, INK); draw_circle(c, 1.8, CR)
	if hm > 0: for a in 4: var d := Vector2.RIGHT.rotated(a * PI / 2 + PI / 4); var q := 9 + (1 - hm) * 8; draw_line(c + d * q, c + d * (q + 12), INK, 6); draw_line(c + d * q, c + d * (q + 12), Ui.GOLD if hmh else CR, 3)
	if kt > 0:
		kt -= get_process_delta_time() * 0.7; var z := 1.0 + maxf(0, kt - 0.86) * 9.0; var al := clampf(kt * 3, 0, 1)
		for a in 4: var d := Vector2.RIGHT.rotated(a * PI / 2 + PI / 4); draw_line(c + d * 12 * z, c + d * 32 * z, Color(INK, al), 11); draw_line(c + d * 14 * z, c + d * 30 * z, Color(1, 0.3, 0.3, al), 6)
		txt(c + Vector2(0, 70), "%s erledigt" % kn, int(19 * minf(z, 1.3)), Color(Ui.GOLD, al), 1, true, 9)
	for q in dmg.duplicate():
		q[1] -= get_process_delta_time() * 0.9; if q[1] <= 0: dmg.erase(q); continue
		var d: Vector3 = q[0] - me.pos; var a: float = wrapf(D.yaw_of(d) - main.yaw, -PI, PI); draw_arc(c, 120, -PI / 2 - a - 0.28, -PI / 2 - a + 0.28, 12, Color(1, 0.25, 0.25, q[1]), 11)
	var p: Puppet = main.view.pup[me.id]
	if p.rel < 1: draw_arc(c, 30, -PI / 2, -PI / 2 + TAU * p.rel, 30, INK, 9); draw_arc(c, 30, -PI / 2, -PI / 2 + TAU * p.rel, 30, Ui.PINK, 5)
	if not me.act.is_empty():
		var k: float = me.act.t / maxf(0.01, me.act.d); draw_arc(c, 40, 0, TAU, 40, Color(INK, 0.6), 15); draw_arc(c, 40, -PI / 2, -PI / 2 + TAU * k, 40, Ui.GOLD, 9); txt(c + Vector2(0, 80), "%.1f" % maxf(0, me.act.d - me.act.t), 24, CR, 1, true)
func _top(W: float, T: int, _dt: float) -> void:
	txt(Vector2(W - 28, 54), "%d $" % int(round(moneyv)), int(38 + moneyb * 10), Ui.GOLD, 2, true, 10)
	if s.time > D.POLICE_VOTE and not votew and not s.police and not s.votes.has(T): votew = true; leise("%s: für die Polizei stimmen" % Tasten.title("vote"), Color("9ac0ff"))
var rufe := {}
var votew := false
# Am Anfang der Runde fällt eine Zeitung ins Bild, danach bleibt nur eine kleine Zeile unter der Minimap (karte.gd)
var zt := 0.0; var zn := ""
func _zeitung(W: float, dt: float) -> void:
	if s.news != zn: zn = s.news; zt = 0.0
	if zn == "" or zt > News.ZEIT: return
	zt += dt; var q: Dictionary = News.LIST[zn]; var a := clampf(zt * 2.4, 0, 1); a = 1 - pow(1 - a, 3); var z := clampf((zt - News.ZEIT + 0.45) / 0.45, 0, 1); var w := 640.0; var h := 232.0
	draw_set_transform(Vector2(W / 2, 150 - 420 * z * z), -0.035 + (1 - a) * 2.4, Vector2.ONE * lerpf(0.25, 1.0, a)); var o := Vector2(-w / 2, -h / 2)
	rr(Rect2(o + Vector2(8, 10), Vector2(w, h)), Color(0, 0, 0, 0.3), 6); rr(Rect2(o, Vector2(w, h)), Color("f6ecd6"), 6, 3, INK)
	txt(Vector2(0, o.y + 40), "DER EISBOTE", 30, INK, 1, true, 0); txt(Vector2(o.x + 18, o.y + 36), "Extrablatt", 15, INK, 0, false, 0); txt(Vector2(-o.x - 18, o.y + 36), "Preis: 1 Kugel", 15, INK, 2, false, 0)
	for y in [50, 54]: draw_line(Vector2(o.x + 16, o.y + y), Vector2(-o.x - 16, o.y + y), INK, 2)
	var fs := 52; while fs > 24 and tw(B, q.zeile, fs) > w - 50: fs -= 2
	rr(Rect2(o + Vector2(16, 66), Vector2(w - 32, 74)), q.col, 5); txt(Vector2(0, o.y + 103 + fs * 0.36), q.zeile, fs, CR, 1, true, 10)
	draw_multiline_string(F, o + Vector2(28, 170), q.info, HORIZONTAL_ALIGNMENT_CENTER, w - 56, 21, 2, INK); draw_set_transform(Vector2.ZERO)
# Leben des Teams: rot mit Zahl der Viertel, grau und durchgestrichen = kein Viertel mehr
func _heart(p: Vector2, z: float, on: bool) -> void:
	for q in [[INK, 1.45], [Color("ff4a6a") if on else Color("6a5a5a"), 1.0]]:
		var r: float = 6.0 * z * (q[1] if q[1] == 1.0 else 1.3); var k: float = z * q[1]
		draw_circle(p + Vector2(-5, -3) * z, r, q[0]); draw_circle(p + Vector2(5, -3) * z, r, q[0]); draw_colored_polygon(PackedVector2Array([p + Vector2(-10.4, -0.5) * k, p + Vector2(10.4, -0.5) * k, p + Vector2(0, 11) * k]), q[0])
	if not on: draw_line(p + Vector2(-10, 9) * z, p + Vector2(10, -9) * z, INK, 6 * z); draw_line(p + Vector2(-9, 8) * z, p + Vector2(9, -8) * z, CR, 2.5 * z)
func _team(H: float, T: int) -> void:
	var y := H - 32.0; var w := 230.0; bar(Rect2(24, y - 12, w, 24), hpv / 100, Color("ff5a5a") if me.hp < 30 else Ui.MINT if me.hp > 60 else Ui.GOLD); txt(Vector2(24 + w / 2, y + 7), "%d" % int(ceil(me.hp)), 18, CR, 1, true, 6)
	if not s.out[T]: 
		# Viertel sind Leben
		var n := s.districts(T); _heart(Vector2(24 + w + 22, y), 1.05, n > 0); if n > 0: txt(Vector2(24 + w + 40, y + 8), str(n), 22, CR, 0, true, 6)
		if s.perk_n[T] > 0: txt(Vector2(24 + w + 66, y + 7), "%s: Vorteil aussuchen" % Tasten.title("perk"), 17, Ui.GOLD, 0, false, 5)
	var bx := 24.0; y -= 26
	for k in me.boost: var nm: String = {"speed": "Tempo", "jump": "Sprung", "armor": "Schutz"}[k]; txt(Vector2(bx, y), nm, 16, Ui.GOLD, 0, false, 5); bx += 70
	if me.boost.size(): y -= 24
	for c in s.chrs:
		if c.team != T or c == me: continue
		bar(Rect2(24, y - 9, 60, 9), c.hp / 100 if c.alive else 0.0, Ui.MINT); txt(Vector2(92, y), c.name if c.alive else "%s  %s" % [c.name, "umgekippt" if c.held_by < 0 or s.chrs[c.held_by].team == T else "geklaut"], 15, CR if c.alive else Color("ff8a8a"), 0, false, 5); y -= 22
func _gear(W: float, H: float) -> void:
	if not me.alive: return
	var x := W - 28; var y := H - 34
	if not me.carry.is_empty(): txt(Vector2(W / 2, H - 92), "%s   (%s legt ab)" % [D.FLAV[me.carry.a] if me.carry.k == "tub" else s.chrs[me.carry.a].name, Tasten.title("drop")], 18, Ui.GOLD, 1)
	if s.gunner(me): txt(Vector2(x, y), "Sahnekanone", 26, CR, 2, true, 8); return
	if me.veh >= 0: return
	if me.held == "":
		var w: Dictionary = D.WEAPONS[me.weapon]; txt(Vector2(x, y), "%d" % me.mag, 48, CR if me.mag > w.mag * 0.25 else Color("ff7a5a"), 2, true, 10); txt(Vector2(x - 62, y), "∞ /" if me.weapon == "pistol" else "%d /" % me.res[me.weapon], 22, Color(CR, 0.85), 2, true)
	# Taschen: nur was wirklich drin ist, die Sache in der Hand leuchtet
	var l: Array = me.pockets().map(func(q): return ["item%d" % (me.pockets().find(q) + 1), {"pills": "Pillen", "medkit": "Medkit", "defi": "Defi", "repair": "Werkzeug", "pick": "Dietrich"}[q[0]], q[1], me.held == q[0]])
	if me.bombs > 0: l.append(["bomb", "Bombe", me.bombs, false])
	var bx := W / 2 - l.size() * 56.0
	for q in l:
		var r := Rect2(bx + 3, H - 50 - (6 if q[3] else 0), 106, 34); bx += 112; rr(r, Ui.GOLD if q[3] else Color(INK, 0.5), 10, 3 if q[3] else 0, INK); txt(r.position + Vector2(9, 23), Tasten.title(q[0]), 15, INK if q[3] else Ui.PINK.lightened(0.25), 0, true, 0); txt(r.position + Vector2(62, 23), q[1] + ("  %d" % q[2] if q[2] > 1 else ""), 15, INK if q[3] else CR, 1, false, 0)
var satt := 0.0; var satk := []
func _prompts(W: float, H: float, dt: float) -> void:
	if not me.act.is_empty(): return
	if me.veh >= 0 and me.seat == 0 and s.vehs[me.veh].speed() > 3: return
	# Aussteigen und Aufstehen kennt man irgendwann: nach ein paar Sekunden im Sitz verschwinden sie wieder
	var k_ := [me.veh, me.seat, me.inside()]; if k_ != satk: satk = k_; satt = 0.0
	satt += dt; var o: Array = []; var n := 0
	for q in s.options(me):
		if q.has("key"):
			if not q.get("hide", false) and satt < 4.0: o.append([Tasten.title(q.key), q.label, Color("cfe6ff")])
			continue
		n += 1; if n > 2 or q.get("hide", false) or (q.k == "leave" and satt > 4.0): continue
		o.append([Tasten.title("use" if n == 1 else "use2"), q.label, CR if n == 1 else Ui.GOLD])
	var y := H * 0.63 if me.veh < 0 else H - 118 - 38 * (o.size() - 1)
	for q in o:
		var kw := maxf(26.0, tw(B, q[0], 17) + 14); var w := tw(B, q[1], 19) + kw + 26; var x := W / 2 - w / 2
		rr(Rect2(x, y, w, 34), Color(INK, 0.7), 11); rr(Rect2(x + 5, y + 5, kw, 24), q[2], 7); txt(Vector2(x + 5 + kw / 2, y + 23), q[0], 17, INK, 1, true, 0); txt(Vector2(x + kw + 14, y + 24), q[1], 19, CR, 0, false, 0); y += 38
func _vehicle(W: float, H: float) -> void:
	var b := s.box_of(me); if b < 0: b = me.veh
	if b < 0: return
	var v: Veh = s.vehs[b]; var c := W / 2
	if me.seat == 0:
		txt(Vector2(W - 28, H - 30), "%d" % int(v.speed() * 3.6), 44, CR, 2, true, 10)
		if v.count("turbo"): bar(Rect2(W - 168, H - 88, 140, 12), v.nitro / (2.0 * v.count("turbo")), Color("ff9a3a"))
	# Zustand des Wagens nur, wenn ihm etwas fehlt
	if v.hp < v.maxhp - 0.5: bar(Rect2(c - 110, H - 34 if me.veh >= 0 else H - 80, 220, 16), v.hp / v.maxhp, Color("ff6a5a") if v.hp < v.maxhp * 0.3 else Color("8ac8ff"))
	if me.veh < 0 or v.kind != "truck": return
	if not v.sell.is_empty(): txt(Vector2(c, 44), "Noch %d Kunden" % v.sell.left if v.sell.left > 0 else "Letzte Kunden", 20, Ui.GOLD, 1, true)
	if v.team == me.team and not me.at_window() and (v.waffles <= D.LOW or v.cups <= D.LOW or v.tubs.is_empty()): txt(Vector2(c, H - 46), "Waffeln %d    Becher %d%s" % [v.waffles, v.cups, "    keine Kübel" if v.tubs.is_empty() else ""], 16, Color("ff9a7a"), 1, true, 6)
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
	elif k.is_empty(): need = "Gleich kommt jemand. Du kannst schon ein Eis vorbereiten." if main.tipps and me.served < 4 else ""
	elif main.tipps and me.served < 4:
		# nur bei den ersten Kunden: sagen, wie es geht
		if th.base < 0: need = "Schau auf die Waffeln oder Becher und klick"
		elif not th.ready(): need = "Schau auf den Kübel und halte die Maustaste gedrückt"
		elif Sim.want_for(k[0], th.f, th.base)[2] and v.spr > 0 and not th.spr: need = "Halte die Maustaste auf der Streuseldose, dann gib das Eis dem Kunden"
		else: need = "Schau den Kunden an und klick"
	if need != "": var w := tw(B, need, 21) + 36; rr(Rect2(W / 2 - w / 2, 142, w, 38), Color(CR, 0.94), 13, 3); txt(Vector2(W / 2, 168), need, 21, INK, 1, false, 0)
	if satt < 5.0 or main.tipps: txt(Vector2(W / 2, H - 20), "%s %s    " % [Tasten.title("reload"), "passt schon, Oma" if k.is_empty() and s.cust.any(func(q): return q.veh == v.id and q.st == 1 and q.odd == "oma2") else "wegschicken"] + ("%s wegwerfen    %s essen    " % [Tasten.title("drop"), Tasten.title("eat")] if th.base >= 0 else "") + "%s ans Steuer" % Tasten.title("melee"), 15, Color(CR, 0.9), 1, false, 5)
func _markers(W: float, H: float, T: int) -> void:
	var cp: Vector3 = main.cam.global_position
	for c in s.chrs:
		if c == me or c.in_veh >= 0 or (c.alive and s.box_of(c) >= 0 and s.box_of(c) == s.box_of(me)): continue
		var d := cp.distance_to(c.pos)
		if c.team == T:
			var p: Vector3 = main.view.pup[c.id].global_position + Vector3(0, 2.45 if c.alive else 1.2, 0); var edge = not c.alive; if not front(p) or (c.alive and d > 45): if not edge: continue
			var q := _edge(p, W, H) if edge else scr(p); txt(q, c.name if c.alive else "%s  %d m" % [c.name, int(d)], 17, Ui.MINT if c.alive else Color("ff7a7a"), 1)
			if c.alive and rufe.has(c.id) and Time.get_ticks_msec() - rufe[c.id][1] < 2600: var rt: String = rufe[c.id][0]; var rw := tw(B, rt, 17) + 20; rr(Rect2(q.x - rw / 2, q.y - 48, rw, 28), Color(CR, 0.94), 9, 2); txt(q + Vector2(0, -28), rt, 17, INK, 1, false, 0)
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
	for q in toasts.duplicate():
		q[2] += dt; if q[2] > 3.6: toasts.erase(q); continue
		var y := 118.0 if me.alive else 226.0; var k := minf(1, q[2] * 7); var a := 1 - smoothstep(3.1, 3.6, q[2]); var c: Color = q[1]; c.a = a; var w := tw(F, q[0], 23); rr(Rect2(W / 2 - w / 2 - 16, y - 26 - (1 - k) * 16, w + 32, 36), Color(INK, 0.72 * a), 13); txt(Vector2(W / 2, y - (1 - k) * 16), q[0], 23, c, 1, true, 0)
func _leise(W: float, H: float, dt: float) -> void:
	lt += dt; if lt < 2.4: txt(Vector2(W / 2, H * 0.6 if panel == null else H - 40), lm, 18, Color(lc, 1 - smoothstep(2.0, 2.4, lt)), 1, false, 6)
# Nächster Schritt für neue Spieler. Verschwindet nach dem ersten eigenen Viertel.
func _tut(W: float, _H: float) -> void:
	var m := ""; var T := me.team; var v := s.truck_of(T); var d := City.dist_at(me.pos)
	if tut.has("done") or s.time > 900: return
	if s.districts(T) >= 3: tut["done"] = true; return
	if not tut.has("walk") and me.veh < 0: m = "Lauf mit %s %s %s %s, schau dich mit der Maus um." % [Tasten.title("vor"), Tasten.title("links"), Tasten.title("back"), Tasten.title("rechts")]
	elif v == null: m = "Euer Wagen ist weg. Holt euch einen Ersatzwagen (grauer Wagen auf der großen Karte)."
	elif me.inside() and me.roof == v.id: m = "Kunden warten! Mit %s stellst du dich ans Fenster." % Tasten.title("melee") if not v.sell.is_empty() and s.box_of(me) == v.id else "Schau etwas an und drück %s. Mit %s geht es direkt ans Fenster." % [Tasten.title("use"), Tasten.title("melee")] if s.box_of(me) == v.id else ""
	elif me.inside(): m = "Schnapp dir was: links Waffen, rechts Eis, vorne der Fahrer. Raus geht es hinten."
	elif me.veh != v.id: m = "Geh zu eurem Eiswagen: vorne steigst du mit %s ein, hinten läufst du einfach durch die Tür." % Tasten.title("use")
	elif me.seat == 0:
		if not v.sell.is_empty(): m = "Drück %s und geh ans Fenster. Dort gibst du den Kunden ihr Eis." % Tasten.title("use2") if s.options(me).size() > 1 and s.options(me)[1].k == "window" else ""
		elif s.owner[d] == T and v.speed() < 1.5 and s.pop[d][T] < 99 and not tut.has("music") and s.sell_block(v) == "": m = "Drück %s: Musik an, dann kommen Kunden. Oder fahr zum Marktplatz, der gehört noch keinem." % Tasten.title("use2")
		elif s.owner[d] == T: m = "Fahr zum Marktplatz in der Mitte. Der gehört noch keinem (grau auf der Karte)."
		elif v.speed() < 1.5: m = "Drück %s: Die Musik lockt Kunden an." % Tasten.title("use2") if s.sell_block(v) == "" else s.sell_block(v)
		else: m = "Halt irgendwo am Straßenrand an."
	elif me.at_window() and v.sell.is_empty() and s.sell_block(v) != "": m = "Hier seid ihr fertig. Mit %s ans Steuer und ein Stück weiterfahren." % Tasten.title("melee")
	if m == "": return
	var w := tw(B, m, 21); rr(Rect2(W / 2 - w / 2 - 18, 104, w + 36, 38), Color(CR, 0.94), 13, 3); txt(Vector2(W / 2, 130), m, 21, INK, 1, false, 0)
