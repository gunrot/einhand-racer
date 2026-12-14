extends GutTest
## Tests für flight.gd: Absprung, Flugbahn, Salto-Drehung und Landungsbewertung.

const Flight := preload("res://flight.gd")
const G := 22.0
const RATE := 6.0
const DT := 1.0 / 60.0

var f: Flight


func before_each() -> void:
	f = Flight.new()


## Simuliert bis zur Landung (max. 10 s) und gibt die Anzahl Schritte zurück.
func _fly(flip_dir: float = 0.0) -> int:
	var n := 0
	while n < 600:
		n += 1
		if f.step(DT, G, flip_dir, RATE):
			break
	return n


func test_starts_on_the_ground() -> void:
	assert_false(f.airborne)
	assert_eq(f.height, 0.0)


func test_step_on_the_ground_does_nothing() -> void:
	assert_false(f.step(DT, G, 1.0, RATE))
	assert_eq(f.height, 0.0)
	assert_eq(f.flip_ang, 0.0)


func test_launch_sets_state() -> void:
	f.flip_ang = 3.0
	f.launch(8.0)
	assert_true(f.airborne)
	assert_eq(f.vy, 8.0)
	assert_eq(f.time, 0.0)
	assert_eq(f.flip_ang, 0.0)


func test_rises_then_falls_and_lands() -> void:
	f.height = 1.0   # Absprunghöhe der Rampe
	f.launch(8.0)
	var peak := 0.0
	var landed := false
	for i in 600:
		landed = f.step(DT, G, 0.0, RATE)
		peak = maxf(peak, f.height)
		if landed:
			break
	assert_true(landed)
	assert_gt(peak, 1.0, "steigt über die Rampe hinaus")
	assert_false(f.airborne)
	assert_eq(f.height, 0.0)
	assert_eq(f.vy, 0.0)


func test_higher_launch_means_longer_flight() -> void:
	f.height = 1.0
	f.launch(6.0)
	var short := _fly()
	f = Flight.new()
	f.height = 1.0
	f.launch(12.0)
	var long := _fly()
	assert_gt(long, short)


func test_flight_time_is_tracked_and_pays_bonus() -> void:
	f.height = 1.0
	f.launch(8.0)
	_fly()
	assert_gt(f.time, 0.3)
	assert_eq(f.flight_bonus(), int(f.time * 25.0))
	f.launch(8.0)
	f.crest = true
	_fly()
	assert_eq(f.flight_bonus(), 0, "Kuppen-Hüpfer geben keine Flugpunkte")


func test_flip_input_builds_rotation_gradually() -> void:
	f.height = 5.0
	f.launch(0.0)
	f.step(DT, G, -1.0, RATE)
	assert_lt(f.flip_vel, 0.0)
	assert_gt(f.flip_vel, -RATE, "Drehgeschwindigkeit baut sich auf, springt nicht")
	for i in 30:
		f.step(DT, G, -1.0, RATE)
	assert_almost_eq(f.flip_vel, -RATE, 0.0001)
	assert_lt(f.flip_ang, 0.0, "vorwärts = negativer Winkel")


func test_without_input_car_rotates_back_onto_wheels() -> void:
	f.height = 50.0
	f.launch(0.0)
	f.flip_ang = 0.4
	for i in 60:
		f.step(DT, G, 0.0, RATE)
	assert_almost_eq(f.flip_ang, 0.0, 0.0001)


func test_bounce_lifts_without_lowering() -> void:
	f.height = 2.0
	f.bounce(1.35, 11.0)
	assert_eq(f.height, 2.0)
	assert_eq(f.vy, 11.0)
	f.height = 0.5
	f.bounce(1.35, 11.0)
	assert_eq(f.height, 1.35)


func test_follow_ground() -> void:
	f.follow_ground(1.7)
	assert_eq(f.height, 1.7)


func test_clean_landing_without_flip() -> void:
	var res := f.landing(0.8)
	assert_true(res["clean"])
	assert_eq(res["flips"], 0)


