extends RefCounted
## Sprungrampen auf der Straße: Aufstellen, Mitscrollen, Rampenhöhe unter dem Auto und Absprung.
## `host` ist der Main-Node.

const Gfx := preload("res://gfx.gd")


class Ramp:
	var node: Node3D
	var x := 0.0
	var z := 0.0
	var used := false
	var w := 0.0      # halbe Breite, Länge, Höhe dieser Rampe (Schanze: größer als die normalen)
	var l := 0.0
	var h := 0.0
	var mega := false


var host   # Main-Node (untypisiert: Zustand wird dynamisch gelesen)
var list: Array = []

# Maße (von main.gd aus der Konfiguration gesetzt)
var length := 6.0
var height := 1.6       # Höhe am Ende
var half_w := 2.3       # halbe Breite

# Ergebnis von update(): was unter dem Auto liegt
var ground_y := 0.0     # Höhe der Rampe unter dem Auto (0 = normale Straße)
var pitch := 0.0        # Neigung der Rampe
var launch_h := 0.0     # Höhe der Rampe, von der gerade abgesprungen wurde
var launch_mega := false   # ... und ob es die große Schanze war

const MEGA_LEN := 22.0   # große Sprungschanze über die ganze Straßenbreite
const MEGA_H := 4.2


func _init(h) -> void:
	host = h


## Stellt eine Rampe an der Position (x, z) auf.
func spawn(x: float, z: float, w: float = -1.0, l: float = -1.0, h: float = -1.0) -> Ramp:
	var r := Ramp.new()
	r.x = x
	r.z = z
	r.w = half_w if w < 0.0 else w
	r.l = length if l < 0.0 else l
	r.h = height if h < 0.0 else h
	r.node = Gfx.build_ramp(r.w, r.l, r.h)
	r.node.position = Vector3(x, 0.0, z)
	host.add_child(r.node)
	list.append(r)
	return r


## Große Sprungschanze über die ganze Fahrbahn.
func spawn_mega(z: float) -> void:
	var r := spawn(0.0, z, host.ROAD_HALF - 0.3, MEGA_LEN, MEGA_H)
	r.mega = true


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
		best = maxf(best, surface_height(r.x, r.z, r.w, r.l, r.h, x, z))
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

		if not r.used and not airborne and absf(r.x - player_x) < r.w + 0.3:
			var t := progress(r.z, r.l)
			if t >= 0.0 and t < 1.0:
				ground_y = maxf(ground_y, t * r.h)
				pitch = atan(r.h / r.l)
			elif t >= 1.0 and t < 1.6:
				r.used = true
				launched = true
				launch_h = r.h
				launch_mega = r.mega

		if r.z > r.l + 14.0:
			r.node.queue_free()
			list.remove_at(i)
	return launched
