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
var TOUGHNESS := 1.0      # Robustheit (Einstellung / 5): teilt jeden Schaden
const LANES := [-5.0, 0.0, 5.0]   # Spurmitten (ROAD_HALF / 1,5 Abstand)

var TURBO_TIME := 4.0
var SHIELD_TIME := 8.0

const SEG_LEN := 8.0          # Länge eines Straßenstücks
const SEG_COUNT := 32         # 32 * 8 = 256 Einheiten Sichtweite
var PUSH_FACTOR := 35.0     # Fliehkraft: drückt das Auto in Kurven nach außen
var MAX_YAW := 0.45         # maximaler Lenkeinschlag (Bogenmaß)
var YAW_RATE := 3.5         # wie schnell das Auto ein- und ausschlägt
var FLIP_RATE := 8.0        # max. Drehgeschwindigkeit beim Salto (rad/s)
var FLIP_TOLERANCE := 1.0   # so schief (rad, ca. 57°) darf man noch auf den Rädern landen
var ROLLOVER_SPEED := 75.0   # ab diesem Tempo (ca. 120 km/h) überschlägt man sich beim Auffahren
var LEVEL_LEN := 1500.0     # Länge eines Abschnitts
var BOOM_TIME := 1.8        # so lange läuft die Explosion, bevor Game Over erscheint
var CRASH_TIME := 0.9       # Dauer des Überschlags nach misslungener Landung
var GRAVITY := 24.0         # Schwerkraft bei Sprüngen

const HudLayer := preload("res://hud_layer.gd")
const Cfg := preload("res://cfg.gd")
const IntroUI := preload("res://intro_ui.gd")
const ConfigUI := preload("res://config_ui.gd")
const Gfx := preload("res://gfx.gd")
const AudioMixer := preload("res://audio_mixer.gd")
const PlayerCar := preload("res://player_car.gd")
const Fx := preload("res://fx.gd")
const Goodies := preload("res://goodies.gd")
const Traffic := preload("res://traffic.gd")
const World := preload("res://world.gd")
const Course := preload("res://course.gd")
const Combo := preload("res://combo.gd")
const Flight := preload("res://flight.gd")
const Steering := preload("res://steering.gd")
const PointerInput := preload("res://pointer_input.gd")
const Powerups := preload("res://powerups.gd")
const Boost := preload("res://boost.gd")
const TrackEvents := preload("res://track_events.gd")
const TrafficLights := preload("res://traffic_lights.gd")
const Ramps := preload("res://ramps.gd")
const Records := preload("res://records.gd")
const WeatherFx := preload("res://weather_fx.gd")
const DebugTools := preload("res://debug_tools.gd")
const GoodieType := Goodies.GoodieType
const CameraRig := preload("res://camera_rig.gd")
const Collisions := preload("res://collisions.gd")
const Pickups := preload("res://pickups.gd")
const Jumps := preload("res://jumps.gd")
const Gates := preload("res://gates.gd")
const Sky3DLink := preload("res://sky3d_link.gd")
const Post := preload("res://gfx/post.gd")
const Spawner := preload("res://spawner.gd")
const Difficulty := preload("res://difficulty.gd")
const Results := preload("res://results.gd")
const Tracks := preload("res://tracks.gd")

# ---------------------------------------------------------------- Zustand
var rng := RandomNumberGenerator.new()
var player: Node3D
var car_rig: RefCounted   # PlayerCar: hält Auto, Flammen und Schild
var camrig: RefCounted   # CameraRig: Verfolger- und Cockpitkamera
var cam: Camera3D        # Kamera des Rigs (für Effekte und Test-Tasten)
var shield_mesh: MeshInstance3D
var clouds: Array = []
var weather: RefCounted   # WeatherFx: Staub, Sandwehen/Schnee, Regen, Blitz
var flames: Array = []
var cfg_ui: CanvasLayer = null

var world: RefCounted   # World: Straße, Umgebung, Schilder
var course: Course   # Course: Kurven und Höhen der Strecke
var traffic: RefCounted   # Traffic: Gegnerautos und Jäger
var goodies: RefCounted   # Goodies: Liste, Spawn und Bewegung der Goodies
var ramps: RefCounted   # Ramps: Sprungrampen
var enemy_colors: Array[Color] = [   # kräftige Lackfarben, nur wenig Grau/Silber
	Color(0.10, 0.22, 0.55), Color(0.55, 0.06, 0.06), Color(0.06, 0.06, 0.07),
	Color(0.08, 0.38, 0.22), Color(0.85, 0.55, 0.08), Color(0.05, 0.38, 0.45),
	Color(0.40, 0.42, 0.45), Color(0.80, 0.30, 0.06), Color(0.30, 0.10, 0.32),
	Color(0.70, 0.70, 0.72),
]

var speed := 50.0
var cur_speed := 50.0
var distance := 0.0
var bonus := 0
var score := 0
var damage := 0.0        # Schaden am Auto: 0 = heil, 1 = Totalschaden (Ende der Fahrt)
var game_over := false
var over_t := 0.0
var boom_t := -1.0       # >= 0: Auto explodiert gerade (danach Game Over)
var boom_light: OmniLight3D
var fx: RefCounted   # Fx: Partikel- und Bombeneffekte

