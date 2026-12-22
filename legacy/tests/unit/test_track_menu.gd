extends GutTest
## Tests für die Menüsteuerung in track_menu.gd (Tasten und Mausklicks ohne Szene).

const TrackMenu := preload("res://track_menu.gd")
const Career := preload("res://career.gd")
const Tracks := preload("res://tracks.gd")

var menu: Control
var started: Array = []
var config_calls := 0
var mute_calls := 0


func before_each() -> void:
	menu = autofree(TrackMenu.new())
	menu.setup()
	started = []
	config_calls = 0
	mute_calls = 0
	menu.start_requested.connect(func(i): started.append(i))
	menu.config_requested.connect(func(): config_calls += 1)
	menu.mute_requested.connect(func(): mute_calls += 1)


func _key(code: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.keycode = code
	e.pressed = true
	return e


func test_menu_has_endless_plus_all_tracks() -> void:
	assert_eq(menu.items.size(), 1 + menu.Tracks.LIST.size())


func test_down_and_up_change_selection() -> void:
	menu.sel = 0
	menu.handle_input(_key(KEY_DOWN))
	assert_eq(menu.sel, 1)
	menu.handle_input(_key(KEY_UP))
	assert_eq(menu.sel, 0)


func test_selection_wraps_around() -> void:
	menu.sel = 0
	menu.handle_input(_key(KEY_UP))
	assert_eq(menu.sel, menu.items.size() - 1)
	menu.handle_input(_key(KEY_DOWN))
	assert_eq(menu.sel, 0)


func test_wasd_work_like_arrows() -> void:
	menu.sel = 0
	menu.handle_input(_key(KEY_S))
	assert_eq(menu.sel, 1)
	menu.handle_input(_key(KEY_W))
	assert_eq(menu.sel, 0)


func test_left_right_change_scenery_only_on_endless() -> void:
	menu.sel = 0
	menu.bio = 0
	menu.handle_input(_key(KEY_RIGHT))
	assert_eq(menu.bio, 1)
	menu.handle_input(_key(KEY_LEFT))
	assert_eq(menu.bio, 0)
	menu.sel = 2
	menu.handle_input(_key(KEY_RIGHT))
	assert_eq(menu.bio, 0, "bei Strecken legt die Strecke die Umgebung fest")


func test_scenery_selection_wraps() -> void:
	menu.sel = 0
	menu.bio = 0
	menu.handle_input(_key(KEY_LEFT))
	assert_eq(menu.bio, menu.BIOMES.size() - 1)


func test_enter_starts_the_selected_entry() -> void:
	menu.sel = 3
	menu.handle_input(_key(KEY_ENTER))
	assert_eq(started, [3])


func test_space_also_starts() -> void:
	menu.sel = 0
	menu.handle_input(_key(KEY_SPACE))
	assert_eq(started, [0])


func test_c_requests_config_and_m_requests_mute() -> void:
	menu.handle_input(_key(KEY_C))
	menu.handle_input(_key(KEY_M))
	assert_eq(config_calls, 1)
	assert_eq(mute_calls, 1)


func test_key_release_and_echo_are_ignored() -> void:
	var up := _key(KEY_DOWN)
	up.pressed = false
	menu.sel = 0
	menu.handle_input(up)
	var echo := _key(KEY_DOWN)
	echo.echo = true
	menu.handle_input(echo)
	assert_eq(menu.sel, 0)


func test_env_helpers_follow_tod_and_weather() -> void:
	menu.tod = 3
	menu.raining = true
	assert_true(menu.env_night())
	assert_true(menu.env_rain())
	menu.tod = 2
	menu.raining = false
	assert_false(menu.env_night())
	assert_false(menu.env_rain())
	assert_eq(menu.env_tod(), 2)


func test_t_cycles_time_of_day_and_g_toggles_rain() -> void:
	menu.tod = 1
	menu.handle_input(_key(KEY_T))
	assert_eq(menu.tod, 2)   # Abend
	menu.handle_input(_key(KEY_T))
	assert_eq(menu.tod, 3)   # Nacht
	menu.handle_input(_key(KEY_T))
	assert_eq(menu.tod, 0)   # Morgen
	menu.handle_input(_key(KEY_T))
	assert_eq(menu.tod, 1)   # Tag
	assert_false(menu.raining)
	menu.handle_input(_key(KEY_G))
	assert_true(menu.raining)
	menu.handle_input(_key(KEY_G))
	assert_false(menu.raining)


func test_set_env_roundtrip() -> void:
	menu.set_env(2, 3, false)
	assert_eq(menu.env_biome(), 2)
	assert_true(menu.env_night())
	assert_false(menu.env_rain())


func test_time_of_day_and_rain_can_be_chosen_on_fixed_tracks() -> void:
	menu.sel = 3   # feste Strecke statt Endlos
	menu.tod = 1
	menu.raining = false
	menu.handle_input(_key(KEY_T))
	menu.handle_input(_key(KEY_G))
	assert_eq(menu.env_tod(), 2)
	assert_true(menu.env_rain())
	assert_eq(menu.sel, 3)


func test_career_orders_tracks_by_stage_and_locks_later_stages() -> void:
	var last := -1
	for i in range(1, menu.items.size()):
		var st := int(menu.items[i]["stage"])
		assert_gte(st, last, "Stufen aufsteigend")
		last = st
		assert_eq(bool(menu.items[i]["locked"]), not Career.unlocked(st, menu.total_stars))
	assert_eq(menu.track_of(0), -1, "Endlos")
	assert_eq(Tracks.LIST[menu.track_of(1)]["id"], Career.STAGES[0]["tracks"][0], "erste Karriere-Strecke")


func test_locked_track_does_not_start() -> void:
	var fired := []
	menu.start_requested.connect(func(i): fired.append(i))
	for i in range(1, menu.items.size()):
		if menu.items[i]["locked"]:
			menu.sel = i
			menu.handle_input(_key(KEY_ENTER))
			assert_eq(fired.size(), 0, "gesperrt: kein Start")
			return
	pass_test("keine gesperrte Strecke (alle Stufen offen)")
