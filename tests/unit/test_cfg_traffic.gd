extends GutTest
## Einstellung "Verkehrsdichte" (traffic_level): Standardwert, Wertebereich und Speichern/Laden.
## Die echte Konfigurationsdatei des Spielers wird vorher gesichert und nachher wiederhergestellt.

const Cfg := preload("res://cfg.gd")
const Rules := preload("res://traffic_rules.gd")

var _had_file := false
var _file_text := ""
var _values: Dictionary
var _presets: Dictionary
var _active: Dictionary
var _loaded := false


func before_each() -> void:
	_had_file = FileAccess.file_exists(Cfg.FILE)
	if _had_file:
		_file_text = FileAccess.get_file_as_string(Cfg.FILE)
	_values = Cfg.values.duplicate(true)
	_presets = Cfg.presets.duplicate(true)
	_active = Cfg.active.duplicate(true)
	_loaded = Cfg._loaded


func after_each() -> void:
	if _had_file:
		var fa := FileAccess.open(Cfg.FILE, FileAccess.WRITE)
		fa.store_string(_file_text)
	elif FileAccess.file_exists(Cfg.FILE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Cfg.FILE))
	Cfg.values = _values
	Cfg.presets = _presets
	Cfg.active = _active
	Cfg._loaded = _loaded


## Simuliert einen frischen Spielstart: gespeicherter Zustand weg, Datei wird neu gelesen.
func _fresh_start() -> void:
	Cfg.values = {"game": {}, "quality": {}}
	Cfg.presets = {"game": {}, "quality": {}}
	Cfg.active = {"game": Cfg.GAME_DEFAULT_NAME, "quality": "Niedrig"}
	Cfg._loaded = false


func _entry() -> Dictionary:
	for e in Cfg.GAME:
		if e["k"] == "traffic_level":
			return e
	return {}


func test_setting_exists_with_matching_range() -> void:
	var e := _entry()
	assert_false(e.is_empty(), "traffic_level ist in der Tabelle")
	assert_eq(int(e["min"]), 1)
	assert_eq(int(e["max"]), Rules.LEVELS)
	assert_eq(int(e["d"]), 3)
	assert_eq(float(e["step"]), 1.0)


func test_default_is_normal_traffic() -> void:
	assert_eq(int(Cfg.defaults("game")["traffic_level"]), 3)


func test_value_is_saved_and_loaded() -> void:
	var vals := Cfg.defaults("game")
	vals["traffic_level"] = 5.0
	Cfg.apply_page("game", vals, Cfg.GAME_DEFAULT_NAME)
	_fresh_start()
	assert_eq(Cfg.i("traffic_level"), 5, "nach dem Neustart wieder 5")
	vals["traffic_level"] = 1.0
	Cfg.apply_page("game", vals, Cfg.GAME_DEFAULT_NAME)
	_fresh_start()
	assert_eq(Cfg.i("traffic_level"), 1)


func test_old_config_without_key_gets_default() -> void:
	var old := {"v": 1, "game": {"values": {"enemy_gap": 1.2}, "active": "Standard", "presets": {}}, "quality": {"values": {}, "active": "Niedrig", "presets": {}}}
	var fa := FileAccess.open(Cfg.FILE, FileAccess.WRITE)
	fa.store_string(JSON.stringify(old))
	fa.close()
	_fresh_start()
	assert_eq(Cfg.i("traffic_level"), 3, "fehlender Schlüssel = Standard")
	assert_almost_eq(Cfg.f("enemy_gap"), 1.2, 0.0001)


func test_custom_preset_keeps_traffic_level() -> void:
	var vals := Cfg.defaults("game")
	vals["traffic_level"] = 4.0
	Cfg.save_preset("game", "Stau-Test", vals)
	_fresh_start()
	Cfg._ensure()
	assert_true(Cfg.presets["game"].has("Stau-Test"))
	assert_eq(int(Cfg.presets["game"]["Stau-Test"]["traffic_level"]), 4)
