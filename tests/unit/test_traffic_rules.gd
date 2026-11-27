extends GutTest
## Tests für traffic_rules.gd: Dichtestufen und Überholregeln.

const Rules := preload("res://traffic_rules.gd")
const LANES := [-5.0, 0.0, 5.0]


func test_levels_are_clamped() -> void:
	assert_eq(Rules.gap_factor(0), Rules.gap_factor(1))
	assert_eq(Rules.gap_factor(99), Rules.gap_factor(5))
	assert_eq(Rules.max_cars(-3), Rules.max_cars(1))


func test_more_level_means_more_traffic() -> void:
	for l in range(1, Rules.LEVELS):
		assert_true(Rules.gap_factor(l) > Rules.gap_factor(l + 1), "Abstand sinkt mit der Stufe")
		assert_true(Rules.max_cars(l) < Rules.max_cars(l + 1), "Obergrenze steigt mit der Stufe")


func test_wants_overtake_only_when_close_and_faster() -> void:
	assert_true(Rules.wants_overtake(10.0, 40.0, 20.0))
	assert_false(Rules.wants_overtake(30.0, 40.0, 20.0))   # noch zu weit weg
	assert_false(Rules.wants_overtake(10.0, 21.0, 20.0))   # kaum schneller: lohnt nicht


func test_lane_free_checks_zone_and_target_lane() -> void:
	var others := [Vector3(0.0, 0.0, -50.0)]
	assert_false(Rules.lane_free(others, 0.0, -50.0, 10.0, 10.0))   # genau dort
	assert_true(Rules.lane_free(others, 5.0, -50.0, 10.0, 10.0))    # andere Spur
	assert_true(Rules.lane_free(others, 0.0, -80.0, 10.0, 10.0))    # weit weg
	var changing := [Vector3(2.5, 5.0, -50.0)]                       # wechselt gerade nach rechts
	assert_false(Rules.lane_free(changing, 5.0, -50.0, 10.0, 10.0))


func test_neighbour_lanes_at_edge_and_middle() -> void:
	assert_eq(Rules.neighbour_lanes(LANES, -5.0, 0), [0.0])
	assert_eq(Rules.neighbour_lanes(LANES, 5.0, 0), [0.0])
	assert_eq(Rules.neighbour_lanes(LANES, 0.0, 0), [-5.0, 5.0])
	assert_eq(Rules.neighbour_lanes(LANES, 0.0, 1), [5.0, -5.0])
	assert_eq(Rules.neighbour_lanes(LANES, 123.0, 0), [])


func test_hard_level_is_tighter_and_changes_lanes_more() -> void:
	for l in range(1, Rules.LEVELS):
		assert_true(Rules.spawn_spacing(l) >= Rules.spawn_spacing(l + 1), "Abstand beim Erscheinen sinkt nicht")
		assert_true(Rules.pass_pause(l) >= Rules.pass_pause(l + 1), "Überholpause steigt nicht")
	assert_true(Rules.spawn_spacing(5) < Rules.spawn_spacing(3))
	assert_true(Rules.pass_pause(5) < Rules.pass_pause(3))
	assert_eq(Rules.spawn_spacing(99), Rules.spawn_spacing(5))
