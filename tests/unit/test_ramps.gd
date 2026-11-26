extends GutTest
## Tests für die reine Geometrie in ramps.gd: Oberflächenhöhe und Fortschritt auf der Rampe.

const Ramps := preload("res://ramps.gd")

# Rampe bei x = 1, Mitte bei z = -20, Breite ±2, Länge 6, Höhe 1,6
const RX := 1.0
const RZ := -20.0
const W := 2.0
const LEN := 6.0
const H := 1.6


func _h(x: float, z: float) -> float:
	return Ramps.surface_height(RX, RZ, W, LEN, H, x, z)


func test_progress_runs_from_zero_to_one() -> void:
	assert_almost_eq(Ramps.progress(-LEN * 0.5, LEN), 0.0, 0.0001)
	assert_almost_eq(Ramps.progress(0.0, LEN), 0.5, 0.0001)
	assert_almost_eq(Ramps.progress(LEN * 0.5, LEN), 1.0, 0.0001)


func test_surface_is_zero_at_the_front_edge() -> void:
	# vorderer Rand (zum Auto hin) liegt bei z = RZ + LEN/2
	assert_almost_eq(_h(RX, RZ + LEN * 0.5), 0.0, 0.0001)


func test_surface_rises_toward_the_far_end() -> void:
	assert_almost_eq(_h(RX, RZ), H * 0.5, 0.0001, "Mitte der Rampe")
	assert_almost_eq(_h(RX, RZ - LEN * 0.5), H, 0.0001, "Ende")


func test_surface_is_flat_across_the_width() -> void:
	assert_almost_eq(_h(RX - 1.5, RZ), _h(RX + 1.5, RZ), 0.0001)


func test_no_surface_beside_the_ramp() -> void:
	assert_eq(_h(RX + W, RZ), 0.0)
	assert_eq(_h(RX - W - 0.1, RZ), 0.0)


func test_no_surface_before_or_after_the_ramp() -> void:
	assert_eq(_h(RX, RZ + LEN), 0.0)
	assert_eq(_h(RX, RZ - LEN), 0.0)
