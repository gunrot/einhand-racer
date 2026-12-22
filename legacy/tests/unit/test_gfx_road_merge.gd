extends GutTest
## Straßenstücke werden zu wenigen Meshes verschmolzen (Zeichenaufrufe sparen).

const Gfx := preload("res://gfx.gd")


func _surfaces(n: Node) -> int:
	var total := 0
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		total += (n as MeshInstance3D).mesh.get_surface_count()
	for c in n.get_children():
		total += _surfaces(c)
	return total


func after_each() -> void:
	Gfx.biome = 0


func test_forest_piece_has_few_surfaces() -> void:
	Gfx.biome = 0
	var seg := Gfx.make_road_piece(8.0, 6.0, 0)
	assert_lt(_surfaces(seg), 8, "vorher ~18 Flächen")
	assert_lte(seg.get_child_count(), 2, "ein Mesh ohne und eines mit Schatten")
	seg.free()


func test_merged_piece_keeps_its_size() -> void:
	Gfx.biome = 0
	var seg := Gfx.make_road_piece(8.0, 6.0, 0)
	var box := AABB()
	var first := true
	for c in seg.get_children():
		var mi := c as MeshInstance3D
		box = mi.get_aabb() if first else box.merge(mi.get_aabb())
		first = false
	assert_almost_eq(box.size.z, 8.6, 0.2, "Länge (Stück + Überlappung)")
	assert_gt(box.size.x, 12.0, "Fahrbahn plus Schotter und Zaun")
	seg.free()


func test_only_fence_casts_shadow() -> void:
	Gfx.biome = 0
	var seg := Gfx.make_road_piece(8.0, 6.0, 0)
	var n_shadow := 0
	for c in seg.get_children():
		if (c as MeshInstance3D).cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			n_shadow += 1
	assert_eq(n_shadow, 1, "nur der Zaun wirft Schatten")
	seg.free()


func test_alpine_piece_keeps_hills_separate() -> void:
	Gfx.biome = 4
	var seg := Gfx.make_road_piece(8.0, 6.0, 0)
	assert_true(seg.has_meta("hills"))
	for h in seg.get_meta("hills"):
		assert_true(is_instance_valid(h), "Hügel müssen bleiben (Shader-Parameter)")
		assert_eq(h.get_parent(), seg)
	seg.free()


func test_hill_height_follows_the_valley_profile() -> void:
	assert_eq(Gfx.hill_height(5.0), 0.0, "an der Straße kein Hang")
	assert_almost_eq(Gfx.hill_height(float(Gfx.HILL_U[4])), float(Gfx.HILL_H[4]), 0.001)
	var prev := -1.0
	for i in range(1, 11):   # bis zum Kamm steigt der Hang stetig
		var h := Gfx.hill_height(float(Gfx.HILL_U[i]))
		assert_gt(h, prev, "Stützpunkt %d" % i)
		prev = h
	assert_gt(Gfx.hill_height(float(Gfx.HILL_U[10])), 40.0, "echtes Tal: der Kamm ist hoch")
	assert_lt(Gfx.hill_height(20.0), Gfx.HILL_TREE_LINE, "am Hangfuß wachsen Bäume")


func test_city_piece_still_builds() -> void:
	Gfx.biome = 3
	var seg := Gfx.make_road_piece(8.0, 6.0, 1)
	assert_gt(_surfaces(seg), 0)
	seg.free()


func _count_surfaces_deep(n: Node) -> int:
	return _surfaces(n)


func test_car_is_merged_but_keeps_wheels() -> void:
	for kind in 5:
		var car := Gfx.build_car(kind, Color(0.6, 0.1, 0.1), false, 0)
		var wheels: Array = car.get_meta("wheels")
		assert_eq(wheels.size(), 4, "vier Räder als eigene Knoten (Kind %d)" % kind)
		for w in wheels:
			assert_eq(w.get_parent(), car)
			assert_lt(_surfaces(w), 6, "Rad: eine Fläche je Material")
		assert_lt(_surfaces(car), 50, "Auto Kind %d: vorher ~90 Flächen" % kind)
		assert_true(car.has_meta("tail_mat"))
		car.free()


func test_car_keeps_its_extent_and_paint() -> void:
	var car := Gfx.build_car(1, Color(0.62, 0.07, 0.06), true, 0)
	var box := AABB()
	var first := true
	for c in car.get_children():
		if c is MeshInstance3D:
			var mi := c as MeshInstance3D
			box = mi.get_aabb() if first else box.merge(mi.get_aabb())
			first = false
	assert_gt(box.size.z, 3.4, "Autolänge bleibt")
	assert_gt(box.size.x, 1.25, "Autobreite bleibt (Modellautos sind etwas schmaler)")
	car.free()


func test_same_car_is_copied_not_rebuilt() -> void:
	var a := Gfx.build_car(3, Color(0.85, 0.30, 0.12), false, 1)
	var b := Gfx.build_car(3, Color(0.85, 0.30, 0.12), false, 1)
	var wa: Array = a.get_meta("wheels")
	var wb: Array = b.get_meta("wheels")
	assert_eq(wb.size(), 4)
	assert_ne(wa[0], wb[0], "jedes Auto hat eigene Radknoten")
	assert_eq(wb[0].get_parent(), b, "Räder gehören zur Kopie, nicht zur Vorlage")
	var ma: MeshInstance3D = null
	var mb: MeshInstance3D = null
	for c in a.get_children():
		if c is MeshInstance3D:
			ma = c
			break
	for c in b.get_children():
		if c is MeshInstance3D:
			mb = c
			break
	assert_same(ma.mesh, mb.mesh, "Mesh wird geteilt")
	a.free()
	b.free()


func test_paint_is_swapped_per_car_but_template_is_shared() -> void:
	var red := Gfx.build_car(0, Color(0.9, 0.1, 0.1), false, 0)
	var blue := Gfx.build_car(0, Color(0.1, 0.1, 0.9), false, 0)
	var body_r: MeshInstance3D = null
	var body_b: MeshInstance3D = null
	for c in red.get_children():
		if c is MeshInstance3D:
			body_r = c
			break
	for c in blue.get_children():
		if c is MeshInstance3D:
			body_b = c
			break
	var found := false
	for k in body_r.mesh.get_surface_count():
		if body_r.get_active_material(k) != body_b.get_active_material(k):
			found = true
	assert_true(found, "mindestens eine Fläche (Lack) unterscheidet sich je Farbe")
	red.free()
	blue.free()


func test_warmup_cars_adds_a_temporary_holder() -> void:
	var cam := Node3D.new()
	add_child_autofree(cam)
	Gfx.warmup_cars(cam)
	assert_eq(cam.get_child_count(), 1, "ein Halter mit winzigen Autos")
	assert_eq(cam.get_child(0).get_child_count(), 6 + 11 + 1, "5 Arten plus Geist-Lack, 11 Goodie-Arten und eine Rampe")
	await get_tree().create_timer(1.2).timeout
	assert_eq(cam.get_child_count(), 0, "der Halter räumt sich selbst wieder auf")
