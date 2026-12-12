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


func _init(h) -> void:
	host = h


## Sichtfeld wächst mit dem Tempo (Geschwindigkeitsgefühl), beim Turbo noch mehr.
static func fov_target(speed: float, min_speed: float, max_speed: float, turbo: bool) -> float:
	var f := 68.0 + 14.0 * clampf((speed - min_speed) / (max_speed - min_speed), 0.0, 1.0)
	return f + 14.0 if turbo else f


func build() -> void:
	cam = Camera3D.new()
	cam.position = Vector3(0, 4.6, 10.6)
	cam.fov = 70.0
	cam.near = 0.2
	cam.far = 3000.0 if Gfx.sky3d else 800.0   # Sky3D: Boden bis zum Horizont, sonst scheint dunkler Himmel durch
	host.add_child(cam)
	cam.current = true
	cam.look_at(Vector3(0, 1.2, -10))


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
	cam.cull_mask = 1048573 if want else 1048575
	cam.near = 0.05 if want else 0.2
	_set_layers(host.player, 2 if want else 1)
	if not want:
		cam.position = Vector3(host.player.position.x * 0.6, 4.6, 10.6)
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
	cam.fov = lerpf(cam.fov, fov_target(host.speed, host.MIN_SPEED, host.MAX_SPEED, host.power.turbo > 0.0), 4.0 * delta)
	if cockpit_on:
		cockpit_node.update_view(cam.fov, host.get_viewport().get_visible_rect().size)


func _update_chase(delta: float) -> void:
	var player: Node3D = host.player
	var course = host.course
	cam.position.x = lerpf(cam.position.x, player.position.x * 0.6, 6.0 * delta)
	cam.position.y = lerpf(cam.position.y, 4.6 + host.flight.height * 0.5, 6.0 * delta)
	cam.look_at(Vector3(player.position.x * 0.8 + course.bend_at(20.0) * 0.5, 1.2 + course.rise_at(12.0) * 0.6 + host.flight.height * 0.5, -10.0))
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
