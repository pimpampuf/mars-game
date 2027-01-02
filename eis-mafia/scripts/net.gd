class_name Net
extends Node
# Mehrspieler. Der Gastgeber rechnet die Regeln, Mitspieler steuern nur ihre Figur und den Wagen, den sie lenken.
# Schnelle Bilder (Orte) gehen 30-mal je Sekunde ohne Garantie raus, alles andere als Änderungen mit Garantie.
const PORT := 24870
const FIND := 24871
var straight := PORT          # nur Tests stellen das um, damit der gerade Weg scheitert
const VERSION := "3.7"
var main = null
var s: Sim = null
var peers := {}              # Gastgeber: peer -> {name, team, chr}
var sent := {}               # zuletzt geschickter Zustand
var acc := 0.0; var slow := 0.0; var rr := 0
var target := {}             # Mitspieler: Ziel-Orte
var vtarget := {}
var udp: PacketPeerUDP = null; var beacon := 0.0
var found := {}              # ip -> {name, n, t}
var code := ""; var code_netz := ""; var code_state := ""   # Code fürs WLAN, Code fürs Internet
var upnp_t := 0.0; var trying := -1.0; var ask := 0.0; var scan := 0.0; var searching := 0.0
var upnp_thread: Thread = null; var upnp: UPNP = null
var evq: Array = []
var link: Link = null; var goal := ""; var direct := false   # umgekehrter Weg, siehe link.gd
const NO_LINK := "Keine Verbindung. Ist das Spiel beim Gastgeber noch offen, und stimmt der Code? Habt ihr beide die neueste Version? Auf beiden Macs muss Eis-Mafia ins lokale Netzwerk dürfen: Systemeinstellungen, Datenschutz & Sicherheit, Lokales Netzwerk. Klappt es trotzdem nicht, öffne du das Spiel und lass deinen Freund beitreten."
# Stockt ein Mac (Laden, WLAN kurz weg), gilt die Verbindung erst nach HALT Millisekunden als tot. ENet nimmt sonst 5 Sekunden.
# Reißt sie doch ab, wählt sich der Mitspieler bis zu AGAIN Sekunden lang selbst neu ein und bekommt seine Figur zurück
const HALT := 30000
const AGAIN := 45.0
const LOST := "Die Verbindung zum Gastgeber ist abgerissen. Tritt dem Spiel einfach noch einmal bei."
var again := 0.0; var pause_t := 0.0; var heard_t := 0; var warned := false
var key := str(randi()) + str(randi())   # daran erkennt der Gastgeber, wer zurückkommt
var was := {}                            # Gastgeber: key -> Figur, die auf ihren Spieler wartet
func online() -> bool: return multiplayer.multiplayer_peer is ENetMultiplayerPeer
func _ready() -> void:
	randomize(); key = "%d%d" % [randi(), randi()]
	multiplayer.peer_connected.connect(_patient); multiplayer.peer_disconnected.connect(_gone); multiplayer.server_disconnected.connect(_lost)
	multiplayer.connected_to_server.connect(func(): trying = -1.0; again = 0.0; _hello.rpc_id(1, main.my_name, main.my_team, VERSION + "|" + key))
	multiplayer.connection_failed.connect(func(): if trying <= 0 and again <= 0: stop(); main.fail(NO_LINK))
func _patient(id: int) -> void:
	var p: ENetPacketPeer = multiplayer.multiplayer_peer.get_peer(id) if online() else null
	if p: p.set_timeout(32, HALT, HALT)
# Verbindung weg, ohne dass der Gastgeber aufgehört hat: Spiel stehen lassen und neu einwählen
func _lost() -> void:
	stop(true); again = AGAIN; pause_t = 0.0; main.capture(false); main.menu.open("again")
func _redial(dt: float) -> void:
	again -= dt; pause_t -= dt
	if again <= 0: stop(); main.fail(LOST); return
	if trying <= 0 and pause_t <= 0:
		pause_t = 1.0; var g := again; stop(true); again = g
		if join(goal): trying = 8.0
