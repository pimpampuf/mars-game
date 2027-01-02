class_name D
# Alle Zahlen und Namen des Spiels an einem Ort. Hier wird ausbalanciert.
const N := 8                # Familien
const POL := 8              # die Polizei zählt als Team danach
static var size := 3        # Leute je Familie
const FAMS := ["chili", "ink", "cheese", "atom", "gold", "uni", "mint", "soap"]
const TEAM := ["Die Scharfen", "Tiefsee-Bande", "Käsebarone", "Die Strahlenden", "Die Goldjungs", "Die Einhörner", "Die Heringe", "Die Saubermänner", "Polizei"]
const SIG := ["Chili-Lava", "Tintenfisch-Tinte", "Stinkekäse", "Atom-Waldmeister", "Goldstaub-Trüffel", "Einhorn-Kotze", "Zahnpasta-Hering", "Waschpulver-Blaubeere"]
const COL := [Color("f0431f"), Color("6a45c8"), Color("f2c21a"), Color("35b84a"), Color("8a5230"), Color("ff6fbe"), Color("22c3c0"), Color("2f7df2"), Color("3b4256")]
const COLD := [Color("7d150f"), Color("1c1236"), Color("8a5c0c"), Color("123d22"), Color("2e1a10"), Color("8a1f6c"), Color("0b4a52"), Color("10265c"), Color("14182a")]
const NORMAL := ["vanille", "schoko", "erdbeere", "zitrone"]
const FLAV := {"vanille": "Vanille", "schoko": "Schoko", "erdbeere": "Erdbeere", "zitrone": "Zitrone", "chili": "Chili-Lava", "ink": "Tinte", "cheese": "Stinkekäse", "atom": "Waldmeister", "gold": "Trüffel", "uni": "Einhorn", "mint": "Hering", "soap": "Waschpulver"}
const FCOL := {"vanille": Color("fff0c0"), "schoko": Color("7a4326"), "erdbeere": Color("ff7fa8"), "zitrone": Color("fff04a"), "chili": Color("ff4a10"), "ink": Color("4a2a90"), "cheese": Color("f0b800"), "atom": Color("6dff1e"), "gold": Color("a8703a"), "uni": Color("ff8fd0"), "mint": Color("5ff0e4"), "soap": Color("5a9cff")}
const DIST := ["Jahrmarkt", "Altstadt", "Hafen", "Stadtpark", "Marktplatz", "Strand", "Villen", "Bahnhof", "Industrie"]
const DSTART := [0, 4, 1, 5, -1, 6, 2, 7, 3]
const DLIKE := ["erdbeere", "schoko", "zitrone", "erdbeere", "vanille", "zitrone", "schoko", "vanille", "schoko"]
const HOME := [0, 2, 6, 8, 1, 3, 5, 7]
const NAMES := [["Tony Peperoni", "Carla Chili", "Enzo Inferno"], ["Kalle Krake", "Tinta Tentakel", "Käpt'n Kalmar"], ["Baron Brie", "Greta Gouda", "Leo Limburger"], ["Dr. Glüh", "Uta Uran", "Wally Wald"], ["Don Trüffel", "Goldie Karat", "Barren-Bernd"], ["Glitzer-Gitte", "Horst Horn", "Ronny Regenbogen"], ["Hein Hering", "Molly Minze", "Käpt'n Karies"], ["Wanda Wasch", "Schorsch Schaum", "Bubi Blubber"]]

