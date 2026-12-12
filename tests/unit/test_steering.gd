extends GutTest
## Tests für steering.gd: Lenkeingang, Gierwinkel, Schleudern, Fliehkraft und Begrenzung.

const Steering := preload("res://steering.gd")
const DT := 1.0 / 60.0

var s: Steering


func before_each() -> void:
	s = Steering.new()


## Mehrere Schritte mit gleichem Eingang; die Seitenposition wird mitgeführt.
func _run(frames: int, dir: float, speed: float = 40.0, x0: float = 0.0, curvature: float = 0.0,
		airborne: bool = false, pointer: float = NAN) -> float:
	var x := x0
	for i in frames:
		s.step(DT, dir, speed, x, airborne, curvature, pointer)
		x = s.x
	return x


func test_no_input_drives_straight() -> void:
	var x := _run(60, 0.0)
	assert_eq(x, 0.0)
	assert_eq(s.yaw, 0.0)


func test_steering_right_moves_right() -> void:
	var x := _run(30, 1.0)
	assert_gt(x, 0.0)
	assert_lt(s.yaw, 0.0, "Einschlag nach rechts = negativer Gierwinkel")


func test_steering_left_moves_left() -> void:
	assert_lt(_run(30, -1.0), 0.0)


func test_steering_is_symmetric() -> void:
	var right := _run(40, 1.0)
	s = Steering.new()
	var left := _run(40, -1.0)
	assert_almost_eq(right, -left, 0.0001)


func test_input_builds_up_gradually() -> void:
	s.step(DT, 1.0, 40.0, 0.0, false, 0.0)
	assert_gt(s.steer_in, 0.0)
	assert_lt(s.steer_in, 1.0)
	_run(60, 1.0)
	assert_almost_eq(s.steer_in, 1.0, 0.0001)


func test_released_steering_returns_to_center() -> void:
	_run(60, 1.0)
	_run(120, 0.0)
	assert_almost_eq(s.steer_in, 0.0, 0.0001)
	assert_almost_eq(s.yaw, 0.0, 0.0001)


func test_yaw_never_exceeds_maximum() -> void:
	_run(200, 1.0, 10.0)
	assert_true(absf(s.yaw) <= s.max_yaw + 0.0001)


func test_high_speed_reduces_steering_angle() -> void:
	_run(120, 1.0, s.min_speed)
	var slow := absf(s.yaw)
	s = Steering.new()
	_run(120, 1.0, s.max_speed * 1.5)
	assert_lt(absf(s.yaw), slow)


func test_guard_rail_limits_position() -> void:
	var x := _run(600, 1.0, 40.0)
	assert_almost_eq(x, s.limit, 0.0001)
	x = _run(1200, -1.0, 40.0, x)
	assert_almost_eq(x, -s.limit, 0.0001)


func test_driving_into_the_wall_straightens_the_car() -> void:
	_run(600, 1.0, 40.0)
	s.step(DT, 1.0, 40.0, s.limit, false, 0.0)
	var before := absf(s.yaw)
	_run(120, 1.0, 40.0, s.limit)
	assert_true(absf(s.yaw) <= before)


func test_centrifugal_force_pushes_outward() -> void:
	assert_lt(_run(30, 0.0, 40.0, 0.0, 0.004), 0.0, "Rechtskurve drückt nach links")
	s = Steering.new()
	assert_gt(_run(30, 0.0, 40.0, 0.0, -0.004), 0.0)


func test_hit_kick_pushes_sideways_and_decays() -> void:
	s.hit_kick = 17.0
	s.step(DT, 0.0, 40.0, 0.0, false, 0.0)
	assert_gt(s.x, 0.0)
	_run(60, 0.0)
	assert_eq(s.hit_kick, 0.0)


func test_no_slide_at_low_speed() -> void:
	_run(120, 1.0, 20.0)
	assert_eq(s.slide_x, 0.0)
	assert_eq(s.speed_drag, 0.0)


func test_hard_steering_at_high_speed_causes_slide_and_drag() -> void:
	s.steer_damp = 0.0   # voller Einschlag auch bei Tempo
	_run(120, 1.0, 100.0)
	assert_gt(absf(s.slide_x), 0.5)
	assert_gt(s.speed_drag, 0.0)


func test_slide_direction_follows_the_turn() -> void:
	s.steer_damp = 0.0
	_run(120, 1.0, 100.0)
	assert_gt(s.slide_x, 0.0, "Rechtskurve schleudert nach rechts")


func test_no_slide_in_the_air() -> void:
	s.steer_damp = 0.0
	_run(120, 1.0, 100.0, 0.0, 0.0, true)
	assert_eq(s.slide_x, 0.0)


func test_air_control_is_weaker() -> void:
	var ground := _run(30, 1.0, 40.0)
	s = Steering.new()
	var air := _run(30, 1.0, 40.0, 0.0, 0.0, true)
	assert_lt(absf(air), absf(ground))


func test_pointer_steers_toward_target_position() -> void:
	var x := _run(120, 0.0, 40.0, 0.0, 0.0, false, 1.0)
	assert_gt(x, 0.5, "Zeiger ganz rechts zieht nach rechts")
	s = Steering.new()
	assert_lt(_run(120, 0.0, 40.0, 0.0, 0.0, false, -1.0), -0.5)


func test_keyboard_overrides_pointer() -> void:
	var x := _run(60, -1.0, 40.0, 0.0, 0.0, false, 1.0)
	assert_lt(x, 0.0)


func test_body_pose_follows_yaw() -> void:
	s.yaw = 0.3
	s.slide_x = 0.0
	assert_almost_eq(s.body_yaw(), 0.3, 0.0001)
	assert_almost_eq(s.body_roll(), -0.036, 0.0001)
	s.slide_x = 5.0
	assert_almost_eq(s.body_yaw(), 0.0, 0.0001, "Heck bricht aus: stärker eindrehen als die Fahrtrichtung")


func test_tight_curves_push_less_than_linear() -> void:
	assert_eq(Steering.soft_curvature(0.002), 0.002, "normale Kurven unverändert")
	assert_almost_eq(Steering.soft_curvature(0.0045), 0.0025 + 0.002 * 0.4, 0.000001)
	assert_almost_eq(Steering.soft_curvature(-0.0045), -(0.0025 + 0.002 * 0.4), 0.000001)
