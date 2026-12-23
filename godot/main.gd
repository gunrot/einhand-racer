extends Node3D
## Start: Strecke laden, Eingabe, Bildschirme, Qualitätsregelung.

const SAVE := "user://einhand_racer.cfg"
const OPT0 := {"time": "auto", "sky": "auto", "land": "auto", "all": 90.0, "mus": 80.0, "eng": 60.0, "fx": 70.0, "cars": "1", "tl": "1", "steer": "1", "view": "nah", "gfx": "auto", "blur": "1", "shake": "1", "mir": "1", "diag": "0", "lang": ""}

var track := Track.new()
var world: World
var game: Game
var hud := Hud.new()
var snd := Sound.new()
var cam := Camera3D.new()
var blur: MotionBlur
var store := ConfigFile.new()
var last_mode := "race"
var ptr := -1            # Finger, der lenkt (-2 = Maus)
var p0 := Vector2.ZERO
var p1 := Vector2.ZERO
var tested := false      # Testlauf über die Kommandozeile
var _ft := 0.0
var _fn := 0
var _low := 0
var opt := OPT0.duplicate()   # Einstellungen, siehe Hud.OPT
var opt_from := "menu"
var built := ""               # Umgebung und Sprache, mit denen die Strecke gebaut wurde
var bolt := 6.0
var flash := 0.0
var _pad_y := false
var _gfx := ""


func _ready() -> void:
	store.load(SAVE)
	for k: String in opt:
		var v: Variant = store.get_value("einstellungen", k, opt[k])
		if typeof(v) == typeof(opt[k]):
			opt[k] = v
	if opt.lang not in ["de", "en"]:
		opt.lang = "de" if OS.get_locale_language() == "de" else "en"
	T.lang = opt.lang
	get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	get_window().content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	get_window().size_changed.connect(_resize)
	_resize()
	for id: String in Track.ORDER:
		hud.infos[id] = JSON.parse_string(FileAccess.get_file_as_string("res://data/%s.json" % id)).theme
	hud.opt = opt
	add_child(hud)
	add_child(snd)
	cam.near = 0.25
	cam.far = 9000.0
	add_child(cam)
	world = World.new()
	add_child(world)
	if RenderingServer.get_current_rendering_method() == "forward_plus":
		blur = MotionBlur.new()
		var c := Compositor.new()
		c.compositor_effects = [blur]
		cam.compositor = c
	else:
		world.sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		world.sun.directional_shadow_max_distance = 110.0
	game = Game.new(track, cam, snd)
	game.diff = store.get_value("spiel", "stufe", "normal")
	add_child(game)
	game.finished.connect(_finished)
	snd.song_changed.connect(song_note)
	game.cockpit.setup(world)
	game.inside_changed.connect(world.set_inside)
	_wire()
	snd.music_on = store.get_value("einstellungen", "musik", true)
	apply_opt()
	var a := OS.get_cmdline_user_args()
	if a:
		tested = true
		var tool: Node = load("res://tools/probe.gd").new()
		tool.main = self
		add_child(tool)
		return
	await load_track(store.get_value("spiel", "strecke", "costa"), true)


func _wire() -> void:
	hud.bind(game)
	hud.action.connect(_action)
	hud.track_chosen.connect(load_track)
	hud.opt_set.connect(set_opt)
	hud.diff_chosen.connect(func(d: String) -> void:
		game.diff = d
		_store("spiel", "stufe", d))
	_music_text()


# ---------------- Einstellungen ----------------
func cond() -> Dictionary:
	return {"time": opt.time, "sky": opt.sky, "land": opt.land}


func set_opt(k: String, v: Variant) -> void:
	opt[k] = v
	_store("einstellungen", k, v)
	apply_opt()
	hud.sync()
	if k in ["time", "sky", "land"] and hud.state == "menu":
		load_track(track.id, true)
	if k in ["fx", "eng"] and hud.state == "opt":
		snd.test(k)
	if k == "lang" and T.lang != v:   # Oberfläche neu aufbauen, die Schilder folgen beim Schließen
		T.lang = v
		var old := hud
		hud = Hud.new()
		hud.infos = old.infos
		hud.opt = opt
		add_child(hud)
		old.queue_free()
		_wire()
		hud.info(track.th, track.id, game.diff)
		apply_opt()
		hud.options(true)