func host() -> bool:
	_unlink(); var p := ENetMultiplayerPeer.new()
	if p.create_server(PORT, 11) != OK: return false
	link = Link.new(); link.set_hello(_here(), false)
	if not link.start(true, PORT): link = null
	p.host.compress(ENetConnection.COMPRESS_RANGE_CODER)
	multiplayer.multiplayer_peer = p; peers = {}; sent = {}; was = {}; _open_udp(); beacon = 0; code = encode(local_ip()); code_netz = ""; code_state = "heim"; upnp_t = 0.0
	if upnp_thread == null: upnp_thread = Thread.new(); upnp_thread.start(_upnp)
	return true
# Suche im WLAN: Der Gastgeber ruft jede Sekunde, Suchende fragen selbst nach. Manche Router schlucken Rundrufe,
# deshalb fragt der Suchende zusätzlich jede Adresse im eigenen Netz einzeln
func _open_udp() -> void:
	if udp: udp.close()
	udp = PacketPeerUDP.new(); udp.set_broadcast_enabled(true)
	if udp.bind(FIND, "0.0.0.0") != OK:
		udp = PacketPeerUDP.new(); udp.set_broadcast_enabled(true)
		if udp.bind(0, "0.0.0.0") != OK: udp = null
static func private_ip(a: String) -> bool: return a.begins_with("192.168.") or a.begins_with("10.") or (a.begins_with("172.") and int(a.split(".")[1]) in range(16, 32))
# Adressen im Heimnetz, die wahrscheinlichste zuerst (auf dem Mac en0, en1 …), VPN und virtuelle Karten zuletzt
static func local_ips() -> Array:
	var l: Array = []
	for i in IP.get_local_interfaces():
		var n: String = i.name; var r := 0 if n.begins_with("en") or n.begins_with("eth") or n.begins_with("wl") else 1
		for k in ["utun", "tun", "tap", "bridge", "vmnet", "docker", "veth", "ppp", "ipsec"]: if n.begins_with(k): r = 2
		for a in i.addresses: if private_ip(a): l.append([r, 0 if a.begins_with("192.168.") else 1, n, a])
	l.sort(); return l.map(func(x): return x[3])
static func local_ip() -> String:
	var l := local_ips(); return l[0] if l.size() else "127.0.0.1"
func _send(ip: String, port: int, t: String) -> void: udp.set_dest_address(ip, port); udp.put_packet(t.to_utf8_buffer())
func _shout(t: String) -> void:
	_send("255.255.255.255", FIND, t); _send("127.0.0.1", FIND, t)
	for a in local_ips(): _send(a.substr(0, a.rfind(".")) + ".255", FIND, t)
func _here() -> String: return "EISMAFIA|%s|%d" % [main.my_name.replace("|", " "), peers.size() + 1]
func _upnp() -> void:
	# fragt nur den eigenen Router, ob er das Spiel nach außen freigibt
	var u := UPNP.new(); var ok := u.discover(2500, 2, "InternetGatewayDevice") == UPNP.UPNP_RESULT_SUCCESS and u.get_gateway() and u.get_gateway().is_valid_gateway()
	var ip := ""
	if ok and u.add_port_mapping(PORT, PORT, "Eis-Mafia", "UDP", 0) == UPNP.UPNP_RESULT_SUCCESS: ip = u.query_external_address()
	_upnp_done.call_deferred(u, ip)
func _upnp_done(u: UPNP, ip: String) -> void:
	if upnp_thread: upnp_thread.wait_to_finish(); upnp_thread = null
	if not online():
		if ip != "": u.delete_port_mapping(PORT, "UDP")
	elif ip.is_valid_ip_address() and not ip.begins_with("10.") and not ip.begins_with("192.168.") and not ip.begins_with("100."): upnp = u; code_netz = encode(ip); code_state = "netz"
	else: code_state = "nurheim"
const ABC := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
static func encode(ip: String) -> String:
	var n := 0; for p in ip.split("."): n = n * 256 + int(p)
	var o := ""; var c := 7
	for i in 7: o = ABC[(n >> (5 * i)) & 31] + o; c = (c * 7 + ((n >> (5 * i)) & 31)) & 31
	return o.substr(0, 4) + "-" + o.substr(4) + ABC[c]
