extends GutTest
## Tests der reinen Berechnungen in sky3d_link.gd (Dunkelheit und Horizontfarbe).

const Link := preload("res://sky3d_link.gd")


func test_darkness_day_and_night() -> void:
	assert_eq(Link.darkness(1.0), 0.0)       # Sonne hoch
	assert_eq(Link.darkness(-0.5), 1.0)      # Sonne tief unter dem Horizont
	assert_eq(Link.darkness(0.05), 0.0)      # Schwelle: ab hier beginnt die Dämmerung


func test_darkness_is_monotonic_while_sun_sinks() -> void:
	var prev := -1.0
	for a in [0.4, 0.2, 0.1, 0.0, -0.1, -0.2]:
		var d := Link.darkness(a)
		assert_true(d >= prev)
		prev = d


func test_haze_equals_day_and_night_colors_at_the_ends() -> void:
	var day := Vector3(0.8, 0.7, 0.6)
	var night := Vector3(0.05, 0.08, 0.18)
	assert_true(Link.haze_color(day, night, 0.0).is_equal_approx(day))
	assert_true(Link.haze_color(day, night, 1.0).is_equal_approx(night))


func test_haze_gets_warm_at_dusk() -> void:
	var day := Vector3(0.8, 0.7, 0.6)
	var night := Vector3(0.05, 0.08, 0.18)
	var mid := Link.haze_color(day, night, 0.5)
	var plain := day.lerp(night, 0.5)
	assert_gt(mid.x, plain.x)   # mehr Rot
	assert_lt(mid.z, plain.z)   # weniger Blau


func test_golden_hour_only_when_sun_is_low_but_up() -> void:
	assert_eq(Link.golden_hour(1.0), 0.0)     # Mittag
	assert_eq(Link.golden_hour(-0.5), 0.0)    # Nacht
	assert_gt(Link.golden_hour(0.15), 0.0)    # tiefe Sonne
	assert_true(Link.golden_hour(0.05) <= 1.0)


func test_elevation_from_sky3d_zenith_angle() -> void:
	assert_almost_eq(Link.elevation(0.0), PI * 0.5, 0.0001)          # Zenit
	assert_almost_eq(Link.elevation(PI * 0.5), 0.0, 0.0001)          # Horizont
	assert_almost_eq(Link.elevation(-PI * 0.5), 0.0, 0.0001)         # Horizont (andere Seite)
	assert_true(Link.elevation(2.5) < 0.0)                           # unter dem Horizont
	assert_eq(Link.darkness(Link.elevation(0.3)), 0.0)               # Sonne hoch = Tag
	assert_eq(Link.darkness(Link.elevation(2.6)), 1.0)               # Sonne weit darunter = Nacht


func test_ground_color_unchanged_in_dry_weather() -> void:
	var base := Color(0.72, 0.56, 0.38)
	assert_eq(Link.ground_for(base, false), base)


func test_ground_color_darker_and_greyer_in_rain() -> void:
	var base := Color(0.72, 0.56, 0.38)
	var wet := Link.ground_for(base, true)
	assert_true(wet.r < base.r and wet.g < base.g and wet.b < base.b, "dunkler")
	assert_true((wet.r - wet.b) < (base.r - base.b), "grauer (weniger Farbabstand)")


func test_lamp_level_is_on_at_dusk_and_in_rain_but_off_in_dry_daylight() -> void:
	assert_eq(Link.lamp_level(0.0, 0.0, false), 0.0, "trockener Tag: aus")
	assert_gt(Link.lamp_level(0.0, 1.0, false), 0.3, "tiefe Sonne: an")
	assert_gt(Link.lamp_level(0.0, 0.0, true), 0.3, "Regen: an")
	assert_eq(Link.lamp_level(1.0, 1.0, true), 1.0, "Nacht: voll")
