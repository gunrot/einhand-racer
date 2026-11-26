extends RefCounted
## Baut das Spielerauto samt Zubehör (Scheinwerfer, Flammen, Schutzschild).
## Aus main.gd herausgelöst; das Verhalten ist unverändert.

const Gfx := preload("res://gfx.gd")

var node: Node3D                    # Wurzel des Autos (vorher `player` in main.gd)
var flames: Array = []              # Turbo-Flammen links/rechts
var shield_mesh: MeshInstance3D     # Schutzschild-Kugel


## Erzeugt das Auto und hängt es an `parent` an.
func build(parent: Node3D) -> void:
	node = Gfx.build_car(1, Color(0.62, 0.07, 0.06), true)
	parent.add_child(node)
	if Gfx.night or Gfx.rain:   # Nacht und Regen: Scheinwerferlicht auf die Straße
		node.add_child(_make_headlight())
	for sx in [-1.0, 1.0]:
		var fl := make_flame()
		fl.position = Vector3(sx * 0.45, 0.45, 1.85)
		node.add_child(fl)
		flames.append(fl)
	shield_mesh = _make_shield()
	node.add_child(shield_mesh)


func _make_headlight() -> SpotLight3D:
	var hl := SpotLight3D.new()
	hl.position = Vector3(0.0, 0.85, -1.9)
	hl.rotation_degrees = Vector3(-5.0, 0.0, 0.0)
	hl.spot_range = 110.0
	hl.spot_angle = 38.0
	hl.spot_angle_attenuation = 0.6
	hl.light_energy = 30.0 if Gfx.night else 12.0
	hl.light_color = Color(1.0, 0.95, 0.80)
	hl.shadow_enabled = false
	return hl


func _make_shield() -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 1.9   # Kind des Autos (1,45-fach skaliert): wirkt wie 2,75 m
	sm.height = 3.8
	mi.mesh = sm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.5, 0.8, 1.0, 0.05)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.emission_enabled = true
	mat.emission = Color(0.3, 0.8, 1.0)
	mat.emission_energy_multiplier = 0.15
	mat.rim_enabled = true
	mat.rim = 1.0
	mat.rim_tint = 0.6
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.material_override = mat
	mi.position = Vector3(0, 1.0, 0)
	mi.visible = false
	return mi


static func make_flame() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.amount = 40
	p.lifetime = 0.35
	p.local_coords = true
	p.direction = Vector3(0, 0.05, 1)
	p.spread = 9.0
	p.initial_velocity_min = 8.0
	p.initial_velocity_max = 12.0
	p.gravity = Vector3.ZERO
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.3
	var sm := SphereMesh.new()
	sm.radius = 0.15
	sm.height = 0.3
	sm.radial_segments = 6
	sm.rings = 3
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	sm.material = m
	p.mesh = sm
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
	g.colors = PackedColorArray([Color(1.0, 0.95, 0.6, 1.0), Color(1.0, 0.5, 0.1, 0.9), Color(1.0, 0.15, 0.0, 0.0)])
	p.color_ramp = g
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p
