extends RefCounted
## Kamera: Verfolgerkamera hinter dem Auto oder Fahrerraum-Ansicht (Cockpit), Sichtfeld nach Tempo.
## `host` ist der Main-Node und liefert Spieler, Strecke, Tempo und Lenkung.

const Gfx := preload("res://gfx.gd")
const Cockpit := preload("res://cockpit.gd")

var host   # Main-Node (untypisiert: player, course, steer, flight, speed usw. werden dynamisch gelesen)
var cam: Camera3D
var cockpit_on := false          # Ansicht aus dem Fahrerraum gerade aktiv
var cockpit_node: Cockpit        # Fahrerraum (hängt an der Kamera, cockpit.gd)

# Tiefpass-Zustand der Fahrerkamera
var _x := 0.0
var _dx := 0.0
var _dy := 0.0
var _pitch := 0.0
var _roll := 0.0
var _pull := 0.0      # Verfolgerkamera: >0 fällt beim Beschleunigen zurück, <0 rückt beim Bremsen heran

const CAM_H := 3.0      # Höhe der Verfolgerkamera über der Straße (m)
const CAM_Z := 8.2      # Abstand hinter dem Auto (m)
const CAM_FOLLOW := 0.6   # so stark folgt die Kamera dem Auto zur Seite: das Auto wandert beim Lenken im Bild
const LOOK_Y := 0.9
const LOOK_Z := -22.0
var shake := 0.0      # Stärke des Kamerawacklers (m), klingt von selbst ab
var _shake_t := 0.0
var _base_fov := 60.0
var wind: CPUParticles3D   # Fahrtwind-Streifen an der Kamera (bei hohem Tempo und Turbo)
var _focus: Node3D = null   # Crash-Kamera: Blick folgt kurz einem weggeschleuderten Auto
var _focus_t := 0.0         # Restzeit (echte Sekunden)
var _orbit_t := 0.0         # eigener Crash: Kamera schwenkt um das Auto (Restzeit, echte Sekunden)
var _orbit_side := 1.0
const FOCUS_TIME := 0.6
const ORBIT_TIME := 1.1
var fov_punch := 0.0   # kurzer Sichtfeld-Stoß beim Zünden des Boosts (Grad), klingt ab
var blur: ColorRect   # Randunschärfe bei Tempo (Licht-Effekte ab Stufe 1)
var _aberr := 0.0       # Farbsäume im Turbo (geglättet)
var _boost_k := 0.0     # Turbo-Licht: Bloom und Belichtung (geglättet)
var _glow_base := -1.0
var _exposure_base := -1.0


func _init(h) -> void:
	host = h


## Sichtfeld wächst mit dem Tempo (Geschwindigkeitsgefühl), beim Turbo noch mehr.
static func fov_target(speed: float, min_speed: float, max_speed: float, turbo: bool) -> float:
	var f := 58.0 + 12.0 * clampf((speed - min_speed) / (max_speed - min_speed), 0.0, 1.0)
	return f + 5.0 if turbo else f


## Kamerawackler auslösen (Aufprall, Landung); a in Metern, der stärkere Stoß gewinnt.
func kick(a: float) -> void:
	shake = maxf(shake, a)


## Fahrtwind: dünne, helle Linien in einem Ring um die Blickrichtung (die Bildmitte mit Auto und Straße bleibt
## frei). Sie fliegen auf die Kamera zu und wirken durch die Perspektive wie Strahlen aus dem Fluchtpunkt.
static func _make_wind() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.amount = 36
	p.lifetime = 0.35
	p.local_coords = true
	p.position = Vector3(0, 0, -28)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	p.emission_ring_axis = Vector3(0, 0, 1)
	p.emission_ring_radius = 11.0
	p.emission_ring_inner_radius = 5.0
	p.emission_ring_height = 6.0
	p.direction = Vector3(0, 0, 1)
	p.spread = 0.0
	p.initial_velocity_min = 70.0
	p.initial_velocity_max = 100.0
	p.gravity = Vector3.ZERO
	var bm := BoxMesh.new()
	bm.size = Vector3(0.025, 0.025, 2.6)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.disable_fog = true
	m.vertex_color_use_as_albedo = true
	m.albedo_color = Color(1, 1, 1, 0.22)
	bm.material = m
	p.mesh = bm
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.3, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	p.color_ramp = g
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


## Alle Tempo- und Crash-Effekte sofort aus (Spielende): sonst bleiben Fahrtwind, Unschärfe und Kameraschwenk
## hinter dem Ergebnisbild stehen, weil update() nach dem Ende nicht mehr läuft.
func stop_effects() -> void:
	if wind != null:
		wind.emitting = false
	if blur != null:
		blur.visible = false
		(blur.material as ShaderMaterial).set_shader_parameter("amount", 0.0)
	_focus_t = 0.0
	_orbit_t = 0.0
	fov_punch = 0.0
	shake = 0.0


