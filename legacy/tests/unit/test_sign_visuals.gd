extends GutTest
const Signs := preload("res://gfx/signs.gd")
const UI := preload("res://ui/style.gd")
const Constants := preload("res://gfx/constants.gd")
const World := preload("res://world.gd")
const Geometry := preload("res://gfx/geometry.gd")

func test_every_billboard_message_fits_its_board_with_actual_font_metrics() -> void:
	for message in Constants.SIGN_JOKES:
		var sign := Signs.build(message[0], message[1], 0)
		var labels := 0
		for child in sign.get_children():
			if child is Label3D:
				labels += 1
				for line in child.text.split("\n"):
					var width: float = child.font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, child.font_size).x * child.pixel_size
					assert_lte(width, 3.751, line)
				assert_false(child.no_depth_test)
				assert_false(child.shaded)
				assert_false(child.double_sided)
		assert_eq(labels, 4, "readable text on each physical face")
		sign.free()

func test_sign_silhouette_stays_clear_on_both_verges_and_in_snow() -> void:
	for biome in 5:
		var sign := Signs.build("Willkommen in", "Alpenpass", biome)
		for side in [-1.0, 1.0]:
			sign.rotation.y = -side * 0.2
			var offset := World.roadside_offset(sign, side * 15.9, 7.5)
			var bounds := Transform3D(sign.basis, Vector3(offset, 0, 0)) * Geometry.local_bounds(sign)
			assert_true(bounds.position.x > 9.5 or bounds.end.x < -9.5)
			var normal := sign.basis.z.normalized()
			assert_gt(normal.dot(Vector3(-side, 0, 1).normalized()), 0.7, "sign faces toward approaching traffic")
		sign.free()

func test_wrapping_preserves_words_and_fits_unbroken_text() -> void:
	var text := "wie Oma beim Parken"
	var wrapped := Signs.wrap_title(text)
	assert_eq(wrapped.replace("\n", " "), text)
	assert_lte(wrapped.split("\n").size(), 2)
	var long_word := "Donaudampfschifffahrtsgesellschaft"
	var size := Signs.fit_text(long_word, 96, 3.75, 0.0064)
	assert_lte(UI.font(true).get_string_size(long_word, HORIZONTAL_ALIGNMENT_LEFT, -1, 96).x * size, 3.751)

func test_sign_clearance_includes_approach_sightline_and_wraps_with_scenery_ring() -> void:
	assert_true(World.sign_sightline_blocked(Vector2(12, -25), Vector2(16, -45)), "foreground tree would hide the sign")
	assert_false(World.sign_sightline_blocked(Vector2(-12, -25), Vector2(16, -45)), "opposite verge stays populated")
	assert_false(World.sign_sightline_blocked(Vector2(16, -65), Vector2(16, -45)), "distant background remains populated")
	assert_true(World.sign_sightline_blocked(Vector2(16, -190), Vector2(16, -15)), "clearance wraps at ring boundary")
