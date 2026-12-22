extends GutTest
## Tests für die Alpen-Bauwerke (Tunnel, Brücke): Zonen entlang der Strecke und die Bauteile.

const World := preload("res://world.gd")
const Gfx := preload("res://gfx.gd")

var _saved_biome := 0
var world

class LakeCourse:
	extends RefCounted
	func rise_at(_offset: float) -> float: return 0.0
	func elevation(_distance: float) -> float: return 0.0

func test_lake_level_does_not_follow_the_exit_ramp_grade() -> void:
	var course := preload("res://course.gd").new()
	course.biome = 4
	var lake := Gfx.make_lake(World.BRIDGE_LEN + 64.0)
	autofree(lake)
	world.lakes[0] = lake
	world.host = {"distance": 800.0, "course": course}
	var level := course.elevation(840.0) - Gfx.LAKE_DEPTH
	for distance in [800.0, 839.0, 900.0, 944.0, 960.0, 975.0]:
		world.host.distance = distance
		course.update(distance)
		world._update_lake()
		assert_almost_eq(lake.position.y + course.elevation(distance), level, 0.001)

func test_lake_surface_stays_continuous_across_road_pool_wraps() -> void:
	var lake := Gfx.make_lake(World.BRIDGE_LEN + 64.0)
	autofree(lake)
	world.lakes[0] = lake
	world.host = {"distance": 800.0, "course": LakeCourse.new()}
	for distance in [800.0, 839.0, 840.0, 871.75, 872.0, 895.75, 896.0, 943.0, 960.0]:
		world.host.distance = distance
		world._update_lake()
		assert_true(lake.visible)
		assert_eq(world.lakes.size(), 1)
		assert_almost_eq(lake.position.z - distance, -892.0, 0.001, "water stays anchored across road recycling")
		assert_almost_eq(lake.position.y, -Gfx.LAKE_DEPTH, 0.001)
	world.host.distance = 1000.0
	world._update_lake()
	assert_false(lake.visible)


func before_each() -> void:
	_saved_biome = Gfx.biome
	Gfx.biome = 4
	var host := {"rng": RandomNumberGenerator.new(), "ROAD_HALF": 7.5, "SEG_LEN": 8.0, "SEG_COUNT": 32}
	world = World.new(host)


func after_each() -> void:
	Gfx.biome = _saved_biome


func test_no_features_in_other_environments() -> void:
	Gfx.biome = 0
	for s in range(0, 7000, 50):
		assert_eq(world.feature_at(float(s)), 0)


func test_start_of_the_pass_is_free() -> void:
	for s in range(0, 600, 20):
		assert_eq(world.feature_at(float(s)), 0, "am Anfang kein Bauwerk (s=%d)" % s)


func test_zones_repeat_bridge_free_tunnel_free() -> void:
	var z1: Vector3 = world.feature_zone(640.0 + 250.0)
	var z2: Vector3 = world.feature_zone(1280.0 + 250.0)
	var z3: Vector3 = world.feature_zone(1920.0 + 250.0)
	var z4: Vector3 = world.feature_zone(2560.0 + 250.0)
	assert_eq(z1.x, 2.0, "Brücke")
	assert_eq(z2.x, 0.0, "frei")
	assert_eq(z3.x, 1.0, "Tunnel")
	assert_eq(z4.x, 0.0, "frei")
	assert_eq(world.feature_zone(1920.0 + 250.0).y, 1920.0 + 200.0)


func test_feature_at_is_inside_the_zone_only() -> void:
	var z: Vector3 = world.feature_zone(1920.0 + 250.0)
	assert_eq(world.feature_at(z.y - 1.0), 0)
	assert_eq(world.feature_at(z.y + 1.0), 1)
	assert_eq(world.feature_at(z.y + z.z - 1.0), 1)
	assert_eq(world.feature_at(z.y + z.z + 1.0), 0)


