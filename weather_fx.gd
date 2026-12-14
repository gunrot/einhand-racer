extends RefCounted
## Wetter- und Staubeffekte: Staubfahne hinter dem Auto (Gischt bei Regen), Sandwehen bzw.
## Schneeflocken, Regenstriche, Blitz und Donner. `host` ist der Main-Node.

const Gfx := preload("res://gfx.gd")
const Cfg := preload("res://cfg.gd")

var host   # Main-Node (untypisiert: rng, play_sfx und add_child werden dynamisch genutzt)
var dust_trail: CPUParticles3D   # Staub/Gischt hinter dem Auto
var wind_dust: CPUParticles3D    # Sandwehen oder Schneeflocken
var rain_fx: CPUParticles3D
var flash_rect: ColorRect        # weißer Schleier für den Blitz (nur bei Regen)
var flash_a := 0.0
var flash_timer := 7.0
var flash_second := -1.0
var thunder_in := -1.0


func _init(h) -> void:
	host = h


## Erzeugt die Effekte passend zur Umgebung: Staub in Wüste/Schnee/Regen, Regenstriche bei Regen.
func build() -> void:
	_build_dust()
	if Gfx.rain and Gfx.biome != 2:
		_build_rain()


## Blitzlicht: weißer Schleier über dem Bild (nur bei Regen); `layer` ist die HUD-Ebene.
func build_flash(layer: CanvasLayer) -> void:
	if not Gfx.rain or Gfx.biome == 2:
		return
	flash_rect = ColorRect.new()
	flash_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash_rect.color = Color(0.85, 0.90, 1.0, 0.0)
	layer.add_child(flash_rect)


## Staubfahne aus (Explosion, Game Over).
func stop_trail() -> void:
	if dust_trail != null:
		dust_trail.emitting = false


## Im Cockpit würden Sandwehen als große Flecken über dem Armaturenbrett schweben.
func set_cockpit(on: bool) -> void:
	if wind_dust != null:
		wind_dust.visible = not on


static var _dust_tex: ImageTexture = null   # einmal erzeugt: das Rauschen pro Partikelstoß neu zu rechnen kostete ~10 ms


static func _dust_material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = _dust_texture()
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	m.no_depth_test = false
	return m


static func _dust_texture() -> ImageTexture:
	if _dust_tex != null:
		return _dust_tex
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	var nz := FastNoiseLite.new()
	nz.seed = 21
	nz.frequency = 0.08
	for y in 64:
		for x in 64:
			var d := Vector2(float(x) - 31.5, float(y) - 31.5).length() / 32.0
			var a := clampf(1.0 - d, 0.0, 1.0)
			a = a * a * (3.0 - 2.0 * a)
			a *= clampf(0.5 + 0.8 * (nz.get_noise_2d(float(x), float(y)) * 0.5 + 0.5), 0.0, 1.0)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a))
	_dust_tex = ImageTexture.create_from_image(img)
	return _dust_tex