func test_clean_landing_after_full_flips() -> void:
	f.flip_ang = TAU * 2.0 + 0.1
	var res := f.landing(0.8)
	assert_true(res["clean"])
	assert_eq(res["flips"], 2)
	assert_almost_eq(res["offset"], 0.1, 0.0001)


func test_backward_flips_count_too() -> void:
	f.flip_ang = -TAU
	assert_eq(f.landing(0.8)["flips"], 1)


func test_bad_landing_is_detected() -> void:
	f.flip_ang = PI   # auf dem Dach
	var res := f.landing(0.8)
	assert_false(res["clean"])
	assert_almost_eq(absf(res["offset"]), PI, 0.0001)


func test_landing_tolerance_boundary() -> void:
	f.flip_ang = 0.7
	assert_true(f.landing(0.8)["clean"])
	f.flip_ang = 0.9
	assert_false(f.landing(0.8)["clean"])


func test_landing_resets_rotation() -> void:
	f.flip_ang = 5.0
	f.flip_vel = 3.0
	f.landing(0.8)
	assert_eq(f.flip_ang, 0.0)
	assert_eq(f.flip_vel, 0.0)


func test_salto_points_grow_quadratically() -> void:
	assert_eq(Flight.salto_points(1), 100)
	assert_eq(Flight.salto_points(2), 400)
	assert_eq(Flight.salto_points(3), 900)


# ---------------------------------------------------------------- Überschlag
func test_no_crash_at_start() -> void:
	assert_false(f.crashing())


func test_crash_starts_and_ticks_down() -> void:
	f.start_crash(0.9, -1.3)
	assert_true(f.crashing())
	assert_almost_eq(f.crash_progress(0.9), 0.0, 0.0001)
	f.tick_crash(0.45)
	assert_almost_eq(f.crash_progress(0.9), 0.5, 0.0001)
	f.tick_crash(1.0)
	assert_false(f.crashing())
	assert_eq(f.crash_t, 0.0)


func test_crash_rotation_goes_from_start_angle_to_full_turn() -> void:
	f.start_crash(1.0, -1.3)
	assert_almost_eq(f.crash_rotation(1.0), -1.3, 0.0001)
	f.tick_crash(1.0)   # Ende des Überschlags
	f.crash_t = 0.0001
	assert_almost_eq(f.crash_rotation(1.0), -TAU, 0.01)


func test_crash_direction_follows_start_angle_sign() -> void:
	f.start_crash(1.0, 0.8)
	f.tick_crash(0.5)
	assert_gt(f.crash_rotation(1.0), 0.8, "positiver Start dreht weiter ins Positive")


func test_crash_hop_peaks_in_the_middle() -> void:
	f.start_crash(1.0, 1.0)
	assert_almost_eq(f.crash_hop(1.0), 0.0, 0.0001)
	f.tick_crash(0.5)
	assert_almost_eq(f.crash_hop(1.0), 1.2, 0.0001)


func test_launch_cancels_a_running_crash() -> void:
	f.start_crash(0.9, 1.0)
	f.launch(8.0)
	assert_false(f.crashing())


func test_held_gas_at_takeoff_does_not_start_a_salto() -> void:
	var f := Flight.new()
	f.launch(9.0)
	assert_eq(f.filter_flip(-1.0), 0.0, "↑ gehalten seit dem Absprung: kein Salto")
	assert_eq(f.filter_flip(-1.0), 0.0)
	assert_eq(f.filter_flip(0.0), 0.0, "losgelassen")
	assert_eq(f.filter_flip(-1.0), -1.0, "neu gedrückt: jetzt dreht das Auto")
	assert_eq(f.filter_flip(1.0), 1.0, "auch rückwärts")


func test_no_input_at_takeoff_allows_a_salto_right_away() -> void:
	var f := Flight.new()
	f.launch(9.0)
	assert_eq(f.filter_flip(0.0), 0.0)
	assert_eq(f.filter_flip(1.0), 1.0)


func test_every_launch_disarms_the_flip_input_again() -> void:
	var f := Flight.new()
	f.launch(9.0)
	f.filter_flip(0.0)
	f.launch(9.0)
	assert_eq(f.filter_flip(-1.0), 0.0, "neuer Absprung mit gehaltener Taste")
