extends Node3D
## Einhand Racer – 3D von hinten.
## Alles wird im Code aufgebaut, damit das Projekt aus nur einer Szene besteht.
## Steuerung (eine Hand): ← → / A D, oder Maus gedrückt halten und ziehen (später: Touch).

# ---------------------------------------------------------------- Einstellungen
const ROAD_HALF := 7.5        # halbe Fahrbahnbreite
const CAR_W := 2.6            # Kollisionsbreite (Autos sind 1,45-fach skaliert, siehe Gfx.CAR_SCALE)
const CAR_L := 5.2
const SPAWN_Z := -200.0
var BASE_SPEED := 50.0
var MAX_SPEED := 105.0
var MIN_SPEED := 15.0
var ACCEL := 30.0           # Beschleunigung mit Gas
var BRAKE := 60.0           # Verzögerung mit Bremse
var COAST := 6.0            # Ausrollen ohne Gas
var MAX_HEALTH := 3
const LANES := [-5.0, 0.0, 5.0]   # Spurmitten (ROAD_HALF / 1,5 Abstand)

var TURBO_TIME := 4.0
var SHIELD_TIME := 8.0

const SEG_LEN := 8.0          # Länge eines Straßenstücks
const SEG_COUNT := 32         # 32 * 8 = 256 Einheiten Sichtweite
const BEND_STEP := 2.5        # Abtastschritt der Kurven-Vorausberechnung
const BEND_N := 100
var CURVE_AMP := 0.0040     # Kurvenstärke (größer = engere Kurven)
var PUSH_FACTOR := 35.0     # Fliehkraft: drückt das Auto in Kurven nach außen
var MAX_YAW := 0.45         # maximaler Lenkeinschlag (Bogenmaß)
var YAW_RATE := 3.5         # wie schnell das Auto ein- und ausschlägt
var HILL_AMP := 12.0        # Höhe der Hügel (größer = steilere Berge)
var FLIP_RATE := 8.0        # max. Drehgeschwindigkeit beim Salto (rad/s)
var FLIP_TOLERANCE := 1.0   # so schief (rad, ca. 57°) darf man noch auf den Rädern landen
var ROLLOVER_SPEED := 75.0   # ab diesem Tempo (ca. 120 km/h) überschlägt man sich beim Auffahren
const SAVE_PATH := "user://einhand_racer.cfg"
var COMBO_TIME := 5.0       # so lange bleibt ein Kombo bestehen
var LEVEL_LEN := 1500.0     # Länge eines Abschnitts
var BOOM_TIME := 1.8        # so lange läuft die Explosion, bevor Game Over erscheint
var CRASH_TIME := 0.9       # Dauer des Überschlags nach misslungener Landung
var GRAVITY := 24.0         # Schwerkraft bei Sprüngen
var RAMP_LEN := 6.0         # Rampe: Länge
var RAMP_H := 1.6           # Rampe: Höhe am Ende
var RAMP_HALF_W := 2.3      # Rampe: halbe Breite

const Cfg := preload("res://cfg.gd")
const ConfigUI := preload("res://config_ui.gd")
const Gfx := preload("res://gfx.gd")
const Sfx := preload("res://audio.gd")
const ArcadeHud := preload("res://hud.gd")
const GameOverUI := preload("res://gameover_ui.gd")
const IntroUI := preload("res://intro_ui.gd")
const Tracks := preload("res://tracks.gd")
const TrackMenu := preload("res://track_menu.gd")

enum GoodieType { TURBO, SHIELD, REPAIR, STAR, DOUBLE, BOMB, MAGNET, SLOWMO, SPRING, GHOST, TIME }


class Enemy:
	var node: Node3D
	var x := 0.0
	var z := 0.0
	var speed := 0.0
	var want := 0.0       # Wunschtempo dieses Autos
	var flung := false
	var vx := 0.0
	var spin := 0.0
	var near_done := false   # Beinahe-Treffer schon gewertet
	var hunter := false      # Jäger: kommt von hinten und rammt dich seitlich
	var phase := 0           # 0 = Anfahrt, 1 = Angriff, 2 = vorbei
	var side := 1.0          # auf welcher Seite des Spielers er auftaucht
	var attack_t := 0.0
	var blink_t := 0.0
	var bar_mat: StandardMaterial3D = null
	var bar_mat2: StandardMaterial3D = null


class Goodie:
	var node: Node3D
	var x := 0.0
	var z := 0.0
	var type := 0
	var t := 0.0


class Ramp:
	var node: Node3D
	var x := 0.0
	var z := 0.0
	var used := false


# ---------------------------------------------------------------- Zustand
var rng := RandomNumberGenerator.new()
var player: Node3D
var cam: Camera3D
var shield_mesh: MeshInstance3D
var hud: Label
var hud_panel: PanelContainer
var over_ui: Control   # Arcade-Anzeige für Spielende und Pause
var arcade_hud: Control
var vignette: ColorRect
var clouds: Array = []
var rain_fx: CPUParticles3D
var rain_p: AudioStreamPlayer
var thunder_in := -1.0
var flash_rect: ColorRect
var flash_a := 0.0
var flash_timer := 7.0
var flash_second := -1.0
var dust_trail: CPUParticles3D
var wind_dust: CPUParticles3D
var flames: Array = []
var turbo_fx := 0.0
var sfx: Dictionary = {}
var sfx_pool: Array = []
var sfx_i := 0
var eng_lo: AudioStreamPlayer
var eng_hi: AudioStreamPlayer
var wind_p: AudioStreamPlayer
var skid_p: AudioStreamPlayer
var turbo_p: AudioStreamPlayer
var music_p: AudioStreamPlayer
var eng_db := 0.0
var cfg_ui: CanvasLayer = null
var skid_vol := 0.0
var turbo_vol := 0.0
var msg: Label

var segments: Array[Node3D] = []
var grass: Array[Node3D] = []
var scenery: Array[Node3D] = []
var bend := PackedFloat32Array()     # seitlicher Versatz der Straße in Abstand i * BEND_STEP
var slopes := PackedFloat32Array()   # Steigung (Richtung) der Straße dort
var rise := PackedFloat32Array()     # Höhe der Straße relativ zum Auto in Abstand i * BEND_STEP
var grade := PackedFloat32Array()    # Neigung (bergauf/bergab) dort
var enemies: Array = []
var goodies: Array = []
var ramps: Array = []
var enemy_colors: Array[Color] = [
	Color(0.62, 0.63, 0.66), Color(0.06, 0.06, 0.07), Color(0.85, 0.85, 0.86),
	Color(0.08, 0.12, 0.25), Color(0.25, 0.26, 0.28), Color(0.35, 0.07, 0.09),
	Color(0.14, 0.22, 0.16), Color(0.60, 0.52, 0.38),
]

var speed := 50.0
var cur_speed := 50.0
var distance := 0.0
var bonus := 0
var score := 0
var health := 3
var game_over := false
var over_t := 0.0
var boom_t := -1.0       # >= 0: Auto explodiert gerade (danach Game Over)
var boom_fire: Array = []
var boom_debris: Array = []
var boom_light: OmniLight3D
var bomb_fx: Array = []
var bomb_t := -1.0
var boom_flash: ColorRect
var intro_t := 7.0   # so lange bleiben LOS! und der Steuerungshinweis (Sekunden)
var intro_age := 0.0
var intro_ui: Control
var cockpit_on := false          # Ansicht aus dem Fahrerraum gerade aktiv
var cockpit_node: Node3D         # Armaturenbrett, Haube, Holme, Lenkrad (hängt an der Kamera)
var cockpit_wheel: Node3D        # dreht sich mit der Lenkung
var intro_seen := [false, false, false]   # links, rechts, Gas schon einmal gedrückt?
var intro_gone_t := -1.0                 # läuft, sobald alle drei benutzt wurden: Hinweis blendet aus

# Strecken-Modus (vordefinierte Strecke mit Checkpoints, Zeitlimit und Ziel); trk = {} heißt Endlos
var trk: Dictionary = {}
var trk_starts := PackedFloat32Array()
var trk_len := 0.0
var in_menu := false
var track_menu: Control
var time_left := 0.0
var run_time := 0.0
var gates: Array = []
var cp_marks := PackedFloat32Array()
var cp_done := 0
var finishing := false
var finish_t := 0.0
var end_kind := ""         # "", "time", "finish"
var time_pop := 0.0
var time_pop_val := 0.0
var last_tick := -1
var combo_y0 := 14.0
var cheated := false         # Debug-Sprung benutzt: Ergebnis wird nicht gespeichert

# Motivation: Kombo, Rekord, Abschnitte, Jäger
var best := 0
var combo := 0
var combo_t := 0.0
var kills := 0
var level := 1
var hunter_t := 16.0
var new_record_shown := false
var photo_mode := false
var show_items: Array = []   # Test: einzelne Landschaftsobjekte zum Anschauen
var show_idx := 0
var show_a := 0.0
var photo_a := 0.0
var slide_x := 0.0      # Schleudern: zusätzliche seitliche Geschwindigkeit (m/s)
var steer_in := 0.0     # geglätteter Lenkeingang -1..1 (Tasten/Stick)
var lateral_v := 0.0     # seitliche Geschwindigkeit durch eigenes Lenken
var hit_kick := 0.0      # seitlicher Stoß durch einen Rammer
var banner: Label
var banner_t := 0.0
var combo_label: Label
var combo_bar: ColorRect

var invuln := 0.0
var turbo_t := 0.0
var shield_t := 0.0
var double_t := 0.0     # Doppelte Punkte
var magnet_t := 0.0     # Magnet zieht Goodies an
var slow_t := 0.0       # Zeitlupe (in echten Sekunden)
var ghost_t := 0.0      # Geist: fährt durch Autos hindurch
var ghost_look := false

var spawn_enemy_t := 0.5
var spawn_goodie_t := 3.0
var spawn_ramp_t := 6.0

var in_air := false
var air_y := 0.0         # Höhe des Autos über der Straße
var air_vy := 0.0
var flip_ang := 0.0      # Drehung um die Querachse in der Luft (+ = rückwärts, - = vorwärts)
var flip_vel := 0.0
var crash_t := 0.0       # >0: Auto überschlägt sich gerade nach schlechter Landung
var crash_start := 0.0
var trick_msg := ""
var trick_t := 0.0
var air_t := 0.0
var ground_y := 0.0      # Höhe der Rampe unter dem Auto (0 = normale Straße)
var ramp_pitch := 0.0

var yaw := 0.0
var pointer_down := false
var pointer_x := 0.0
var pointer_y := 0.0
var throttle := 0.0     # +1 Gas, -1 Bremse, 0 Ausrollen


# ---------------------------------------------------------------- Aufbau
## Staub in der Wüste: Wolke hinter den Rädern und feiner Sand, der quer über die Straße weht.
func _dust_material() -> StandardMaterial3D:
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	var nz := FastNoiseLite.new()
	nz.seed = 21
	nz.frequency = 0.08
	for y in 64:
		for x in 64:
			var d := Vector2(float(x) - 31.5, float(y) - 31.5).length() / 32.0
			var a := clampf(1.0 - d, 0.0, 1.0)
			a = a * a * (3.0 - 2.0 * a)
			a *= clampf(0.5 + 0.8 * (nz.get_noise_2d(float(x), float(y)) * 0.5 + 0.5), 0.0, 1.0)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a))
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	m.no_depth_test = false
	return m