func apply_opt() -> void:
	snd.volume({"all": opt.all, "mus": opt.mus, "eng": opt.eng, "fx": opt.fx})
	game.opt = {"cars": float(opt.cars), "time": float(opt.tl), "steer": float(opt.steer), "shake": float(opt.shake)}
	game.view = opt.view
	game.cockpit.set_rear(opt.mir == "1")
	if blur:
		blur.enabled = opt.blur != "0"
	if hud.diag.visible != (opt.diag == "1"):
		hud.diag.toggle(opt.diag == "1")
	hud.diag.quality = T.t({"low": "niedrig", "mid": "mittel", "high": "hoch"}.get(opt.gfx, "Auto"))
	if opt.gfx != _gfx:
		_gfx = opt.gfx
		_low = 0
		var q: Array = {"low": [0.6, Viewport.MSAA_DISABLED, false], "mid": [0.85, Viewport.MSAA_2X, true]}.get(opt.gfx, [1.0, Viewport.MSAA_4X, true])
		get_viewport().scaling_3d_scale = q[0]
		get_viewport().msaa_3d = q[1]
		_shadows(q[2])


func _shadows(fine: bool) -> void:
	fine = fine and blur != null
	world.sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if fine else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	world.sun.directional_shadow_max_distance = 170.0 if fine else 110.0


func song_note() -> void:
	hud.song(Credits.song(snd.song) if snd.music_on and snd.music.playing else "")


func _music_text() -> void:
	song_note()
	for b in hud.music_btns:
		b.text = T.t("Musik: an" if snd.music_on else "Musik: aus")


func open_opt() -> void:
	if hud.state == "play":
		_action("pause")
	opt_from = hud.state
	hud.options(opt_from == "menu")
	snd.start()
	snd.pause(false)
	snd.preview(true)


func close_opt() -> void:
	snd.preview(false)
	snd.pause(true)
	if opt_from == "pause":
		hud.show_sheet("pause")
		return
	hud.show_sheet("menu")
	if built != str(cond()) + opt.lang:
		load_track(track.id, true)


func next_view() -> void:
	var k := Hud.VIEWS.keys()
	set_opt("view", k[(k.find(opt.view) + 1) % k.size()])
	if hud.state == "play":
		game.message.emit(Hud.VIEWS[opt.view], "")


func _resize() -> void:
	var s := get_window().size
	get_window().content_scale_size = Vector2i(1280, 720) if s.x > s.y else Vector2i(480, 854)


func _store(sec: String, key: String, v: Variant) -> void:
	store.set_value(sec, key, v)
	store.save(SAVE)


func load_track(id: String, force := false) -> void:
	if id == track.id and not force:
		return
	hud.load_lbl.text = "%s %s" % [T.t(hud.infos[id].name), T.t("wird aufgebaut …")]
	hud.show_sheet("load")
	for i in 2:
		await get_tree().process_frame
	track.load_track(id, cond())
	world.lang = opt.lang
	built = str(cond()) + opt.lang
	world.build(track)
	game.load_track()
	hud.info(track.th, id, game.diff)
	hud.sync()
	_store("spiel", "strecke", id)
	step(1.0 / 60.0)
	for i in 3:   # Shader übersetzen lassen, solange der Ladeschirm steht
		await RenderingServer.frame_post_draw
	hud.show_sheet("menu")


func start(m: String) -> void:
	last_mode = m
	snd.start()
	snd.pause(false)
	game.setup(m)
	hud.crash_on = false
	hud.diag.reset()
	hud.msg_t = 0.0
	hud.show_sheet("play")
	hud.count_in(3)
	song_note()


func _action(a: String) -> void:
	match a:
		"race", "jagd", "endlos":
			start(a)
		"again":
			start(last_mode)
		"menu":
			game.setup("menu")
			hud.info(track.th, track.id, game.diff)
			hud.show_sheet("menu")
			snd.pause(true)
		"pause":
			hud.show_sheet("pause")
			snd.pause(true)
		"resume":
			hud.show_sheet("play")
			snd.pause(false)
		"music":
			_store("einstellungen", "musik", snd.toggle_music())
			_music_text()
		"next":
			snd.next()
		"full":
			_fullscreen()
		"view":
			next_view()
		"opt":
			open_opt()
		"optx":
			close_opt()
		"cred":
			hud.credits()
			snd.start()
			snd.pause(false)
			snd.preview(true)
		"credx":
			snd.preview(false)
			snd.pause(true)
			hud.show_sheet("menu")
		"reset":
			for k: String in OPT0:
				if k not in ["lang", "time", "sky", "land"]:
					opt[k] = OPT0[k]
					_store("einstellungen", k, OPT0[k])
			apply_opt()
			hud.sync()


