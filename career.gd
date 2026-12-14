extends RefCounted
## Karriere: die Strecken in drei Stufen, von leicht nach schwer. Stufe 1 ist offen; genug Sterne (aus allen
## Strecken zusammen) schalten die nächste Stufe frei. Sterne: Ziel erreicht 1, Silberzeit 2, Goldzeit 3.

const Tracks := preload("res://tracks.gd")

const STAGES := [
	{"name": "EINSTEIGER", "need": 0, "tracks": ["dorfrunde", "altstadt", "riviera", "weinlese", "staubtal"]},
	{"name": "FORTGESCHRITTEN", "need": 6, "tracks": ["kirchturm", "marktplatz", "klippe", "herbstwald", "schneepass", "stadtrennen"]},
	{"name": "PROFI", "need": 16, "tracks": ["landstrasse", "stadttor", "amalfi", "rebhang", "waldrausch", "alpenpass"]},
]


## Index einer Strecke in Tracks.LIST (-1 = unbekannt).
static func track_index(id: String) -> int:
	for i in Tracks.LIST.size():
		if Tracks.LIST[i]["id"] == id:
			return i
	return -1


## Stufe (0..) einer Strecke; Strecken ohne Stufe zählen zur letzten.
static func stage_of(id: String) -> int:
	for s in STAGES.size():
		if (STAGES[s]["tracks"] as Array).has(id):
			return s
	return STAGES.size() - 1


## Reihenfolge im Menü: [[Stufe, Index in Tracks.LIST], ...], Strecken ohne Stufe am Ende.
static func order() -> Array:
	var out: Array = []
	var seen := {}
	for s in STAGES.size():
		for id in STAGES[s]["tracks"]:
			var i := track_index(id)
			if i >= 0:
				out.append([s, i])
				seen[i] = true
	for i2 in Tracks.LIST.size():
		if not seen.has(i2):
			out.append([STAGES.size() - 1, i2])
	return out


## Sterne aus allen Strecken.
static func total_stars() -> int:
	var n := 0
	for tr in Tracks.LIST:
		n += int(Tracks.load_result(tr["id"])["stars"])
	return n


static func unlocked(stage: int, stars: int) -> bool:
	return stars >= int(STAGES[clampi(stage, 0, STAGES.size() - 1)]["need"])


## Höchste offene Stufe (0..).
static func open_stage(stars: int) -> int:
	var s := 0
	for i in STAGES.size():
		if unlocked(i, stars):
			s = i
	return s
