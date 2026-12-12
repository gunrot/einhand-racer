extends RefCounted
## Streckenverlauf: Krümmung und Höhenprofil entlang der Strecke und die Vorausberechnung für die Darstellung.
## Spiellogik (Spuren, Kollisionen) bleibt gerade und flach; nur die Darstellung biegt sich.
## Reine Rechnung ohne Spielzustand: alles Nötige steht in den Eigenschaften unten und ist einzeln testbar.

const Tracks := preload("res://tracks.gd")

const BEND_STEP := 2.5   # Abtastschritt der Kurven-Vorausberechnung
const BEND_N := 100      # Anzahl Abtastpunkte nach vorn
const ALPS := 4          # Nummer der Alpen-Umgebung (dort stärkere Kurven und Hügel)
const ALPS_RISE_TRACK := 4.5    # Alpenpass: Höhenprofil der Strecke wird so gestreckt (echte Passstraße statt Hügel)
const ALPS_WAVE := 3.5          # dazu kurze Wellen (m): die Straße geht ständig rauf und runter
const ALPS_WAVE_K := 0.021
const ALPS_CURVE_TRACK := 1.8   # und die Kurven deutlich enger (S-Kurven im Wechsel alle 350 m)
const FEAT_PERIOD := 640.0      # Alpen: alle 640 m ein Platz für ein Bauwerk (Brücke, frei, Tunnel, frei), Zonen beginnen bei k * 640 + 200
const FEAT_OFFSET := 200.0
const BRIDGE_LEN := 104.0       # Länge der Brücke
const BRIDGE_RAMP := 150.0      # so lang läuft die Straße vor und hinter der Brücke in die Ebene aus bzw. wieder an

var curve_amp := 0.0040   # Kurvenstärke (größer = engere Kurven)
var hill_amp := 12.0      # Höhe der Hügel (größer = steilere Berge)
var biome := 0            # aktuelle Umgebung
var trk: Dictionary = {}  # Strecken-Modus; leer = Endlos
var trk_starts := PackedFloat32Array()

var bend := PackedFloat32Array()     # seitlicher Versatz der Straße in Abstand i * BEND_STEP
var slopes := PackedFloat32Array()   # Steigung (Richtung) der Straße dort
var rise := PackedFloat32Array()     # Höhe der Straße relativ zum Auto in Abstand i * BEND_STEP
var grade := PackedFloat32Array()    # Neigung (bergauf/bergab) dort


func _init() -> void:
	bend.resize(BEND_N)
	slopes.resize(BEND_N)
	rise.resize(BEND_N)
	grade.resize(BEND_N)


## Strecke setzen (leeres Dictionary = Endlos).
func set_track(track: Dictionary, starts: PackedFloat32Array) -> void:
	trk = track
	trk_starts = starts


## Krümmung der Strecke an der Streckenposition s (positiv = Rechtskurve).
## Die ersten ~400 Einheiten sind gerade, danach werden die Kurven stärker.
func curvature(s: float) -> float:
	if not trk.is_empty():
		return curve_amp * 0.45 * (ALPS_CURVE_TRACK if biome == ALPS else 1.0) * Tracks.curve_val(trk["sections"], trk_starts, s)
	var ramp := clampf(s / 400.0, 0.0, 1.0)
	return curve_amp * (1.4 if biome == ALPS else 1.0) * ramp * (0.7 * sin(s * 0.012) + 0.3 * sin(s * 0.031 + 2.0) + 0.25 * sin(s * 0.057 + 0.7))


## Höhenprofil der Strecke an der Streckenposition s (Hügel rauf und runter). In den Alpen liegt die Straße auf der
## Brücke waagerecht (der See darunter braucht einen festen Wasserspiegel); der Anstieg wandert davor und dahinter.
func elevation(s: float) -> float:
	var e := raw_elevation(s)
	if biome != ALPS:
		return e
	var j := maxi(int(floorf((s - (FEAT_PERIOD + FEAT_OFFSET)) / (4.0 * FEAT_PERIOD))), 0)
	for jj in [j, j + 1]:
		var a := float(1 + 4 * jj) * FEAT_PERIOD + FEAT_OFFSET   # Anfang der Brücke
		var b := a + BRIDGE_LEN
		if s > a - BRIDGE_RAMP and s < b + BRIDGE_RAMP:
			var c := raw_elevation(a)
			if s < a:
				return lerpf(e, c, smoothstep(a - BRIDGE_RAMP, a, s))
			if s <= b:
				return c
			return lerpf(c, e, smoothstep(b, b + BRIDGE_RAMP, s))
	return e


## Höhenprofil ohne Brückenebene.
func raw_elevation(s: float) -> float:
	if not trk.is_empty():
		var th := Tracks.height_val(trk["sections"], trk_starts, s) * hill_amp / 12.0
		if biome == ALPS:
			th = th * ALPS_RISE_TRACK + clampf(s / 150.0, 0.0, 1.0) * ALPS_WAVE * (hill_amp / 12.0) * sin(s * ALPS_WAVE_K)
		return th
	var ramp := clampf(s / 150.0, 0.0, 1.0)
	return ramp * hill_amp * (1.6 if biome == ALPS else 1.0) * (sin(s * 0.008) + 0.5 * sin(s * 0.019 + 1.0))


## Rechnet für jeden Abstand nach vorn den seitlichen Versatz und die Höhe der Straße aus.
## `distance` ist die bisher gefahrene Strecke.
func update(distance: float) -> void:
	var off := 0.0
	var sl := 0.0
	for i in BEND_N:
		bend[i] = off
		slopes[i] = sl
		sl += curvature(distance + i * BEND_STEP) * BEND_STEP
		off += sl * BEND_STEP
	var e0 := elevation(distance)
	for i in BEND_N:
		var pos := distance + i * BEND_STEP
		rise[i] = elevation(pos) - e0
		grade[i] = elevation(pos + 0.5) - elevation(pos - 0.5)


func sample(arr: PackedFloat32Array, d: float) -> float:
	var f := clampf(d, 0.0, (BEND_N - 2) * BEND_STEP) / BEND_STEP
	var i := int(f)
	return lerpf(arr[i], arr[i + 1], f - float(i))


func bend_at(d: float) -> float:
	return sample(bend, d)


func slope_at(d: float) -> float:
	return sample(slopes, d)


func rise_at(d: float) -> float:
	if d < 0.0:
		return grade[0] * d   # hinter dem Auto setzt sich die Neigung gerade fort
	return sample(rise, d)


func grade_at(d: float) -> float:
	return sample(grade, d)
