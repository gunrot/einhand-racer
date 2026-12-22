extends GutTest
## Tests für die Wald-Tiefe: verschmolzene Waldstücke hinter dem Baumstreifen.

const Gfx := preload("res://gfx.gd")


func _verts(m: Mesh) -> int:
	var n := 0
	for i in m.get_surface_count():
		n += m.surface_get_array_len(i)
	return n


func test_far_pine_is_tiny_but_as_tall_as_the_coarse_one() -> void:
	for i in 4:
		var far: ArrayMesh = Gfx._pine_far_mesh(100 + i * 17, i % 2 == 0)
		var lod: ArrayMesh = Gfx._pine_mesh(100 + i * 17, i % 2 == 0, false, true)
		assert_lt(_verts(far), 100, "Variante %d: wenige Eckpunkte" % i)
		assert_lt(_verts(far), _verts(lod) / 2, "Variante %d: deutlich kleiner als die grobe Version" % i)
		# Oberkante gleich (die Silhouette hat keinen Stamm und beginnt daher höher)
		assert_almost_eq(far.get_aabb().end.y, lod.get_aabb().end.y, lod.get_aabb().end.y * 0.1, "Variante %d: gleiche Höhe" % i)


func test_merge_adds_up_vertices_and_keeps_surfaces() -> void:
	var tree: ArrayMesh = Gfx._pine_mesh(100, false, false, true)
	var one := Gfx._merge_meshes([[tree, Transform3D.IDENTITY]])
	var three := Gfx._merge_meshes([[tree, Transform3D.IDENTITY], [tree, Transform3D(Basis(), Vector3(10, 0, 0))], [tree, Transform3D(Basis(), Vector3(0, 0, 10))]])
	assert_eq(_verts(three), _verts(one) * 3)
	assert_eq(three.get_surface_count(), tree.get_surface_count(), "gleiche Materialien: gleiche Zahl Flächen")
	for i in three.get_surface_count():
		assert_not_null(three.surface_get_material(i))


func test_merged_mesh_is_moved_by_the_transform() -> void:
	var tree: ArrayMesh = Gfx._pine_far_mesh(100)
	var m := Gfx._merge_meshes([[tree, Transform3D(Basis(), Vector3(50, 0, 0))]])
	assert_almost_eq(m.get_aabb().position.x, tree.get_aabb().position.x + 50.0, 0.01)


func test_forest_slab_lies_behind_the_roadside_strip_and_inside_its_length() -> void:
	var m := Gfx.forest_slab_mesh(1000)
	var bb := m.get_aabb()
	assert_gt(bb.position.x, 50.0, "beginnt hinter dem Baumstreifen")
	assert_lt(bb.end.x, 160.0)
	assert_lt(absf(bb.position.z), Gfx.SLAB_LEN * 0.5 + 5.0, "bleibt im eigenen Stück, sonst gibt es Überlappungen")
	assert_lt(absf(bb.end.z), Gfx.SLAB_LEN * 0.5 + 5.0)


func test_forest_slab_stays_within_the_triangle_budget() -> void:
	var m := Gfx.forest_slab_mesh(1001)
	var tris := 0
	for i in m.get_surface_count():
		tris += m.surface_get_array_index_len(i) / 3
	assert_lt(tris, 9000, "ein Waldstück darf nicht zu viele Dreiecke haben")
	assert_lte(m.get_surface_count(), 3, "wenige Materialien: wenige Zeichenaufrufe")


func test_forest_density_thins_the_slab_out() -> void:
	var full := Gfx.forest_slab_mesh(1002, 1.0)
	var thin := Gfx.forest_slab_mesh(1002, 0.5)
	assert_lt(_verts(thin), int(_verts(full) * 0.8))


func test_snowy_far_pine_is_snow_material_and_as_small_as_the_green_one() -> void:
	for i in 3:
		var snow: ArrayMesh = Gfx._pine_far_mesh(150 + i * 17, i % 2 == 0, true)
		var green: ArrayMesh = Gfx._pine_far_mesh(150 + i * 17, i % 2 == 0)
		assert_eq(_verts(snow), _verts(green), "gleiche Form")
		assert_ne(snow.surface_get_material(0), green.surface_get_material(0), "verschneites Nadelmaterial")
		assert_eq(snow.get_aabb().size.y, green.get_aabb().size.y)


func test_snow_slab_is_built_from_snowy_pines_only() -> void:
	var snow := Gfx.forest_slab_mesh(1000, 1.0, true)
	var green := Gfx.forest_slab_mesh(1000, 1.0, false)
	assert_ne(snow, green, "eigenes Mesh für den Schnee")
	assert_gt(snow.get_surface_count(), 0)
	assert_lte(snow.get_surface_count(), 3, "wenige Materialien: wenige Zeichenaufrufe")
	var tris := 0
	for i in snow.get_surface_count():
		tris += snow.surface_get_array_index_len(i) / 3
	assert_lt(tris, 9000, "Dreiecksbudget wie im Wald")