static func decode(t: String) -> String:
	t = t.strip_edges().to_upper()
	if t.is_valid_ip_address(): return t
	t = t.replace("-", "").replace(" ", "").replace("0", "O").replace("1", "I"); if t.length() != 8: return ""
	var n := 0; var c := 7
	for i in 7: var k := ABC.find(t[i]); if k < 0: return ""
	for i in 7: n = n * 32 + ABC.find(t[i])
	for i in 7: c = (c * 7 + ((n >> (5 * i)) & 31)) & 31
	if ABC[c] != t[7]: return ""
	return "%d.%d.%d.%d" % [(n >> 24) & 255, (n >> 16) & 255, (n >> 8) & 255, n & 255]
# Erst der gerade Weg. Lässt der Mac des Gastgebers nichts herein, geht es nach kurzer Zeit über seine eigene Leitung weiter
func join(ip: String) -> bool:
	if link == null: _door()
	goal = ip; direct = true; if not _connect(ip, straight): return false
	trying = 12.0; return true
func _connect(ip: String, port: int) -> bool:
	if online(): multiplayer.multiplayer_peer.close()
	var p := ENetMultiplayerPeer.new()
	if p.create_client(ip, port) != OK: return false
	p.host.compress(ENetConnection.COMPRESS_RANGE_CODER); multiplayer.multiplayer_peer = p; return true
func _door() -> void:
	link = Link.new(); if not link.start(false, PORT): link = null
func _unlink() -> void:
	if link: link.stop(); link = null
func stop(keep := false) -> void:
	trying = -1.0; again = 0.0; _bye(); if not keep: _unlink()
	if upnp: upnp.delete_port_mapping(PORT, "UDP"); upnp = null
	if online(): multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new(); s = null; peers = {}; target = {}; vtarget = {}; if udp: udp.close(); udp = null
# Wer als Gastgeber aufhört, sagt es den anderen. Kurz warten, bis die Nachricht auch über den umgekehrten Weg draußen ist
func _bye() -> void:
	if online() and multiplayer.is_server() and peers.size(): _zu.rpc(); multiplayer.multiplayer_peer.host.flush(); OS.delay_msec(80)
func listen() -> void:
	found = {}; ask = 0; scan = 0; searching = 0; _open_udp(); _unlink(); _door()
func _process(dt: float) -> void:
	if again > 0: _redial(dt)
	if s and online() and not multiplayer.is_server():
		var stumm := Time.get_ticks_msec() - heard_t > 3000
		if stumm and not warned: main.hud.toast("Die Verbindung stockt. Gleich geht es weiter …", Color("ffd23c"))
		warned = stumm
	if trying > 0:
		trying -= dt
		if trying <= 0:
			if again <= 0: stop(); main.fail(NO_LINK)
			return
		if direct and trying < (6.5 if again > 0 else 10.5) and link:
			var port := link.dial(goal)
			if port: direct = false; _connect("127.0.0.1", port)
	if code_state == "heim":
		upnp_t += dt
		if upnp_t > 12: code_state = "nurheim"   # manche Router antworten nie
	if udp == null: return
	if online():
		if multiplayer.is_server():
			beacon -= dt
			if beacon <= 0: beacon = 1.0; _shout(_here()); if link: link.set_hello(_here(), s != null)
			while udp and udp.get_available_packet_count() > 0:
				if udp.get_packet().get_string_from_utf8() == "EISMAFIA?": _send(udp.get_packet_ip(), udp.get_packet_port(), _here())
	else:
		# nur fragen, solange jemand auf „Beitreten“ steht
		if main.menu.visible and main.menu.page == "join":
			ask -= dt; scan -= dt; searching += dt
			if ask <= 0: ask = 1.5; _shout("EISMAFIA?")
			if scan <= 0:
				scan = 6.0
				for a in local_ips().slice(0, 2): for i in range(1, 255): _send(a.substr(0, a.rfind(".") + 1) + str(i), FIND, "EISMAFIA?")
		while udp.get_available_packet_count() > 0:
			var q := udp.get_packet().get_string_from_utf8().split("|")
			if q.size() == 3 and q[0] == "EISMAFIA": found[udp.get_packet_ip()] = {"name": q[1].left(18), "n": int(q[2]), "t": Time.get_ticks_msec()}
		if link:
			var h := link.games()
			for ip in h: if Time.get_ticks_msec() - h[ip].t < 7000: found[ip] = {"name": h[ip].name, "n": h[ip].n, "t": maxi(h[ip].t + 3000, found[ip].t if found.has(ip) else 0)}
		for k in found.keys(): if Time.get_ticks_msec() - found[k].t > 4000: found.erase(k)
