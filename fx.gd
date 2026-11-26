extends RefCounted
## Partikel- und Bombeneffekte (Feuerwerk, Explosionsfunken, Rauch, Bombenblitz).
## Aus main.gd herausgelöst; `host` ist der Main-Node (liefert rng, player, cam, boom_light, vignette).

const Gfx := preload("res://gfx.gd")

var host   # Main-Node (untypisiert, damit rng/player/cam/... dynamisch gelesen werden)
var bomb_fx: Array = []
var bomb_t := -1.0
var rng: RandomNumberGenerator   # gemeinsamer Zufallsgenerator des Spiels
var boom_fire: Array = []         # Explosion des Spielerautos: Feuerbälle und Druckwelle
var boom_debris: Array = []       # Trümmerteile
var boom_flash: ColorRect         # Blitz im Bild


func _init(h) -> void:
	host = h
	rng = h.rng


func make_burst(pos: Vector3, amount: int, life: float, vel: Vector2, spread: float, grav: Vector3,
		size: Vector2, c0: Color, c1: Color, add: bool, spark: bool = false, explo: float = 1.0) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.one_shot = true
	p.explosiveness = explo
	p.direction = Vector3.UP
	p.spread = spread
	p.initial_velocity_min = vel.x
	p.initial_velocity_max = vel.y
	p.gravity = grav
	p.scale_amount_min = size.x
	p.scale_amount_max = size.y
	p.local_coords = false
	var g := Gradient.new()
	g.set_color(0, c0)
	g.set_color(1, c1)
	p.color_ramp = g
	if spark:
		var spm := SphereMesh.new()   # runde Glutpunkte statt eckiger Balken
		spm.radius = 0.09
		spm.height = 0.18
		spm.radial_segments = 10
		spm.rings = 5
		p.mesh = spm
	else:
		var sm := SphereMesh.new()
		sm.radius = 0.5
		sm.height = 1.0
		sm.radial_segments = 16
		sm.rings = 8
		p.mesh = sm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if add:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	p.material_override = m
	p.position = pos
	host.add_child(p)
	p.emitting = true
	return p


## Weiche, wirbelnde Rauchwolke aus vielen Billboard-Schwaden mit fleckiger Textur.
func make_smoke(pos: Vector3) -> void:
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	var nz := FastNoiseLite.new()
	nz.seed = 7
	nz.frequency = 0.07
	nz.fractal_octaves = 3
	for y in 64:
		for x in 64:
			var d := Vector2(float(x) - 31.5, float(y) - 31.5).length() / 32.0
			var a := clampf(1.0 - d, 0.0, 1.0)
			a = a * a * (3.0 - 2.0 * a)
			a *= clampf(0.45 + 0.9 * (nz.get_noise_2d(float(x), float(y)) * 0.5 + 0.5), 0.0, 1.0)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a))
	var tex := ImageTexture.create_from_image(img)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = tex
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	for layer in 2:
		var p := CPUParticles3D.new()
		p.amount = 70 if layer == 0 else 40
		p.lifetime = 4.0 if layer == 0 else 2.6
		p.one_shot = true
		p.explosiveness = 0.55
		p.direction = Vector3.UP
		p.spread = 50.0 if layer == 0 else 85.0
		p.initial_velocity_min = 3.0
		p.initial_velocity_max = 12.0 if layer == 0 else 8.0
		p.damping_min = 2.0
		p.damping_max = 3.5
		p.gravity = Vector3(0, 2.2, 0)
		p.angle_min = -180.0
		p.angle_max = 180.0
		p.angular_velocity_min = -40.0
		p.angular_velocity_max = 40.0
		p.scale_amount_min = 3.0
		p.scale_amount_max = 7.0
		var sc := Curve.new()
		sc.add_point(Vector2(0.0, 0.35))
		sc.add_point(Vector2(0.3, 0.9))
		sc.add_point(Vector2(1.0, 1.4))
		p.scale_amount_curve = sc
		var g := Gradient.new()
		g.set_color(0, Color(1.0, 0.55, 0.15, 0.9))   # glühend am Anfang
		g.set_color(1, Color(0.22, 0.22, 0.24, 0.0))
		g.add_point(0.15, Color(0.10, 0.09, 0.09, 0.9))
		g.add_point(0.6, Color(0.12, 0.12, 0.13, 0.7))
		p.color_ramp = g
		var q := QuadMesh.new()
		q.size = Vector2(1.0, 1.0)
		p.mesh = q
		p.material_override = m
		p.local_coords = false
		p.position = pos
		host.add_child(p)
		p.emitting = true


