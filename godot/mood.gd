class_name Mood
extends RefCounted
## Tageszeit, Wetter und Winter: wandeln die Lichtwerte einer Strecke ab, der Verlauf bleibt gleich.
## Werte wie in web3d/js/themes.js.

const TIMES := {"auto": "Vorgabe", "morgen": "Morgen", "tag": "Tag", "abend": "Abend", "nacht": "Nacht"}
const SKIES := {"auto": "Vorgabe", "klar": "Klar", "nebel": "Nebel", "regen": "Regen", "gewitter": "Gewitter", "schneeregen": "Schneeregen", "schnee": "Schneefall"}
const LANDS := {"auto": "Vorgabe", "sommer": "Sommer", "winter": "Winter"}
const OWN := {"costa": "abend", "staub": "tag", "wald": "morgen", "wein": "tag", "alpen": "tag", "schnee": "abend", "stadt": "nacht", "fuerth": "tag"}
const OWN_SKY := {"schnee": "schnee", "stadt": "regen"}
const OWN_LAND := {"schnee": "Winter", "wein": "Herbst"}
const LIGHT := {
	"morgen": {"el": 0.30, "turn": true, "sunCol": [1, 0.74, 0.52], "light": [1, 0.80, 0.62], "power": 4.3, "env": 0.88, "exp": 1.3, "fk": 1.7, "air": [[0.47, 0.51, 0.59], [0.98, 0.74, 0.60]], "sky": [[0.52, 0.56, 0.66], [0.17, 0.29, 0.52]], "cloud": [[0.42, 0.43, 0.51], [1.08, 0.86, 0.76]], "cloudAmt": 0.7},
	"tag": {"el": 0.80, "sunCol": [1, 0.91, 0.76], "light": [1, 0.95, 0.86], "power": 5.0, "env": 0.95, "exp": 1.08, "fk": 0.8, "air": [[0.52, 0.62, 0.76], [0.86, 0.84, 0.80]], "sky": [[0.42, 0.56, 0.76], [0.07, 0.20, 0.48]], "cloud": [[0.52, 0.56, 0.63], [1.05, 1.02, 0.98]], "cloudAmt": 0.7},
	"abend": {"el": 0.30, "sunCol": [1, 0.62, 0.34], "light": [1, 0.72, 0.46], "power": 4.6, "env": 0.9, "exp": 1.3, "fk": 1.0, "air": [[0.40, 0.43, 0.55], [0.98, 0.58, 0.36]], "sky": [[0.44, 0.46, 0.57], [0.13, 0.22, 0.44]], "cloud": [[0.30, 0.31, 0.39], [1.15, 0.78, 0.56]], "cloudAmt": 1.0},
	"nacht": {"el": 0.55, "sunCol": [0.34, 0.44, 0.66], "light": [0.50, 0.62, 0.95], "power": 1.0, "env": 0.85, "exp": 1.75, "fk": 1.0, "air": [[0.045, 0.058, 0.10], [0.10, 0.085, 0.11]], "sky": [[0.055, 0.065, 0.115], [0.010, 0.015, 0.042]], "cloud": [[0.030, 0.034, 0.055], [0.11, 0.10, 0.13]], "cloudAmt": 0.6, "night": 1, "head": 2.2},
}
const SNOW := {"dry": [0.62, 0.65, 0.72], "grn": [0.70, 0.73, 0.80], "soil": [0.55, 0.57, 0.62], "sand": [0.6, 0.62, 0.68], "gmix": [0.3, 0.6], "slope": [0.70, 0.52], "snow": -999}


static func _mix(a: Array, b: Array, t: float) -> Array:
	return [lerpf(a[0], b[0], t), lerpf(a[1], b[1], t), lerpf(a[2], b[2], t)]


static func _mul(a: Array, k: float) -> Array:
	return [a[0] * k, a[1] * k, a[2] * k]


static func _gray(a: Array, t: float, k := 1.0) -> Array:
	var l: float = a[0] * 0.3 + a[1] * 0.55 + a[2] * 0.15
	return _mul(_mix(a, [l * 0.95, l, l * 1.06], t), k)


## was „Vorgabe“ in dieser Szene heißt
static func own(id: String) -> Dictionary:
	return {"time": TIMES[OWN[id]], "sky": SKIES[OWN_SKY.get(id, "klar")], "land": OWN_LAND.get(id, "Sommer")}


