extends RefCounted
## Schwierigkeitsstufe (Leicht / Normal / Schwer), im Startmenü wählbar und gespeichert.
## Jede Stufe ist ein Satz Faktoren, die auf die Einstellungen (cfg.gd) wirken:
##   damage   Faktor auf den Schaden je Unfall (größer = Auto hält weniger aus)
##   invuln   Anteil der Schutzzeit nach einem Treffer
##   boost    Faktor auf alles, was die Boost-Leiste füllt
##   goodies  Faktor auf den Abstand zwischen Goodies (größer = seltener)
##   protect  Faktor auf die Häufigkeit schützender Goodies (Turbo, Schild, Geist, Reparatur)
##   traffic  Faktor auf die Verkehrsdichte (größer = mehr Autos), cars: zusätzliche Autos gleichzeitig
##   hunters  Faktor auf die Häufigkeit der Jäger
##   time     Faktor auf Startzeit und Checkpoint-Bonus der Strecken
##   score    Faktor auf alle Bonuspunkte

const SAVE_PATH := "user://einhand_racer.cfg"
const NAMES := ["LEICHT", "NORMAL", "SCHWER"]
const LEVELS := [
	{"damage": 0.6, "invuln": 1.0, "boost": 0.85, "goodies": 1.0, "protect": 1.0, "traffic": 0.8, "cars": -1,
		"hunters": 0.7, "time": 1.25, "score": 0.7},
	{"damage": 1.0, "invuln": 0.6, "boost": 0.6, "goodies": 1.7, "protect": 0.45, "traffic": 1.0, "cars": 0,
		"hunters": 1.0, "time": 1.0, "score": 1.0},
	{"damage": 1.45, "invuln": 0.4, "boost": 0.42, "goodies": 2.4, "protect": 0.2, "traffic": 1.3, "cars": 3,
		"hunters": 1.5, "time": 0.88, "score": 1.5},
]

static var level := 1        # 0 Leicht, 1 Normal, 2 Schwer
static var _loaded := false


static func ensure() -> void:
	if _loaded:
		return
	_loaded = true
	var cf := ConfigFile.new()
	if cf.load(SAVE_PATH) == OK:
		level = clampi(int(cf.get_value("spiel", "schwierigkeit", 1)), 0, LEVELS.size() - 1)


static func set_level(l: int) -> void:
	level = posmod(l, LEVELS.size())
	_loaded = true
	var cf := ConfigFile.new()
	cf.load(SAVE_PATH)
	cf.set_value("spiel", "schwierigkeit", level)
	cf.save(SAVE_PATH)


static func f(key: String) -> float:
	ensure()
	return float(LEVELS[level][key])


static func b(key: String) -> bool:
	ensure()
	return bool(LEVELS[level][key])


static func label() -> String:
	ensure()
	return NAMES[level]