# Strecken-Modus (vordefinierte Strecke mit Checkpoints, Zeitlimit und Ziel); trk = {} heißt Endlos
var trk: Dictionary = {}
var trk_starts := PackedFloat32Array()
var trk_len := 0.0
var in_menu := false
var time_left := 0.0
var run_time := 0.0
var cp_marks := PackedFloat32Array()
var cp_done := 0
var finishing := false
var finish_t := 0.0
var end_kind := ""         # "", "time", "finish"
var time_pop := 0.0
var time_pop_val := 0.0
var last_tick := -1
var last_half := -1
var audio: Node   # audio_mixer.gd: Effekte, Motor, Musik
var collisions: RefCounted   # Collisions: Zusammenstöße mit Gegnern
var pickups: RefCounted      # Pickups: Goodies einsammeln, Bombe
var jumps: RefCounted        # Jumps: Rampen, Flug, Salto, Landung
var gates: RefCounted        # Gates: Checkpoint- und Zielbögen
var spawner: RefCounted      # Spawner: Gegner, Jäger, Rampen, Goodies
var sky3d_link: RefCounted   # nur im Sky3D-Test: Helligkeit und Scheinwerfer nach Tageszeit
var hud: CanvasLayer   # hud_layer.gd: alle Bildschirm-Anzeigen
var combo_y0 := 14.0
var cheated := false         # Debug-Sprung benutzt: Ergebnis wird nicht gespeichert

# Motivation: Kombo, Rekord, Abschnitte, Jäger
var best := 0
var combo: Combo   # Combo: Kombo-Faktor und -Timer
var kills := 0
var level := 1
var new_record_shown := false
var lights: RefCounted   # TrafficLights: Ampeln, Querverkehr und Rot-Bonus an den Kreuzungen der Stadt
var debug: RefCounted   # DebugTools: Test-Tasten, Fotomodus, Objektschau (nur Debug-Build)
var steer: Steering     # Steering: Lenkung, Schleudern, Fliehkraft

var boost_vis := 0.0     # Boost-Flammen (geglättet)
var boost_flash := 0.0   # Lichtblitz kurz nach dem Zünden
var takedown_until := 0   # Zeitlupe nach einem Takedown läuft bis zu diesem Zeitpunkt (Time.get_ticks_msec)
var takedowns := 0
var events: TrackEvents   # Strecken-Ereignisse: Schanze, Baustelle, Stau, Boost-Felder, Gegenverkehr
var boost: Boost   # Boost-Leiste (füllt sich durch riskantes Fahren, zündet von selbst)
var power: Powerups   # Powerups: Turbo, Schild, Doppelpunkte, Magnet, Zeitlupe, Geist, Unverletzlichkeit


var flight: Flight       # Flight: Höhe, Salto-Drehung und Landung

var pointer := PointerInput.new()
var pointer_down: bool:
	get:
		return pointer.down
var pointer_x: float:
	get:
		return pointer.position.x
var pointer_y: float:
	get:
		return pointer.position.y
var throttle := 0.0     # +1 Gas, -1 Bremse, 0 Ausrollen


# ---------------------------------------------------------------- Aufbau
## Neustart mit der nächsten Variante: je Umgebung Tag → Nacht → Regen → Regen + Nacht, dann die nächste (Wüste, Schnee, Stadt, Alpen, Wald).
func restart_run() -> void:
	if trk.is_empty() and Gfx.sky3d:
		# Sky3D-Test: die Nacht kommt von der Tageszeit; B wechselt nur zwischen trocken, Regen und dem nächsten Biom
		Gfx.set_tod(Gfx.TOD_DAY)
		if Gfx.rain:
			Gfx.rain = false
			Gfx.biome = (Gfx.biome + 1) % Gfx.BIOME_COUNT
		else:
			Gfx.rain = true
	elif trk.is_empty():
		var md := (1 if Gfx.night else 0) + (2 if Gfx.rain else 0)   # Tag, Nacht, Regen, Regen + Nacht
		if md < 3:
			md += 1
		else:
			md = 0
			Gfx.biome = (Gfx.biome + 1) % Gfx.BIOME_COUNT
		Gfx.set_tod(Gfx.TOD_NIGHT if md % 2 == 1 else Gfx.TOD_DAY)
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
	course.curve_amp = Cfg.f("curve_amp")
	PUSH_FACTOR = Cfg.f("push_factor")
	course.hill_amp = Cfg.f("hill_amp")
	LEVEL_LEN = Cfg.f("level_len")
	SIGN_CHANCE = Cfg.f("sign_chance")
	GRAVITY = Cfg.f("gravity")
	FLIP_RATE = Cfg.f("flip_rate")
	FLIP_TOLERANCE = Cfg.f("flip_tolerance")
	ROLLOVER_SPEED = Cfg.f("rollover_speed")
	ramps.length = Cfg.f("ramp_len")
	ramps.height = Cfg.f("ramp_h")
	ramps.half_w = Cfg.f("ramp_half_w")
	TOUGHNESS = maxf(Cfg.f("max_health") / 5.0, 0.2)
	TURBO_TIME = Cfg.f("turbo_time")
	SHIELD_TIME = Cfg.f("shield_time")
	combo.window = Cfg.f("combo_time")
	BOOM_TIME = Cfg.f("boom_time")
	CRASH_TIME = Cfg.f("crash_time")
	speed = BASE_SPEED
	cur_speed = BASE_SPEED
	damage = 0.0
	spawner.hunter_t = Cfg.f("hunter_first")
	steer.max_yaw = MAX_YAW
	steer.yaw_rate = YAW_RATE
	steer.push_factor = PUSH_FACTOR
	steer.min_speed = MIN_SPEED
	steer.max_speed = MAX_SPEED
	steer.steer_rise = Cfg.f("steer_rise")
	steer.steer_return = Cfg.f("steer_return")
	steer.steer_damp = Cfg.f("steer_damp")
	steer.lateral_gain = Cfg.f("lateral_gain")
	steer.slide_amount = Cfg.f("slide_amount")
	steer.slide_kmh = Cfg.f("slide_kmh")
	steer.pointer_gain = Cfg.f("pointer_gain")
	steer.limit = ROAD_HALF - CAR_W * 0.5 - 0.2
	AudioServer.set_bus_volume_db(0, Cfg.f("master_db"))


