extends RefCounted
## Einstellungen: alle Parameter in Gruppen, dazu speicherbare Presets.
## Zwei getrennte Bereiche, jeder mit eigenen Presets:
##   "game"    = Spielverhalten, Strecke, Gegner, Ton
##   "quality" = Grafik und Leistung
## Gespeichert wird in user://einhand_config.json (bei Windows unter %APPDATA%\Godot\app_userdata\...).

const FILE := "user://einhand_config.json"

## Jeder Parameter: k = Schlüssel, g = Gruppe, t = Beschriftung, min/max/step, d = Standardwert, u = Einheit,
## bool = Schalter (0/1), h = Erklärung.
const GAME := [
	# ---- Fahren
	{"k": "base_speed", "g": "Fahren", "t": "Grundtempo", "min": 20.0, "max": 100.0, "step": 1.0, "d": 50.0, "u": " m/s", "h": "Starttempo und Bezug für das Tempo der anderen Autos"},
	{"k": "min_speed", "g": "Fahren", "t": "Mindesttempo", "min": 5.0, "max": 40.0, "step": 1.0, "d": 15.0, "u": " m/s", "h": "langsamer wird man nie"},
	{"k": "max_speed", "g": "Fahren", "t": "Höchsttempo", "min": 50.0, "max": 200.0, "step": 1.0, "d": 105.0, "u": " m/s", "h": "ohne Turbo"},
	{"k": "accel", "g": "Fahren", "t": "Beschleunigung", "min": 5.0, "max": 100.0, "step": 1.0, "d": 30.0, "u": " m/s²", "h": "mit Gas"},
	{"k": "brake", "g": "Fahren", "t": "Bremskraft", "min": 10.0, "max": 150.0, "step": 1.0, "d": 60.0, "u": " m/s²", "h": ""},
	{"k": "coast", "g": "Fahren", "t": "Ausrollen", "min": 0.0, "max": 30.0, "step": 0.5, "d": 6.0, "u": " m/s²", "h": "Verzögerung ohne Gas"},
	{"k": "bump_kmh", "g": "Fahren", "t": "Rempler ohne Schaden bis", "min": 0.0, "max": 100.0, "step": 1.0, "d": 30.0, "u": " km/h", "h": "Annäherungstempo beim Auffahren; darunter kein Lebensverlust"},
	{"k": "max_yaw", "g": "Fahren", "t": "Lenkeinschlag", "min": 0.15, "max": 0.9, "step": 0.01, "d": 0.45, "u": " rad", "h": "maximale Schräglage beim Lenken"},
	{"k": "yaw_rate", "g": "Fahren", "t": "Lenkgeschwindigkeit", "min": 1.0, "max": 12.0, "step": 0.1, "d": 5.0, "u": "", "h": "wie schnell das Auto ein- und ausschlägt"},
	# ---- Steuerung
	{"k": "steer_rise", "g": "Steuerung", "t": "Lenk-Ansprechen", "min": 2.0, "max": 25.0, "step": 0.5, "d": 10.0, "u": "", "h": "Tasten/Stick: wie schnell der Lenkeinschlag aufbaut (kleiner = weicher)"},
	{"k": "steer_return", "g": "Steuerung", "t": "Lenk-Rückstellung", "min": 2.0, "max": 30.0, "step": 0.5, "d": 14.0, "u": "", "h": "wie schnell das Lenkrad nach dem Loslassen zurückgeht"},
	{"k": "lateral_gain", "g": "Steuerung", "t": "Seitliches Tempo", "min": 0.6, "max": 2.5, "step": 0.05, "d": 1.4, "u": " ×", "h": "wie schnell das Auto von links nach rechts kommt"},
	{"k": "slide_amount", "g": "Steuerung", "t": "Schleuderstärke", "min": 0.0, "max": 1.5, "step": 0.05, "d": 0.6, "u": "", "h": "0 = kein Schleudern; bei hartem Lenken rutscht das Heck weg"},
	{"k": "slide_kmh", "g": "Steuerung", "t": "Schleudern ab", "min": 30.0, "max": 220.0, "step": 5.0, "d": 90.0, "u": " km/h", "h": "unter diesem Tempo greifen die Reifen immer"},
	{"k": "steer_damp", "g": "Steuerung", "t": "Lenkung bei Tempo dämpfen", "min": 0.0, "max": 0.8, "step": 0.01, "d": 0.35, "u": "", "h": "0 = bei jedem Tempo gleich viel Einschlag; größer = schnell fahren lenkt weniger scharf"},
	{"k": "pointer_gain", "g": "Steuerung", "t": "Maus/Finger-Empfindlichkeit", "min": 0.1, "max": 1.0, "step": 0.01, "d": 0.35, "u": "", "h": "wie stark das Auto zur Zeigerposition lenkt"},
	{"k": "auto_gas", "g": "Steuerung", "t": "Automatisches Gas", "bool": true, "d": 0.0, "h": "Gas ist immer an, nur bremsen (↓/S) musst du; ideal für eine Hand"},
	# ---- Strecke
	{"k": "curve_amp", "g": "Strecke", "t": "Kurvenstärke", "min": 0.0, "max": 0.010, "step": 0.0001, "d": 0.0040, "u": "", "h": "größer = engere Kurven"},
	{"k": "push_factor", "g": "Strecke", "t": "Fliehkraft", "min": 0.0, "max": 100.0, "step": 1.0, "d": 35.0, "u": "", "h": "drückt das Auto in Kurven nach außen"},
	{"k": "hill_amp", "g": "Strecke", "t": "Hügelhöhe", "min": 0.0, "max": 40.0, "step": 0.5, "d": 12.0, "u": " m", "h": "größer = steilere Berge"},
	{"k": "level_len", "g": "Strecke", "t": "Länge eines Abschnitts", "min": 500.0, "max": 5000.0, "step": 50.0, "d": 1500.0, "u": " m", "h": "danach wird es schwerer"},
	{"k": "sign_chance", "g": "Strecke", "t": "Schilder-Häufigkeit", "min": 0.0, "max": 1.0, "step": 0.01, "d": 0.50, "u": "", "h": "Chance pro Durchlauf (0,5 ≈ alle 200 m)"},
	# ---- Sprünge und Überschlag
	{"k": "gravity", "g": "Sprünge", "t": "Schwerkraft", "min": 8.0, "max": 60.0, "step": 0.5, "d": 24.0, "u": "", "h": "größer = kürzere Sprünge"},
	{"k": "flip_rate", "g": "Sprünge", "t": "Salto-Drehung", "min": 2.0, "max": 20.0, "step": 0.5, "d": 8.0, "u": " rad/s", "h": ""},
	{"k": "flip_tolerance", "g": "Sprünge", "t": "Lande-Toleranz", "min": 0.3, "max": 2.5, "step": 0.05, "d": 1.0, "u": " rad", "h": "so schief darf man noch auf den Rädern landen"},
	{"k": "rollover_speed", "g": "Sprünge", "t": "Überschlag ab Tempo", "min": 30.0, "max": 150.0, "step": 1.0, "d": 75.0, "u": " m/s", "h": "beim Auffahren auf ein Auto"},
	{"k": "ramp_len", "g": "Sprünge", "t": "Rampenlänge", "min": 2.0, "max": 14.0, "step": 0.5, "d": 6.0, "u": " m", "h": ""},
	{"k": "ramp_h", "g": "Sprünge", "t": "Rampenhöhe", "min": 0.4, "max": 4.0, "step": 0.1, "d": 1.6, "u": " m", "h": ""},
	{"k": "ramp_half_w", "g": "Sprünge", "t": "Rampenbreite (halb)", "min": 1.0, "max": 4.0, "step": 0.1, "d": 2.3, "u": " m", "h": ""},
	# ---- Gegner und Spielfluss
	{"k": "traffic_level", "g": "Gegner", "t": "Verkehrsdichte", "min": 1.0, "max": 5.0, "step": 1.0, "d": 3.0, "u": "", "h": "1 = fast leer, 3 = normal, 5 = schwer"},
	{"k": "enemy_gap", "g": "Gegner", "t": "Abstand der Autos", "min": 0.3, "max": 3.0, "step": 0.05, "d": 1.0, "u": " ×", "h": "kleiner = mehr Verkehr"},
	{"k": "hunter_first", "g": "Gegner", "t": "Erster Jäger nach", "min": 3.0, "max": 60.0, "step": 1.0, "d": 16.0, "u": " s", "h": ""},
	{"k": "hunter_min", "g": "Gegner", "t": "Jäger frühestens alle", "min": 3.0, "max": 40.0, "step": 0.5, "d": 11.0, "u": " s", "h": ""},
	{"k": "hunter_max", "g": "Gegner", "t": "Jäger spätestens alle", "min": 4.0, "max": 60.0, "step": 0.5, "d": 18.0, "u": " s", "h": ""},
	{"k": "ramp_min", "g": "Gegner", "t": "Rampen frühestens alle", "min": 2.0, "max": 30.0, "step": 0.5, "d": 7.0, "u": " s", "h": ""},
	{"k": "ramp_max", "g": "Gegner", "t": "Rampen spätestens alle", "min": 3.0, "max": 40.0, "step": 0.5, "d": 13.0, "u": " s", "h": ""},
	{"k": "goodie_min", "g": "Gegner", "t": "Goodies frühestens alle", "min": 1.0, "max": 20.0, "step": 0.5, "d": 2.0, "u": " s", "h": ""},
	{"k": "goodie_max", "g": "Gegner", "t": "Goodies spätestens alle", "min": 2.0, "max": 30.0, "step": 0.5, "d": 4.5, "u": " s", "h": ""},
	{"k": "max_health", "g": "Gegner", "t": "Robustheit", "min": 1.0, "max": 10.0, "step": 1.0, "d": 5.0, "u": "", "h": "wie viel Schaden das Auto aushält (5 = normal)"},
	{"k": "invuln_time", "g": "Gegner", "t": "Unverwundbar nach Treffer", "min": 0.5, "max": 5.0, "step": 0.1, "d": 2.2, "u": " s", "h": "so lange kann nichts mehr Leben kosten"},
	{"k": "turbo_time", "g": "Gegner", "t": "Turbo-Dauer", "min": 1.0, "max": 15.0, "step": 0.5, "d": 4.0, "u": " s", "h": ""},
	{"k": "shield_time", "g": "Gegner", "t": "Schild-Dauer", "min": 1.0, "max": 30.0, "step": 0.5, "d": 8.0, "u": " s", "h": ""},
	{"k": "magnet_time", "g": "Gegner", "t": "Magnet-Dauer", "min": 5.0, "max": 60.0, "step": 1.0, "d": 25.0, "u": " s", "h": "zieht Goodies zu deiner Spur"},
	{"k": "slow_time", "g": "Gegner", "t": "Zeitlupe dauert", "min": 2.0, "max": 30.0, "step": 0.5, "d": 8.0, "u": " s", "h": "In echten Sekunden gerechnet."},
	{"k": "ghost_time", "g": "Gegner", "t": "Geist dauert", "min": 2.0, "max": 30.0, "step": 0.5, "d": 7.0, "u": " s", "h": "Du fährst durch Autos hindurch."},
	{"k": "time_goodie", "g": "Strecke", "t": "Stoppuhr-Goodie gibt", "min": 2.0, "max": 30.0, "step": 0.5, "d": 8.0, "u": " s", "h": "Zusatzzeit auf den Strecken"},
	{"k": "time_factor", "g": "Strecke", "t": "Zeitvorgabe", "min": 0.5, "max": 2.0, "step": 0.05, "d": 1.0, "u": " ×", "h": "Startzeit und Checkpoint-Zeit; größer = leichter"},
	{"k": "double_time", "g": "Gegner", "t": "Doppelte-Punkte-Dauer", "min": 5.0, "max": 60.0, "step": 1.0, "d": 12.0, "u": " s", "h": ""},
	{"k": "combo_time", "g": "Gegner", "t": "Kombo-Zeit", "min": 1.0, "max": 15.0, "step": 0.5, "d": 5.0, "u": " s", "h": ""},
	{"k": "boom_time", "g": "Gegner", "t": "Explosionsdauer", "min": 0.5, "max": 5.0, "step": 0.1, "d": 1.8, "u": " s", "h": "bis Game Over erscheint"},
	{"k": "crash_time", "g": "Gegner", "t": "Überschlag-Dauer", "min": 0.3, "max": 3.0, "step": 0.1, "d": 0.9, "u": " s", "h": "nach misslungener Landung"},
	# ---- Ton
	{"k": "master_db", "g": "Ton", "t": "Gesamtlautstärke", "min": -40.0, "max": 6.0, "step": 1.0, "d": 0.0, "u": " dB", "h": ""},
	{"k": "music_on", "g": "Ton", "t": "Musik", "bool": true, "d": 1.0, "h": "(N schaltet sie im Spiel aus)"},
	{"k": "music_db", "g": "Ton", "t": "Musiklautstärke", "min": -50.0, "max": 0.0, "step": 1.0, "d": -12.0, "u": " dB", "h": "Stücke in audio/music, gemischt"},
	{"k": "engine_db", "g": "Ton", "t": "Motor", "min": -20.0, "max": 10.0, "step": 1.0, "d": 0.0, "u": " dB", "h": "Zuschlag auf die Motorlautstärke"},
	{"k": "siren_db", "g": "Ton", "t": "Jäger-Warnton", "min": -40.0, "max": 6.0, "step": 1.0, "d": -7.0, "u": " dB", "h": ""},
]