# ---- Regeln
const SAFE := 30.0          # so lange ist das Startviertel sicher
const LEUTE_AB := 180.0     # ab hier kommen Killer und Team-Spione
const CUSTOMERS := 5
const STOP_COOLDOWN := 150.0
const STOP_RADIUS := 34.0
const POP_OK := 9.0         # etwas über 2 volle Halte mit 5 Kunden für ein freies Viertel, rund 4 bis 5 für ein volles fremdes
const POP_SPR := 12.0
const POP_BAD := -17.0
const POP_AWAY := -9.0       # Kunden wegschicken: etwas weniger als eine falsche Bestellung
const AWAY_WAIT := 8.0      # so lange kommt danach niemand ans Fenster
const TIP := 8              # Trinkgeld, wenn das Eis schnell kommt (voll bis TIP_FULL Sekunden, danach immer weniger bis TIP_END)
const TIP_FULL := 5.0
const TIP_END := 14.0
const PATIENCE := 26.0
# Verrückte Kunden: Anteil und was sie anders machen
# "vis": sieht besonders aus und trägt seinen Namen. Alle anderen erkennt man erst hinterher
const ODD_N := [1, 2]       # so viele verrückte Kunden kommen je Halt, jede Anzahl gleich oft
const ODDS := {
	"promi": {"w": 9.0, "name": "Promi", "vis": true, "pay": 3.0, "bad": 2.0},
	"fress": {"w": 12.0, "name": "Vielfraß", "vis": true, "min": 2, "max": 3},
	"eilig": {"w": 12.0, "name": "Hat es eilig", "vis": true, "wait": 4.0, "tip": 4.0},
	"wankel": {"w": 12.0, "change": 3.0, "twice": 0.2, "old": 0.5}, "wankel2": {},
	"spion": {"w": 2.0, "after": 3.0, "dur": 45.0},   # verrät einem zufälligen Gegnerteam so lange den Wagen
	"dieb": {"w": 8.0, "speed": 6.6, "dur": 18.0, "look": 1.2, "grab": 1.0, "sig": 0.03}, "dieb2": {}, # Sprinten schafft 9 m/s
	"kontrolle": {"w": 7.0, "wait": 15.0, "pop": 14.0, "bad": -45.0, "spr": -35.0},   # Beliebtheit: wenn alles stimmt, bei einem Fehler, ohne gewünschte Streusel
	"oma": {"w": 11.0, "name": "Oma", "vis": true, "wait": 45.0, "count": 7.0, "tip": 0.0, "near": 60.0, "sp": 0.6}, "oma2": {"wait": 1e9, "vis": true, "name": "Oma"},
	"influ": {"w": 9.0, "name": "Influencer", "vis": true, "pay": 0.0, "good": 2.0, "bad": -51.0, "away": 3.0},   # zahlt nichts, wirbt aber,
	"suff": {"w": 11.0, "name": "Betrunken", "vis": true, "tips": [30, 60, 0.03], "sleep": 0.4, "after": 3.0, "lamp": 22.0},
	"suff2": {"name": "Eingeschlafen", "vis": true, "wait": 25.0},
	"falsch": {"w": 4.0, "after": 5.0, "stay": 30.0}, "falsch2": {},                          # so lange nach dem Bezahlen fällt das Falschgeld auf
	"killer": {"w": 1.0, "leute": true}, "team": {"w": 2.0, "leute": true}}
