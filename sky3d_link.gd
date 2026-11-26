extends RefCounted
## Test: koppelt das Addon Sky3D an das Spiel. Je dunkler der Himmel, desto heller werden Belichtung,
## Umgebungslicht und Mondlicht, und die Scheinwerfer des Spielerautos gehen an.
## `host` ist der Main-Node.

const Gfx := preload("res://gfx.gd")

var host
var sky   # Sky3D-Node
var _headlight: SpotLight3D
var _mtn: ShaderMaterial   # Material der Berge am Horizont (Mountain-Shader)
var _day_haze := Vector3(0.78, 0.74, 0.58)
const NIGHT_HAZE := Vector3(0.05, 0.08, 0.18)


func _init(h) -> void:
	host = h
	sky = h.get_node_or_null("Sky3D")
	_headlight = h.player.get_node_or_null("Headlight")
	var m := h.find_child("Mountains", true, false) as MeshInstance3D
	if m != null:
		_mtn = m.material_override as ShaderMaterial
		_day_haze = _mtn.get_shader_parameter("haze_c")


## Dunstfarbe am Horizont: Tag, Nacht und dazwischen ein warmer Schimmer bei Dämmerung.
static func haze_color(day: Vector3, night: Vector3, dark: float) -> Vector3:
	var dusk := clampf(1.0 - absf(dark * 2.0 - 1.0), 0.0, 1.0)
	return day.lerp(night, dark) + Vector3(0.35, 0.12, -0.05) * dusk * 0.6


## Dunkelheit 0 (Tag) bis 1 (Nacht) aus der Sonnenhöhe (Bogenmaß; 0 = Horizont).
static func darkness(sun_altitude: float) -> float:
	return clampf((0.05 - sun_altitude) / 0.30, 0.0, 1.0)


## Goldene Stunde 0..1: Sonne tief über dem Horizont, aber noch nicht untergegangen.
static func golden_hour(sun_altitude: float) -> float:
	return clampf((0.30 - sun_altitude) / 0.25, 0.0, 1.0) * (1.0 - darkness(sun_altitude))


func update(_delta: float) -> void:
	if sky == null or sky.sky == null:
		return
	var d := darkness(sky.sky.sun_altitude)
	var golden := golden_hour(sky.sky.sun_altitude)
	if Gfx.rain:   # Regen: dichte Wolkendecke, gedämpftes Sonnenlicht
		sky.sky.cumulus_coverage = 1.0
		sky.sky.cumulus_intensity = 0.3
		sky.sun_energy = 0.3
	else:
		sky.sun_energy = 0.85 * (1.0 - 0.5 * golden)
	# tiefe Sonne: Farben und Nebel abschwächen, sonst wird die ganze Szene orange und wirkt überbelichtet
	sky.environment.adjustment_saturation = 0.95 - 0.25 * golden
	sky.sky.fog_density = lerpf(0.0007, 0.0002, golden)
	sky.tonemap_exposure = lerpf(0.55, 2.2, d)   # tagsüber etwas abdunkeln: die Materialien sind auf die eigene Umgebung abgestimmt
	sky.ambient_energy = lerpf(0.9, 2.6, d)   # tagsüber kräftiger, sonst sind Schattenseiten fast schwarz
	sky.moon_energy = lerpf(0.3, 1.2, d)
	if _headlight != null:
		_headlight.visible = d > 0.05
		_headlight.light_energy = 30.0 * d
	if _mtn != null:
		_mtn.set_shader_parameter("night", d)
		_mtn.set_shader_parameter("haze_c", haze_color(_day_haze, NIGHT_HAZE, d))
