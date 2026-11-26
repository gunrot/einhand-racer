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
	if Gfx.biome == 1 or Gfx.biome == 2 or Gfx.rain:
		_build_dust()
	if Gfx.rain:
		_build_rain()


## Blitzlicht: weißer Schleier über dem Bild (nur bei Regen); `layer` ist die HUD-Ebene.
func build_flash(layer: CanvasLayer) -> void:
	if not Gfx.rain:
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


static func _dust_material() -> StandardMaterial3D:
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
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	m.no_depth_test = false
	return m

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

func _build_dust() -> void:
	var snowy := Gfx.biome == 2
	var tc := Color(0.95, 0.97, 1.0) if snowy else Color(0.86, 0.68, 0.46)
	var wc := Color(0.97, 0.98, 1.0) if snowy else Color(0.92, 0.76, 0.54)
	if Gfx.rain and not snowy:   # Gischt statt Staub
		tc = Color(0.72, 0.76, 0.84)
		wc = tc
	if Gfx.night:   # im Mondlicht: Staub und Flocken dunkler und bläulich
		tc = tc * Color(0.38, 0.45, 0.68)
		wc = wc * Color(0.50, 0.58, 0.80)
	dust_trail = _dust_particles(maxi(int(46 * Cfg.f("particle_density")), 8), 1.1, Color(tc.r, tc.g, tc.b, 0.55), Color(tc.r, tc.g, tc.b, 0.0), 1.6, 3.4)
	dust_trail.spread = 22.0
	dust_trail.gravity = Vector3(0, 0.8, 0)
	dust_trail.emitting = false
	# Wüste: feiner Sand, der quer weht. Schnee: Flocken, die langsam fallen.
	wind_dust = _dust_particles(maxi(int((260 if snowy else 70) * Cfg.f("particle_density")), 10), 2.4 if snowy else 1.7, Color(wc.r, wc.g, wc.b, 0.0), Color(wc.r, wc.g, wc.b, 0.0), 0.10 if snowy else 0.5, 0.22 if snowy else 1.3)
	var gr := Gradient.new()
	gr.set_color(0, Color(wc.r, wc.g, wc.b, 0.0))
	gr.add_point(0.25, Color(wc.r, wc.g, wc.b, 0.85 if snowy else 0.30))
	gr.set_color(1, Color(wc.r, wc.g, wc.b, 0.0))
	wind_dust.color_ramp = gr
	wind_dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	wind_dust.emission_box_extents = Vector3(30.0, 5.0 if snowy else 1.6, 55.0)
	wind_dust.position = Vector3(0.0, 5.0 if snowy else 1.8, -30.0)
	wind_dust.direction = Vector3(0.25 if snowy else 0.4, 0.0, 1.0)
	wind_dust.spread = 12.0
	wind_dust.gravity = Vector3(0.0, -1.6, 0.0) if snowy else Vector3.ZERO
	wind_dust.emitting = not (Gfx.rain and not snowy)   # bei Regen weht kein Sand

func _build_rain() -> void:
	rain_fx = CPUParticles3D.new()
	rain_fx.amount = maxi(int(1500 * Cfg.f("particle_density")), 200)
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
	bm.size = Vector3(0.02, 1.0, 0.02)
	rain_fx.mesh = bm
	var rm := StandardMaterial3D.new()
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rm.albedo_color = Color(0.62, 0.70, 0.92, 0.42) if Gfx.night else Color(0.80, 0.86, 0.96, 0.50)
	rain_fx.material_override = rm
	host.add_child(rain_fx)
	rain_fx.emitting = true

## Regenstriche folgen dem Tempo (die Welt läuft auf uns zu); gelegentlich ein Blitz.
func update_rain(delta: float, cur_speed: float) -> void:
	if rain_fx != null:
		var v := Vector3(0.0, -26.0, cur_speed * 0.95)
		rain_fx.direction = v.normalized()
		rain_fx.initial_velocity_min = v.length() * 0.95
		rain_fx.initial_velocity_max = v.length() * 1.05
	if flash_rect == null:
		return
	flash_timer -= delta
	if flash_timer <= 0.0:
		flash_a = 0.5
		flash_second = 0.16 if host.rng.randf() < 0.5 else -1.0
		flash_timer = host.rng.randf_range(8.0, 20.0)
		thunder_in = host.rng.randf_range(0.4, 1.8)   # Donner kommt nach dem Blitz
	if flash_second >= 0.0:
		flash_second -= delta
		if flash_second < 0.0:
			flash_a = 0.4
			flash_second = -1.0
	if thunder_in >= 0.0:
		thunder_in -= delta
		if thunder_in < 0.0:
			host.audio.play_sfx("thunder", -3.0, host.rng.randf_range(0.85, 1.1))
			thunder_in = -1.0
	flash_a = maxf(0.0, flash_a - delta * 2.6)
	flash_rect.color = Color(0.85, 0.90, 1.0, flash_a)

func update_dust(grounded: bool, player_pos: Vector3, cur_speed: float) -> void:
	if dust_trail == null:
		return
	dust_trail.emitting = grounded
	dust_trail.position = Vector3(player_pos.x, 0.25, player_pos.z + 2.3)
	var v := cur_speed * 0.45
	dust_trail.initial_velocity_min = v * 0.7
	dust_trail.initial_velocity_max = v * 1.1
	var w := cur_speed * 0.9
	wind_dust.initial_velocity_min = w
	wind_dust.initial_velocity_max = w * 1.15
