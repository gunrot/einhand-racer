extends GutTest
const Geometry := preload("res://gfx/geometry.gd")
const World := preload("res://world.gd")
const City := preload("res://gfx/city.gd")
const Landscape := preload("res://gfx/landscape.gd")
const Materials := preload("res://gfx/materials.gd")
const Gfx := preload("res://gfx.gd")

func test_clearance_accounts_for_nested_meshes_rotation_scale_and_both_road_sides() -> void:
	var root := Node3D.new()
	autofree(root)
	var branch := Node3D.new()
	root.add_child(branch)
	branch.position.x = 2
	branch.rotation.y = 0.7
	branch.scale = Vector3(1.3, 1, 0.8)
	branch.add_child(Geometry.box(Vector3(6, 4, 3), null, Vector3(1, 2, 0)))
	root.rotation.y = -0.5
	root.scale = Vector3(1.5, 1, 1.2)
	for desired in [-10.0, 10.0]:
		var offset := World.roadside_offset(root, desired, 7.5)
		var bounds := Transform3D(root.basis, Vector3(offset, 0, 0)) * Geometry.local_bounds(root)
		if desired > 0:
			assert_gte(bounds.position.x, 9.49)
		else:
			assert_lte(bounds.end.x, -9.49)
		assert_eq(World.roadside_offset(root, offset, 7.5), offset, "placement is stable")
	assert_eq(World.roadside_offset(root, 80, 7.5), 80.0, "distant objects stay in their clusters")

func test_real_scenery_silhouettes_leave_the_shoulder_clear() -> void:
	var old_biome := Gfx.biome
	var rng := RandomNumberGenerator.new()
	rng.seed = 409
	for biome in 5:
		Gfx.biome = biome
		var kinds: Array = [["pine", "leaf", "rock"], ["cactus", "drock"], ["spine", "srock"], ["bldg", "ctree"], ["chalet", "cliff", "pine"]][biome]
		for kind in kinds:
			var item := Landscape.scenery_item(rng, kind)
			for side in [-1.0, 1.0]:
				var x := World.roadside_offset(item, side * 10.0, 7.5)
				var bounds := Transform3D(item.basis, Vector3(x, 0, 0)) * Geometry.local_bounds(item)
				assert_true(bounds.end.x <= -9.49 or bounds.position.x >= 9.49, "%d %s" % [biome, kind])
			item.free()
	Gfx.biome = old_biome

func test_street_trees_share_variant_meshes_without_retaining_nodes() -> void:
	var before := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var rng := RandomNumberGenerator.new()
	var meshes := {}
	for i in 40:
		var tree := City._city_tree(rng)
		assert_eq(tree.get_child_count(), 1, "one mesh per tree")
		var mesh: Mesh = tree.get_child(0).mesh
		assert_eq(mesh.get_surface_count(), 2, "bark and foliage use separate materials")
		meshes[mesh.get_instance_id()] = true
		assert_gt(mesh.get_aabb().size.y, 4.0)
		tree.free()
	assert_lte(meshes.size(), 4)
	assert_eq(int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)), before)

func test_timber_material_is_shared_matte_and_has_mipmapped_grain() -> void:
	var material := Materials.timber(Color("876344"))
	assert_same(material, Materials.timber(Color("876344")))
	assert_gte(material.roughness, 0.9)
	assert_true(material.uv1_triplanar)
	assert_true(material.albedo_texture.get_image().has_mipmaps())
