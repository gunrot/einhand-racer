extends RefCounted
## Sprungrampen auf der Straße: Aufstellen, Mitscrollen, Rampenhöhe unter dem Auto und Absprung.
## `host` ist der Main-Node.

const Gfx := preload("res://gfx.gd")


class Ramp:
	var node: Node3D
	var x := 0.0
	var z := 0.0
	var used := false


var host   # Main-Node (untypisiert: Zustand wird dynamisch gelesen)
var list: Array = []

# Maße (von main.gd aus der Konfiguration gesetzt)
var length := 6.0
var height := 1.6       # Höhe am Ende
var half_w := 2.3       # halbe Breite

# Ergebnis von update(): was unter dem Auto liegt
var ground_y := 0.0     # Höhe der Rampe unter dem Auto (0 = normale Straße)
var pitch := 0.0        # Neigung der Rampe


func _init(h) -> void:
	host = h


## Stellt eine Rampe an der Position (x, z) auf.
func spawn(x: float, z: float) -> void:
	var r := Ramp.new()
	r.x = x
	r.z = z
	r.node = Gfx.build_ramp(half_w, length, height)
	r.node.position = Vector3(x, 0.0, z)
	host.add_child(r.node)
	list.append(r)


## Höhe der Rampenoberfläche einer Rampe bei (rx, rz) an der Stelle (x, z); 0 außerhalb.
static func surface_height(rx: float, rz: float, w: float, len: float, h: float, x: float, z: float) -> float:
	if absf(x - rx) >= w:
		return 0.0
	var t := (rz + len * 0.5 - z) / len
	if t < 0.0 or t > 1.0:
		return 0.0
	return t * h


## Höhe der Rampenoberfläche an der Stelle (x, z); 0 wenn dort keine Rampe liegt.
func height_at(x: float, z: float) -> float:
	var best := 0.0
	for o in list:
		var r: Ramp = o
		best = maxf(best, surface_height(r.x, r.z, half_w, length, height, x, z))
	return best


## Fortschritt auf der Rampe: 0 = Anfang beim Auto, 1 = Rampenende.
static func progress(rz: float, len: float) -> float:
	return (rz + len * 0.5) / len


## Bewegt alle Rampen mit der Straße mit und bestimmt, was unter dem Auto liegt.
## Gibt true zurück, wenn das Auto in diesem Schritt über das Rampenende springt.
func update(delta: float, cur_speed: float, player_x: float, airborne: bool) -> bool:
	ground_y = 0.0
	pitch = 0.0
	var launched := false
	for i in range(list.size() - 1, -1, -1):
		var r: Ramp = list[i]
		r.z += cur_speed * delta
		var d := -r.z
		r.node.position = Vector3(r.x + host.course.bend_at(d), host.course.rise_at(d), r.z)
		r.node.rotation = Vector3(atan(host.course.grade_at(d)), -atan(host.course.slope_at(d)), 0.0)

		if not r.used and not airborne and absf(r.x - player_x) < half_w + 0.3:
			var t := progress(r.z, length)
			if t >= 0.0 and t < 1.0:
				ground_y = maxf(ground_y, t * height)
				pitch = atan(height / length)
			elif t >= 1.0 and t < 1.6:
				r.used = true
				launched = true

		if r.z > length + 14.0:
			r.node.queue_free()
			list.remove_at(i)
	return launched
