extends GutTest

const Link := preload("res://sky3d_link.gd")
const Gfx := preload("res://gfx.gd")

class Properties:
	extends RefCounted
	var sky_material := ShaderMaterial.new()
	var values := {}
	var writes := 0
	func _get(key: StringName): return values.get(key)
	func _set(key: StringName, value) -> bool:
		values[key] = value
		writes += 1
		return true

class EmptyPlayer:
	extends RefCounted
	func get_node_or_null(_path): return null

class Host:
	extends RefCounted
	var player := EmptyPlayer.new()
	var sky
	func get_node_or_null(_path): return sky
	func find_child(_pattern, _recursive, _owned): return null

func test_fixed_lighting_is_cached_but_weather_and_sun_changes_are_applied() -> void:
	var saved := [Gfx.biome, Gfx.tod, Gfx.rain]
	Gfx.biome = 4
	Gfx.set_tod(1)
	Gfx.rain = false
	var dome := Properties.new()
	dome.sky_material.shader = preload("res://addons/sky_3d/shaders/SkyMaterial.gdshader")
	dome.values = {"sun_altitude": 0.3}
	var sky := Properties.new()
	sky.values = {"sky": dome, "environment": Environment.new(), "sun": null}
	var host := Host.new()
	host.sky = sky
	var link := Link.new(host)
	link.update(0.016)
	var initial := sky.writes + dome.writes
	assert_gt(initial, 0)
	for i in 60: link.update(0.016)
	assert_eq(sky.writes + dome.writes, initial, "fixed conditions do not invoke the addon's setters every frame")
	Gfx.rain = true
	link.update(0.016)
	var rainy := sky.writes + dome.writes
	assert_gt(rainy, initial)
	dome.values["sun_altitude"] = 1.5
	link.update(0.016)
	assert_gt(sky.writes + dome.writes, rainy, "sun-angle changes invalidate cached lighting")
	Gfx.biome = saved[0]
	Gfx.set_tod(saved[1])
	Gfx.rain = saved[2]