func _fullscreen() -> void:
	var w := get_window()
	w.mode = Window.MODE_WINDOWED if w.mode == Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN


func _finished(r: Dictionary) -> void:
	if tested:
		return
	await get_tree().create_timer(1.6).timeout
	if not game.over:
		return
	var key := "%s_%s_%s" % [track.id, r.mode, game.diff]
	var old: int = store.get_value("rekorde", key, 0)
	var km := T.num(r.dist / 1000.0)
	var head := ""
	var sub := ""
	if r.mode == "endlos":
		head = km + " km"
		sub = (T.t("Zeit abgelaufen.") + " " if r.timeout else "") + T.t("Das war eher eine Probefahrt." if r.dist < 4000 else ("Respekt. Der Abschleppdienst kennt dich jetzt." if r.dist < 12000 else "Unheimlich. Bist du sicher, dass du ein Mensch bist?"))
	elif r.timeout:
		head = T.t("Zu spät.")
		sub = "%s %s %s" % [T.t("Das Tor war schon zu."), km, T.t("km hast du geschafft.")]
	elif r.dead:
		head = T.t("Aus.")
		sub = T.t("Alle Autos verschrottet.") + " " + (T.t("Das Rennen läuft ohne dich weiter.") if r.mode == "race" else "%d %s" % [r.tds, T.t("Abschüsse hast du immerhin mitgenommen.")])
	else:
		head = T.place(r.rank)
		sub = T.t(["Gewonnen. Einhändig.", "Knapp daneben ist auch vorbei.", "Immerhin aufs Treppchen.", "Solide Mitte.", "Die Aussicht war schön, oder?", "Letzter. Aber mit Stil."][r.rank - 1]) + " %s %s." % [T.t("Zeit"), Hud.clock_text(r.time)]
	var rec: bool = r.score > old
	if rec:
		_store("rekorde", key, r.score)
	hud.res_head.text = head
	hud.res_sub.text = sub
	hud.res_pts.text = T.dots(r.score) + " " + T.t("Punkte") + " " + (T.t("– neuer Rekord") if rec else T.t("· Rekord") + " " + T.dots(old))
	hud.show_sheet("result")


# ---------------- Bedienung ----------------
func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		match e.physical_keycode:
			KEY_ESCAPE, KEY_P:
				if hud.state == "play":
					_action("pause")
				elif hud.state == "pause":
					_action("resume")
				elif hud.state == "opt":
					close_opt()
				elif hud.state == "cred":
					_action("credx")
			KEY_C:
				if hud.state in ["play", "pause", "menu"]:
					next_view()
			KEY_F3:
				if hud.state != "load":
					set_opt("diag", "0" if opt.diag == "1" else "1")
			KEY_M:
				_action("music")
			KEY_F11:
				_fullscreen()
	if hud.state != "play":
		ptr = -1
		return
	if e is InputEventScreenTouch:
		if e.pressed and ptr == -1:
			_grab(e.index, e.position)
		elif not e.pressed and e.index == ptr:
			ptr = -1
	elif e is InputEventScreenDrag and e.index == ptr:
		_drag(e.position)
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and e.device != InputEvent.DEVICE_ID_EMULATION:
		if e.pressed:
			_grab(-2, e.position)
		elif ptr == -2:
			ptr = -1
	elif e is InputEventMouseMotion and ptr == -2:
		_drag(e.position)


func _grab(i: int, at: Vector2) -> void:
	ptr = i
	p0 = at
	p1 = at


func _drag(at: Vector2) -> void:
	p1 = at
	p0.x = clampf(p0.x, at.x - 62.0, at.x + 62.0)
	p0.y = clampf(p0.y, at.y - 90.0, at.y + 90.0)


func _key(list: Array) -> bool:
	return list.any(Input.is_physical_key_pressed)


