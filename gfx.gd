extends RefCounted
## Stabile Grafikschnittstelle. Die Implementierung liegt in res://gfx/.
## Zustand und Ressourcen werden in den Fachmodulen gehalten, nicht dupliziert.

const City := preload("res://gfx/city.gd")
const Constants := preload("res://gfx/constants.gd")
const Geometry := preload("res://gfx/geometry.gd")
const Landscape := preload("res://gfx/landscape.gd")
const Materials := preload("res://gfx/materials.gd")
const Objects := preload("res://gfx/objects.gd")
const Road := preload("res://gfx/road.gd")
const Settings := preload("res://gfx/settings.gd")
const Shaders := preload("res://gfx/shaders.gd")
const SkyModule := preload("res://gfx/sky.gd")
const Vehicles := preload("res://gfx/vehicles.gd")
const Cfg := preload("res://cfg.gd")
const BIOME_VILLAGE := 5   # Dorf
const BIOME_TOWN := 6      # Kleinstadt (Altstadt)
const BIOME_COAST := 7     # Küste / Meer
const BIOME_AUTUMN := 8    # Herbstwald / Weinberge
const BIOME_COUNT := 9


static var biome: int:
	get:
		return Settings.biome
	set(value):
		Settings.biome = value


static var night: bool:
	get:
		return Settings.night
	set(value):
		Settings.night = value


const TOD_MORNING = Constants.TOD_MORNING


const TOD_DAY = Constants.TOD_DAY


const TOD_EVENING = Constants.TOD_EVENING


const TOD_NIGHT = Constants.TOD_NIGHT


const TOD_NAMES = Constants.TOD_NAMES


static var tod: int:
	get:
		return Settings.tod
	set(value):
		Settings.tod = value


static var cockpit: bool:
	get:
		return Settings.cockpit
	set(value):
		Settings.cockpit = value


static var rain: bool:
	get:
		return Settings.rain
	set(value):
		Settings.rain = value


const SKY3D_PATH = Constants.SKY3D_PATH


static var sky3d: bool:
	get:
		return Settings.sky3d
	set(value):
		Settings.sky3d = value


static func set_tod(t: int) -> void:
	Settings.set_tod(t)


static func sky3d_start_time() -> float:
	return Settings.sky3d_start_time()


static func lamps_on() -> bool:
	return Settings.lamps_on()


static func window_glow() -> float:
	return Settings.window_glow()


static func dusk_amount() -> float:
	return Settings.dusk_amount()


static func mat(color: Color, metallic: float = 0.0, rough: float = 0.7, emit: float = 0.0) -> StandardMaterial3D:
	return Materials.mat(color, metallic, rough, emit)


static func shared(key: String, color: Color, metallic: float = 0.0, rough: float = 0.7, emit: float = 0.0) -> StandardMaterial3D:
	return Materials.shared(key, color, metallic, rough, emit)


static func _noise_texture() -> ImageTexture:
	return Materials._noise_texture()


static func ground_mat(key: String, tint: Color, uv_scale: Vector2, rough: float = 0.95) -> StandardMaterial3D:
	return Materials.ground_mat(key, tint, uv_scale, rough)


static func _hazard_texture() -> ImageTexture:
	return Materials._hazard_texture()


static func _rumble_texture() -> ImageTexture:
	return Materials._rumble_texture()


static func _wear_mat(seg_l: float) -> StandardMaterial3D:
	return Materials._wear_mat(seg_l)


static func plane(size: Vector2, m: Material, pos: Vector3) -> MeshInstance3D:
	return Geometry.plane(size, m, pos)