## Grafikqualität (Taste Q oder Einstellungen): Kantenglättung, 3D-Auflösung, Bewuchsdichte;
## Berge und Schatten stellt Gfx ein.
func _apply_quality() -> void:
	var vp := get_viewport()
	var m := Cfg.i("msaa")
	vp.msaa_3d = Viewport.MSAA_4X if m >= 4 else (Viewport.MSAA_2X if m >= 2 else Viewport.MSAA_DISABLED)
	vp.mesh_lod_threshold = Cfg.f("lod")   # Detailstufen (LOD) der Modellautos: größer = früher vereinfacht
	var sc := Cfg.f("render_scale")
	vp.scaling_3d_scale = sc
	if sc < 0.999 and Cfg.b("fsr") and RenderingServer.get_current_rendering_method() == "forward_plus":
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR
	else:
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	_apply_post()


## Licht-Effekte (SSAO, Spiegelungen, Lichtnebel) im aktuellen Environment, sobald es existiert.
func _apply_post() -> void:
	var w := get_viewport().find_world_3d() if is_inside_tree() else null
	if w != null and w.environment != null:
		Post.apply(w.environment, Cfg.i("post"))
	if camrig != null and camrig.cam != null:
		camrig.build_blur(Cfg.i("post"))


## Gewählte Strecke übernehmen (Tracks.current); bestimmt auch die Umgebung.
func _setup_track() -> void:
	trk = {}
	if Tracks.current >= 0 and Tracks.current < Tracks.LIST.size():
		trk = Tracks.LIST[Tracks.current]
		trk_starts = Tracks.starts_of(trk["sections"])
		trk_len = trk_starts[trk_starts.size() - 1]
		Gfx.biome = int(trk["biome"])
		time_left = float(trk["start_time"]) * Cfg.f("time_factor") * Difficulty.f("time")
		combo_y0 = 112.0
	in_menu = Tracks.menu_pending


func _ready() -> void:
	rng.randomize()
	fx = Fx.new(self)
	goodies = Goodies.new(self)
	traffic = Traffic.new(self)
	Gfx.prewarm_cars()   # Fahrzeugvorlagen jetzt bauen statt später mitten im Rennen
	course = Course.new()
	combo = Combo.new()
	flight = Flight.new()
	steer = Steering.new()
	power = Powerups.new()
	boost = Boost.new()
	weather = WeatherFx.new(self)
	debug = DebugTools.new(self)
	ramps = Ramps.new(self)
	collisions = Collisions.new(self)
	pickups = Pickups.new(self)
	jumps = Jumps.new(self)
	gates = Gates.new(self)
	spawner = Spawner.new(self)
	events = TrackEvents.new(self)
	lights = TrafficLights.new(self)
	Engine.time_scale = 1.0   # falls ein Neustart in der Zeitlupe passiert
	_load_cfg()
	_setup_track()
	course.biome = Gfx.biome
	course.set_track(trk, trk_starts)
	_apply_quality()
	_build_environment()
	world = World.new(self)
	world.build_road()
	world.build_scenery()
	_build_player()
	camrig = CameraRig.new(self)
	camrig.build()
	cam = camrig.cam
	camrig.build_blur(Cfg.i("post"))
	hud = HudLayer.new()
	add_child(hud)
	hud.setup(self)
	hud.over_ui.chosen.connect(_on_over_choice)
	hud.track_menu.start_requested.connect(_start_track)
	hud.track_menu.config_requested.connect(open_config)
	hud.track_menu.mute_requested.connect(func(): AudioServer.set_bus_mute(0, not AudioServer.is_bus_mute(0)))
	best = Records.load_best()
	if not trk.is_empty():
		best = int(Tracks.load_result(trk["id"])["score"])
	gates.build()
	events.build(trk)
	if Gfx.sky3d:
		sky3d_link = Sky3DLink.new(self)
	audio = AudioMixer.new()
	add_child(audio)
	audio.setup(self)
	if in_menu:   # im Startmenü fährt noch niemand: kein Motorleerlauf (audio.update läuft erst im Rennen)
		audio.eng_lo.volume_db = -80.0
	weather.build()
	if not in_menu:
		# Das schwarze Bild gibt es bei jedem Start: die Szene wird neu gebaut und ihre Meshes müssen zur Grafikkarte, das
		# ruckelte auch ohne neue Shader gemessen etwa 0,6 s lang (beim allerersten Start etwa 1 s). Nur die Autos
		# müssen pro Landschaft/Tageszeit/Wetter/Qualität einmal angewärmt werden.
		var wkey := "%d_%d_%s_%s" % [Gfx.biome, Gfx.tod, str(Gfx.rain), str(Cfg.active["quality"])]
		if not Gfx.warmed.has(wkey):
			Gfx.warmed[wkey] = true
			Gfx.warmup_cars(cam)
		_begin_warmup(1.0, 15)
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
	_apply_post()


