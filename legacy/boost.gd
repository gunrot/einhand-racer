extends RefCounted
## Boost-Leiste (wie bei Burnout): riskantes Fahren füllt sie, ist sie voll, zündet der Boost von selbst
## (Einhand-Steuerung: keine freie Taste). Wird sie während eines Boosts wieder voll, verlängert sich die
## Kette. Reine Logik ohne Szene; main.gd zündet den Turbo und zeigt die Meldung.

const TRICKLE := 0.015      # je Sekunde bei Höchsttempo (fällt mit dem Tempo auf 0)
const NEAR_MISS := 0.12     # knapp vorbei
const LANDING := 0.06       # Sprung gelandet
const SALTO := 0.15         # je Salto
const TAKEDOWN := 0.15      # Auto weggerammt, Jäger erledigt, auf ein Auto gesprungen

var meter := 0.0   # 0..1
var chain := 0     # Länge der laufenden Boost-Kette (0 = kein Boost)


## Füllt die Leiste. Gibt true zurück, wenn sie dabei voll wurde (dann zündet der Aufrufer den Boost).
func add(amount: float) -> bool:
	meter = minf(meter + maxf(amount, 0.0), 1.0)
	if meter >= 1.0:
		meter = 0.0
		chain += 1
		return true
	return false


## Langsames Füllen bei hohem Tempo. boosting: läuft gerade ein Boost (sonst endet die Kette).
func update(delta: float, speed_frac: float, boosting: bool) -> bool:
	if not boosting:
		chain = 0
	var f := clampf((speed_frac - 0.6) / 0.4, 0.0, 1.0)
	return add(TRICKLE * f * delta)


func reset() -> void:
	meter = 0.0
	chain = 0