func _exit_tree() -> void:
	_bye(); _unlink()
	if upnp: upnp.delete_port_mapping(PORT, "UDP")
	if upnp_thread and not upnp_thread.is_alive(): upnp_thread.wait_to_finish()

# ---- Anmelden
@rpc("any_peer", "reliable") func _hello(nm: String, team: int, ver: String) -> void:
	var id := multiplayer.get_remote_sender_id()
	var k := ver.get_slice("|", 1) if "|" in ver else ""
	if ver.get_slice("|", 0) != VERSION: _no.rpc_id(id, "Ihr habt verschiedene Versionen. Ladet beide die neueste."); return
	# Kommt jemand zurück, bevor seine alte Verbindung als tot gilt: alte weg, Platz frei
	for o in peers.keys():
		if k != "" and peers[o].key == k: _gone(o, true); var p: ENetPacketPeer = multiplayer.multiplayer_peer.get_peer(o); if p: p.reset()
	nm = nm.strip_edges().left(16); team = clampi(team, 0, D.N - 1); peers[id] = {"name": nm if nm != "" else "Gast", "team": team, "chr": -1, "key": k}
	if s: _seat(id); main.hud.toast(("%s ist wieder da!" if was.erase(k) else "%s ist dabei!") % peers[id].name, Color("8aff6a"))
	else: lobby()
# Heißt so, damit es alphabetisch hinten steht: Sonst verschieben sich die Nummern, und ältere Fassungen verstehen „verschiedene Versionen“ nicht mehr
@rpc("authority", "reliable") func _zu() -> void: stop(); main.fail("Der Gastgeber hat das Spiel beendet.")
@rpc("authority", "reliable") func _no(why: String) -> void: stop(); main.fail(why)
func lobby() -> void:
	var l: Array = [[main.my_name, main.my_team]]; for k in peers: l.append([peers[k].name, peers[k].team])
	main.lobby_list(l); _lobby.rpc(l)
@rpc("authority", "reliable") func _lobby(l: Array) -> void: main.lobby_list(l)
func _seat(id: int) -> void:
	var q: Dictionary = peers[id]; var best: Chr = null
	for c in s.chrs: if c.peer == id: best = c
	if best == null and was.has(q.key) and s.chrs[was[q.key]].peer == 0 and s.chrs[was[q.key]].team == q.team and not s.out[q.team]: best = s.chrs[was[q.key]]
	if best == null and not s.fill and not s.out[q.team]:
		# Team ohne Bots: Wer später kommt, bekommt einen eigenen neuen Platz
		var l: Array = s.chrs.filter(func(c): return c.team == q.team)
		if l.size() < D.size and l.all(func(c): return c.peer != 0): best = s.add_chr(q.team, l.size()); best.pos = s.city.lager[q.team].door; s.ev(["chr+", best.id])
	for t in range(D.N).map(func(i): return (q.team + i) % D.N) if best == null else []:
		if s.out[t]: continue
		for c in s.chrs: if c.team == t and c.peer == 0 and (best == null or (c.alive and not best.alive)): best = c
		if best: break
	if best == null: _no.rpc_id(id, "Es ist gerade kein Platz frei."); return
	best.peer = id; best.name = q.name; best.act = {}; best.mv = Vector3.ZERO; best.fire = false; q.chr = best.id
	if best.veh >= 0: s.vehs[best.veh].driver_peer = id if best.seat == 0 else s.vehs[best.veh].driver_peer
	_start.rpc_id(id, s.skill, best.id, best.pos, state(), s.time)
func lobby_players() -> Array: return peers.keys().map(func(k): return {"peer": k, "name": peers[k].name, "team": peers[k].team})
func begin(sim: Sim) -> void: s = sim; was = {}; sent = state(); for id in peers: _seat(id)
@rpc("authority", "reliable") func _start(skill: int, me: int, pos: Vector3, st: Dictionary, tm: float) -> void:
	target = {}; vtarget = {}; heard_t = Time.get_ticks_msec() + 5000; main.start_client(skill, me, pos, st, tm)
