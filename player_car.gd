extends RefCounted
## Baut das Spielerauto samt Zubehör (Scheinwerfer, Flammen, Schutzschild).
## Aus main.gd herausgelöst; das Verhalten ist unverändert.

const Gfx := preload("res://gfx.gd")
const Cfg := preload("res://cfg.gd")
const Weather := preload("res://weather_fx.gd")
const SHIELD_SHADER := """
shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, shadows_disabled;
uniform vec3 rim_tint : source_color = vec3(0.30, 0.86, 0.76);
uniform float opacity = 0.18;
void fragment() {
	float edge = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 3.0);
	ALBEDO = rim_tint;
	EMISSION = rim_tint * 0.08;
	ALPHA = edge * opacity;
}
"""

var node: Node3D                    # Wurzel des Autos (vorher `player` in main.gd)
var flames: Array = []              # Turbo-Flammen links/rechts
var shield_mesh: MeshInstance3D     # Schutzschild-Kugel


## Erzeugt das Auto und hängt es an `parent` an.
var _body_visuals: Array[Node3D] = []

func build(parent: Node3D) -> void:
	node = Gfx.build_player_car(Color(0.62, 0.07, 0.06))
	_body_visuals.clear()
	for child in node.get_children():
		if child is Node3D: _body_visuals.append(child)
	parent.add_child(node)
	if Gfx.night or Gfx.rain or Gfx.sky3d:   # Nacht und Regen: Scheinwerferlicht auf die Straße
		var hl := _make_headlight()
		hl.name = "Headlight"
		hl.visible = not Gfx.sky3d   # bei Sky3D schaltet sky3d_link.gd je nach Tageszeit
		node.add_child(hl)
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
	hl.light_energy = 16.0 if Gfx.night else (8.0 if Gfx.rain else 4.0)
	hl.light_specular = 0.35
	hl.light_color = Color(1.0, 0.95, 0.80)
	hl.shadow_enabled = false
	return hl


func _make_shield() -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 1.9   # Kind des Autos (1,45-fach skaliert): wirkt wie 2,75 m
	sm.height = 3.8
	mi.mesh = sm
	var mat := ShaderMaterial.new()
	var shader := Shader.new()
	shader.code = SHIELD_SHADER
	mat.shader = shader
	mat.set_shader_parameter("rim_tint", Color(0.30, 0.86, 0.76))
	mat.set_shader_parameter("opacity", 0.18)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.material_override = mat
	mi.position = Vector3(0, 1.0, 0)
	mi.visible = false
	return mi


static func make_flame() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.amount = maxi(2, roundi(8 * Cfg.f("particle_density")))
	p.lifetime = 0.18
	p.local_coords = true
	p.direction = Vector3(0, 0.05, 1)
	p.spread = 9.0
	p.initial_velocity_min = 6.0
	p.initial_velocity_max = 9.0
	p.gravity = Vector3.ZERO
	p.scale_amount_min = 0.35
	p.scale_amount_max = 0.85
	var sm := QuadMesh.new()
	sm.size = Vector2(0.14, 0.45)
	var m := Weather._dust_material()
	m.blend_mode = BaseMaterial3D.BLEND_MODE_MIX
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	sm.material = m
	p.mesh = sm
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
	g.colors = PackedColorArray([Color(0.98, 0.70, 0.34, 0.55), Color(0.91, 0.55, 0.45, 0.35), Color(0.91, 0.55, 0.45, 0)])
	p.color_ramp = g
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


# ---------------------------------------------------------------- Effekte
var _ghost := false


## Geist: Auto deutlich durchsichtig, danach wieder normal. Wirkt nur bei einem Wechsel.
func set_ghost(on: bool) -> void:
	if on == _ghost:
		return
	_ghost = on
	_apply_ghost(node, on)


## Schild-Kugel ein/aus; während der Unverletzlichkeit blinkt das Auto (außer `always_visible`).
func show_effects(shield_on: bool, invuln: float, always_visible: bool) -> void:
	shield_mesh.visible = shield_on
	var body_visible := always_visible or invuln <= 0.0 or int(invuln * 10.0) % 2 == 0
	for part in _body_visuals:
		part.visible = body_visible


## Materialkopie mit Alpha für den Geist-Look. Die Auto-Teile nutzen meist material_override,
## das andere Materialien überdeckt, darum wird beides behandelt.
static func _ghost_mat(base: Material) -> Material:
	if base is ShaderMaterial and base.has_meta("ghost"):
		return base.get_meta("ghost")
	if base is StandardMaterial3D:
		var gm := (base as StandardMaterial3D).duplicate() as StandardMaterial3D
		gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		var c := gm.albedo_color
		c.a = 0.35
		gm.albedo_color = c
		return gm
	return base


func _apply_ghost(n: Node, on: bool) -> void:
	if n == shield_mesh:
		return
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		if on:
			if not mi.has_meta("ghost_ov") and not mi.has_meta("ghost_surf"):
				if mi.material_override != null:
					mi.set_meta("ghost_ov", mi.material_override)
					mi.material_override = _ghost_mat(mi.material_override)
				elif mi.mesh != null:
					var orig: Array = []
					for k in mi.mesh.get_surface_count():
						orig.append(mi.get_surface_override_material(k))
						var base := mi.get_active_material(k)
						if base != null:
							mi.set_surface_override_material(k, _ghost_mat(base))
					mi.set_meta("ghost_surf", orig)
		else:
			if mi.has_meta("ghost_ov"):
				mi.material_override = mi.get_meta("ghost_ov")
				mi.remove_meta("ghost_ov")
			if mi.has_meta("ghost_surf"):
				var orig2: Array = mi.get_meta("ghost_surf")
				for k in orig2.size():
					mi.set_surface_override_material(k, orig2[k])
				mi.remove_meta("ghost_surf")
	for c2 in n.get_children():
		_apply_ghost(c2, on)