## Schilder mit Sprüchen: zwei Plätze pro Streckenabschnitt (196 m), abwechselnd links und rechts.
## Bei jedem Durchlauf erscheint ein Schild nur mit etwa 20 % Wahrscheinlichkeit und mit neuem Spruch:
## im Schnitt steht alle ~500 m eines am Rand.
var SIGN_CHANCE := 0.50


func _build_player() -> void:
	car_rig = PlayerCar.new()
	car_rig.build(self)
	player = car_rig.node
	flames = car_rig.flames
	shield_mesh = car_rig.shield_mesh


# ---------------------------------------------------------------- Einstellungen
func open_config() -> void:
	if cfg_ui != null:
		return
	cfg_ui = ConfigUI.new()
	add_child(cfg_ui)
	cfg_ui.apply_requested.connect(_on_cfg_apply)
	cfg_ui.closed.connect(close_config)
	pointer.reset()
	get_tree().paused = true


func close_config() -> void:
	if cfg_ui != null:
		cfg_ui.queue_free()
		cfg_ui = null
	pointer.reset()
	get_tree().paused = false


## Neustart in derselben Umgebung, aber mit den neuen Einstellungen.
func _on_cfg_apply() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()


## Spielende: Zeitlupe, Turbo, Flammen, Fahrtwind, Unschärfe und Kameraschwenk sofort aus. Nach dem Ende laufen
## die Updates von Kamera und Auto nicht mehr; ohne das blieben die Effekte hinter dem Ergebnisbild stehen.
func _stop_run_effects() -> void:
	Engine.time_scale = 1.0
	power.slow = 0.0
	power.turbo = 0.0
	takedown_until = 0
	boost.reset()
	for f in flames:
		(f as CPUParticles3D).emitting = false
		(f as CPUParticles3D).restart()
		(f as CPUParticles3D).emitting = false
	boost_vis = 0.0
	boost_flash = 0.0
	car_rig.update_boost(0.0, 0.0)
	camrig.stop_effects()


var _paused_time_scale := 0.0   # Zeitlupe beim Öffnen der Pause (danach wiederhergestellt)


## Rennen anhalten (Esc): Auswahl WEITER / NEUSTART / RENNEN ABBRECHEN.
func open_pause() -> void:
	pointer.reset()
	_paused_time_scale = Engine.time_scale   # die Pause-Anzeige soll nicht in Zeitlupe laufen
	Engine.time_scale = 1.0
	get_tree().paused = true
	hud.open_pause()


## Auswahl in der Arcade-Anzeige (Pause oder Spielende).
func _on_over_choice(id: String) -> void:
	hud.over_ui.close()
	get_tree().paused = false
	pointer.reset()
	if _paused_time_scale > 0.0:   # nur wiederherstellen, wenn die Zeitlupe noch läuft (sie kann in der Pause abgelaufen sein)
		var still_slow := takedown_until > Time.get_ticks_msec() or power.slow > 0.0
		Engine.time_scale = _paused_time_scale if still_slow else 1.0
		_paused_time_scale = 0.0
	match id:
		"settings":
			open_config()
		"resume":
			return
		"again":
			get_tree().reload_current_scene()   # gleiche Umgebung, gleiche Strecke
		"menu":
			Tracks.menu_pending = true   # zurück zur Streckenwahl
			get_tree().reload_current_scene()


# ---------------------------------------------------------------- Eingabe
func _start_track(i: int) -> void:
	Tracks.current = hud.track_menu.track_of(i)   # Eintrag 0 = Endlos (-1), sonst Strecke in Karriere-Reihenfolge
	Tracks.menu_pending = false
	if Tracks.current >= 0:
		Gfx.biome = int(Tracks.LIST[Tracks.current]["biome"])
	else:   # Endlos: gewählte Landschaft
		Gfx.biome = hud.track_menu.env_biome()
	Gfx.set_tod(hud.track_menu.env_tod())   # Tageszeit und Wetter gelten für jede Strecke
	Gfx.rain = hud.track_menu.env_rain()
	get_tree().reload_current_scene()


