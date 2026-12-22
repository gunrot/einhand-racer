extends RefCounted
## Erzeugt Gegner, Jäger, Rampen und Goodies nach Zeit, Strecke und Schwierigkeit.
## `host` ist der Main-Node (untypisiert: Spielzustand wird dynamisch gelesen).

const Cfg := preload("res://cfg.gd")
const Tracks := preload("res://tracks.gd")
const Rules := preload("res://traffic_rules.gd")
const Difficulty := preload("res://difficulty.gd")

var host
var spawn_enemy_t := 0.5
var spawn_goodie_t := 3.0
var spawn_ramp_t := 6.0
var hunter_t := 16.0


func _init(h) -> void:
	host = h


## Schwierigkeit entlang der Strecke (0 = leicht, über 1 = sehr schwer).
func _diff() -> float:
	return Tracks.difficulty(host.trk, host.distance, host.trk_len)


## Pro Frame: Spawn-Timer laufen lassen und bei Ablauf etwas erzeugen.
func update(delta: float) -> void:
	var in_track: bool = not host.trk.is_empty()
	if host.finishing:
		return
	var near_end: bool = in_track and host.distance > host.trk_len - 120.0   # kurz vor dem Ziel bleibt die Straße frei
	spawn_enemy_t -= delta
	if spawn_enemy_t <= 0.0:
		var gapf := clampf(1.6 - host.distance / 6000.0, 0.6, 1.6)   # Endlos: mit jedem Kilometer dichter (bis 6 km)
		if in_track:
			gapf = clampf(1.5 - _diff(), 0.45, 1.6) / maxf(Tracks.traffic_at(host.trk["sections"], host.trk_starts, host.distance + 200.0), 0.3)
		spawn_enemy_t = host.rng.randf_range(0.5, 1.2) * Cfg.f("enemy_gap") * Rules.gap_factor(Cfg.i("traffic_level")) * gapf \
			* clampf(40.0 / host.cur_speed, 0.5, 1.2) / Difficulty.f("traffic")
		if host.events.jam_ahead():
			spawn_enemy_t *= 0.3   # Stau: viel dichter
		if not near_end and not host.events.quiet_ahead():
			host.traffic.spawn_enemy()
	if not in_track:
		# Abschnitte: alle LEVEL_LEN Meter wird es schwerer, dafür gibt es Punkte
		var new_level := 1 + int(host.distance / host.LEVEL_LEN)
		if new_level > host.level:
			host.level = new_level
			host.award(100 * (host.level - 1), "ABSCHNITT %d" % host.level)
			host.audio.play_sfx("salto", -4.0)
	hunter_t -= delta
	if hunter_t <= 0.0:
		if in_track:
			hunter_t = _rr("hunter_min", "hunter_max") / (1.0 + 1.5 * _diff()) / Difficulty.f("hunters")
		else:
			hunter_t = _rr("hunter_min", "hunter_max") / (1.0 + 0.2 * float(host.level - 1)) / Difficulty.f("hunters")
		if not host.flight.airborne and host.distance > (300.0 if not in_track else 700.0) and not near_end:
			if not in_track or _diff() > 0.2:
				host.traffic.spawn_hunter()
	spawn_ramp_t -= delta
	if spawn_ramp_t <= 0.0:
		spawn_ramp_t = _rr("ramp_min", "ramp_max")
		if not near_end and host.events.zone_at(host.distance - host.SPAWN_Z) == "":
			host.ramps.spawn(host.LANES[host.rng.randi() % host.LANES.size()], host.SPAWN_Z)
	spawn_goodie_t -= delta
	if spawn_goodie_t <= 0.0:
		spawn_goodie_t = _rr("goodie_min", "goodie_max") * Difficulty.f("goodies")
		host.goodies.spawn()


## Zufallszahl zwischen zwei Einstellungswerten (auch wenn der Nutzer sie vertauscht hat).
func _rr(a: String, b: String) -> float:
	var x := Cfg.f(a)
	var y := Cfg.f(b)
	return host.rng.randf_range(minf(x, y), maxf(x, y))