func _gone(id: int, still := false) -> void:
	if not multiplayer.is_server() or not peers.has(id): return
	var q: Dictionary = peers[id]; peers.erase(id)
	if s and q.chr >= 0:
		if q.key != "": was[q.key] = q.chr
		var c: Chr = s.chrs[q.chr]; c.peer = 0; c.name = D.NAMES[c.team][c.slot]; c.mv = Vector3.ZERO; c.fire = false; c.aim = false; c.act = {}; c.thr = 0; c.steer = 0; c.hb = false; c.nitro = false
		if c.veh >= 0 and c.seat == 0: s.vehs[c.veh].driver_peer = 0
		if not still: main.hud.toast("%s ist weg. Ein Bot übernimmt." % q.name, Color("ffd23c"))
	elif s == null: lobby()

# ---- Zustand
func cst(c: Chr) -> Array: return [c.peer, c.name, c.team, c.slot, ceilf(c.hp), c.alive, c.weapon, c.mag, c.res.duplicate(), c.bombs, c.items.duplicate(), c.carry.duplicate(), {} if c.act.is_empty() else {"k": c.act.k, "a": c.act.a, "d": c.act.d}, c.boost.keys(), c.held_by, c.in_veh, c.veh, c.seat, c.kills, c.deaths, c.revives, c.served, c.hit_t > 8, c.guest, c.mark, c.held, c.dv]
func vst(v: Veh) -> Array: return [v.kind, v.team, v.look, ceilf(v.hp), v.maxhp, v.dead, v.seats.duplicate(), v.parts.map(func(p): return [p.t, p.s]), v.tubs.map(func(t): return [t.f, t.n]), v.sig, v.waffles, v.cups, v.spr, v.arms.duplicate(true), v.corpses.duplicate(), {} if v.sell.is_empty() else {"left": v.sell.left, "stop": v.sell.stop}, v.freeze > 0, v.driver_peer, v.door > s.time]
func state() -> Dictionary:
	var o := {"g": s.ground.map(func(g): return [g.id, g.k, g.n, g.pos]), "loot": s.loot.duplicate(), "money": s.money.duplicate(), "owner": s.owner.duplicate(), "pop": s.pop.map(func(p): return p.map(func(x): return roundf(x))), "out": s.out.duplicate(), "dealer": s.dealer.duplicate(true), "safe": s.safe_sig.duplicate(), "wipe": s.wipe.duplicate(), "vorrat": s.vorrat.duplicate(), "perks": [s.perks.duplicate(true), s.perk_n.duplicate()], "misc": [s.police, s.winner, s.votes.duplicate(), s.dev, s.still, s.jagd, s.news, s.gold, s.jagdteam], "stops": s.stops.map(func(q): return q.p), "spot": s.spotted.keys(), "tips": s.tips.duplicate(true), "att": s.attack.duplicate(true), "cu": s.cust.map(func(k): return [k.id, k.want, k.look, k.veh, k.odd, k.wants.duplicate()])}
	for t in D.N: var L: Dictionary = s.lager[t]; o["l%d" % t] = [L.tubs.duplicate(true), L.open, L.by, L.taken, L.trap, L.cd, L.rest, L.since]
	for c in s.chrs: o["c%d" % c.id] = cst(c)
	for v in s.vehs: o["v%d" % v.id] = vst(v)
	return o