# w: Anteil an den verrückten Kunden in Prozent, 2 heißt rund einer in 30 Halten. leute: nur bei Wagen mit echten Spielern und erst nach der Schonzeit
const ODD_PICK := ["promi", "fress", "eilig", "wankel", "spion", "dieb", "kontrolle", "oma", "influ", "suff", "falsch", "killer", "team"]
const GAST := 20            # Teamnummer der Gäste: GAST + Familie
const KILLER := 99
const CUST_HP := 40.0
const POP_KILL := -40.0     # einen harmlosen Kunden getötet
const SPY := {"hp": 70.0, "leave": 60.0, "away": 80.0, "min": 12.0, "max": 60.0, "veh": 0.5, "stay": 45.0, "reward": 40}   # leave: so lange läuft er mit dem Eis höchstens weg, away: ab hier ist er entkommen, aber frühestens nach min Sekunden. veh: Schaden der Handlanger an Wagen
# Killer: draw = Sekunden nach dem Eis bis er zieht, err = Zielfehler in Grad, rate = Sekunden zwischen zwei Schüssen, item = eins davon lässt er fallen. ODDS.killer.w 1 heißt rund einer in 60 bis 70 Halten
const KILL := {"hp": 100.0, "time": 25.0, "draw": 0.5, "err": 1.6, "rate": 0.42, "reward": 100, "item": ["medkit", "pills", "defi", "repair", "pick"]}
static func mates(a: int, b: int) -> bool: return a == b or (absi(a - b) == GAST and a != KILLER and b != KILLER)
static func col(t: int) -> Color: return COL[t - GAST] if t >= GAST and t < GAST + N else COL[t] if t >= 0 and t <= POL else Color("2a2030")
const POP_FLOOR := 50.0
const POP_FALL := [0.02, 0.03]   # so viel sinkt sie je Sekunde: im eigenen Viertel, im fremden oder freien (dort erst nach 2 Minuten ohne Angriff)
const SIG_BACK := 120.0
const REGEN_WAIT := 20.0
const REVIVE := 8.0
const REVIVE_PERK := 6.0
const REVIVE_DEFI := 3.0
const REVIVE_HP := 25.0
const POLICE_VOTE := 1800.0
const POLICE_AUTO := 2400.0
# Vorräte: reichen für rund 3 Halte, dann muss man einkaufen. Je Kugel und Waffel kostet es so viel wie vorher
const TUB_N := 6            # Kugeln je Kübel
const BASE_START := 8       # Waffeln und Becher am Anfang, je
const BASE_PACK := 10       # so viele sind in einer Packung
const BASE_MAX := 20        # mehr passen nicht in den Wagen, je
const COOL_PRICE := 25      # Kübel am Kühllaster, billiger als im Supermarkt
const LOW := 3              # ab hier Warnung
const POCKETS := 4
const STACK := {"pills": 5}  # so viele passen in eine Tasche, sonst 1
const PRICE_ICE := 12
const INCOME := 4.0         # Geld je Viertel alle 10 Sekunden bei voller Beliebtheit, bei halber die Hälfte
const KILL_CUT := 0.10      # Abschuss: so viel vom Geld des Gegnerteams wird geklaut
const BOOM_CUT := 0.25      # dasselbe für einen gesprengten Wagen
const PART_UP := 1.2        # jedes Teil am Wagen macht das nächste um so viel teurer
const MARKT_TUBS := 3       # so viele Kübel hat ein Supermarkt höchstens
const MARKT_T := 60.0       # alle so viel Sekunden kommt einer dazu
const HUNGER := 0.1         # je Team, das raus ist: so viel mehr Geld und Beliebtheit je Kunde
const LOUD_N := 4           # ab so wenig Teams hört man die Verkaufsmusik doppelt so weit
const ERBE := 50.0          # so beliebt sind die Angreifer danach im verlorenen Viertel
const JAGD := 90.0          # ab hier steht der Kühllaster auf dem Marktplatz und lässt sich überfallen
const JAGD_STAY := 60.0
# Für jedes eroberte Viertel (nicht das eigene Startviertel) sucht sich das Team einen davon aus, jeden nur einmal
const PERKS := {
	"kampf": {"name": "Kampf", "info": "20 % schneller nachladen", "k": 0.8},
	"wagen": {"name": "Wagen", "info": "15 % mehr Leben für den Wagen", "k": 1.15},
	"team": {"name": "Team", "info": "Wiederbeleben in 6 statt 8 Sekunden"},
}

