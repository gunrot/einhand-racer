class_name Car
extends Node3D
## Auto aus den exportierten Karosserie-Netzen, Lack per Shader, Räder einzeln drehbar.

const KIND := {"SPORT": 0, "SEDAN": 1, "HATCH": 2, "SUV": 3, "VAN": 4, "POLICE": 5, "TAXI": 6}
static var data := {}
static var meshes := {}
static var wheel_mats := {}

var body := Node3D.new()
var mesh := MeshInstance3D.new()
var wheels: Array[Node3D] = []
var spins: Array[Node3D] = []
var spec := {}
var kind := ""
var shade: MeshInstance3D   # wirft im Cockpit den Schatten der ganzen Karosserie


static func col(hex: int) -> Vector3:
	var c := Color.hex((hex << 8) | 255).srgb_to_linear()
	return Vector3(c.r, c.g, c.b)


static func _geo(key: String, g: Dictionary) -> ArrayMesh:
	if not meshes.has(key):
		meshes[key] = World.geometry(data.bytes, g)
	return meshes[key]


static func _load() -> void:
	if data:
		return
	var r := Track.read("cars")
	data = r[0]
	data.bytes = r[1]
	var d := {"tire": [0x0c0c0d, 0.86, 0.0], "rim": [0x2a2c30, 0.28, 0.9], "disc": [0x6b6b6e, 0.35, 0.9], "cal": [0xc8a016, 0.4, 0.0]}
	for k: String in d:
		wheel_mats[k] = World.mat("plain", {"tint": col(d[k][0]), "rough": d[k][1], "metal": d[k][2]})
	wheel_mats.one = World.mat("plain", {"vc": true, "rough": 0.5, "metal": 0.3})


func _init(car_kind: String, color: int, o := {}) -> void:
	_load()
	kind = car_kind
	var base := "SEDAN" if kind in ["POLICE", "TAXI"] else kind
	spec = data.specs[base]
	var own: bool = o.get("own", false)
	var key := "SPORT@1" if own else ("SPORT@0.7" if kind == "SPORT" else kind + "@0.55")
	mesh.mesh = _geo(key, data.bodies[key])
	var s := spec
	mesh.material_override = World.mat("paint", {"kind": KIND[kind], "tint": col(color), "uCol2": col(o.get("color2", color)), "base_rough": 0.36, "base_metal": o.get("metal", 0.55), "uAx": Vector4(s.axF, s.rF + 0.062, s.axR, s.rR + 0.062), "uSide": Vector4(s.sideR[0], s.sideR[1], s.pB[0], s.pB[1]), "uRoof": Vector4(s.roofZ[0], s.roofZ[1], s.z0, s.z1)})
	add_child(body)
	body.add_child(mesh)
	for f: String in ["F", "R"]:
		var w: Dictionary = data.wheels[("OWN" if own else base) + f]
		for x: float in [1.0, -1.0]:
			var h := Node3D.new()
			h.position = Vector3(x * w.x, w.r, w.z)
			var sp := Node3D.new()
			h.add_child(sp)
			if own:
				for k: String in w.p:
					var mi := MeshInstance3D.new()
					mi.mesh = _geo("OWN" + f + k, w.p[k])
					mi.material_override = wheel_mats[k]
					mi.rotation.y = 0.0 if x > 0 else PI
					(h if k == "cal" else sp).add_child(mi)
			else:
				var mi := MeshInstance3D.new()
				mi.mesh = _geo(base + f, w.g)
				mi.material_override = wheel_mats.one
				mi.rotation.y = 0.0 if x > 0 else PI
				sp.add_child(mi)
			add_child(h)
			wheels.append(h)
			spins.append(sp)
	rotation_order = EULER_ORDER_YXZ


## Cockpit-Sicht: Nur Haube, Flanken und Spiegel bleiben sichtbar, der Schatten bleibt vollständig
func set_inside(on: bool) -> void:
	if not shade:
		shade = MeshInstance3D.new()
		shade.mesh = mesh.mesh
		shade.material_override = mesh.material_override.duplicate()
		shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		body.add_child(shade)
	shade.visible = on
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if on else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	(mesh.material_override as ShaderMaterial).set_shader_parameter("uCock", 1.0 if on else 0.0)


func u(p: String, v: float) -> void:
	mesh.set_instance_shader_parameter(p, v)
