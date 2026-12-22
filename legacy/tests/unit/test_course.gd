extends GutTest
## Tests für course.gd: Krümmung, Höhenprofil und Vorausberechnung der Strecke.

const Course := preload("res://course.gd")
const Tracks := preload("res://tracks.gd")

var course: Course


func before_each() -> void:
	course = Course.new()


func test_arrays_are_sized_after_init() -> void:
	assert_eq(course.bend.size(), Course.BEND_N)
	assert_eq(course.slopes.size(), Course.BEND_N)
	assert_eq(course.rise.size(), Course.BEND_N)
	assert_eq(course.grade.size(), Course.BEND_N)


func test_start_is_straight_and_flat() -> void:
	assert_eq(course.curvature(0.0), 0.0)
	assert_eq(course.elevation(0.0), 0.0)


func test_curvature_is_bounded_by_amplitude() -> void:
	# Summe der Faktoren: 0,7 + 0,3 + 0,25 = 1,25
	for s in range(0, 5000, 37):
		assert_true(absf(course.curvature(float(s))) <= course.curve_amp * 1.25 + 0.000001, "s=%d" % s)


func test_curvature_scales_with_amplitude() -> void:
	var s := 1234.0
	var base := course.curvature(s)
	course.curve_amp *= 2.0
	assert_almost_eq(course.curvature(s), base * 2.0, 0.0000001)


func test_alps_have_stronger_curves_and_hills() -> void:
	var s := 1234.0
	var normal_c := course.curvature(s)
	var normal_e := course.hills(s)
	course.biome = Course.ALPS
	assert_almost_eq(course.curvature(s), normal_c * 1.4, 0.0000001)
	assert_almost_eq(course.hills(s), normal_e * 1.6, 0.0000001)
	assert_eq(course.crests(s), 0.0, "in den Alpen keine Kuppen")


func test_elevation_scales_with_hill_amplitude() -> void:
	var s := 777.0
	var base := course.elevation(s)
	course.hill_amp *= 2.0
	assert_almost_eq(course.elevation(s), base * 2.0, 0.0000001)


func test_update_starts_at_zero_offset() -> void:
	course.update(1500.0)
	assert_eq(course.bend[0], 0.0)
	assert_eq(course.slopes[0], 0.0)


func test_rise_is_relative_to_the_car() -> void:
	for dist in [0.0, 120.0, 987.6, 5000.0]:
		course.update(dist)
		assert_almost_eq(course.rise[0], 0.0, 0.00001, "distance=%s" % dist)


func test_update_changes_with_distance() -> void:
	course.update(0.0)
	var flat_end := course.bend[Course.BEND_N - 1]
	course.update(2000.0)
	assert_ne(course.bend[Course.BEND_N - 1], flat_end, "weiter vorn gibt es Kurven")


func test_sample_interpolates_linearly() -> void:
	var arr := PackedFloat32Array()
	arr.resize(Course.BEND_N)
	for i in Course.BEND_N:
		arr[i] = float(i)
	assert_almost_eq(course.sample(arr, 10.0 * Course.BEND_STEP), 10.0, 0.0001)
	assert_almost_eq(course.sample(arr, 0.5 * Course.BEND_STEP), 0.5, 0.0001)


func test_sample_clamps_to_valid_range() -> void:
	var arr := PackedFloat32Array()
	arr.resize(Course.BEND_N)
	for i in Course.BEND_N:
		arr[i] = float(i)
	assert_almost_eq(course.sample(arr, -50.0), 0.0, 0.0001)
	assert_almost_eq(course.sample(arr, 1.0e6), float(Course.BEND_N - 2), 0.0001)


func test_rise_behind_the_car_continues_the_slope() -> void:
	course.grade[0] = 0.1
	assert_almost_eq(course.rise_at(-10.0), -1.0, 0.0001)


func test_track_mode_uses_track_sections() -> void:
	var track: Dictionary = Tracks.LIST[0]
	var starts := Tracks.starts_of(track["sections"])
	course.set_track(track, starts)
	var s := 100.0
	var expected_c := course.curve_amp * Course.TRACK_CURVE * Tracks.curve_val(track["sections"], starts, s)
	var expected_e := Tracks.height_val(track["sections"], starts, s) * course.hill_amp / 12.0
	assert_almost_eq(course.curvature(s), expected_c, 0.0000001)
	assert_almost_eq(course.elevation(s), expected_e, 0.0000001)


func test_alps_bridge_is_level_and_profile_stays_smooth() -> void:
	var track: Dictionary = Tracks.LIST[4]
	course.set_track(track, Tracks.starts_of(track["sections"]))
	course.biome = Course.ALPS
	var a := Course.FEAT_PERIOD + Course.FEAT_OFFSET   # erste Brücke
	var c := course.elevation(a)
	for s in [a, a + 30.0, a + 70.0, a + Course.BRIDGE_LEN]:
		assert_almost_eq(course.elevation(s), c, 0.0001, "Brücke waagerecht bei s=%d" % int(s))
	var prev := course.elevation(a - Course.BRIDGE_RAMP - 50.0)
	var s := a - Course.BRIDGE_RAMP - 49.0
	while s < a + Course.BRIDGE_LEN + Course.BRIDGE_RAMP + 50.0:
		var e := course.elevation(s)
		assert_lt(absf(e - prev), 1.6, "kein Sprung im Höhenprofil bei s=%d" % int(s))
		prev = e
		s += 1.0
	assert_almost_eq(course.elevation(a + Course.BRIDGE_LEN + Course.BRIDGE_RAMP + 5.0), course.raw_elevation(a + Course.BRIDGE_LEN + Course.BRIDGE_RAMP + 5.0), 0.0001, "danach wieder das ursprüngliche Profil")


func test_bump_is_smooth_and_peaks_in_the_middle() -> void:
	assert_eq(Course.bump(100.0, 100.0, 120.0, 8.0), 0.0)
	assert_eq(Course.bump(220.0, 100.0, 120.0, 8.0), 0.0)
	assert_almost_eq(Course.bump(160.0, 100.0, 120.0, 8.0), 8.0, 0.0001)
	assert_almost_eq(Course.bump(100.5, 100.0, 120.0, 8.0), 0.0, 0.01, "kein Knick am Anfang")


func test_endless_has_crests_and_dips_but_not_at_the_start() -> void:
	assert_true(Course.endless_crest(0).is_empty(), "die ersten Meter bleiben ruhig")
	var ups := 0
	var downs := 0
	for cell in range(1, 60):
		var c := Course.endless_crest(cell)
		if c.is_empty():
			continue
		assert_gte(float(c[0]), cell * Course.CREST_CELL)
		assert_lte(float(c[0]) + float(c[1]), (cell + 1) * Course.CREST_CELL, "bleibt in der eigenen Zelle")
		if float(c[2]) > 0.0:
			ups += 1
		else:
			downs += 1
	assert_gt(ups, 20)
	assert_gt(downs, 3)


func test_track_crest_makes_the_road_drop_away() -> void:
	var track: Dictionary = Tracks.LIST[3]
	course.set_track(track, Tracks.starts_of(track["sections"]))
	var c: Array = track["crests"][0]
	var top := float(c[0]) + float(c[1]) * 0.5
	assert_lt(course.vertical_curvature(top), -0.003, "oben auf der Kuppe krümmt sich die Straße stark nach unten")
	assert_gt(course.crests(top), 5.0)
