extends GutTest
## Tests für die Alpen-Bauwerke (Tunnel, Brücke): Zonen entlang der Strecke und die Bauteile.

const World := preload("res://world.gd")
const Gfx := preload("res://gfx.gd")

var _saved_biome := 0
var world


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
	for k in ["tun", "pin", "pout", "brg", "abut_far", "abut_near"]:
		assert_true(ft.has(k), k)
		assert_false((ft[k] as Node3D).visible, "%s zunächst verborgen" % k)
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