func _dust_particles(amount: int, life: float, c0: Color, c1: Color, s0: float, s1: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.local_coords = false
	p.direction = Vector3(0, 0, 1)
	p.angle_min = -180.0
	p.angle_max = 180.0
	p.scale_amount_min = s0
	p.scale_amount_max = s1
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var g := Gradient.new()
	g.set_color(0, c0)
	g.set_color(1, c1)
	p.color_ramp = g
	var qm := QuadMesh.new()
	qm.size = Vector2(1.0, 1.0)
	p.mesh = qm
	p.material_override = _dust_material()
	add_child(p)
	return p


func _build_dust() -> void:
	var snowy := Gfx.biome == 2
	var tc := Color(0.95, 0.97, 1.0) if snowy else Color(0.86, 0.68, 0.46)
	var wc := Color(0.97, 0.98, 1.0) if snowy else Color(0.92, 0.76, 0.54)
	if Gfx.rain and not snowy:   # Gischt statt Staub
		tc = Color(0.72, 0.76, 0.84)
		wc = tc
	if Gfx.night:   # im Mondlicht: Staub und Flocken dunkler und bläulich
		tc = tc * Color(0.38, 0.45, 0.68)
		wc = wc * Color(0.50, 0.58, 0.80)
	dust_trail = _dust_particles(maxi(int(46 * Cfg.f("particle_density")), 8), 1.1, Color(tc.r, tc.g, tc.b, 0.55), Color(tc.r, tc.g, tc.b, 0.0), 1.6, 3.4)
	dust_trail.spread = 22.0
	dust_trail.gravity = Vector3(0, 0.8, 0)
	dust_trail.emitting = false
	# Wüste: feiner Sand, der quer weht. Schnee: Flocken, die langsam fallen.
	wind_dust = _dust_particles(maxi(int((260 if snowy else 70) * Cfg.f("particle_density")), 10), 2.4 if snowy else 1.7, Color(wc.r, wc.g, wc.b, 0.0), Color(wc.r, wc.g, wc.b, 0.0), 0.10 if snowy else 0.5, 0.22 if snowy else 1.3)
	var gr := Gradient.new()
	gr.set_color(0, Color(wc.r, wc.g, wc.b, 0.0))
	gr.add_point(0.25, Color(wc.r, wc.g, wc.b, 0.85 if snowy else 0.30))
	gr.set_color(1, Color(wc.r, wc.g, wc.b, 0.0))
	wind_dust.color_ramp = gr
	wind_dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	wind_dust.emission_box_extents = Vector3(30.0, 5.0 if snowy else 1.6, 55.0)
	wind_dust.position = Vector3(0.0, 5.0 if snowy else 1.8, -30.0)
	wind_dust.direction = Vector3(0.25 if snowy else 0.4, 0.0, 1.0)
	wind_dust.spread = 12.0
	wind_dust.gravity = Vector3(0.0, -1.6, 0.0) if snowy else Vector3.ZERO
	wind_dust.emitting = not (Gfx.rain and not snowy)   # bei Regen weht kein Sand


func _build_rain() -> void:
	rain_fx = CPUParticles3D.new()
	rain_fx.amount = maxi(int(1500 * Cfg.f("particle_density")), 200)
	rain_fx.lifetime = 0.65
	rain_fx.preprocess = 0.65
	rain_fx.local_coords = false
	rain_fx.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	rain_fx.emission_box_extents = Vector3(24.0, 0.5, 42.0)
	rain_fx.position = Vector3(0.0, 14.0, -28.0)
	rain_fx.direction = Vector3(0.0, -1.0, 0.5).normalized()
	rain_fx.spread = 1.5
	rain_fx.gravity = Vector3.ZERO
	rain_fx.initial_velocity_min = 30.0
	rain_fx.initial_velocity_max = 36.0
	rain_fx.particle_flag_align_y = true
	rain_fx.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var bm := BoxMesh.new()
	bm.size = Vector3(0.02, 1.0, 0.02)
	rain_fx.mesh = bm
	var rm := StandardMaterial3D.new()
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rm.albedo_color = Color(0.62, 0.70, 0.92, 0.42) if Gfx.night else Color(0.80, 0.86, 0.96, 0.50)
	rain_fx.material_override = rm
	add_child(rain_fx)
	rain_fx.emitting = true


## Regenstriche folgen dem Tempo (die Welt läuft auf uns zu); gelegentlich ein Blitz.
func update_rain(delta: float) -> void:
	if rain_fx != null:
		var v := Vector3(0.0, -26.0, cur_speed * 0.95)
		rain_fx.direction = v.normalized()
		rain_fx.initial_velocity_min = v.length() * 0.95
		rain_fx.initial_velocity_max = v.length() * 1.05
	if flash_rect == null:
		return
	flash_timer -= delta
	if flash_timer <= 0.0:
		flash_a = 0.5
		flash_second = 0.16 if rng.randf() < 0.5 else -1.0
		flash_timer = rng.randf_range(8.0, 20.0)
		thunder_in = rng.randf_range(0.4, 1.8)   # Donner kommt nach dem Blitz
	if flash_second >= 0.0:
		flash_second -= delta
		if flash_second < 0.0:
			flash_a = 0.4
			flash_second = -1.0
	if thunder_in >= 0.0:
		thunder_in -= delta
		if thunder_in < 0.0:
			play_sfx("thunder", -3.0, rng.randf_range(0.85, 1.1))
			thunder_in = -1.0
	flash_a = maxf(0.0, flash_a - delta * 2.6)
	flash_rect.color = Color(0.85, 0.90, 1.0, flash_a)


func update_dust() -> void:
	if dust_trail == null:
		return
	var grounded := air_y < 0.25 and speed > 14.0 and not game_over
	dust_trail.emitting = grounded
	dust_trail.position = Vector3(player.position.x, 0.25, player.position.z + 2.3)
	var v := cur_speed * 0.45
	dust_trail.initial_velocity_min = v * 0.7
	dust_trail.initial_velocity_max = v * 1.1
	var w := cur_speed * 0.9
	wind_dust.initial_velocity_min = w
	wind_dust.initial_velocity_max = w * 1.15


## Neustart mit der nächsten Variante: je Umgebung Tag → Nacht → Regen → Regen + Nacht, dann die nächste (Wüste, Schnee, Stadt, Alpen, Wald).
func restart_run() -> void:
	if trk.is_empty():
		var md := (1 if Gfx.night else 0) + (2 if Gfx.rain else 0)   # Tag, Nacht, Regen, Regen + Nacht
		if md < 3:
			md += 1
		else:
			md = 0
			Gfx.biome = (Gfx.biome + 1) % 5
		Gfx.night = md % 2 == 1
		Gfx.rain = md >= 2
	get_tree().reload_current_scene()


## Spiel-Parameter aus den Einstellungen (cfg.gd) übernehmen. Läuft bei jedem Szenenstart.
func _load_cfg() -> void:
	BASE_SPEED = Cfg.f("base_speed")
	MIN_SPEED = Cfg.f("min_speed")
	MAX_SPEED = maxf(Cfg.f("max_speed"), MIN_SPEED + 5.0)
	ACCEL = Cfg.f("accel")
	BRAKE = Cfg.f("brake")
	COAST = Cfg.f("coast")
	MAX_YAW = Cfg.f("max_yaw")
	YAW_RATE = Cfg.f("yaw_rate")
	CURVE_AMP = Cfg.f("curve_amp")
	PUSH_FACTOR = Cfg.f("push_factor")
	HILL_AMP = Cfg.f("hill_amp")
	LEVEL_LEN = Cfg.f("level_len")
	SIGN_CHANCE = Cfg.f("sign_chance")
	GRAVITY = Cfg.f("gravity")
	FLIP_RATE = Cfg.f("flip_rate")
	FLIP_TOLERANCE = Cfg.f("flip_tolerance")
	ROLLOVER_SPEED = Cfg.f("rollover_speed")
	RAMP_LEN = Cfg.f("ramp_len")
	RAMP_H = Cfg.f("ramp_h")
	RAMP_HALF_W = Cfg.f("ramp_half_w")
	MAX_HEALTH = Cfg.i("max_health")
	TURBO_TIME = Cfg.f("turbo_time")
	SHIELD_TIME = Cfg.f("shield_time")
	COMBO_TIME = Cfg.f("combo_time")
	BOOM_TIME = Cfg.f("boom_time")
	CRASH_TIME = Cfg.f("crash_time")
	speed = BASE_SPEED
	cur_speed = BASE_SPEED
	health = MAX_HEALTH
	hunter_t = Cfg.f("hunter_first")
	AudioServer.set_bus_volume_db(0, Cfg.f("master_db"))


## Grafikqualität (Taste Q oder Einstellungen): Kantenglättung, 3D-Auflösung, Bewuchsdichte;
## Berge und Schatten stellt Gfx ein.
func _apply_quality() -> void:
	var vp := get_viewport()
	var m := Cfg.i("msaa")
	vp.msaa_3d = Viewport.MSAA_4X if m >= 4 else (Viewport.MSAA_2X if m >= 2 else Viewport.MSAA_DISABLED)
	var sc := Cfg.f("render_scale")
	vp.scaling_3d_scale = sc
	if sc < 0.999 and Cfg.b("fsr"):
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR
	else:
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR


## Bewuchsdichte: ein Teil der Pflanzen wird weggelassen, wenn die Dichte unter 1 liegt.
func _skip_plant(kind: String) -> bool:
	var dens := Cfg.f("plant_density")
	if dens >= 0.999:
		return false
	if not (kind in ["pine", "leaf", "birch", "spine", "bush", "fern"]):
		return false
	return rng.randf() > dens


## Gewählte Strecke übernehmen (Tracks.current); bestimmt auch die Umgebung.
func _setup_track() -> void:
	trk = {}
	if Tracks.current >= 0 and Tracks.current < Tracks.LIST.size():
		trk = Tracks.LIST[Tracks.current]
		trk_starts = Tracks.starts_of(trk["sections"])
		trk_len = trk_starts[trk_starts.size() - 1]
		Gfx.biome = int(trk["biome"])
		Gfx.night = bool(trk.get("night", false))
		Gfx.rain = bool(trk.get("rain", false))
		time_left = float(trk["start_time"]) * Cfg.f("time_factor")
		combo_y0 = 112.0
	in_menu = Tracks.menu_pending


## Checkpoint- und Zielbögen entlang der Strecke aufstellen.
func _build_gates() -> void:
	gates.clear()
	cp_marks = PackedFloat32Array()
	if trk.is_empty():
		return
	var cps := Tracks.checkpoints(trk, trk_len)
	for i in cps.size():
		var n: Node3D = Gfx.build_gate(false, ROAD_HALF, "CHECKPOINT %d" % (i + 1))
		n.visible = false
		add_child(n)
		gates.append({"s": cps[i], "kind": "cp", "node": n, "done": false})
		cp_marks.append(cps[i] / trk_len)
	var fin: Node3D = Gfx.build_gate(true, ROAD_HALF, "ZIEL")
	fin.visible = false
	add_child(fin)
	gates.append({"s": trk_len, "kind": "finish", "node": fin, "done": false})


## Bögen mit der Straße mitbewegen; Checkpoint und Ziel lösen beim Durchfahren aus.
func update_gates() -> void:
	for g in gates:
		var d: float = float(g["s"]) - distance
		var n: Node3D = g["node"]
		n.visible = d < 245.0 and d > -30.0
		if n.visible:
			n.position = Vector3(bend_at(d), rise_at(d), -d)
			n.rotation = Vector3(atan(grade_at(d)), -atan(slope_at(d)), 0.0)
		if not g["done"] and d <= 0.0:
			g["done"] = true
			if g["kind"] == "cp":
				_checkpoint()
			else:
				_finish()


func _checkpoint() -> void:
	cp_done += 1
	var b := float(trk["cp_bonus"]) * Cfg.f("time_factor") * maxf(0.5, 1.0 - 0.03 * float(cp_done - 1))   # spätere Etappen: weniger Zeit
	time_left += b
	time_pop = 2.0
	time_pop_val = b
	level = cp_done + 1
	award(100 * cp_done)
	show_banner("CHECKPOINT %d   +%d s" % [cp_done, int(round(b))])
	play_sfx("salto", -2.0)
	play_sfx("repair", -4.0, 1.4)


func _finish() -> void:
	finishing = true
	finish_t = 0.0
	show_banner("ZIEL!")
	play_sfx("salto", 0.0)
	var cols := [Color(3.0, 1.0, 0.4, 1.0), Color(0.6, 2.0, 3.0, 1.0), Color(3.0, 3.0, 0.6, 1.0), Color(2.5, 0.6, 2.5, 1.0)]
	for k in 7:   # Feuerwerk über dem Ziel
		var p := Vector3(bend_at(45.0) + rng.randf_range(-14.0, 14.0), rng.randf_range(7.0, 15.0) + rise_at(45.0), -rng.randf_range(35.0, 70.0))
		var c: Color = cols[k % 4]
		make_burst(p, 90, 1.7, Vector2(6.0, 16.0), 180.0, Vector3(0, -6.0, 0), Vector2(0.3, 0.7), c, Color(c.r, c.g, c.b, 0.0), true, true)


func _ready() -> void:
	rng.randomize()
	Engine.time_scale = 1.0   # falls ein Neustart in der Zeitlupe passiert
	_load_cfg()
	_setup_track()
	_apply_quality()
	bend.resize(BEND_N)
	slopes.resize(BEND_N)
	rise.resize(BEND_N)
	grade.resize(BEND_N)
	_build_environment()
	_build_road()
	_build_scenery()
	_build_player()
	_build_camera()
	_build_hud()
	load_best()
	if not trk.is_empty():
		best = int(Tracks.load_result(trk["id"])["score"])
	_build_gates()
	_build_audio()
	if Gfx.biome == 1 or Gfx.biome == 2 or Gfx.rain:
		_build_dust()
	if Gfx.rain:
		_build_rain()
	# Explosionslicht gibt es von Anfang an (aus). Würde es erst bei der Explosion erzeugt, müssten alle
	# Materialien neu übersetzt werden: das Bild ruckelt kurz und der Ton stockt.
	boom_light = OmniLight3D.new()
	boom_light.light_color = Color(1.0, 0.6, 0.2)
	boom_light.omni_range = 25.0
	boom_light.light_energy = 0.0
	boom_light.position = Vector3(0.0, -50.0, 0.0)
	add_child(boom_light)


func make_box(size: Vector3, color: Color, pos: Vector3 = Vector3.ZERO, glow: bool = false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	if glow:
		mat.emission_enabled = true
		mat.emission = color
	mi.material_override = mat
	mi.position = pos
	return mi


func _build_environment() -> void:
	Gfx.build_sky_and_light(self)
	clouds = Gfx.build_backdrop(self, rng)


func _build_road() -> void:
	# Tiefe Grundfläche, damit man in Senken nicht ins Leere schaut.
	add_child(make_box(Vector3(900.0, 0.1, 900.0), (Color(0.40, 0.46, 0.60) if Gfx.night else Color(0.85, 0.88, 0.93)) if Gfx.biome == 2 else ((Color(0.06, 0.07, 0.12) if Gfx.night else Color(0.40, 0.41, 0.44)) if Gfx.biome == 3 else ((Color(0.05, 0.08, 0.10) if Gfx.night else Color(0.25, 0.38, 0.14)) if Gfx.biome == 4 else (Color(0.05, 0.08, 0.12) if Gfx.night else Color(0.15, 0.21, 0.11)))), Vector3(0, -40.0, -150)))
	# Die Straße besteht aus Stücken, die einzeln Kurven und Hügeln folgen.
	for i in SEG_COUNT:
		var z := 16.0 - i * SEG_LEN
		var gnode := Gfx.make_ground_piece(SEG_LEN, i)
		gnode.position = Vector3(0, 0, z)
		add_child(gnode)
		grass.append(gnode)

		var seg := Gfx.make_road_piece(SEG_LEN, ROAD_HALF, i)
		seg.position = Vector3(0, 0, z)
		add_child(seg)
		segments.append(seg)


func _build_desert_scenery() -> void:
	# Wüste: lockere Gruppen aus Kakteen, Dornbüschen und roten Felsen, weit hinten Tafelberge.
	for side in [-1.0, 1.0]:
		var sd: float = side
		var z := -rng.randf_range(2.0, 10.0)
		while z > -190.0:
			var roll := rng.randf()
			var kinds: Array = []
			var count := 0
			var radius := 6.0
			if roll < 0.38:
				kinds = ["cactus", "cactus", "cactus", "drybush", "drock"]
				count = rng.randi_range(3, 6)
				radius = rng.randf_range(5.0, 9.0)
			elif roll < 0.62:
				kinds = ["drybush", "drybush", "drock", "deadtree"]
				count = rng.randi_range(4, 7)
				radius = rng.randf_range(5.0, 8.0)
			elif roll < 0.80:
				kinds = ["drock", "drock", "drybush"]
				count = rng.randi_range(2, 4)
				radius = rng.randf_range(3.0, 5.0)
			elif roll < 0.94:
				kinds = ["butte"]
				count = 1
			else:
				kinds = ["sign"]
				count = 1
			var cx: float = sd * (ROAD_HALF + rng.randf_range(8.0, 40.0))
			if kinds[0] == "butte":
				cx = sd * (ROAD_HALF + rng.randf_range(36.0, 70.0))
			elif kinds[0] == "sign":
				cx = sd * (ROAD_HALF + 6.6)
			var placed: Array[Vector2] = []
			var tries := 0
			while placed.size() < count and tries < 70:
				tries += 1
				var ang := rng.randf() * TAU
				var dist := radius * sqrt(rng.randf())
				var o := Vector2(cos(ang), sin(ang)) * dist
				if count == 1:
					o = Vector2.ZERO
				var px: float = cx + o.x
				if absf(px) < ROAD_HALF + 4.0:
					continue
				var ok := true
				for q in placed:
					if q.distance_to(o) < 2.6:
						ok = false
						break
				if not ok:
					continue
				if _near_sign(px, fposmod(z + o.y, 196.0) - 196.0):
					continue
				placed.append(o)
				var kind: String = kinds[rng.randi() % kinds.size()]
				if kind == "sign":
					continue   # Schilder werden getrennt platziert (_place_signs)
				if _skip_plant(kind):
					continue
				var item := Gfx.scenery_item(rng, kind)
				item.set_meta("bx", px)
				var pz: float = fposmod(z + o.y, 196.0) - 196.0
				item.position = Vector3(px, 0, pz)
				add_child(item)
				scenery.append(item)
			z -= rng.randf_range(7.0, 17.0) + radius * 0.4


## Stadt: zwei Häuserzeilen (vorn niedrig, dahinter Hochhäuser), Laternen und Straßenbäume am Rand.
func _build_city_scenery() -> void:
	_place_signs()
	for side in [-1.0, 1.0]:
		var sd: float = side
		var z := -rng.randf_range(0.0, 8.0)
		while z > -190.0:
			var item := Gfx.scenery_item(rng, "bldg")
			var hw: float = item.get_meta("hw")
			var hd: float = item.get_meta("hd")
			var px: float = sd * (ROAD_HALF + 7.0 + hw)
			var pz: float = z - hd * 0.5
			var blocked := false
			for k in [-0.5, 0.0, 0.5]:
				if _near_sign(sd * (ROAD_HALF + 8.0), fposmod(pz + k * hd, 196.0) - 196.0):
					blocked = true
			if blocked:
				item.free()
			else:
				item.set_meta("bx", px)
				item.position = Vector3(px, 0, fposmod(pz, 196.0) - 196.0)
				add_child(item)
				scenery.append(item)
			z -= hd + rng.randf_range(0.5, 5.0)
		# zweite Reihe: Hochhäuser weiter hinten
		z = -rng.randf_range(0.0, 20.0)
		while z > -190.0:
			var tw := Gfx.scenery_item(rng, "tower" if rng.randf() < 0.6 else "bldg")
			var thw: float = tw.get_meta("hw")
			var thd: float = tw.get_meta("hd")
			var tx: float = sd * (ROAD_HALF + 41.0 + thw + rng.randf_range(0.0, 8.0))
			var tz: float = z - thd * 0.5
			tw.set_meta("bx", tx)
			tw.position = Vector3(tx, 0, fposmod(tz, 196.0) - 196.0)
			add_child(tw)
			scenery.append(tw)
			z -= thd + rng.randf_range(4.0, 24.0)
		# Laternen am Straßenrand (Arm zeigt zur Straße), dazwischen Bäume
		z = -rng.randf_range(2.0, 12.0)
		while z > -190.0:
			var lx: float = sd * (ROAD_HALF + 2.9)
			var lz: float = fposmod(z, 196.0) - 196.0
			if not _near_sign(lx, lz):
				var lamp := Gfx.scenery_item(rng, "lamp")
				if sd > 0.0:
					lamp.scale.x = -1.0
				lamp.set_meta("bx", lx)
				lamp.position = Vector3(lx, 0, lz)
				add_child(lamp)
				scenery.append(lamp)
			var ttx: float = sd * (ROAD_HALF + 4.8)
			var ttz: float = fposmod(z - 13.0, 196.0) - 196.0
			if rng.randf() < 0.75 and not _near_sign(ttx, ttz):
				var tr := Gfx.scenery_item(rng, "ctree")
				tr.set_meta("bx", ttx)
				tr.position = Vector3(ttx, 0, ttz)
				add_child(tr)
				scenery.append(tr)
			# Gehweg-Möbel: Hydrant, Bank oder Mülleimer, selten eine Bushaltestelle
			var pr := rng.randf()
			var pkind := "bench" if pr < 0.35 else ("bin" if pr < 0.7 else "hydrant")
			var qx: float = sd * (ROAD_HALF + (2.3 if pkind == "hydrant" else 6.0))
			var qz: float = fposmod(z - 6.5, 196.0) - 196.0
			if not _near_sign(qx, qz):
				var prop := Gfx.scenery_item(rng, pkind)
				if sd > 0.0:
					prop.scale.x = -1.0
				prop.set_meta("bx", qx)
				prop.position = Vector3(qx, 0, qz)
				add_child(prop)
				scenery.append(prop)
			var bx2: float = sd * (ROAD_HALF + 5.4)
			var bz2: float = fposmod(z - 19.5, 196.0) - 196.0
			if rng.randf() < 0.3 and not _near_sign(bx2, bz2):
				var bs := Gfx.scenery_item(rng, "busstop")
				if sd > 0.0:
					bs.scale.x = -1.0
				bs.set_meta("bx", bx2)
				bs.position = Vector3(bx2, 0, bz2)
				add_child(bs)
				scenery.append(bs)
			z -= 26.0
		# parkende Autos am Bordstein (nur Kulisse, ohne Kollision)
		z = -rng.randf_range(4.0, 20.0)
		while z > -190.0:
			var cx2: float = sd * (ROAD_HALF + 0.75)
			var cz2: float = fposmod(z, 196.0) - 196.0
			if not _near_sign(cx2, cz2):
				var pcar := Gfx.scenery_item(rng, "parked")
				pcar.set_meta("bx", cx2)
				pcar.position = Vector3(cx2, 0, cz2)
				add_child(pcar)
				scenery.append(pcar)
			z -= rng.randf_range(24.0, 48.0)


## Alpen: Fichtengruppen, Almwiesen mit Kühen und Blumen, Hütten, Felswände und Findlinge.
func _build_alpine_scenery() -> void:
	_place_signs()
	for side in [-1.0, 1.0]:
		var sd: float = side
		var z := -rng.randf_range(2.0, 10.0)
		while z > -190.0:
			var roll := rng.randf()
			var kinds: Array = []
			var count := 0
			var radius := 6.0
			var cx: float = sd * (ROAD_HALF + rng.randf_range(10.0, 26.0))
			if roll < 0.22:
				kinds = ["pine", "pine", "pine", "pine", "bush", "rock"]
				count = rng.randi_range(8, 12)
				radius = rng.randf_range(6.0, 9.0)
			elif roll < 0.58:
				kinds = ["flower", "flower", "flower", "flower", "cow", "cow", "bush"]
				count = rng.randi_range(8, 12)
				radius = rng.randf_range(6.0, 9.0)
				cx = sd * (ROAD_HALF + rng.randf_range(8.0, 20.0))
			elif roll < 0.72:
				kinds = ["chalet"]
				count = 1
				cx = sd * (ROAD_HALF + rng.randf_range(12.0, 22.0))
			elif roll < 0.84:
				kinds = ["cliff"]
				count = rng.randi_range(1, 2)
				radius = 4.0
				cx = sd * (ROAD_HALF + rng.randf_range(17.0, 24.0))
			elif roll < 0.94:
				kinds = ["rock", "rock", "bush"]
				count = rng.randi_range(3, 5)
				radius = rng.randf_range(3.0, 5.0)
			else:
				kinds = ["sign"]
				count = 1
				cx = sd * (ROAD_HALF + 6.6)
			var placed: Array[Vector2] = []
			var tries := 0
			while placed.size() < count and tries < 70:
				tries += 1
				var ang := rng.randf() * TAU
				var dist := radius * sqrt(rng.randf())
				var o := Vector2(cos(ang), sin(ang)) * dist
				if count == 1:
					o = Vector2.ZERO
				var px: float = cx + o.x
				if absf(px) < ROAD_HALF + 4.0:
					continue
				var ok := true
				for q in placed:
					if q.distance_to(o) < 2.6:
						ok = false
						break
				if not ok:
					continue
				if _near_sign(px, fposmod(z + o.y, 196.0) - 196.0):
					continue
				placed.append(o)
				var kind: String = kinds[rng.randi() % kinds.size()]
				if kind == "sign":
					continue   # Schilder werden getrennt platziert (_place_signs)
				if _skip_plant(kind):
					continue
				var item := Gfx.scenery_item(rng, kind)
				if kind == "chalet":   # Giebelseite mit Balkon zur Straße
					item.rotation.y = (PI * 0.5 if sd < 0.0 else -PI * 0.5) + rng.randf_range(-0.2, 0.2)
				item.set_meta("bx", px)
				item.position = Vector3(px, 0, fposmod(z + o.y, 196.0) - 196.0)
				add_child(item)
				scenery.append(item)
			z -= rng.randf_range(7.0, 17.0) + radius * 0.4


## Schnee: verschneite Fichtenwälder, weiße Felsen, kahle Büsche, dazwischen freie Flächen.
func _build_snow_scenery() -> void:
	for side in [-1.0, 1.0]:
		var sd: float = side
		var z := -rng.randf_range(2.0, 10.0)
		while z > -190.0:
			var roll := rng.randf()
			var kinds: Array = []
			var count := 0
			var radius := 7.0
			if roll < 0.55:
				kinds = ["spine", "spine", "spine", "spine", "spine", "spine", "drybush", "srock"]
				count = rng.randi_range(11, 16)
				radius = rng.randf_range(8.0, 12.0)
			elif roll < 0.75:
				kinds = ["srock", "srock", "drybush", "spine"]
				count = rng.randi_range(3, 5)
				radius = rng.randf_range(3.0, 5.0)
			elif roll < 0.94:
				kinds = ["spine", "spine", "deadtree", "srock", "drybush"]
				count = rng.randi_range(5, 8)
				radius = rng.randf_range(7.0, 10.0)
			else:
				kinds = ["sign"]
				count = 1
			var near := rng.randf() < 0.75
			var cx: float = sd * (rng.randf_range(ROAD_HALF + 7.0, ROAD_HALF + 13.0) if near else rng.randf_range(ROAD_HALF + 16.0, ROAD_HALF + 34.0))
			if kinds[0] == "sign":
				cx = sd * (ROAD_HALF + 6.6)
			var placed: Array[Vector2] = []
			var tries := 0
			while placed.size() < count and tries < 70:
				tries += 1
				var ang := rng.randf() * TAU
				var dist := radius * sqrt(rng.randf())
				var o := Vector2(cos(ang), sin(ang)) * dist
				if count == 1:
					o = Vector2.ZERO
				var px: float = cx + o.x
				if absf(px) < ROAD_HALF + 4.0:
					continue
				var ok := true
				for q in placed:
					if q.distance_to(o) < 2.3:
						ok = false
						break
				if not ok:
					continue
				if _near_sign(px, fposmod(z + o.y, 196.0) - 196.0):
					continue
				placed.append(o)
				var kind: String = kinds[rng.randi() % kinds.size()]
				if kind == "sign":
					continue   # Schilder werden getrennt platziert (_place_signs)
				if _skip_plant(kind):
					continue
				var item := Gfx.scenery_item(rng, kind)
				item.set_meta("bx", px)
				var pz: float = fposmod(z + o.y, 196.0) - 196.0
				item.position = Vector3(px, 0, pz)
				add_child(item)
				scenery.append(item)
			z -= rng.randf_range(5.0, 11.0) + radius * 0.4


## Schilder mit Sprüchen: zwei Plätze pro Streckenabschnitt (196 m), abwechselnd links und rechts.
## Bei jedem Durchlauf erscheint ein Schild nur mit etwa 20 % Wahrscheinlichkeit und mit neuem Spruch:
## im Schnitt steht alle ~500 m eines am Rand.
var SIGN_CHANCE := 0.20
var sign_spots: Array[Vector2] = []
var sign_pool: Array[Node3D] = []
var fps_label: Label
var fps_t := 0.0
var fps_n := 0
var fps_worst := 0.0
var fps_hitches := 0


func _near_sign(px: float, pz: float) -> bool:
	for sp in sign_spots:
		var dz := absf(fposmod(pz - sp.y + 98.0, 196.0) - 98.0)
		if absf(px - sp.x) < 6.5 and dz < 6.0:
			return true
	return false


func _make_sign(px: float, pos: Vector3, visible_now: bool) -> Node3D:
	var item := Gfx.scenery_item(rng, "sign")
	item.set_meta("bx", px)
	item.set_meta("sign", true)
	item.position = pos
	item.visible = visible_now
	add_child(item)
	return item


func _place_signs() -> void:
	var side := -1.0 if rng.randf() < 0.5 else 1.0
	for i in 2:
		var pz: float = -(45.0 + float(i) * 100.0 + rng.randf_range(-10.0, 10.0))
		var px: float = side * (ROAD_HALF + 6.6)
		scenery.append(_make_sign(px, Vector3(px, 0, fposmod(pz, 196.0) - 196.0), i == 0))
		sign_spots.append(Vector2(px, pz))
		side = -side
	# Vorrat fertiger Schilder mit verschiedenen Sprüchen: beim Umlaufen wird nur getauscht, nichts neu gebaut
	# (das Erzeugen der Texte mitten im Spiel hat vorher kurze Ruckler verursacht).
	for k in 8:
		sign_pool.append(_make_sign(0.0, Vector3(0.0, 0.0, -50.0), false))


## Beim Umlaufen gegen ein Schild aus dem Vorrat tauschen (anderer Spruch, meist unsichtbar).
func _respawn_sign(i: int, old: Node3D) -> void:
	var k := rng.randi() % sign_pool.size()
	var n: Node3D = sign_pool[k]
	var px: float = old.get_meta("bx")
	old.visible = false
	sign_pool[k] = old
	n.set_meta("bx", px)
	n.position = old.position
	n.visible = rng.randf() < SIGN_CHANCE
	scenery[i] = n


func _build_scenery() -> void:
	_place_signs()
	if Gfx.biome == 1:
		_build_desert_scenery()
		return
	if Gfx.biome == 2:
		_build_snow_scenery()
		return
	if Gfx.biome == 3:
		_build_city_scenery()
		return
	if Gfx.biome == 4:
		_build_alpine_scenery()
		return
	# Bewuchs in Gruppen statt einzeln: Wäldchen, Mischgruppen, Felsen mit Büschen, dazwischen freie Wiese.
	for side in [-1.0, 1.0]:
		var sd: float = side
		var z := -rng.randf_range(2.0, 10.0)
		while z > -190.0:
			var roll := rng.randf()
			var kinds: Array = []
			var count := 0
			var radius := 7.0
			if roll < 0.55:
				kinds = ["pine", "pine", "pine", "pine", "pine", "birch", "bush", "bush", "fern", "fern", "fern"]
				count = rng.randi_range(13, 19)
				radius = rng.randf_range(8.0, 12.0)
			elif roll < 0.78:
				kinds = ["leaf", "leaf", "birch", "bush", "bush", "pine", "pine", "fern", "fern"]
				count = rng.randi_range(11, 15)
				radius = rng.randf_range(7.0, 10.0)
			elif roll < 0.94:
				kinds = ["rock", "rock", "bush", "bush"]
				count = rng.randi_range(3, 5)
				radius = rng.randf_range(3.0, 5.0)
			else:
				kinds = ["sign"]
				count = 1
			var near := rng.randf() < 0.8
			var cx: float = sd * (rng.randf_range(ROAD_HALF + 7.0, ROAD_HALF + 13.0) if near else rng.randf_range(ROAD_HALF + 16.0, ROAD_HALF + 34.0))
			if kinds[0] == "sign":
				cx = sd * (ROAD_HALF + 6.6)
			var placed: Array[Vector2] = []
			var tries := 0
			while placed.size() < count and tries < 70:
				tries += 1
				var ang := rng.randf() * TAU
				var dist := radius * sqrt(rng.randf())
				var o := Vector2(cos(ang), sin(ang)) * dist
				if count == 1:
					o = Vector2.ZERO
				var px: float = cx + o.x
				if absf(px) < ROAD_HALF + 4.0:
					continue
				var ok := true
				for q in placed:
					if q.distance_to(o) < 2.1:
						ok = false
						break
				if not ok:
					continue
				if _near_sign(px, fposmod(z + o.y, 196.0) - 196.0):
					continue
				placed.append(o)
				var kind: String = kinds[rng.randi() % kinds.size()]
				if kind == "sign":
					continue   # Schilder werden getrennt platziert (_place_signs)
				if _skip_plant(kind):
					continue
				var item := Gfx.scenery_item(rng, kind)
				item.set_meta("bx", px)
				var pz: float = fposmod(z + o.y, 196.0) - 196.0
				item.position = Vector3(px, 0, pz)
				add_child(item)
				scenery.append(item)
			# Lichtstrahl durch die Bäume
			if not Gfx.night and not Gfx.rain and rng.randf() < 0.22:   # nachts keine Sonnenstrahlen
				var sitem := Gfx.scenery_item(rng, "shaft")
				var spx: float = sd * (ROAD_HALF + rng.randf_range(5.0, 15.0))
				sitem.set_meta("bx", spx)
				sitem.position = Vector3(spx, 0, fposmod(z + rng.randf_range(-4.0, 4.0), 196.0) - 196.0)
				add_child(sitem)
				scenery.append(sitem)
			# Blumen und Pilze am Wegrand
			if rng.randf() < 0.7:
				var fcx: float = sd * (ROAD_HALF + rng.randf_range(3.6, 9.0))
				var fcz: float = z + rng.randf_range(-5.0, 5.0)
				for fi in rng.randi_range(5, 9):
					var fk := "mushroom" if rng.randf() < 0.18 else "flower"
					var fitem := Gfx.scenery_item(rng, fk)
					var fpx: float = fcx + rng.randf_range(-1.6, 1.6)
					if absf(fpx) < ROAD_HALF + 3.2:
						continue
					fitem.set_meta("bx", fpx)
					fitem.position = Vector3(fpx, 0, fposmod(fcz + rng.randf_range(-1.8, 1.8), 196.0) - 196.0)
					add_child(fitem)
					scenery.append(fitem)
			z -= rng.randf_range(5.0, 11.0) + radius * 0.4


func _build_player() -> void:
	player = Gfx.build_car(1, Color(0.62, 0.07, 0.06), true)
	add_child(player)
	if Gfx.night or Gfx.rain:   # Nacht und Regen: Scheinwerferlicht auf die Straße
		var hl := SpotLight3D.new()
		hl.position = Vector3(0.0, 0.85, -1.9)
		hl.rotation_degrees = Vector3(-5.0, 0.0, 0.0)
		hl.spot_range = 110.0
		hl.spot_angle = 38.0
		hl.spot_angle_attenuation = 0.6
		hl.light_energy = 30.0 if Gfx.night else 12.0
		hl.light_color = Color(1.0, 0.95, 0.80)
		hl.shadow_enabled = false
		player.add_child(hl)
	for sx in [-1.0, 1.0]:
		var fl := make_flame()
		var fx: float = sx * 0.45
		fl.position = Vector3(fx, 0.45, 1.85)
		player.add_child(fl)
		flames.append(fl)

	shield_mesh = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 1.9   # Kind des Autos (1,45-fach skaliert): wirkt wie 2,75 m
	sm.height = 3.8
	shield_mesh.mesh = sm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.5, 0.8, 1.0, 0.05)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.emission_enabled = true
	mat.emission = Color(0.3, 0.8, 1.0)
	mat.emission_energy_multiplier = 0.15
	mat.rim_enabled = true
	mat.rim = 1.0
	mat.rim_tint = 0.6
	shield_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shield_mesh.material_override = mat
	shield_mesh.position = Vector3(0, 1.0, 0)
	shield_mesh.visible = false
	player.add_child(shield_mesh)


func make_flame() -> CPUParticles3D:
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


# ---------------------------------------------------------------- Ton
func _build_audio() -> void:
	sfx = {
		"crash": Sfx.crash(), "bump": Sfx.bump(), "explosion": Sfx.explosion(),
		"turbo": Sfx.pickup_turbo(), "shield": Sfx.pickup_shield(), "repair": Sfx.pickup_repair(),
		"launch": Sfx.launch(), "land": Sfx.land(), "salto": Sfx.salto(), "siren": Sfx.siren(),
	}
	for i in 8:
		var p := AudioStreamPlayer.new()
		add_child(p)
		sfx_pool.append(p)
	eng_db = Cfg.f("engine_db")
	eng_lo = _loop_player(Sfx.engine(800, 14, 0.15, 55), -12.0)
	eng_hi = _loop_player(Sfx.engine(400, 18, 0.35, 110), -80.0)
	wind_p = _loop_player(Sfx.wind(), -80.0)
	skid_p = _loop_player(Sfx.skid(), -80.0)
	turbo_p = _loop_player(Sfx.turbo_loop(), -80.0)
	if Gfx.rain:
		sfx["thunder"] = Sfx.thunder()
		rain_p = _loop_player(Sfx.rain_loop(), -14.0)
	music_p = _loop_player(Sfx.music(), Cfg.f("music_db"))
	music_p.stream_paused = not Cfg.b("music_on")


func _loop_player(stream: AudioStream, db: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.volume_db = db
	add_child(p)
	p.play()
	return p


func play_sfx(key: String, db: float = 0.0, pitch: float = 1.0) -> void:
	if not sfx.has(key):
		return
	var p: AudioStreamPlayer = sfx_pool[sfx_i]
	sfx_i = (sfx_i + 1) % sfx_pool.size()
	p.stream = sfx[key]
	p.volume_db = db
	p.pitch_scale = pitch
	p.play()


## Motor, Wind, Reifenquietschen und Turbo folgen dem Fahrverhalten.
func update_audio(delta: float) -> void:
	var n := clampf((cur_speed - MIN_SPEED) / (MAX_SPEED * 1.5 - MIN_SPEED), 0.0, 1.0)
	var gas := 1.0 if throttle > 0.0 else 0.0
	eng_lo.pitch_scale = lerpf(0.8, 2.8, n) + 0.1 * gas
	eng_hi.pitch_scale = lerpf(0.9, 2.6, n) + 0.1 * gas
	eng_lo.volume_db = linear_to_db(lerpf(1.0, 0.4, n)) - 12.0 + eng_db + 2.0 * gas
	eng_hi.volume_db = linear_to_db(maxf(lerpf(0.02, 1.0, n), 0.001)) - 13.0 + eng_db + 2.0 * gas
	wind_p.volume_db = linear_to_db(maxf(n * n, 0.001)) - 10.0
	var skid_target := 0.0
	if speed > 45.0 and not in_air:
		if throttle < 0.0:
			skid_target = 0.7
		skid_target = maxf(skid_target, clampf((absf(sin(yaw)) - 0.25) * 3.0, 0.0, 0.6))
		skid_target = maxf(skid_target, clampf(absf(slide_x) / 5.0, 0.0, 0.9))
	skid_vol = move_toward(skid_vol, skid_target, 4.0 * delta)
	skid_p.volume_db = linear_to_db(maxf(skid_vol, 0.0001)) - 8.0
	turbo_vol = move_toward(turbo_vol, 1.0 if turbo_t > 0.0 else 0.0, 3.0 * delta)
	turbo_p.volume_db = linear_to_db(maxf(turbo_vol, 0.0001)) - 14.0


func silence_loops() -> void:
	for p in [eng_lo, eng_hi, wind_p, skid_p, turbo_p]:
		(p as AudioStreamPlayer).stop()


func _build_camera() -> void:
	cam = Camera3D.new()
	cam.position = Vector3(0, 4.6, 10.6)
	cam.fov = 70.0
	cam.near = 0.2
	cam.far = 800.0
	add_child(cam)
	cam.current = true
	cam.look_at(Vector3(0, 1.2, -10))


# ---------------------------------------------------------------- Cockpit-Ansicht
func _cockpit_wanted() -> bool:
	return Gfx.cockpit and not in_menu and not game_over and boom_t < 0.0 and not photo_mode and show_items.is_empty()


## Schaltet bei Bedarf zwischen Cockpit und Verfolgerkamera um: das eigene Auto wird für die Kamera
## unsichtbar (Ebene 2, wirft aber weiter Schatten), dafür erscheint der Fahrerraum vor der Linse.
func _apply_view() -> void:
	var want := _cockpit_wanted()
	if want == cockpit_on:
		return
	cockpit_on = want
	if cockpit_node == null:
		_make_cockpit()
	cockpit_node.visible = want
	cam.cull_mask = 1048573 if want else 1048575
	cam.near = 0.05 if want else 0.2
	_set_layers(player, 2 if want else 1)
	if not want:
		cam.position = Vector3(player.position.x * 0.6, 4.6, 10.6)
		cam.rotation.z = 0.0


func _set_layers(n: Node, l: int) -> void:
	for c in n.get_children():
		if c is GeometryInstance3D:
			(c as GeometryInstance3D).layers = l
		_set_layers(c, l)


## Kamera sitzt auf Fahrerhöhe im Auto und blickt in Fahrtrichtung des Autos: Schlenker, Hang und Kurven
## sieht man direkt in der Windschutzscheibe, Schräglage kippt den Horizont.
func _cockpit_camera() -> void:
	var eye := Vector3(player.position.x, player.position.y + 1.42, 0.1)
	cam.position = eye
	var h := player.rotation.y
	var tgt := eye + Vector3(-sin(h) * 30.0 + bend_at(26.0) * 0.6, rise_at(26.0) * 0.6 - 0.2, -cos(h) * 30.0)
	cam.look_at(tgt)
	cam.rotation.x += atan(grade_at(0.0)) * 0.8
	cam.rotation.z = player.rotation.z * 0.8
	if cockpit_wheel != null:
		cockpit_wheel.rotation.y = lerpf(cockpit_wheel.rotation.y, yaw / maxf(MAX_YAW, 0.01) * 1.3, 0.35)


func _cp_mat(color: Color, prio: int, rough: float = 0.6, metal: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metal
	m.no_depth_test = true    # Fahrerraum liegt immer über der Welt (nichts ragt durch die Haube)
	m.render_priority = prio  # feste Reihenfolge: Haube, Armaturenbrett, Lenkrad, Holme
	return m


func _cp_box(parent: Node3D, size: Vector3, pos: Vector3, rot: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _make_cockpit() -> void:
	cockpit_node = Node3D.new()
	cam.add_child(cockpit_node)
	var paint := _cp_mat(Color(0.62, 0.07, 0.06), 0, 0.28, 0.35)
	var dash := _cp_mat(Color(0.05, 0.05, 0.06), 1, 0.7)
	var trim := _cp_mat(Color(0.10, 0.10, 0.12), 1, 0.45)
	var wheel_m := _cp_mat(Color(0.04, 0.04, 0.05), 2, 0.5)
	var pil := _cp_mat(Color(0.05, 0.05, 0.06), 3, 0.7)
	var glass := _cp_mat(Color(0.12, 0.16, 0.20), 3, 0.15, 0.6)
	# Motorhaube (Lackfarbe des Autos) mit leichtem Gefälle nach vorn
	_cp_box(cockpit_node, Vector3(2.0, 0.10, 2.0), Vector3(0, -0.36, -1.85), Vector3(-0.07, 0, 0), paint)
	_cp_box(cockpit_node, Vector3(0.5, 0.02, 1.7), Vector3(0, -0.30, -1.85), Vector3(-0.07, 0, 0), _cp_mat(Color(0.45, 0.04, 0.04), 0, 0.3, 0.3))   # Mittelstreifen
	# Armaturenbrett samt Hutze über den Instrumenten
	_cp_box(cockpit_node, Vector3(2.5, 0.26, 0.55), Vector3(0, -0.50, -0.95), Vector3.ZERO, dash)
	_cp_box(cockpit_node, Vector3(2.5, 0.05, 0.60), Vector3(0, -0.365, -0.95), Vector3(0.04, 0, 0), trim)
	_cp_box(cockpit_node, Vector3(0.62, 0.20, 0.36), Vector3(0, -0.28, -0.60), Vector3.ZERO, dash)   # Hutze
	# Lenkrad: Kranz aus Torus, zwei Speichen, dreht sich mit der Lenkung
	var wheel_tilt := Node3D.new()
	wheel_tilt.position = Vector3(0, -0.41, -0.60)
	wheel_tilt.rotation = Vector3(1.13, 0, 0)   # Fläche zeigt zum Fahrer
	cockpit_node.add_child(wheel_tilt)
	cockpit_wheel = Node3D.new()
	wheel_tilt.add_child(cockpit_wheel)
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.165
	tm.outer_radius = 0.215
	tm.rings = 24
	tm.ring_segments = 10
	ring.mesh = tm
	ring.material_override = wheel_m
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cockpit_wheel.add_child(ring)
	_cp_box(cockpit_wheel, Vector3(0.36, 0.03, 0.045), Vector3.ZERO, Vector3.ZERO, wheel_m)
	_cp_box(cockpit_wheel, Vector3(0.05, 0.03, 0.18), Vector3(0, 0, 0.09), Vector3.ZERO, wheel_m)
	_cp_box(cockpit_wheel, Vector3(0.10, 0.04, 0.07), Vector3.ZERO, Vector3.ZERO, trim)   # Nabe
	# Windschutzscheibe: Holme links und rechts, Dachkante oben, Innenspiegel
	for sx in [-1.0, 1.0]:
		_cp_box(cockpit_node, Vector3(0.09, 0.75, 0.10), Vector3(sx * 1.05, 0.10, -0.85), Vector3(0.45, 0, sx * 0.32), pil)
	_cp_box(cockpit_node, Vector3(2.4, 0.10, 0.45), Vector3(0, 0.46, -0.50), Vector3(0.12, 0, 0), pil)
	_cp_box(cockpit_node, Vector3(0.03, 0.10, 0.03), Vector3(0, 0.38, -0.55), Vector3.ZERO, trim)
	_cp_box(cockpit_node, Vector3(0.36, 0.09, 0.04), Vector3(0, 0.31, -0.55), Vector3.ZERO, glass)
	cockpit_node.visible = false


const VIGNETTE_SHADER := """
shader_type canvas_item;
uniform float speed = 0.0;
uniform float turbo = 0.0;
void fragment() {
	vec2 uv = UV - 0.5;
	uv.x *= 1.7;
	float r = length(uv);
	float vig = smoothstep(0.45, 1.05, r) * (0.12 + 0.22 * speed);
	float a = atan(uv.y, uv.x);
	float n = fract(sin(floor(a * 45.0) * 12.9898) * 43758.5453);
	float streak = step(0.8, n) * smoothstep(0.30, 0.85, r) * turbo;
	float flick = 0.65 + 0.35 * sin(TIME * 40.0 + n * 60.0);
	float la = streak * 0.45 * flick;
	vec3 col = mix(vec3(0.0), vec3(1.0, 0.9, 0.7), la / (la + vig + 0.0001));
	COLOR = vec4(col, clamp(la + vig, 0.0, 1.0));
}
"""


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	if Gfx.rain:   # Blitzlicht: weißer Schleier über dem Bild
		flash_rect = ColorRect.new()
		flash_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		flash_rect.color = Color(0.85, 0.90, 1.0, 0.0)
		layer.add_child(flash_rect)

	# Vignette (dunkle Ränder) und Tempo-Linien beim Turbo
	vignette = ColorRect.new()
	vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shader := Shader.new()
	shader.code = VIGNETTE_SHADER
	var shader_mat := ShaderMaterial.new()
	shader_mat.shader = shader
	vignette.material = shader_mat
	layer.add_child(vignette)

	var panel := PanelContainer.new()
	panel.position = Vector2(14, 12)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.05, 0.06, 0.62)
	sb.set_corner_radius_all(3)
	sb.border_color = Color(0.85, 0.22, 0.12, 0.95)
	sb.border_width_left = 4
	sb.content_margin_left = 16.0
	sb.content_margin_right = 16.0
	sb.content_margin_top = 8.0
	sb.content_margin_bottom = 8.0
	panel.add_theme_stylebox_override("panel", sb)
	layer.add_child(panel)
	hud_panel = panel
	panel.visible = false   # nur noch am Spielende sichtbar; im Spiel zeichnet arcade_hud

	arcade_hud = ArcadeHud.new()
	layer.add_child(arcade_hud)
	over_ui = GameOverUI.new()
	layer.add_child(over_ui)
	over_ui.chosen.connect(_on_over_choice)

	hud = Label.new()
	_style_label(hud, 24)
	panel.add_child(hud)

	# Bildraten-Anzeige (F3): FPS, längster Frame der letzten Sekunde und Zahl aller Ruckler (Frames über 33 ms) seit Start
	fps_label = Label.new()
	layer.add_child(fps_label)
	fps_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	fps_label.offset_left = 16.0
	fps_label.offset_top = -48.0
	fps_label.offset_right = 700.0
	fps_label.offset_bottom = -12.0
	_style_label(fps_label, 20)
	fps_label.visible = false

	msg = Label.new()
	layer.add_child(msg)
	msg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	msg.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_style_label(msg, 36)

	# Banner für Treffer/Ereignisse (oben Mitte) und Kombo-Anzeige (oben rechts)
	banner = Label.new()
	layer.add_child(banner)
	banner.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	banner.offset_top = 150.0
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(banner, 52)
	banner.add_theme_constant_override("outline_size", 12)
	banner.add_theme_color_override("font_outline_color", Color(0.25, 0.05, 0.02))
	banner.add_theme_color_override("font_color", Color(1.0, 0.86, 0.35))
	banner.visible = false

	# Startanzeige im Arcade-Stil: LOS! und Steuerung als Tastenkappen (intro_ui.gd)
	intro_ui = IntroUI.new()
	layer.add_child(intro_ui)

	combo_label = Label.new()
	layer.add_child(combo_label)
	combo_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	combo_label.offset_left = -330.0
	combo_label.offset_right = -22.0
	combo_label.offset_top = combo_y0
	combo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_style_label(combo_label, 56)
	combo_label.add_theme_constant_override("outline_size", 11)
	combo_label.add_theme_color_override("font_outline_color", Color(0.25, 0.05, 0.02))
	combo_label.add_theme_color_override("font_color", Color(1.0, 0.62, 0.15))
	combo_label.visible = false
	combo_bar = ColorRect.new()
	combo_bar.color = Color(1.0, 0.62, 0.15, 0.9)
	combo_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(combo_bar)
	combo_bar.visible = false

	track_menu = TrackMenu.new()
	layer.add_child(track_menu)
	track_menu.setup()
	track_menu.sel = clampi(Tracks.current + 1, 0, track_menu.items.size() - 1)
	track_menu.set_env(Gfx.biome, Gfx.night, Gfx.rain)
	track_menu.visible = in_menu
	arcade_hud.visible = not in_menu


func _style_label(l: Label, font_size: int) -> void:
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", Color.WHITE)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 4)


# ---------------------------------------------------------------- Einstellungen
func open_config() -> void:
	if cfg_ui != null:
		return
	cfg_ui = ConfigUI.new()
	add_child(cfg_ui)
	cfg_ui.apply_requested.connect(_on_cfg_apply)
	cfg_ui.closed.connect(close_config)
	pointer_down = false
	get_tree().paused = true


func close_config() -> void:
	if cfg_ui != null:
		cfg_ui.queue_free()
		cfg_ui = null
	pointer_down = false
	get_tree().paused = false


## Neustart in derselben Umgebung, aber mit den neuen Einstellungen.
func _on_cfg_apply() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()


## Rennen anhalten (Esc): Auswahl WEITER / NEUSTART / RENNEN ABBRECHEN.
func open_pause() -> void:
	pointer_down = false
	get_tree().paused = true
	intro_ui.visible = false
	over_ui.open_pause()


## Auswahl in der Arcade-Anzeige (Pause oder Spielende).
func _on_over_choice(id: String) -> void:
	over_ui.close()
	get_tree().paused = false
	pointer_down = false
	match id:
		"resume":
			return
		"again":
			get_tree().reload_current_scene()   # gleiche Umgebung, gleiche Strecke
		"menu":
			Tracks.menu_pending = true   # zurück zur Streckenwahl
			get_tree().reload_current_scene()


# ---------------------------------------------------------------- Eingabe
func _start_track(i: int) -> void:
	Tracks.current = i - 1   # Eintrag 0 = Endlos
	Tracks.menu_pending = false
	if Tracks.current >= 0:
		Gfx.biome = int(Tracks.LIST[Tracks.current]["biome"])
		Gfx.night = bool(Tracks.LIST[Tracks.current].get("night", false))
		Gfx.rain = bool(Tracks.LIST[Tracks.current].get("rain", false))
	else:   # Endlos: gewählte Umgebung
		Gfx.biome = track_menu.env_biome()
		Gfx.night = track_menu.env_night()
		Gfx.rain = track_menu.env_rain()
	get_tree().reload_current_scene()


func _menu_input(event: InputEvent) -> void:
	var ke := event as InputEventKey
	var n: int = track_menu.items.size()
	if ke != null and ke.pressed and not ke.echo:
		match ke.keycode:
			KEY_UP, KEY_W:
				track_menu.sel = posmod(track_menu.sel - 1, n)
			KEY_DOWN, KEY_S:
				track_menu.sel = posmod(track_menu.sel + 1, n)
			KEY_LEFT, KEY_A:
				if track_menu.sel == 0:   # Endlos: Landschaft wählen
					track_menu.bio = posmod(track_menu.bio - 1, track_menu.BIOMES.size())
			KEY_RIGHT, KEY_D:
				if track_menu.sel == 0:
					track_menu.bio = posmod(track_menu.bio + 1, track_menu.BIOMES.size())
			KEY_T:   # Tag / Nacht / Regen / Regen + Nacht
				track_menu.mode = (track_menu.mode + 1) % track_menu.MODES.size()
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
				_start_track(track_menu.sel)
			KEY_R:
				if track_menu.sel > 0:
					Tracks.reset_result(Tracks.LIST[track_menu.sel - 1]["id"])
					track_menu.setup()
			KEY_C:
				open_config()
			KEY_M:
				AudioServer.set_bus_mute(0, not AudioServer.is_bus_mute(0))
	var mm := event as InputEventMouseMotion
	if mm != null:
		var hi: int = track_menu.entry_at(mm.position)
		if hi >= 0:
			track_menu.sel = hi
	var mb := event as InputEventMouseButton
	if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
		var ci: int = track_menu.entry_at(mb.position)
		var ez: int = track_menu.env_zone(mb.position) if ci == 0 else 0
		if ez == 1:
			track_menu.sel = 0
			track_menu.bio = posmod(track_menu.bio + 1, track_menu.BIOMES.size())
		elif ez == 2:
			track_menu.sel = 0
			track_menu.mode = (track_menu.mode + 1) % track_menu.MODES.size()
		elif ci >= 0:
			track_menu.sel = ci
			_start_track(ci)


func _input(event: InputEvent) -> void:
	var fke := event as InputEventKey
	if fke != null and fke.pressed and not fke.echo and fke.keycode == KEY_F11:
		var win := get_window()   # Vollbild an/aus, auch im Menü und bei Pause/Game Over
		win.mode = Window.MODE_WINDOWED if win.mode == Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN
		get_viewport().set_input_as_handled()
		return
	if in_menu:
		_menu_input(event)
		return
	var ke := event as InputEventKey
	if ke != null and ke.pressed and not ke.echo and ke.keycode == KEY_M:
		var mute := not AudioServer.is_bus_mute(0)
		AudioServer.set_bus_mute(0, mute)
		show_msg("TON AUS" if mute else "TON AN")
	if ke != null and ke.pressed and not ke.echo and ke.keycode == KEY_K and OS.is_debug_build() and not game_over:
		end_game()   # Test-Taste (nur im Editor-Lauf): Auto sofort explodieren lassen
	if ke != null and ke.pressed and not ke.echo and ke.keycode == KEY_N:
		music_p.stream_paused = not music_p.stream_paused   # nur die Musik aus/an
		show_banner("MUSIK AUS" if music_p.stream_paused else "MUSIK AN")
	if ke != null and ke.pressed and not ke.echo and ke.keycode == KEY_O and OS.is_debug_build():
		photo_mode = not photo_mode   # Test-Taste: Kamera kreist um das Auto
	if ke != null and ke.pressed and not ke.echo and ke.keycode == KEY_T and OS.is_debug_build():
		toggle_showcase()   # Test-Taste: Bäume, Blumen usw. einzeln anschauen (Y = nächstes Objekt)
	if ke != null and ke.pressed and not ke.echo and ke.keycode == KEY_F4 and OS.is_debug_build():
		var vp := get_viewport()
		vp.debug_draw = ((vp.debug_draw + 1) % 3) as Viewport.DebugDraw if vp.debug_draw != Viewport.DEBUG_DRAW_WIREFRAME else Viewport.DEBUG_DRAW_DISABLED   # Test-Taste: normal / unshaded / lighting
		if vp.debug_draw == Viewport.DEBUG_DRAW_LIGHTING:
			vp.debug_draw = Viewport.DEBUG_DRAW_WIREFRAME
	if ke != null and ke.pressed and not ke.echo and ke.keycode == KEY_I and OS.is_debug_build():
		toggle_carshow()   # Test-Taste: alle Fahrzeugarten und Varianten einzeln umkreisen (Y = nächstes Auto)
	if ke != null and ke.pressed and not ke.echo and ke.keycode == KEY_Y and OS.is_debug_build() and not show_items.is_empty():
		show_idx = (show_idx + 1) % show_items.size()
	if ke != null and ke.pressed and not ke.echo and ke.keycode == KEY_G and OS.is_debug_build() and not game_over:
		debug_goodies()   # Test-Taste: alle Goodie-Arten vor dir aufreihen
	if ke != null and ke.pressed and not ke.echo and ke.keycode == KEY_H and OS.is_debug_build() and not game_over:
		debug_lineup()   # Test-Taste: Bombe auslösen (mit Autos davor)
		await get_tree().create_timer(0.4).timeout
		_bomb()
		Engine.time_scale = 0.15   # Zeitlupe, damit man den Effekt in Ruhe sieht
		await get_tree().create_timer(2.5, true, false, true).timeout
		Engine.time_scale = 1.0
	if ke != null and ke.pressed and not ke.echo and ke.keycode == KEY_U and OS.is_debug_build() and not game_over:
		ghost_t = 15.0   # Test-Taste: Geist-Modus
	if ke != null and ke.pressed and not ke.echo and ke.keycode == KEY_L and OS.is_debug_build() and not game_over and not trk.is_empty():
		for g in gates:   # Test-Taste: kurz vor das Ziel springen, alle Checkpoints gelten als erledigt
			if g["kind"] == "cp" and float(g["s"]) < trk_len - 300.0:
				g["done"] = true
		cheated = true
		cp_done = cp_marks.size()
		distance = trk_len - 300.0
		time_left = maxf(time_left, 30.0)
		ghost_t = 15.0
	if ke != null and ke.pressed and not ke.echo and ke.keycode == KEY_J and OS.is_debug_build() and not game_over:
		debug_stomp()   # Test-Taste: von oben auf ein Auto springen
	if ke != null and ke.pressed and not ke.echo and ke.keycode == KEY_P and OS.is_debug_build() and not game_over:
		debug_lineup()   # Test-Taste (nur im Editor-Lauf): Autos zum Anschauen vor dich stellen
	if ke != null and ke.pressed and not ke.echo and ke.keycode == KEY_ESCAPE and not game_over and cfg_ui == null and boom_t < 0.0:
		open_pause()   # Rennen anhalten: weiter / neustart / abbrechen und ins Menü
		return
	if ke != null and ke.pressed and not ke.echo and ke.keycode == KEY_B:
		if trk.is_empty():
			restart_run()   # Umgebung wechseln (Tag/Nacht, dann nächste Umgebung) und neu starten
		else:
			show_banner("Strecke legt Umgebung fest")
	if ke != null and ke.pressed and not ke.echo and ke.keycode == KEY_Q:
		Cfg.cycle_quality()
		get_tree().reload_current_scene()
	if ke != null and ke.pressed and not ke.echo and ke.keycode == KEY_C:
		open_config()
	if ke != null and ke.pressed and not ke.echo and ke.keycode == KEY_V:
		Gfx.cockpit = not Gfx.cockpit   # Fahrerraum / Verfolgerkamera
		show_banner("COCKPIT" if Gfx.cockpit else "AUSSENKAMERA")
	if ke != null and ke.pressed and not ke.echo and ke.keycode == KEY_F3:
		fps_label.visible = not fps_label.visible
	var mb := event as InputEventMouseButton
	if mb != null and mb.button_index == MOUSE_BUTTON_LEFT:
		pointer_down = mb.pressed
		pointer_x = mb.position.x
		pointer_y = mb.position.y
		return
	var mm := event as InputEventMouseMotion
	if mm != null and pointer_down:
		pointer_x = mm.position.x
		pointer_y = mm.position.y


func _notification(what: int) -> void:
	# Verliert das Fenster den Fokus, geht das Loslassen der Maustaste verloren.
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		pointer_down = false


func update_steering(delta: float) -> void:
	var dir := 0.0
	if Input.is_physical_key_pressed(KEY_LEFT) or Input.is_physical_key_pressed(KEY_A):
		dir -= 1.0
	if Input.is_physical_key_pressed(KEY_RIGHT) or Input.is_physical_key_pressed(KEY_D):
		dir += 1.0
	# Gamepad: linker Stick (mit Totzone) oder Steuerkreuz
	var stick := Input.get_joy_axis(0, JOY_AXIS_LEFT_X)
	if absf(stick) > 0.18:
		dir = clampf(dir + (stick - signf(stick) * 0.18) / 0.82, -1.0, 1.0)
	if Input.is_joy_button_pressed(0, JOY_BUTTON_DPAD_LEFT):
		dir -= 1.0
	if Input.is_joy_button_pressed(0, JOY_BUTTON_DPAD_RIGHT):
		dir += 1.0
	dir = clampf(dir, -1.0, 1.0)
	# Weicher Lenkeingang: baut sich auf und geht nach dem Loslassen zügig zurück.
	var rate := Cfg.f("steer_rise") if absf(dir) > absf(steer_in) or signf(dir) != signf(steer_in) and dir != 0.0 else Cfg.f("steer_return")
	steer_in = move_toward(steer_in, dir, rate * delta)
	# Bei hohem Tempo schlägt das Auto weniger scharf ein.
	var sp := clampf((cur_speed - MIN_SPEED) / (MAX_SPEED * 1.5 - MIN_SPEED), 0.0, 1.0)
	var yaw_max := MAX_YAW * (1.0 - Cfg.f("steer_damp") * sp)

	var limit := ROAD_HALF - CAR_W * 0.5 - 0.2

	# Gewünschte Fahrtrichtung (Gierwinkel): Das Auto schlägt ein und fährt schräg,
	# statt seitlich zu rutschen. Ohne Eingabe richtet es sich wieder gerade aus.
	var yaw_target := 0.0
	if dir != 0.0 or absf(steer_in) > 0.001:
		yaw_target = -steer_in * yaw_max
	elif pointer_down:
		var w := get_viewport().get_visible_rect().size.x
		var wanted_x := (pointer_x / w * 2.0 - 1.0) * limit
		yaw_target = clampf((player.position.x - wanted_x) * Cfg.f("pointer_gain"), -yaw_max, yaw_max)
	yaw = move_toward(yaw, yaw_target, YAW_RATE * delta)

	# Seitliche Geschwindigkeit entsteht aus Tempo und Fahrtrichtung.
	var control := 0.7 if in_air else 1.0   # in der Luft eingeschränkt lenkbar
	var lateral := -sin(yaw) * (cur_speed * 0.2 + 14.0) * control * Cfg.f("lateral_gain")
	# Schleudern: Lenkt man bei hohem Tempo zu hart ein, bricht das Heck aus. Das Auto rutscht
	# weiter zur Seite, auch nachdem man losgelassen hat, und verliert Tempo.
	var spf := clampf((cur_speed * 1.6 - Cfg.f("slide_kmh")) / 50.0, 0.0, 1.0)
	var hard := clampf((absf(yaw) / MAX_YAW - 0.6) / 0.4, 0.0, 1.0)
	var slide_target := -signf(yaw) * hard * spf * Cfg.f("slide_amount") * 9.0
	if in_air:
		slide_target = 0.0
	var slide_rate := 40.0 if absf(slide_target) > absf(slide_x) else 10.0
	slide_x = move_toward(slide_x, slide_target, slide_rate * delta)
	lateral += slide_x * control
	if absf(slide_x) > 0.5:
		speed = maxf(MIN_SPEED, speed - absf(slide_x) * 1.2 * delta)
	# Fliehkraft: in einer Rechtskurve drückt es das Auto nach links (und umgekehrt).
	lateral += -curvature(distance) * cur_speed * PUSH_FACTOR
	lateral_v = lateral
	hit_kick = move_toward(hit_kick, 0.0, 70.0 * delta)
	var new_x := player.position.x + (lateral + hit_kick) * delta
	if absf(new_x) > limit:
		var wall := signf(new_x)
		new_x = wall * limit
		# Nur ausrichten, wenn die Lenkung in die Wand drückt. Lenkt man davon weg
		# (z. B. gegen die Fliehkraft), darf der Einschlag nicht gebremst werden.
		if -sin(yaw) * wall > 0.0:
			yaw = move_toward(yaw, 0.0, YAW_RATE * delta)
	player.position.x = new_x
	player.rotation.y = yaw - slide_x * 0.06   # Heck bricht aus: Karosserie dreht stärker ein als die Fahrtrichtung
	player.rotation.z = -yaw * 0.12   # Karosserie neigt sich nach außen

	if cockpit_on:
		_cockpit_camera()
	else:
		cam.position.x = lerpf(cam.position.x, player.position.x * 0.6, 6.0 * delta)
		cam.position.y = lerpf(cam.position.y, 4.6 + air_y * 0.5, 6.0 * delta)
		cam.look_at(Vector3(player.position.x * 0.8 + bend_at(20.0) * 0.5, 1.2 + rise_at(12.0) * 0.6 + air_y * 0.5, -10.0))
		cam.rotation.x += atan(grade_at(0.0)) * 0.8   # Kamera kippt mit dem Hang: der Horizont wandert
	# Sichtfeld wächst mit dem Tempo (Geschwindigkeitsgefühl), beim Turbo noch mehr
	var fov_target := 68.0 + 14.0 * clampf((speed - MIN_SPEED) / (MAX_SPEED - MIN_SPEED), 0.0, 1.0)
	if turbo_t > 0.0:
		fov_target += 14.0
	cam.fov = lerpf(cam.fov, fov_target, 4.0 * delta)
	if photo_mode:   # Test-Ansicht: langsam um das Spielerauto kreisen
		photo_a += delta * 0.45
		invuln = 5.0
		cam.fov = 55.0
		if not show_items.is_empty():
			var it: Node3D = show_items[show_idx]
			if it.has_meta("dist"):
				for oi in show_items:
					(oi as Node3D).visible = oi == it
				it.position = Vector3(bend_at(18.0), rise_at(18.0), -18.0)
				it.rotation = Vector3(atan(grade_at(18.0)), -atan(slope_at(18.0)), 0.0)
			var big: bool = bool(it.get_meta("big", false))
			var dist: float = float(it.get_meta("dist", 13.0 if big else 1.5))
			var hgt: float = float(it.get_meta("hgt", 5.0 if big else 0.7))
			show_a += delta * 0.5
			cam.position = it.position + Vector3(sin(show_a) * dist, hgt, cos(show_a) * dist)
			cam.look_at(it.position + Vector3(0, float(it.get_meta("look", hgt * 0.8 if big else 0.25)), 0))
		else:
			cam.position = player.position + Vector3(sin(photo_a) * 6.5, 2.6, cos(photo_a) * 6.5)
			cam.look_at(player.position + Vector3(0, 0.8, 0))


# ---------------------------------------------------------------- Spiel-Schleife
func _update_fps(delta: float) -> void:
	fps_t += delta
	fps_n += 1
	fps_worst = maxf(fps_worst, delta)
	if delta > 0.033:
		fps_hitches += 1
	if fps_t >= 1.0:
		if fps_label.visible:
			fps_label.text = "Qualität: %s   %d FPS   längster Frame %.0f ms   Ruckler gesamt: %d" % [Cfg.active["quality"], roundi(float(fps_n) / fps_t), fps_worst * 1000.0, fps_hitches]
		fps_t = 0.0
		fps_n = 0
		fps_worst = 0.0


func _process(delta: float) -> void:
	_update_fps(delta)
	delta = minf(delta, 0.03)   # bei Rucklern nicht durch Gegner hindurchspringen
	for c in clouds:
		var cn: Node3D = c
		cn.position.x += 2.0 * delta
		if cn.position.x > 600.0:
			cn.position.x -= 1200.0
	update_bomb_fx(delta)
	_apply_view()
	if in_menu:
		return
	if boom_t >= 0.0 and not game_over:
		update_boom(delta)
		return
	if game_over:
		over_t += delta
		return

	update_steering(delta)
	update_powerups(delta)
	if not trk.is_empty() and not finishing:
		run_time += delta
		time_left -= delta
		var tk := int(ceil(time_left))
		if time_left < 10.0 and tk != last_tick and tk > 0:
			last_tick = tk
			play_sfx("bump", -8.0, 2.4)
		if time_left <= 0.0:
			time_left = 0.0
			end_kind = "time"
			play_sfx("crash", 0.0, 0.8)
			show_game_over()
			return

	update_speed(delta)
	cur_speed = speed * (1.5 if turbo_t > 0.0 else 1.0)
	distance += cur_speed * delta
	update_dust()
	if Gfx.rain:
		update_rain(delta)
	score = int(distance / 10.0) + bonus

	update_bend()
	update_gates()
	scroll_scenery(cur_speed * delta)
	update_enemies(delta)
	if game_over:
		return
	animate_cars(delta)
	update_audio(delta)
	update_ramps(delta)
	update_air(delta)
	update_goodies(delta)
	spawn(delta)
	update_hud(delta)
	if finishing:
		finish_t += delta
		if finish_t > 3.4:
			end_kind = "finish"
			show_game_over()


## Gas/Bremse: Tastatur ↑/W und ↓/S. Mit Maus oder Finger: gedrückt halten = Gas,
## im unteren Viertel des Bildschirms = Bremse.
func read_pedals() -> float:
	if finishing:
		return -0.7   # nach dem Ziel ausrollen
	var t := 0.0
	if Input.is_physical_key_pressed(KEY_UP) or Input.is_physical_key_pressed(KEY_W):
		t += 1.0
	if Input.is_physical_key_pressed(KEY_DOWN) or Input.is_physical_key_pressed(KEY_S):
		t -= 1.0
	# Gamepad: rechter Trigger / A = Gas, linker Trigger / B = Bremse
	if Input.is_joy_button_pressed(0, JOY_BUTTON_A) or Input.get_joy_axis(0, JOY_AXIS_TRIGGER_RIGHT) > 0.3:
		t += 1.0
	if Input.is_joy_button_pressed(0, JOY_BUTTON_B) or Input.get_joy_axis(0, JOY_AXIS_TRIGGER_LEFT) > 0.3:
		t -= 1.0
	t = clampf(t, -1.0, 1.0)
	if t == 0.0 and pointer_down:
		var h := get_viewport().get_visible_rect().size.y
		t = -1.0 if pointer_y > h * 0.75 else 1.0
	if t == 0.0 and Cfg.b("auto_gas"):
		t = 1.0   # automatisches Gas: nur Bremsen ist nötig
	return t


func update_speed(delta: float) -> void:
	throttle = read_pedals()
	if throttle > 0.0:
		speed += ACCEL * delta
	elif throttle < 0.0:
		speed -= BRAKE * delta
	else:
		speed -= COAST * delta
	speed -= grade_at(0.0) * 45.0 * delta   # bergauf langsamer, bergab schneller
	speed = clampf(speed, MIN_SPEED, MAX_SPEED)


func update_powerups(delta: float) -> void:
	turbo_t = maxf(0.0, turbo_t - delta)
	shield_t = maxf(0.0, shield_t - delta)
	double_t = maxf(0.0, double_t - delta)
	magnet_t = maxf(0.0, magnet_t - delta)
	ghost_t = maxf(0.0, ghost_t - delta)
	if (ghost_t > 0.0) != ghost_look:
		ghost_look = ghost_t > 0.0
		_set_ghost_look(player, ghost_look)
	if slow_t > 0.0:
		slow_t = maxf(0.0, slow_t - delta / maxf(Engine.time_scale, 0.05))   # zählt in echten Sekunden
		if slow_t <= 0.0:
			Engine.time_scale = 1.0
	invuln = maxf(0.0, invuln - delta)
	shield_mesh.visible = shield_t > 0.0
	player.visible = photo_mode or invuln <= 0.0 or int(invuln * 10.0) % 2 == 0


## Geist: Auto deutlich durchsichtig (Materialkopien mit Alpha), danach wieder normal.
## Die Auto-Teile nutzen meist material_override, das andere Materialien überdeckt, darum wird beides behandelt.
func _ghost_mat(base: Material) -> Material:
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


func _set_ghost_look(n: Node, on: bool) -> void:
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
		_set_ghost_look(c2, on)


func animate_cars(delta: float) -> void:
	spin_wheels(player, cur_speed * delta)
	for o in enemies:
		var e: Enemy = o
		if not e.flung:
			spin_wheels(e.node, e.speed * delta)
	var tail: StandardMaterial3D = player.get_meta("tail_mat")
	tail.emission_energy_multiplier = 5.0 if throttle < 0.0 else 1.6
	for f in flames:
		(f as CPUParticles3D).emitting = turbo_t > 0.0 and not game_over


func spin_wheels(car: Node3D, dist: float) -> void:
	for w in car.get_meta("wheels"):
		var pivot: Node3D = w
		pivot.rotation.x = fposmod(pivot.rotation.x - dist / 0.30, TAU)


## Berghang-Abschnitte der Alpen: (Seite -1/+1/0, Höhenfaktor 0..1) an der Streckenposition s.
func _alpine_wall(s: float) -> Vector2:
	var blk := floorf(s / 170.0)
	var hsh := fposmod(sin(blk * 12.9898 + 4.1) * 43758.5453, 1.0)
	var side := 0.0
	if hsh < 0.34:
		side = -1.0
	elif hsh < 0.68:
		side = 1.0
	if side == 0.0 or s < 200.0:
		return Vector2.ZERO
	var loc := s - blk * 170.0
	var k := clampf(minf(loc, 170.0 - loc) / 45.0, 0.0, 1.0) * clampf((s - 200.0) / 60.0, 0.0, 1.0)
	return Vector2(side, k)


func scroll_scenery(dz: float) -> void:
	var seg_span := SEG_COUNT * SEG_LEN
	for i in segments.size():
		var seg := segments[i]
		var gr := grass[i]
		seg.position.z += dz
		if seg.position.z > 16.0:
			seg.position.z -= seg_span
		var d := -seg.position.z
		var h := rise_at(d)
		var pitch := atan(grade_at(d))
		var bx := bend_at(d)
		seg.position.x = bx
		seg.position.y = h
		seg.rotation = Vector3(pitch, -atan(slope_at(d)), 0.0)
		gr.position = Vector3(bx, h, seg.position.z)
		gr.rotation = Vector3(pitch, 0.0, 0.0)
		if seg.has_meta("hills"):
			var hills: Array = seg.get_meta("hills")
			var hwf := _alpine_wall(distance + d + SEG_LEN * 0.5 + 0.3)   # hinterer (ferner) Rand
			var hwn := _alpine_wall(distance + d - SEG_LEN * 0.5 - 0.3)   # vorderer (naher) Rand
			for hi in 2:
				var hside := -1.0 if hi == 0 else 1.0
				var kf: float = hwf.y if hwf.x == hside else 0.0
				var kn: float = hwn.y if hwn.x == hside else 0.0
				var hnode: GeometryInstance3D = hills[hi]
				hnode.visible = maxf(kf, kn) > 0.01
				if hnode.visible:
					hnode.set_instance_shader_parameter("k_far", kf)
					hnode.set_instance_shader_parameter("k_near", kn)
	for si in scenery.size():
		var t: Node3D = scenery[si]
		t.position.z += dz
		if t.position.z > 14.0:
			t.position.z -= 196.0
			if t.has_meta("sign"):
				_respawn_sign(si, t)
				t = scenery[si]
		var td := -t.position.z
		t.position.x = float(t.get_meta("bx")) + bend_at(td)
		t.position.y = rise_at(td) - 0.3
		if Gfx.biome == 4:   # Dinge, die im Berghang stünden, ausblenden
			var tw := _alpine_wall(distance + td)
			var tbx := float(t.get_meta("bx"))
			t.visible = not (tw.y > 0.08 and signf(tbx) == tw.x and absf(tbx) > 9.9)


# ---------------------------------------------------------------- Kurven
## Krümmung der Strecke an der Streckenposition s (positiv = Rechtskurve).
## Die ersten ~400 Einheiten sind gerade, danach werden die Kurven stärker.
func curvature(s: float) -> float:
	if not trk.is_empty():
		return CURVE_AMP * 0.45 * Tracks.curve_val(trk["sections"], trk_starts, s)
	var ramp := clampf(s / 400.0, 0.0, 1.0)
	return CURVE_AMP * (1.4 if Gfx.biome == 4 else 1.0) * ramp * (0.7 * sin(s * 0.012) + 0.3 * sin(s * 0.031 + 2.0) + 0.25 * sin(s * 0.057 + 0.7))


## Höhenprofil der Strecke an der Streckenposition s (Hügel rauf und runter).
func elevation(s: float) -> float:
	if not trk.is_empty():
		return Tracks.height_val(trk["sections"], trk_starts, s) * HILL_AMP / 12.0
	var ramp := clampf(s / 150.0, 0.0, 1.0)
	return ramp * HILL_AMP * (1.6 if Gfx.biome == 4 else 1.0) * (sin(s * 0.008) + 0.5 * sin(s * 0.019 + 1.0))


## Rechnet für jeden Abstand nach vorn den seitlichen Versatz und die Höhe der Straße aus.
## Spiellogik (Spuren, Kollisionen) bleibt gerade und flach; nur die Darstellung biegt sich.
func update_bend() -> void:
	var off := 0.0
	var sl := 0.0
	for i in BEND_N:
		bend[i] = off
		slopes[i] = sl
		sl += curvature(distance + i * BEND_STEP) * BEND_STEP
		off += sl * BEND_STEP
	var e0 := elevation(distance)
	for i in BEND_N:
		var pos := distance + i * BEND_STEP
		rise[i] = elevation(pos) - e0
		grade[i] = elevation(pos + 0.5) - elevation(pos - 0.5)


func sample(arr: PackedFloat32Array, d: float) -> float:
	var f := clampf(d, 0.0, (BEND_N - 2) * BEND_STEP) / BEND_STEP
	var i := int(f)
	return lerpf(arr[i], arr[i + 1], f - float(i))


func bend_at(d: float) -> float:
	return sample(bend, d)


func slope_at(d: float) -> float:
	return sample(slopes, d)


func rise_at(d: float) -> float:
	if d < 0.0:
		return grade[0] * d   # hinter dem Auto setzt sich die Neigung gerade fort
	return sample(rise, d)


func grade_at(d: float) -> float:
	return sample(grade, d)


# ---------------------------------------------------------------- Gegner
func update_enemies(delta: float) -> void:
	for i in range(enemies.size() - 1, -1, -1):
		var e: Enemy = enemies[i]
		update_enemy_speed(e, delta)
		e.z += (cur_speed - e.speed) * delta
		if e.hunter and not e.flung:
			update_hunter(e, delta)
		if e.flung:
			e.x += e.vx * delta
			e.node.rotation.y += e.spin * delta
			e.node.rotation.z += e.spin * 0.5 * delta
		var d := -e.z
		var ey := rise_at(d)
		if e.flung:
			ey += 0.8
		else:
			ey += ramp_height_at(e.x, e.z)
		e.node.position = Vector3(e.x + bend_at(d), ey, e.z)
		if not e.flung:
			e.node.rotation = Vector3(atan(grade_at(d)), -atan(slope_at(d)), 0.0)

		if e.z > (45.0 if e.hunter else 14.0) or e.z < SPAWN_Z - 40.0 or absf(e.x) > ROAD_HALF + 14.0:
			e.node.queue_free()
			enemies.remove_at(i)
			continue

		if not e.flung and air_y < 1.3:   # in der Luft fliegt man über Gegner hinweg
			var dx := e.x - player.position.x
			var dz := e.z - player.position.z
			var pen_x := CAR_W - absf(dx)
			var pen_z := CAR_L - absf(dz)
			if pen_x > 0.0 and pen_z > 0.0:
				e.near_done = true
				if in_air and air_y > 0.25:
					stomp(e, dx)   # von oben gelandet: Bonuspunkte statt Schaden
				elif e.hunter and e.phase < 2:
					hunter_contact(e, dx)
				else:
					# Seitlicher Kontakt (pen_x < pen_z) = wegschubsen, sonst Auffahren
					on_enemy_contact(e, dx, pen_x < pen_z)
			elif not e.near_done and absf(dz) < 2.4 and absf(dx) < CAR_W + 1.0 and not in_air:
				# Beinahe-Treffer: dicht vorbeigefahren, ohne zu berühren
				e.near_done = true
				award(15, "KNAPP!")
				play_sfx("bump", -16.0, 1.9)


## Tempo eines Gegners: Wunschtempo, am Hang angepasst, hinter einem langsameren
## Vordermann in derselben Spur wird abgebremst (kein Durchfahren).
func update_enemy_speed(e: Enemy, delta: float) -> void:
	if e.flung:
		return
	if e.hunter:
		var rel := 12.0
		if e.phase < 2:
			rel = 17.0 if e.z > player.position.z + 9.0 else 3.0
		e.speed = cur_speed + rel
		return
	var target := e.want - grade_at(-e.z) * 40.0   # bergauf langsamer, bergab schneller
	for o in enemies:
		var other: Enemy = o
		if other == e or other.flung or absf(other.x - e.x) > 2.5:
			continue
		if other.z < e.z:   # liegt weiter vorn
			var gap := e.z - other.z - CAR_L
			if gap < 16.0:
				target = minf(target, other.speed * (0.8 if gap < 6.0 else 1.0))
	target = maxf(target, 8.0)
	var rate := 14.0 if target > e.speed else 30.0
	e.speed = move_toward(e.speed, target, rate * delta)


## Auf ein Auto gesprungen: kein Schaden, dafür Bonuspunkte. Das Auto wird weggeschleudert,
## du federst wieder hoch und kannst auf das nächste Auto springen.
func stomp(e: Enemy, dx: float) -> void:
	var dir := signf(dx)
	if dir == 0.0:
		dir = 1.0 if rng.randf() < 0.5 else -1.0
	fling(e, dir)
	kills += 1
	award(250 if e.hunter else 150, "AUF DAS AUTO GESPRUNGEN!")
	air_y = maxf(air_y, 1.35)
	air_vy = 11.0
	play_sfx("crash", -4.0, rng.randf_range(1.2, 1.4))


func on_enemy_contact(e: Enemy, dx: float, is_side: bool) -> void:
	if ghost_t > 0.0 or finishing:
		return   # Geist: fährt durch alles hindurch
	var dir := signf(dx)
	if dir == 0.0:
		dir = 1.0 if rng.randf() < 0.5 else -1.0
	fling(e, dir)

	if is_side:
		kills += 1
		award(25, "GERAMMT")
		play_sfx("bump", -3.0, rng.randf_range(0.9, 1.1))
	elif turbo_t > 0.0:
		kills += 1
		award(50, "TURBO-RAMMER")
		play_sfx("crash", -4.0, rng.randf_range(1.0, 1.2))
	elif (cur_speed - e.speed) * 1.6 < Cfg.f("bump_kmh"):
		# langsames Anschieben (Annäherung unter der Grenze): nur ein Rempler, kein Schaden
		speed = maxf(MIN_SPEED, speed * 0.9)
		show_banner("RAMPLER")
		play_sfx("bump", -2.0, rng.randf_range(0.8, 0.95))
	elif shield_t > 0.0:
		shield_t = 0.0   # Schild hält genau einen Auffahrunfall
		award(10, "SCHILD HÄLT")
		play_sfx("bump", 0.0, 0.8)
	elif invuln <= 0.0:
		play_sfx("crash", 0.0, rng.randf_range(0.9, 1.05))
		health -= 1
		combo = 0
		combo_t = 0.0
		invuln = Cfg.f("invuln_time")
		if cur_speed >= ROLLOVER_SPEED:
			# harter Aufprall bei hohem Tempo: das Auto überschlägt sich nach vorn
			crash_t = CRASH_TIME
			crash_start = -1.3
			speed = maxf(MIN_SPEED, speed * 0.4)
			show_msg("ÜBERSCHLAG!")
		else:
			speed = maxf(MIN_SPEED, speed * 0.6)
		if health <= 0:
			end_game()


## Punkte mit Kombo-Faktor: jedes Ereignis innerhalb von COMBO_TIME verlängert den Kombo,
## alle 3 Ereignisse steigt der Faktor (bis ×6).
func award(points: int, label: String = "") -> void:
	combo += 1
	combo_t = COMBO_TIME
	var mult := mini(1 + int(combo / 3.0), 6)
	var pts := points * mult * (2 if double_t > 0.0 else 1)
	bonus += pts
	if label != "":
		show_banner("%s  +%d" % [label, pts])


func show_banner(text: String) -> void:
	banner.text = text
	banner_t = 1.8


## Jäger: taucht von hinten auf, fährt neben dich und steuert dann seitlich in dich hinein.
## Lenkst du im richtigen Moment selbst in ihn hinein, schießt du ihn ab.
func update_hunter(e: Enemy, delta: float) -> void:
	e.blink_t += delta
	if e.bar_mat != null:
		var red := int(e.blink_t * 8.0) % 2 == 0
		var c := Color(1.0, 0.1, 0.1) if red else Color(0.15, 0.35, 1.0)
		var c2 := Color(0.15, 0.35, 1.0) if red else Color(1.0, 0.1, 0.1)
		e.bar_mat.albedo_color = c
		e.bar_mat.emission = c
		e.bar_mat2.albedo_color = c2
		e.bar_mat2.emission = c2
	var lim := ROAD_HALF - 1.3
	if e.phase == 0:
		var target := clampf(player.position.x + e.side * 3.0, -lim, lim)
		e.x = move_toward(e.x, target, 8.0 * delta)
		if absf(e.z - player.position.z) < 6.5:
			e.phase = 1
			e.attack_t = 0.0
	elif e.phase == 1:
		e.attack_t += delta
		var dir := signf(player.position.x - e.x)
		e.x = clampf(e.x + dir * 11.0 * delta, -lim, lim)
		if e.z < player.position.z - 8.0 or e.attack_t > 1.6:
			e.phase = 2


func hunter_contact(e: Enemy, dx: float) -> void:
	if ghost_t > 0.0 or finishing:
		return
	var toward := signf(e.x - player.position.x)   # Richtung vom Spieler zum Jäger
	if toward == 0.0:
		toward = e.side
	var push := lateral_v * toward                  # >0: der Spieler lenkt in den Jäger hinein
	if push > 5.0 or turbo_t > 0.0:
		kills += 1
		award(150, "JÄGER ABGESCHOSSEN!")
		play_sfx("crash", -2.0, rng.randf_range(1.0, 1.15))
		fling(e, toward)
	elif shield_t > 0.0:
		shield_t = 0.0
		kills += 1
		award(60, "SCHILD HÄLT - JÄGER WEG")
		play_sfx("bump", 0.0, 0.8)
		fling(e, toward)
	elif invuln <= 0.0:
		health -= 1
		combo = 0
		combo_t = 0.0
		invuln = Cfg.f("invuln_time")
		hit_kick = -toward * 17.0
		e.phase = 2
		play_sfx("crash", 0.0, rng.randf_range(0.9, 1.0))
		show_banner("GERAMMT!")
		if health <= 0:
			end_game()
	else:
		e.phase = 2


func fling(e: Enemy, dir: float) -> void:
	e.flung = true
	e.vx = dir * rng.randf_range(14.0, 20.0)
	e.spin = dir * rng.randf_range(4.0, 8.0)


func debug_goodies() -> void:
	for k in 11:
		var g := Goodie.new()
		g.x = LANES[k % 3]
		g.z = -14.0 - 9.0 * float(k)
		g.type = k
		g.node = Gfx.build_goodie(k)
		add_child(g.node)
		goodies.append(g)


func debug_stomp() -> void:
	var e := Enemy.new()
	e.x = player.position.x
	e.z = -3.0
	e.want = cur_speed
	e.speed = cur_speed
	e.near_done = true
	e.node = Gfx.build_car(0, Color(0.2, 0.45, 0.55))
	e.node.position = Vector3(e.x, 0.0, e.z)
	add_child(e.node)
	enemies.append(e)
	launch(2.0)
	air_y = 2.2


func debug_lineup() -> void:
	# Test-Taste P: alle Fahrzeugarten mit ihren Varianten (je Reihe 3 Autos)
	var cols := [Color(0.62, 0.63, 0.66), Color(0.95, 0.85, 0.08), Color(0.88, 0.88, 0.90), Color(0.85, 0.30, 0.12), Color(0.55, 0.80, 0.62)]
	var list := []
	for k in 5:
		list.append([k, 0])
	list.append([0, 1])
	list.append([0, 2])
	list.append([1, 1])
	list.append([2, 1])
	list.append([2, 2])
	list.append([2, 3])
	list.append([3, 1])
	list.append([3, 2])
	list.append([4, 1])
	list.append([4, 2])
	for i in list.size():
		var e := Enemy.new()
		e.x = LANES[i % 3]
		e.z = -13.0 - 8.0 * float(i / 3)
		e.want = cur_speed
		e.speed = cur_speed
		e.near_done = true
		var kd: int = list[i][0]
		var col: Color = cols[kd]
		if kd == 0 and list[i][1] == 1:
			col = Color(0.96, 0.74, 0.05)
		e.node = Gfx.build_car(kd, col, false, list[i][1])
		e.node.position = Vector3(e.x, 0.0, e.z)
		add_child(e.node)
		enemies.append(e)


func toggle_carshow() -> void:
	if not show_items.is_empty():
		for it in show_items:
			(it as Node).queue_free()
		show_items.clear()
		photo_mode = false
		return
	var list := [[1, 0], [1, 1], [0, 0], [0, 1], [0, 2], [2, 0], [2, 1], [2, 2], [2, 3], [3, 0], [3, 1], [3, 2], [4, 0], [4, 1], [4, 2]]
	var cols := [Color(0.62, 0.63, 0.66), Color(0.95, 0.85, 0.08), Color(0.88, 0.88, 0.90), Color(0.85, 0.30, 0.12), Color(0.55, 0.80, 0.62)]
	for i in list.size():
		var kd: int = list[i][0]
		var st: int = list[i][1]
		var col: Color = cols[kd]
		if kd == 1:
			col = Color(0.62, 0.07, 0.06)
		if kd == 0 and st == 1:
			col = Color(0.96, 0.74, 0.05)
		var car := Gfx.build_car(kd, col, false, st)
		car.position = Vector3(0.0, 0.0, -18.0)
		car.visible = i == 0
		car.set_meta("big", false)
		car.set_meta("dist", 8.0)
		car.set_meta("hgt", 2.6)
		car.set_meta("look", 1.0)
		add_child(car)
		show_items.append(car)
	show_idx = 0
	photo_mode = true


func toggle_showcase() -> void:
	if not show_items.is_empty():
		for it in show_items:
			(it as Node).queue_free()
		show_items.clear()
		photo_mode = false
		return
	var kinds := ["pine", "pine", "leaf", "birch", "flower", "fern", "mushroom", "bush", "rock", "sign", "sign"]
	var bigs := [true, true, true, true, false, false, false, false, false, true, true]
	for i in kinds.size():
		var item := Gfx.scenery_item(rng, kinds[i])
		item.scale = Vector3.ONE
		item.position = Vector3(-24.0 + 6.0 * float(i), 0.0, -16.0)
		item.set_meta("big", bigs[i])
		add_child(item)
		show_items.append(item)
	show_idx = 0
	photo_mode = true


func spawn_hunter() -> void:
	var e := Enemy.new()
	e.hunter = true
	e.side = -1.0 if rng.randf() < 0.5 else 1.0
	var lim := ROAD_HALF - 1.3
	if absf(player.position.x + e.side * 3.0) > lim:
		e.side = -e.side
	e.x = clampf(player.position.x + e.side * 3.0, -lim, lim)
	e.z = player.position.z + 26.0
	e.speed = cur_speed + 17.0
	e.want = e.speed
	e.node = Gfx.build_car(1, Color(0.95, 0.38, 0.04), true)
	# Warnlicht auf dem Dach
	var bar := make_box(Vector3(0.26, 0.07, 0.14), Color(1.0, 0.1, 0.1), Vector3(-0.17, 1.26, 0.35), true)
	var bar2 := make_box(Vector3(0.26, 0.07, 0.14), Color(0.15, 0.35, 1.0), Vector3(0.17, 1.26, 0.35), true)
	e.bar_mat = bar.material_override as StandardMaterial3D
	e.bar_mat2 = bar2.material_override as StandardMaterial3D
	e.node.add_child(bar)
	e.node.add_child(bar2)
	e.node.position = Vector3(e.x, 0.0, e.z)
	add_child(e.node)
	enemies.append(e)
	show_banner("ACHTUNG: JÄGER VON %s HINTEN!" % ("LINKS" if e.side < 0.0 else "RECHTS"))
	play_sfx("siren", Cfg.f("siren_db"))


func spawn_enemy() -> void:
	var lane := rng.randi() % LANES.size()
	var x: float = LANES[lane]
	for o in enemies:
		var other: Enemy = o
		if not other.flung and absf(other.z - SPAWN_Z) < 20.0 and absf(other.x - x) < 2.5:
			return
	var e := Enemy.new()
	e.x = x
	e.z = SPAWN_Z
	e.want = BASE_SPEED * rng.randf_range(0.3, 0.85)   # jedes Auto fährt anders schnell
	e.speed = e.want
	var kr := rng.randf()
	var kind := 0 if kr < 0.26 else (1 if kr < 0.44 else (2 if kr < 0.56 else (3 if kr < 0.80 else 4)))
	# Jede Fahrzeugart hat eigene Farben, Zubehör-Varianten und ein eigenes Tempo
	var pal: Array = enemy_colors
	var style := 0
	match kind:
		0:
			pal = [Color(0.06, 0.06, 0.07), Color(0.62, 0.63, 0.66), Color(0.08, 0.12, 0.25), Color(0.35, 0.07, 0.09), Color(0.25, 0.26, 0.28)]
			var sr := rng.randf()
			style = 1 if sr < 0.22 else (2 if sr < 0.45 else 0)
			if style == 1:
				pal = [Color(0.96, 0.74, 0.05)]   # Taxi
		1:
			pal = [Color(0.95, 0.85, 0.08), Color(0.10, 0.45, 0.85), Color(0.35, 0.75, 0.12), Color(0.85, 0.85, 0.86), Color(0.45, 0.10, 0.55)]
			style = 1 if rng.randf() < 0.55 else 0
			e.want = BASE_SPEED * rng.randf_range(0.6, 0.95)   # Sportwagen fahren schneller
		2:
			pal = [Color(0.88, 0.88, 0.90), Color(0.92, 0.90, 0.80), Color(0.25, 0.45, 0.70), Color(0.20, 0.50, 0.30)]
			style = rng.randi() % 4   # 0 schlicht, 1 Dachträger, 2 Lieferwagen, 3 Pannenhelfer
			e.want = BASE_SPEED * rng.randf_range(0.25, 0.55)   # Transporter sind träge
		3:
			pal = [Color(0.85, 0.30, 0.12), Color(0.15, 0.55, 0.60), Color(0.85, 0.85, 0.86), Color(0.30, 0.32, 0.55), Color(0.60, 0.52, 0.38)]
			style = rng.randi() % 3   # 0 schlicht, 1 Dachbox, 2 Surfbrett
		4:
			pal = [Color(0.55, 0.80, 0.62), Color(0.92, 0.62, 0.72), Color(0.55, 0.75, 0.92), Color(0.95, 0.88, 0.45)]
			style = rng.randi() % 3   # 0 schlicht, 1 Koffer, 2 Wimpel
	e.speed = e.want
	e.node = Gfx.build_car(kind, pal[rng.randi() % pal.size()], false, style)
	e.node.position = Vector3(x, 0.0, SPAWN_Z)
	add_child(e.node)
	enemies.append(e)


# ---------------------------------------------------------------- Goodies
func spawn_goodie() -> void:
	var x: float = LANES[rng.randi() % LANES.size()]
	for o in enemies:
		var other: Enemy = o
		if not other.flung and absf(other.z - SPAWN_Z) < 12.0 and absf(other.x - x) < 2.5:
			return
	var type := _pick_goodie()

	var g := Goodie.new()
	g.x = x
	g.z = SPAWN_Z
	g.type = type
	g.node = Gfx.build_goodie(type)
	g.node.position = Vector3(x, 1.0, SPAWN_Z)
	add_child(g.node)
	goodies.append(g)


## Zufällige Goodie-Art. Reparatur gibt es nur, wenn Leben fehlen.
func _pick_goodie() -> int:
	var table := [
		[GoodieType.TURBO, 24.0], [GoodieType.SHIELD, 20.0], [GoodieType.REPAIR, 14.0], [GoodieType.STAR, 20.0],
		[GoodieType.DOUBLE, 9.0], [GoodieType.BOMB, 7.0], [GoodieType.MAGNET, 8.0],
		[GoodieType.SLOWMO, 9.0], [GoodieType.SPRING, 9.0], [GoodieType.GHOST, 9.0],
	]
	if not trk.is_empty():
		table.append([GoodieType.TIME, 16.0])   # Stoppuhr gibt es nur auf den Strecken
	var total := 0.0
	for t in table:
		if t[0] == GoodieType.REPAIR and health >= MAX_HEALTH:
			continue
		total += t[1]
	var r := rng.randf() * total
	for t in table:
		if t[0] == GoodieType.REPAIR and health >= MAX_HEALTH:
			continue
		r -= t[1]
		if r <= 0.0:
			return t[0]
	return GoodieType.TURBO


func update_goodies(delta: float) -> void:
	for i in range(goodies.size() - 1, -1, -1):
		var g: Goodie = goodies[i]
		g.t += delta
		g.z += cur_speed * delta
		if magnet_t > 0.0 and g.z > SPAWN_Z * 0.95:
			g.x = move_toward(g.x, player.position.x - bend_at(-g.z), 22.0 * delta)   # Magnet zieht zur Spur des Spielers
		g.node.position = Vector3(g.x + bend_at(-g.z), rise_at(-g.z) + 1.0 + sin(g.t * 4.0) * 0.2, g.z)
		g.node.rotation.y += 3.0 * delta

		if absf(g.x - player.position.x) < 1.5 and absf(g.z - player.position.z) < 2.4 and air_y < 1.8:
			collect(g.type)
			g.node.queue_free()
			goodies.remove_at(i)
		elif g.z > 12.0:
			g.node.queue_free()
			goodies.remove_at(i)


func collect(type: int) -> void:
	match type:
		GoodieType.TURBO:
			turbo_t += TURBO_TIME    # addiert sich; schneller + rammt alles weg
			play_sfx("turbo", -3.0)
		GoodieType.SHIELD:
			shield_t = SHIELD_TIME   # fängt einen Auffahrunfall ab
			play_sfx("shield", -4.0)
		GoodieType.REPAIR:
			health = mini(health + 1, MAX_HEALTH)
			play_sfx("repair", -4.0)
		GoodieType.STAR:
			award(150, "MÜNZE")
			play_sfx("repair", -3.0, 1.7)
		GoodieType.DOUBLE:
			double_t = Cfg.f("double_time")
			show_banner("DOPPELTE PUNKTE!")
			play_sfx("shield", -3.0, 1.4)
		GoodieType.MAGNET:
			magnet_t = Cfg.f("magnet_time")
			show_banner("MAGNET!")
			play_sfx("turbo", -5.0, 1.5)
		GoodieType.BOMB:
			_bomb()
		GoodieType.SLOWMO:
			slow_t = Cfg.f("slow_time")
			Engine.time_scale = 0.55
			show_banner("ZEITLUPE!")
			play_sfx("shield", -3.0, 0.7)
		GoodieType.SPRING:
			launch(13.0)   # Sprungfeder: hoch hinaus, auch mitten auf der Straße
			show_banner("SPRUNGFEDER!")
			play_sfx("launch", -2.0, 1.2)
		GoodieType.TIME:
			if trk.is_empty():
				award(150, "ZEIT")
			else:
				var tg := Cfg.f("time_goodie")
				time_left += tg
				time_pop = 2.0
				time_pop_val = tg
				show_banner("+%d SEKUNDEN!" % int(tg))
			play_sfx("repair", -2.0, 1.5)
		GoodieType.GHOST:
			ghost_t = Cfg.f("ghost_time")
			show_banner("GEIST!")
			play_sfx("shield", -3.0, 1.8)
	award(20)


## Bombe: schleudert alle Autos auf der Straße weg.
func _bomb() -> void:
	var n := 0
	for o in enemies:
		var e: Enemy = o
		if e.flung or e.z < SPAWN_Z * 0.8 or e.z > 14.0:
			continue
		var dir := signf(e.x - player.position.x)
		if dir == 0.0:
			dir = 1.0 if rng.randf() < 0.5 else -1.0
		fling(e, dir)
		n += 1
		kills += 1
		_bomb_blast(e.node.position + Vector3(0.0, 0.9, 0.0), 0.05 + 0.04 * float(n))
	_bomb_wave()
	play_sfx("explosion", -2.0, 1.2)
	award(30 * n, "BOMBE! %d AUTOS" % n if n > 0 else "BOMBE!")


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
	add_child(mi)
	bomb_fx.append({"node": mi, "mat": mat, "color": col, "delay": delay, "size": size, "life": life, "rise": rise, "ring": ring})


## Feuerball, Funken und Rauch über einem weggeschleuderten Auto.
func _bomb_blast(pos: Vector3, delay: float) -> void:
	for k in 3:
		_bomb_orb(pos + Vector3(rng.randf_range(-0.8, 0.8), rng.randf_range(-0.2, 0.9), rng.randf_range(-0.8, 0.8)),
			[Color(1.8, 1.1, 0.4), Color(1.5, 0.6, 0.12), Color(1.2, 0.35, 0.05)][k],
			rng.randf_range(1.8, 2.8), rng.randf_range(0.5, 0.8), delay + 0.05 * float(k), rng.randf_range(1.5, 3.5))
	make_burst(pos, 70, 1.2, Vector2(8.0, 24.0), 90.0, Vector3(0, -22.0, 0), Vector2(0.4, 0.9),
		Color(3.0, 2.0, 0.8, 1.0), Color(1.6, 0.35, 0.05, 0.0), true, true)
	make_burst(pos, 14, 1.8, Vector2(2.0, 6.0), 40.0, Vector3(0, 3.0, 0), Vector2(1.6, 3.0),
		Color(0.10, 0.09, 0.09, 0.85), Color(0.18, 0.17, 0.17, 0.0), false, false, 0.6)


## Bombe: gleißender Blitz, riesiger Feuerball, Druckwelle, Funkenregen, Licht und Kamerawackeln.
func _bomb_wave() -> void:
	var o := player.position + Vector3(0.0, 0.8, 0.0)
	_bomb_orb(o, Color(2.2, 2.0, 1.6), 4.0, 0.22, 0.0, 0.0)   # weißglühender Kern
	for k in 4:
		_bomb_orb(o + Vector3(rng.randf_range(-1.5, 1.5), rng.randf_range(0.0, 1.5), rng.randf_range(-1.5, 1.5)),
			[Color(1.6, 0.9, 0.3), Color(1.5, 0.6, 0.12), Color(1.2, 0.4, 0.06), Color(1.0, 0.28, 0.04)][k],
			rng.randf_range(4.0, 6.0), rng.randf_range(0.7, 1.0), 0.04 * float(k), rng.randf_range(2.0, 4.0))
	var ro := Vector3(o.x, o.y - 0.7, o.z)
	_bomb_orb(ro, Color(1.6, 1.2, 0.8), 60.0, 0.75, 0.0, 0.0, true)   # schnelle Druckwelle
	_bomb_orb(ro, Color(1.2, 0.55, 0.15), 38.0, 1.0, 0.1, 0.0, true)   # zweite, langsamere Welle
	make_burst(o, 260, 1.8, Vector2(14.0, 42.0), 100.0, Vector3(0, -24.0, 0), Vector2(0.4, 1.0),
		Color(3.0, 2.2, 0.9, 1.0), Color(1.6, 0.35, 0.05, 0.0), true, true)
	make_burst(o, 60, 1.2, Vector2(5.0, 14.0), 60.0, Vector3(0, 1.0, 0), Vector2(1.5, 3.2),
		Color(2.0, 1.0, 0.25, 0.9), Color(0.9, 0.2, 0.04, 0.0), true, false, 0.7)
	make_smoke(o + Vector3(0.0, 0.3, 0.0))
	bomb_t = 0.0
	boom_light.position = o + Vector3(0.0, 1.5, 0.0)
	boom_light.omni_range = 50.0
	boom_light.light_energy = 35.0
	# Blitz im Bild
	var fl := ColorRect.new()
	fl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fl.color = Color(1.0, 0.95, 0.8, 0.9)
	vignette.get_parent().add_child(fl)
	var tf := create_tween()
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
	boom_light.light_energy = maxf(0.0, 35.0 * (1.0 - bomb_t / 0.7))
	var shake := maxf(0.0, 1.0 - bomb_t / 0.7)
	cam.h_offset = rng.randf_range(-1.0, 1.0) * 0.5 * shake
	cam.v_offset = rng.randf_range(-1.0, 1.0) * 0.5 * shake
	if not alive and bomb_t > 0.9:
		for f in bomb_fx:
			if is_instance_valid(f["node"]):
				(f["node"] as Node).queue_free()
		bomb_fx.clear()
		bomb_t = -1.0
		cam.h_offset = 0.0
		cam.v_offset = 0.0
		boom_light.light_energy = 0.0


# ---------------------------------------------------------------- Rampen und Sprünge
func spawn_ramp() -> void:
	var r := Ramp.new()
	r.x = LANES[rng.randi() % LANES.size()]
	r.z = SPAWN_Z
	r.node = Gfx.build_ramp(RAMP_HALF_W, RAMP_LEN, RAMP_H)
	r.node.position = Vector3(r.x, 0.0, SPAWN_Z)
	add_child(r.node)
	ramps.append(r)


## Höhe der Rampenoberfläche an der Stelle (x, z); 0 wenn dort keine Rampe liegt.
func ramp_height_at(x: float, z: float) -> float:
	var best := 0.0
	for o in ramps:
		var r: Ramp = o
		if absf(x - r.x) < RAMP_HALF_W:
			var t := (r.z + RAMP_LEN * 0.5 - z) / RAMP_LEN
			if t >= 0.0 and t <= 1.0:
				best = maxf(best, t * RAMP_H)
	return best


func update_ramps(delta: float) -> void:
	ground_y = 0.0
	ramp_pitch = 0.0
	for i in range(ramps.size() - 1, -1, -1):
		var r: Ramp = ramps[i]
		r.z += cur_speed * delta
		var d := -r.z
		r.node.position = Vector3(r.x + bend_at(d), rise_at(d), r.z)
		r.node.rotation = Vector3(atan(grade_at(d)), -atan(slope_at(d)), 0.0)

		if not r.used and not in_air and absf(r.x - player.position.x) < RAMP_HALF_W + 0.3:
			var t := (r.z + RAMP_LEN * 0.5) / RAMP_LEN   # 0 = Rampenanfang beim Auto, 1 = Rampenende
			if t >= 0.0 and t < 1.0:
				ground_y = maxf(ground_y, t * RAMP_H)
				ramp_pitch = atan(RAMP_H / RAMP_LEN)
			elif t >= 1.0 and t < 1.6:
				r.used = true
				air_y = RAMP_H
				launch(6.0 + cur_speed * 0.1)   # schneller = weiter und höher

		if r.z > RAMP_LEN + 14.0:
			r.node.queue_free()
			ramps.remove_at(i)


func launch(vy: float) -> void:
	in_air = true
	air_vy = vy
	air_t = 0.0
	flip_ang = 0.0
	flip_vel = 0.0
	crash_t = 0.0
	play_sfx("launch", -5.0)


## Salto in der Luft: ↑ = vorwärts, ↓ = rückwärts. Mit Maus/Finger: oberes Viertel
## des Bildschirms = vorwärts, unteres Viertel = rückwärts.
func flip_input() -> float:
	var f := 0.0
	if Input.is_physical_key_pressed(KEY_UP) or Input.is_physical_key_pressed(KEY_W):
		f -= 1.0
	if Input.is_physical_key_pressed(KEY_DOWN) or Input.is_physical_key_pressed(KEY_S):
		f += 1.0
	if f == 0.0 and pointer_down:
		var h := get_viewport().get_visible_rect().size.y
		if pointer_y < h * 0.25:
			f = -1.0
		elif pointer_y > h * 0.75:
			f = 1.0
	return f


func update_air(delta: float) -> void:
	crash_t = maxf(0.0, crash_t - delta)
	var extra_rot := 0.0
	var hop := 0.0
	if in_air:
		air_vy -= GRAVITY * delta
		air_y += air_vy * delta
		air_t += delta
		var f := flip_input()
		flip_vel = move_toward(flip_vel, f * FLIP_RATE, 45.0 * delta)
		flip_ang += flip_vel * delta
		if f == 0.0:
			# ohne Eingabe dreht sich das Auto von selbst wieder auf die Räder
			flip_ang = move_toward(flip_ang, roundf(flip_ang / TAU) * TAU, 2.5 * delta)
		if air_y <= 0.0:
			air_y = 0.0
			air_vy = 0.0
			in_air = false
			award(int(air_t * 40.0))   # Bonus für die Flugzeit
			play_sfx("land", linear_to_db(clampf(air_t, 0.25, 1.0)) - 2.0)
			land_flip()
		else:
			extra_rot = flip_ang
	else:
		air_y = ground_y
	if crash_t > 0.0:
		var p := 1.0 - crash_t / CRASH_TIME
		extra_rot = lerpf(crash_start, signf(crash_start) * TAU, p)
		hop = sin(p * PI) * 1.2
	player.position.y = air_y + hop
	var pitch := atan(grade_at(0.0)) + ramp_pitch
	if in_air:
		pitch += clampf(air_vy * 0.03, -0.35, 0.35)   # Nase hoch beim Steigen, runter beim Fallen
	player.rotation.x = pitch + extra_rot


func land_flip() -> void:
	var off := wrapf(flip_ang, -PI, PI)
	var flips := int(roundf(absf(flip_ang) / TAU))
	if absf(off) <= FLIP_TOLERANCE:
		if flips > 0:
			var pts := 100 * flips * flips
			award(pts)
			play_sfx("salto", -3.0)
			if flips > 1:
				show_msg("%dFACHER SALTO  +%d" % [flips, pts])
			else:
				show_msg("SALTO  +%d" % pts)
	else:
		# schief gelandet: das Auto überschlägt sich
		crash_t = CRASH_TIME
		crash_start = off
		play_sfx("crash", 0.0, 0.9)
		if shield_t > 0.0:
			shield_t = 0.0
			show_msg("ÜBERSCHLAG – Schild hat gehalten")
		else:
			health -= 1
			invuln = maxf(invuln, Cfg.f("invuln_time"))
			speed = maxf(MIN_SPEED, speed * 0.4)
			show_msg("ÜBERSCHLAG!")
			if health <= 0:
				end_game()
	flip_ang = 0.0
	flip_vel = 0.0


func show_msg(text: String) -> void:
	trick_msg = text
	trick_t = 2.0


## Schwierigkeit entlang der Strecke (0 = leicht, über 1 = sehr schwer).
func track_diff() -> float:
	var p := clampf(distance / maxf(trk_len, 1.0), 0.0, 1.0)
	return lerpf(float(trk["d0"]), float(trk["d1"]), p)


func spawn(delta: float) -> void:
	var in_track := not trk.is_empty()
	if finishing:
		return
	var near_end := in_track and distance > trk_len - 120.0   # kurz vor dem Ziel bleibt die Straße frei
	spawn_enemy_t -= delta
	if spawn_enemy_t <= 0.0:
		var gapf := clampf(1.6 - distance / 6000.0, 0.6, 1.6)
		if in_track:
			gapf = clampf(1.5 - track_diff(), 0.45, 1.6) / maxf(Tracks.traffic_at(trk["sections"], trk_starts, distance + 200.0), 0.3)
		spawn_enemy_t = rng.randf_range(0.5, 1.2) * Cfg.f("enemy_gap") * gapf \
			* clampf(40.0 / cur_speed, 0.5, 1.2)
		if not near_end:
			spawn_enemy()
	if not in_track:
		# Abschnitte: alle LEVEL_LEN Meter wird es schwerer, dafür gibt es Punkte
		var new_level := 1 + int(distance / LEVEL_LEN)
		if new_level > level:
			level = new_level
			award(100 * (level - 1), "ABSCHNITT %d" % level)
			play_sfx("salto", -4.0)
	hunter_t -= delta
	if hunter_t <= 0.0:
		if in_track:
			hunter_t = _rr("hunter_min", "hunter_max") / (1.0 + 1.5 * track_diff())
		else:
			hunter_t = _rr("hunter_min", "hunter_max") / (1.0 + 0.2 * float(level - 1))
		if not in_air and distance > (300.0 if not in_track else 700.0) and not near_end:
			if not in_track or track_diff() > 0.2:
				spawn_hunter()
	spawn_ramp_t -= delta
	if spawn_ramp_t <= 0.0:
		spawn_ramp_t = _rr("ramp_min", "ramp_max")
		if not near_end:
			spawn_ramp()
	spawn_goodie_t -= delta
	if spawn_goodie_t <= 0.0:
		spawn_goodie_t = _rr("goodie_min", "goodie_max")
		spawn_goodie()


## Zufallszahl zwischen zwei Einstellungswerten (auch wenn der Nutzer sie vertauscht hat).
func _rr(a: String, b: String) -> float:
	var x := Cfg.f(a)
	var y := Cfg.f(b)
	return rng.randf_range(minf(x, y), maxf(x, y))


# ---------------------------------------------------------------- HUD / Ende
func update_hud(delta: float) -> void:
	var pedal := "GAS" if throttle > 0.0 else ("BREMSE" if throttle < 0.0 else "")
	if in_air:
		pedal = "SPRUNG!"
	var g := grade_at(0.0)
	if g > 0.05:
		pedal += "  BERGAUF"
	elif g < -0.05:
		pedal += "  BERGAB"
	if score > best and best > 0 and not new_record_shown:
		new_record_shown = true
		show_banner("NEUER REKORD!")
		play_sfx("salto", -2.0)
	var t := "PUNKTE %d    REKORD %d    LEBEN %d/%d    %d km/h    %s" % [score, maxi(best, score), maxi(health, 0), MAX_HEALTH, int(cur_speed * 1.6), pedal]
	update_motivation(delta)
	turbo_fx = move_toward(turbo_fx, 1.0 if turbo_t > 0.0 else 0.0, 4.0 * delta)
	var vm := vignette.material as ShaderMaterial
	vm.set_shader_parameter("speed", clampf((speed - MIN_SPEED) / (MAX_SPEED - MIN_SPEED), 0.0, 1.0))
	vm.set_shader_parameter("turbo", turbo_fx)
	if trick_t > 0.0:
		trick_t -= delta
		t += "\n" + trick_msg
	if turbo_t > 0.0:
		t += "\nTURBO %.1f s" % turbo_t
	if shield_t > 0.0:
		t += "\nSCHILD %.1f s" % shield_t
	if double_t > 0.0:
		t += "\nPUNKTE x2 %.1f s" % double_t
	if magnet_t > 0.0:
		t += "\nMAGNET %.1f s" % magnet_t
	var safe_t := maxf(maxf(invuln, ghost_t), maxf(shield_t, turbo_t))   # allgemein: wie lange noch kein Schaden möglich ist
	if safe_t > 0.0:
		t += "\nUNVERLETZLICH %.1f s" % safe_t
	if slow_t > 0.0:
		t += "\nZEITLUPE %.1f s" % slow_t
	if ghost_t > 0.0:
		t += "\nGEIST %.1f s" % ghost_t
	hud.text = t
	arcade_hud.score = score
	arcade_hud.best = best
	arcade_hud.record_flash = new_record_shown
	arcade_hud.health = maxi(health, 0)
	arcade_hud.max_health = MAX_HEALTH
	arcade_hud.kmh = cur_speed * 1.6
	arcade_hud.kmh_max = MAX_SPEED * 1.6
	arcade_hud.pedal = pedal
	arcade_hud.turbo_on = turbo_t > 0.0
	arcade_hud.trick = trick_msg if trick_t > 0.0 else ""
	arcade_hud.trick_a = trick_t
	arcade_hud.safe_t = safe_t
	arcade_hud.track = not trk.is_empty()
	if arcade_hud.track:
		arcade_hud.time_left = time_left
		arcade_hud.progress = clampf(distance / trk_len, 0.0, 1.0)
		arcade_hud.marks = cp_marks
		arcade_hud.marks_done = cp_done
		arcade_hud.sect = cp_done + 1
		arcade_hud.sect_n = cp_marks.size() + 1
		arcade_hud.diff = track_diff()
		arcade_hud.track_name = str(trk["name"])
		arcade_hud.pop_a = time_pop
		arcade_hud.pop_v = time_pop_val
		if time_pop > 0.0:
			time_pop -= delta
	var pw: Array = []
	if turbo_t > 0.0:
		pw.append(["TURBO", turbo_t, Color(1.0, 0.55, 0.12)])
	if shield_t > 0.0:
		pw.append(["SCHILD", shield_t, Color(0.35, 0.8, 1.0)])
	if double_t > 0.0:
		pw.append(["PUNKTE x2", double_t, Color(0.75, 0.45, 1.0)])
	if magnet_t > 0.0:
		pw.append(["MAGNET", magnet_t, Color(1.0, 0.35, 0.35)])
	if slow_t > 0.0:
		pw.append(["ZEITLUPE", slow_t, Color(0.25, 0.9, 0.85)])
	if ghost_t > 0.0:
		pw.append(["GEIST", ghost_t, Color(0.8, 0.85, 1.0)])
	arcade_hud.powers = pw
	arcade_hud.queue_redraw()

	if intro_t > 0.0:
		intro_t -= delta
		intro_age += delta
		msg.text = ""
		intro_ui.visible = not game_over
		intro_ui.age = intro_age
		# Steuerhinweis ausblenden, sobald links, rechts und Gas einmal benutzt wurden
		var vw := get_viewport().get_visible_rect().size.x
		if Input.is_physical_key_pressed(KEY_LEFT) or Input.is_physical_key_pressed(KEY_A) or Input.get_joy_axis(0, JOY_AXIS_LEFT_X) < -0.4 or (pointer_down and pointer_x < vw * 0.4):
			intro_seen[0] = true
		if Input.is_physical_key_pressed(KEY_RIGHT) or Input.is_physical_key_pressed(KEY_D) or Input.get_joy_axis(0, JOY_AXIS_LEFT_X) > 0.4 or (pointer_down and pointer_x > vw * 0.6):
			intro_seen[1] = true
		if Input.is_physical_key_pressed(KEY_UP) or Input.is_physical_key_pressed(KEY_W) or pointer_down:
			intro_seen[2] = true
		if intro_gone_t < 0.0 and intro_seen[0] and intro_seen[1] and intro_seen[2]:
			intro_gone_t = 0.0
		var gone := 1.0
		if intro_gone_t >= 0.0:
			intro_gone_t += delta
			gone = clampf(1.0 - intro_gone_t / 0.4, 0.0, 1.0)
		intro_ui.fade = minf(clampf(intro_t / 1.2, 0.0, 1.0), gone)
		intro_ui.endless = trk.is_empty()   # B (Umgebung wechseln) gibt es nur im Endlos-Modus
	else:
		intro_ui.visible = false
		msg.text = ""


func update_motivation(delta: float) -> void:
	if combo_t > 0.0:
		combo_t -= delta
		if combo_t <= 0.0:
			combo = 0
	if banner_t > 0.0:
		banner_t -= delta
	banner.visible = banner_t > 0.0 and not game_over
	var pop := 1.0 + clampf(banner_t - 1.5, 0.0, 0.3) * 1.2
	banner.pivot_offset = banner.size * 0.5
	banner.scale = Vector2(pop, pop)
	var mult := mini(1 + int(combo / 3.0), 6)
	var show_combo := combo > 0 and combo_t > 0.0 and not game_over
	combo_label.visible = show_combo
	combo_bar.visible = show_combo
	if show_combo:
		combo_label.text = "KOMBO ×%d" % mult
		var vs := get_viewport().get_visible_rect().size
		var w := 250.0 * clampf(combo_t / COMBO_TIME, 0.0, 1.0)
		combo_bar.position = Vector2(vs.x - 22.0 - w, combo_y0 + 78.0)
		combo_bar.size = Vector2(w, 10.0)


func load_best() -> void:
	var cf := ConfigFile.new()
	if cf.load(SAVE_PATH) == OK:
		best = int(cf.get_value("rekord", "punkte", 0))


func save_best() -> void:
	var cf := ConfigFile.new()
	cf.set_value("rekord", "punkte", best)
	cf.save(SAVE_PATH)


func rank_title(pts: int) -> String:
	if pts < 500:
		return "Fahrschüler"
	if pts < 1500:
		return "Sonntagsfahrer"
	if pts < 3000:
		return "Raser"
	if pts < 6000:
		return "Straßenkönig"
	return "Legende"


## Letztes Leben verloren: erst explodiert das Auto, dann kommt Game Over.
func end_game() -> void:
	if dust_trail != null:
		dust_trail.emitting = false
	if boom_t < 0.0:
		explode()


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
	add_child(p)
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
		add_child(p)
		p.emitting = true


func explode() -> void:
	boom_t = 0.0
	slow_t = 0.0
	Engine.time_scale = 1.0
	if dust_trail != null:
		dust_trail.emitting = false
	silence_loops()
	music_p.stop()
	play_sfx("explosion", 4.0)
	# Turbo-Effekte sofort aus (sonst bleiben Flammen und Tempo-Streifen stehen)
	for f in flames:
		(f as CPUParticles3D).emitting = false
		(f as CPUParticles3D).restart()
		(f as CPUParticles3D).emitting = false
	turbo_t = 0.0
	turbo_fx = 0.0
	var vm := vignette.material as ShaderMaterial
	vm.set_shader_parameter("turbo", 0.0)
	vm.set_shader_parameter("speed", 0.0)
	player.visible = false
	var origin := player.position + Vector3(0.0, 0.8, 0.0)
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
		add_child(mi)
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
	add_child(ring)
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
	add_child(scorch)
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
		add_child(panel)
		boom_debris.append({
			"node": panel,
			"vel": Vector3(rng.randf_range(-12.0, 12.0), rng.randf_range(8.0, 22.0), rng.randf_range(-12.0, 12.0)),
			"spin": Vector3(rng.randf_range(-14.0, 14.0), rng.randf_range(-14.0, 14.0), rng.randf_range(-14.0, 14.0)),
			"rest": 0.06,
		})
	for i in 4:
		var wheel := Gfx.cylinder(0.42, 0.42, 0.3, Gfx.mat(Color(0.05, 0.05, 0.06), 0.0, 0.8, 0.0), origin, 16)
		add_child(wheel)
		boom_debris.append({
			"node": wheel,
			"vel": Vector3(rng.randf_range(-10.0, 10.0), rng.randf_range(10.0, 17.0), rng.randf_range(-12.0, 4.0)),
			"spin": Vector3(rng.randf_range(-16.0, 16.0), 0.0, rng.randf_range(-6.0, 6.0)),
			"rest": 0.42,
		})
	for i in 14:
		var ember := Gfx.sphere(rng.randf_range(0.10, 0.26), Gfx.mat(Color(1.0, 0.55, 0.12), 0.0, 0.5, 2.5), origin, 1.0, 8, 4)
		add_child(ember)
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
	vignette.get_parent().add_child(boom_flash)
	boom_light.position = origin + Vector3(0.0, 1.5, 0.0)
	boom_light.omni_range = 45.0
	boom_light.light_energy = 30.0


func update_boom(delta: float) -> void:
	boom_t += delta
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
	boom_light.light_energy = maxf(0.0, 30.0 * (1.0 - boom_t / 0.9))
	if boom_flash != null:
		boom_flash.color.a = maxf(0.0, 0.55 * (1.0 - boom_t / 0.25))
	# Kamerawackeln und kurzer Weitwinkel-Stoß
	var shake := maxf(0.0, 1.0 - boom_t / 1.0)
	cam.h_offset = rng.randf_range(-1.0, 1.0) * 0.9 * shake
	cam.v_offset = rng.randf_range(-1.0, 1.0) * 0.9 * shake
	cam.fov = 70.0 + 12.0 * exp(-boom_t * 7.0)
	if boom_t >= BOOM_TIME:
		cam.h_offset = 0.0
		cam.v_offset = 0.0
		cam.fov = 70.0
		if boom_flash != null:
			boom_flash.queue_free()
			boom_flash = null
		show_game_over()


func show_game_over() -> void:
	game_over = true
	over_t = 0.0
	hud.text = "Punkte %d" % score
	var record := score > best
	var title := "GAME OVER"
	var sub := ""
	var extra := ""
	var good := false
	var stars := -1
	var rows: Array = []
	var rank := ""
	if not trk.is_empty():
		var tbonus := 0
		var fin: bool = end_kind == "finish"
		sub = str(trk["name"])
		if fin:
			tbonus = int(time_left * 30.0)
			score += tbonus
			bonus += tbonus
			record = score > best
			stars = 3 if run_time <= float(trk["gold"]) else (2 if run_time <= float(trk["silver"]) else 1)
		var old := Tracks.load_result(trk["id"])
		var bt: float = float(old["time"])
		var new_bt: bool = fin and (bt <= 0.0 or run_time < bt)
		if not cheated:
			Tracks.save_result(trk["id"], run_time if fin else 0.0, score, maxi(stars, 0), fin)
		if record:
			best = score
		if fin:
			title = "ZIEL!"
			good = true
			extra = "NEUE BESTZEIT!" if new_bt else ""
			rows = [["Zeit", Tracks.format_time(run_time)], ["Zeitbonus", str(tbonus)]]
		else:
			title = "ZEIT ABGELAUFEN" if end_kind == "time" else "GAME OVER"
			rows = [["Noch bis zum Ziel", "%d m" % maxi(int(trk_len - distance), 0)], ["Etappe", "%d / %d" % [cp_done + 1, cp_marks.size() + 1]]]
		rows.append(["Gegner abgeschossen", str(kills)])
		rows.append(["Rekord", str(best)])
	else:
		if record:
			best = score
			save_best()
		rank = rank_title(score)
		rows = [["Gefahren", "%d m" % int(distance)], ["Gegner abgeschossen", str(kills)], ["Abschnitt", str(level)], ["Rekord", str(best)]]
	banner.visible = false
	combo_label.visible = false
	combo_bar.visible = false
	arcade_hud.visible = false
	hud_panel.visible = false
	intro_ui.visible = false
	over_ui.open_result(title, sub, score, record, rank, rows, stars, extra, good)
