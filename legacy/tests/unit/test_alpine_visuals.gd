extends GutTest

const Gfx := preload("res://gfx.gd")
const Materials := preload("res://gfx/materials.gd")
const Road := preload("res://gfx/road.gd")
const SkyGraphics := preload("res://gfx/sky.gd")

var _biome: int
var _rain: bool
var _night: bool
var _sky3d: bool
var _tod: int


func before_each() -> void:
	_biome = Gfx.biome
	_rain = Gfx.rain
	_night = Gfx.night
	_sky3d = Gfx.sky3d
	_tod = Gfx.tod
	Gfx.biome = 4
	Gfx.rain = false
	Gfx.set_tod(Gfx.TOD_DAY)


func after_each() -> void:
	Gfx.biome = _biome
	Gfx.rain = _rain
	Gfx.night = _night
	Gfx.sky3d = _sky3d
	Gfx.tod = _tod


func test_asphalt_shares_small_mipmapped_maps_and_wet_material_does_not_mutate_dry() -> void:
	var dry := Materials.alpine_asphalt(7.5, 8.6)
	assert_same(dry, Materials.alpine_asphalt(7.5, 8.6))
	assert_true(dry.normal_enabled)
	for texture in [dry.albedo_texture, dry.normal_texture]:   # Fotoasphalt (512er-Texturen)
		assert_eq(texture.get_width(), 512)
		assert_true(texture.get_image().has_mipmaps())
	assert_eq(dry.roughness_texture.get_width(), 128)
	assert_true(dry.roughness_texture.get_image().has_mipmaps())
	Gfx.rain = true
	var wet := Materials.alpine_asphalt(7.5, 8.6)
	assert_ne(wet, dry)
	assert_same(wet.albedo_texture, dry.albedo_texture)
	assert_same(wet.normal_texture, dry.normal_texture)
	assert_lt(wet.roughness, dry.roughness)
	assert_lt(wet.albedo_color.r, dry.albedo_color.r)
	assert_almost_eq(dry.roughness, 0.96, 0.0001)
	var longer := Materials.alpine_asphalt(7.5, 16.0)
	assert_gt(longer.uv1_scale.y, dry.uv1_scale.y, "texture scale follows actual geometry")


func test_merged_road_keeps_asphalt_and_opaque_blended_shoulders() -> void:
	var piece := Road.make_road_piece(8.0, 7.5, 0)
	autofree(piece)
	var asphalt_found := false
	var shoulder_found := false
	var shoulder := Materials.alpine_shoulder(8.6)
	for node in piece.find_children("*", "MeshInstance3D", true, false):
		if node is MeshInstance3D:
			for surface in node.mesh.get_surface_count():
				var material: Material = node.get_active_material(surface)
				asphalt_found = asphalt_found or material == Materials.alpine_asphalt(7.5, 8.6)
				if material == Materials.alpine_asphalt(7.5, 8.6):
					var arrays: Array = node.mesh.surface_get_arrays(surface)
					assert_not_null(arrays[Mesh.ARRAY_TANGENT], "normal-mapped asphalt retains its tangent basis after batching")
				shoulder_found = shoulder_found or material == shoulder
	assert_true(asphalt_found, "road uses the new asphalt after batching")
	assert_true(shoulder_found, "batching retains the shoulder shader")
	assert_false(shoulder.shader.code.contains("ALPHA ="), "shoulders stay opaque")
	Gfx.rain = true
	assert_ne(shoulder, Materials.alpine_shoulder(8.6))


func test_rock_variants_share_textures_without_losing_tint_or_vertex_color_settings() -> void:
	var plain := Materials._rock_mat("visual_test", Color.WHITE, 4.0, false)
	var colored := Materials._rock_mat("visual_test", Color.WHITE, 4.0, true)
	var tinted := Materials._rock_mat("visual_test", Color(0.7, 0.8, 0.9), 4.0, true)
	assert_ne(plain, colored)
	assert_ne(colored, tinted)
	assert_false(plain.vertex_color_use_as_albedo)
	assert_true(colored.vertex_color_use_as_albedo)
	assert_ne(colored.albedo_color, tinted.albedo_color)
	assert_ne(Materials._rock_mat("hdr_test", Color(1.1, 1.2, 1.3), 4.0), Materials._rock_mat("hdr_test", Color(1.5, 1.6, 1.7), 4.0), "HDR tints must not collide in the material cache")
	assert_same(plain.albedo_texture, colored.albedo_texture)
	assert_same(plain.normal_texture, colored.normal_texture)
	assert_lt(plain.normal_scale, 0.6, "rock detail remains restrained")
	assert_same((Materials._hill_mat() as ShaderMaterial).get_shader_parameter("rock_tex"), plain.albedo_texture)


func test_batching_rotates_tangents_and_preserves_mirrored_handedness() -> void:
	var plane := PlaneMesh.new()
	var source: PackedFloat32Array = plane.surface_get_arrays(0)[Mesh.ARRAY_TANGENT]
	var rotated := Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3.ZERO)
	var mirrored := Transform3D(Basis.from_scale(Vector3(-1, 1, 1)), Vector3.ZERO)
	for transform in [rotated, mirrored]:
		var mesh := Gfx._merge_meshes([[plane, transform]])
		var arrays := mesh.surface_get_arrays(0)
		var tangents: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT]
		var expected: Vector3 = transform.basis * Vector3(source[0], source[1], source[2])
		# ArrayMesh compresses tangent vectors; allow its normal packing precision.
		assert_lt(Vector3(tangents[0], tangents[1], tangents[2]).distance_to(expected.normalized()), 0.001)
		assert_eq(tangents[3], source[3] * (-1.0 if transform.basis.determinant() < 0.0 else 1.0))


func test_vehicle_finish_preserves_opaque_paint_and_transparent_ghost_variant() -> void:
	var paint := Materials._paint_mat(Color(0.82, 0.12, 0.08)) as ShaderMaterial
	var ghost := paint.get_meta("ghost") as ShaderMaterial
	assert_false(paint.shader.code.contains("ALPHA ="))
	assert_true(ghost.shader.code.contains("ALPHA = alpha;"))
	assert_same(paint.get_shader_parameter("base_color"), ghost.get_shader_parameter("base_color"))
	var car := Gfx.build_car(1, Color.RED)
	autofree(car)
	var rubber := Materials.shared("rubber", Color.WHITE)
	var rim := Materials.shared("rim", Color.WHITE)
	assert_lt(rubber.metallic, rim.metallic)
	assert_gt(rubber.roughness, rim.roughness)


func test_fallback_alpine_lighting_keeps_warm_sun_and_clear_valley_haze() -> void:
	Gfx.sky3d = false
	var root := Node3D.new()
	autofree(root)
	SkyGraphics.build_sky_and_light(root)
	var sun: DirectionalLight3D
	var environment: Environment
	for node in root.get_children():
		if node is DirectionalLight3D:
			sun = node
		if node is WorldEnvironment:
			environment = node.environment
	assert_not_null(sun)
	assert_not_null(environment)
	assert_gt(sun.light_color.r, sun.light_color.b)
	assert_gt(environment.fog_light_color.b, environment.fog_light_color.r)
	assert_lt(environment.fog_density, 0.003)
	assert_eq(environment.fog_height_density, 0.0, "ground-level road stays out of dense height fog")
