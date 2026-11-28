extends GutTest
## Tests für die Stadt-Kreuzungen: Lage entlang der Strecke und die Bauteile am Straßenstück.

const World := preload("res://world.gd")
const Gfx := preload("res://gfx.gd")

var _saved_biome := 0
var world


func before_each() -> void:
	_saved_biome = Gfx.biome
	Gfx.biome = 3
	var host := {"rng": RandomNumberGenerator.new(), "ROAD_HALF": 7.5, "SEG_LEN": 8.0, "SEG_COUNT": 32}
	world = World.new(host)


func after_each() -> void:
	Gfx.biome = _saved_biome


func test_crossings_repeat_with_the_period() -> void:
	assert_almost_eq(world.city_x_dist(World.CITY_X_OFF), 0.0, 0.001)
	assert_almost_eq(world.city_x_dist(World.CITY_X_OFF + World.CITY_X_PERIOD), 0.0, 0.001)
	assert_almost_eq(world.city_x_dist(World.CITY_X_OFF + 3.0 * World.CITY_X_PERIOD + 5.0), 5.0, 0.001)


func test_distance_is_the_nearest_crossing_in_both_directions() -> void:
	assert_almost_eq(world.city_x_dist(World.CITY_X_OFF + World.CITY_X_PERIOD - 20.0), 20.0, 0.001)
	assert_almost_eq(world.city_x_dist(World.CITY_X_OFF + 20.0), 20.0, 0.001)


func test_no_crossing_before_the_first_one() -> void:
	assert_almost_eq(world.city_x_dist(0.0), World.CITY_X_OFF, 0.001, "der Start liegt vor der ersten Kreuzung")


func test_road_piece_has_hidden_crossing_and_visible_sidewalk() -> void:
	var road := Gfx.make_road_piece(8.0, 7.5, 3)
	assert_true(road.has_meta("xing"))
	assert_true(road.has_meta("sidew"))
	assert_false((road.get_meta("xing") as Node3D).visible, "Kreuzung zunächst verborgen")
	assert_true((road.get_meta("sidew") as Node3D).visible, "Gehweg sichtbar")
	road.free()


func test_zebra_piece_keeps_its_own_group() -> void:
	var road := Gfx.make_road_piece(8.0, 7.5, 5)
	assert_true(road.has_meta("zebra"))
	var plain := Gfx.make_road_piece(8.0, 7.5, 4)
	assert_false(plain.has_meta("zebra"))
	road.free()
	plain.free()


func test_crossing_is_merged_into_few_meshes() -> void:
	var road := Gfx.make_road_piece(8.0, 7.5, 3)
	var xing: Node3D = road.get_meta("xing")
	assert_lt(xing.get_child_count(), 4, "zusammengefasst, nicht Dutzende Einzelteile")
	road.free()


func test_other_environments_have_no_crossing_nodes() -> void:
	Gfx.biome = 0
	var road := Gfx.make_road_piece(8.0, 7.5, 3)
	assert_false(road.has_meta("xing"))
	road.free()
