extends GutTest
## Ampeln in der Stadt: Phasen, feste Planung je Kreuzung, Haltelinie für den Verkehr.

const TrafficLights := preload("res://traffic_lights.gd")
const City := preload("res://gfx/city.gd")


func test_phase_goes_green_yellow_red_as_you_approach() -> void:
	assert_eq(TrafficLights.phase_for(300.0, true), TrafficLights.GREEN)
	assert_eq(TrafficLights.phase_for(150.0, true), TrafficLights.YELLOW)
	assert_eq(TrafficLights.phase_for(50.0, true), TrafficLights.RED)
	assert_eq(TrafficLights.phase_for(-5.0, true), TrafficLights.RED, "bleibt rot, bis du durch bist")
	assert_eq(TrafficLights.phase_for(50.0, false), TrafficLights.GREEN, "grüne Kreuzung bleibt grün")


func test_red_plan_is_fixed_per_crossing_and_mixed() -> void:
	var reds := 0
	for k in range(1, 41):
		assert_eq(TrafficLights.plan_red(k), TrafficLights.plan_red(k), "gleiche Kreuzung, gleiche Planung")
		if TrafficLights.plan_red(k):
			reds += 1
	assert_gt(reds, 8, "manche Kreuzungen werden rot")
	assert_lt(reds, 32, "aber nicht alle")
	assert_false(TrafficLights.plan_red(0), "die erste Kreuzung bleibt grün")


func test_inactive_outside_the_city_gives_free_way() -> void:
	var tl := TrafficLights.new(_FakeHost.new())
	tl.active = false
	assert_eq(tl.stop_line(), INF)
	tl.active = true
	tl.state = TrafficLights.GREEN
	assert_eq(tl.stop_line(), INF, "bei Grün keine Haltelinie")
	tl.state = TrafficLights.RED
	tl.cross_s = 460.0
	assert_almost_eq(tl.stop_line(), 460.0 - TrafficLights.STOP_BACK, 0.001)


func test_crossing_lamps_switch_with_the_phase() -> void:
	var red: StandardMaterial3D = City._tl_dyn_lamp(0, City.TL_COLORS[0])
	var green: StandardMaterial3D = City._tl_dyn_lamp(2, City.TL_COLORS[2])
	City.set_light_state(TrafficLights.RED)
	assert_gt(red.emission_energy_multiplier, 0.0)
	assert_eq(green.emission_energy_multiplier, 0.0)
	City.set_light_state(TrafficLights.GREEN)
	assert_eq(red.emission_energy_multiplier, 0.0)
	assert_gt(green.emission_energy_multiplier, 0.0)


class _FakeHost:
	extends RefCounted
