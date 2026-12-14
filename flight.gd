extends RefCounted
## Flugphysik des Spielerautos: Höhe, Fallgeschwindigkeit, Salto-Drehung und Landung.
## Reine Logik ohne Abhängigkeit zu Szene oder Main.

var airborne := false
var height := 0.0       # Höhe des Autos über der Straße
var vy := 0.0           # vertikale Geschwindigkeit (+ = steigt)
var time := 0.0         # Flugzeit seit dem Absprung
var flip_ang := 0.0     # Drehung um die Querachse (+ = rückwärts, - = vorwärts)
var flip_vel := 0.0
var crash_t := 0.0      # >0: Auto überschlägt sich gerade (harter Aufprall oder schiefe Landung)
var crash_start := 0.0  # Startwinkel des Überschlags
var crest := false      # Flug kommt von einer Kuppe (kleiner Hüpfer: keine Boni)
var flip_armed := false # Salto-Eingabe zählt erst, nachdem die Taste nach dem Absprung einmal losgelassen war


## Absprung mit der vertikalen Startgeschwindigkeit `vy0`.
func launch(vy0: float) -> void:
	airborne = true
	crest = false
	vy = vy0
	time = 0.0
	flip_ang = 0.0
	flip_vel = 0.0
	crash_t = 0.0
	flip_armed = false


## Wird das Auto in der Luft hochgeschleudert (z. B. Sprung auf ein Gegnerauto).
func bounce(min_height: float, vy0: float) -> void:
	height = maxf(height, min_height)
	vy = vy0


## Salto-Eingabe filtern: Wer beim Absprung ↑ (Gas) oder ↓ hält, löst damit keinen ungewollten Salto aus. Erst wenn die
## Taste (oder der Finger) einmal losgelassen war, dreht die Eingabe das Auto.
func filter_flip(flip_dir: float) -> float:
	if flip_dir == 0.0:
		flip_armed = true
	return flip_dir if flip_armed else 0.0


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
	if crest:
		return 0
	return int(time * 25.0)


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


# ---------------------------------------------------------------- Überschlag
## Startet den Überschlag-Effekt über `duration` Sekunden, beginnend beim Winkel `start_angle`.
func start_crash(duration: float, start_angle: float) -> void:
	crash_t = duration
	crash_start = start_angle


func tick_crash(delta: float) -> void:
	crash_t = maxf(0.0, crash_t - delta)


func crashing() -> bool:
	return crash_t > 0.0


## Fortschritt des Überschlags 0..1.
func crash_progress(duration: float) -> float:
	return 1.0 - crash_t / duration


## Drehwinkel um die Querachse während des Überschlags: von `crash_start` bis zur vollen Drehung.
func crash_rotation(duration: float) -> float:
	return lerpf(crash_start, signf(crash_start) * TAU, crash_progress(duration))


## Kleiner Hüpfer während des Überschlags.
func crash_hop(duration: float) -> float:
	return sin(crash_progress(duration) * PI) * 1.2
