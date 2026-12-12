extends GutTest
## Dorf-Umgebung: Bauten, Ortsdurchfahrten und Strecken.

const Gfx := preload("res://gfx.gd")
const Village := preload("res://gfx/village.gd")
const World := preload("res://world.gd")
const Tracks := preload("res://tracks.gd")

var _biome := 0


func before_each() -> void:
	_biome = Gfx.biome
	Gfx.biome = Gfx.BIOME_VILLAGE


func after_each() -> void:
	Gfx.biome = _biome


func test_villages_alternate_with_open_land() -> void:
	assert_false(World.village_at(0.0), "Start auf freiem Land")
	assert_true(World.village_at(World.VILLAGE_FIRST + 10.0))
	assert_false(World.village_at(World.VILLAGE_FIRST + World.VILLAGE_LEN + 10.0))
	assert_true(World.village_at(World.VILLAGE_FIRST + World.VILLAGE_PERIOD + 10.0), "nächster Ort")
	assert_eq(World.village_index(World.VILLAGE_FIRST + World.VILLAGE_PERIOD + 10.0), 1)


func test_buildings_are_merged_and_report_their_footprint() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for kind in ["fhouse", "barn", "church"]:
		var n := Gfx.scenery_item(rng, kind)
		assert_true(n.has_meta("hw") and n.has_meta("hd"), kind)
		assert_lte(n.get_child_count(), 4, "%s: zu wenigen Meshes verschmolzen" % kind)
		n.free()


func test_every_village_kind_builds() -> void:
	var rng := RandomNumberGenerator.new()
	for kind in Village.KINDS:
		if kind == "ortsschild":
			continue
		var n := Gfx.scenery_item(rng, kind)
		assert_not_null(n, kind)
		n.free()
	var s := Village.ortsschild("Kleinhausen", true)
	assert_gt(s.get_child_count(), 2)
	s.free()


func test_three_village_tracks_with_rising_difficulty() -> void:
	var village: Array = []
	for tr in Tracks.LIST:
		if int(tr["biome"]) == Gfx.BIOME_VILLAGE:
			village.append(tr)
	assert_eq(village.size(), 3)
	for i in range(1, village.size()):
		assert_gt(float(village[i]["d1"]), float(village[i - 1]["d1"]), "schwerer als die vorige")
		assert_gt(float(village[i]["gold"]), float(village[i - 1]["gold"]), "länger als die vorige")