## Crash-Kamera nach einem Takedown: der Blick schwenkt kurz zum weggeschleuderten Auto.
func focus_on(n: Node3D) -> void:
	if cockpit_on:
		return
	_focus = n
	_focus_t = FOCUS_TIME


## Eigener Crash: die Kamera schwenkt einmal halb um das Auto.
func orbit(side: float) -> void:
	if cockpit_on:
		return
	_orbit_t = ORBIT_TIME
	_orbit_side = 1.0 if side >= 0.0 else -1.0


## Sichtfeld-Stoß (Boost gezündet): springt sofort auf, federt in gut einer halben Sekunde zurück.
func punch(deg: float) -> void:
	fov_punch = maxf(fov_punch, deg)


## Leichtes Grundrütteln bei hohem Tempo plus abklingende Stöße. Verschiebt nur das Bild (h/v_offset):
## die Blickrichtung bleibt, sonst würde einem schlecht.
func _update_shake(delta: float) -> void:
	shake *= exp(-7.0 * delta)
	_shake_t += delta
	var f := clampf((host.speed - host.MIN_SPEED) / (host.MAX_SPEED - host.MIN_SPEED), 0.0, 1.0)
	var rumble := 0.025 * f * f + (0.04 if host.power.turbo > 0.0 else 0.0)
	var a := shake + rumble
	if cockpit_on:
		a *= 0.4
	cam.h_offset = a * (sin(_shake_t * 41.0) * 0.6 + sin(_shake_t * 67.0 + 1.3) * 0.4)
	cam.v_offset = a * (sin(_shake_t * 53.0 + 0.7) * 0.6 + sin(_shake_t * 29.0 + 2.1) * 0.4)
	# Stöße kippen das Bild zusätzlich kurz (bis gut 1 Grad): das spürt man stärker als reines Verschieben
	cam.rotation.z += shake * 0.05 * sin(_shake_t * 37.0 + 0.4)


## Stärke der Randunschärfe nach Tempo: erst ab gut der Hälfte des Tempos, beim Turbo deutlich.
static func speed_blur(speed: float, min_speed: float, max_speed: float, turbo: bool) -> float:
	var f := clampf((speed - min_speed) / (max_speed - min_speed), 0.0, 1.0)
	var a := smoothstep(0.35, 1.0, f) * 0.7
	return minf(a + (0.45 if turbo else 0.0), 1.0)


const BLUR_SHADER := """
shader_type canvas_item;
uniform sampler2D screen : hint_screen_texture, filter_linear;
uniform float amount = 0.0;   // radiale Tempo-Unschärfe 0..1
uniform float aberr = 0.0;    // Farbsäume am Rand (Turbo) 0..1
void fragment() {
	vec2 c = vec2(0.5, 0.45);   // Fluchtpunkt etwas über der Bildmitte (Horizont)
	vec2 d = SCREEN_UV - c;
	float r = length(d * vec2(1.2, 1.0));
	float edge = smoothstep(0.10 - 0.06 * aberr, 0.58, r);   // Mitte (Auto) bleibt scharf; im Turbo zieht es weiter hinein
	if (edge * (amount + aberr) < 0.001) {
		COLOR = vec4(0.0);
	} else {
		float k = amount * edge * 0.085;
		float ca = aberr * edge * 0.010;
		vec3 col = vec3(0.0);
		for (int i = 0; i < 10; i++) {
			float t = float(i) / 9.0;
			vec2 uv = SCREEN_UV - d * k * t;
			col.r += textureLod(screen, uv - d * ca, 0.0).r;
			col.g += textureLod(screen, uv, 0.0).g;
			col.b += textureLod(screen, uv + d * ca, 0.0).b;
		}
		col /= 10.0;
		col *= 1.0 + 0.10 * aberr * edge;   // Lichter am Rand blühen im Turbo leicht auf
		COLOR = vec4(col, 1.0);
	}
}
"""


## Randunschärfe als eigene Ebene direkt über dem 3D-Bild (unter dem HUD).
func build_blur(level: int) -> void:
	if blur != null:
		blur.get_parent().queue_free()
		blur = null
	if level < 1:
		return
	var layer := CanvasLayer.new()
	layer.layer = -1
	host.add_child(layer)
	blur = ColorRect.new()
	blur.set_anchors_preset(Control.PRESET_FULL_RECT)
	blur.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = BLUR_SHADER
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("amount", 0.0)
	blur.material = m
	blur.visible = false
	layer.add_child(blur)


