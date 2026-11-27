extends GutTest
## Tests für die Entfernungs-Abstufung der Wald-Szenerie: grobe Fernversion der Kiefern, Sichtgrenze fürs Kleinzeug.

const Gfx := preload("res://gfx.gd")

var _old_biome := 0


func before_each() -> void:
	_old_biome = Gfx.biome
	Gfx.biome = 0   # Wald


func after_each() -> void:
	Gfx.biome = _old_biome


func _verts(m: Mesh) -> int:
	var n := 0
	for i in m.get_surface_count():
		n += m.surface_get_array_len(i)
	return n


func test_pine_lod_has_far_fewer_vertices_but_same_size() -> void:
	for i in 6:
		var full: ArrayMesh = Gfx._pine_mesh(100 + i * 17, i % 2 == 0)
		var far: ArrayMesh = Gfx._pine_mesh(100 + i * 17, i % 2 == 0, false, true)
		assert_lt(_verts(far), int(_verts(full) * 0.6), "Variante %d: deutlich weniger Eckpunkte" % i)
		var hf := full.get_aabb().size.y
		var hl := far.get_aabb().size.y
		assert_almost_eq(hl, hf, hf * 0.15, "Variante %d: gleiche Höhe, damit nichts springt" % i)


func test_leaf_tree_lod_keeps_the_crown_but_draws_far_fewer_cards() -> void:
	for kind in [0, 1, 2]:
		var full: ArrayMesh = Gfx._leaf_mesh(200, kind)
		var far: ArrayMesh = Gfx._leaf_mesh(200, kind, true)
		assert_lt(_verts(far), int(_verts(full) * 0.55), "Art %d: deutlich weniger Eckpunkte" % kind)
		var sf := full.get_aabb().size
		var sl := far.get_aabb().size
		assert_almost_eq(sl.y, sf.y, sf.y * 0.15, "Art %d: gleiche Höhe" % kind)
		assert_almost_eq(sl.x, sf.x, sf.x * 0.2, "Art %d: gleiche Breite" % kind)


func test_leaf_and_birch_items_have_a_far_version_too() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for kind in ["leaf", "birch"]:
		var item := Gfx.scenery_item(rng, kind)
		autofree(item)
		assert_eq((item as GeometryInstance3D).visibility_range_end, Gfx.PINE_LOD_DIST, kind)
		assert_eq(item.get_child_count(), 1, kind)


func test_pine_item_switches_to_the_far_mesh_at_the_lod_distance() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var item := Gfx.scenery_item(rng, "pine")
	autofree(item)
	assert_eq(item.visibility_range_end, Gfx.PINE_LOD_DIST)
	assert_eq(item.get_child_count(), 1)
	var far := item.get_child(0) as MeshInstance3D
	assert_not_null(far)
	assert_eq(far.visibility_range_begin, Gfx.PINE_LOD_DIST, "Fernversion beginnt genau dort, wo die Nahversion endet")
	assert_eq(far.visibility_range_end, 0.0, "Fernversion hat keine Obergrenze")


func test_small_plants_have_a_view_limit() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for kind in ["fern", "flower", "mushroom", "bush"]:
		var item := Gfx.scenery_item(rng, kind)
		autofree(item)
		assert_gt((item as GeometryInstance3D).visibility_range_end, 0.0, kind)


func test_rocks_keep_unlimited_view() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 13
	for kind in ["rock"]:
		var item := Gfx.scenery_item(rng, kind)
		autofree(item)
		assert_eq((item as GeometryInstance3D).visibility_range_end, 0.0, kind)