func test_ramp_is_full_inside_and_fades_out_around() -> void:
	var z: Vector3 = world.feature_zone(1920.0 + 250.0)
	assert_almost_eq(world.feature_ramp(z.y + 10.0).y, 1.0, 0.001)
	assert_lt(world.feature_ramp(z.y - 10.0).y, 0.9)
	assert_eq(world.feature_ramp(z.y - 100.0).y, 0.0)


func test_slope_follows_the_feature() -> void:
	var tz: Vector3 = world.feature_zone(1920.0 + 250.0)
	var bz: Vector3 = world.feature_zone(640.0 + 250.0)
	assert_gt(world._alpine_k(tz.y + 30.0, -1.0), 0.99, "Tunnel: beidseitig Hang")
	assert_gt(world._alpine_k(tz.y + 30.0, 1.0), 0.99)
	assert_eq(world._alpine_k(bz.y + 30.0, -1.0), 0.0, "Brücke: Schlucht, kein Hang")
	assert_eq(world._alpine_k(bz.y + 30.0, 1.0), 0.0)


func test_feature_nodes_are_hidden_until_needed() -> void:
	var road := Gfx.make_road_piece(8.0, 7.5, 0)
	var ft: Dictionary = road.get_meta("feat")
	for k in ["tun", "mound", "pin", "pout", "brg"]:
		assert_true(ft.has(k), k)
		assert_false((ft[k] as Node3D).visible, "%s zunächst verborgen" % k)
	assert_same((ft["pin_cap"] as Node).get_parent(), ft["pin"], "Stirnseite hängt am Portal und folgt dessen Sichtbarkeit")
	assert_same((ft["pout_cap"] as Node).get_parent(), ft["pout"])
	road.free()


func test_pier_is_hidden_and_merged() -> void:
	var p := Gfx.make_pier()
	assert_false(p.visible)
	assert_lte(p.get_child_count(), 2, "Boxen zu wenigen Meshes verschmolzen")
	p.free()


func test_rock_material_uses_the_texture_and_is_shared() -> void:
	var a: StandardMaterial3D = Gfx._rock_mat("t", Color.WHITE, 6.0)
	var b: StandardMaterial3D = Gfx._rock_mat("t", Color.WHITE, 6.0)
	assert_same(a, b, "gleiches Material wird wiederverwendet")
	assert_not_null(a.albedo_texture, "Fels-Textur geladen")
	assert_not_null(a.normal_texture, "Normalenkarte geladen")
	assert_true(a.uv1_triplanar, "dreiseitige Projektion: keine UV nötig")
	assert_almost_eq(a.uv1_scale.x, 1.0 / 6.0, 0.0001)


func test_hill_material_has_the_rock_texture() -> void:
	var hills := Gfx.make_hill_pair(8.6, 0)
	var m: ShaderMaterial = (hills[0] as MeshInstance3D).material_override
	assert_not_null(m.get_shader_parameter("rock_tex"), "Hang-Shader bekommt die Fels-Textur")
	for h in hills:
		(h as Node).free()


func test_cliffs_and_rocks_get_the_textured_rock_material() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var old_biome: int = Gfx.biome
	Gfx.biome = 4
	for kind in ["wall", "scree"]:
		var item := Gfx.scenery_item(rng, kind)
		var mi := item as MeshInstance3D
		assert_not_null(mi, kind)
		var m := mi.material_override as StandardMaterial3D
		assert_not_null(m, "%s: Fels-Material" % kind)
		assert_not_null(m.albedo_texture, "%s: Textur" % kind)
		assert_true(m.vertex_color_use_as_albedo, "%s: Vertexfarbe bleibt" % kind)
		item.free()
	Gfx.biome = old_biome


func test_lake_is_hidden_wide_and_shares_its_material() -> void:
	var a := Gfx.make_lake(24.2)
	var b := Gfx.make_lake(24.2)
	assert_false(a.visible, "See zunächst verborgen")
	assert_same(a.material_override, b.material_override, "gleiches Wasser-Material")
	assert_gt((a.mesh as PlaneMesh).size.x, 1000.0, "breit genug für die Schlucht")
	assert_not_null((a.material_override as ShaderMaterial).get_shader_parameter("waves"), "Wellen-Normalenkarte")
	a.free()
	b.free()


