extends RefCounted
## Test: koppelt das Addon Sky3D an das Spiel. Je dunkler der Himmel, desto heller werden Belichtung,
## Umgebungslicht und Mondlicht, und die Scheinwerfer des Spielerautos gehen an.
## `host` ist der Main-Node.

const Gfx := preload("res://gfx.gd")

var host
var sky   # Sky3D-Node
var _headlight: SpotLight3D
var _mtn: ShaderMaterial   # Material der Berge am Horizont (Mountain-Shader)
var _rain_tint := false
var _day_haze := Vector3(0.78, 0.74, 0.58)
const NIGHT_HAZE := Vector3(0.05, 0.08, 0.18)
const RAIN_HAZE := Vector3(0.50, 0.55, 0.63)   # Regendunst: kühles Grau, unabhängig von der Tageszeit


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


## Sky3D liefert `sun_altitude` als Winkel von der Senkrechten (0 = Sonne im Zenit, ±PI/2 = Horizont,
## darüber hinaus unter dem Horizont). Hier wird daraus die Höhe über dem Horizont (Bogenmaß, negativ = unter dem Horizont).
static func elevation(sun_altitude: float) -> float:
	return PI * 0.5 - absf(sun_altitude)


## Dunkelheit 0 (Tag) bis 1 (Nacht) aus der Sonnenhöhe (Bogenmaß; 0 = Horizont).
static func darkness(sun_altitude: float) -> float:
	return clampf((0.05 - sun_altitude) / 0.30, 0.0, 1.0)


## Goldene Stunde 0..1: Sonne tief über dem Horizont, aber noch nicht untergegangen.
## Bodenfarbe unter dem Horizont: bei Regen dunkler und grauer. Sie erscheint als schmaler Streifen am Horizont,
## wo die Grundfläche endet, und muss zum nassen, gedämpft beleuchteten Boden davor passen (sonst leuchtet er orange).
static func ground_for(base: Color, raining: bool) -> Color:
	if not raining:
		return base
	return base.lerp(Color(0.5, 0.5, 0.52), 0.35) * 0.55


## Scheinwerferstärke 0..1: bei Dunkelheit voll, bei tiefer Sonne (Morgen/Abend) halb, bei Regen mindestens fast halb.
static func lamp_level(dark: float, low: float, raining: bool) -> float:
	return maxf(dark, maxf(0.5 * low, (0.45 + 0.35 * low) if raining else 0.0))


static func golden_hour(sun_altitude: float) -> float:
	return clampf((0.30 - sun_altitude) / 0.25, 0.0, 1.0) * (1.0 - darkness(sun_altitude))


func update(_delta: float) -> void:
	if sky == null or sky.sky == null:
		return
	var elev := elevation(sky.sky.sun_altitude)
	var d := darkness(elev)
	var golden := golden_hour(elev)
	sky.sky.ground_color = ground_for(Gfx.sky3d_ground(), Gfx.rain)
	if Gfx.rain:   # Regen: dichte Wolkendecke, gedämpftes Sonnenlicht
		sky.sky.cumulus_coverage = 1.0
		sky.sky.cumulus_intensity = 0.3
		sky.sun_energy = 0.3
		if not _rain_tint:   # kühles Grau statt warmem Abendorange (sonst wird alles braun)
			_rain_tint = true
			sky.sky.atm_horizon_light_tint = Color(0.62, 0.68, 0.78)
			sky.sky.sun_horizon_light_color = Color(0.74, 0.80, 0.90)
	else:
		sky.sun_energy = 1.0 - 0.4 * golden
	# tiefe Sonne: Farben und Nebel abschwächen, sonst wird die ganze Szene orange und wirkt überbelichtet
	sky.environment.adjustment_saturation = (0.62 if Gfx.rain else 0.95 - 0.25 * golden)
	sky.sky.fog_density = lerpf(0.0007, 0.0002, golden)
	var low := clampf((0.9 - elev) / 0.7, 0.0, 1.0)   # 0 = Sonne hoch, 1 = Sonne tief (aber noch am Himmel)
	sky.tonemap_exposure = lerpf(lerpf(1.0, 1.75, low), 2.2, d)
	sky.ambient_energy = lerpf(lerpf(1.0, 2.1, low), 2.4, d)   # tiefe Sonne: Schattenseiten nicht zu dunkel
	if Gfx.biome == 0 and sky.sun != null:   # Wald: bei tiefer Sonne liegt alles im Baumschatten, Schatten dort weicher
		sky.sun.shadow_opacity = lerpf(1.0, 0.55, low * (1.0 - d))
	sky.moon_energy = lerpf(0.3, 1.2, d)
	if _headlight != null:
		var lamp := lamp_level(d, low, Gfx.rain)
		_headlight.visible = lamp > 0.05
		_headlight.light_energy = 30.0 * lamp
	if _mtn != null:
		_mtn.set_shader_parameter("night", d)
		var hz := haze_color(_day_haze, NIGHT_HAZE, d)
		if Gfx.rain:   # bei Regen kein warmer Dämmerungsschimmer: der Dunst bleibt grau
			hz = RAIN_HAZE.lerp(NIGHT_HAZE, d)
		_mtn.set_shader_parameter("haze_c", hz)