func _input(event: InputEvent) -> void:
	var fke := event as InputEventKey
	if fke != null and fke.pressed and not fke.echo and fke.keycode == KEY_F11:
		var win := get_window()   # Vollbild an/aus, auch im Menü und bei Pause/Game Over
		win.mode = Window.MODE_WINDOWED if win.mode == Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN
		get_viewport().set_input_as_handled()
		return
	if in_menu:
		hud.track_menu.handle_input(event)
		return
	if not warm_done:
		return   # hinter dem schwarzen Bild noch keine Eingaben
	var ke := event as InputEventKey
	if ke != null and ke.pressed and not ke.echo and ke.keycode == KEY_M:
		var mute := not AudioServer.is_bus_mute(0)
		AudioServer.set_bus_mute(0, mute)
		show_msg("TON AUS" if mute else "TON AN")
	if ke != null and ke.pressed and not ke.echo and ke.keycode == KEY_N:
		show_banner("MUSIK AUS" if audio.toggle_music() else "MUSIK AN")
	if debug.handle_key(ke):
		return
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
		hud.toggle_fps()


## Erst nach der GUI: Menü- und Einstellungs-Tipps dürfen das Auto nicht steuern.
func _unhandled_input(event: InputEvent) -> void:
	if in_menu or not warm_done or game_over or boom_t >= 0.0 or cfg_ui != null or get_tree().paused:
		pointer.reset()
		return
	if pointer.handle(event):
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	# Bei Fokusverlust oder App-Unterbrechung kann das Loslassen verloren gehen.
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		pointer.reset()


## Lenkeingang -1..1 aus Tasten, Gamepad-Stick und Steuerkreuz.
func read_steer_dir() -> float:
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
	return clampf(dir, -1.0, 1.0)


func update_steering(delta: float) -> void:
	var pointer_norm := pointer.steering(get_viewport().get_visible_rect())
	steer.step(delta, read_steer_dir(), cur_speed, player.position.x, flight.airborne, course.curvature(distance), pointer_norm)
	update_scrape(delta)
	if steer.speed_drag > 0.0:
		speed = maxf(MIN_SPEED, speed - steer.speed_drag)
	player.position.x = steer.x
	player.rotation.y = steer.body_yaw()
	player.rotation.z = steer.body_roll()

	camrig.update(delta)
	debug.update_camera(delta)

# ---------------------------------------------------------------- Spiel-Schleife
## Rennstart: Die ersten Bilder einer neuen Szene ruckeln, weil Shader und Pipelines erst beim ersten Zeichnen übersetzt
## werden. Das passiert deshalb hinter einem schwarzen Bild, solange das Spiel noch steht. Sobald die Bilder ruhig laufen
## (oder nach spätestens 3 s) wird aufgeblendet und das Rennen beginnt.
var warm_done := true
var _warm_t := 0.0
var _warm_calm := 0
var _warm_min_t := 1.0     # frühestens nach so vielen Sekunden aufblenden
var _warm_need := 15       # so viele ruhige Bilder hintereinander
var _warm_floor := 1.0     # kürzeste Bildzeit seit dem Start (Maß für "ruhig", unabhängig von Auflösung und Grafikkarte)
var _cover: ColorRect


func _begin_warmup(min_t: float, need: int) -> void:
	pointer.reset()
	hud.arcade_hud.set_actions_enabled(false)
	_warm_min_t = min_t
	_warm_need = need
	warm_done = false
	var cl := CanvasLayer.new()
	cl.layer = 100
	add_child(cl)
	_cover = ColorRect.new()
	_cover.color = Color.BLACK
	_cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cl.add_child(_cover)
	# Die Wartezeit nutzen: der Steuerhinweis steht schon auf dem schwarzen Bild (ohne LOS!). Beim Aufblenden liegt der
	# gleiche Hinweis im HUD darunter (head_start), der Wechsel ist nicht zu sehen.
	var hint := IntroUI.new()
	cl.add_child(hint)
	hint.visible = true
	hint.age = 100.0
	hint.fade = 1.0
	hint.endless = trk.is_empty()
	hud.intro_ui.set("head_start", 1.0)


## true, solange das Spiel noch hinter dem schwarzen Bild wartet.
var _warm_fx := false


