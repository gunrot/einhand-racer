extends RefCounted
## Zusammenstöße mit Gegnerautos: Draufspringen, Rammen, Jäger-Treffer.
## `host` ist der Main-Node (untypisiert: Spielzustand wird dynamisch gelesen).

const Cfg := preload("res://cfg.gd")
const Traffic := preload("res://traffic.gd")

var host


func _init(h) -> void:
	host = h


## Auf ein Auto gesprungen: kein Schaden, dafür Bonuspunkte. Das Auto wird weggeschleudert,
## du federst wieder hoch und kannst auf das nächste Auto springen.
func stomp(e: Traffic.Enemy, dx: float) -> void:
	var dir := signf(dx)
	if dir == 0.0:
		dir = 1.0 if host.rng.randf() < 0.5 else -1.0
	host.traffic.fling(e, dir)
	host.kills += 1
	host.takedown(e)
	host.award(250 if e.hunter else 150, "AUF DAS AUTO GESPRUNGEN!")
	host.fx.collision(host.player.position + Vector3(0, 0.2, 0), Vector3.UP, 0.8)
	host.flight.bounce(1.35, 11.0)
	host.audio.play_sfx("crash", -4.0, host.rng.randf_range(1.2, 1.4))


## Baustellen-Absperrung gerammt: sie fliegt weg, das kostet Tempo, aber kein Leben.
func hit_obstacle(e: Traffic.Enemy, dx: float) -> void:
	var dir := signf(dx)
	if dir == 0.0:
		dir = 1.0 if host.rng.randf() < 0.5 else -1.0
	host.traffic.fling(e, dir)
	if host.power.turbo <= 0.0:
		host.speed = maxf(host.MIN_SPEED, host.speed * 0.82)
	host.camrig.kick(0.14)
	host.fx.collision(host.player.position + Vector3(0, 0.4, -1.6), Vector3(dir * 0.5, 0.7, -0.4), 0.6)
	host.audio.play_sfx("bump", -4.0, host.rng.randf_range(1.2, 1.5))


func on_enemy_contact(e: Traffic.Enemy, dx: float, is_side: bool) -> void:
	if host.power.ghost > 0.0 or host.finishing:
		return   # Geist: fährt durch alles hindurch
	var dir := signf(dx)
	if dir == 0.0:
		dir = 1.0 if host.rng.randf() < 0.5 else -1.0
	host.traffic.fling(e, dir)

	host.fx.collision(host.player.position + Vector3(-dir * 0.9, 0.5, 0), Vector3(-dir, 0.2, 1), 0.65 if is_side else 1.0, host.power.shield > 0.0)
	if is_side:
		host.kills += 1
		host.takedown(e)
		host.award(25, "GERAMMT")
		host.audio.play_sfx("bump", -3.0, host.rng.randf_range(0.9, 1.1))
	elif host.power.turbo > 0.0:
		host.kills += 1
		host.takedown(e)
		host.award(50, "TURBO-RAMMER")
		host.audio.play_sfx("crash", -4.0, host.rng.randf_range(1.0, 1.2))
	elif (host.cur_speed - e.speed) * 1.6 < Cfg.f("bump_kmh"):
		# langsames Anschieben (Annäherung unter der Grenze): nur ein Rempler, kein Schaden
		host.speed = maxf(host.MIN_SPEED, host.speed * 0.9)
		host.show_banner("RAMPLER")
		host.camrig.kick(0.10)
		host.audio.play_sfx("bump", -2.0, host.rng.randf_range(0.8, 0.95))
	elif host.power.shield > 0.0:
		host.power.shield = 0.0   # Schild hält genau einen Auffahrunfall
		host.award(10, "SCHILD HÄLT")
		host.audio.play_sfx("bump", 0.0, 0.8)
	elif host.power.invuln <= 0.0:
		host.audio.play_sfx("crash", 0.0, host.rng.randf_range(0.9, 1.05))
		host.player_crash(-dir)
		host.health -= 1
		host.combo.reset()
		host.power.invuln = Cfg.f("invuln_time")
		if host.cur_speed >= host.ROLLOVER_SPEED:
			# harter Aufprall bei hohem Tempo: das Auto überschlägt sich nach vorn
			host.flight.start_crash(host.CRASH_TIME, -1.3)
			host.speed = maxf(host.MIN_SPEED, host.speed * 0.4)
			host.show_msg("ÜBERSCHLAG!")
		else:
			host.speed = maxf(host.MIN_SPEED, host.speed * 0.6)
		if host.health <= 0:
			host.end_game()


func hunter_contact(e: Traffic.Enemy, dx: float) -> void:
	if host.power.ghost > 0.0 or host.finishing:
		return
	if host.power.invuln <= 0.0 or host.power.shield > 0.0 or host.power.turbo > 0.0:
		host.fx.collision(host.player.position + Vector3(-signf(dx) * 0.9, 0.5, 0), Vector3(-signf(dx), 0.2, 0), 0.8, host.power.shield > 0.0)
	var toward := signf(e.x - host.player.position.x)   # Richtung vom Spieler zum Jäger
	if toward == 0.0:
		toward = e.side
	var push: float = host.steer.lateral_v * toward                  # >0: der Spieler lenkt in den Jäger hinein
	if push > 5.0 or host.power.turbo > 0.0:
		host.kills += 1
		host.takedown(e)
		host.award(150, "JÄGER ABGESCHOSSEN!")
		host.audio.play_sfx("crash", -2.0, host.rng.randf_range(1.0, 1.15))
		host.traffic.fling(e, toward)
	elif host.power.shield > 0.0:
		host.power.shield = 0.0
		host.kills += 1
		host.takedown(e)
		host.award(60, "SCHILD HÄLT - JÄGER WEG")
		host.audio.play_sfx("bump", 0.0, 0.8)
		host.traffic.fling(e, toward)
	elif host.power.invuln <= 0.0:
		host.health -= 1
		host.combo.reset()
		host.power.invuln = Cfg.f("invuln_time")
		host.steer.hit_kick = -toward * 17.0
		e.phase = 2
		host.audio.play_sfx("crash", 0.0, host.rng.randf_range(0.9, 1.0))
		host.player_crash(-toward)
		host.show_banner("GERAMMT!")
		if host.health <= 0:
			host.end_game()
	else:
		e.phase = 2
