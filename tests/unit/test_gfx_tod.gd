extends GutTest
## Tageszeit (Morgen, Tag, Abend, Nacht) in gfx.gd: night folgt tod, Sky3D-Uhrzeit, Stimmungsstärke.

const Gfx := preload("res://gfx.gd")

var _tod := 1
var _night := false
var _rain := false


func before_each() -> void:
	_tod = Gfx.tod
	_night = Gfx.night
	_rain = Gfx.rain
	Gfx.rain = false


func after_each() -> void:
	Gfx.tod = _tod
	Gfx.night = _night
	Gfx.rain = _rain


func test_night_follows_tod() -> void:
	for t in 4:
		Gfx.set_tod(t)
		assert_eq(Gfx.night, t == Gfx.TOD_NIGHT, "tod %d" % t)


func test_set_tod_is_clamped() -> void:
	Gfx.set_tod(9)
	assert_eq(Gfx.tod, Gfx.TOD_NIGHT)
	Gfx.set_tod(-3)
	assert_eq(Gfx.tod, Gfx.TOD_MORNING)


func test_sky3d_clock_matches_time_of_day() -> void:
	Gfx.set_tod(Gfx.TOD_MORNING)
	assert_almost_eq(Gfx.sky3d_start_time(), 6.6, 0.01)
	Gfx.set_tod(Gfx.TOD_DAY)
	assert_almost_eq(Gfx.sky3d_start_time(), 14.0, 0.01)
	Gfx.set_tod(Gfx.TOD_EVENING)
	assert_almost_eq(Gfx.sky3d_start_time(), 17.4, 0.01)
	Gfx.set_tod(Gfx.TOD_NIGHT)
	assert_almost_eq(Gfx.sky3d_start_time(), 0.5, 0.01)


func test_dusk_only_in_morning_and_evening_weaker_in_rain() -> void:
	Gfx.set_tod(Gfx.TOD_DAY)
	assert_eq(Gfx.dusk_amount(), 0.0)
	Gfx.set_tod(Gfx.TOD_NIGHT)
	assert_eq(Gfx.dusk_amount(), 0.0)
	Gfx.set_tod(Gfx.TOD_EVENING)
	var dry := Gfx.dusk_amount()
	Gfx.rain = true
	assert_gt(dry, Gfx.dusk_amount())
	assert_gt(Gfx.dusk_amount(), 0.0)


func test_sky3d_default_follows_addon_presence() -> void:
	assert_eq(Gfx.sky3d, ResourceLoader.exists(Gfx.SKY3D_PATH))
