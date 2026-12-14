extends RefCounted
## Goodies, Rampen und Checkpoint-/Zielbögen mit referenzgezählten Vorlagen.

const Geometry := preload("res://gfx/geometry.gd")
const Materials := preload("res://gfx/materials.gd")
const UI := preload("res://ui/style.gd")
const Settings := preload("res://gfx/settings.gd")
const Signs := preload("res://gfx/signs.gd")

const PICKUP_COLORS := [Color("f9b357"), Color("4edbc2"), Color("80ca91"), Color("f2ce78"), Color("b9a0dc"), Color("e98c73"), Color("e98c73"), Color("7dcbd0"), Color("a2cb78"), Color("e5edf2"), Color("83b8dd")]

static func pickup_color(type: int) -> Color:
	return PICKUP_COLORS[clampi(type, 0, PICKUP_COLORS.size() - 1)]


# ---------------------------------------------------------------- Goodies
## Schwebende, leuchtende Symbole: Turbo = Pfeil, Schild = Kugel, Reparatur = Kreuz, Münze, x2, Bombe, Magnet.
static var _goodie_tpl := {}


static var _ramp_tpl := {}


## Goodie einer Art. Die Vorlage wird nur einmal gebaut (das kostet je Art bis zu 40 ms, sichtbar als Ruckler beim ersten
## Erscheinen und danach bei jedem Spawn); jedes Goodie ist eine Kopie, die Meshes und Materialien mit der Vorlage teilt.
static func build_goodie(type: int) -> Node3D:
	if not _goodie_tpl.has(type):
		_goodie_tpl[type] = Geometry._pack_template(_build_goodie_uncached(type))
	return (_goodie_tpl[type] as PackedScene).instantiate() as Node3D


