extends GutTest

const Weather := preload("res://weather_fx.gd")
const Fx := preload("res://fx.gd")
const Gfx := preload("res://gfx.gd")
const Cfg := preload("res://cfg.gd")
const Hud := preload("res://hud.gd")

class Host:
	extends Node3D
	var rng := RandomNumberGenerator.new()

var original_biome: int
var original_rain: bool
var original_tod: int

func before_each() -> void:
	original_biome = Gfx.biome
	original_rain = Gfx.rain
	original_tod = Gfx.tod
	Cfg._ensure()

func after_each() -> void:
	Gfx.biome = original_biome
	Gfx.rain = original_rain
	Gfx.set_tod(original_tod)

func test_biomes_have_distinct_weather_palettes_and_snow_replaces_rain() -> void:
	var colors := []
	for biome in 5:
		var dry := Weather.profile(biome, false)
		colors.append(dry["tint"])
		var wet := Weather.profile(biome, true)
		assert_eq(bool(wet["snow"]), biome == 2)
		assert_eq(bool(wet["wet"]), biome != 2)
		assert_lt((Weather.profile(biome, true, true)["tint"] as Color).v, (wet["tint"] as Color).v)
	for i in 5:
		for j in range(i + 1, 5):
			assert_ne(colors[i], colors[j])

func test_tunnel_hides_rain_and_spray_and_restores_them_at_exit() -> void:
	Gfx.biome = 4
	Gfx.rain = true
	var host := Host.new()
	add_child_autofree(host)
	var weather := Weather.new(host)
	weather.build()
	var overlay := CanvasLayer.new()
	host.add_child(overlay)
	weather.build_flash(overlay)
	weather.flash_timer = 10.0
	weather.flash_a = 0.1
	weather.update_rain(0.0, 60.0, true)
	weather.update_dust(true, Vector3.ZERO, 60.0, true)
	assert_false(weather.rain_fx.visible)
	assert_false(weather.rain_fx.emitting)
	assert_false(weather.dust_trail.visible)
	assert_false(weather.dust_trail.emitting)
	assert_lt(weather.flash_rect.color.a, 0.02)
	weather.update_rain(0.0, 60.0, false)
	weather.update_dust(true, Vector3.ZERO, 60.0, false)
	assert_true(weather.rain_fx.visible)
	assert_true(weather.rain_fx.emitting)
	assert_true(weather.dust_trail.visible)
	assert_true(weather.dust_trail.emitting)
	assert_lt(weather.dust_trail.lifetime, 0.5)
	assert_lt(weather.dust_trail.scale_amount_max, 0.6)

func test_weather_emitters_follow_elevation_and_stop_when_airborne_or_stationary() -> void:
	for biome in 5:
		for wet in [false, true]:
			Gfx.biome = biome
			Gfx.rain = wet
			var host := Host.new()
			add_child(host)
			var weather := Weather.new(host)
			weather.build()
			var overlay := CanvasLayer.new()
			host.add_child(overlay)
			weather.build_flash(overlay)
			assert_eq(weather.rain_fx != null, wet and biome != 2)
			assert_eq(weather.flash_rect != null, wet and biome != 2)
			assert_eq(weather.wind_dust.emitting, biome == 2 or (biome == 1 and not wet))
			weather.update_dust(true, Vector3(2, 7, 9), 60)
			assert_eq(weather.dust_trail.emitting, Gfx.rain or Gfx.biome in [1, 2])
			assert_almost_eq(weather.dust_trail.position.y, 7.15, 0.001)
			weather.update_dust(false, Vector3.ZERO, 60)
			assert_false(weather.dust_trail.emitting)
			weather.update_dust(true, Vector3.ZERO, 0)
			assert_false(weather.dust_trail.emitting)
			weather.stop_trail()
			host.free()

func test_collision_particles_are_short_lived_directional_and_release_on_finish() -> void:
	var host := Host.new()
	add_child_autofree(host)
	var fx := Fx.new(host)
	fx.collision(Vector3(2, 3, 4), Vector3.LEFT, 0.8, true)
	assert_eq(host.get_child_count(), 2)
	for particle: CPUParticles3D in host.get_children():
		assert_true(particle.one_shot)
		assert_lt(particle.lifetime, 0.7)
		assert_lt(particle.direction.x, 0.0)
		assert_eq(particle.position, Vector3(2, 3, 4))
		assert_eq(particle.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
		particle.finished.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_eq(host.get_child_count(), 0)

func test_score_card_is_compact_at_desktop_and_phone_sizes() -> void:
	for view in [Vector2(1280, 720), Vector2(360, 640)]:
		var rects := Hud.layout_rects(view, 1.0)
		var score: Rect2 = rects["score"]
		assert_lte(score.size.y, 42.0)
		assert_almost_eq(score.get_center().x, view.x * 0.5, 0.01)
		assert_false(score.intersects(Rect2(view * Vector2(0.3, 0.3), view * 0.4)))