func build() -> void:
	cam = Camera3D.new()
	cam.position = Vector3(0, CAM_H, CAM_Z)
	cam.fov = 60.0
	cam.near = 0.2
	cam.far = 3000.0 if Gfx.sky3d else 800.0   # Sky3D: Boden bis zum Horizont, sonst scheint dunkler Himmel durch
	host.add_child(cam)
	cam.current = true
	cam.look_at(Vector3(0, LOOK_Y, LOOK_Z))
	wind = _make_wind()
	cam.add_child(wind)


func wanted() -> bool:
	return Gfx.cockpit and not host.in_menu and not host.game_over and host.boom_t < 0.0 and not host.debug.viewing()


## Schaltet bei Bedarf zwischen Cockpit und Verfolgerkamera um: das eigene Auto wird für die Kamera
## unsichtbar (Ebene 2, wirft aber weiter Schatten), dafür erscheint der Fahrerraum vor der Linse.
func apply_view() -> void:
	var want := wanted()
	if want == cockpit_on:
		return
	cockpit_on = want
	if cockpit_node == null:
		_make_cockpit()
	cockpit_node.visible = want
	host.hud.set_cockpit(want)
	host.weather.set_cockpit(want)
	_focus_t = 0.0
	_orbit_t = 0.0
	cam.cull_mask = 1048573 if want else 1048575
	cam.near = 0.05 if want else 0.2
	_set_layers(host.player, 2 if want else 1)
	if not want:
		cam.position = Vector3(host.player.position.x * CAM_FOLLOW, CAM_H, CAM_Z)
		cam.rotation.z = 0.0


func _set_layers(n: Node, l: int) -> void:
	for c in n.get_children():
		if c is GeometryInstance3D:
			(c as GeometryInstance3D).layers = l
		_set_layers(c, l)


func _make_cockpit() -> void:
	cockpit_node = Cockpit.new()
	cam.add_child(cockpit_node)
	cockpit_node.build(Color(0.62, 0.07, 0.06))   # Lackfarbe des Spielerautos


## Kamera nachführen (jeden Frame nach der Lenkung).
func update(delta: float) -> void:
	if cockpit_on:
		_update_cockpit(delta)
	else:
		_update_chase(delta)
	_base_fov = lerpf(_base_fov, fov_target(host.speed, host.MIN_SPEED, host.MAX_SPEED, host.power.turbo > 0.0), 4.0 * delta)
	fov_punch *= exp(-5.0 * delta)
	cam.fov = _base_fov + fov_punch
	_update_shake(delta)
	if wind != null:
		var f := clampf((host.speed - host.MIN_SPEED) / (host.MAX_SPEED - host.MIN_SPEED), 0.0, 1.0)
		wind.emitting = (f > 0.75 or host.power.turbo > 0.0) and not cockpit_on and not host.in_menu and not host.game_over
	if blur != null:
		var amt := speed_blur(host.speed, host.MIN_SPEED, host.MAX_SPEED, host.power.turbo > 0.0)
		if cockpit_on or host.in_menu or host.game_over:
			amt = 0.0
		var bm := blur.material as ShaderMaterial
		bm.set_shader_parameter("amount", lerpf(float(bm.get_shader_parameter("amount")), amt, 1.0 - exp(-4.0 * delta)))
		var ab := 0.0 if (cockpit_on or host.in_menu or host.game_over) else (1.0 if host.power.turbo > 0.0 else 0.0)
		_aberr = lerpf(_aberr, maxf(ab, float(host.boost_flash)), 1.0 - exp(-6.0 * delta))
		bm.set_shader_parameter("aberr", _aberr)
		blur.visible = float(bm.get_shader_parameter("amount")) + _aberr > 0.002
	_update_boost_light(delta)
	if cockpit_on:
		cockpit_node.update_view(cam.fov, host.get_viewport().get_visible_rect().size)


