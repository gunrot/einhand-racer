extends RefCounted
## Vordefinierte Strecken mit Checkpoints, Zeitlimit und Ziel.
## Jede Strecke ist eine Liste von Abschnitten: [Länge in m, Kurve (-1..1), Höhe am Ende des Abschnitts (m), Verkehr (Faktor)].
## Die Kurve wird an den Übergängen weich verschliffen, die Höhe läuft sanft von Abschnitt zu Abschnitt.
## Auswahl und Bestzeiten bleiben über Neustarts der Szene erhalten (statische Variablen und Speicherdatei).

const SAVE_PATH := "user://einhand_racer.cfg"
const ENDLESS := -1
const BLEND := 90.0           # halbe Breite der weichen Kurvenübergänge

static var current := -1      # gewählte Strecke (-1 = Endlos)
static var menu_pending := true

const LIST := [
	{
		"id": "staubtal", "name": "STAUBTAL-SPRINT", "sub": "Wüste  ·  leicht", "biome": 1,
		"start_time": 24.0, "cp_every": 900.0, "cp_bonus": 15.0, "d0": 0.0, "d1": 0.5,
		"gold": 58.0, "silver": 68.0,
		"sections": [
			[600, 0.0, 0.0, 0.8], [500, 0.55, 0.0, 0.9], [400, -0.55, 2.0, 1.0], [500, 0.0, 6.0, 1.0],
			[600, 0.8, 6.0, 1.1], [500, -0.8, 2.0, 1.1], [400, 0.0, 0.0, 1.2], [500, 0.7, 0.0, 1.2],
			[500, -0.9, 0.0, 1.3],
		],
	},
	{
		"id": "schneepass", "name": "SCHNEEPASS", "sub": "Schnee  ·  mittel", "biome": 2,
		"start_time": 22.0, "cp_every": 1000.0, "cp_bonus": 16.0, "d0": 0.25, "d1": 0.8,
		"gold": 78.0, "silver": 90.0,
		"sections": [
			[500, 0.0, 0.0, 1.0], [500, 0.7, 4.0, 1.0], [400, -0.7, 8.0, 1.1], [600, 0.0, 12.0, 1.1],
			[500, 0.9, 12.0, 1.2], [500, -0.9, 4.0, 1.2], [400, 0.5, -4.0, 1.2], [500, -0.5, -4.0, 1.3],
			[600, 1.0, 2.0, 1.3], [500, -1.0, 8.0, 1.4], [500, 0.0, 0.0, 1.4], [500, 0.8, 0.0, 1.5],
		],
	},
	{
		"id": "stadtrennen", "name": "STADTRENNEN", "sub": "Stadt  ·  mittel", "biome": 3,
		"start_time": 22.0, "cp_every": 1000.0, "cp_bonus": 16.0, "d0": 0.3, "d1": 0.9,
		"gold": 77.0, "silver": 89.0,
		"sections": [
			[500, 0.0, 0.0, 1.0], [500, 0.6, 2.0, 1.0], [400, -0.6, 3.0, 1.1], [500, 0.0, 3.0, 1.1],
			[500, 0.8, 1.0, 1.2], [500, -0.8, 0.0, 1.2], [400, 0.5, 0.0, 1.2], [500, -0.5, 0.0, 1.3],
			[600, 0.9, 2.0, 1.3], [500, -0.9, 0.0, 1.4], [500, 0.0, 0.0, 1.4], [500, 0.7, 0.0, 1.5],
		],
	},
	{
		"id": "waldrausch", "name": "WALDRAUSCH", "sub": "Wald  ·  schwer", "biome": 0,
		"start_time": 22.0, "cp_every": 1000.0, "cp_bonus": 16.0, "d0": 0.45, "d1": 1.2,
		"gold": 104.0, "silver": 118.0,
		"sections": [
			[500, 0.0, 0.0, 1.1], [500, 0.8, 5.0, 1.2], [500, -0.8, 10.0, 1.2], [500, 0.0, 14.0, 1.3],
			[500, 1.0, 14.0, 1.3], [500, -1.0, 6.0, 1.4], [500, 0.6, -2.0, 1.4], [500, -0.6, -6.0, 1.5],
			[500, 1.1, 0.0, 1.5], [500, -1.1, 8.0, 1.6], [500, 0.0, 14.0, 1.6], [500, 1.2, 10.0, 1.7],
			[500, -1.2, 2.0, 1.7], [500, 0.9, -4.0, 1.8], [500, -0.9, 4.0, 1.8], [500, 0.0, 0.0, 1.8],
		],
	},
	{
		"id": "alpenpass", "name": "ALPENPASS", "sub": "Alpen  ·  schwer", "biome": 4,
		"start_time": 22.0, "cp_every": 1000.0, "cp_bonus": 16.0, "d0": 0.4, "d1": 1.1,
		"gold": 91.0, "silver": 105.0,
		"sections": [
			[350, 0.0, 0.0, 1.0], [350, 0.9, 3.2, 1.03], [350, -1.0, 9.0, 1.05], [350, 1.2, 16.0, 1.08],
			[350, -1.2, 22.0, 1.11], [350, 0.9, 24.8, 1.13], [350, -1.0, 20.6, 1.16], [350, 0.0, 14.0, 1.18],
			[350, 1.1, 11.8, 1.21], [350, -1.3, 16.0, 1.24], [350, 1.3, 21.6, 1.26], [350, -1.0, 25.6, 1.29],
			[350, 0.9, 27.0, 1.32], [350, -1.2, 20.0, 1.34], [350, 1.1, 12.0, 1.37], [350, -1.1, 4.8, 1.39],
			[350, 1.0, 0.6, 1.42], [350, -0.9, 6.0, 1.45], [350, 0.6, 7.0, 1.47], [350, 0.0, 0.0, 1.5],
		],
	},
]