func _dust_particles(amount: int, life: float, c0: Color, c1: Color, s0: float, s1: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.local_coords = false
	p.direction = Vector3(0, 0, 1)
	p.angle_min = -180.0
	p.angle_max = 180.0
	p.scale_amount_min = s0
	p.scale_amount_max = s1
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var g := Gradient.new()
	g.set_color(0, c0)
	g.set_color(1, c1)
	p.color_ramp = g
	var qm := QuadMesh.new()
	qm.size = Vector2(1.0, 1.0)
	p.mesh = qm
	p.material_override = _dust_material()
	host.add_child(p)
	return p

## One palette and particle budget per biome; snow replaces rain in freezing weather.
static func profile(biome: int, wet: bool, night: bool = false) -> Dictionary:
	var colors := [Color("899787"), Color("c5a16d"), Color("dcebf2"), Color("899ba8"), Color("b2b6a8"), Color("98a089"), Color("a39d92"), Color("b5b49a"), Color("a8957a")]
	var tint: Color = colors[clampi(biome, 0, 8)]
	if wet and biome != 2:
		tint = tint.lerp(Color("b2cbd4"), 0.72)
	if night:
		tint = tint * Color(0.48, 0.57, 0.72, 1.0)
	return {"tint": tint, "snow": biome == 2, "wet": wet and biome != 2,
		"rain_amount": [780, 520, 0, 1000, 860, 820, 960, 820, 860][clampi(biome, 0, 8)],
		"wind": [0.12, 0.55, 0.28, 0.08, 0.38, 0.22, 0.10, 0.45, 0.30][clampi(biome, 0, 8)]}

func _build_dust() -> void:
	var style := profile(Gfx.biome, Gfx.rain, Gfx.night)
	var snowy: bool = style["snow"]
	var wet: bool = style["wet"]
	var tint: Color = style["tint"]
	dust_trail = _dust_particles(maxi(int(48 * Cfg.f("particle_density")), 4), 0.45 if wet else 0.85,
		Color(tint, 0.14 if wet else 0.26), Color(tint, 0), 0.18 if wet else 0.45, 0.55 if wet else 1.25)
	dust_trail.spread = 28.0
	dust_trail.gravity = Vector3(0, -0.7 if wet else 0.45, 0)
	dust_trail.emission_shape = CPUParticles3D.EMISSION_SHAPE_POINTS
	dust_trail.emission_points = PackedVector3Array([Vector3(-0.85, 0, 0), Vector3(0.85, 0, 0)])
	dust_trail.emitting = false
	wind_dust = _dust_particles(maxi(int((220 if snowy else 48) * Cfg.f("particle_density")), 4),
		3.0 if snowy else 2.0, Color(tint, 0), Color(tint, 0), 0.045 if snowy else 0.35, 0.11 if snowy else 0.85)
	var ramp := Gradient.new()
	ramp.set_color(0, Color(tint, 0))
	ramp.add_point(0.2, Color(tint, 0.65 if snowy else 0.12))
	ramp.add_point(0.7, Color(tint, 0.45 if snowy else 0.08))
	ramp.set_color(1, Color(tint, 0))
	wind_dust.color_ramp = ramp
	wind_dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	wind_dust.emission_box_extents = Vector3(26, 8 if snowy else 1.0, 42)
	wind_dust.position = Vector3(0, 8 if snowy else 0.8, -36)
	wind_dust.direction = Vector3(float(style["wind"]), -0.3 if snowy else 0, 1).normalized()
	wind_dust.spread = 18.0
	wind_dust.gravity = Vector3(0, -1.0, 0) if snowy else Vector3.ZERO
	wind_dust.emitting = snowy or (Gfx.biome == 1 and not wet)

func _build_rain() -> void:
	rain_fx = CPUParticles3D.new()
	rain_fx.amount = maxi(int(profile(Gfx.biome, true)["rain_amount"] * Cfg.f("particle_density")), 24)
	rain_fx.lifetime = 0.65
	rain_fx.preprocess = 0.65
	rain_fx.local_coords = false
	rain_fx.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	rain_fx.emission_box_extents = Vector3(24.0, 0.5, 42.0)
	rain_fx.position = Vector3(0.0, 14.0, -28.0)
	rain_fx.direction = Vector3(0.0, -1.0, 0.5).normalized()
	rain_fx.spread = 1.5
	rain_fx.gravity = Vector3.ZERO
	rain_fx.initial_velocity_min = 30.0
	rain_fx.initial_velocity_max = 36.0
	rain_fx.particle_flag_align_y = true
	rain_fx.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var bm := BoxMesh.new()
	bm.size = Vector3(0.012, 0.65, 0.012)
	rain_fx.mesh = bm
	var rm := StandardMaterial3D.new()
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rm.albedo_color = Color(profile(Gfx.biome, true, Gfx.night)["tint"], 0.28)
	rain_fx.material_override = rm
	host.add_child(rain_fx)
	rain_fx.emitting = true

## Regenstriche folgen dem Tempo (die Welt läuft auf uns zu); gelegentlich ein Blitz.
func update_rain(delta: float, cur_speed: float, sheltered: bool = false) -> void:
	if rain_fx != null:
		rain_fx.visible = not sheltered
		rain_fx.emitting = not sheltered
		var v := Vector3(float(profile(Gfx.biome, true)["wind"]) * 5.0, -26.0, maxf(cur_speed, 0.0) * 0.65)
		rain_fx.direction = v.normalized()
		rain_fx.initial_velocity_min = v.length() * 0.95
		rain_fx.initial_velocity_max = v.length() * 1.05
	if flash_rect == null:
		return
	flash_timer -= delta
	if flash_timer <= 0.0:
		flash_a = 0.18
		flash_second = 0.16 if host.rng.randf() < 0.5 else -1.0
		flash_timer = host.rng.randf_range(8.0, 20.0)
		thunder_in = host.rng.randf_range(0.4, 1.8)   # Donner kommt nach dem Blitz
	if flash_second >= 0.0:
		flash_second -= delta
		if flash_second < 0.0:
			flash_a = 0.12
			flash_second = -1.0
	if thunder_in >= 0.0:
		thunder_in -= delta
		if thunder_in < 0.0:
			host.audio.play_sfx("thunder", -3.0, host.rng.randf_range(0.85, 1.1))
			thunder_in = -1.0
	flash_a = maxf(0.0, flash_a - delta * 2.6)
	flash_rect.color = Color(0.85, 0.90, 1.0, flash_a * (0.15 if sheltered else 1.0))

func update_dust(grounded: bool, player_pos: Vector3, cur_speed: float, sheltered: bool = false) -> void:
	if dust_trail == null:
		return
	# Dry paved roads should not obscure the rear of the car with a dust cloud.
	var loose_or_wet := Gfx.rain or Gfx.biome in [1, 2]
	dust_trail.emitting = grounded and cur_speed > 5.0 and loose_or_wet and not sheltered
	dust_trail.visible = not sheltered
	dust_trail.position = Vector3(player_pos.x, player_pos.y + 0.15, player_pos.z + 1.8)
	var v := maxf(cur_speed, 0.0) * 0.18
	dust_trail.initial_velocity_min = v * 0.7
	dust_trail.initial_velocity_max = v * 1.1
	var w := maxf(cur_speed, 0.0) * 0.5 + 2.0
	wind_dust.initial_velocity_min = w
	wind_dust.initial_velocity_max = w * 1.15
