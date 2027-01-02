class_name News
# Schlagzeilen: Jede Runde hat eine, sie ändert eine große Regel für alle. Die Regeln stehen hier, das Aussehen in news_view.gd.
# sim.gd merkt sich nur: news (Name oder ""), gold (Nummer des goldenen Wagens), jagdteam (Team mit Kopfgeld).
const LIST := {
	"hitze": {"name": "Hitzewelle", "zeile": "HITZEWELLE!", "info": "Es kommen doppelt so viele Kunden. Aber Kübel sind nach einer Minute geschmolzen.", "col": Color("ff8a2a")},
	"strom": {"name": "Stromausfall", "zeile": "STROMAUSFALL!", "info": "Die ganze Insel ist dunkel und die Minimap ist aus. Achtet auf Scheinwerfer und Musik.", "col": Color("5a7ae8")},
	"schnee": {"name": "Schneesturm", "zeile": "SCHNEESTURM!", "info": "Die Straßen sind glatt und man sieht nicht weit. Gut für Überfälle, schlecht für die Flucht.", "col": Color("7ac8f0")},
	"gold": {"name": "Goldener Eiswagen", "zeile": "GOLDENER WAGEN ENTDECKT!", "info": "Ein Ersatzwagen ist aus Gold, dort zahlen Kunden doppelt. Aber alle sehen auf der Karte, wer ihn hat.", "col": Color("ffc81e")},
	"kopf": {"name": "Kopfgeld", "zeile": "KOPFGELD AUSGESETZT!", "info": "Das Team mit den meisten Vierteln wird gejagt. Jeder Abschuss dort bringt 50 $ extra.", "col": Color("e8404a")},
}
const KUNDEN := 10          # Hitzewelle: so viele Kunden je Halt statt 5
const EILE := 0.5           # und so viel kürzer ist die Pause zwischen zwei Kunden
const SCHMELZ := 10.0       # alle so viel Sekunden verliert jeder Kübel eine Kugel
const NACHSCHUB := 20       # dafür liefern Supermärkte alle so viel Sekunden einen Kübel statt jede Minute
const KUEBEL := 0.5         # und Kübel kosten nur so viel vom normalen Preis
const GRIP := 0.38          # Schneesturm: so viel Halt haben die Reifen noch
const BREMS := 0.45
const PRAEMIE := 50
const SICHT := {"strom": 26.0, "schnee": 38.0}   # so weit sieht man noch ungefähr, für die Bots
const ZEIT := 7.0           # so lange steht die Zeitung im Bild

# wahl: "zufall", "aus" oder ein Name aus LIST. last kommt nicht noch einmal dran
static func pick(wahl: String, last: String) -> String:
	if LIST.has(wahl): return wahl
	if wahl == "aus": return ""
	var l := LIST.keys().filter(func(k): return k != last); return l[randi() % l.size()]
# Gleich nach sim.start(), nur beim Gastgeber
static func begin(s: Sim, n: String) -> void:
	s.news = n; s.jagdteam = -1; set_gold(s, -1)
	if n == "gold":
		var l: Array = s.vehs.filter(func(v): return v.kind == "truck" and v.team < 0)
		if l.size(): set_gold(s, l[s.rng.randi() % l.size()].id)
	elif n == "kopf": _hunt(s)
static func set_gold(s: Sim, id: int) -> void:
	s.gold = id
	for v in s.vehs: v.gold = v.id == id
static func sicht(s: Sim) -> float: return SICHT.get(s.news, 1e9)
static func kunden(s: Sim) -> int: return KUNDEN if s.news == "hitze" else D.CUSTOMERS
# Team, dem der goldene Wagen gerade gehört, sonst -1
static func gold_team(s: Sim) -> int: return s.vehs[s.gold].team if s.gold >= 0 and s.gold < s.vehs.size() and not s.vehs[s.gold].dead else -1

static func second(s: Sim) -> void:
	match s.news:
		"hitze":
			if int(s.time) % int(SCHMELZ) == 0: melt(s)
			if int(s.time) % NACHSCHUB == 0 and int(s.time) % 60 != 0: s.liefern()
		"kopf": _hunt(s)
# Jeder Kübel verliert eine Kugel, egal wo er steht. Nur im Supermarkt und Kühllaster bleibt Eis kalt, Signature-Eis im eigenen Wagen auch
static func melt(s: Sim) -> void:
	for v in s.vehs: v.tubs = _weniger(v.tubs)
	for L in s.lager: L.tubs = _weniger(L.tubs)
	for g in s.ground: if g.k.begins_with("tub:"): g.n -= 1
	s.ground = s.ground.filter(func(g): return g.n > 0 or not g.k.begins_with("tub:"))
	for c in s.chrs:
		if c.carry.get("k", "") == "tub": c.carry.n -= 1; if c.carry.n <= 0: c.carry = {}
	for k in s.cust:
		if k.has("tub") and not k.tub.has("sig"): k.tub.n = maxi(1, k.tub.n - 1)   # den Dieb kann man trotzdem noch fangen
static func _weniger(l: Array) -> Array:
	for t in l: t.n -= 1
	return l.filter(func(t): return t.n > 0)
# Gejagt wird, wer die meisten Viertel hat. Bei Gleichstand bleibt es beim Alten, sonst trifft es das reichste Team
static func _hunt(s: Sim) -> void:
	var l := range(D.N).filter(func(t): return not s.out[t])
	if l.is_empty(): return
	var top: int = l.map(func(t): return s.districts(t)).max(); l = l.filter(func(t): return s.districts(t) == top)
	if l.has(s.jagdteam): return
	l.sort_custom(func(a, b): return s.money[a] > s.money[b]); var neu: bool = s.jagdteam >= 0; s.jagdteam = l[0]
	if neu: s.ev(["gejagt", s.jagdteam])
static func kill(s: Sim, c: Chr, by: Chr) -> void:
	if s.news != "kopf" or by == null or c.team != s.jagdteam or by.team == c.team or by.team < 0 or by.team >= D.N or s.time < D.SAFE: return
	s.money[by.team] += PRAEMIE; s.ev(["beute", by.id, PRAEMIE, true])
