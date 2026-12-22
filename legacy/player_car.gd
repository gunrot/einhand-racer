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
var boost_cones: Array = []         # Boost-Flammen: leuchtende, flackernde Kegel am Auspuff
var boost_light: OmniLight3D        # kurzer Lichtblitz am Heck beim Zünden

const BOOST_FLAME_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform float power = 0.0;   // 0 aus, 1 voller Boost, kurz darüber beim Zünden
varying float along;
void vertex() {
	// Zylinder steht in y (Düse unten bei -0,75, Spitze oben): Länge flackert, Düse bleibt stehen
	along = clamp((VERTEX.y + 0.75) / 1.5, 0.0, 1.0);
	float flick = 0.80 + 0.20 * sin(TIME * 47.0 + VERTEX.x * 9.0) * sin(TIME * 31.0);
	VERTEX.y = (VERTEX.y + 0.75) * flick * clamp(power, 0.05, 1.4) - 0.75;
}
void fragment() {
	float t = along;
	vec3 core = vec3(0.55, 0.75, 1.0);   // blauweißer Kern an der Düse
	vec3 hot = vec3(1.0, 0.55, 0.12);    // orange Spitze
	vec3 c = mix(core * 3.0, hot * 2.2, smoothstep(0.0, 0.45, t));
	float a = (1.0 - t) * (1.0 - t);
	float rim = pow(clamp(dot(NORMAL, VIEW), 0.0, 1.0), 0.6);   // Rand weich, Mitte hell
	ALBEDO = c * a * rim * clamp(power, 0.0, 1.0);
}
"""


## Erzeugt das Auto und hängt es an `parent` an.
var _body_visuals: Array[Node3D] = []

func build(parent: Node3D) -> void:
	node = Gfx.build_player_car(Color(0.62, 0.07, 0.06))
	_body_visuals.clear()
	for child in node.get_children():
		if child is Node3D: _body_visuals.append(child)
	_make_body_pivot()
	blob = _make_blob_shadow()
	node.add_child(blob)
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
		var cone := _make_boost_cone()
		cone.position = Vector3(sx * 0.45, 0.45, 2.7)
		node.add_child(cone)
		boost_cones.append(cone)
	if Gfx.night or Gfx.rain:   # Aufheller: nachts und bei Regen bleibt das eigene Auto immer gut erkennbar
		var fill := OmniLight3D.new()
		fill.name = "FillLight"
		fill.light_color = Color(0.85, 0.90, 1.0)
		fill.light_energy = 1.6 if Gfx.night else 0.7
		fill.omni_range = 7.5
		fill.omni_attenuation = 0.8
		fill.shadow_enabled = false
		fill.light_specular = 0.6
		fill.position = Vector3(0.6, 2.6, 2.8)   # hinten oben, wie die Kamera: beleuchtet Heck, Dach und Flanke
		node.add_child(fill)
	boost_light = OmniLight3D.new()
	boost_light.light_color = Color(1.0, 0.62, 0.25)
	boost_light.omni_range = 7.0
	boost_light.light_energy = 0.0
	boost_light.shadow_enabled = false
	boost_light.position = Vector3(0, 0.6, 2.6)
	boost_light.visible = false
	node.add_child(boost_light)
	shield_mesh = _make_shield()
	node.add_child(shield_mesh)
	_smoke = _make_damage_smoke()
	node.add_child(_smoke)
	_sparks = _make_damage_sparks()
	node.add_child(_sparks)
	for part in _body_visuals:
		_rest[part] = [part.rotation, part.scale]


## Boost-Flamme: Kegel nach hinten (+z), additiv und über 1 hell, damit der Glow greift.
static func _make_boost_cone() -> MeshInstance3D:
	var cm := CylinderMesh.new()
	cm.top_radius = 0.0
	cm.bottom_radius = 0.13
	cm.height = 1.5
	cm.radial_segments = 10
	cm.rings = 1
	cm.cap_bottom = false
	cm.cap_top = false
	var sh := Shader.new()
	sh.code = BOOST_FLAME_SHADER
	var m := ShaderMaterial.new()
	m.shader = sh
	var mi := MeshInstance3D.new()
	mi.mesh = cm
	mi.material_override = m
	mi.rotation_degrees = Vector3(90, 0, 0)   # Spitze zeigt nach hinten
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visible = false
	return mi


## Boost-Flammen nachführen. level: 0 aus, 1 Boost läuft; flash (0..1) kurz nach dem Zünden.
func update_boost(level: float, flash: float) -> void:
	for c in boost_cones:
		var mi := c as MeshInstance3D
		mi.visible = level > 0.01
		if mi.visible:
			(mi.material_override as ShaderMaterial).set_shader_parameter("power", level + 0.4 * flash)
	boost_light.visible = flash > 0.01 or level > 0.01
	boost_light.light_energy = 1.2 * level + 6.0 * flash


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


# ---------------------------------------------------------------- Schaden
var _smoke: CPUParticles3D
var _sparks: CPUParticles3D
var _rest := {}          # Ausgangslage der Karosserieteile (Rotation, Skalierung)
var body_pivot: Node3D   # Karosserie ohne Räder: wankt in Kurven und nickt beim Bremsen/Gasgeben
var blob: MeshInstance3D # weicher Schatten unter dem Auto
var _roll := 0.0
var _pitch := 0.0
var _last_speed := -1.0
const BODY_PIVOT_Y := 0.45     # Drehpunkt der Karosserie (lokal, ungefähr Schwerpunkt)
const MAX_ROLL := 0.044        # 2,5 Grad
const MAX_DIVE := 0.026        # 1,5 Grad nach vorn beim Bremsen
const MAX_SQUAT := 0.017       # 1 Grad nach hinten beim Gasgeben


## Karosserieteile (alles außer den Rädern) unter einen eigenen Knoten hängen, der um den Schwerpunkt kippt.
func _make_body_pivot() -> void:
	body_pivot = Node3D.new()
	body_pivot.name = "BodyPivot"
	body_pivot.position = Vector3(0, BODY_PIVOT_Y, 0)
	node.add_child(body_pivot)
	for child in node.get_children():
		if child == body_pivot or not child is Node3D or str(child.name).begins_with("Wheel") or str(child.name).begins_with("WetStreak"):
			continue
		var n3 := child as Node3D
		var xf := n3.transform
		n3.owner = null   # Teile stammen aus einer gepackten Vorlage: Besitzer lösen, sonst meckert Godot beim Umhängen
		node.remove_child(n3)
		body_pivot.add_child(n3)
		n3.transform = Transform3D(xf.basis, xf.origin - Vector3(0, BODY_PIVOT_Y, 0))


## Weicher Kontaktschatten: dunkler Kern, weicher Rand, etwas größer als der Grundriss.
static func _make_blob_shadow() -> MeshInstance3D:
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var d := Vector2((float(x) - 31.5) / 31.5, (float(y) - 31.5) / 31.5)
			var r := pow(pow(absf(d.x), 3.0) + pow(absf(d.y), 3.0), 1.0 / 3.0)   # abgerundetes Rechteck
			img.set_pixel(x, y, Color(0, 0, 0, (1.0 - smoothstep(0.35, 1.0, r)) * 0.85))
	img.generate_mipmaps()
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.albedo_color = Color(0, 0, 0, 0.85)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.render_priority = -1
	var q := QuadMesh.new()
	q.size = Vector2(2.2, 4.2)
	q.orientation = PlaneMesh.FACE_Y
	var mi := MeshInstance3D.new()
	mi.name = "BlobShadow"
	mi.mesh = q
	mi.material_override = m
	mi.position = Vector3(0, 0.025, 0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## Karosserie wankt in Kurven (nach außen) und nickt beim Bremsen nach vorn bzw. beim Gasgeben nach hinten.
## yaw: Gierwinkel der Lenkung, speed: Fahrtempo (ohne Turbo), airborne: in der Luft keine Federbewegung.
func update_motion(delta: float, yaw: float, speed: float, airborne: bool) -> void:
	if body_pivot == null or delta <= 0.0:
		return
	var accel := 0.0 if _last_speed < 0.0 else (speed - _last_speed) / delta
	_last_speed = speed
	var roll_target := clampf(-yaw * 0.16, -MAX_ROLL, MAX_ROLL)
	var pitch_target := clampf(accel / 60.0, -1.0, 1.0)
	pitch_target = pitch_target * (MAX_DIVE if pitch_target < 0.0 else MAX_SQUAT)
	if airborne:
		roll_target = 0.0
		pitch_target = 0.0
	var k := 1.0 - exp(-8.0 * delta)
	_roll += (roll_target - _roll) * k
	_pitch += (pitch_target - _pitch) * k
	body_pivot.rotation = Vector3(_pitch, 0.0, _roll)
	if blob != null:
		blob.visible = not airborne
var _shown_damage := 0.0


## Rauch aus der Motorhaube (ab 40 % Schaden, dichter und dunkler je mehr).
static func _make_damage_smoke() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.amount = maxi(6, roundi(26 * Cfg.f("particle_density")))
	p.lifetime = 1.1
	p.local_coords = false
	p.position = Vector3(0, 1.0, -1.6)
	p.direction = Vector3(0, 1, 0.4)
	p.spread = 18.0
	p.initial_velocity_min = 1.5
	p.initial_velocity_max = 3.0
	p.gravity = Vector3(0, 1.2, 0)
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.4
	var sc := Curve.new()
	sc.add_point(Vector2(0, 0.5))
	sc.add_point(Vector2(1, 2.2))
	p.scale_amount_curve = sc
	var qm := QuadMesh.new()
	qm.size = Vector2(0.9, 0.9)
	var m := Weather._dust_material()
	m.blend_mode = BaseMaterial3D.BLEND_MODE_MIX
	qm.material = m
	p.mesh = qm
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.3, 1.0])
	g.colors = PackedColorArray([Color(0.35, 0.34, 0.33, 0.0), Color(0.30, 0.29, 0.28, 0.55), Color(0.25, 0.25, 0.25, 0.0)])
	p.color_ramp = g
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


## Funken unter dem Wagen (ab 75 % Schaden): das Blech schleift.
static func _make_damage_sparks() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.amount = maxi(4, roundi(16 * Cfg.f("particle_density")))
	p.lifetime = 0.35
	p.local_coords = false
	p.position = Vector3(0, 0.25, 1.2)
	p.direction = Vector3(0, 0.6, 1)
	p.spread = 35.0
	p.initial_velocity_min = 4.0
	p.initial_velocity_max = 8.0
	p.gravity = Vector3(0, -14.0, 0)
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.0
	var qm := QuadMesh.new()
	qm.size = Vector2(0.06, 0.25)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.albedo_color = Color(1.0, 0.62, 0.22) * 3.0
	qm.material = m
	p.mesh = qm
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


## Schaden zeigen: Rauch, Funken und eine verbeulte, schief stehende Karosserie. `dmg` 0..1.
func update_damage(dmg: float, speed: float) -> void:
	if _smoke == null:
		return
	_smoke.emitting = dmg >= 0.4
	if _smoke.emitting:
		var dark := clampf((dmg - 0.4) / 0.5, 0.0, 1.0)   # erst dünn und grau, dann dicht und schwarz
		var g := _smoke.color_ramp
		g.set_color(1, Color(lerpf(0.55, 0.10, dark), lerpf(0.54, 0.10, dark), lerpf(0.52, 0.10, dark), lerpf(0.25, 0.7, dark)))
	_sparks.emitting = dmg >= 0.75 and speed > 20.0
	_smoke.gravity = Vector3(0.0, 1.2, speed * 0.8)   # Fahrtwind: Rauch zieht nach hinten weg
	_sparks.gravity = Vector3(0.0, -14.0, speed * 0.6)
	if absf(dmg - _shown_damage) < 0.001:
		return
	_shown_damage = dmg
	# Dellen: Karosserie sackt ein und steht schief (fest je Teil, damit es nicht wackelt)
	var i := 0
	for part in _body_visuals:
		if not _rest.has(part):
			continue
		var rest: Array = _rest[part]
		var tilt := dmg * 0.045 * (1.0 if i % 2 == 0 else -0.6)
		part.rotation = (rest[0] as Vector3) + Vector3(dmg * 0.02, 0.0, tilt)
		part.scale = (rest[1] as Vector3) * Vector3(1.0 + dmg * 0.03, 1.0 - dmg * 0.07, 1.0 - dmg * 0.02)
		i += 1
