extends RefCounted
## Gemeinsamer Grafikzustand und Tageszeit; wird von der Fassade weitergereicht.

const Constants := preload("res://gfx/constants.gd")


## Umgebung: 0 = Wald und Berge, 1 = staubige Wüste. Wird in main.gd vor dem Aufbau gesetzt.
static var biome := 1


static var night := false   # Nachtvariante der jeweiligen Umgebung (Mond, Sterne, Scheinwerfer); immer tod == TOD_NIGHT


static var tod := Constants.TOD_DAY


static var cockpit := false  # Ansicht aus dem Fahrerraum statt Verfolgerkamera (Taste V)


static var rain := false    # Regen in der jeweiligen Umgebung (grauer Himmel, nasse Straße, Regenstriche, Blitze)


## Himmel und Licht vom Addon Sky3D (Standard, wenn das Addon vorhanden ist), sonst die eigene Umgebung.
## Debug-Taste F7 wechselt zwischen beiden.
static var sky3d := ResourceLoader.exists(Constants.SKY3D_PATH)


## Tageszeit setzen (hält `night` in Takt).
static func set_tod(t: int) -> void:
	tod = clampi(t, Constants.TOD_MORNING, Constants.TOD_NIGHT)
	night = tod == Constants.TOD_NIGHT


## Sky3D clock: sunrise 5:54, day 14:00, sunset 18:00, night 0:30. The clock stays fixed:
## die Tageszeit gehört zur Auswahl im Menü und soll sich im Rennen nicht ändern.
static func sky3d_start_time() -> float:
	return [5.9, 14.0, 18.0, 0.5][clampi(tod, 0, 3)]


## Straßenlaternen brennen abends und nachts, die Fenster der Stadt leuchten abends halb und nachts voll.
static func lamps_on() -> bool:
	return tod == Constants.TOD_EVENING or tod == Constants.TOD_NIGHT


static func window_glow() -> float:
	return 1.0 if night else (0.55 if tod == Constants.TOD_EVENING else 0.0)


## Wie stark die Morgen-/Abendstimmung der eigenen Umgebung wirkt (0 = Tag oder Nacht, bei Regen schwächer).
static func dusk_amount() -> float:
	if tod != Constants.TOD_MORNING and tod != Constants.TOD_EVENING:
		return 0.0
	return 0.5 if rain else 1.0