# ---- Waffen. truck = Faktor gegen Wagen
const WEAPONS := {
	"pistol": {"name": "Streuselpistole", "dmg": 15.0, "rate": 0.24, "mag": 10, "reload": 1.2, "spread": 1.2, "range": 60.0, "fall": 25.0, "truck": 0.5, "auto": false, "two": false},
	"shotgun": {"name": "Waffel-Schrotflinte", "dmg": 9.0, "pellets": 8, "rate": 0.45, "mag": 2, "reload": 1.9, "spread": 5.0, "range": 22.0, "fall": 8.0, "truck": 0.6, "auto": false, "two": true},
	"smg": {"name": "Softeis-MP", "dmg": 9.5, "rate": 0.085, "mag": 32, "reload": 2.0, "spread": 2.4, "range": 45.0, "fall": 16.0, "truck": 0.4, "auto": true, "two": true},
	"rifle": {"name": "Eiszapfen-Gewehr", "dmg": 55.0, "head": 2.0, "rate": 1.1, "mag": 4, "reload": 2.2, "spread": 0.15, "range": 140.0, "fall": 140.0, "truck": 0.8, "auto": false, "two": true},
	"launcher": {"name": "Kugel-Werfer", "dmg": 60.0, "rate": 0.8, "mag": 4, "reload": 2.4, "spread": 0.6, "speed": 32.0, "splash": 2.6, "truck": 2.2, "auto": false, "two": true},
}
const RESERVE := {"pistol": 999, "shotgun": 16, "smg": 128, "rifle": 16, "launcher": 12}
const CANNON := {"dmg": 34.0, "rate": 0.32, "speed": 46.0, "splash": 1.6, "human": 0.3}
const BOMB := {"dmg": 85.0, "truck": 170.0, "splash": 5.0, "fuse": 1.6}
const MELEE := {"dmg": 25.0, "rate": 0.55, "reach": 2.3, "push": 9.0}

# ---- Sachen zum Benutzen: Dauer, laufen erlaubt
const ITEMS := {
	"pills": {"name": "Schmerzmittel", "t": 2.0, "move": true, "info": "+25 Leben"},
	"medkit": {"name": "Medkit", "t": 6.0, "move": false, "info": "volles Leben"},
	"defi": {"name": "Defibrillator", "t": 0.0, "move": true, "info": "Wiederbeleben in 3 statt 8 s"},
	"repair": {"name": "Reparaturkasten", "t": 8.0, "move": false, "info": "Wagen halb reparieren"},
	"pick": {"name": "Dietrich", "t": 0.0, "move": true, "info": "Lager leiser und schneller öffnen"},
}
# ---- Wagen-Teile: Gewicht macht langsamer
const PARTS := {
	"cannon": {"name": "Sahnekanone", "cost": 220, "w": 1.0, "max": 3, "hp": 200, "info": "stark gegen Wagen"},
	"ram": {"name": "Rammbock", "cost": 160, "w": 1.2, "max": 1, "hp": 400, "info": "doppelter Rammschaden, weniger eigener"},
	"plate": {"name": "Panzerplatte", "cost": 70, "w": 0.6, "max": 8, "hp": 170, "info": "fängt Treffer ab, fällt irgendwann ab"},
	"motor": {"name": "Stärkerer Motor", "cost": 200, "w": 0.3, "max": 4, "hp": 200, "info": "schneller, trägt mehr Gewicht"},
	"turbo": {"name": "Turbo", "cost": 180, "w": 0.4, "max": 2, "hp": 150, "info": "Umschalt: kurzer Schub"},
	"waffle": {"name": "Riesenwaffel", "cost": 170, "w": 1.0, "max": 2, "hp": 150, "info": "Kunden kommen schneller"},
	"freezer": {"name": "Großes Kühlfach", "cost": 130, "w": 0.8, "max": 1, "hp": 200, "info": "Platz für 6 statt 4 Kübel"},
}
# Anbaustellen am Wagen: Ort, Drehung
const SLOTS := {
	"cannon": [[Vector3(0, 3.12, -0.65), 0], [Vector3(-0.6, 3.12, 0.9), 0], [Vector3(0.6, 3.12, 1.55), 0]],
	"ram": [[Vector3(0, 0.35, -3.3), 0]],
	"plate": [[Vector3(-1.36, 1.0, -1.05), 180], [Vector3(1.36, 1.0, -0.9), 0], [Vector3(-1.36, 1.0, 0.35), 180], [Vector3(1.36, 1.0, 0.45), 0], [Vector3(-1.36, 1.0, 1.15), 180], [Vector3(-1.36, 1.85, 1.6), 180], [Vector3(-1.36, 1.85, 0.2), 180], [Vector3(-1.36, 1.85, 2.75), 180]],
	"motor": [[Vector3(0, 1.72, -2.75), 0], [Vector3(-0.72, 1.66, -2.65), 0], [Vector3(0.72, 1.66, -2.65), 0], [Vector3(0, 2.1, -2.75), 0]],
	"turbo": [[Vector3(0.65, 0.42, 3.5), 0], [Vector3(-0.65, 0.42, 3.5), 0]],
	"waffle": [[Vector3(0.55, 3.12, 0.55), 0], [Vector3(-0.6, 3.12, 0.0), 0]],
	"freezer": [[Vector3(0.4, 3.12, 2.85), 0]],
}
const TRUCK_HP := 1000.0
const PRICES := {"tub": 40, "waffles": 8, "cups": 8, "pills": 25, "medkit": 60, "repair": 70, "defi": 80, "pick": 90, "bomb": 40, "ammo": 30, "shotgun": 110, "smg": 130, "rifle": 170, "launcher": 190}
const GOODS := {"waffles": "10 Waffeln", "cups": "10 Becher", "bomb": "Brausebombe", "ammo": "Munition"}
static func nice(k: String) -> String:
	if k.begins_with("tub:"): return "Kübel " + FLAV[k.substr(4)]
	if ITEMS.has(k): return ITEMS[k].name
	if WEAPONS.has(k): return WEAPONS[k].name
	if PARTS.has(k): return PARTS[k].name
	if k == "sprinkles": return "Streusel"
	return GOODS.get(k, k)