const QUALITY := [
	{"k": "msaa", "g": "Bildqualität", "t": "Kantenglättung (MSAA)", "min": 0.0, "max": 4.0, "step": 2.0, "d": 0.0, "u": "×", "h": "0 = aus, 2 oder 4"},
	{"k": "render_scale", "g": "Bildqualität", "t": "3D-Auflösung", "min": 0.4, "max": 1.0, "step": 0.01, "d": 0.72, "u": "", "h": "1,0 = volle Auflösung"},
	{"k": "fsr", "g": "Bildqualität", "t": "Hochskalieren mit FSR", "bool": true, "d": 1.0, "h": "schärfer als einfaches Dehnen, wenn die Auflösung unter 1,0 liegt"},
	{"k": "shadows", "g": "Schatten", "t": "Schatten", "bool": true, "d": 1.0, "h": ""},
	{"k": "shadow_dist", "g": "Schatten", "t": "Schattenreichweite", "min": 15.0, "max": 160.0, "step": 1.0, "d": 45.0, "u": " m", "h": ""},
	{"k": "mtn_steps", "g": "Berge am Horizont", "t": "Rechenschritte", "min": 16.0, "max": 80.0, "step": 1.0, "d": 40.0, "u": "", "h": "mehr = feiner, aber langsamer"},
	{"k": "mtn_step_k", "g": "Berge am Horizont", "t": "Schrittweite", "min": 1.0, "max": 3.0, "step": 0.05, "d": 1.9, "u": " ×", "h": "größer = gröber, aber schneller"},
	{"k": "mtn_sh_steps", "g": "Berge am Horizont", "t": "Bergschatten", "min": 0.0, "max": 14.0, "step": 1.0, "d": 4.0, "u": "", "h": "0 = kein Schattenwurf der Berge"},
	{"k": "post", "g": "Bildqualität", "t": "Licht-Effekte", "min": 0.0, "max": 2.0, "step": 1.0, "d": 0.0, "u": "", "h": "0 = aus; ab 1 Kontaktschatten (nur Windows) und Randunschärfe bei hohem Tempo"},
	{"k": "plant_density", "g": "Landschaft", "t": "Bewuchs-Dichte", "min": 0.15, "max": 1.0, "step": 0.01, "d": 0.55, "u": "", "h": "Bäume, Büsche, Farne"},
	{"k": "particle_density", "g": "Landschaft", "t": "Partikel-Dichte", "min": 0.1, "max": 1.0, "step": 0.05, "d": 1.0, "u": "", "h": "Staub, Sand, Schnee"},
	{"k": "lod", "g": "Bildqualität", "t": "Vereinfachung in der Ferne", "min": 1.0, "max": 6.0, "step": 0.5, "d": 2.0, "u": " ×", "h": "größer = entfernte Autos früher vereinfacht (schneller)"},
]