## Startpositionen der Abschnitte; der letzte Eintrag ist die Gesamtlänge.
static func starts_of(sections: Array) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var a := 0.0
	out.append(a)
	for sec in sections:
		a += float(sec[0])
		out.append(a)
	return out


static func _index(starts: PackedFloat32Array, n: int, s: float) -> int:
	for i in n:
		if s < starts[i + 1]:
			return i
	return n - 1


## Kurvenstärke (-1..1) an der Streckenposition s.
static func curve_val(sections: Array, starts: PackedFloat32Array, s: float) -> float:
	var n := sections.size()
	if s <= 0.0:
		return 0.0
	for j in range(1, n + 1):
		var b := starts[j]
		if absf(s - b) < BLEND:
			var v0 := float(sections[j - 1][1])
			var v1 := 0.0 if j >= n else float(sections[j][1])   # hinter dem Ziel geht es geradeaus
			return lerpf(v0, v1, smoothstep(b - BLEND, b + BLEND, s))
	if s >= starts[n]:
		return 0.0
	return float(sections[_index(starts, n, s)][1])


## Höhe der Straße an der Streckenposition s.
static func height_val(sections: Array, starts: PackedFloat32Array, s: float) -> float:
	var n := sections.size()
	if s <= 0.0:
		return 0.0
	if s >= starts[n]:
		return float(sections[n - 1][2])
	var i := _index(starts, n, s)
	var h0 := 0.0 if i == 0 else float(sections[i - 1][2])
	var h1 := float(sections[i][2])
	var t := (s - starts[i]) / (starts[i + 1] - starts[i])
	return lerpf(h0, h1, smoothstep(0.0, 1.0, t))


static func traffic_at(sections: Array, starts: PackedFloat32Array, s: float) -> float:
	var n := sections.size()
	return float(sections[_index(starts, n, maxf(s, 0.0))][3])


## Positionen der Checkpoints (ohne Ziel).
static func checkpoints(track: Dictionary, total: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var every := float(track["cp_every"])
	var s := every
	while s < total - 200.0:
		out.append(s)
		s += every
	return out


## Zeitbonus an einem Checkpoint (Sekunden): spätere Etappen geben weniger, mindestens die Hälfte.
static func checkpoint_bonus(base: float, time_factor: float, cp_done: int) -> float:
	return base * time_factor * maxf(0.5, 1.0 - 0.03 * float(cp_done - 1))


## Schwierigkeit entlang der Strecke (0 = leicht, über 1 = sehr schwer): linear von "d0" nach "d1".
static func difficulty(track: Dictionary, distance: float, total: float) -> float:
	var p := clampf(distance / maxf(total, 1.0), 0.0, 1.0)
	return lerpf(float(track["d0"]), float(track["d1"]), p)


static func format_time(t: float) -> String:
	var m := int(t / 60.0)
	return "%d:%04.1f" % [m, t - 60.0 * float(m)]


# ---------------------------------------------------------------- Bestzeiten
static func load_result(id: String) -> Dictionary:
	var cf := ConfigFile.new()
	var out := {"time": 0.0, "score": 0, "stars": 0}
	if cf.load(SAVE_PATH) == OK:
		var sec := "strecke_" + id
		out["time"] = float(cf.get_value(sec, "bestzeit", 0.0))
		out["score"] = int(cf.get_value(sec, "punkte", 0))
		out["stars"] = int(cf.get_value(sec, "sterne", 0))
	return out


## Speichert Ergebnis; gibt zurück, ob es eine neue Bestzeit ist (nur bei erreichtem Ziel).
static func save_result(id: String, time: float, score: int, stars: int, finished: bool) -> bool:
	var cf := ConfigFile.new()
	cf.load(SAVE_PATH)
	var sec := "strecke_" + id
	var old_time := float(cf.get_value(sec, "bestzeit", 0.0))
	var old_score := int(cf.get_value(sec, "punkte", 0))
	var old_stars := int(cf.get_value(sec, "sterne", 0))
	var new_time := false
	if finished and (old_time <= 0.0 or time < old_time):
		cf.set_value(sec, "bestzeit", time)
		new_time = true
	if score > old_score:
		cf.set_value(sec, "punkte", score)
	if stars > old_stars:
		cf.set_value(sec, "sterne", stars)
	cf.save(SAVE_PATH)
	return new_time


## Löscht Bestzeit, Punkte und Sterne einer Strecke.
static func reset_result(id: String) -> void:
	var cf := ConfigFile.new()
	if cf.load(SAVE_PATH) == OK:
		var sec := "strecke_" + id
		if cf.has_section(sec):
			cf.erase_section(sec)
			cf.save(SAVE_PATH)