func _warmup_step(raw_delta: float) -> bool:
	if warm_done:
		return false
	_warm_t += raw_delta
	# ruhig = nahe an der kürzesten Bildzeit (eine langsame Grafikkarte läuft stetig langsam, das ist kein Ruckeln).
	# Wird die kürzeste Zeit noch deutlich kürzer, ist das Bild noch nicht eingeschwungen: Zähler von vorn.
	if raw_delta < _warm_floor * 0.9:
		_warm_floor = raw_delta
		_warm_calm = 0
	elif raw_delta < _warm_floor * 1.5 + 0.004:
		_warm_calm += 1
	else:
		_warm_calm = 0
	# Staub und Turbo-Flammen einmal anwerfen: ihre Shader werden sonst erst bei der ersten Fahrt übersetzt (Ruckler).
	weather.update_dust(true, player.position, 30.0)
	for f in flames:
		(f as CPUParticles3D).emitting = true
	# ebenso Boost-Flammen und -Licht, Fahrtwind und einen Funkenstoß (Takedown, Leitplanke)
	car_rig.update_boost(1.0, 1.0)
	if camrig.wind != null:
		camrig.wind.emitting = true
	if not _warm_fx:
		_warm_fx = true
		fx.collision(player.position + Vector3(0, 0.5, 3.0), Vector3.UP, 0.25)
	if (_warm_t > _warm_min_t and _warm_calm >= _warm_need) or _warm_t > 3.0:
		warm_done = true
		hud.arcade_hud.set_actions_enabled(true)
		weather.update_dust(false, player.position, 0.0)
		for f in flames:
			(f as CPUParticles3D).emitting = false
		car_rig.update_boost(0.0, 0.0)
		if camrig.wind != null:
			camrig.wind.emitting = false
		var tw := create_tween()
		tw.tween_property(_cover, "color:a", 0.0, 0.35)
		tw.tween_callback(_cover.get_parent().queue_free)
	return not warm_done


func _process(delta: float) -> void:
	hud.update_fps(delta)
	var raw_delta := delta
	for c in clouds:
		var cn: Node3D = c
		cn.position.x += 2.0 * delta
		if cn.position.x > 600.0:
			cn.position.x -= 1200.0
	fx.update_bomb_fx(delta)
	camrig.apply_view()
	if sky3d_link != null:
		sky3d_link.update(delta)
	if _warmup_step(raw_delta):
		return
	if in_menu:
		return
	if boom_t >= 0.0 and not game_over:
		update_boom(delta)
		return
	if game_over:
		over_t += delta
		return

	_advance_simulation(delta)


## Die gesamte Bildzeit verarbeiten, ohne bei Rucklern durch Gegner zu springen.
## Godot liefert skalierte Spielzeit: Pause und Zeitlupe behalten ihre Wirkung.
func _advance_simulation(delta: float) -> void:
	if delta <= 0.0:
		return
	var steps := int(ceil(delta / 0.03))
	var step_delta := delta / float(steps)
	for i in steps:
		_simulate_step(step_delta)
		if game_over or boom_t >= 0.0:
			break


func _simulate_step(delta: float) -> void:
	update_steering(delta)
	update_powerups(delta)
	if DebugTools.immortal:
		damage = 0.0   # Testfahrt (Taste Z): kein Schaden
	if not trk.is_empty() and not finishing:
		run_time += delta
		time_left -= delta
		if DebugTools.immortal:
			time_left = maxf(time_left, 10.0)   # Testfahrt: die Zeit läuft nicht ab
		var tk := int(ceil(time_left))
		if time_left < 10.0 and tk != last_tick and tk > 0:
			last_tick = tk
			if tk > 3:
				audio.play_sfx("tick", -2.0, 1.0 + float(10 - tk) * 0.05)   # wird mit jeder Sekunde höher
		if time_left <= 3.0 and time_left > 0.0:
			var hk := int(ceil(time_left * 2.0))   # ab 3 s alle halbe Sekunde ein Doppelpiep
			if hk != last_half:
				last_half = hk
				audio.play_sfx("alarm", 1.0, 1.0 + float(6 - hk) * 0.04)
		if time_left <= 0.0:
			time_left = 0.0
			end_kind = "time"
			audio.play_sfx("crash", 0.0, 0.8)
			show_game_over()
			return

	update_speed(delta)
	cur_speed = speed * (1.5 if power.turbo > 0.0 else 1.0)
	distance += cur_speed * delta
	var sheltered: bool = world.feature_at(distance) == 1
	weather.update_dust(flight.height < 0.25 and speed > 14.0 and not game_over, player.position, cur_speed, sheltered)
	if Gfx.rain:
		weather.update_rain(delta, cur_speed, sheltered)
	score = int(distance / 10.0) + bonus

	course.update(distance)
	gates.update()
	world.scroll(cur_speed * delta)
	traffic.update(delta)
	if game_over:
		return
	lights.update(delta)
	animate_cars(delta)
	audio.update(delta)
	jumps.update_ramps(delta)
	jumps.check_crest()
	jumps.update_air(delta)
	goodies.update(delta)
	spawner.update(delta)
	if not finishing:
		events.update(delta)
	hud.update(delta)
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
		t = pointer.pedal(get_viewport().get_visible_rect())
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
	speed -= course.grade_at(0.0) * 45.0 * delta   # bergauf langsamer, bergab schneller
	speed = clampf(speed, MIN_SPEED, MAX_SPEED)


func update_powerups(delta: float) -> void:
	if not game_over and not in_menu and boost.update(delta, clampf((speed - MIN_SPEED) / (MAX_SPEED - MIN_SPEED), 0.0, 1.0), power.turbo > 0.0):
		_ignite_boost()
	_update_takedown_slowmo()
	if power.update(delta, Engine.time_scale):
		Engine.time_scale = TAKEDOWN_SLOW if takedown_until > 0 else 1.0   # Zeitlupe-Powerup ist vorbei
	car_rig.set_ghost(power.ghost > 0.0)
	car_rig.show_effects(power.shield > 0.0, power.invuln, debug.photo_mode)
	car_rig.update_damage(damage if not game_over else 0.0, cur_speed)


