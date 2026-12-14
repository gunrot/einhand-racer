extends GutTest
## Dorf- und Kleinstadt-Umgebung: Bauten, Ortsdurchfahrten, Marktplätze, Stadttore und Strecken.

const Gfx := preload("res://gfx.gd")
const Village := preload("res://gfx/village.gd")
const World := preload("res://world.gd")
const Tracks := preload("res://tracks.gd")
const Town := preload("res://gfx/town.gd")
const Coast := preload("res://gfx/coast.gd")
const Autumn := preload("res://gfx/autumn.gd")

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


func test_town_markets_and_gates() -> void:
	assert_false(World.market_at(0.0))
	assert_true(World.market_at(World.MARKET_FIRST + 10.0))
	assert_false(World.market_at(World.MARKET_FIRST + World.MARKET_LEN + 10.0))
	assert_true(World.zone_shown("gasse", 100.0))
	assert_false(World.zone_shown("markt", 100.0))
	assert_true(World.zone_shown("", 100.0), "ohne Schicht immer sichtbar")


func test_town_items_build_and_tracks_exist() -> void:
	Gfx.biome = Gfx.BIOME_TOWN
	var rng := RandomNumberGenerator.new()
	for kind in Town.KINDS:
		var n := Gfx.scenery_item(rng, kind)
		assert_not_null(n, kind)
		n.free()
	var g := Town.gate(7.5)
	assert_gt(g.get_child_count(), 0)
	g.free()
	var town := 0
	for tr in Tracks.LIST:
		if int(tr["biome"]) == Gfx.BIOME_TOWN:
			town += 1
	assert_eq(town, 3)


func test_town_jumps_do_not_fly_into_a_city_gate() -> void:
	for tr in Tracks.LIST:
		if int(tr["biome"]) != Gfx.BIOME_TOWN:
			continue
		for e in tr["events"]:
			if e[1] != "jump":
				continue
			var s := float(e[0])
			var k := floori((s - World.GATE_FIRST) / World.GATE_PERIOD)
			for kk in [k, k + 1]:
				var gate := World.GATE_FIRST + float(kk) * World.GATE_PERIOD
				assert_true(gate < s - 30.0 or gate > s + 300.0, "%s: Sprung bei %d fliegt ins Stadttor bei %d" % [tr["id"], int(s), int(gate)])


func test_coast_road_always_stays_above_the_sea() -> void:
	var Course := load("res://course.gd")
	var c = Course.new()
	c.biome = Gfx.BIOME_COAST
	for s in range(0, 20000, 23):
		assert_gt(c.elevation(float(s)), Coast.SEA_ABS + 6.0, "Endlos: s=%d" % s)
	var n := 0
	for tr in Tracks.LIST:
		if int(tr["biome"]) != Gfx.BIOME_COAST:
			continue
		n += 1
		c.set_track(tr, Tracks.starts_of(tr["sections"]))
		var total: float = Tracks.starts_of(tr["sections"])[tr["sections"].size()]
		for s2 in range(0, int(total), 17):
			assert_gt(c.elevation(float(s2)), Coast.SEA_ABS + 6.0, "%s: s=%d" % [tr["id"], s2])
	assert_eq(n, 3, "drei Küstenstrecken")


func test_coast_items_build() -> void:
	Gfx.biome = Gfx.BIOME_COAST
	var rng := RandomNumberGenerator.new()
	for kind in Coast.KINDS:
		var it := Gfx.scenery_item(rng, kind)
		assert_not_null(it, kind)
		it.free()
	assert_true(World.zone_shown("hafen", World.HARBOR_FIRST + 5.0))
	assert_false(World.zone_shown("kueste", World.HARBOR_FIRST + 5.0))


func test_autumn_items_tracks_and_zones() -> void:
	Gfx.biome = Gfx.BIOME_AUTUMN
	var rng := RandomNumberGenerator.new()
	for kind in Autumn.KINDS + ["fhouse"]:
		var it := Gfx.scenery_item(rng, kind)
		assert_not_null(it, kind)
		it.free()
	assert_true(World.zone_shown("weinberg", World.WINE_FIRST + 5.0))
	assert_false(World.zone_shown("herbstwald", World.WINE_FIRST + 5.0))
	var n := 0
	for tr in Tracks.LIST:
		if int(tr["biome"]) == Gfx.BIOME_AUTUMN:
			n += 1
	assert_eq(n, 3, "drei Herbststrecken")