## Leuchtender (HDR, additiver) Feuerball oder Ring für die Bombe; update_bomb_fx() lässt ihn wachsen und verglühen.
func _bomb_orb(pos: Vector3, col: Color, size: float, life: float, delay: float, rise: float, ring: bool = false) -> void:
	var mi := MeshInstance3D.new()
	if ring:
		var cm := CylinderMesh.new()
		cm.top_radius = 1.0
		cm.bottom_radius = 1.0
		cm.height = 0.5
		cm.radial_segments = 48
		mi.mesh = cm
	else:
		var sm := SphereMesh.new()
		sm.radius = 1.0
		sm.height = 2.0
		sm.radial_segments = 32
		sm.rings = 16
		mi.mesh = sm
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = col
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = pos
	mi.scale = Vector3.ZERO
	mi.visible = false
	host.add_child(mi)
	bomb_fx.append({"node": mi, "mat": mat, "color": col, "delay": delay, "size": size, "life": life, "rise": rise, "ring": ring})


## Feuerball, Funken und Rauch über einem weggeschleuderten Auto.
func bomb_blast(pos: Vector3, delay: float) -> void:
	for k in 3:
		_bomb_orb(pos + Vector3(host.rng.randf_range(-0.8, 0.8), host.rng.randf_range(-0.2, 0.9), host.rng.randf_range(-0.8, 0.8)),
			[Color(1.8, 1.1, 0.4), Color(1.5, 0.6, 0.12), Color(1.2, 0.35, 0.05)][k],
			host.rng.randf_range(1.8, 2.8), host.rng.randf_range(0.5, 0.8), delay + 0.05 * float(k), host.rng.randf_range(1.5, 3.5))
	make_burst(pos, 70, 1.2, Vector2(8.0, 24.0), 90.0, Vector3(0, -22.0, 0), Vector2(0.4, 0.9),
		Color(3.0, 2.0, 0.8, 1.0), Color(1.6, 0.35, 0.05, 0.0), true, true)
	make_burst(pos, 14, 1.8, Vector2(2.0, 6.0), 40.0, Vector3(0, 3.0, 0), Vector2(1.6, 3.0),
		Color(0.10, 0.09, 0.09, 0.85), Color(0.18, 0.17, 0.17, 0.0), false, false, 0.6)


