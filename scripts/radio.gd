class_name Radio
extends Node
## Funksprüche. Zeigt immer eine Zeile nach der anderen, das Bild dazu macht scripts/hud.gd.

signal finished

const SPEAKER := "MARA  ·  RAUMSCHIFF AURORA"
## Lesezeit: ein fester Teil und ein Teil je Buchstabe.
const PAUSE := 1.8
const PER_LETTER := 0.056
const TYPING := 45.0  # Buchstaben pro Sekunde

const LINES := {
	"found": [
		"Kapsel, hier ist die Aurora. Kannst du mich hören?",
		"Du lebst! Wir haben seit dem Absturz nichts mehr von dir gehört.",
		"Ein Trümmerteil hat euch beim Abstieg getroffen. Die Fracht ist vorher abgesprungen: drei Kisten, alle heil gelandet.",
		"Ich schicke dir die erste Position auf dein Visier: ein Sauerstoffgerät, oben auf dem Hügel.",
		"Dein Tank reicht nur drei Minuten. Geh hin, nimm das Gerät und komm sofort zurück.",
	],
	"air": [
		"Es läuft! Ab jetzt reicht dein Tank sechs Minuten. Am Gerät kannst du ihn jederzeit füllen.",
		"Als Nächstes brauchst du Wasser. Im Sand der Dünen steckt welches, und eine der Kisten liegt genau dort.",
		"Darin ist ein Ofen. Stell ihn auf den Sand, den Rest macht er selbst.",
	],
	"baking": [
		"Sehr gut, er heizt. Das dauert jetzt einen Moment.",
		"Schau dich ruhig um. Vor drei Milliarden Jahren war hier ein See.",
		"Von hier oben sieht man deine Kapsel als winzigen Lichtpunkt. Den einzigen auf dem ganzen Planeten.",
	],
	"water": [
		"Fünf Liter Wasser, aus Marssand gebacken. Das hat vor dir noch niemand getrunken.",
		"Eine Kiste fehlt noch, die wichtigste: das Wohnmodul. Leider liegt sie oben auf dem Berg.",
		"Geradeaus ist es zu steil. Folge der Markierung, ich lotse dich links herum hinauf.",
		"Füll vorher deinen Tank und teil dir die Luft ein.",
	],
	"summit": [
		"Du bist oben! Dreh dich mal um. Diese Aussicht hatte noch kein Mensch.",
		"Nimm das Modul mit. Ich bringe dich auf demselben Weg wieder hinunter.",
	],
	"home": [
		"Es steht! Modul 1, das erste Haus auf dem Mars.",
		"Geh hinein und ruh dich aus. Du hast es dir verdient.",
	],
	"night": [
		"In vierzig Tagen können wir landen. Bis dahin passt du auf unser Zuhause auf.",
		"Gute Nacht vom Schiff. Schlaf gut da unten.",
	],
	"faint": [
		"Aufwachen! Du warst bewusstlos, der Autopilot im Anzug hat dich gerade noch zurückgebracht.",
		"Behalte deine Luft im Auge. Dreh um, solange noch die Hälfte da ist.",
	],
}

var speaker := ""
var text := ""
## So viele Buchstaben sind schon zu sehen.
var shown := 0.0

var _queue: Array[String] = []
var _left := 0.0


func say(key: String) -> void:
	if _queue.is_empty() and text == "":
		Sound.play("radio_on")
	for line: String in LINES[key]:
		_queue.append(line)


func is_talking() -> bool:
	return text != "" or not _queue.is_empty()


## Nächste Zeile, zum Beispiel wenn man auf den Text tippt.
func skip() -> void:
	if text != "" and shown < text.length():
		shown = text.length()
	else:
		_left = 0.0


func clear() -> void:
	_queue.clear()
	text = ""
	Sound.stop("radio_talk", 0.1)


func _process(delta: float) -> void:
	if text != "":
		shown = minf(shown + delta * TYPING, text.length())
		Sound.loop("radio_talk", 1.0 if shown < text.length() else 0.3, 0.2)
		_left -= delta
		if _left > 0.0:
			return
		text = ""
		if _queue.is_empty():
			Sound.stop("radio_talk", 0.2)
			Sound.play("radio_off")
			finished.emit()
			return
	if not _queue.is_empty():
		text = _queue.pop_front()
		speaker = SPEAKER
		shown = 0.0
		_left = PAUSE + PER_LETTER * text.length()
