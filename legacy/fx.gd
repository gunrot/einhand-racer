extends RefCounted
## Partikel- und Bombeneffekte (Feuerwerk, Explosionsfunken, Rauch, Bombenblitz).
## Aus main.gd herausgelöst; `host` ist der Main-Node (liefert rng, player, cam, boom_light, vignette).

const Cfg := preload("res://cfg.gd")
const Weather := preload("res://weather_fx.gd")
const Objects := preload("res://gfx/objects.gd")
const Gfx := preload("res://gfx.gd")

const AMBER := Color("f9b357")
const CORAL := Color("e98c73")
const ASH := Color("31424b")
const FIRE_SHADER := """
shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never;
uniform float fade = 1.0;
uniform vec4 tint : source_color = vec4(1.0, 0.4, 0.1, 1.0);
varying vec3 local_pos;
void vertex() {
 local_pos = VERTEX;
 float pulse = sin(VERTEX.x * 9.0 + TIME * 13.0) * sin(VERTEX.y * 11.0 - TIME * 9.0);
 VERTEX *= 1.0 + pulse * 0.12;
}
void fragment() {
 float billow = sin(local_pos.x * 8.0 + TIME * 8.0) * sin(local_pos.y * 10.0 - TIME * 11.0) * sin(local_pos.z * 9.0 + TIME * 6.0);
 float facing = abs(dot(normalize(NORMAL), normalize(VIEW)));
 float heat = clamp(facing * 0.35 + billow * 0.4 + fade * 0.32 + 0.12, 0.0, 1.0);
 vec3 edge = mix(vec3(0.12, 0.025, 0.008), mix(vec3(1.1, 0.16, 0.018), tint.rgb, 0.25), smoothstep(0.15, 0.6, heat));
 ALBEDO = mix(edge, vec3(2.0, 1.05, 0.24), smoothstep(0.7, 1.0, heat)) * mix(0.45, 1.0, fade);
 // Cockpit cameras can sit inside the player's bomb: preserve their view.
 ALPHA = smoothstep(0.0, 0.18, facing) * fade * smoothstep(1.5, 4.0, length(VERTEX));
}
"""
static var _fire_shader: Shader
static var _fire_mesh: SphereMesh

var host   # Main-Node (untypisiert, damit rng/player/cam/... dynamisch gelesen werden)
var bomb_fx: Array = []
var bomb_t := -1.0
var rng: RandomNumberGenerator   # gemeinsamer Zufallsgenerator des Spiels
var boom_fire: Array = []         # Explosion des Spielerautos: Feuerbälle und Druckwelle
var boom_debris: Array = []       # Trümmerteile
var boom_flash: ColorRect         # Blitz im Bild
var _blast_emitters: Array[WeakRef] = []


func _init(h) -> void:
	host = h
	rng = h.rng


func make_burst(pos: Vector3, amount: int, life: float, vel: Vector2, spread: float, grav: Vector3,
		size: Vector2, c0: Color, c1: Color, add: bool, spark: bool = false, explo: float = 1.0) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = maxi(1, roundi(amount * Cfg.f("particle_density")))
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
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.finished.connect(p.queue_free)
	var g := Gradient.new()
	g.set_color(0, c0)
	g.set_color(1, c1)
	p.color_ramp = g
	if spark:
		var streak := QuadMesh.new()
		streak.size = Vector2(0.07, 0.55)
		p.mesh = streak
		p.particle_flag_align_y = true
	else:
		p.mesh = QuadMesh.new()
	var m := _burst_material(add)
	var taper := Curve.new()
	taper.add_point(Vector2(0, 0.6))
	taper.add_point(Vector2(0.12, 1))
	taper.add_point(Vector2(1, 0.05))
	p.scale_amount_curve = taper
	p.material_override = m
	p.position = pos
	host.add_child(p)
	p.emitting = true
	return p


## Leitplanke: ein Funkenschweif, der mit Fahrtgeschwindigkeit nach hinten sprüht (Laufband: die Welt zieht
## nach +z vorbei, also fliegen die Funken in diese Richtung).
func scrape(pos: Vector3, side: float, speed: float) -> void:
	var sp := make_burst(pos, 22, 0.28, Vector2(speed * 0.10, speed * 0.22), 20, Vector3(0, -10, 0),
		Vector2(1.2, 2.4), Color(1.0, 0.82, 0.45, 1.0), Color(1.0, 0.45, 0.1, 0), true, true)
	sp.direction = Vector3(-side * 0.25, 0.35, 1.0).normalized()


static var _burst_mats := {}


## Zwei gemeinsame Materialien für alle Partikelstöße (normal und additiv), statt pro Stoß ein neues.
static func _burst_material(add: bool) -> StandardMaterial3D:
	if not _burst_mats.has(add):
		var m := Weather._dust_material()
		if add:
			m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_burst_mats[add] = m
	return _burst_mats[add]