func apply(o: Dictionary) -> void:
	var ks := o.keys(); ks.sort()
	for i in range(s.vehs.size(), 120): if o.has("v%d" % i): _apv(i, o["v%d" % i])
	for i in range(s.chrs.size(), 120): if o.has("c%d" % i): _apc(i, o["c%d" % i])
	for k in ks:
		var a = o[k]
		match k:
			"g": s.ground = a.map(func(g): return {"id": g[0], "k": g[1], "n": g[2], "pos": g[3]})
			"loot": s.loot = a
			"money": s.money = a
			"owner": s.owner = a
			"pop": s.pop = a
			"out": s.out = a
			"dealer": s.dealer = a
			"safe": s.safe_sig = a
			"wipe": s.wipe = a
			"vorrat": s.vorrat = a
			"perks": s.perks = a[0]; s.perk_n = a[1]
			"misc": s.police = a[0]; s.winner = a[1]; s.votes = a[2]; s.dev = a[3]; s.still = a[4]; s.jagd = a[5]; s.news = a[6]; s.jagdteam = a[8]; if s.gold != a[7]: News.set_gold(s, a[7])
			"stops": s.stops = a.map(func(p): return {"p": p, "until": 1e9})
			"spot": s.spotted = {}; for i in a: s.spotted[i] = 1e9
			"att": s.attack = a
			"tips": s.tips = a
			"cu":
				var old := {}; for q in s.cust: old[q.id] = q
				s.cust = a.map(func(q): return _want(old[q[0]], q) if old.has(q[0]) else {"wants": q[5], "odd": q[4], "id": q[0], "want": q[1], "look": q[2], "veh": q[3], "p": s.vehs[q[3]].pos + Vector3(14, 0, 0), "st": 0, "t": 0.0, "y": 0.0, "q": -1, "new": true})
			_:
				if k[0] == "c": _apc(int(k.substr(1)), a)
				elif k[0] == "v": _apv(int(k.substr(1)), a)
				elif k[0] == "l":
					var L: Dictionary = s.lager[int(k.substr(1))]; if L.open != a[1]: s.city.set_gate(int(k.substr(1)), a[1])
					L.tubs = a[0]; L.open = a[1]; L.by = a[2]; L.taken = a[3]; L.trap = a[4]; L.cd = a[5]; L.rest = a[6]; L.since = a[7]
func _want(k: Dictionary, q: Array) -> Dictionary: k.want = q[1]; k.odd = q[4]; k.wants = q[5]; return k
func _apc(i: int, a: Array) -> void:
	while s.chrs.size() <= i: var n := Chr.new(); n.id = s.chrs.size(); n.team = a[2]; s.chrs.append(n)
	var c: Chr = s.chrs[i]; c.peer = a[0]; c.name = a[1]; c.team = a[2]; c.slot = a[3]; c.hp = a[4]; c.alive = a[5]; c.weapon = a[6]; c.mag = a[7]; c.res = a[8]; c.bombs = a[9]; c.items = a[10]; c.carry = a[11]
	if a[12].is_empty(): c.act = {}
	elif c.act.get("k", "") != a[12].k: c.act = a[12]; c.act.t = 0.0
	c.boost = {}; for k in a[13]: c.boost[k] = 9.0
	c.held_by = a[14]; c.in_veh = a[15]; if c.veh != a[16]: c.roof = -1; c.climb = 0
	c.veh = a[16]; c.seat = a[17]; c.kills = a[18]; c.deaths = a[19]; c.revives = a[20]; c.served = a[21]; c.hit_t = 9.0 if a[22] else 0.0; c.guest = a[23]; c.mark = a[24]; c.held = a[25]; c.dv = a[26]
func _apv(i: int, a: Array) -> void:
	while s.vehs.size() <= i: s._veh(a[0], a[1], Vector3.ZERO, 0.0)
	var v: Veh = s.vehs[i]; v.team = a[1]; v.look = a[2]; v.hp = a[3]; v.maxhp = a[4]; v.dead = a[5]; v.seats = a[6]; v.parts = a[7].map(func(p): return {"t": p[0], "s": p[1], "hp": 1.0}); v.tubs = a[8].map(func(t): return {"f": t[0], "n": t[1]}); v.sig = a[9]; v.waffles = a[10]; v.cups = a[11]; v.spr = a[12]; v.arms = a[13]; v.corpses = a[14]; v.sell = a[15]; v.freeze = 1.0 if a[16] else 0.0; v.door = 1e9 if a[18] else 0.0
	if v.driver_peer != a[17]: v.driver_peer = a[17]; if vtarget.has(i) and a[17] == s.my_peer: vtarget.erase(i)

