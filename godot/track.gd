class_name Track
extends RefCounted
## Streckendaten (aus der three.js-Fassung exportiert): Mittellinie, Tore, Rampen, Geländehöhe.
## Querlage d: + = rechts, - = links in Fahrtrichtung.

const ORDER := ["costa", "staub", "wald", "wein", "alpen", "schnee", "stadt", "fuerth"]

var id := ""
var meta := {}
var base := {}           # Lichtwerte wie vorgesehen
var th := {}             # nach Tageszeit, Wetter und Winter
var n := 0
var length := 1.0
var ds := 4.0
var x: PackedFloat32Array
var y: PackedFloat32Array
var z: PackedFloat32Array
var tx: PackedFloat32Array
var tz: PackedFloat32Array
var k: PackedFloat32Array
var bank: PackedFloat32Array
var gr: PackedFloat32Array
var kind: PackedInt32Array
var gates: PackedFloat32Array
var ramps: Array[Dictionary] = []
var cross: Array[Dictionary] = []   # Ampelkreuzungen: {i, s, y}
var bytes: PackedByteArray
var height: PackedFloat32Array
var grid := {}


## Punkt der Mittellinie
class P:
	var x := 0.0
	var y := 0.0
	var z := 0.0
	var tx := 0.0
	var tz := 0.0
	var k := 0.0
	var bank := 0.0
	var gr := 0.0
	var kind := 0


static func read(name: String) -> Array:   # [Beschreibung, entpackte Daten]
	var m: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/%s.json" % name))
	return [m, FileAccess.get_file_as_bytes("res://data/%s.bin" % name).decompress(int(m.size), FileAccess.COMPRESSION_ZSTD)]


func part(b: Array) -> PackedByteArray:
	return bytes.slice(int(b[0]), int(b[0]) + int(b[1]))


func load_track(track_id: String, cond := {"time": "auto", "sky": "auto", "land": "auto"}) -> void:
	id = track_id
	var r := read(id)
	meta = r[0]
	bytes = r[1]
	base = meta.theme
	base.id = id
	th = Mood.make(base, cond)
	grid = meta.grid
	var t: Dictionary = meta.track
	n = int(t.N)
	length = t.len
	ds = t.ds
	x = part(t.x).to_float32_array()
	y = part(t.y).to_float32_array()
	z = part(t.z).to_float32_array()
	tx = part(t.tx).to_float32_array()
	tz = part(t.tz).to_float32_array()
	k = part(t.k).to_float32_array()
	bank = part(t.bank).to_float32_array()
	gr = part(t.gr).to_float32_array()
	kind = PackedInt32Array(t.kind)
	gates = PackedFloat32Array(t.gates)
	height = part(meta.height).to_float32_array()
	cross.assign(t.cross)
	ramps.clear()
	for q: Dictionary in t.ramps:
		ramps.append({"s": float(q.s), "d": float(q.d), "big": bool(q.big), "len": float(q.L), "h": float(q.H), "w": float(q.w)})


func wrap(s: float) -> float:
	return fposmod(s, length)


## kürzester Abstand a - b auf dem Rundkurs
func rel(a: float, b: float) -> float:
	return fposmod(a - b + length * 0.5, length) - length * 0.5


func at(s: float, o: P) -> P:
	var f := fposmod(s, length) / ds
	var i := int(f) % n
	var j := (i + 1) % n
	var t := f - floorf(f)
	o.x = lerpf(x[i], x[j], t)
	o.y = lerpf(y[i], y[j], t)
	o.z = lerpf(z[i], z[j], t)
	o.tx = lerpf(tx[i], tx[j], t)
	o.tz = lerpf(tz[i], tz[j], t)
	o.k = lerpf(k[i], k[j], t)
	o.bank = lerpf(bank[i], bank[j], t)
	o.gr = lerpf(gr[i], gr[j], t)
	o.kind = kind[i]
	return o


var _p := P.new()


func pos(s: float, d: float) -> Vector3:
	var a := at(s, _p)
	return Vector3(a.x - a.tz * d, a.y - a.bank * d, a.z + a.tx * d)


## Höhe der Querstraße an einer Kreuzung, quer d, längs along
func cross_y(c: Dictionary, d: float, along: float) -> float:
	var i := int(c.i)
	return c.y - bank[i] * clampf(d, -9.0, 9.0) + gr[i] * along * (1.0 - smoothstep(12.0, 45.0, absf(d)))


func curve(s: float) -> float:
	return k[int(fposmod(s, length) / ds) % n]


func grade(s: float) -> float:
	return at(s, _p).gr


func h_at(px: float, pz: float) -> float:
	var nx := int(grid.nx)
	var nz := int(grid.nz)
	var fx: float = (px - grid.x0) / grid.c - 0.5
	var fz: float = (pz - grid.z0) / grid.c - 0.5
	var i := int(floorf(fx))
	var j := int(floorf(fz))
	if i < 0 or j < 0 or i >= nx - 1 or j >= nz - 1:
		return -14.0
	var o := j * nx + i
	return lerpf(lerpf(height[o], height[o + 1], fx - i), lerpf(height[o + nx], height[o + nx + 1], fx - i), fz - j)