func test_alpine_ground_does_not_allocate_replaced_bank_sections() -> void:
	Gfx.biome = 4
	var gr := Gfx.make_ground_piece(8.0, 0)
	Gfx.biome = 0
	assert_true(gr.has_meta("centre"), "Mitte der Wiese einzeln abschaltbar")
	assert_false(gr.has_meta("banks"), "das zusammenhängende Ufer ersetzt die alten Einzelstücke")
	assert_eq(gr.get_child_count(), 3, "nur die drei benötigten Bodenflächen")
	# Mitte der Wiese plus beide Außenflächen decken die ganze Breite ab
	var total := 0.0
	for c in gr.get_children():
		if c is MeshInstance3D and (c as MeshInstance3D).mesh is PlaneMesh:
			total += ((c as MeshInstance3D).mesh as PlaneMesh).size.x
	assert_almost_eq(total, 1400.0, 1.0, "Wiese bleibt außerhalb des Sees geschlossen")
	gr.free()


func test_slope_box_descends_towards_the_lake() -> void:
	var m := Gfx.shared("bank_t", Color.WHITE)
	var far := Gfx._slope_box(m, Vector3(0, 0, -4.0), Vector3(0, 0, -1), 20.0, 0)
	var left := Gfx._slope_box(m, Vector3(-30.0, 0, 0), Vector3(1, 0, 0), 8.0, 1)
	var ends := {"far": far.transform * Vector3(0, 0, 0), "left": left.transform * Vector3(0, 0, 0)}
	assert_lt(ends["far"].y, -10.0, "Mitte der Böschung liegt tief unter dem Rand")
	assert_lt(ends["far"].z, -4.0, "und zum See hin")
	assert_lt(ends["left"].y, -10.0)
	assert_gt(ends["left"].x, -30.0, "links: zum See hin = nach innen")
	far.free()
	left.free()


func test_mound_material_culls_backfaces() -> void:
	var m: ShaderMaterial = Gfx._mound_mat()
	assert_true(m.shader.code.contains("cull_back"))
	assert_false(m.shader.code.contains("cull_disabled"))


func test_mound_has_no_caps_between_pieces() -> void:
	var mesh := Gfx._mound_mesh(8.0)
	var verts: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	for v in verts:
		assert_gt(v.y, -1.01)
		assert_lt(absf(v.z), 4.01)
	var cap_arrays := Gfx._mound_cap_mesh().surface_get_arrays(0)
	var cap_normals: PackedVector3Array = cap_arrays[Mesh.ARRAY_NORMAL]
	assert_gt(cap_normals.size(), 0, "Stirnseite hat Dreiecke")
	for nv in cap_normals:
		assert_gt(nv.z, 0.99, "Stirnseite schaut nach +z")


func test_tunnel_is_high_enough_for_the_camera() -> void:
	assert_gte(Gfx.TUN_H, 8.0)
	assert_gt(Gfx.MOUND_OPEN_Y, Gfx.TUN_H + 1.0)
	assert_gt(Gfx.MOUND_HY[5] * 0.5, Gfx.MOUND_OPEN_Y, "auch am flachen Portal bleibt der Berg über der Öffnung")


func test_mound_profile_runs_left_to_right_without_jumps() -> void:
	# Regression: ein falsch zusammengesetztes Profil spannte eine riesige Wand quer über die Straße.
	var prof: Array = Gfx._mound_profile()
	var xs: Array = prof[0]
	for i in range(xs.size() - 1):
		assert_lt(float(xs[i]), float(xs[i + 1]), "x steigt von links nach rechts (Punkt %d)" % i)
	assert_almost_eq(float(xs[0]), -float(Gfx.MOUND_HX[0]), 0.001)
	assert_almost_eq(float(xs[xs.size() - 1]), float(Gfx.MOUND_HX[0]), 0.001)
