extends GutTest
## Tests für combo.gd: Faktor, Timer und Punkteberechnung.

const Combo := preload("res://combo.gd")

var combo: Combo


func before_each() -> void:
	combo = Combo.new(5.0)


func test_starts_inactive_with_factor_one() -> void:
	assert_false(combo.active())
	assert_eq(combo.multiplier(), 1)


func test_first_hit_gives_plain_points() -> void:
	assert_eq(combo.hit(10), 10)
	assert_true(combo.active())


func test_multiplier_steps_every_three_events() -> void:
	var expected := [1, 1, 2, 2, 2, 3]   # Faktor nach dem 1., 2., ... 6. Ereignis
	for i in expected.size():
		combo.hit(1)
		assert_eq(combo.multiplier(), expected[i], "nach Ereignis %d" % (i + 1))


func test_multiplier_is_capped() -> void:
	for i in 100:
		combo.hit(1)
	assert_eq(combo.multiplier(), Combo.MAX_MULT)


func test_points_include_multiplier() -> void:
	combo.hit(10)
	combo.hit(10)
	assert_eq(combo.hit(10), 20, "drittes Ereignis hat Faktor ×2")


func test_double_points_doubles_result() -> void:
	assert_eq(combo.hit(10, true), 20)


func test_combo_expires_after_window() -> void:
	combo.hit(5)
	combo.update(4.9)
	assert_true(combo.active())
	combo.update(0.2)
	assert_false(combo.active())
	assert_eq(combo.count, 0)
	assert_eq(combo.multiplier(), 1)


func test_hit_refreshes_the_timer() -> void:
	combo.hit(5)
	combo.update(4.0)
	combo.hit(5)
	assert_almost_eq(combo.fraction(), 1.0, 0.0001)
	combo.update(4.0)
	assert_true(combo.active())


func test_fraction_runs_down() -> void:
	combo.hit(5)
	combo.update(2.5)
	assert_almost_eq(combo.fraction(), 0.5, 0.0001)


func test_reset_clears_everything() -> void:
	combo.hit(5)
	combo.hit(5)
	combo.hit(5)
	combo.reset()
	assert_false(combo.active())
	assert_eq(combo.multiplier(), 1)
	assert_eq(combo.fraction(), 0.0)