## Brief directional metal sparks plus a soft, biome-colored contact puff.
func collision(pos: Vector3, direction: Vector3, severity: float = 1.0, shielded: bool = false) -> void:
	var strength := clampf(severity, 0.25, 1.5)
	var tint := Color("4edbc2") if shielded else Color("ffbc69")
	var sparks := make_burst(pos, roundi(14 * strength), 0.32, Vector2(3, 10) * strength,
		42, Vector3(0, -12, 0), Vector2(0.6, 1.2), Color(tint, 0.9), Color(tint, 0), true, true)
	sparks.direction = (direction + Vector3(0, 0.6, 0)).normalized()
	var surface: Color = Weather.profile(Gfx.biome, Gfx.rain, Gfx.night)["tint"]
	var puff := make_burst(pos, 5, 0.45, Vector2(0.6, 2.2), 50, Vector3(0, 0.3, 0),
		Vector2(0.2, 0.65), Color(surface, 0.23), Color(surface, 0), false)
	puff.direction = sparks.direction


## Small local glints acknowledge a pickup without a screen flash or smoke cloud.
func pickup(pos: Vector3, type: int) -> void:
	var tint := Objects.pickup_color(type)
	make_burst(pos, 8, 0.3, Vector2(0.8, 2.2), 70, Vector3(0, -1.0, 0),
		Vector2(0.3, 0.55), Color(tint, 0.75), Color(tint, 0), true, true)


## Confirmation glints stay beside the road, leaving the next obstacle visible.
func checkpoint(pos: Vector3, half_w: float) -> void:
	var tint := Objects.pickup_color(1)
	for side in [-1.0, 1.0]:
		make_burst(pos + Vector3(side * (half_w + 1.35), 1.5, 0), 12, 0.55,
			Vector2(1.0, 3.0), 18, Vector3(0, -1, 0), Vector2(0.3, 0.6), Color(tint, 0.7), Color(tint, 0), true, true)


## Short, low-opacity smoke plume using the same soft particle treatment as contact dust.
func make_smoke(pos: Vector3) -> void:
	var smoke := make_burst(pos, 16, 1.25, Vector2(0.6, 2.2), 30, Vector3(0, 0.45, 0),
		Vector2(0.7, 1.5), Color(ASH, 0.28), Color(ASH, 0), false, false, 0.65)
	smoke.damping_min = 0.6
	smoke.damping_max = 1.1


## Soft additive impact core or hollow shock ring; the update methods fade and release it.
func _bomb_orb(pos: Vector3, col: Color, size: float, life: float, delay: float, rise: float, ring: bool = false) -> void:
	var mi := MeshInstance3D.new()
	var mat: Material
	if ring:
		var mesh := TorusMesh.new()
		mesh.inner_radius = 0.93
		mesh.outer_radius = 1.0
		mesh.rings = 32
		mesh.ring_segments = 6
		mi.mesh = mesh
		mat = StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	else:
		if _fire_shader == null:
			_fire_shader = Shader.new()
			_fire_shader.code = FIRE_SHADER
			_fire_mesh = SphereMesh.new()
			_fire_mesh.radial_segments = 16
			_fire_mesh.rings = 8
			_fire_mesh.radius = 0.65
			_fire_mesh.height = 1.3
		mi.mesh = _fire_mesh
		var fire := ShaderMaterial.new()
		fire.shader = _fire_shader
		fire.set_shader_parameter("tint", col)
		mat = fire
	if mat is StandardMaterial3D:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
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
func bomb_blast(pos: Vector3, delay: float, source: Node3D = null) -> void:
	# Cap chained traffic explosions before creating new transient meshes.
	while bomb_fx.size() >= _blast_mesh_limit():
		var expired: Dictionary = bomb_fx.pop_front()
		if is_instance_valid(expired["node"]): expired["node"].queue_free()
	_bomb_orb(pos, AMBER, 1.8, 0.4, delay, 1.2)
	bomb_fx.back()["burst"] = true
	if source != null: bomb_fx.back()["source"] = weakref(source)

func _blast_mesh_limit() -> int:
	return 12 if Cfg.i("mtn_steps") <= 40 else (18 if Cfg.i("mtn_steps") <= 58 else 24)

