extends GutTest
## Fehlerhafte Dateien werden getrennt von der echten Spielerkonfiguration geprüft.

const Cfg := preload("res://cfg.gd")
const PATH := "user://test_cfg_validation.json"

var _values: Dictionary
var _presets: Dictionary
var _active: Dictionary
var _loaded := false


func before_each() -> void:
	_values = Cfg.values.duplicate(true)
	_presets = Cfg.presets.duplicate(true)
	_active = Cfg.active.duplicate(true)
	_loaded = Cfg._loaded


func after_each() -> void:
	if FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))
	Cfg.values = _values
	Cfg.presets = _presets
	Cfg.active = _active
	Cfg._loaded = _loaded


func _load_text(text: String) -> void:
	var file := FileAccess.open(PATH, FileAccess.WRITE)
	assert_not_null(file)
	if file == null:
		return
	file.store_string(text)
	file.close()
	Cfg._loaded = false
	Cfg._ensure(PATH)


func _load_data(data: Variant) -> void:
	_load_text(JSON.stringify(data))


func test_broken_json_and_wrong_root_types_use_defaults() -> void:
	for text in ["{broken", "", "null", "[]", "42", "true", "\"text\""]:
		_load_text(text)
		assert_eq(Cfg.values["game"], Cfg.defaults("game"))
		assert_eq(Cfg.values["quality"], Cfg.defaults("quality"))
		assert_eq(Cfg.active, {"game": "Standard", "quality": "Niedrig"})
		assert_eq(Cfg.presets, {"game": {}, "quality": {}})


func test_wrong_page_types_do_not_discard_the_valid_page() -> void:
	for invalid in [null, [], "bad", 12, true]:
		_load_data({"game": invalid, "quality": {"values": {"msaa": 4}, "active": "Hoch"}})
		assert_eq(Cfg.values["game"], Cfg.defaults("game"))
		assert_eq(Cfg.i("msaa"), 4)
		assert_eq(Cfg.active["quality"], "Hoch")
		_load_data({"quality": invalid, "game": {"values": {"traffic_level": 4}}})
		assert_eq(Cfg.values["quality"], Cfg.defaults("quality"))
		assert_eq(Cfg.i("traffic_level"), 4)


func test_wrong_values_and_presets_container_types_use_defaults() -> void:
	for invalid in [null, [], "bad", 12, true]:
		_load_data({"game": {"values": invalid, "presets": invalid}})
		assert_eq(Cfg.values["game"], Cfg.defaults("game"))
		assert_true(Cfg.presets["game"].is_empty())


func test_invalid_scalar_types_are_not_coerced_to_numbers() -> void:
	for invalid in [null, "80", "bad", [], {}, true]:
		_load_data({"game": {"values": {"base_speed": invalid, "traffic_level": 4}}})
		assert_eq(Cfg.f("base_speed"), 50.0)
		assert_eq(Cfg.i("traffic_level"), 4)
	for invalid in [null, "true", [], {}]:
		_load_data({"quality": {"values": {"shadows": invalid}}})
		assert_true(Cfg.b("shadows"), "ungültiger Schalter verwendet den Standard")


func test_non_finite_numbers_use_defaults_in_both_validation_modes() -> void:
	for invalid in [NAN, INF, -INF]:
		for migrate in [false, true]:
			var result := Cfg._sanitize_values("game", {"base_speed": invalid, "auto_gas": invalid}, migrate)
			assert_eq(result["base_speed"], 50.0)
			assert_eq(result["auto_gas"], 0.0)
			var quality := Cfg._sanitize_values("quality", {"render_scale": invalid, "shadows": invalid}, migrate)
			assert_eq(quality["render_scale"], 0.72)
			assert_eq(quality["shadows"], 1.0)


func test_out_of_range_numbers_are_clamped_and_steps_are_respected() -> void:
	_load_data({"game": {"values": {"gravity": -1e100, "turbo_time": 1e100, "traffic_level": 3.6, "max_health": 2.4}}, "quality": {"values": {"msaa": 3, "render_scale": 0.1, "mtn_steps": 900}}})
	assert_eq(Cfg.f("gravity"), 8.0)
	assert_eq(Cfg.f("turbo_time"), 15.0)
	assert_eq(Cfg.i("traffic_level"), 4)
	assert_eq(Cfg.i("max_health"), 2)
	assert_eq(Cfg.i("msaa"), 4)
	assert_eq(Cfg.f("render_scale"), 0.4)
	assert_eq(Cfg.i("mtn_steps"), 80)


