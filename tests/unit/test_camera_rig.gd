extends GutTest
## Tests der reinen Berechnung in camera_rig.gd.

const CameraRig := preload("res://camera_rig.gd")


func test_fov_grows_with_speed() -> void:
	assert_almost_eq(CameraRig.fov_target(15.0, 15.0, 105.0, false), 68.0, 0.0001)
	assert_almost_eq(CameraRig.fov_target(105.0, 15.0, 105.0, false), 82.0, 0.0001)
	assert_almost_eq(CameraRig.fov_target(60.0, 15.0, 105.0, false), 75.0, 0.0001)


func test_fov_is_clamped() -> void:
	assert_almost_eq(CameraRig.fov_target(0.0, 15.0, 105.0, false), 68.0, 0.0001)
	assert_almost_eq(CameraRig.fov_target(500.0, 15.0, 105.0, false), 82.0, 0.0001)


func test_turbo_widens_fov() -> void:
	assert_almost_eq(CameraRig.fov_target(60.0, 15.0, 105.0, true) - CameraRig.fov_target(60.0, 15.0, 105.0, false), 14.0, 0.0001)
