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