## Eingebaute Qualitäts-Presets (nicht löschbar, Taste Q wechselt zwischen ihnen).
const QUALITY_BUILTIN := {
	"Niedrig": {"msaa": 0.0, "render_scale": 0.72, "fsr": 1.0, "shadows": 1.0, "shadow_dist": 45.0, "mtn_steps": 40.0, "mtn_step_k": 1.9, "mtn_sh_steps": 4.0, "post": 0.0, "plant_density": 0.55, "particle_density": 1.0, "lod": 4.0},
	"Mittel": {"msaa": 2.0, "render_scale": 0.85, "fsr": 1.0, "shadows": 1.0, "shadow_dist": 70.0, "mtn_steps": 58.0, "mtn_step_k": 1.4, "mtn_sh_steps": 8.0, "post": 1.0, "plant_density": 0.78, "particle_density": 1.0, "lod": 2.0},
	"Hoch": {"msaa": 4.0, "render_scale": 1.0, "fsr": 0.0, "shadows": 1.0, "shadow_dist": 95.0, "mtn_steps": 80.0, "mtn_step_k": 1.0, "mtn_sh_steps": 14.0, "post": 2.0, "plant_density": 1.0, "particle_density": 1.0, "lod": 1.0},
}
const QUALITY_ORDER := ["Niedrig", "Mittel", "Hoch"]
const GAME_DEFAULT_NAME := "Standard"
## Geänderte Standardwerte: war der gespeicherte Wert noch der alte Standard, gilt der neue.
const MIGRATE := {"goodie_min": [1.0, 2.0], "goodie_max": [2.5, 4.5], "yaw_rate": [3.5, 5.0], "steer_rise": [7.0, 10.0], "steer_return": [12.0, 14.0], "max_health": [3.0, 5.0], "music_db": [-21.0, -12.0]}

