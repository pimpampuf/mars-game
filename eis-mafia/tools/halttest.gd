extends Node
# Hält die Verbindung Stocken aus? --test=halt --role=host | client, auf beiden Seiten gleich: --wer=host|client|netz --wann=lobby|spiel --sek=8, dazu --warm=30 (vorher so lange spielen), --umweg (über link.gd), --rest=8 (danach so lange)
# Wer stockt, rechnet so viele Sekunden nichts (wie beim Laden). Bei netz schaltet der Aufrufer die Leitung ab, siehe halttest.sh.
var m; var role := ""; var t0 := 0; var lost := false
func _ready() -> void: m = get_parent(); role = m.autotest.role; m.my_name = role; m.my_team = 0; run()
# nach der Wanduhr, denn nach dem Stocken wäre ein Timer sofort abgelaufen
func w(x: float) -> void:
	var e := Time.get_ticks_msec() + int(x * 1000)
	while Time.get_ticks_msec() < e: await get_tree().process_frame
func say(t: String) -> void: print("%s %.1f s  %s" % [role, (Time.get_ticks_msec() - t0) / 1000.0, t])
func until(f: Callable, sec: float) -> bool:
	for i in int(sec * 20):
		if f.call(): return true
		await w(0.05)
	return f.call()
func run() -> void:
	t0 = Time.get_ticks_msec(); var sek := float(m.autotest.get("sek", "8")); var wer: String = m.autotest.get("wer", "host"); var lob: bool = m.autotest.get("wann", "spiel") == "lobby"; await w(0.3)
	multiplayer.server_disconnected.connect(func(): lost = true; say("VERLOREN")); multiplayer.peer_disconnected.connect(func(_i): lost = true; say("VERLOREN (Gegenseite weg)"))
	if role == "host":
		m.net.host(); m.menu.open("host"); await until(func(): return m.net.peers.size() == 1, 15); say("Mitspieler da")
		if m.autotest.has("menurunde"): await w(1.0); m.s.winner = 0; await w(1.0); say("Hintergrundrunde vorbei")
		if m.autotest.has("ende"): m.play(true); await w(6.0); say("macht Schluss"); m.to_menu(); await w(4.0); get_tree().quit(); return
		if not lob: var a := Time.get_ticks_msec(); m.play(true); say("Runde läuft, Aufbau %d ms" % (Time.get_ticks_msec() - a))
	else:
		await w(0.6); if m.autotest.has("umweg"): m.net.straight = 1
		m.menu.open("join"); m.menu._join("127.0.0.1"); await until(func(): return m.menu.waitl != null and m.menu.waitl.text == "Du bist dabei!" if lob else m.mode == "game", 25); say("drin, " + m.mode)
	if m.net.link and role == "client": say("Weg: " + ("umgekehrt" if m.net.link.to_port else "gerade"))
	if role == "client": m.set_meta("bot_in", {"f": 1.0, "r": 0.4})
	await w(float(m.autotest.get("warm", "2.5")))
	if wer == role: say("stockt jetzt"); OS.delay_msec(int(sek * 1000)); say("geht weiter")
	elif role == "client" or wer == "netz": print(role, " BEREIT"); await w(sek)
	else: await w(sek)
	await w(float(m.autotest.get("rest", "8"))); if role == "client": say("Figur %d" % (m.me.id if m.me else -1))
	var gut: bool = m.net.peers.size() == 1 if role == "host" else (m.menu.page == "wait" and m.net.online() if lob else m.mode == "game" and m.net.online())
	if role == "client" and not lob and gut: var a: float = m.s.time; await w(1.0); gut = m.s.time > a + 0.5
	var msg := ""; if m.menu.visible: for l in m.menu.find_children("*", "Label", true, false): if "Gastgeber" in l.text or "erbindung" in l.text or "Versionen" in l.text: msg = l.text
	say("ERGEBNIS %s%s  %s" % ["ok" if gut else "RAUSGEFLOGEN", " (war kurz weg)" if lost and gut else "", msg])
	if role == "host": await w(6.0)   # erst gehen, wenn der andere fertig gemessen hat
	get_tree().quit()