## Bombe: gleißender Blitz, riesiger Feuerball, Druckwelle, Funkenregen, Licht und Kamerawackeln.
func bomb_wave() -> void:
	var o: Vector3 = host.player.position + Vector3(0.0, 0.8, 0.0)
	_bomb_orb(o, Color(2.2, 2.0, 1.6), 4.0, 0.22, 0.0, 0.0)   # weißglühender Kern
	for k in 4:
		_bomb_orb(o + Vector3(host.rng.randf_range(-1.5, 1.5), host.rng.randf_range(0.0, 1.5), host.rng.randf_range(-1.5, 1.5)),
			[Color(1.6, 0.9, 0.3), Color(1.5, 0.6, 0.12), Color(1.2, 0.4, 0.06), Color(1.0, 0.28, 0.04)][k],
			host.rng.randf_range(4.0, 6.0), host.rng.randf_range(0.7, 1.0), 0.04 * float(k), host.rng.randf_range(2.0, 4.0))
	var ro := Vector3(o.x, o.y - 0.7, o.z)
	_bomb_orb(ro, Color(1.6, 1.2, 0.8), 60.0, 0.75, 0.0, 0.0, true)   # schnelle Druckwelle
	_bomb_orb(ro, Color(1.2, 0.55, 0.15), 38.0, 1.0, 0.1, 0.0, true)   # zweite, langsamere Welle
	make_burst(o, 260, 1.8, Vector2(14.0, 42.0), 100.0, Vector3(0, -24.0, 0), Vector2(0.4, 1.0),
		Color(3.0, 2.2, 0.9, 1.0), Color(1.6, 0.35, 0.05, 0.0), true, true)
	make_burst(o, 60, 1.2, Vector2(5.0, 14.0), 60.0, Vector3(0, 1.0, 0), Vector2(1.5, 3.2),
		Color(2.0, 1.0, 0.25, 0.9), Color(0.9, 0.2, 0.04, 0.0), true, false, 0.7)
	make_smoke(o + Vector3(0.0, 0.3, 0.0))
	bomb_t = 0.0
	host.boom_light.position = o + Vector3(0.0, 1.5, 0.0)
	host.boom_light.omni_range = 50.0
	host.boom_light.light_energy = 35.0
	# Blitz im Bild
	var fl := ColorRect.new()
	fl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fl.color = Color(1.0, 0.95, 0.8, 0.9)
	host.vignette.get_parent().add_child(fl)
	var tf: Tween = host.create_tween()
	tf.tween_property(fl, "color:a", 0.0, 0.5).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tf.tween_callback(fl.queue_free)


## Lässt die Bombeneffekte wachsen und verglühen, wackelt kurz mit der Kamera.
func update_bomb_fx(delta: float) -> void:
	if bomb_t < 0.0:
		return
	bomb_t += delta
	var alive := false
	for f in bomb_fx:
		var n: MeshInstance3D = f["node"]
		if not is_instance_valid(n):
			continue
		var t: float = bomb_t - (f["delay"] as float)
		if t < 0.0:
			alive = true
			continue
		var k := clampf(t / (f["life"] as float), 0.0, 1.0)
		if k >= 1.0:
			n.visible = false
			continue
		alive = true
		n.visible = true
		var c: Color = f["color"]
		if f["ring"]:
			var rs := (f["size"] as float) * (1.0 - (1.0 - k) * (1.0 - k))
			n.scale = Vector3(rs, 1.0, rs)
		else:
			var g := clampf(t / 0.12, 0.0, 1.0)
			n.scale = Vector3.ONE * (f["size"] as float) * (0.4 + 0.6 * (1.0 - (1.0 - g) * (1.0 - g)))
			n.position.y += (f["rise"] as float) * delta
		var fade := (1.0 - k) * (1.0 - k) if f["ring"] else (1.0 - k)
		(f["mat"] as StandardMaterial3D).albedo_color = Color(c.r * fade, c.g * fade, c.b * fade, 1.0)
	host.boom_light.light_energy = maxf(0.0, 35.0 * (1.0 - bomb_t / 0.7))
	var shake := maxf(0.0, 1.0 - bomb_t / 0.7)
	host.cam.h_offset = host.rng.randf_range(-1.0, 1.0) * 0.5 * shake
	host.cam.v_offset = host.rng.randf_range(-1.0, 1.0) * 0.5 * shake
	if not alive and bomb_t > 0.9:
		for f in bomb_fx:
			if is_instance_valid(f["node"]):
				(f["node"] as Node).queue_free()
		bomb_fx.clear()
		bomb_t = -1.0
		host.cam.h_offset = 0.0
		host.cam.v_offset = 0.0
		host.boom_light.light_energy = 0.0