func animate_cars(delta: float) -> void:
	spin_wheels(player, cur_speed * delta)
	for o in traffic.list:
		var e: Traffic.Enemy = o
		if not e.flung:
			spin_wheels(e.node, e.speed * delta)
		if Gfx.rain:
			Gfx.Vehicles.set_streaks_visible(e.node, not e.flung)
	if Gfx.rain:
		Gfx.Vehicles.set_streaks_visible(player, not flight.airborne and not flight.crashing())
	var tail: StandardMaterial3D = player.get_meta("tail_mat")
	tail.emission_energy_multiplier = 5.0 if throttle < 0.0 else 1.6   # Bremslicht deutlich heller (Glow)
	if tail.has_meta("streak"):
		(tail.get_meta("streak") as ShaderMaterial).set_shader_parameter("energy", tail.emission_energy_multiplier)
	for f in flames:
		(f as CPUParticles3D).emitting = power.turbo > 0.0 and not game_over
	boost_vis = move_toward(boost_vis, 1.0 if power.turbo > 0.0 and not game_over else 0.0, 6.0 * delta)
	boost_flash = maxf(0.0, boost_flash - 2.5 * delta)
	car_rig.update_boost(boost_vis, boost_flash)
	car_rig.update_motion(delta, steer.yaw, speed, flight.airborne)


func spin_wheels(car: Node3D, dist: float) -> void:
	if not car.has_meta("wheels"):   # Baustellen-Absperrungen haben keine Räder
		return
	for w in car.get_meta("wheels"):
		var pivot: Node3D = w
		pivot.rotation.x = fposmod(pivot.rotation.x - dist / 0.30, TAU)


# ---------------------------------------------------------------- Gegner
## Punkte mit Kombo-Faktor: jedes Ereignis innerhalb von COMBO_TIME verlängert den Kombo,
## alle 3 Ereignisse steigt der Faktor (bis ×6).
func award(points: int, label: String = "") -> void:
	var pts := combo.hit(roundi(float(points) * Difficulty.f("score")), power.double_pts > 0.0)
	bonus += pts
	if label != "":
		show_banner("%s  +%d" % [label, pts])


const BOOST_TIME := 2.5   # so lange hält ein gezündeter Boost (Turbo); Ketten verlängern ihn


## Boost-Leiste füllen (riskantes Fahren); ist sie voll, zündet der Boost.
func add_boost(amount: float) -> void:
	if game_over or in_menu:
		return
	if boost.add(amount * Difficulty.f("boost")):
		_ignite_boost()


## Schaden nehmen (Anteil 0..1, vor Schwierigkeit und Robustheit). Bei 100 % ist das Auto Schrott: Ende der Fahrt.
func hurt(amount: float) -> void:
	if game_over or in_menu:
		return
	damage = minf(damage + amount * Difficulty.f("damage") / TOUGHNESS, 1.0)
	combo.reset()
	if damage >= 1.0:
		show_msg("TOTALSCHADEN!")
		end_game()


## Zustand des Autos für Anzeige und Effekte (1 = heil, 0 = Schrott).
func condition() -> float:
	return 1.0 - damage


## Schutzzeit nach einem Treffer (Einstellung mal Schwierigkeit).
func invuln_time() -> float:
	return Cfg.f("invuln_time") * Difficulty.f("invuln")


func _ignite_boost() -> void:
	power.turbo += BOOST_TIME
	boost_flash = 1.0
	camrig.punch(9.0)
	camrig.kick(0.12)
	audio.play_sfx("turbo", -2.0, 1.0 + 0.08 * float(mini(boost.chain - 1, 4)))
	if boost.chain > 1:
		award(25 * boost.chain, "BOOST-KETTE ×%d" % boost.chain)
	else:
		show_banner("BOOST!")


const TAKEDOWN_SLOW := 0.3     # Zeitlupe nach einem Takedown (Faktor) ...
const TAKEDOWN_MS := 520       # ... für so lange (echte Zeit)


## Takedown (Auto weggerammt, Jäger erledigt, auf ein Auto gesprungen): kurze Zeitlupe, großer Schriftzug,
## Kamerastoß, Funken- und Trümmerregen, Boost.
func takedown(e) -> void:
	takedowns += 1
	add_boost(Boost.TAKEDOWN)
	if game_over or in_menu:
		return
	hud.show_big("TAKEDOWN!")
	camrig.kick(0.28)
	if e != null and e.node != null:
		camrig.focus_on(e.node)
	var pos := Vector3(e.x, 0.6, e.z) if e != null else player.position
	fx.collision(pos, Vector3(signf(pos.x - player.position.x), 0.6, 0.3), 1.5)
	fx.collision(pos + Vector3(0, 0.4, -0.5), Vector3(0, 1, -0.2), 1.2)
	if power.slow <= 0.0:
		Engine.time_scale = TAKEDOWN_SLOW
	takedown_until = Time.get_ticks_msec() + TAKEDOWN_MS