func _emit_chain_burst(pos: Vector3) -> void:
	_blast_emitters = _blast_emitters.filter(func(ref: WeakRef): return is_instance_valid(ref.get_ref()) and not ref.get_ref().is_queued_for_deletion())
	var limit := 8 if Cfg.i("mtn_steps") <= 40 else (12 if Cfg.i("mtn_steps") <= 58 else 16)
	if _blast_emitters.size() + 2 <= limit:
		_blast_emitters.append(weakref(make_burst(pos, 18, 0.55, Vector2(3, 8), 65, Vector3(0, -10, 0), Vector2(0.4, 0.7), AMBER, Color(CORAL, 0), true, true)))
		_blast_emitters.append(weakref(make_burst(pos, 6, 0.7, Vector2(0.5, 1.8), 35, Vector3(0, 0.4, 0), Vector2(0.4, 0.9), Color(ASH, 0.12), Color(ASH, 0), false)))


## Bomb activation: compact core, open ring, local sparks and a short light/shake impulse.
func bomb_wave() -> void:
	while bomb_fx.size() > _blast_mesh_limit() - 4:
		var expired: Dictionary = bomb_fx.pop_front()
		if is_instance_valid(expired["node"]): expired["node"].queue_free()
	var origin: Vector3 = host.player.position + Vector3(0, 0.8, 0)
	# Present the cockpit blast ahead of the bonnet rather than around the eyes.
	var view: Vector2 = host.get_viewport().get_visible_rect().size
	var portrait_cockpit: bool = Gfx.cockpit and view.x < view.y
	var fire_scale := 0.65 if portrait_cockpit else 1.0
	var fire_origin := origin + Vector3(0, 0, -7 if portrait_cockpit else -5) if Gfx.cockpit else origin
	_bomb_orb(fire_origin, AMBER, 3.3 * fire_scale, 0.75, 0, 2.2)
	_bomb_orb(fire_origin + Vector3(-1.1, 0.5, -0.4) * fire_scale, CORAL, 2.5 * fire_scale, 0.9, 0.07, 2.7)
	_bomb_orb(fire_origin + Vector3(1.2, 0.2, 0.3) * fire_scale, AMBER, 2.1 * fire_scale, 0.8, 0.12, 2.0)
	_bomb_orb(origin + Vector3(0, -0.65, 0), CORAL, 9.0, 0.6, 0, 0, true)
	make_burst(fire_origin, 36, 0.65, Vector2(3, 10), 80, Vector3(0, -12, 0), Vector2(0.4, 0.8), AMBER, Color(CORAL, 0), true, true)
	make_smoke(fire_origin)
	bomb_t = 0.0
	host.boom_light.position = origin + Vector3(0, 1, 0)
	host.boom_light.omni_range = 16.0
	host.boom_light.light_energy = 5.0


## Lässt die Bombeneffekte wachsen und verglühen, wackelt kurz mit der Kamera.
func update_bomb_fx(delta: float) -> void:
	if bomb_t < 0.0:
		return
	bomb_t += delta
	var alive := false
	for f in bomb_fx:
		if not is_instance_valid(f["node"]) or f["node"].is_queued_for_deletion():
			continue
		var n: MeshInstance3D = f["node"]
		var t: float = bomb_t - (f["delay"] as float)
		if t < 0.0:
			alive = true
			continue
		var k := clampf(t / (f["life"] as float), 0.0, 1.0)
		if k >= 1.0:
			n.queue_free()
			continue
		alive = true
		if not f.get("started", false):
			if f.has("source"):
				var source = (f["source"] as WeakRef).get_ref()
				if not is_instance_valid(source) or source.is_queued_for_deletion():
					n.queue_free()
					continue
				n.position = source.position + Vector3(0, 0.9, 0)
			f["started"] = true
		if f.get("burst", false):
			f["burst"] = false
			_emit_chain_burst(n.position)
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
		_fade_blast(f, c, fade)
	host.boom_light.light_energy = maxf(0.0, 5.0 * (1.0 - bomb_t / 0.35))
	var shake := maxf(0.0, 1.0 - bomb_t / 0.35)
	host.cam.h_offset = host.rng.randf_range(-1.0, 1.0) * 0.12 * shake
	host.cam.v_offset = host.rng.randf_range(-1.0, 1.0) * 0.12 * shake
	if not alive and bomb_t > 0.9:
		for f in bomb_fx:
			if is_instance_valid(f["node"]):
				(f["node"] as Node).queue_free()
		bomb_fx.clear()
		bomb_t = -1.0
		host.cam.h_offset = 0.0
		host.cam.v_offset = 0.0
		host.boom_light.light_energy = 0.0


