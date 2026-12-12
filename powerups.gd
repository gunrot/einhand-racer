extends RefCounted

const Objects := preload("res://gfx/objects.gd")
## Zeitgesteuerte Effekte des Spielerautos: Turbo, Schild, Doppelpunkte, Magnet, Zeitlupe, Geist
## und die Unverletzlichkeit nach einem Treffer. Alle Werte sind Restzeiten in Sekunden (0 = aus).
## Reine Logik ohne Abhängigkeit zu Szene oder Main.

var turbo := 0.0
var shield := 0.0
var double_pts := 0.0   # doppelte Punkte
var magnet := 0.0       # zieht Goodies an
var slow := 0.0         # Zeitlupe (zählt in echten Sekunden)
var ghost := 0.0        # fährt durch Autos hindurch
var invuln := 0.0       # kurze Unverletzlichkeit nach einem Treffer


## Zählt alle Effekte herunter. `time_scale` ist die aktuelle Zeitlupe (Engine.time_scale),
## damit die Zeitlupe in echten Sekunden abläuft. Gibt true zurück, wenn die Zeitlupe in
## diesem Schritt endet (dann muss der Aufrufer das normale Tempo wiederherstellen).
func update(delta: float, time_scale: float = 1.0) -> bool:
	turbo = maxf(0.0, turbo - delta)
	shield = maxf(0.0, shield - delta)
	double_pts = maxf(0.0, double_pts - delta)
	magnet = maxf(0.0, magnet - delta)
	ghost = maxf(0.0, ghost - delta)
	invuln = maxf(0.0, invuln - delta)
	var slow_ended := false
	if slow > 0.0:
		slow = maxf(0.0, slow - delta / maxf(time_scale, 0.05))
		slow_ended = slow <= 0.0
	return slow_ended


## Wie lange noch kein Schaden möglich ist (Treffer-Schutz, Geist, Schild oder Turbo).
func safe_time() -> float:
	return maxf(maxf(invuln, ghost), maxf(shield, turbo))


## Läuft irgendein Effekt?
func any_active() -> bool:
	return turbo > 0.0 or shield > 0.0 or double_pts > 0.0 or magnet > 0.0 or slow > 0.0 or ghost > 0.0


## Alle Effekte abschalten (Spielende).
func clear() -> void:
	turbo = 0.0
	shield = 0.0
	double_pts = 0.0
	magnet = 0.0
	slow = 0.0
	ghost = 0.0
	invuln = 0.0


## Balken für das HUD: je laufendem Effekt [Name, Restzeit, Farbe].
func bars() -> Array:
	var out: Array = []
	if turbo > 0.0:
		out.append(["TURBO", turbo, Objects.pickup_color(0)])
	if shield > 0.0:
		out.append(["SCHILD", shield, Objects.pickup_color(1)])
	if double_pts > 0.0:
		out.append(["PUNKTE x2", double_pts, Objects.pickup_color(4)])
	if magnet > 0.0:
		out.append(["MAGNET", magnet, Objects.pickup_color(6)])
	if slow > 0.0:
		out.append(["ZEITLUPE", slow, Objects.pickup_color(7)])
	if ghost > 0.0:
		out.append(["GEIST", ghost, Objects.pickup_color(9)])
	return out


## Textzeilen für die einfache Textanzeige (Game-Over-Panel).
func status_text() -> String:
	var t := ""
	if turbo > 0.0:
		t += "\nTURBO %.1f s" % turbo
	if shield > 0.0:
		t += "\nSCHILD %.1f s" % shield
	if double_pts > 0.0:
		t += "\nPUNKTE x2 %.1f s" % double_pts
	if magnet > 0.0:
		t += "\nMAGNET %.1f s" % magnet
	var safe := safe_time()
	if safe > 0.0:
		t += "\nUNVERLETZLICH %.1f s" % safe
	if slow > 0.0:
		t += "\nZEITLUPE %.1f s" % slow
	if ghost > 0.0:
		t += "\nGEIST %.1f s" % ghost
	return t