static func price(k: String) -> int:
	if k.begins_with("tub:"): return PRICES.tub
	if PARTS.has(k): return PARTS[k].cost
	return PRICES.get(k, 50)
static func nul() -> Array: var a := []; a.resize(N); a.fill(0.0); return a
static var _lib: Dictionary
static var _figs := {}
# Aussehen der Kunden: [Art, Rumpf, Kopf]. Normale mischen Kopf, Rumpf und Farben, der Spion eines Teams ist ein normaler Kunde mit einem Hinweis am Kopf
const LOOK := {"promi": ["civp", "promi"], "fress": ["civd", "vielfrass"], "eilig": ["cive", "eilig"], "oma": ["civo", "oma"], "oma2": ["civo", "oma"], "influ": ["civi", "influencer"], "suff": ["civb", "betrunken"], "suff2": ["civb", "betrunken"]}
const LEUTE := [[0, 2, 4, 6, 9], [1, 3, 5, 7, 8]]      # wer mit wem den Kopf tauschen kann
const SPION_G := {"chili": 0, "ink": 0, "cheese": 0, "gold": 0, "mint": 0, "atom": 1, "uni": 1, "soap": 1}
static func gast(odd: String, look: int) -> Array:
	if LOOK.has(odd): var n := "%s_%d" % [LOOK[odd][1], (look >> 15) % 5]; return [LOOK[odd][0], n, n]
	var team := odd.begins_with("team"); var fam: String = FAMS[int(odd.substr(4))] if team else ""; var g: Array = LEUTE[SPION_G[fam] if team else look % 2]
	return ["civn", "normal_%d" % g[(look >> 1) % 5], "spion_" + fam if team else "normal_%d" % g[(look >> 14) % 5]]
static func mesh(n: String) -> Mesh:
	if _lib.is_empty(): _lib = load("res://assets/models.res").get_meta("m")
	return _lib[n]
static func figs() -> Dictionary:
	if _figs.is_empty(): _figs = load("res://assets/models.res").get_meta("f")
	return _figs
static func mi(n: String, parent: Node = null, pos := Vector3.ZERO, yaw := 0.0) -> MeshInstance3D:
	var m := MeshInstance3D.new(); m.mesh = mesh(n); m.position = pos; m.rotation.y = yaw
	if parent: parent.add_child(m)
	return m
static func tint(m: GeometryInstance3D, cols: Array) -> void:
	for i in cols.size(): if cols[i] != null: m.set_instance_shader_parameter("c%d" % i, cols[i])
static func fwd(yaw: float) -> Vector3: return Vector3(-sin(yaw), 0, -cos(yaw))
static func right(yaw: float) -> Vector3: return Vector3(cos(yaw), 0, -sin(yaw))
static func yaw_of(d: Vector3) -> float: return atan2(-d.x, -d.z)
