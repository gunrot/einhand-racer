extends RefCounted
## Physical surface palettes and lighting targets shared by both sky implementations.

## Gesamtbelichtung etwas zurücknehmen (Bild wirkte überbelichtet).
const EXPOSURE_TRIM := 0.88

const STYLES := [
	{"terrain": "soil", "ground": Color(0.17, 0.22, 0.10), "road": Color(0.27, 0.285, 0.29), "gravel": Color(0.29, 0.25, 0.18), "rock": Color(0.90, 0.98, 0.90), "sun": Color(1.0, 0.91, 0.76), "fog": Color(0.43, 0.53, 0.47), "density": 0.0026, "exposure": 0.98, "ambient": 0.90, "saturation": 0.94},
	{"terrain": "sand", "ground": Color(0.78, 0.57, 0.34), "road": Color(0.35, 0.31, 0.27), "gravel": Color(0.65, 0.47, 0.29), "rock": Color(1.32, 1.03, 0.77), "sun": Color(1.0, 0.87, 0.67), "fog": Color(0.84, 0.69, 0.50), "density": 0.0024, "exposure": 0.94, "ambient": 0.78, "saturation": 0.99},
	{"terrain": "snow", "ground": Color(0.91, 0.95, 1.0), "road": Color(0.32, 0.35, 0.40), "gravel": Color(0.65, 0.73, 0.83), "rock": Color(0.94, 1.0, 1.08), "sun": Color(1.0, 0.96, 0.88), "fog": Color(0.72, 0.80, 0.91), "density": 0.0016, "exposure": 0.88, "ambient": 0.95, "saturation": 0.90},
	{"terrain": "paving", "ground": Color(0.46, 0.48, 0.51), "road": Color(0.25, 0.265, 0.29), "gravel": Color(0.25, 0.27, 0.30), "rock": Color(0.95, 0.96, 1.0), "sun": Color(1.0, 0.95, 0.86), "fog": Color(0.61, 0.70, 0.81), "density": 0.0022, "exposure": 0.98, "ambient": 0.86, "saturation": 0.93},
	{"terrain": "grass", "ground": Color(0.32, 0.52, 0.16), "road": Color(0.31, 0.32, 0.33), "gravel": Color(0.46, 0.45, 0.40), "rock": Color(1.18, 1.20, 1.16), "sun": Color(1.0, 0.95, 0.87), "fog": Color(0.69, 0.77, 0.85), "density": 0.0018, "exposure": 0.98, "ambient": 0.85, "saturation": 1.0},
	# 5 Dorf: sattes Grünland, warmes Licht, leichter Dunst
	{"terrain": "grass", "ground": Color(0.36, 0.50, 0.18), "road": Color(0.30, 0.305, 0.31), "gravel": Color(0.50, 0.46, 0.38), "rock": Color(1.10, 1.06, 1.0), "sun": Color(1.0, 0.93, 0.80), "fog": Color(0.70, 0.76, 0.80), "density": 0.0020, "exposure": 0.98, "ambient": 0.88, "saturation": 1.0},
	# 6 Kleinstadt: Pflaster, warmes Abendlicht in den Gassen
	{"terrain": "paving", "ground": Color(0.56, 0.52, 0.47), "road": Color(0.29, 0.285, 0.29), "gravel": Color(0.36, 0.34, 0.32), "rock": Color(1.0, 0.97, 0.92), "sun": Color(1.0, 0.92, 0.80), "fog": Color(0.70, 0.73, 0.78), "density": 0.0021, "exposure": 0.98, "ambient": 0.90, "saturation": 1.02},
	# 7 Küste: trockenes Mittelmeer-Grün, kräftige Sonne, klare Luft
	{"terrain": "grass", "ground": Color(0.46, 0.47, 0.22), "road": Color(0.31, 0.31, 0.32), "gravel": Color(0.62, 0.56, 0.44), "rock": Color(1.25, 1.12, 0.95), "sun": Color(1.0, 0.94, 0.82), "fog": Color(0.70, 0.80, 0.90), "density": 0.0013, "exposure": 0.97, "ambient": 0.86, "saturation": 1.04},
	# 8 Herbst: Laub am Boden, tiefe goldene Sonne, leichter Dunst
	{"terrain": "grass", "ground": Color(0.44, 0.40, 0.18), "road": Color(0.29, 0.285, 0.29), "gravel": Color(0.48, 0.42, 0.33), "rock": Color(1.05, 1.0, 0.92), "sun": Color(1.0, 0.86, 0.66), "fog": Color(0.74, 0.70, 0.62), "density": 0.0024, "exposure": 0.98, "ambient": 0.86, "saturation": 1.06},
]


static func style(biome: int) -> Dictionary:
	return STYLES[clampi(biome, 0, STYLES.size() - 1)]


static func lighting(biome: int, dark: float, low: float, golden: float, rain: bool) -> Dictionary:
	var p := style(biome)
	var night_fog := Color(0.085, 0.08, 0.135) if biome == 3 else Color(0.055, 0.085, 0.14)
	var fog: Color = p["fog"]
	if rain:
		fog = fog.lerp(Color(0.54, 0.59, 0.65), 0.65)
	return {
		"exposure": EXPOSURE_TRIM * lerpf(lerpf(p["exposure"], 1.28, low), 1.55 if biome == 2 else 1.85, dark),
		"ambient": lerpf(lerpf(p["ambient"], 1.45, low), 1.75 if biome == 2 else 1.95, dark),
		"fog": fog.lerp(night_fog, dark),
		"density": lerpf(p["density"], 0.0035, dark) + (0.0015 if rain else 0.0),
		"saturation": float(p["saturation"]) * (0.80 if rain else 1.0 - 0.16 * golden),
	}