## Fatal crash: staggered rolling fireballs, one ring and eight temporary debris pieces.
func car_explosion(origin: Vector3) -> void:
	var start := bomb_fx.size()
	_bomb_orb(origin, AMBER, 3.8, 0.95, 0, 2.2)
	_bomb_orb(origin + Vector3(-1.0, 0.5, 0), CORAL, 2.7, 1.1, 0.08, 3.0)
	_bomb_orb(origin + Vector3(1.2, 0.2, -0.5), AMBER, 2.2, 0.95, 0.16, 2.6)
	_bomb_orb(origin + Vector3(0, -0.65, 0), AMBER, 7.0, 0.55, 0, 0, true)
	boom_fire.append_array(bomb_fx.slice(start))
	bomb_fx.resize(start)
	make_burst(origin, 42, 0.65, Vector2(3, 11), 75, Vector3(0, -14, 0), Vector2(0.4, 0.85), AMBER, Color(CORAL, 0), true, true)
	make_smoke(origin + Vector3(0, 0.3, 0))
	for i in 8:
		var piece: MeshInstance3D
		if i < 6:
			piece = Gfx.box(Vector3(0.35, 0.05, 0.45), Gfx.mat(Color("48555b"), 0.3, 0.75), origin)
		else:
			piece = Gfx.cylinder(0.36, 0.36, 0.24, Gfx.mat(Color("202a30"), 0, 0.9), origin, 12)
		host.add_child(piece)
		boom_debris.append({"node": piece, "vel": Vector3(rng.randf_range(-5, 5), rng.randf_range(4, 9), rng.randf_range(-4, 4)),
			"spin": Vector3(rng.randf_range(-6, 6), 0, rng.randf_range(-6, 6)), "rest": 0.12})
	boom_flash = ColorRect.new()
	boom_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	boom_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boom_flash.color = Color(AMBER, 0.08)
	host.hud.add_child(boom_flash)
	host.boom_light.position = origin + Vector3(0, 1, 0)
	host.boom_light.omni_range = 16
	host.boom_light.light_energy = 5


## Animiert die Explosion; `boom_t` ist die Zeit seit dem Knall. Gibt nichts zurück, das Ende meldet main.gd.
func update_car_explosion(boom_t: float, delta: float) -> void:
	for f in boom_fire:
		if not is_instance_valid(f["node"]) or f["node"].is_queued_for_deletion(): continue
		var t: float = boom_t - f["delay"]
		var life: float = f["life"]
		var n: MeshInstance3D = f["node"]
		if t < 0.0:
			continue
		var k := clampf(t / life, 0.0, 1.0)
		var c: Color = f["color"]
		if bool(f.get("ring", false)):
			var rs := (f["size"] as float) * (1.0 - (1.0 - k) * (1.0 - k))
			n.scale = Vector3(rs, 1.0, rs)
		else:
			var g := clampf(t / 0.15, 0.0, 1.0)
			var grow := 0.55 + 0.45 * (1.0 - (1.0 - g) * (1.0 - g))   # sofort groß, in 0,15 s voll aufgebläht
			n.scale = Vector3.ONE * (f["size"] as float) * grow
			n.position.y += (f["rise"] as float) * delta
		var fade := 1.0 - k
		_fade_blast(f, c, fade)
		n.visible = k < 1.0
		if k >= 1.0: n.queue_free()
	for dd in boom_debris:
		if not is_instance_valid(dd["node"]) or dd["node"].is_queued_for_deletion(): continue
		var n: MeshInstance3D = dd["node"]
		n.scale = Vector3.ONE * clampf((1.6 - boom_t) / 0.4, 0, 1)
		if boom_t >= 1.6:
			n.queue_free()
			continue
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
	host.boom_light.light_energy = maxf(0.0, 5.0 * (1.0 - boom_t / 0.35))
	if boom_flash != null:
		boom_flash.color.a = maxf(0.0, 0.08 * (1.0 - boom_t / 0.12))
	# Kamerawackeln und kurzer Weitwinkel-Stoß
	var shake := maxf(0.0, 1.0 - boom_t / 0.4)
	host.cam.h_offset = rng.randf_range(-1.0, 1.0) * 0.18 * shake
	host.cam.v_offset = rng.randf_range(-1.0, 1.0) * 0.18 * shake
	host.cam.fov = 70.0 + 3.0 * exp(-boom_t * 10.0)


## Setzt Kamera und Blitz nach der Explosion zurück.
func _fade_blast(effect: Dictionary, color: Color, fade: float) -> void:
	if effect["mat"] is ShaderMaterial:
		(effect["mat"] as ShaderMaterial).set_shader_parameter("fade", fade)
	else:
		(effect["mat"] as StandardMaterial3D).albedo_color = Color(color.r * fade, color.g * fade, color.b * fade, 1.0)

func finish_car_explosion() -> void:
	host.cam.h_offset = 0.0
	host.cam.v_offset = 0.0
	host.cam.fov = 70.0
	host.boom_light.light_energy = 0.0
	for effect in boom_fire + boom_debris:
		if is_instance_valid(effect["node"]): effect["node"].queue_free()
	boom_fire.clear()
	boom_debris.clear()
	if boom_flash != null:
		boom_flash.queue_free()
		boom_flash = null