# ---- Takt: nach jedem Schritt der Spielwelt
func tick(dt: float, evs: Array) -> void:
	if s == null or not online(): return
	acc += dt; slow += dt
	if multiplayer.is_server():
		if peers.is_empty(): sent = {}; return
		if evs.size() or slow > 0.1:
			slow = 0; var o := state(); var df := {}
			for k in o: if not sent.has(k) or hash(sent[k]) != hash(o[k]): df[k] = o[k]
			sent = o
			if df.size() or evs.size():
				for id in peers: if peers[id].chr >= 0: _bundle.rpc_id(id, df, evs)
		if acc > 0.033: acc = 0; var b := _fast(); for id in peers: if peers[id].chr >= 0: _snap.rpc_id(id, b)
	elif acc > 0.033 and main.me:
		acc = 0; var b := StreamPeerBuffer.new(); _pc(b, main.me); var c: Chr = main.me; var drv: bool = c.veh >= 0 and c.seat == 0; b.put_u8(1 if drv else 0); if drv: _pv(b, s.vehs[c.veh])
		_up.rpc_id(1, b.data_array)
@rpc("authority", "reliable") func _bundle(df: Dictionary, evs: Array) -> void: if s: apply(df); evq.append_array(evs)
@rpc("any_peer", "reliable") func _cmd(a: Array) -> void:
	var q = peers.get(multiplayer.get_remote_sender_id())
	if q == null or s == null or q.chr < 0 or a.is_empty(): return
	var c: Chr = s.chrs[q.chr]
	if a[0] == "fire" and c.cool < 0.07: c.cool = 0
	s.command(c, a)
func cmd(a: Array) -> void: if online(): _cmd.rpc_id(1, a)
func _v3(b: StreamPeerBuffer, p: Vector3) -> void: for i in 3: b.put_16(clampi(int(roundf(p[i] * 100)), -32000, 32000))
func _g3(b: StreamPeerBuffer) -> Vector3: var x := b.get_16(); var y := b.get_16(); var z := b.get_16(); return Vector3(x, y, z) / 100.0
func _pc(b: StreamPeerBuffer, c: Chr) -> void:
	b.put_u8(c.id); b.put_u8((1 if c.grounded else 0) | (2 if c.aim else 0) | (4 if c.roll > 0 else 0) | (8 if c.climb > 0 else 0) | (16 if c.sprint else 0) | (32 if c.duck else 0)); _v3(b, c.pos); _v3(b, c.vel); b.put_16(int(wrapf(c.yaw, -PI, PI) * 10000)); b.put_16(int(c.pitch * 10000)); b.put_8(c.roof); if c.roof >= 0: _v3(b, c.lp)
func _gc(b: StreamPeerBuffer) -> Dictionary:
	var o := {"id": b.get_u8(), "f": b.get_u8(), "p": _g3(b), "v": _g3(b), "y": b.get_16() / 10000.0, "pi": b.get_16() / 10000.0, "r": b.get_8(), "lp": Vector3.ZERO}; if o.r >= 0: o.lp = _g3(b)
	return o
func _pv(b: StreamPeerBuffer, v: Veh) -> void: b.put_u8(v.id); _v3(b, v.pos); b.put_16(int(wrapf(v.yaw, -PI, PI) * 10000)); b.put_16(int(v.vel.x * 100)); b.put_16(int(v.vel.y * 100)); b.put_8(int(v.st * 100)); b.put_u8((1 if v.boosting else 0) | (2 if v.drift > 3 else 0)); b.put_u8(int(clampf(v.nitro * 25, 0, 255)))
func _gv(b: StreamPeerBuffer) -> Dictionary: return {"id": b.get_u8(), "p": _g3(b), "y": b.get_16() / 10000.0, "vx": b.get_16() / 100.0, "vy": b.get_16() / 100.0, "st": b.get_8() / 100.0, "f": b.get_u8(), "n": b.get_u8() / 25.0}
func _fast() -> PackedByteArray:
	var b := StreamPeerBuffer.new(); b.put_float(s.time); var cs: Array = s.chrs.filter(func(c): return c.veh < 0 or c.seat == 2); b.put_u8(cs.size()); for c in cs: _pc(b, c)
	rr = (rr + 1) % s.vehs.size(); var vs: Array = s.vehs.filter(func(v): return v.id == rr or v.seats[0] >= 0 or v.vel.length() > 0.05); b.put_u8(vs.size()); for v in vs: _pv(b, v)
	b.put_u8(mini(255, s.cust.size())); for k in s.cust: b.put_32(k.id); b.put_16(int(k.p.x * 100)); b.put_16(int(k.p.z * 100)); b.put_8(int(wrapf(k.y, -PI, PI) * 40)); b.put_u8(k.st)
	return b.data_array