static func _build_goodie_uncached(type: int) -> Node3D:
	var n := Node3D.new()
	match type:
		0:   # Twin forward chevrons face the driver instead of becoming end-on cones.
			var m := Materials.mat(pickup_color(type), 0.15, 0.6, 0.3)
			for row in 2:
				for side in [-1.0, 1.0]:
					var bar := Geometry.box(Vector3(0.16, 0.48, 0.16), m, Vector3(side * 0.14, 0.23 - row * 0.37, 0))
					bar.rotation.z = side * PI * 0.25
					n.add_child(bar)
		1:   # Faceted shield outline and contrasting check, no transparent shell.
			var tint := Materials.mat(pickup_color(type), 0.1, 0.65, 0.3)
			var verts := [Vector3(-0.43, 0.27, 0), Vector3(0, 0.44, 0), Vector3(0.43, 0.27, 0), Vector3(0.34, -0.15, 0), Vector3(0, -0.48, 0), Vector3(-0.34, -0.15, 0)]
			for v in verts.duplicate():
				verts.append(v - Vector3(0, 0, 0.15))
			var faces := [[0, 1, 2, 3, 4, 5], [11, 10, 9, 8, 7, 6]]
			for i in 6:
				faces.append([i, (i + 1) % 6, (i + 1) % 6 + 6, i + 6])
			n.add_child(Geometry.poly(verts, faces, tint))
			var mark := Materials.mat(Color("102b2b"), 0, 0.8)
			for entry in [[Vector3(-0.16, -0.07, 0.06), 0.7, 0.25], [Vector3(0.08, 0.02, 0.06), -0.7, 0.47]]:
				var bar := Geometry.box(Vector3(0.08, entry[2], 0.04), mark, entry[0])
				bar.rotation.z = entry[1]
				n.add_child(bar)
		3:   # Münze (gold): stehende Scheibe, dreht sich mit dem Goodie
			var gold := Materials.mat(Color(1.0, 0.78, 0.15), 0.6, 0.25, 0.9)
			var coin := Geometry.cylinder(0.42, 0.42, 0.1, gold, Vector3.ZERO, 20)
			coin.rotation.x = PI * 0.5
			n.add_child(coin)
			var inner := Geometry.cylinder(0.30, 0.30, 0.13, Materials.mat(Color(1.0, 0.92, 0.45), 0.5, 0.3, 1.2), Vector3.ZERO, 20)
			inner.rotation.x = PI * 0.5
			n.add_child(inner)
		4:   # Doppelte Punkte (violett): Schriftzug x2
			var lb := Label3D.new()
			lb.text = "x2"
			lb.font = UI.font(true)
			lb.font_size = 96
			lb.pixel_size = 0.008
			lb.modulate = Color(0.85, 0.55, 1.0)
			lb.outline_modulate = Color(0.25, 0.05, 0.4)
			lb.outline_size = 3
			lb.double_sided = true
			lb.shaded = false
			n.add_child(lb)
		5:   # Bombe (schwarz): Kugel mit brennender Lunte
			n.add_child(Geometry.sphere(0.38, Materials.mat(Color(0.10, 0.10, 0.12), 0.4, 0.35, 0.0), Vector3.ZERO, 1.0, 14, 8))
			n.add_child(Geometry.cylinder(0.07, 0.09, 0.16, Materials.mat(Color(0.5, 0.5, 0.55), 0.6, 0.4, 0.0), Vector3(0, 0.40, 0), 8))
			n.add_child(Geometry.sphere(0.09, Materials.mat(Color(1.0, 0.55, 0.1), 0.0, 0.3, 2.5), Vector3(0.0, 0.58, 0.0), 1.0, 8, 4))
		6:   # Magnet (rot, weiße Spitzen): Hufeisen
			var red := Materials.mat(Color(0.85, 0.12, 0.12), 0.3, 0.35, 0.8)
			var tip := Materials.mat(Color(0.95, 0.95, 0.97), 0.5, 0.3, 0.9)
			n.add_child(Geometry.box(Vector3(0.18, 0.62, 0.18), red, Vector3(-0.28, 0.0, 0.0)))
			n.add_child(Geometry.box(Vector3(0.18, 0.62, 0.18), red, Vector3(0.28, 0.0, 0.0)))
			n.add_child(Geometry.box(Vector3(0.74, 0.18, 0.18), red, Vector3(0.0, -0.22, 0.0)))
			n.add_child(Geometry.box(Vector3(0.18, 0.16, 0.18), tip, Vector3(-0.28, 0.38, 0.0)))
			n.add_child(Geometry.box(Vector3(0.18, 0.16, 0.18), tip, Vector3(0.28, 0.38, 0.0)))
		7:   # Zeitlupe (türkis): Sanduhr
			var glass := Materials.mat(Color(0.55, 0.95, 0.95), 0.0, 0.3, 0.9)
			var sand := Materials.mat(Color(1.0, 0.85, 0.35), 0.0, 0.4, 1.3)
			n.add_child(Geometry.cylinder(0.30, 0.03, 0.34, glass, Vector3(0, 0.18, 0), 14))
			n.add_child(Geometry.cylinder(0.03, 0.30, 0.34, glass, Vector3(0, -0.18, 0), 14))
			n.add_child(Geometry.cylinder(0.10, 0.02, 0.14, sand, Vector3(0, 0.22, 0), 10))
			n.add_child(Geometry.cylinder(0.02, 0.14, 0.14, sand, Vector3(0, -0.28, 0), 10))
			var capm := Materials.mat(Color(0.85, 0.85, 0.9), 0.6, 0.3, 0.6)
			n.add_child(Geometry.cylinder(0.36, 0.36, 0.06, capm, Vector3(0, 0.37, 0), 14))
			n.add_child(Geometry.cylinder(0.36, 0.36, 0.06, capm, Vector3(0, -0.37, 0), 14))
		8:   # Sprungfeder (hellgrün): gestapelte Federwindungen
			var spm := Materials.mat(Color(0.55, 1.0, 0.30), 0.5, 0.3, 1.0)
			for k in 4:
				var coil := MeshInstance3D.new()
				var ct := TorusMesh.new()
				ct.inner_radius = 0.20
				ct.outer_radius = 0.34
				ct.rings = 16
				ct.ring_segments = 6
				coil.mesh = ct
				coil.material_override = spm
				coil.position = Vector3(0, -0.30 + 0.2 * k, 0)
				coil.rotation = Vector3(0.0, 0.0, 0.18 * (1.0 if k % 2 == 0 else -1.0))
				coil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				n.add_child(coil)
			n.add_child(Geometry.cylinder(0.40, 0.40, 0.06, Materials.mat(Color(0.9, 0.9, 0.95), 0.6, 0.3, 0.6), Vector3(0, -0.40, 0), 14))
		9:   # Geist (weiß): Gespenst mit dunklen Augen
			var gm := Materials.mat(Color(0.92, 0.95, 1.0), 0.0, 0.4, 1.0)
			n.add_child(Geometry.sphere(0.34, gm, Vector3(0, 0.12, 0), 1.0, 14, 8))
			n.add_child(Geometry.cylinder(0.34, 0.34, 0.40, gm, Vector3(0, -0.12, 0), 14))
			var eye := Materials.mat(Color(0.08, 0.08, 0.15), 0.0, 0.5, 0.0)
			n.add_child(Geometry.sphere(0.07, eye, Vector3(-0.12, 0.18, 0.28), 1.0, 8, 4))
			n.add_child(Geometry.sphere(0.07, eye, Vector3(0.12, 0.18, 0.28), 1.0, 8, 4))
		10:   # Zeit (blau): Stoppuhr, gibt Sekunden auf der Strecke
			var rim := Geometry.cylinder(0.48, 0.48, 0.12, Materials.mat(Color(0.20, 0.50, 1.0), 0.5, 0.3, 1.0), Vector3.ZERO, 22)
			rim.rotation.x = PI * 0.5
			n.add_child(rim)
			var face := Geometry.cylinder(0.38, 0.38, 0.14, Materials.mat(Color(0.96, 0.97, 1.0), 0.0, 0.4, 0.8), Vector3(0, 0, 0.01), 22)
			face.rotation.x = PI * 0.5
			n.add_child(face)
			var hand := Materials.mat(Color(0.08, 0.10, 0.25), 0.0, 0.5, 0.0)
			n.add_child(Geometry.box(Vector3(0.06, 0.30, 0.03), hand, Vector3(0.0, 0.11, 0.09)))
			var h2 := Geometry.box(Vector3(0.05, 0.22, 0.03), hand, Vector3(0.10, -0.03, 0.09))
			h2.rotation.z = 1.2
			n.add_child(h2)
			var knob := Geometry.cylinder(0.09, 0.09, 0.14, Materials.mat(Color(0.20, 0.50, 1.0), 0.5, 0.3, 1.0), Vector3(0, 0.56, 0), 10)
			n.add_child(knob)
		_:   # Reparatur (grün): Kreuz
			var m2 := Materials.mat(Color(0.30, 0.75, 0.38), 0.0, 0.3, 1.1)
			n.add_child(Geometry.box(Vector3(0.7, 0.22, 0.22), m2))
			n.add_child(Geometry.box(Vector3(0.22, 0.7, 0.22), m2))
	# Common slim frame and a dark inset keep every icon readable against any biome.
	for child in n.get_children():
		if child is MeshInstance3D:
			child.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var material: StandardMaterial3D = child.material_override
			if material != null:
				if material.albedo_color.s > 0.2 and material.albedo_color.v > 0.25:
					material.albedo_color = pickup_color(type)
				material.roughness = maxf(material.roughness, 0.5)
				material.emission = material.albedo_color
				material.emission_energy_multiplier = minf(material.emission_energy_multiplier, 0.35)
		elif child is Label3D:
			child.modulate = pickup_color(type)
	var inset := Geometry.cylinder(0.59, 0.59, 0.06, Materials.shared("pickup_inset", Color("14252d"), 0.1, 0.75), Vector3(0, 0, -0.24), 24)
	inset.rotation.x = PI * 0.5
	inset.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(inset)
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.68
	tm.outer_radius = 0.73
	tm.rings = 24
	tm.ring_segments = 6
	ring.mesh = tm
	ring.material_override = Materials.mat(pickup_color(type), 0.1, 0.6, 0.3)
	ring.rotation.x = PI * 0.5
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(ring)
	n.set_meta("pickup_color", pickup_color(type))
	return n