## b = Szene wie exportiert (nur der Ort), o = {time, sky, land}
static func make(b: Dictionary, o: Dictionary) -> Dictionary:
	var t := b.duplicate(true)
	var time: String = o.time if LIGHT.has(o.time) and o.time != OWN[b.id] else ""
	var sky: String = o.sky if o.sky != "auto" else ("regen" if time and b.get("rain", 0) > 0 else "")
	var winter: bool = o.land == "winter" or sky == "schnee" or (o.land != "sommer" and OWN_LAND.get(b.id, "") == "Winter")
	t.merge({"time": time, "winter": winter, "storm": false, "night": b.get("night", 0), "ice": 0, "head": 1.0 if b.get("night", 0) > 0 else 0.0, "rain": 1.0 if b.get("rain", 0) > 0 else 0.0, "flakes": 1.0 if winter and OWN_SKY.get(b.id, "") == "schnee" else 0.0, "wet": b.get("wet", 0.0), "grip": b.get("grip", 1.0), "disc": 1.0}, true)
	if time:
		var l: Dictionary = LIGHT[time].duplicate(true)
		var h := maxf(Vector2(b.sun[0], b.sun[2]).length(), 0.001)
		var q: Array = [-b.sun[2], b.sun[0]] if l.has("turn") else [b.sun[0], b.sun[2]]
		t.merge(l, true)
		t.merge({"sun": [q[0] / h, l.el, q[1] / h], "night": l.get("night", 0), "head": l.get("head", 0.0), "fog": minf(b.fog, 2.0) * l.fk}, true)
	if sky:
		t.wet = 0.0
		t.rain = 0.0
		t.flakes = 0.0
		if sky == "klar":
			t.cloudAmt = minf(t.cloudAmt, 0.45)
			t.fog = minf(t.fog, 1.6)
		else:
			var k: float = {"nebel": 0.95, "gewitter": 0.58}.get(sky, 0.82)
			var fog := sky == "nebel"
			t.air = [_gray(_mix(t.air[0], t.air[1], 0.3), 0.8, k), _gray(_mix(t.air[0], t.air[1], 0.5), 0.72, k)]
			t.sky = [_gray(t.sky[0], 0.75, k), _gray(_mix(t.sky[1], t.sky[0], 0.6), 0.7, k * 0.85)]
			t.cloud = [_gray(_mix(t.cloud[0], t.sky[0], 0.4), 0.8, k * 0.8), _gray(_mix(t.cloud[1], t.sky[0], 0.5), 0.8, k * 0.9)]
			t.sunCol = _gray(t.sunCol, 0.5, 0.16 if fog else 0.10)
			t.light = _gray(t.light, 0.7)
			t.power *= 0.22 if fog else 0.16
			t.env *= 1.12
			t.cloudAmt = 0.3 if fog else 1.0
			t.disc = 0.0
			t.head = maxf(t.head, 0.7)
			t.exp *= 1.12
			t.fog = 11.0 if fog else minf(t.fog * {"regen": 2.1, "gewitter": 2.2, "schneeregen": 2.8, "schnee": 2.6}[sky], 5.0)
			if t.night > 0:
				t.exp *= 1.45
				t.head = maxf(t.head, 1.6) * 1.5
			t.wet = {"nebel": 0.3, "regen": 1.0, "gewitter": 1.0, "schneeregen": 0.85}.get(sky, 0.0)
			t.rain = {"regen": 1.0, "gewitter": 1.35, "schneeregen": 0.6}.get(sky, 0.0)
			t.flakes = {"schneeregen": 0.8, "schnee": 1.4}.get(sky, 0.0)
			t.storm = sky == "gewitter"
			t.grip *= {"regen": 0.88, "gewitter": 0.86, "schneeregen": 0.8, "schnee": 0.95}.get(sky, 1.0)
	if winter:
		t.ice = 1
		t.grip *= 0.74 if b.get("bare", 0) > 0 else 0.8
		var g: Dictionary = SNOW.duplicate(true)
		g.rockA = _mul(b.g.rockA, 0.8)
		g.rockB = _mul(b.g.rockB, 0.8)
		if b.g.has("strat"):
			g.strat = b.g.strat
		t.g = g
		if t.night > 0:
			t.exp *= 0.85
	t.grip = maxf(0.6, t.grip)
	return t
