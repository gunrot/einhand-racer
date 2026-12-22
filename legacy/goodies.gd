extends RefCounted
## Goodies: Arten, Zufallswahl, Spawn, Bewegung und Einsammeln.
## Die Wirkung beim Einsammeln (collect) bleibt in main.gd, weil sie viel Spielzustand ändert.
## `host` ist der Main-Node.

const Gfx := preload("res://gfx.gd")
const Difficulty := preload("res://difficulty.gd")

enum GoodieType { TURBO, SHIELD, REPAIR, STAR, DOUBLE, BOMB, MAGNET, SLOWMO, SPRING, GHOST, TIME }


class Goodie:
	var node: Node3D
	var x := 0.0
	var z := 0.0
	var type := 0
	var t := 0.0


var host   # Main-Node (untypisiert: Konstanten und Zustand werden dynamisch gelesen)
var rng: RandomNumberGenerator
var list: Array = []


func _init(h) -> void:
	host = h
	rng = h.rng


func spawn() -> void:
	var x: float = host.LANES[rng.randi() % host.LANES.size()]
	for o in host.traffic.list:
		var other = o   # Enemy aus main.gd
		if not other.flung and absf(other.z - host.SPAWN_Z) < 12.0 and absf(other.x - x) < 2.5:
			return
	var type := pick()

	var g := Goodie.new()
	g.x = x
	g.z = host.SPAWN_Z
	g.type = type
	g.node = Gfx.build_goodie(type)
	g.node.position = Vector3(x, 1.0, host.SPAWN_Z)
	host.add_child(g.node)
	list.append(g)


## Zufällige Goodie-Art. Reparatur gibt es nur, wenn Leben fehlen.
func pick() -> int:
	var full: bool = host.damage < 0.05   # Reparatur nur, wenn das Auto beschädigt ist
	return choose(rng.randf(), not host.trk.is_empty(), full)


## Gewichtstabelle [[Art, Gewicht], ...]. Die Stoppuhr gibt es nur auf den Strecken,
## Reparatur nur, wenn Leben fehlen.
static func weights(on_track: bool, health_full: bool) -> Array:
	var table := [
		[GoodieType.TURBO, 24.0], [GoodieType.SHIELD, 20.0], [GoodieType.REPAIR, 14.0], [GoodieType.STAR, 20.0],
		[GoodieType.DOUBLE, 9.0], [GoodieType.BOMB, 7.0], [GoodieType.MAGNET, 8.0],
		[GoodieType.SLOWMO, 9.0], [GoodieType.SPRING, 9.0], [GoodieType.GHOST, 9.0],
	]
	for e in table:   # Schwierigkeit: schützende Goodies seltener
		if e[0] in [GoodieType.TURBO, GoodieType.SHIELD, GoodieType.GHOST, GoodieType.REPAIR]:
			e[1] = float(e[1]) * Difficulty.f("protect")
	if on_track:
		table.append([GoodieType.TIME, 16.0])
	if health_full:
		table = table.filter(func(e): return e[0] != GoodieType.REPAIR)
	return table


## Wählt die Art zu einem Zufallswert `roll` aus [0, 1).
static func choose(roll: float, on_track: bool, health_full: bool) -> int:
	var table := weights(on_track, health_full)
	var total := 0.0
	for e in table:
		total += e[1]
	var r := roll * total
	for e in table:
		r -= e[1]
		if r <= 0.0:
			return e[0]
	return GoodieType.TURBO


func update(delta: float) -> void:
	for i in range(list.size() - 1, -1, -1):
		var g: Goodie = list[i]
		g.t += delta
		g.z += host.cur_speed * delta
		if host.power.magnet > 0.0 and g.z > host.SPAWN_Z * 0.95:
			g.x = move_toward(g.x, host.player.position.x - host.course.bend_at(-g.z), 22.0 * delta)   # Magnet zieht zur Spur des Spielers
		g.node.position = Vector3(g.x + host.course.bend_at(-g.z), host.course.rise_at(-g.z) + 1.0 + sin(g.t * 2.5) * 0.12, g.z)
		g.node.rotation.y = sin(g.t * 1.4) * 0.22

		if absf(g.x - host.player.position.x) < 1.5 and absf(g.z - host.player.position.z) < 2.4 and host.flight.height < 1.8:
			host.fx.pickup(g.node.position, g.type)
			host.pickups.collect(g.type)
			g.node.queue_free()
			list.remove_at(i)
		elif g.z > 12.0:
			g.node.queue_free()
			list.remove_at(i)


## Test-Taste G: alle Goodie-Arten vor dem Spieler aufreihen.
func debug_lineup() -> void:
	for k in 11:
		var g := Goodie.new()
		g.x = host.LANES[k % 3]
		g.z = -14.0 - 9.0 * float(k)
		g.type = k
		g.node = Gfx.build_goodie(k)
		host.add_child(g.node)
		list.append(g)