func test_boolean_and_numeric_switches_are_normalized() -> void:
	for value in [true, 1, 0.9, 100]:
		_load_data({"game": {"values": {"auto_gas": value}}})
		assert_eq(Cfg.f("auto_gas"), 1.0)
	for value in [false, 0, 0.1, -100]:
		_load_data({"game": {"values": {"auto_gas": value}}})
		assert_eq(Cfg.f("auto_gas"), 0.0)


func test_unknown_keys_are_removed_and_missing_keys_are_filled() -> void:
	_load_data({"game": {"values": {"unknown": 123, "enemy_gap": 1.2}, "presets": {"Partial": {"unknown": 1, "traffic_level": 4}}}})
	assert_false(Cfg.values["game"].has("unknown"))
	assert_almost_eq(Cfg.f("enemy_gap"), 1.2, 0.000001)
	assert_eq(Cfg.values["game"].size(), Cfg.defaults("game").size())
	assert_eq(Cfg.presets["game"]["Partial"].size(), Cfg.defaults("game").size())
	assert_false(Cfg.presets["game"]["Partial"].has("unknown"))


func test_custom_presets_are_validated_and_builtins_cannot_be_overridden() -> void:
	_load_data({"game": {"presets": {"Broken": [], "": {}, "   ": {}, "Standard": {"gravity": 59}, "Custom": {"gravity": -50, "yaw_rate": "bad", "auto_gas": true}}, "active": "Custom"}, "quality": {"presets": {"Hoch": {"msaa": 0}, "Custom": {"msaa": 3}}, "active": "Custom"}})
	assert_eq(Cfg.presets["game"].keys(), ["Custom"])
	assert_eq(Cfg.presets["quality"].keys(), ["Custom"])
	assert_eq(Cfg.active["game"], "Custom")
	assert_eq(Cfg.preset_values("game", "Custom")["gravity"], 8.0)
	assert_eq(Cfg.preset_values("game", "Custom")["yaw_rate"], 5.0)
	assert_eq(Cfg.preset_values("game", "Custom")["auto_gas"], 1.0)
	assert_eq(Cfg.preset_values("quality", "Custom")["msaa"], 4.0)
	assert_eq(Cfg.preset_values("quality", "Hoch")["msaa"], 4.0)


func test_invalid_or_missing_active_preset_names_fall_back() -> void:
	for selected in [null, 4, [], {}, "missing", ""]:
		_load_data({"game": {"active": selected}, "quality": {"active": selected}})
		assert_eq(Cfg.active, {"game": "Standard", "quality": "Niedrig"})


func test_loading_resets_stale_active_names_and_presets() -> void:
	_load_data({"game": {"presets": {"Old": {}}, "active": "Old"}})
	assert_true(Cfg.presets["game"].has("Old"))
	_load_data({})
	assert_true(Cfg.presets["game"].is_empty())
	assert_eq(Cfg.active["game"], "Standard")


func test_existing_migrations_apply_to_values_and_custom_presets() -> void:
	var legacy := {"yaw_rate": 3.5, "max_health": 3, "goodie_max": 2.5}
	_load_data({"game": {"values": legacy, "presets": {"Legacy": legacy}, "active": "Legacy"}})
	for value in [Cfg.values["game"], Cfg.preset_values("game", "Legacy")]:
		assert_eq(value["yaw_rate"], 5.0)
		assert_eq(value["max_health"], 5.0)
		assert_eq(value["goodie_max"], 4.5)


func test_reversed_spawn_intervals_and_initial_speed_are_corrected() -> void:
	var reversed := {"hunter_min": 40, "hunter_max": 4, "ramp_min": 30, "ramp_max": 3, "goodie_min": 20, "goodie_max": 2, "min_speed": 40, "max_speed": 50, "base_speed": 100}
	_load_data({"game": {"values": reversed, "presets": {"Reversed": reversed}}})
	for value in [Cfg.values["game"], Cfg.preset_values("game", "Reversed")]:
		for prefix in ["hunter", "ramp", "goodie"]:
			assert_gte(value[prefix + "_max"], value[prefix + "_min"])
		assert_eq(value["base_speed"], 50.0)