func _update_chase(delta: float) -> void:
	var player: Node3D = host.player
	var course = host.course
	# Gas: Kamera fällt etwas zurück (das Auto zieht davon), Turbo noch mehr; Bremse: Kamera rückt heran und nickt
	var want := 0.0
	if host.power.turbo > 0.0:
		want = 0.5
	elif host.throttle > 0.0:
		want = 0.7 * clampf((host.speed - host.MIN_SPEED) / (host.MAX_SPEED - host.MIN_SPEED) + 0.3, 0.0, 1.0)
	elif host.throttle < 0.0:
		want = -0.8
	_pull = lerpf(_pull, want, 1.0 - exp(-2.5 * delta))
	cam.position.x = lerpf(cam.position.x, player.position.x * CAM_FOLLOW, 5.0 * delta)
	cam.position.y = lerpf(cam.position.y, CAM_H + host.flight.height * 0.8 - minf(_pull, 0.0) * 0.15, 6.0 * delta)
	cam.position.z = CAM_Z + _pull * 1.1
	var dip := minf(_pull, 0.0) * 0.4   # Bremsen: Blick etwas nach unten
	var look := Vector3(player.position.x * 0.5 + course.bend_at(30.0) * 0.5, LOOK_Y + dip + course.rise_at(18.0) * 0.6 + host.flight.height * 0.85, LOOK_Z)
	var real_dt := delta / maxf(Engine.time_scale, 0.05)
	if _orbit_t > 0.0:   # eigener Crash: Kamera fährt im Halbkreis seitlich um das Auto
		_orbit_t = maxf(0.0, _orbit_t - real_dt)
		var k := 1.0 - _orbit_t / ORBIT_TIME
		var w := sin(k * PI)   # hin und zurück
		var ang := _orbit_side * w * 1.25
		var r := CAM_Z * (1.0 - 0.25 * w)
		cam.position = player.position + Vector3(sin(ang) * r, CAM_H * (1.0 - 0.35 * w), cos(ang) * r)
		# nicht durch Leitplanke, Gehweg oder Häuser: seitlich höchstens bis knapp über den Fahrbahnrand
		cam.position.x = clampf(cam.position.x, -host.ROAD_HALF - 1.0, host.ROAD_HALF + 1.0)
		look = look.lerp(player.position + Vector3(0, 0.8, 0), w)
	elif _focus_t > 0.0 and is_instance_valid(_focus) and _focus.is_inside_tree():
		_focus_t = maxf(0.0, _focus_t - real_dt)
		var w2 := sin((1.0 - _focus_t / FOCUS_TIME) * PI) * 0.3   # nur ein Seitenblick: das eigene Auto bleibt im Bild
		look = look.lerp(_focus.position + Vector3(0, 0.6, 0), w2)
	cam.look_at(look)
	cam.rotation.x += atan(course.grade_at(0.0)) * 0.8   # Kamera kippt mit dem Hang: der Horizont wandert


## Fahrerkamera: bewusst träge. Das Auto schwenkt beim Lenken stark ein; würde die Kamera das 1:1 mitmachen
## (Gieren, Rollen, seitliches Springen), wird einem schlecht. Deshalb: Blick zum Großteil geradeaus entlang der
## Straße, Gier nur zu 40 %, kaum Rollen, alles tiefpassgefiltert.
func _update_cockpit(dt: float) -> void:
	var player: Node3D = host.player
	var course = host.course
	var k := 1.0 - exp(-3.0 * dt)
	if absf(_x - player.position.x) > 3.0:
		_x = player.position.x
	_x = lerpf(_x, player.position.x, 1.0 - exp(-4.5 * dt))
	var eye := Vector3(_x - Cockpit.DRIVER_OFFSET, player.position.y + 1.42, 0.1)
	cam.position = eye
	var dx: float = -sin(player.rotation.y) * 30.0 * 0.25 + course.bend_at(26.0) * 0.6
	var dy: float = course.rise_at(26.0) * 0.6 - 0.2
	_dx = lerpf(_dx, dx, k)
	_dy = lerpf(_dy, dy, k)
	cam.look_at(eye + Vector3(_dx, _dy, -30.0))
	_pitch = lerpf(_pitch, atan(course.grade_at(0.0)) * 0.8, k)
	cam.rotation.x += _pitch
	_roll = lerpf(_roll, player.rotation.z * 0.2, k)
	cam.rotation.z = _roll
	var dim: bool = Gfx.night or Gfx.rain or host.world.feature_at(host.distance) == 1
	cockpit_node.update_state(host.cur_speed * 1.6, host.MAX_SPEED * 1.6, host.steer.yaw / maxf(host.MAX_YAW, 0.01), dim, host.throttle < 0, host.power.turbo > 0)


## Turbo: Bloom und Belichtung ziehen kurz an, Lichter blühen auf (wie bei Burnout).
func _update_boost_light(delta: float) -> void:
	var env: Environment = host.get_world_3d().environment if host.get_world_3d() != null else null
	if env == null:
		return
	if _glow_base < 0.0:
		_glow_base = env.glow_intensity
		_exposure_base = env.tonemap_exposure
	var want := 0.0 if (host.in_menu or host.game_over) else (1.0 if host.power.turbo > 0.0 else 0.0)
	want = maxf(want, float(host.boost_flash))
	_boost_k = lerpf(_boost_k, want, 1.0 - exp(-5.0 * delta))
	if _boost_k < 0.002 and is_equal_approx(env.glow_intensity, _glow_base):
		return
	env.glow_intensity = _glow_base + 0.45 * _boost_k
	env.tonemap_exposure = _exposure_base * (1.0 + 0.08 * _boost_k)