func _input_state() -> void:
	var st := (1.0 if _key([KEY_RIGHT, KEY_D]) else 0.0) - (1.0 if _key([KEY_LEFT, KEY_A]) else 0.0)
	var b := _key([KEY_UP, KEY_W, KEY_SPACE, KEY_SHIFT])
	var d := _key([KEY_DOWN, KEY_S, KEY_CTRL])
	hud.thumb = Vector2.INF
	if ptr != -1:
		var x := (p1.x - p0.x) / 54.0 * float(opt.steer)
		st = clampf(signf(x) * pow(absf(x), 1.25), -1.0, 1.0)
		b = p1.y - p0.y < -34.0
		d = p1.y - p0.y > 34.0
		hud.thumb = p0
		hud.thumb_at = p1
		hud.thumb_state = "b" if b else ("d" if d else "")
	var pads := Input.get_connected_joypads()
	if pads:
		var x := Input.get_joy_axis(pads[0], JOY_AXIS_LEFT_X)
		if absf(x) > 0.12:
			st = x
		var y := Input.is_joy_button_pressed(pads[0], JOY_BUTTON_Y)
		if y and not _pad_y:
			next_view()
		_pad_y = y
		b = b or Input.is_joy_button_pressed(pads[0], JOY_BUTTON_A) or Input.get_joy_axis(pads[0], JOY_AXIS_TRIGGER_RIGHT) > 0.4
		d = d or Input.is_joy_button_pressed(pads[0], JOY_BUTTON_X) or Input.get_joy_axis(pads[0], JOY_AXIS_TRIGGER_LEFT) > 0.4
	game.inp_st = st
	game.inp_boost = b
	game.inp_brake = d


# ---------------- Bild ----------------
var gtime := 0.0


func step(dt: float) -> void:
	game.update(dt)
	gtime += dt * game.slow
	World.set_g("g_time", gtime)
	world.follow(cam)
	_storm(dt)
	world.env.adjustment_saturation = 1.0 - 0.7 * (1.0 - game.slow) if game.p.wreck else 1.0
	if blur:
		blur.ring = game.ring.visible
		blur.car = game.p.g.global_transform
		blur.reset = blur.reset or game.cut
		blur.strength = clampf(0.62 / 60.0 / maxf(dt, 0.004), 0.2, 0.8) * float(opt.blur)
		blur.boost = Game.damp(blur.boost, 1.0 if game.p.boosting else 0.0, 6.0, dt)


## Gewitter: Blitz hellt das Bild kurz auf, der Donner folgt
func _storm(dt: float) -> void:
	if not track.th.storm or game.mode == "menu":
		flash = 0.0
	else:
		bolt -= dt
		if bolt < 0.0:
			bolt = 5.0 + randf() * 11.0
			flash = 1.0
			snd.thunder(0.3 + randf() * 1.8)
		flash *= exp(-dt * (9.0 if flash > 0.5 else 4.0))
	world.env.tonemap_exposure = float(track.th.exp) / 1.8 * (1.0 + flash * 1.5)


func _process(dt: float) -> void:
	hud.diag.frame(dt, hud.state == "play")
	if tested or hud.state == "load":
		return
	hud.tick(dt)
	if hud.state == "pause" or (hud.state == "opt" and opt_from == "pause"):
		if blur:
			blur.strength = 0.0
		return
	if hud.state == "play":
		_input_state()
		_adapt(dt)
	else:
		game.inp_st = 0.0
		game.inp_boost = false
		game.inp_brake = false
	step(minf(dt, 0.05))


## Ruckelt es, sinkt zuerst die Auflösung der 3D-Ansicht, dann Kantenglättung und Schatten
func _adapt(dt: float) -> void:
	if opt.gfx != "auto":
		return
	_ft += dt
	_fn += 1
	if _fn < 60:
		return
	var ms := _ft / _fn * 1000.0
	_ft = 0.0
	_fn = 0
	_low = _low + 1 if ms > 20.0 else 0
	if _low < 2:
		return
	_low = 0
	var v := get_viewport()
	if v.scaling_3d_scale > 0.65:
		v.scaling_3d_scale = maxf(0.6, v.scaling_3d_scale * 0.87)
		hud.diag.note = "Auflösung angepasst"
	elif v.msaa_3d == Viewport.MSAA_4X:
		v.msaa_3d = Viewport.MSAA_2X
	elif world.sun.directional_shadow_mode == DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS:
		_shadows(false)


func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED] and hud.state == "play" and not tested:
		_action("pause")
