extends RefCounted
## Licht-Effekte über der Grundbeleuchtung (Qualitätsregler "post"): Kontaktschatten (SSAO), Spiegelungen auf
## nasser Straße (SSR) und Lichtnebel (volumetrischer Nebel). Gibt es nur im Forward+-Renderer (Windows);
## im Mobile-Renderer (iPhone) bleibt alles aus.

const Settings := preload("res://gfx/settings.gd")
const Constants := preload("res://gfx/constants.gd")

const LUT_N := 16   # Kantenlänge der Farbtabelle (linear gefiltert: 16 reicht, schnell aufgebaut)
static var _lut_cache := {}


static func available() -> bool:
	return RenderingServer.get_current_rendering_method() == "forward_plus"


## Setzt die Effekte für Stufe level (0 aus, 1 Kontaktschatten, 2 alles) im Environment env.
static func apply(env: Environment, level: int) -> void:
	if env == null:
		return
	apply_grading(env)
	var on := available()
	env.ssao_enabled = on and level >= 1
	if env.ssao_enabled:
		env.ssao_radius = 1.2
		env.ssao_intensity = 2.4
		env.ssao_power = 1.4
		env.ssao_detail = 0.6
		env.ssao_horizon = 0.14   # flache Straße verdunkelt sich nicht selbst
		env.ssao_sharpness = 0.98
		env.ssao_light_affect = 0.3   # auch in der Sonne ein Hauch Kontaktschatten
		env.ssao_ao_channel_affect = 0.0
	# Keine Bildschirm-Spiegelungen (SSR) und kein Lichtnebel: aus der Verfolgerkamera kaum sichtbar, aber gut 1 ms
	# teuer. Nasse Straßen bekommen stattdessen Leuchtstreifen unter den Lichtern (vehicles.gd, city.gd).
	env.ssr_enabled = false
	env.volumetric_fog_enabled = false


## Farb-Grading (3D-Farbtabelle nach dem Tonemapping): etwas Kontrast, kühle Schatten und warme Lichter am Tag,
## nachts kühl und weniger gesättigt (der Wald soll nicht grün leuchten), im Regen grauer.
## Die Tabelle wirkt auf beiden Renderern und gehört zum Look, nicht zur Qualitätsstufe: sie ist immer an.
static func apply_grading(env: Environment) -> void:
	if env == null:
		return
	env.adjustment_enabled = true
	env.adjustment_color_correction = grading_lut(Settings.tod, Settings.rain)


static func grading_lut(tod: int, rain: bool) -> ImageTexture3D:
	var key := "%d_%s" % [tod, rain]
	if _lut_cache.has(key):
		return _lut_cache[key]
	var night := tod == Constants.TOD_NIGHT
	var dusk := tod == Constants.TOD_MORNING or tod == Constants.TOD_EVENING
	var sat := 0.68 if night else (0.88 if rain else 1.06)
	var curve := 0.10 if night else (0.12 if rain else 0.18)   # Stärke der S-Kurve (Kontrast)
	var shadow_tint := Vector3(0.94, 0.98, 1.08) if night else Vector3(0.97, 1.0, 1.04)
	var light_tint := Vector3(0.96, 0.99, 1.06) if night else (Vector3(1.0, 1.0, 1.0) if rain else (Vector3(1.06, 1.0, 0.92) if dusk else Vector3(1.03, 1.0, 0.96)))
	var slices: Array[Image] = []
	var n := LUT_N
	for bz in n:
		var data := PackedByteArray()
		data.resize(n * n * 3)
		var o := 0
		for gy in n:
			for rx in n:
				var c := Vector3(float(rx), float(gy), float(bz)) / float(n - 1)
				var l := c.dot(Vector3(0.2126, 0.7152, 0.0722))
				c = Vector3(l, l, l).lerp(c, sat)   # Sättigung
				c = c * shadow_tint.lerp(light_tint, smoothstep(0.15, 0.85, l))
				var sc := Vector3(smoothstep(0.0, 1.0, c.x), smoothstep(0.0, 1.0, c.y), smoothstep(0.0, 1.0, c.z))
				c = c.lerp(sc, curve)   # S-Kurve: dunkle Töne etwas tiefer, helle etwas heller
				data[o] = int(clampf(c.x, 0.0, 1.0) * 255.0 + 0.5)
				data[o + 1] = int(clampf(c.y, 0.0, 1.0) * 255.0 + 0.5)
				data[o + 2] = int(clampf(c.z, 0.0, 1.0) * 255.0 + 0.5)
				o += 3
		slices.append(Image.create_from_data(n, n, false, Image.FORMAT_RGB8, data))
	var tex := ImageTexture3D.new()
	tex.create(Image.FORMAT_RGB8, n, n, n, false, slices)
	_lut_cache[key] = tex
	return tex