func test_snow_pine_items_have_a_far_version_and_fade() -> void:
	var old := Gfx.biome
	Gfx.biome = 2
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var item := Gfx.scenery_item(rng, "pine")
	autofree(item)
	Gfx.biome = old
	assert_eq((item as GeometryInstance3D).visibility_range_end, Gfx.PINE_LOD_DIST)
	assert_eq(item.get_child_count(), 1)
	var far := item.get_child(0) as MeshInstance3D
	assert_eq(far.visibility_range_begin, Gfx.PINE_LOD_DIST)
	assert_eq(far.visibility_range_end, Gfx.RING_FADE_END)
	assert_lt(_verts(far.mesh), _verts((item as MeshInstance3D).mesh), "Fernversion ist gröber")


func test_snow_bush_is_bare_with_snow_caps_not_green_leaves() -> void:
	var dry: ArrayMesh = Gfx._dry_bush_mesh(800)
	var snow: ArrayMesh = Gfx._dry_bush_mesh(800, true)
	assert_eq(snow.get_surface_count(), dry.get_surface_count())
	assert_ne(snow.surface_get_material(1), dry.surface_get_material(1), "Schneehauben statt Laub")
	assert_lt(snow.surface_get_array_len(1), dry.surface_get_array_len(1), "weniger Karten")
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var old := Gfx.biome
	Gfx.biome = 2
	var item := Gfx.scenery_item(rng, "drybush") as MeshInstance3D
	autofree(item)
	Gfx.biome = old
	assert_eq(item.mesh.surface_get_material(1), snow.surface_get_material(1), "im Schnee wird der kahle Busch gesetzt")


func test_desert_slab_has_a_material_on_every_surface_and_stays_in_budget() -> void:
	var m: ArrayMesh = Gfx.desert_slab_mesh(2000, 1.0)
	assert_gt(m.get_surface_count(), 0)
	for i in m.get_surface_count():
		assert_not_null(m.surface_get_material(i), "Fläche %d braucht ein Material (sonst weiß)" % i)
	assert_gt(_verts(m), 500, "enthält Objekte")
	assert_lt(_verts(m) * 16, 600000, "16 Stücke bleiben im Budget")


func test_desert_slab_lies_behind_the_roadside_and_inside_its_length() -> void:
	var m: ArrayMesh = Gfx.desert_slab_mesh(2001, 1.0)
	var bb := m.get_aabb()
	assert_gt(bb.position.x, Gfx.DSLAB_NEAR.x - 5.0, "hinter dem Straßenrand")
	assert_lt(bb.end.x, Gfx.DSLAB_FAR.y + 12.0, "nicht weiter als die Kulisse reicht")
	assert_gt(bb.position.z, -Gfx.SLAB_LEN * 0.5 - 6.0)
	assert_lt(bb.end.z, Gfx.SLAB_LEN * 0.5 + 6.0)


func test_alpine_valley_haze_sets_height_fog() -> void:
	var env := Environment.new()
	Gfx._alpine_valley_haze(env)
	assert_true(env.fog_enabled, "Talnebel ist an")
	assert_almost_eq(env.fog_height, Gfx.ALPINE_HAZE_TOP, 0.0001)
	assert_almost_eq(env.fog_height_density, Gfx.ALPINE_HAZE_DENSITY, 0.0001)
	assert_eq(env.fog_sky_affect, 0.0, "der Himmel bleibt klar")
	assert_lt(env.fog_density, 0.01, "Grunddichte bleibt dünn, sonst verschwindet die Fernsicht")
	assert_gt(env.fog_height_density, 0.0, "Senken sind dichter als Kuppen")


func test_fogbank_is_two_subtle_flat_layers_sharing_one_material() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var fb: Node3D = Gfx.scenery_item(rng, "fogbank")
	assert_eq(fb.get_child_count(), 2, "two restrained ground-mist layers")
	var mat: Material = (fb.get_child(0) as MeshInstance3D).material_override
	for ch in fb.get_children():
		var mi := ch as MeshInstance3D
		assert_same(mi.material_override, mat, "ein gemeinsames Material")
		assert_eq(mi.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
		assert_lt(mi.position.y, 4.0, "Nebel bleibt knapp über dem Boden")
	var sm := mat as StandardMaterial3D
	assert_true(sm.proximity_fade_enabled, "weiche Kante zum Boden")
	assert_lte(sm.albedo_color.a, 0.2, "mist must not become a bright sheet")
	assert_true(sm.albedo_texture.get_image().has_mipmaps())
	assert_eq(sm.transparency, BaseMaterial3D.TRANSPARENCY_ALPHA)
	fb.free()
