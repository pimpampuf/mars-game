class_name Link
extends RefCounted
# Umgekehrter Weg: Manche Macs lassen niemanden herein, dürfen aber selbst andere anrufen (Firewall, lokales Netzwerk).
# Deshalb klopft der Gastgeber bei allen im WLAN an. Wer beitritt, antwortet auf das Klopfen, und das Spiel läuft über
# diese Leitung. Beide Seiten reichen die Pakete von ENet nur weiter, in einem eigenen Thread, damit nichts wartet.
const DOOR := 24872          # hier wartet, wer beitreten will
const TAG := "EISMAFIA"
var hosting := false; var game_port := 0
var out: PacketPeerUDP; var loc: PacketPeerUDP          # nach draußen; beim Beitretenden dazu die Tür für das eigene ENet
var th: Thread; var mx := Mutex.new(); var run := true
var hello := ""; var heard := {}                         # vom Hauptprogramm gesetzt; gehört: ip -> {name, n, t, port, ok}
var to_ip := ""; var to_port := 0; var my_port := 0      # Beitretender: gewählte Leitung, Port des eigenen ENet
var links := {}                                          # Gastgeber: "ip:port" -> {u, ip, port, t}
var busy := false                                        # Gastgeber: Runde läuft, seltener klopfen
func start(host: bool, port: int) -> bool:
	hosting = host; game_port = port; out = PacketPeerUDP.new()
	if out.bind(0 if host else DOOR, "0.0.0.0") != OK: return false
	if not host:
		loc = PacketPeerUDP.new()
		if loc.bind(0, "127.0.0.1") != OK: out.close(); return false
	th = Thread.new(); th.start(_host if host else _guest); return true
func stop() -> void:
	run = false
	if th: th.wait_to_finish(); th = null
	if out: out.close()
	if loc: loc.close()
	for k in links: links[k].u.close()
	links = {}
func set_hello(t: String, b: bool) -> void: mx.lock(); hello = t; busy = b; mx.unlock()
func games() -> Dictionary: mx.lock(); var d := heard.duplicate(true); mx.unlock(); return d
# Beitretender: Leitung zu diesem Gastgeber wählen. Gibt den Port zurück, mit dem sich ENet auf diesem Mac verbindet, sonst 0
func dial(ip: String) -> int:
	mx.lock(); var h = heard.get(ip); var ok: bool = h != null and h.ok and Time.get_ticks_msec() - h.t < 9000
	if ok: _tx(out, ip, h.port, (TAG + "+neu").to_utf8_buffer()); to_ip = ip; to_port = h.port; my_port = 0
	mx.unlock(); return loc.get_local_port() if ok else 0
func _tx(u: PacketPeerUDP, ip: String, port: int, b: PackedByteArray) -> void:
	if u.set_dest_address(ip, port) == OK: u.put_packet(b)
static func _is_tag(b: PackedByteArray) -> bool: return b.size() >= 9 and b.slice(0, 8).get_string_from_ascii() == TAG
func _host() -> void:
	var todo: Array = []; var next := 0; var step := 0
	while run:
		var now := Time.get_ticks_msec()
		if now >= next:
			mx.lock(); next = now + (6000 if busy else 2500); mx.unlock()
			todo = ["127.0.0.1"]
			for a in Net.local_ips().slice(0, 2): for i in range(1, 255): todo.append(a.substr(0, a.rfind(".") + 1) + str(i))
		if todo.size() and now > step:
			step = now + 4; mx.lock(); var h := hello; mx.unlock()
			for i in mini(2, todo.size()): _tx(out, todo.pop_front(), DOOR, h.to_utf8_buffer())
		while out.get_available_packet_count() > 0:
			var b := out.get_packet(); var ip := out.get_packet_ip(); var port := out.get_packet_port(); var k := "%s:%d" % [ip, port]
			if _is_tag(b):
				if b.get_string_from_utf8() == TAG + "+ja": _tx(out, ip, port, (TAG + "+gut").to_utf8_buffer())
				# Neues Einwählen: eigene Leitung, sonst mischt sich die alte, noch nicht aufgegebene Verbindung ein
				elif b.get_string_from_utf8() == TAG + "+neu" and links.has(k): links[k].u.close(); links.erase(k)
				continue
			if b.is_empty(): continue
			if not links.has(k):
				if links.size() >= 24: continue
				var u := PacketPeerUDP.new()
				if u.bind(0, "127.0.0.1") != OK: continue
				u.set_dest_address("127.0.0.1", game_port); links[k] = {"u": u, "ip": ip, "port": port, "t": now}
			links[k].t = now; links[k].u.put_packet(b)
		for k in links.keys():
			var l: Dictionary = links[k]
			while l.u.get_available_packet_count() > 0: _tx(out, l.ip, l.port, l.u.get_packet())
			if now - l.t > 90000: l.u.close(); links.erase(k)
		OS.delay_usec(1000 if links.size() else 3000)
func _guest() -> void:
	while run:
		while out.get_available_packet_count() > 0:
			var b := out.get_packet(); var ip := out.get_packet_ip(); var port := out.get_packet_port()
			if _is_tag(b):
				var t := b.get_string_from_utf8(); var q := t.split("|"); mx.lock()
				if q.size() == 3 and q[0] == TAG:
					var old: Dictionary = heard.get(ip, {}); heard[ip] = {"name": q[1].left(18), "n": int(q[2]), "t": Time.get_ticks_msec(), "port": port, "ok": old.get("ok", false) and old.get("port", 0) == port}
				elif t == TAG + "+gut" and heard.has(ip) and heard[ip].port == port: heard[ip].ok = true
				mx.unlock()
				if q.size() == 3: _tx(out, ip, port, (TAG + "+ja").to_utf8_buffer())
			elif ip == to_ip and port == to_port and my_port: _tx(loc, "127.0.0.1", my_port, b)
		while loc.get_available_packet_count() > 0:
			var b := loc.get_packet(); my_port = loc.get_packet_port()
			if to_port: _tx(out, to_ip, to_port, b)
		OS.delay_usec(1000 if to_port else 3000)