## Explosion des Spielerautos: Feuerbälle, Druckwelle, Brandfleck, Funken, Rauch, Trümmer, Blitz und Licht.
func car_explosion(origin: Vector3) -> void:
	# Feuerbälle: leuchtend (HDR, additiv) und dunkler Rauch
	var fire_cols := [Color(1.5, 0.95, 0.40), Color(1.5, 0.70, 0.18), Color(1.3, 0.45, 0.07), Color(1.0, 0.28, 0.04), Color(1.4, 0.62, 0.14)]
	for i in fire_cols.size():
		var mi := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 1.0
		sm.height = 2.0
		sm.radial_segments = 40
		sm.rings = 20
		mi.mesh = sm
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mat.albedo_color = fire_cols[i]
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = origin + Vector3(rng.randf_range(-1.0, 1.0), rng.randf_range(-0.2, 1.2), rng.randf_range(-1.2, 1.2))
		mi.scale = Vector3.ZERO
		host.add_child(mi)
		boom_fire.append({
			"node": mi, "mat": mat, "color": fire_cols[i], "add": true,
			"delay": 0.04 * i,
			"size": rng.randf_range(3.2, 5.2),
			"life": rng.randf_range(0.7, 1.1),
			"rise": rng.randf_range(2.0, 5.0),
		})
	# Druckwelle: flacher Ring, der sich über die Straße ausbreitet
	var ring := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 1.0
	cm.bottom_radius = 1.0
	cm.height = 0.12
	cm.radial_segments = 40
	ring.mesh = cm
	var rmat := StandardMaterial3D.new()
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	rmat.albedo_color = Color(1.0, 0.8, 0.55)
	ring.material_override = rmat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.position = Vector3(origin.x, origin.y - 0.7, origin.z)
	ring.scale = Vector3(0.1, 1.0, 0.1)
	host.add_child(ring)
	boom_fire.append({"node": ring, "mat": rmat, "color": Color(1.0, 0.8, 0.55), "add": true, "ring": true, "delay": 0.0, "size": 16.0, "life": 0.55, "rise": 0.0})
	# Verbrannter Fleck bleibt auf der Straße
	var scorch := MeshInstance3D.new()
	var dm := CylinderMesh.new()
	dm.top_radius = 3.2
	dm.bottom_radius = 3.2
	dm.height = 0.02
	dm.radial_segments = 24
	scorch.mesh = dm
	var smat := StandardMaterial3D.new()
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.albedo_color = Color(0.02, 0.02, 0.02, 0.6)
	scorch.material_override = smat
	scorch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	scorch.position = Vector3(origin.x, origin.y - 0.75, origin.z)
	host.add_child(scorch)
	# Funkenregen, Feuersäule und aufsteigender schwarzer Rauch
	make_burst(origin, 240, 1.7, Vector2(10.0, 34.0), 85.0, Vector3(0, -24, 0), Vector2(0.45, 1.1),
			Color(3.0, 2.2, 0.9, 1.0), Color(1.6, 0.35, 0.05, 0.0), true, true)
	make_burst(origin, 70, 1.2, Vector2(5.0, 14.0), 30.0, Vector3(0, 2, 0), Vector2(1.5, 3.2),
			Color(2.0, 1.0, 0.25, 0.9), Color(0.9, 0.2, 0.04, 0.0), true, false, 0.7)
	make_smoke(origin + Vector3(0, 0.3, 0))
	# Trümmerteile fliegen weg: Blechteile (flache Platten), Räder und glühende Funken statt Klötzen
	var paints := [Color(0.8, 0.1, 0.1), Color(0.1, 0.1, 0.12), Color(0.85, 0.85, 0.88), Color(0.9, 0.5, 0.1)]
	for i in 12:
		var sz := rng.randf_range(0.25, 0.65)
		var pc: Color = paints[rng.randi() % paints.size()]
		var panel := Gfx.box(Vector3(sz * rng.randf_range(1.0, 1.7), rng.randf_range(0.04, 0.09), sz), Gfx.mat(pc, 0.6, 0.35, 0.0), origin)
		host.add_child(panel)
		boom_debris.append({
			"node": panel,
			"vel": Vector3(rng.randf_range(-12.0, 12.0), rng.randf_range(8.0, 22.0), rng.randf_range(-12.0, 12.0)),
			"spin": Vector3(rng.randf_range(-14.0, 14.0), rng.randf_range(-14.0, 14.0), rng.randf_range(-14.0, 14.0)),
			"rest": 0.06,
		})
	for i in 4:
		var wheel := Gfx.cylinder(0.42, 0.42, 0.3, Gfx.mat(Color(0.05, 0.05, 0.06), 0.0, 0.8, 0.0), origin, 16)
		host.add_child(wheel)
		boom_debris.append({
			"node": wheel,
			"vel": Vector3(rng.randf_range(-10.0, 10.0), rng.randf_range(10.0, 17.0), rng.randf_range(-12.0, 4.0)),
			"spin": Vector3(rng.randf_range(-16.0, 16.0), 0.0, rng.randf_range(-6.0, 6.0)),
			"rest": 0.42,
		})
	for i in 14:
		var ember := Gfx.sphere(rng.randf_range(0.10, 0.26), Gfx.mat(Color(1.0, 0.55, 0.12), 0.0, 0.5, 2.5), origin, 1.0, 8, 4)
		host.add_child(ember)
		boom_debris.append({
			"node": ember,
			"vel": Vector3(rng.randf_range(-14.0, 14.0), rng.randf_range(6.0, 20.0), rng.randf_range(-14.0, 14.0)),
			"spin": Vector3.ZERO,
			"rest": 0.15,
		})
	# Gleißender Blitz im Bild und Licht über der Szene
	boom_flash = ColorRect.new()
	boom_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	boom_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boom_flash.color = Color(1.0, 0.85, 0.55, 0.55)
	host.vignette.get_parent().add_child(boom_flash)
	host.boom_light.position = origin + Vector3(0.0, 1.5, 0.0)
	host.boom_light.omni_range = 45.0
	host.boom_light.light_energy = 30.0


