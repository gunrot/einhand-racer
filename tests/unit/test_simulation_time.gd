extends GutTest
## Regression: langsame Bilder dürfen keine Simulations- oder Rennzeit verlieren.

const Main := preload("res://main.gd")

class SimulationProbe:
	extends Main
	var elapsed := 0.0
	var largest_step := 0.0
	var calls := 0
	var stop_after_first := false
	var explode_after_first := false

	func _simulate_step(delta: float) -> void:
		elapsed += delta
		largest_step = maxf(largest_step, delta)
		calls += 1
		if stop_after_first:
			game_over = true
		if explode_after_first:
			boom_t = 0.0


func test_low_fps_preserves_full_elapsed_time() -> void:
	var probe := SimulationProbe.new()
	for frame in 20:
		probe._advance_simulation(0.05)
	assert_almost_eq(probe.elapsed, 1.0, 0.000001)
	assert_lte(probe.largest_step, 0.03)
	probe.free()


func test_stall_is_split_without_discarding_time() -> void:
	var probe := SimulationProbe.new()
	probe._advance_simulation(0.5)
	assert_almost_eq(probe.elapsed, 0.5, 0.000001)
	assert_lte(probe.largest_step, 0.03)
	probe.free()


func test_fast_frame_uses_one_step_and_zero_uses_none() -> void:
	var probe := SimulationProbe.new()
	probe._advance_simulation(0.0)
	assert_eq(probe.calls, 0)
	probe._advance_simulation(1.0 / 60.0)
	assert_eq(probe.calls, 1)
	assert_almost_eq(probe.elapsed, 1.0 / 60.0, 0.000001)
	probe.free()


func test_game_over_stops_remaining_steps() -> void:
	var probe := SimulationProbe.new()
	probe.stop_after_first = true
	probe._advance_simulation(0.1)
	assert_eq(probe.calls, 1)
	probe.free()


func test_explosion_stops_remaining_steps() -> void:
	var probe := SimulationProbe.new()
	probe.explode_after_first = true
	probe._advance_simulation(0.1)
	assert_eq(probe.calls, 1)
	probe.free()
