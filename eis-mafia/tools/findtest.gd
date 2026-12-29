extends Node
# Beitreten wie echte Spieler: --test=find --role=host|client. Gastgeber spielt erst allein und holt dann Freunde dazu,
# der Freund findet das Spiel über die Suche. Mit CODE=1 tippt er stattdessen den Code ein, mit LEER=1 gibt es kein Spiel.
var m; var role := ""; var err := 0
func _ready() -> void: m = get_parent(); role = m.autotest.role; m.my_name = role; m.my_team = 3; run()
func w(x: float) -> void: await get_tree().create_timer(x).timeout
func ok(b: bool, t: String) -> void: print(role, " ", "ok     " if b else "FEHLER ", t); err += 0 if b else 1
func until(f: Callable, sec: float) -> bool:
	for i in int(sec * 20):
		if f.call(): return true
		await w(0.05)
	return f.call()
func press(t: String) -> bool:
	for b in m.menu.find_children("*", "Button", true, false): if not b.is_queued_for_deletion() and b.text.begins_with(t): b.pressed.emit(); return true
	return false
func run() -> void:
	await w(0.4)
	if role == "host":
		m.fill = not OS.has_environment("NURWIR"); ok(press("Allein"), "Allein losspielen"); await w(1.0); m.pause(); await w(0.2); ok(m.paused, "Pause"); ok(press("Freunde dazu"), "Freunde dazuholen"); await w(0.3)
		ok(m.net.online() and not m.paused, "offen"); ok(m.menu.codeb != null and m.menu.codeb.text.length() == 9, "Code sofort da: " + m.menu.codeb.text); FileAccess.open("/tmp/code", FileAccess.WRITE).store_string(m.menu.codeb.text); press("Weiter")
		ok(await until(func(): return m.net.peers.size() == 1, 16), "Freund da"); await w(1.0); var c: Chr = m.s.chrs[m.net.peers.values()[0].chr] if m.net.peers.size() else null; ok(c != null and c.team == 3 and c.name == "client", "gleiches Team"); await w(5)
	else:
		if OS.has_environment("LEER"):
			m.menu._join("127.0.0.1"); await w(1); ok(m.menu.waitl.text.begins_with("Verbinde"), "Verbinde"); ok(await until(func(): return m.menu.page == "main", 14), "Meldung nach Abbruch"); print(role, " FERTIG Fehler: ", err); get_tree().quit(); return
		await w(3.0); ok(press("Einem Freund"), "Beitreten offen")
		if OS.has_environment("CODE"): var e: LineEdit = m.menu.find_children("*", "LineEdit", true, false).back(); e.text = FileAccess.get_file_as_string("/tmp/code"); press("Verbinden")
		else: ok(await until(func(): return press("Spiel von"), 8), "Spiel gefunden " + str(m.net.found))
		ok(await until(func(): return m.mode == "game", 12), "im Spiel"); await w(1.5); ok(m.me.team == 3 and m.me.alive, "eigene Figur"); await w(1)
	print(role, " FERTIG Fehler: ", err); get_tree().quit()