## Laufende Werte (Schlüssel -> Zahl) und Presets je Bereich.
static var values := {"game": {}, "quality": {}}
static var presets := {"game": {}, "quality": {}}
static var active := {"game": GAME_DEFAULT_NAME, "quality": "Niedrig"}
static var _loaded := false


static func table(page: String) -> Array:
	return GAME if page == "game" else QUALITY


## Standardwerte eines Bereichs.
static func defaults(page: String) -> Dictionary:
	if page == "quality":
		return QUALITY_BUILTIN["Niedrig"].duplicate()
	var d := {}
	for e in GAME:
		d[e["k"]] = float(e["d"])
	return d


## Namen aller Presets eines Bereichs: erst die eingebauten, dann die eigenen (alphabetisch).
static func preset_names(page: String) -> Array:
	_ensure()
	var names: Array = []
	if page == "quality":
		names.append_array(QUALITY_ORDER)
	else:
		names.append(GAME_DEFAULT_NAME)
	var own: Array = presets[page].keys()
	own.sort()
	for n in own:
		if not names.has(n):
			names.append(n)
	return names


static func is_builtin(page: String, name: String) -> bool:
	if page == "quality":
		return QUALITY_BUILTIN.has(name)
	return name == GAME_DEFAULT_NAME


## Werte eines Presets (fehlende Schlüssel werden mit Standardwerten aufgefüllt).
static func preset_values(page: String, name: String) -> Dictionary:
	_ensure()
	var src: Dictionary = {}
	if page == "quality" and QUALITY_BUILTIN.has(name):
		src = QUALITY_BUILTIN[name]
	elif presets[page].has(name):
		src = presets[page][name]
	return _sanitize_values(page, src)


