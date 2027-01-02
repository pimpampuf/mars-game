class_name Tasten
# Tastenbelegung: Jede Aktion hat eine Taste (Ort auf der Tastatur) oder eine Maustaste (negative Zahl), änderbar in den Einstellungen.
const LIST := [
	["vor", "Vorwärts", KEY_W], ["back", "Rückwärts", KEY_S], ["links", "Links", KEY_A], ["rechts", "Rechts", KEY_D],
	["sprint", "Rennen, Turbo", KEY_SHIFT], ["jump", "Springen, Klettern, Aufstehen, Driften", KEY_SPACE], ["duck", "Ducken, nach hinten schauen", KEY_C], ["roll", "Rolle", KEY_CTRL],
	["fire", "Schießen", -1], ["aim", "Zielen", -2], ["aim2", "Zielen, zweite Taste", KEY_ALT], ["reload", "Nachladen, Kunden wegschicken", KEY_R], ["melee", "Eislöffel, Fenster oder Steuer", KEY_Q], ["bomb", "Brausebombe werfen", KEY_5],
	["use", "Benutzen, Ein- und Aussteigen", KEY_E], ["use2", "Zweite Möglichkeit", KEY_F], ["drop", "Ablegen, Fallen lassen", KEY_G], ["heal", "Schnell heilen", KEY_Z],
	["item1", "Tasche 1", KEY_1], ["item2", "Tasche 2", KEY_2], ["item3", "Tasche 3", KEY_3], ["item4", "Tasche 4", KEY_4],
	["view", "Sicht wechseln", KEY_V], ["map", "Große Karte", KEY_M], ["music", "Musik an und aus", KEY_N], ["horn", "Hupe", KEY_H], ["eat", "Eis selbst essen", KEY_B],
	["orders", "Bots befehlen", KEY_T], ["trap", "Lagerfalle", KEY_J], ["perk", "Vorteil aussuchen", KEY_L], ["vote", "Für Polizei stimmen", KEY_P], ["dev", "Entwickler-Menü", KEY_K],
]
static var map := {}
static func code(a: String) -> int:
	if map.is_empty(): reset()
	return map[a]
static func reset() -> void: map = {}; for q in LIST: map[q[0]] = q[2]
static func down(a: String) -> bool:
	var c := code(a); return Input.is_mouse_button_pressed(-c) if c < 0 else Input.is_physical_key_pressed(c)
static func set_key(a: String, c: int) -> void:
	# Liegt die Taste schon woanders, tauschen die beiden
	var old := code(a); for k in map: if k != a and map[k] == c: map[k] = old
	map[a] = c
# Welche Aktion löst diese Taste aus? ("" = keine)
static func of(c: int) -> String:
	if map.is_empty(): reset()
	for k in map: if map[k] == c: return k
	return ""
static var _nm := {}
static func title(a: String) -> String: return label(code(a))
static func label(c: int) -> String:
	if _nm.has(c): return _nm[c]
	var n := ""
	if c < 0: n = {1: "Linke Maustaste", 2: "Rechte Maustaste", 3: "Mausrad-Klick", 8: "Maus seitlich hinten", 9: "Maus seitlich vorn"}.get(-c, "Maustaste %d" % -c)
	else:
		n = {KEY_SPACE: "Leertaste", KEY_SHIFT: "Umschalt", KEY_CTRL: "Ctrl" if OS.get_name() == "macOS" else "Strg", KEY_ALT: "Option" if OS.get_name() == "macOS" else "Alt", KEY_META: "Cmd", KEY_TAB: "Tab", KEY_ENTER: "Enter", KEY_BACKSPACE: "Löschen", KEY_UP: "Hoch", KEY_DOWN: "Runter", KEY_LEFT: "Links", KEY_RIGHT: "Rechts", KEY_CAPSLOCK: "Feststell"}.get(c, "")
		if n == "":
			# was auf der Taste steht: auf deutschen Tastaturen sind Y und Z vertauscht
			var k := c; if DisplayServer.get_name() in ["macOS", "Windows", "X11", "Wayland"]: k = DisplayServer.keyboard_get_keycode_from_physical(c) as int
			n = OS.get_keycode_string(k if k else c)
	_nm[c] = n; return n
static func load_cfg(c: ConfigFile) -> void:
	reset(); for q in LIST: var v = c.get_value("tasten", q[0], q[2]); if v is int: map[q[0]] = v
static func save_cfg(c: ConfigFile) -> void: for q in LIST: c.set_value("tasten", q[0], code(q[0]))