## Große Schanze: kurze Zeitlupe beim Abheben, Kamerastoß, Banner und Boost.
func mega_jump() -> void:
	show_big("MEGA-SPRUNG!")
	camrig.kick(0.2)
	camrig.punch(6.0)
	add_boost(Boost.SALTO)
	award(100, "SCHANZE")
	if power.slow <= 0.0:
		Engine.time_scale = 0.45
	takedown_until = Time.get_ticks_msec() + 700


func show_big(text: String) -> void:
	hud.show_big(text)


## Eigener Crash (Leben verloren): Zeitlupe, Kamera schwenkt ums Auto, Trümmer.
func player_crash(side: float) -> void:
	if game_over or in_menu:
		return
	camrig.kick(0.45)
	camrig.orbit(side)
	fx.collision(player.position + Vector3(0, 0.6, -1.0), Vector3(side, 0.8, -0.3), 1.5)
	fx.collision(player.position + Vector3(0, 0.9, 0.5), Vector3(-side, 1.0, 0.2), 1.3)
	fx.make_smoke(player.position + Vector3(0, 0.5, 0))
	if power.slow <= 0.0:
		Engine.time_scale = 0.35
	takedown_until = Time.get_ticks_msec() + 900


var _scrape_cd := 0.0


## Leitplanke: drückt das Auto bei Tempo dagegen, sprühen Funken und das Bild vibriert.
func update_scrape(delta: float) -> void:
	_scrape_cd -= delta
	if steer.scraping == 0.0 or flight.airborne or game_over or speed < MIN_SPEED + 10.0:
		return
	camrig.kick(0.05)
	if _scrape_cd <= 0.0:
		_scrape_cd = 0.07
		fx.scrape(player.position + Vector3(steer.scraping * 1.0, 0.4, -0.4), steer.scraping, cur_speed)
		if rng.randf() < 0.25:
			audio.play_sfx("bump", -14.0, rng.randf_range(1.6, 2.0))


func _update_takedown_slowmo() -> void:
	if takedown_until > 0 and Time.get_ticks_msec() >= takedown_until:
		takedown_until = 0
		if power.slow <= 0.0:
			Engine.time_scale = 1.0


func show_banner(text: String) -> void:
	hud.show_banner(text)


# ---------------------------------------------------------------- Goodies
# ---------------------------------------------------------------- Rampen und Sprünge
func show_msg(text: String) -> void:
	hud.show_msg(text)


## Schwierigkeit entlang der Strecke (0 = leicht, über 1 = sehr schwer).
func track_diff() -> float:
	var p := clampf(distance / maxf(trk_len, 1.0), 0.0, 1.0)
	return lerpf(float(trk["d0"]), float(trk["d1"]), p)


# ---------------------------------------------------------------- HUD / Ende
## Letztes Leben verloren: erst explodiert das Auto, dann kommt Game Over.
## `forced`: auch im Unsterblichkeits-Modus (Testtaste K).
func end_game(forced := false) -> void:
	if not forced and DebugTools.immortal:
		damage = 0.0   # Testfahrt: kein Totalschaden
		return
	weather.stop_trail()
	if boom_t < 0.0:
		explode()


func explode() -> void:
	pointer.reset()
	hud.arcade_hud.set_actions_enabled(false)
	boom_t = 0.0
	power.slow = 0.0
	Engine.time_scale = 1.0
	weather.stop_trail()
	audio.silence_loops()
	audio.stop_music()
	audio.play_sfx("explosion", 4.0)
	_stop_run_effects()
	hud.reset_vignette()
	player.visible = false
	var origin := player.position + Vector3(0.0, 0.8, 0.0)
	fx.car_explosion(origin)


func update_boom(delta: float) -> void:
	boom_t += delta
	fx.update_car_explosion(boom_t, delta)
	if boom_t >= BOOM_TIME:
		fx.finish_car_explosion()
		show_game_over()


func show_game_over() -> void:
	pointer.reset()
	game_over = true
	_stop_run_effects()
	audio.silence_loops()   # Motor, Wind, Quietschen, Turbo aus: Audio-Update läuft nach dem Ende nicht mehr
	over_t = 0.0
	var old_time := 0.0
	if not trk.is_empty():
		old_time = float(Tracks.load_result(trk["id"])["time"])
	var r := Results.summarize(trk, score, best, kills, distance, level, run_time, time_left, end_kind, trk_len, cp_done, cp_marks.size(), old_time)
	score = r["score"]
	bonus += r["tbonus"]
	best = r["best"]
	if not trk.is_empty():
		if not cheated and not DebugTools.immortal:
			Tracks.save_result(trk["id"], run_time if r["finished"] else 0.0, score, maxi(r["stars"], 0), r["finished"])
	elif r["record"] and not cheated and not DebugTools.immortal:
		Records.save_best(best)
	hud.show_result(r["title"], r["sub"], score, r["record"], r["rank"], r["rows"], r["stars"], r["extra"], r["good"])
