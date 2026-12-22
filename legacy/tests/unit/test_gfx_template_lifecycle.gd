extends GutTest
## Vorlagen dürfen nach dem Freigeben ihrer Instanzen keine Knoten zurücklassen.

const Gfx := preload("res://gfx.gd")


func test_car_templates_leave_no_orphans_and_wheels_belong_to_each_copy() -> void:
	var before := Node.get_orphan_node_ids()
	for variant in [[0, 3], [1, 2], [2, 4], [3, 3], [4, 3]]:
		for style in int(variant[1]):
			var a := Gfx.build_car(variant[0], Color.RED, false, style)
			var b := Gfx.build_car(variant[0], Color.BLUE, false, style)
			var wheels_a: Array = a.get_meta("wheels")
			var wheels_b: Array = b.get_meta("wheels")
			assert_eq(wheels_a.size(), 4)
			assert_eq(wheels_b.size(), 4)
			for i in 4:
				assert_same(wheels_a[i].get_parent(), a)
				assert_same(wheels_b[i].get_parent(), b)
				assert_ne(wheels_a[i], wheels_b[i])
			assert_ne(a.get_meta("tail_mat"), b.get_meta("tail_mat"), "brake lights belong to each car")
			a.free()
			b.free()
	assert_eq(Node.get_orphan_node_ids(), before, "auch neu gebaute Vorlagen hinterlassen keine Knoten")


func test_goodie_templates_leave_no_orphans() -> void:
	var before := Node.get_orphan_node_ids()
	for type in 11:
		for copy in 2:
			var item := Gfx.build_goodie(type)
			assert_gt(item.get_child_count(), 0)
			item.free()
	assert_eq(Node.get_orphan_node_ids(), before)


func test_new_and_reused_ramp_templates_leave_no_orphans() -> void:
	var before := Node.get_orphan_node_ids()
	for height in [1.73, 2.61]:
		for copy in 2:
			var ramp := Gfx.build_ramp(2.3, 6.0, height)
			assert_gt(ramp.get_child_count(), 0)
			ramp.free()
	assert_eq(Node.get_orphan_node_ids(), before)