static func box(size: Vector3, m: Material, pos: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	return Geometry.box(size, m, pos)


static func cylinder(top_r: float, bottom_r: float, h: float, m: Material, pos: Vector3 = Vector3.ZERO, segs: int = 12) -> MeshInstance3D:
	return Geometry.cylinder(top_r, bottom_r, h, m, pos, segs)


static func sphere(r: float, m: Material, pos: Vector3 = Vector3.ZERO, squash: float = 1.0, segs: int = 12, rings: int = 6) -> MeshInstance3D:
	return Geometry.sphere(r, m, pos, squash, segs, rings)


static func poly(verts: Array, faces: Array, m: Material) -> MeshInstance3D:
	return Geometry.poly(verts, faces, m)


static func frustum(by: float, ty: float, bz0: float, bz1: float, bhw: float,
		tz0: float, tz1: float, thw: float, m: Material) -> MeshInstance3D:
	return Geometry.frustum(by, ty, bz0, bz1, bhw, tz0, tz1, thw, m)


const MB = Geometry.MB


static func _interp(keys: Array, t: float) -> float:
	return Geometry._interp(keys, t)


static func _interp_lin(keys: Array, t: float) -> float:
	return Geometry._interp_lin(keys, t)


static func _loft(mb: MB, p: Dictionary) -> void:
	Geometry._loft(mb, p)


const PAINT_SHADER = Shaders.PAINT_SHADER


static func _paint_mat(color: Color) -> Material:
	return Materials._paint_mat(color)


static func _body_col(t: float, sn: float, _y: float) -> Color:
	return Vehicles._body_col(t, sn, _y)


static func _cabin_col(t: float, sn: float, _y: float) -> Color:
	return Vehicles._cabin_col(t, sn, _y)


const WHEEL_Z = Constants.WHEEL_Z


const WHEEL_R = Constants.WHEEL_R


const ARCH_R = Constants.ARCH_R


static func _station_at(sts: Array, z: float) -> Array:
	return Vehicles._station_at(sts, z)


static func _half_profile(st: Array, y0: float = -1.0) -> Array:
	return Vehicles._half_profile(st, y0)


static func _smooth_stations(stations: Array) -> Array:
	return Vehicles._smooth_stations(stations)


static func _add_frames(sts: Array) -> Array:
	return Vehicles._add_frames(sts)


static func _car_loft(mb: MB, stations: Array, lid: Array = []) -> void:
	Vehicles._car_loft(mb, stations, lid)


static func _trunk_lid(mb: MB, sts: Array, hps: Array, z_h: float, z_e: float) -> void:
	Vehicles._trunk_lid(mb, sts, hps, z_h, z_e)


static func _shrink_ring(ring: Array, f: float, z: float) -> Array:
	return Vehicles._shrink_ring(ring, f, z)


static func _rbox(mb: MB, half: Vector3, c: Vector3, n: float = 8.0) -> void:
	Vehicles._rbox(mb, half, c, n)


static func _car_meshes(kind: int) -> Array:
	return Vehicles._car_meshes(kind)


const CAR_SCALE = Constants.CAR_SCALE


static func _pack_template(root: Node3D) -> PackedScene:
	return Geometry._pack_template(root)


static func build_car(kind: int, color: Color, _stripes: bool = false, style: int = 0) -> Node3D:
	return Vehicles.build_car(kind, color, _stripes, style)

static func build_player_car(color: Color) -> Node3D:
	return Vehicles.build_player_car(color)


static var warmed: Dictionary:
	get:
		return Vehicles.warmed
	set(value):
		Vehicles.warmed = value


## Zeichnet jede Fahrzeugart (und den Geist-Lack), alle Goodies und eine Rampe einmal winzig vor der Kamera, solange der Rennstart noch hinter dem
## schwarzen Bild läuft: so werden die Pipelines jetzt übersetzt und nicht erst, wenn das erste Auto erscheint.
static func warmup_cars(cam: Node3D) -> void:
	var holder := Node3D.new()
	holder.position = Vector3(0.0, 0.0, -4.0)
	cam.add_child(holder)
	for kind in 6:
		var car := Vehicles.build_car(mini(kind, 4), Color(0.8, 0.2, 0.2), false, 0)
		car.scale *= 0.02
		car.position = Vector3((float(kind) - 2.5) * 0.06, 0.0, 0.0)
		if kind == 5:   # Geist-Lack
			for c in car.get_children():
				if c is MeshInstance3D and (c as MeshInstance3D).mesh != null:
					var mi := c as MeshInstance3D
					for k in mi.mesh.get_surface_count():
						var m := mi.get_active_material(k)
						if m != null and m.has_meta("ghost"):
							mi.set_surface_override_material(k, m.get_meta("ghost"))
		holder.add_child(car)
	# Goodies und Rampe: sonst ruckelt das Bild beim ersten Erscheinen (nach ca. 3 s und ca. 7 s)
	for gt in 11:
		var goodie := Objects.build_goodie(gt)
		goodie.scale *= 0.02
		goodie.position = Vector3((float(gt) - 5.0) * 0.06, 0.12, 0.0)
		holder.add_child(goodie)
	var ramp := Objects.build_ramp(2.3, 6.0, 1.6)
	ramp.scale *= 0.02
	ramp.position = Vector3(0.0, -0.12, 0.0)
	holder.add_child(ramp)
	cam.get_tree().create_timer(1.0).timeout.connect(holder.queue_free)


static func prewarm_cars() -> void:
	Vehicles.prewarm_cars()


static func _build_car_uncached(kind: int, paint: Material, style: int = 0) -> Node3D:
	return Vehicles._build_car_uncached(kind, paint, style)


static func _car_details(car: Node3D, kind: int, paint: Material, bump: Material, ry: float, fy: float) -> void:
	Vehicles._car_details(car, kind, paint, bump, ry, fy)


static func _car_style(car: Node3D, kind: int, style: int, paint: Material) -> void:
	Vehicles._car_style(car, kind, style, paint)


static func build_sky_and_light(parent: Node3D) -> void:
	SkyModule.build_sky_and_light(parent)


static func _build_sky3d(parent: Node3D) -> bool:
	return SkyModule._build_sky3d(parent)


static func _alpine_valley_haze(env: Environment) -> void:
	SkyModule._alpine_valley_haze(env)


static func sky3d_ground() -> Color:
	return SkyModule.sky3d_ground()


const MOUNTAIN_SHADER = Shaders.MOUNTAIN_SHADER


static func build_backdrop(parent: Node3D, rng: RandomNumberGenerator) -> Array:
	return SkyModule.build_backdrop(parent, rng)


static func make_ground_piece(seg_len: float, idx: int) -> Node3D:
	return Road.make_ground_piece(seg_len, idx)


static func _puddle_mat() -> StandardMaterial3D:
	return Materials._puddle_mat()


static func make_road_piece(seg_len: float, road_half: float, idx: int) -> Node3D:
	return Road.make_road_piece(seg_len, road_half, idx)


static func merge_static_children(n: Node3D, any_mesh: bool = false) -> void:
	Geometry.merge_static_children(n, any_mesh)


static func _build_road_piece(seg_len: float, road_half: float, idx: int) -> Node3D:
	return Road._build_road_piece(seg_len, road_half, idx)


const TUN_HALF = Constants.TUN_HALF


const TUN_H = Constants.TUN_H


const FEAT_FADE_END = Constants.FEAT_FADE_END


static func _feature_finish(n: Node3D) -> Node3D:
	return Geometry._feature_finish(n)


static func _rock_mat(key: String, tint: Color, tile: float, vertex_colors: bool = false) -> StandardMaterial3D:
	return Materials._rock_mat(key, tint, tile, vertex_colors)


static func _rot_box(size: Vector3, m: Material, pos: Vector3, rz: float) -> MeshInstance3D:
	return Geometry._rot_box(size, m, pos, rz)


static func _tunnel_portal(sl: float) -> Node3D:
	return Road._tunnel_portal(sl)


static func _alpine_feature_nodes(n: Node3D, road_half: float, seg_len: float) -> Dictionary:
	return Road._alpine_feature_nodes(n, road_half, seg_len)


const MOUND_HX = Constants.MOUND_HX


const MOUND_HY = Constants.MOUND_HY


const MOUND_OPEN_Y = Constants.MOUND_OPEN_Y


static func _mound_col(h: float, jit: float) -> Color:
	return Road._mound_col(h, jit)


static func _mound_profile() -> Array:
	return Road._mound_profile()


static func _mound_mesh(l: float) -> ArrayMesh:
	return Road._mound_mesh(l)


const BANK_ANGLE = Constants.BANK_ANGLE


const LAKE_HALF = Constants.LAKE_HALF


const BANK_LEN = Constants.BANK_LEN


static func _slope_box(m: Material, start: Vector3, dir_h: Vector3, size_across: float, y_tilt_axis: int) -> MeshInstance3D:
	return Geometry._slope_box(m, start, dir_h, size_across, y_tilt_axis)


static func _lake_banks(gr: Node3D, wc: float, seg_len: float, cliff: Material) -> Dictionary:
	return Road._lake_banks(gr, wc, seg_len, cliff)


static func _mesh_from_tris(tris: Array) -> ArrayMesh:
	return Geometry._mesh_from_tris(tris)


static func _mound_cap_mesh() -> ArrayMesh:
	return Road._mound_cap_mesh()


static func _mound_cap(portal: Node3D) -> MeshInstance3D:
	return Road._mound_cap(portal)


static func make_pier() -> Node3D:
	return Road.make_pier()


const LAKE_W = Constants.LAKE_W


const LAKE_DEPTH = Constants.LAKE_DEPTH


const LAKE_SHADER = Shaders.LAKE_SHADER


static func _lake_mat() -> ShaderMaterial:
	return Materials._lake_mat()


static func make_lake(length: float) -> MeshInstance3D:
	return Road.make_lake(length)


static func _tube(mb: MB, a: Vector3, b: Vector3, r0: float, r1: float, col: Color, ncols: int = 7, flare: float = 0.0, col_top: Color = Color(-1, 0, 0)) -> void:
	Geometry._tube(mb, a, b, r0, r1, col, ncols, flare, col_top)


static func _blob(mb: MB, c: Vector3, r: float, squash: float, amp: float, col_top: Color, col_bot: Color,
		nz: FastNoiseLite, rows_n: int = 7, cols_n: int = 10, flat: bool = false) -> void:
	Geometry._blob(mb, c, r, squash, amp, col_top, col_bot, nz, rows_n, cols_n, flat)


static func _noise(seed_value: int) -> FastNoiseLite:
	return Geometry._noise(seed_value)


const FOLIAGE_SHADER = Shaders.FOLIAGE_SHADER


const MergeGroup = Geometry.MergeGroup


const CardMB = Geometry.CardMB


static func _stamp(img: Image, x: int, y: int, col: Color) -> void:
	Materials._stamp(img, x, y, col)


static func _leaf_tex() -> ImageTexture:
	return Materials._leaf_tex()


static func _frond_tex() -> ImageTexture:
	return Materials._frond_tex()


static func _foliage_mat(kind: String) -> ShaderMaterial:
	return Materials._foliage_mat(kind)


static func _wood_mat() -> StandardMaterial3D:
	return Materials._wood_mat()


static func _rand_basis(rng: RandomNumberGenerator) -> Basis:
	return Geometry._rand_basis(rng)


static func _lp_mat() -> StandardMaterial3D:
	return Materials._lp_mat()


static func _ftri(mb: MB, a: Vector3, b: Vector3, c: Vector3, col: Color, hint: Vector3) -> void:
	Geometry._ftri(mb, a, b, c, col, hint)


static func _slab(mb: MB, root: Vector3, dir: Vector3, length: float, width: float, droop: float, col: Color) -> void:
	Geometry._slab(mb, root, dir, length, width, droop, col)


static func _pine_mesh(seed_value: int, tall: bool = false, snowy: bool = false, lod: bool = false) -> ArrayMesh:
	return Landscape._pine_mesh(seed_value, tall, snowy, lod)


static func _pine_far_mesh(seed_value: int, tall: bool = false, snowy: bool = false) -> ArrayMesh:
	return Landscape._pine_far_mesh(seed_value, tall, snowy)


static func _merge_meshes(parts: Array) -> ArrayMesh:
	return Geometry._merge_meshes(parts)


static func forest_slab_mesh(seed_value: int, density: float = 1.0, snowy: bool = false) -> ArrayMesh:
	return Landscape.forest_slab_mesh(seed_value, density, snowy)


static func desert_slab_mesh(seed_value: int, density: float = 1.0) -> ArrayMesh:
	return Landscape.desert_slab_mesh(seed_value, density)


static func _leaf_mesh(seed_value: int, kind: int, lod: bool = false) -> ArrayMesh:
	return Landscape._leaf_mesh(seed_value, kind, lod)


static func _stump_mesh(seed_value: int) -> ArrayMesh:
	return Landscape._stump_mesh(seed_value)


static func _log_mesh(seed_value: int) -> ArrayMesh:
	return Landscape._log_mesh(seed_value)


static func _bush_mesh(seed_value: int) -> ArrayMesh:
	return Landscape._bush_mesh(seed_value)


static func _rock_mesh(seed_value: int, red: bool = false, snowy: bool = false) -> ArrayMesh:
	return Landscape._rock_mesh(seed_value, red, snowy)


const HILL_U = Constants.HILL_U


const HILL_H = Constants.HILL_H


const ALPINE_HAZE_TOP = Constants.ALPINE_HAZE_TOP


const ALPINE_FOGBANK_CHANCE = Constants.ALPINE_FOGBANK_CHANCE


const ALPINE_HAZE_BASE = Constants.ALPINE_HAZE_BASE


const ALPINE_HAZE_DENSITY = Constants.ALPINE_HAZE_DENSITY


const HILL_TREE_LINE = Constants.HILL_TREE_LINE


static func hill_height(u: float) -> float:
	return Landscape.hill_height(u)


static func _hill_mesh(side: float, idx: int, l: float) -> ArrayMesh:
	return Landscape._hill_mesh(side, idx, l)


const HILL_SHADER = Shaders.HILL_SHADER


static func apply_ring_fade(n: Node) -> void:
	Landscape.apply_ring_fade(n)


static func _hill_mat() -> ShaderMaterial:
	return Materials._hill_mat()


static func _mound_mat() -> ShaderMaterial:
	return Materials._mound_mat()


static func make_hill_pair(l: float, idx: int) -> Array:
	return Landscape.make_hill_pair(l, idx)


static func _cliff_mesh(seed_value: int) -> ArrayMesh:
	return Landscape._cliff_mesh(seed_value)


static func _cactus_mesh(seed_value: int) -> ArrayMesh:
	return Landscape._cactus_mesh(seed_value)


static func _dry_bush_mesh(seed_value: int, snowy: bool = false) -> ArrayMesh:
	return Landscape._dry_bush_mesh(seed_value, snowy)


static func _dead_tree_mesh(seed_value: int) -> ArrayMesh:
	return Landscape._dead_tree_mesh(seed_value)


static func _butte_mesh(seed_value: int) -> ArrayMesh:
	return Landscape._butte_mesh(seed_value)


static func _flower_mesh(seed_value: int) -> ArrayMesh:
	return Landscape._flower_mesh(seed_value)


static func _mushroom_mesh(seed_value: int) -> ArrayMesh:
	return Landscape._mushroom_mesh(seed_value)


static func _fern_mesh(seed_value: int) -> ArrayMesh:
	return Landscape._fern_mesh(seed_value)


static func _shaft_node(rng: RandomNumberGenerator) -> Node3D:
	return Landscape._shaft_node(rng)


static func _fogbank_node(rng: RandomNumberGenerator) -> Node3D:
	return Landscape._fogbank_node(rng)


static func _variants(kind: String, count: int) -> Array:
	return Landscape._variants(kind, count)


const SIGN_JOKES = Constants.SIGN_JOKES


static func _sign_node(rng: RandomNumberGenerator) -> Node3D:
	return Landscape._sign_node(rng)


static func _snow_item(rng: RandomNumberGenerator, force: String, tree_mat: Material) -> Node3D:
	return Landscape._snow_item(rng, force, tree_mat)


static func _pavement_texture() -> ImageTexture:
	return Materials._pavement_texture()


const CITY_X_REACH = Constants.CITY_X_REACH


static func _city_roadside(n: Node3D, road_half: float, seg_len: float, idx: int) -> void:
	City._city_roadside(n, road_half, seg_len, idx)


static func _city_crossing(road_half: float, seg_len: float, idx: int) -> Node3D:
	return City._city_crossing(road_half, seg_len, idx)


static func _pbox(parent: Node3D, size: Vector3, m: Material, pos: Vector3) -> void:
	City._pbox(parent, size, m, pos)


static func _parked_car(rng: RandomNumberGenerator) -> Node3D:
	return City._parked_car(rng)


static func _traffic_light(n: Node3D, road_half: float, sx: float, green: bool, z0: float = 0.0) -> void:
	City._traffic_light(n, road_half, sx, green, z0)


static func _prop_node(kind: String) -> Node3D:
	return City._prop_node(kind)


const CITY_SHADER = Shaders.CITY_SHADER


const C_WALL = Constants.C_WALL


const C_ROOF = Constants.C_ROOF


const C_TRIM = Constants.C_TRIM


const C_AWN = Constants.C_AWN


const C_METAL = Constants.C_METAL


static func _city_mat(pal: int, sd: float) -> ShaderMaterial:
	return Materials._city_mat(pal, sd)


static func _bq(st: SurfaceTool, p0: Vector3, p1: Vector3, y0: float, y1: float, nrm: Vector3, u0: float, col: Color = C_WALL) -> void:
	City._bq(st, p0, p1, y0, y1, nrm, u0, col)


static func _roofq(st: SurfaceTool, x0: float, x1: float, z0: float, z1: float, y: float, col: Color, along_x: bool) -> void:
	City._roofq(st, x0, x1, z0, z1, y, col, along_x)


static func _abox(st: SurfaceTool, c: Vector3, s: Vector3, col: Color, along_x: bool = true) -> void:
	City._abox(st, c, s, col, along_x)


static func _fbox(st: SurfaceTool, p0: Vector3, dir: Vector3, nrm: Vector3, t: float, y: float, o: float, along: float, hh: float, depth: float, col: Color) -> void:
	City._fbox(st, p0, dir, nrm, t, y, o, along, hh, depth, col)


static func _bldg_block(st: SurfaceTool, w: float, d: float, y0: float, y1: float, cx: float, cz: float, uoff: float, opt: Dictionary = {}) -> void:
	City._bldg_block(st, w, d, y0, y1, cx, cz, uoff, opt)


static func _bldg_mesh(w: float, d: float, h: float, base: float, uoff: float, style: int, sd: int) -> ArrayMesh:
	return City._bldg_mesh(w, d, h, base, uoff, style, sd)


static func _city_variants(kind: String) -> Array:
	return City._city_variants(kind)


static func _lamp_node() -> Node3D:
	return City._lamp_node()


static func _city_tree(rng: RandomNumberGenerator) -> Node3D:
	return City._city_tree(rng)


static func _city_item(rng: RandomNumberGenerator, force: String) -> Node3D:
	return City._city_item(rng, force)


static func _build_skyline(root: Node3D) -> void:
	City._build_skyline(root)


static func _chalet_node(rng: RandomNumberGenerator) -> Node3D:
	return Landscape._chalet_node(rng)


static func _cow_node(rng: RandomNumberGenerator) -> Node3D:
	return Landscape._cow_node(rng)


static func _alpine_item(rng: RandomNumberGenerator, force: String) -> Node3D:
	return Landscape._alpine_item(rng, force)


const PINE_LOD_DIST = Constants.PINE_LOD_DIST
const LEAF_LOD_DIST = Constants.LEAF_LOD_DIST


const SNOW_PINE_VARIANTS = Constants.SNOW_PINE_VARIANTS


const LOD_FADE = Constants.LOD_FADE


const RING_FADE_END = Constants.RING_FADE_END


const RING_FADE_LEN = Constants.RING_FADE_LEN


const SLAB_LEN = Constants.SLAB_LEN


const SLAB_NEAR = Constants.SLAB_NEAR


const SLAB_FAR = Constants.SLAB_FAR


const DSLAB_NEAR = Constants.DSLAB_NEAR


const DSLAB_FAR = Constants.DSLAB_FAR


const PINE_VARIANTS = Constants.PINE_VARIANTS


const LEAF_VARIANTS = Constants.LEAF_VARIANTS


const BIRCH_VARIANTS = Constants.BIRCH_VARIANTS


const SMALL_VIS_DIST = Constants.SMALL_VIS_DIST


static func scenery_item(rng: RandomNumberGenerator, force: String = "") -> Node3D:
	return Landscape.scenery_item(rng, force)


static var _goodie_tpl: Dictionary:
	get:
		return Objects._goodie_tpl
	set(value):
		Objects._goodie_tpl = value


static var _ramp_tpl: Dictionary:
	get:
		return Objects._ramp_tpl
	set(value):
		Objects._ramp_tpl = value


static func build_goodie(type: int) -> Node3D:
	return Objects.build_goodie(type)


static func _build_goodie_uncached(type: int) -> Node3D:
	return Objects._build_goodie_uncached(type)


static func _checker_mat(cols: int, rows: int) -> StandardMaterial3D:
	return Materials._checker_mat(cols, rows)


static func build_gate(finish: bool, half_w: float, text: String) -> Node3D:
	return Objects.build_gate(finish, half_w, text)


static func build_ramp(half_w: float, length: float, height: float) -> Node3D:
	return Objects.build_ramp(half_w, length, height)


static func _build_ramp_uncached(half_w: float, length: float, height: float) -> Node3D:
	return Objects._build_ramp_uncached(half_w, length, height)