static func f(key: String) -> float:
	_ensure()
	for page in ["game", "quality"]:
		if values[page].has(key):
			return float(values[page][key])
	return 0.0


static func i(key: String) -> int:
	return int(round(f(key)))


static func b(key: String) -> bool:
	return f(key) >= 0.5


## Übernimmt die Werte eines Bereichs (aus dem Einstellungsfenster) und speichert alles.
static func apply_page(page: String, vals: Dictionary, preset_name: String) -> void:
	_ensure()
	values[page] = _sanitize_values(page, vals)
	active[page] = preset_name
	save()


static func save_preset(page: String, name: String, vals: Dictionary) -> void:
	_ensure()
	if is_builtin(page, name) or name.strip_edges() == "":
		return
	presets[page][name] = _sanitize_values(page, vals)
	save()


static func delete_preset(page: String, name: String) -> void:
	_ensure()
	if is_builtin(page, name):
		return
	presets[page].erase(name)
	if active[page] == name:
		active[page] = GAME_DEFAULT_NAME if page == "game" else "Niedrig"
	save()


## Nächstes eingebautes Qualitäts-Preset (Taste Q).
static func cycle_quality() -> String:
	_ensure()
	var idx := QUALITY_ORDER.find(active["quality"])
	var nxt: String = QUALITY_ORDER[(idx + 1) % QUALITY_ORDER.size()]
	values["quality"] = preset_values("quality", nxt)
	active["quality"] = nxt
	save()
	return nxt