## Animiert die Explosion; `boom_t` ist die Zeit seit dem Knall. Gibt nichts zurück, das Ende meldet main.gd.
func update_car_explosion(boom_t: float, delta: float) -> void:
	for f in boom_fire:
		var t: float = boom_t - f["delay"]
		var life: float = f["life"]
		var n: MeshInstance3D = f["node"]
		if t < 0.0:
			continue
		var k := clampf(t / life, 0.0, 1.0)
		var c: Color = f["color"]
		if f.has("ring"):
			var rs := (f["size"] as float) * (1.0 - (1.0 - k) * (1.0 - k))
			n.scale = Vector3(rs, 1.0, rs)
		else:
			var g := clampf(t / 0.15, 0.0, 1.0)
			var grow := 0.55 + 0.45 * (1.0 - (1.0 - g) * (1.0 - g))   # sofort groß, in 0,15 s voll aufgebläht
			n.scale = Vector3.ONE * (f["size"] as float) * grow
			n.position.y += (f["rise"] as float) * delta
		var fade := 1.0 - k
		(f["mat"] as StandardMaterial3D).albedo_color = Color(c.r * fade, c.g * fade, c.b * fade, 1.0)
		n.visible = k < 1.0
	for dd in boom_debris:
		var n: MeshInstance3D = dd["node"]
		var v: Vector3 = dd["vel"]
		v.y -= 28.0 * delta
		n.position += v * delta
		var rest: float = dd.get("rest", 0.1)
		if n.position.y < rest:
			n.position.y = rest
			v.y = absf(v.y) * 0.35
			v.x *= 0.7
			v.z *= 0.7
		dd["vel"] = v
		n.rotation += (dd["spin"] as Vector3) * delta
	host.boom_light.light_energy = maxf(0.0, 30.0 * (1.0 - boom_t / 0.9))
	if boom_flash != null:
		boom_flash.color.a = maxf(0.0, 0.55 * (1.0 - boom_t / 0.25))
	# Kamerawackeln und kurzer Weitwinkel-Stoß
	var shake := maxf(0.0, 1.0 - boom_t / 1.0)
	host.cam.h_offset = rng.randf_range(-1.0, 1.0) * 0.9 * shake
	host.cam.v_offset = rng.randf_range(-1.0, 1.0) * 0.9 * shake
	host.cam.fov = 70.0 + 12.0 * exp(-boom_t * 7.0)


## Setzt Kamera und Blitz nach der Explosion zurück.
func finish_car_explosion() -> void:
	host.cam.h_offset = 0.0
	host.cam.v_offset = 0.0
	host.cam.fov = 70.0
	if boom_flash != null:
		boom_flash.queue_free()
		boom_flash = null
