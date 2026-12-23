class_name Solid
extends RefCounted
## Umrisse der Autos: Rempler, Wände und Bodenkontakt rechnen mit der echten Größe jedes Modells (wie web3d/js/solid.js).

static var _cache := {}
var l := 2.25    # halbe Länge
var w := 1.0     # halbe Breite
var hull: PackedVector3Array = []   # Ecken von Rädern, Schwellern, Schultern und Dach


static func _val(p: Array, z: float) -> float:
	if z <= p[0][0]:
		return p[0][1]
	for i in range(1, p.size()):
		if z <= p[i][0]:
			return remap(z, p[i - 1][0], p[i][0], p[i - 1][1], p[i][1])
	return p[-1][1]


static func of(s: Dictionary) -> Solid:
	if _cache.has(s.id):
		return _cache[s.id]
	var b := Solid.new()
	b.l = (s.z1 - s.z0) / 2.0
	b.w = 0.0
	for q: Array in s.W:
		b.w = maxf(b.w, q[1])
		b._add(q[1], _val(s.sh, q[0]), q[0])
		b._add(q[1] * 0.94, _val(s.s, q[0]), q[0])
		b._add(q[1] * 0.5, _val(s.c, q[0]), q[0])
	for q: Array in s.roof:
		b._add(_val(s.gr, q[0]), q[1], q[0])
	for z: float in [s.axF, s.axR]:
		b._add(s.track + s.tw * 0.5, 0.0, z)
	if int(s.id) == 0:   # Heckflügel
		b._add(0.91, 1.16, -2.26)
		b._add(0.91, 1.12, -1.95)
	_cache[s.id] = b
	return b


func _add(x: float, y: float, z: float) -> void:
	hull.append(Vector3(x, y, z))
	hull.append(Vector3(-x, y, z))


## halbe Breite quer zur Straße bei Schrägstellung
func reach(psi: float) -> float:
	return w * absf(cos(psi)) + l * absf(sin(psi))


## Überdecken sich zwei gedrehte Rechtecke? c = Weg von a nach b (längs, quer).
## Liefert Richtung und Tiefe des kürzesten Wegs heraus, Tiefe 0 = frei.
static func sep(a: Solid, pa: float, b: Solid, pb: float, c: Vector2) -> Vector3:
	var ua := Vector2.from_angle(pa)
	var ub := Vector2.from_angle(pb)
	var best := 1e9
	var o := Vector2.ZERO
	for n: Vector2 in [ua, ua.orthogonal(), ub, ub.orthogonal()]:
		var m := c.dot(n)
		var q := a.l * absf(ua.dot(n)) + a.w * absf(ua.orthogonal().dot(n)) + b.l * absf(ub.dot(n)) + b.w * absf(ub.orthogonal().dot(n)) - absf(m)
		if q <= 0.0:
			return Vector3.ZERO
		if q < best:
			best = q
			o = -n if m < 0.0 else n
	return Vector3(o.x, o.y, best)


## Wie tief steckt der tiefste Punkt im Boden? r: Straße an der Stelle, y0: Höhe der Straße dort
func sink(xf: Transform3D, d: float, r: Track.P, y0: float, trk: Track) -> float:
	var m := 0.0
	var near := absf(d) < 13.0
	for h in hull:
		var v := xf.basis * h
		var a := v.x * r.tx + v.z * r.tz
		var q := v.z * r.tx - v.x * r.tz
		var y := y0 + r.gr * a - r.bank * q if (near and absf(d + q) < 9.4) or r.kind == 1 else trk.h_at(xf.origin.x + v.x, xf.origin.z + v.z)
		m = maxf(m, y - xf.origin.y - v.y)
	return minf(m, 2.6)
