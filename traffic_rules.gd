extends RefCounted
## Reine Regeln für den Verkehr (ohne Szene, daher testbar): Dichtestufen und Überholen.
## Positionen: z ist die Entfernung zum Spieler, kleiner (negativer) = weiter vorn.

## Dichtestufen 1 (fast leer) bis 5 (schwer): Faktor für den Abstand zwischen neuen Autos und Obergrenze
## der gleichzeitig fahrenden Autos (ohne Jäger).
const GAP := [3.0, 1.9, 1.4, 1.0, 0.7]
const MAX_CARS := [3, 5, 7, 10, 14]
## Mindestabstand (m) zum nächsten Auto in derselben Spur beim Erscheinen: je höher die Stufe, desto enger.
const SPACING := [20.0, 20.0, 20.0, 18.0, 15.0]
## Pause (s) zwischen zwei Überholmanövern eines Autos: auf hohen Stufen wechseln sie öfter die Spur.
const PASS_PAUSE := [4.0, 4.0, 4.0, 3.0, 1.5]
const LEVELS := 5


static func clamp_level(level: int) -> int:
	return clampi(level, 1, LEVELS)


## Faktor auf den Spawn-Abstand (größer = weniger Verkehr).
static func gap_factor(level: int) -> float:
	return GAP[clamp_level(level) - 1]


## Wie viele Autos höchstens gleichzeitig unterwegs sind.
static func max_cars(level: int) -> int:
	return MAX_CARS[clamp_level(level) - 1]


## Mindestabstand in derselben Spur beim Erscheinen eines neuen Autos.
static func spawn_spacing(level: int) -> float:
	return SPACING[clamp_level(level) - 1]


## Wartezeit nach einem Überholmanöver, bevor dasselbe Auto wieder überholt.
static func pass_pause(level: int) -> float:
	return PASS_PAUSE[clamp_level(level) - 1]


## Ist ein Auto so viel schneller als sein Vordermann, dass es überholen will?
## gap = Abstand zur Stoßstange des Vordermanns in Metern.
static func wants_overtake(gap: float, my_want: float, other_speed: float) -> bool:
	return gap < 20.0 and my_want > other_speed + 4.0


## Ist die Spur bei `lane_x` zwischen z - ahead und z + behind frei? `others` enthält pro Auto
## Vector3(x, Zielspur-x, z): ein Auto zählt, wenn es in dieser Spur fährt oder gerade hineinwechselt.
static func lane_free(others: Array, lane_x: float, z: float, behind: float, ahead: float, width: float = 3.0) -> bool:
	for o in others:
		var v: Vector3 = o
		if v.z < z - ahead or v.z > z + behind:
			continue
		if absf(v.x - lane_x) < width or absf(v.y - lane_x) < width:
			return false
	return true


## Benachbarte Spurmitten (links/rechts) der Spur bei `lane_x`, in zufälliger Reihenfolge von `pick`
## (0 oder 1 entscheidet, welche Seite zuerst probiert wird).
static func neighbour_lanes(lanes: Array, lane_x: float, pick: int) -> Array:
	var idx := -1
	for i in lanes.size():
		if absf(float(lanes[i]) - lane_x) < 0.5:
			idx = i
	var out: Array = []
	if idx < 0:
		return out
	var order := [-1, 1] if pick % 2 == 0 else [1, -1]
	for d in order:
		var j: int = idx + d
		if j >= 0 and j < lanes.size():
			out.append(float(lanes[j]))
	return out