## Bogen quer über die Straße. finish = true: Zielbogen mit Zielflagge-Muster, sonst Checkpoint.
## Vorderseite zeigt nach +z (zum Spieler). Lokale Koordinaten: Straßenmitte bei x = 0.
static func build_gate(finish: bool, half_w: float, text: String) -> Node3D:
	var n := Node3D.new()
	# Keep uprights on the bridge shoulders and inside the tunnel's clear span.
	var span := half_w + 0.8
	var accent := Color("f2ce78") if finish else Color("4edbc2")
	var frame := Materials.infrastructure([Color("617067"), Color("a18b70"), Color("8999a1"), Color("626f79"), Color("858b82"), Color("6f7a64"), Color("6c665e"), Color("8a8a7a"), Color("7a6a55")][clampi(Settings.biome, 0, 8)])
	var board := Materials.shared("gate_board_v3", Color("122630"), 0.05, 0.9)
	var marker := Materials.shared("gate_marker_v3_%s" % finish, accent, 0, 0.85, 0.18)
	marker.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for side in [-1.0, 1.0]:
		n.add_child(Geometry.box(Vector3(0.55, 6.8, 0.55), frame, Vector3(side * span, 3.4, 0)))
		n.add_child(Geometry.box(Vector3(0.14, 5.8, 0.06), marker, Vector3(side * span, 3.5, 0.31)))
		n.add_child(Geometry.box(Vector3(1.1, 0.35, 1.0), frame, Vector3(side * span, 0.17, 0)))
	var header := Geometry.box(Vector3(span * 2.0 + 0.55, 1.5, 0.5), board, Vector3(0, 7.0, 0))
	n.add_child(header)
	n.add_child(Geometry.box(Vector3(span * 2.0, 0.08, 0.06), marker, Vector3(0, 6.29, 0.29)))
	if finish:
		for side in [-1.0, 1.0]:
			n.add_child(Geometry.box(Vector3(2.4, 0.68, 0.06), Materials._checker_mat(8, 2), Vector3(side * (span - 1.5), 6.9, 0.29)))
		n.add_child(Geometry.plane(Vector2(half_w * 2, 0.65), Materials._checker_mat(24, 2), Vector3(0, 0.09, 0)))
	else:
		# Two narrow thresholds leave the asphalt and lane markings visible.
		for z in [-0.18, 0.18]:
			n.add_child(Geometry.plane(Vector2(half_w * 2, 0.08), marker, Vector3(0, 0.09, z)))
	# Physical front/back text avoids mirrored lettering after passing the gate.
	for facing in [-1.0, 1.0]:
		var label := Label3D.new()
		label.text = text
		label.font = UI.font(true)
		label.font_size = 96
		label.pixel_size = Signs.fit_text(text, 96, span * 2 - 5.8, 0.014)
		label.modulate = UI.TEXT
		label.outline_size = 0
		label.shaded = false
		label.double_sided = false
		label.no_depth_test = false
		label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		label.position = Vector3(0, 7.0, facing * 0.31)
		label.rotation.y = 0 if facing > 0 else PI
		n.add_child(label)
		if not finish:
			var icon_mat := Materials.shared("gate_clock_v3", accent, 0, 0.9)
			icon_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			icon_mat.albedo_texture = UI.icon("clock")
			icon_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			for side in [-1.0, 1.0]:
				var clock := MeshInstance3D.new()
				var quad := QuadMesh.new()
				quad.size = Vector2(0.9, 0.9)
				clock.mesh = quad
				clock.material_override = icon_mat
				clock.position = Vector3(side * (span - 1.5), 7.0, facing * 0.32)
				clock.rotation.y = label.rotation.y
				clock.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				n.add_child(clock)
	if Settings.biome == 2:
		n.add_child(Geometry.box(Vector3(span * 2 + 0.65, 0.08, 0.65), Materials.shared("snow_cap", Color("edf3f4"), 0, 0.9), Vector3(0, 7.79, 0)))
	n.set_meta("gate_accent", accent)
	return n


