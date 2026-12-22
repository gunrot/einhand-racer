extends RefCounted
## Endlos-Rekord und Rang-Titel. Der Rekord steht in derselben Datei wie die Streckenzeiten
## (Tracks.SAVE_PATH), darum bleiben beim Speichern alle anderen Abschnitte erhalten.

const Tracks := preload("res://tracks.gd")
const Difficulty := preload("res://difficulty.gd")


## Rang-Titel zur Punktzahl.
static func rank_title(pts: int) -> String:
	if pts < 500:
		return "Fahrschüler"
	if pts < 1500:
		return "Sonntagsfahrer"
	if pts < 3000:
		return "Raser"
	if pts < 6000:
		return "Straßenkönig"
	return "Legende"


## Schlüssel des Endlos-Rekords der aktuellen Stufe (alter Rekord ohne Stufe gilt für "Leicht").
static func _key() -> String:
	Difficulty.ensure()
	return "punkte_" + Tracks.LEVEL_KEYS[Difficulty.level]


## Gespeicherter Endlos-Rekord der aktuellen Stufe (0, wenn es noch keinen gibt).
static func load_best(path: String = Tracks.SAVE_PATH) -> int:
	var cf := ConfigFile.new()
	if cf.load(path) == OK:
		var fallback: int = int(cf.get_value("rekord", "punkte", 0)) if Difficulty.level == 0 else 0
		return int(cf.get_value("rekord", _key(), fallback))
	return 0


## Speichert den Endlos-Rekord, ohne andere Einträge (Streckenzeiten) zu überschreiben.
static func save_best(best: int, path: String = Tracks.SAVE_PATH) -> void:
	var cf := ConfigFile.new()
	cf.load(path)   # vorhandene Abschnitte behalten; fehlt die Datei, startet sie leer
	cf.set_value("rekord", _key(), best)
	cf.save(path)
