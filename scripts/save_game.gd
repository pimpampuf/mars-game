class_name SaveGame
extends RefCounted
## Der Spielstand als kleine Datei. Im Browser liegt sie im Speicher der Seite und übersteht das Schließen.
## Wer in Safari die Website-Daten löscht, löscht auch ihn.

const PATH := "user://spielstand.json"
## Hochzählen, wenn alte Spielstände nicht mehr passen, sie werden dann übergangen.
const FORMAT := 1


static func write(data: Dictionary) -> void:
	data["format"] = FORMAT
	var file := FileAccess.open(PATH, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(data))


## Leer, wenn es keinen brauchbaren gibt.
static func read() -> Dictionary:
	if not FileAccess.file_exists(PATH):
		return {}
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(PATH)) != OK or not json.data is Dictionary:
		return {}
	var data: Dictionary = json.data
	return data if int(data.get("format", 0)) == FORMAT else {}


static func erase() -> void:
	if FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(PATH)