# ---------------------------------------------------------------- Rampe
## Keil mit Warnstreifen. Lokale Koordinaten: Rampenmitte bei (0, 0, 0), das hohe Ende liegt bei -z.
static func build_ramp(half_w: float, length: float, height: float) -> Node3D:
	var key := "%.2f_%.2f_%.2f" % [half_w, length, height]
	if not _ramp_tpl.has(key):
		_ramp_tpl[key] = Geometry._pack_template(_build_ramp_uncached(half_w, length, height))
	return (_ramp_tpl[key] as PackedScene).instantiate() as Node3D


static func _build_ramp_uncached(half_w: float, length: float, height: float) -> Node3D:
	var n := Node3D.new()
	var hl := length * 0.5
	var verts := [
		Vector3(-half_w, 0.0, hl), Vector3(half_w, 0.0, hl),
		Vector3(-half_w, height, -hl), Vector3(half_w, height, -hl),
		Vector3(-half_w, 0.0, -hl), Vector3(half_w, 0.0, -hl),
	]
	var faces := [[0, 1, 3, 2], [4, 5, 3, 2], [0, 1, 5, 4], [0, 4, 2], [1, 5, 3]]
	n.add_child(Geometry.poly(verts, faces, Materials.shared("ramp_frame", Color("26373d"), 0.25, 0.8)))

	var slope_len := sqrt(length * length + height * height)
	var deck := Materials.shared("ramp_deck", Color("394951"), 0.1, 0.9)
	var angle := atan(height / length)
	var top := Geometry.plane(Vector2(half_w * 2 - 0.24, slope_len - 0.08), deck, Vector3(0, height * 0.5 + 0.025, 0))
	top.rotation.x = angle
	n.add_child(top)
	var amber := Materials.shared("ramp_marker", Color("f9b357"), 0.1, 0.75, 0.22)
	# Thin edge rails communicate the jump width; the charcoal deck remains calm.
	for side in [-1.0, 1.0]:
		var rail := Geometry.box(Vector3(0.10, 0.045, slope_len), amber, Vector3(side * (half_w - 0.10), height * 0.5 + 0.05, 0))
		rail.rotation.x = angle
		n.add_child(rail)
	# Restrained chevrons point toward takeoff. All markings follow the physical incline.
	var markings := Node3D.new()
	markings.position.y = height * 0.5 + 0.045
	markings.rotation.x = angle
	n.add_child(markings)
	for row in 3:
		var z := (float(row) - 1.0) * slope_len * 0.23
		for side in [-1.0, 1.0]:
			var chevron := Geometry.box(Vector3(half_w * 0.65, 0.018, 0.12), amber, Vector3(side * half_w * 0.22, 0, z))
			chevron.rotation.y = side * -0.55
			markings.add_child(chevron)
	n.set_meta("ramp_dimensions", Vector3(half_w * 2, height, length))
	return n