@rpc("authority", "unreliable_ordered") func _snap(d: PackedByteArray) -> void:
	if s == null: return
	heard_t = Time.get_ticks_msec()
	var b := StreamPeerBuffer.new(); b.data_array = d; s.time = lerpf(s.time, b.get_float(), 1.0 if absf(s.time) < 0.1 else 0.5)
	for i in b.get_u8(): var o := _gc(b); if o.id < s.chrs.size() and s.chrs[o.id] != main.me: target[o.id] = o
	for i in b.get_u8(): var o := _gv(b); if o.id < s.vehs.size() and s.vehs[o.id].driver_peer != s.my_peer: vtarget[o.id] = o
	var by := {}; for k in s.cust: by[k.id] = k
	for i in b.get_u8():
		var id := b.get_32(); var x := b.get_16() / 100.0; var z := b.get_16() / 100.0; var y := b.get_8() / 40.0; var st := b.get_u8()
		if by.has(id): var k: Dictionary = by[id]; k.p = Vector3(x, 0, z); k.y = y; if k.st != st: k.st = st; k.t = 0.0
@rpc("any_peer", "unreliable_ordered") func _up(d: PackedByteArray) -> void:
	var id := multiplayer.get_remote_sender_id(); var q = peers.get(id); if q == null or s == null or q.chr < 0: return
	var b := StreamPeerBuffer.new(); b.data_array = d; var o := _gc(b); if o.id != q.chr: return
	target[o.id] = o
	if b.get_u8(): var w := _gv(b); if w.id < s.vehs.size() and s.vehs[w.id].driver_peer == id: vtarget[w.id] = w
# vor jedem Schritt: ferne Figuren und Wagen weich an ihr Ziel ziehen
func follow(dt: float) -> void:
	if s == null: return
	for id in target:
		if id >= s.chrs.size(): continue
		var c: Chr = s.chrs[id]; var o: Dictionary = target[id]
		if s.owns_chr(c): continue
		c.yaw = lerp_angle(c.yaw, o.y, 0.45); c.pitch = lerpf(c.pitch, o.pi, 0.45); c.aim = o.f & 2; c.sprint = o.f & 16; c.duck = o.f & 32
		if c.veh >= 0 or not c.alive and s.host: continue
		if s.host and c.has_meta("hold") and c.get_meta("hold") > s.time: continue
		o.p += o.v * dt; c.grounded = o.f & 1; c.roll = 0.3 if o.f & 4 else 0.0; c.climb = 0.2 if o.f & 8 else 0.0; c.vel = o.v
		if o.r >= 0 and o.r < s.vehs.size(): c.lp = c.lp.lerp(o.lp, 0.4) if c.roof == o.r else o.lp; c.roof = o.r; c.pos = s.vehs[c.roof].to_world(c.lp)
		else: c.roof = -1; c.pos = o.p if c.pos.distance_squared_to(o.p) > 25 else c.pos.lerp(o.p, 0.3)
	for id in vtarget:
		if id >= s.vehs.size(): continue
		var v: Veh = s.vehs[id]; var o: Dictionary = vtarget[id]
		if s.owns_veh(v): continue
		o.p += Vector3(o.vx, 0, o.vy) * dt; v.pos = o.p if v.pos.distance_squared_to(o.p) > 64 else v.pos.lerp(o.p, 0.25); v.yaw = lerp_angle(v.yaw, o.y, 0.3); v.vel = Vector2(o.vx, o.vy); v.st = o.st; v.boosting = o.f & 1; v.drift = 5.0 if o.f & 2 else 0.0; v.nitro = o.n
	if not s.host:
		for c in s.chrs: if not c.act.is_empty(): c.act.t = minf(c.act.d, c.act.t + dt)
		for k in s.cust: k.t += dt
