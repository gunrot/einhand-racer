extends RefCounted
## Kombo-System: Jedes Ereignis innerhalb von `window` Sekunden verlängert den Kombo,
## alle `STEP` Ereignisse steigt der Punkte-Faktor (bis ×MAX_MULT).
## Reine Logik ohne Abhängigkeit zu Szene oder Main.

const STEP := 3
const MAX_MULT := 6

var window := 5.0       # so lange bleibt ein Kombo bestehen
var count := 0          # Ereignisse in der laufenden Kombo
var time_left := 0.0    # Restzeit, bis der Kombo abläuft


func _init(window_seconds: float = 5.0) -> void:
	window = window_seconds


## Aktueller Punkte-Faktor (1..MAX_MULT).
func multiplier() -> int:
	return mini(1 + count / STEP, MAX_MULT)


## Läuft gerade ein Kombo?
func active() -> bool:
	return count > 0 and time_left > 0.0


## Anteil der Restzeit (1 = frisch, 0 = abgelaufen), z. B. für den Balken im HUD.
func fraction() -> float:
	return clampf(time_left / window, 0.0, 1.0) if window > 0.0 else 0.0


## Ein Ereignis zählt: verlängert den Kombo und liefert die Punkte inklusive Faktor.
## `doubled` verdoppelt die Punkte zusätzlich (Doppelpunkte-Goodie).
func hit(points: int, doubled: bool = false) -> int:
	count += 1
	time_left = window
	return points * multiplier() * (2 if doubled else 1)


func update(delta: float) -> void:
	if time_left > 0.0:
		time_left -= delta
		if time_left <= 0.0:
			count = 0


## Kombo abbrechen (Crash, Spielende).
func reset() -> void:
	count = 0
	time_left = 0.0
