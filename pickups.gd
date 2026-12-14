extends RefCounted
## Goodies einsammeln und Bombe.
## `host` ist der Main-Node (untypisiert: Spielzustand wird dynamisch gelesen).

const Cfg := preload("res://cfg.gd")
const Goodies := preload("res://goodies.gd")
const Traffic := preload("res://traffic.gd")
const GoodieType := Goodies.GoodieType

var host


func _init(h) -> void:
	host = h


func collect(type: int) -> void:
	match type:
		GoodieType.TURBO:
			host.power.turbo += host.TURBO_TIME    # addiert sich; schneller + rammt alles weg
			host.boost_flash = 1.0
			host.audio.play_sfx("turbo", -3.0)
		GoodieType.SHIELD:
			host.power.shield = host.SHIELD_TIME   # fängt einen Auffahrunfall ab
			host.audio.play_sfx("shield", -4.0)
		GoodieType.REPAIR:
			host.damage = maxf(host.damage - 0.35, 0.0)   # repariert gut ein Drittel des Schadens
			host.show_banner("REPARIERT!")
			host.audio.play_sfx("repair", -4.0)
		GoodieType.STAR:
			host.award(100, "MÜNZE")
			host.audio.play_sfx("repair", -3.0, 1.7)
		GoodieType.DOUBLE:
			host.power.double_pts = Cfg.f("double_time")
			host.show_banner("DOPPELTE PUNKTE!")
			host.audio.play_sfx("shield", -3.0, 1.4)
		GoodieType.MAGNET:
			host.power.magnet = Cfg.f("magnet_time")
			host.show_banner("MAGNET!")
			host.audio.play_sfx("turbo", -5.0, 1.5)
		GoodieType.BOMB:
			bomb()
		GoodieType.SLOWMO:
			host.power.slow = Cfg.f("slow_time")
			Engine.time_scale = 0.55
			host.show_banner("ZEITLUPE!")
			host.audio.play_sfx("shield", -3.0, 0.7)
		GoodieType.SPRING:
			host.jumps.launch(13.0)   # Sprungfeder: hoch hinaus, auch mitten auf der Straße
			host.show_banner("SPRUNGFEDER!")
			host.audio.play_sfx("launch", -2.0, 1.2)
		GoodieType.TIME:
			if host.trk.is_empty():
				host.award(150, "ZEIT")
			else:
				var tg := Cfg.f("time_goodie")
				host.time_left += tg
				host.time_pop = 2.0
				host.time_pop_val = tg
				host.show_banner("+%d SEKUNDEN!" % int(tg))
			host.audio.play_sfx("repair", -2.0, 1.5)
		GoodieType.GHOST:
			host.power.ghost = Cfg.f("ghost_time")
			host.show_banner("GEIST!")
			host.audio.play_sfx("shield", -3.0, 1.8)
	host.award(20)


## Bombe: schleudert alle Autos auf der Straße weg.
func bomb() -> void:
	var n := 0
	for o in host.traffic.list:
		var e: Traffic.Enemy = o
		if e.flung or e.z < host.SPAWN_Z * 0.8 or e.z > 14.0:
			continue
		var dir := signf(e.x - host.player.position.x)
		if dir == 0.0:
			dir = 1.0 if host.rng.randf() < 0.5 else -1.0
		host.traffic.fling(e, dir)
		n += 1
		host.kills += 1
		host.fx.bomb_blast(e.node.position + Vector3(0.0, 0.9, 0.0), 0.05 + 0.04 * float(n), e.node)
	host.fx.bomb_wave()
	host.audio.play_sfx("explosion", -2.0, 1.2)
	host.award(30 * n, "BOMBE! %d AUTOS" % n if n > 0 else "BOMBE!")