## Nur endliche Zahlen übernehmen; Schalter dürfen zusätzlich JSON-Booleans sein.
## Grenzen und Schrittweiten stammen aus derselben Tabelle wie die Einstellungen.
static func _sanitize_values(page: String, raw: Variant, migrate := false) -> Dictionary:
	var out := defaults(page)
	if typeof(raw) != TYPE_DICTIONARY:
		return out
	for e in table(page):
		var key: String = e["k"]
		var value: Variant = raw.get(key)
		var toggle: bool = e.get("bool", false)
		if toggle and typeof(value) == TYPE_BOOL:
			out[key] = 1.0 if value else 0.0
			continue
		if typeof(value) != TYPE_INT and typeof(value) != TYPE_FLOAT:
			continue
		var number := float(value)
		if not is_finite(number):
			continue
		if migrate and MIGRATE.has(key) and is_equal_approx(number, MIGRATE[key][0]):
			number = MIGRATE[key][1]
		if toggle:
			out[key] = 1.0 if number >= 0.5 else 0.0
		else:
			var low: float = e["min"]
			var high: float = e["max"]
			var step: float = e["step"]
			number = clampf(number, low, high)
			out[key] = clampf(low + round((number - low) / step) * step, low, high)
	if page == "game":
		# Spawn-Intervalle dürfen auch einzeln gültig nicht verkehrt herum sein.
		for prefix in ["hunter", "ramp", "goodie"]:
			out[prefix + "_max"] = maxf(out[prefix + "_min"], out[prefix + "_max"])
		out["base_speed"] = clampf(out["base_speed"], out["min_speed"], out["max_speed"])
	return out


static func _ensure(path: String = FILE) -> void:
	if _loaded:
		return
	_loaded = true
	values["game"] = defaults("game")
	values["quality"] = defaults("quality")
	presets = {"game": {}, "quality": {}}
	active = {"game": GAME_DEFAULT_NAME, "quality": "Niedrig"}
	if not FileAccess.file_exists(path):
		return
	var fa := FileAccess.open(path, FileAccess.READ)
	if fa == null:
		return
	var json := JSON.new()
	if json.parse(fa.get_as_text()) != OK:
		return   # beschädigte Datei: Standards behalten, keinen Engine-Fehler auslösen
	var parsed: Variant = json.data
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	var data: Dictionary = parsed
	for page in ["game", "quality"]:
		var pd: Variant = data.get(page)
		if typeof(pd) != TYPE_DICTIONARY:
			continue
		values[page] = _sanitize_values(page, pd.get("values"), true)
		var pr: Variant = pd.get("presets")
		if typeof(pr) == TYPE_DICTIONARY:
			for n in pr:
				if typeof(n) == TYPE_STRING and not n.strip_edges().is_empty() and not is_builtin(page, n) and typeof(pr[n]) == TYPE_DICTIONARY:
					presets[page][n] = _sanitize_values(page, pr[n], true)
		var selected: Variant = pd.get("active")
		if typeof(selected) == TYPE_STRING and (is_builtin(page, selected) or presets[page].has(selected)):
			active[page] = selected
		# Neue Regler, die in der Datei noch fehlen: Wert der gewählten eingebauten Stufe statt des Standards
		var raw_vals: Variant = pd.get("values")
		if page == "quality" and typeof(raw_vals) == TYPE_DICTIONARY and QUALITY_BUILTIN.has(active[page]):
			var bi: Dictionary = QUALITY_BUILTIN[active[page]]
			for key in bi:
				if not (raw_vals as Dictionary).has(key):
					values[page][key] = bi[key]


static func save() -> void:
	var data := {"v": 1}
	for page in ["game", "quality"]:
		data[page] = {"values": values[page], "active": active[page], "presets": presets[page]}
	var fa := FileAccess.open(FILE, FileAccess.WRITE)
	if fa != null:
		fa.store_string(JSON.stringify(data, "\t"))
