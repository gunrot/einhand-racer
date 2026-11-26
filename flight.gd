extends RefCounted
## Flugphysik des Spielerautos: Höhe, Fallgeschwindigkeit, Salto-Drehung und Landung.
## Reine Logik ohne Abhängigkeit zu Szene oder Main.

var airborne := false
var height := 0.0       # Höhe des Autos über der Straße
var vy := 0.0           # vertikale Geschwindigkeit (+ = steigt)
var time := 0.0         # Flugzeit seit dem Absprung
var flip_ang := 0.0     # Drehung um die Querachse (+ = rückwärts, - = vorwärts)
var flip_vel := 0.0


## Absprung mit der vertikalen Startgeschwindigkeit `vy0`.
func launch(vy0: float) -> void:
	airborne = true
	vy = vy0
	time = 0.0
	flip_ang = 0.0
	flip_vel = 0.0


## Wird das Auto in der Luft hochgeschleudert (z. B. Sprung auf ein Gegnerauto).
func bounce(min_height: float, vy0: float) -> void:
	height = maxf(height, min_height)
	vy = vy0


## Ein Physikschritt in der Luft. `flip_dir`: -1 vorwärts, +1 rückwärts, 0 keine Eingabe.
## Gibt true zurück, wenn das Auto in diesem Schritt gelandet ist.
func step(delta: float, gravity: float, flip_dir: float, flip_rate: float) -> bool:
	if not airborne:
		return false
	vy -= gravity * delta
	height += vy * delta
	time += delta
	flip_vel = move_toward(flip_vel, flip_dir * flip_rate, 45.0 * delta)
	flip_ang += flip_vel * delta
	if flip_dir == 0.0:
		# ohne Eingabe dreht sich das Auto von selbst wieder auf die Räder
		flip_ang = move_toward(flip_ang, roundf(flip_ang / TAU) * TAU, 2.5 * delta)
	if height <= 0.0:
		height = 0.0
		vy = 0.0
		airborne = false
		return true
	return false


## Am Boden folgt das Auto der Höhe der Unterlage (Straße oder Rampe).
func follow_ground(ground_y: float) -> void:
	height = ground_y


## Punkte für die Flugzeit.
func flight_bonus() -> int:
	return int(time * 40.0)


## Bewertet die Landung und setzt die Drehung zurück.
## Ergebnis: {"flips": ganze Saltos, "offset": Restwinkel (-PI..PI), "clean": sauber gelandet}
func landing(tolerance: float) -> Dictionary:
	var off := wrapf(flip_ang, -PI, PI)
	var result := {
		"flips": int(roundf(absf(flip_ang) / TAU)),
		"offset": off,
		"clean": absf(off) <= tolerance,
	}
	flip_ang = 0.0
	flip_vel = 0.0
	return result


## Punkte für einen sauber gelandeten Salto (quadratisch in der Anzahl).
static func salto_points(flips: int) -> int:
	return 100 * flips * flips
