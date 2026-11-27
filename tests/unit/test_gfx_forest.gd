extends GutTest
## Tests für die Wald-Requisiten (Baumstumpf, umgestürzter Stamm) und das Windschwanken der Blätter.

const Gfx := preload("res://gfx.gd")

var _old_biome := 0


func before_each() -> void:
	_old_biome = Gfx.biome
	Gfx.biome = 0


func after_each() -> void:
	Gfx.biome = _old_biome


func test_stump_is_a_low_mesh_with_a_light_cut() -> void:
	for i in 4:
		var m: ArrayMesh = Gfx._stump_mesh(900 + i * 7)
		var sz := m.get_aabb().size
		assert_between(sz.y, 0.3, 1.1, "Stumpf %d: niedrig" % i)
		assert_between(sz.x, 0.5, 1.5, "Stumpf %d: Durchmesser" % i)


func test_log_is_long_and_lies_on_the_ground() -> void:
	for i in 4:
		var m: ArrayMesh = Gfx._log_mesh(950 + i * 11)
		var bb := m.get_aabb()
		assert_between(bb.size.x, 2.8, 5.0, "Stamm %d: Länge" % i)
		assert_lt(bb.position.y, 0.2, "Stamm %d: liegt am Boden" % i)
		assert_lt(bb.size.y, 1.6, "Stamm %d: bleibt flach" % i)


func test_scenery_item_builds_stumps_and_logs_with_a_view_limit() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for kind in ["stump", "log"]:
		var item := Gfx.scenery_item(rng, kind) as MeshInstance3D
		autofree(item)
		assert_not_null(item, kind)
		assert_not_null(item.mesh, kind)
		assert_gt(item.visibility_range_end, 0.0, kind)


func test_forest_has_more_tree_variants() -> void:
	assert_gte(Gfx.PINE_VARIANTS, 10)
	assert_gte(Gfx.LEAF_VARIANTS, 12)
	assert_gte(Gfx.BIRCH_VARIANTS, 5)


func test_foliage_shader_sways_in_the_wind() -> void:
	assert_true(Gfx.FOLIAGE_SHADER.contains("void vertex()"))
	assert_true(Gfx.FOLIAGE_SHADER.contains("uniform float wind"))
