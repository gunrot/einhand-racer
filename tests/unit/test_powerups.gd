extends GutTest
## Tests für powerups.gd: Countdown der Effekte, Zeitlupe in echten Sekunden, HUD-Daten.

const Powerups := preload("res://powerups.gd")

var p: Powerups


func before_each() -> void:
	p = Powerups.new()


func test_starts_with_everything_off() -> void:
	assert_false(p.any_active())
	assert_eq(p.safe_time(), 0.0)
	assert_eq(p.bars().size(), 0)
	assert_eq(p.status_text(), "")


func test_timers_count_down_and_stop_at_zero() -> void:
	p.turbo = 1.0
	p.shield = 0.5
	p.double_pts = 2.0
	p.magnet = 0.2
	p.ghost = 0.3
	p.invuln = 0.1
	p.update(0.4)
	assert_almost_eq(p.turbo, 0.6, 0.0001)
	assert_almost_eq(p.shield, 0.1, 0.0001)
	assert_almost_eq(p.double_pts, 1.6, 0.0001)
	assert_eq(p.magnet, 0.0)
	assert_eq(p.ghost, 0.0)
	assert_eq(p.invuln, 0.0)


func test_timers_never_go_negative() -> void:
	p.turbo = 0.05
	p.update(10.0)
	assert_eq(p.turbo, 0.0)


func test_slow_motion_counts_in_real_seconds() -> void:
	p.slow = 1.0
	# bei Zeitlupe 0,5 ist ein Spiel-Delta von 0,05 in Wirklichkeit 0,1 s
	p.update(0.05, 0.5)
	assert_almost_eq(p.slow, 0.9, 0.0001)


func test_slow_end_is_reported_once() -> void:
	p.slow = 0.1
	assert_false(p.update(0.05, 1.0))
	assert_true(p.update(0.06, 1.0), "Zeitlupe endet in diesem Schritt")
	assert_false(p.update(0.06, 1.0), "danach nicht noch einmal")


func test_slow_with_tiny_time_scale_does_not_divide_by_zero() -> void:
	p.slow = 1.0
	p.update(0.01, 0.0)
	assert_lt(p.slow, 1.0)
	assert_gt(p.slow, 0.0)


func test_safe_time_is_the_longest_protection() -> void:
	p.invuln = 1.0
	p.ghost = 3.0
	p.shield = 2.0
	p.turbo = 0.5
	assert_eq(p.safe_time(), 3.0)


func test_magnet_double_and_slow_do_not_protect() -> void:
	p.magnet = 5.0
	p.double_pts = 5.0
	p.slow = 5.0
	assert_eq(p.safe_time(), 0.0)


func test_bars_list_active_effects_with_name_time_color() -> void:
	p.turbo = 2.0
	p.ghost = 1.0
	var bars := p.bars()
	assert_eq(bars.size(), 2)
	assert_eq(bars[0][0], "TURBO")
	assert_eq(bars[0][1], 2.0)
	assert_true(bars[0][2] is Color)
	assert_eq(bars[1][0], "GEIST")


func test_invuln_has_no_bar() -> void:
	p.invuln = 2.0
	assert_eq(p.bars().size(), 0)


func test_status_text_shows_protection_line() -> void:
	p.shield = 3.0
	var t := p.status_text()
	assert_string_contains(t, "SCHILD 3.0 s")
	assert_string_contains(t, "UNVERLETZLICH 3.0 s")


func test_any_active() -> void:
	p.magnet = 1.0
	assert_true(p.any_active())
	p.invuln = 1.0
	p.magnet = 0.0
	assert_false(p.any_active(), "Unverletzlichkeit allein zählt nicht als Powerup")


func test_clear_turns_everything_off() -> void:
	p.turbo = 1.0
	p.shield = 1.0
	p.double_pts = 1.0
	p.magnet = 1.0
	p.slow = 1.0
	p.ghost = 1.0
	p.invuln = 1.0
	p.clear()
	assert_false(p.any_active())
	assert_eq(p.safe_time(), 0.0)
