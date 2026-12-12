extends GutTest
## Tests der reinen Berechnung in camera_rig.gd.

const CameraRig := preload("res://camera_rig.gd")


func test_fov_grows_with_speed() -> void:
	assert_almost_eq(CameraRig.fov_target(15.0, 15.0, 105.0, false), 58.0, 0.0001)
	assert_almost_eq(CameraRig.fov_target(105.0, 15.0, 105.0, false), 70.0, 0.0001)
	assert_almost_eq(CameraRig.fov_target(60.0, 15.0, 105.0, false), 64.0, 0.0001)


func test_fov_is_clamped() -> void:
	assert_almost_eq(CameraRig.fov_target(0.0, 15.0, 105.0, false), 58.0, 0.0001)
	assert_almost_eq(CameraRig.fov_target(500.0, 15.0, 105.0, false), 70.0, 0.0001)


func test_turbo_widens_fov() -> void:
	assert_almost_eq(CameraRig.fov_target(60.0, 15.0, 105.0, true) - CameraRig.fov_target(60.0, 15.0, 105.0, false), 5.0, 0.0001)


func test_speed_blur_only_at_high_speed_and_stronger_with_turbo() -> void:
	assert_eq(CameraRig.speed_blur(20.0, 15.0, 105.0, false), 0.0, "langsam: scharf")
	var fast := CameraRig.speed_blur(105.0, 15.0, 105.0, false)
	assert_gt(fast, 0.3)
	assert_gt(CameraRig.speed_blur(105.0, 15.0, 105.0, true), fast)
	assert_lte(CameraRig.speed_blur(105.0, 15.0, 105.0, true), 1.0)
