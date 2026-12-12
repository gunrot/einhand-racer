extends RefCounted
## Lenkung des Spielerautos: geglätteter Lenkeingang, Gierwinkel (Einschlag), Schleudern,
## Fliehkraft in Kurven und seitliche Bewegung inklusive Begrenzung durch die Leitplanken.
## Reine Logik ohne Abhängigkeit zu Szene oder Main; Eingabe und Kamera bleiben in main.gd.

# --- Einstellungen (von main.gd aus der Konfiguration gesetzt) ---
var max_yaw := 0.45          # maximaler Lenkeinschlag (Bogenmaß)
var yaw_rate := 3.5          # wie schnell das Auto ein- und ausschlägt
var push_factor := 35.0      # Fliehkraft in Kurven
var steer_rise := 10.0       # Ansprechen des Lenkeingangs
var steer_return := 14.0     # Rückstellung des Lenkeingangs
var steer_damp := 0.35       # Lenkung bei Tempo dämpfen (0..1)
var lateral_gain := 1.4      # seitliches Tempo
var slide_amount := 0.6      # Schleuderstärke
var slide_kmh := 90.0        # Schleudern ab (km/h)
var pointer_gain := 0.4      # Maus/Finger-Empfindlichkeit
var min_speed := 15.0
var max_speed := 105.0
var limit := 6.0             # größte erlaubte Seitenposition (Leitplanke)

const PUSH_KNEE := 0.0025    # ab dieser Krümmung wächst die Fliehkraft nur noch schwach (enge Kehren bleiben fahrbar)

# --- Zustand ---
var steer_in := 0.0          # geglätteter Lenkeingang -1..1
var yaw := 0.0               # Fahrtrichtung (Gierwinkel)
var slide_x := 0.0           # Schleudern: zusätzliche seitliche Geschwindigkeit (m/s)
var lateral_v := 0.0         # seitliche Geschwindigkeit durch eigenes Lenken
var hit_kick := 0.0          # seitlicher Stoß durch einen Rammer

# --- Ergebnis des letzten Schritts ---
var x := 0.0                 # neue Seitenposition
var speed_drag := 0.0        # Tempoverlust durch Schleudern in diesem Schritt


## Ein Schritt. `dir`: Lenkeingang -1..1 (Tasten/Stick), `x0`: aktuelle Seitenposition,
## `curvature`: Streckenkrümmung am Auto, `pointer_norm`: Maus/Finger-Position -1..1
## (NAN = kein Zeiger gedrückt).
func step(delta: float, dir: float, cur_speed: float, x0: float, airborne: bool,
		curvature: float, pointer_norm: float = NAN) -> void:
	# Weicher Lenkeingang: baut sich auf und geht nach dem Loslassen zügig zurück.
	var rate := steer_rise if absf(dir) > absf(steer_in) or signf(dir) != signf(steer_in) and dir != 0.0 else steer_return
	steer_in = move_toward(steer_in, dir, rate * delta)
	# Bei hohem Tempo schlägt das Auto weniger scharf ein.
	var sp := clampf((cur_speed - min_speed) / (max_speed * 1.5 - min_speed), 0.0, 1.0)
	var yaw_max := max_yaw * (1.0 - steer_damp * sp)

	# Gewünschte Fahrtrichtung: Das Auto schlägt ein und fährt schräg, statt seitlich zu
	# rutschen. Ohne Eingabe richtet es sich wieder gerade aus.
	var yaw_target := 0.0
	if dir != 0.0 or absf(steer_in) > 0.001:
		yaw_target = -steer_in * yaw_max
	elif not is_nan(pointer_norm):
		yaw_target = clampf((x0 - pointer_norm * limit) * pointer_gain, -yaw_max, yaw_max)
	yaw = move_toward(yaw, yaw_target, yaw_rate * delta)

	# Seitliche Geschwindigkeit entsteht aus Tempo und Fahrtrichtung.
	var control := 0.7 if airborne else 1.0   # in der Luft eingeschränkt lenkbar
	var lateral := -sin(yaw) * (cur_speed * 0.2 + 14.0) * control * lateral_gain
	# Schleudern: Lenkt man bei hohem Tempo zu hart ein, bricht das Heck aus. Das Auto rutscht
	# weiter zur Seite, auch nachdem man losgelassen hat, und verliert Tempo.
	var spf := clampf((cur_speed * 1.6 - slide_kmh) / 50.0, 0.0, 1.0)
	var hard := clampf((absf(yaw) / max_yaw - 0.6) / 0.4, 0.0, 1.0)
	var slide_target := -signf(yaw) * hard * spf * slide_amount * 9.0
	if airborne:
		slide_target = 0.0
	var slide_rate := 40.0 if absf(slide_target) > absf(slide_x) else 10.0
	slide_x = move_toward(slide_x, slide_target, slide_rate * delta)
	lateral += slide_x * control
	speed_drag = absf(slide_x) * 1.2 * delta if absf(slide_x) > 0.5 else 0.0
	# Fliehkraft: in einer Rechtskurve drückt es das Auto nach links (und umgekehrt).
	lateral += -soft_curvature(curvature) * cur_speed * push_factor
	lateral_v = lateral
	hit_kick = move_toward(hit_kick, 0.0, 70.0 * delta)
	var new_x := x0 + (lateral + hit_kick) * delta
	scraping = 0.0
	if absf(new_x) > limit:
		var wall := signf(new_x)
		new_x = wall * limit
		scraping = wall   # schrammt an der Leitplanke (für Funken)
		# Nur ausrichten, wenn die Lenkung in die Wand drückt. Lenkt man davon weg
		# (z. B. gegen die Fliehkraft), darf der Einschlag nicht gebremst werden.
		if -sin(yaw) * wall > 0.0:
			yaw = move_toward(yaw, 0.0, yaw_rate * delta)
	x = new_x


var scraping := 0.0   # -1/+1: das Auto drückt links/rechts gegen die Leitplanke, 0: frei


## Drehung der Karosserie um die Hochachse: das Heck bricht aus, die Karosserie dreht
## stärker ein als die Fahrtrichtung.
func body_yaw() -> float:
	return yaw - slide_x * 0.06


## Neigung der Karosserie nach außen.
func body_roll() -> float:
	return -yaw * 0.12


## Krümmung für die Fliehkraft: bis PUSH_KNEE unverändert, darüber nur noch zu 40 %.
static func soft_curvature(c: float) -> float:
	var a := absf(c)
	if a <= PUSH_KNEE:
		return c
	return signf(c) * (PUSH_KNEE + (a - PUSH_KNEE) * 0.4)
