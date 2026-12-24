extends Node
## Testläufe ohne Bedienung.
##   -- sim costa,wald race,jagd        Autopilot fährt, Ausgabe von Kennzahlen
##      ER_HAND=0 lässt das Auto ohne jede Eingabe rollen, ER_DIFF=leicht wählt die Stufe
##   -- tief costa,stadt 60             misst, wie tief Autos in Straße, Wand und anderen Autos stecken
##   -- shot costa race 0.12 1.5,3 [f]  Bilder nach t Sekunden ab Streckenanteil 0.12, f = Funktionsname unten
var main: Node


func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	await call(a[0], a)
	get_tree().quit()


func sim(a: PackedStringArray) -> void:
	for id in a[1].split(","):
		main.track.load_track(id)
		main.game.load_track()
		for m in a[2].split(","):
			var g: Game = main.game
			if OS.get_environment("ER_DIFF"):
				g.diff = OS.get_environment("ER_DIFF")
			g.setup(m)
			g.auto = OS.get_environment("ER_HAND") != "0"
			g.bot_jump = true
			var said := {}
			var f := func(t: String, _s: String) -> void:
				var k := t.split("  ")[0]
				said[k] = said.get(k, 0) + 1
			g.message.connect(f)
			var tt := 0.0
			var air := 0.0
			var vs := 0.0
			var bad := 0
			var crashes := 0
			var was := false
			var n := 0
			var us := Time.get_ticks_usec()
			while not g.over and tt < 260.0:
				if a.size() > 3:
					g.lives = 3
				g.update(1.0 / 60.0)
				tt += 1.0 / 60.0
				n += 1
				vs += g.p.v
				air += 1.0 / 60.0 if g.p.air else 0.0
				crashes += 1 if g.p.wreck and not was else 0
				was = g.p.wreck
				if not is_finite(g.p.s + g.p.d + g.p.y + g.p.v + main.cam.position.x):
					bad += 1
			g.message.disconnect(f)
			print("%s %s: %d s, %d Unfälle, Fehler %d, Luft %.1f s, Schnitt %d km/h, Platz %d, Tore %d, Abschüsse %d, Punkte %d, Zeit aus %s, tot %s, %.2f ms/Bild" % [id, m, tt, crashes, bad, air, vs / n * 3.6, g.rank(), g.gi, g.tds, g.score, g.timeout, g.dead, (Time.get_ticks_usec() - us) / 1000.0 / n])
			print("   ", said)


func tief(a: PackedStringArray) -> void:
	var g: Game = main.game
	for id in a[1].split(","):
		main.track.load_track(id)
		g.load_track()
		g.auto = true
		g.bot_jump = true
		g.setup("race")
		var m := {"Räder": [0.0, 0, 0], "Dach": [0.0, 0, 0], "Auto": [0.0, 0, 0], "Wand": [0.0, 0, 0]}
		var put := func(k: String, v: float) -> void:
			m[k] = [maxf(m[k][0], v), m[k][1] + (1 if v > 0.03 else 0), m[k][2] + 1]
		var r := Track.P.new()
		for n in int(float(a[2]) * 60.0):
			if g.over:
				g.over = false
				g.setup("race")
			g.lives = 3
			g.clock = 20.0
			g.update(1.0 / 60.0)
			for list: Array[Game.Ent] in [[g.p] as Array[Game.Ent], g.traffic, g.act]:
				for e in list:
					if (not e.active and not e.player) or absf(e.d) > 9.3 or absf(g.trk.rel(e.s, g.p.s)) > 120.0:
						continue
					g.trk.at(e.s, r)
					if e.rh <= 0.0:
						put.call("Dach" if e.wreck or e.air else "Räder", e.box.sink(e.g.transform, e.d, r, r.y - r.bank * e.d, g.trk))
					if not e.air and not e.wreck:
						put.call("Wand", absf(e.d) + e.box.reach(e.psi) - (9.0 if r.kind == 1 else 9.45))
					if e != g.p and g.ghost <= 0.0 and absf(e.y - g.p.y) < 1.2 and absf(g.trk.rel(e.s, g.p.s)) < 7.0:
						put.call("Auto", Solid.sep(g.p.box, g.p.psi, e.box, e.psi, Vector2(g.trk.rel(e.s, g.p.s), e.d - g.p.d)).z)
		var t := ""
		for k: String in m:
			t += "  %s max %.2f m, %.1f%% von %d" % [k, m[k][0], 100.0 * m[k][1] / maxi(1, m[k][2]), m[k][2]]
		print(id, t)


func shot(a: PackedStringArray) -> void:
	# ER_COND=nacht,regen,winter  ER_VIEW=cockpit  ER_OUT=name  ER_LANG=en
	var c := (OS.get_environment("ER_COND") + ",,").split(",")
	main.opt.merge({"time": c[0] if c[0] else "auto", "sky": c[1] if c[1] else "auto", "land": c[2] if c[2] else "auto"}, true)
	if OS.get_environment("ER_VIEW"):
		main.opt.view = OS.get_environment("ER_VIEW")
	main.apply_opt()
	main.track.load_track(a[1], main.cond())
	if OS.get_environment("ER_LANG"):
		main.set_opt("lang", OS.get_environment("ER_LANG"))
	main.world.lang = T.lang
	main.world.build(main.track)
	var g: Game = main.game
	g.load_track()
	main.hud.info(main.track.th, a[1], "normal")
	if a[2] == "menu":
		main.hud.show_sheet("menu")
		main.step(0.01)
	else:
		g.setup(a[2])
		main.hud.show_sheet("play")
		g.auto = true
		g.count = 0.0
		var s: float = float(a[3]) * main.track.length
		g.p.s = s
		g.p.prog = s
		g.p.v = 70.0
		g.p.y = main.track.pos(s, 1.9).y
		while g.next_gate() < s:
			g.gi += 1
	if a.size() > 5:
		await call(a[5])
	var t := 0.0
	var i := 0
	for x in a[4].split(","):
		while t < float(x):
			main.step(1.0 / 60.0)
			main.hud.tick(1.0 / 60.0)
			t += 1.0 / 60.0
		await RenderingServer.frame_post_draw
		if i == 0:
			main.game.cockpit.n = 1
			for k in 5:
				await RenderingServer.frame_post_draw
		main.step(1.0 / 60.0)
		main.hud.tick(1.0 / 60.0)
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/tmp/%s_%d.png" % [OS.get_environment("ER_OUT") if OS.get_environment("ER_OUT") else (a[1] if a.size() < 6 else a[5]), i])
		i += 1


func abspann() -> void:
	main._action("cred")
	await get_tree().process_frame


func wetter() -> void:   # Auswahl im Hauptmenü benutzen
	main.hud.opt_set.emit("time", "nacht")
	for i in 12:
		await get_tree().process_frame
	print("gewählt: ", main.opt.time, " geladen: ", main.track.th.time, " Blatt: ", main.hud.state)


func schutz() -> void:   # Schild, doppelte Punkte
	main.game.shield = 9.0
	main.game.dbl = 7.0


func geist() -> void:
	main.game.ghost = 4.0


func musik() -> void:   # Anzeige des Stücks
	main.snd.start()
	main.song_note()


func pause() -> void:
	musik()
	main._action("pause")


func takedown() -> void:
	var g: Game = main.game
	var e := g.rivals[0]
	e.active = true
	e.d = g.p.d + 2.5
	e.s = g.p.s + 3.0
	e.prog = g.p.prog + 3.0
	e.y = g.p.y
	g.p.boost = 0.9
	main.step(0.01)
	g.wreck(e, 62.0, 4.0, 7.0, true)


func crash() -> void:
	main.step(0.01)
	main.game.crash("Frontal")


func drift() -> void:
	var g: Game = main.game
	g.auto = false
	g.p.d = 6.0
	g.inp_st = -1.0
	g.inp_brake = true


func salto() -> void:
	var g: Game = main.game
	g.bot_jump = true
	g.p.d = 5.5
	g.p.boost = 1.0


## -- flow x : klickt sich durch Menü, Rennen, Pause, Streckenwechsel und Zeitablauf
func flow(_a: PackedStringArray) -> void:
	var m := main
	m.tested = false
	var wait := func(n: int) -> void:
		for i in n:
			await get_tree().process_frame
	var key := func(k: Key, on: bool) -> void:
		var e := InputEventKey.new()
		e.physical_keycode = k
		e.pressed = on
		Input.parse_input_event(e)
	await m.load_track("costa", true)
	print("Start: ", m.hud.state, " Strecke ", m.track.id)
	m.hud.cards["wald"].pressed.emit()
	await wait.call(4)
	while m.hud.state != "menu":
		await get_tree().process_frame
	print("Wechsel: ", m.track.id, " ", m.hud.state)
	m.world.props.visible = false   # hier zählt nur die Bedienung
	m.cam.compositor = null
	m.world.sun.shadow_enabled = false
	m.hud.action.emit("race")
	await wait.call(30)
	m.game.count = 0.01
	key.call(KEY_RIGHT, true)
	await wait.call(60)
	print("rechts: ", m.game.inp_st, " d=", snappedf(m.game.p.d, 0.1), " v=", snappedf(m.game.p.v, 0.1))
	key.call(KEY_RIGHT, false)
	var t := InputEventScreenTouch.new()
	t.index = 0
	t.position = Vector2(300, 300)
	t.pressed = true
	Input.parse_input_event(t)
	var g := InputEventScreenDrag.new()
	g.index = 0
	g.position = Vector2(255, 250)
	Input.parse_input_event(g)
	await wait.call(5)
	print("Daumen: ", snappedf(m.game.inp_st, 0.01), " Turbo ", m.game.inp_boost)
	t = t.duplicate()
	t.pressed = false
	Input.parse_input_event(t)
	key.call(KEY_ESCAPE, true)
	key.call(KEY_ESCAPE, false)
	await wait.call(5)
	print("Pause: ", m.hud.state)
	m.hud.action.emit("resume")
	m.game.clock = 0.05
	await get_tree().create_timer(3.0).timeout
	print("Ergebnis: ", m.hud.state, " / ", m.hud.res_head.text, " / ", m.hud.res_pts.text)
	m.hud.action.emit("again")
	await wait.call(5)
	print("Nochmal: ", m.hud.state, " Leben ", m.game.lives)
	m.hud.action.emit("menu")
	print("Menü: ", m.hud.state)
	m.hud.cards["fuerth"].pressed.emit()
	await wait.call(6)
	for w: Array in [["time", "nacht"], ["sky", "regen"]]:   # Auswahl im Hauptmenü
		var ob: OptionButton = m.hud.world_btns[w[0]]
		ob.item_selected.emit((Mood.TIMES if w[0] == "time" else Mood.SKIES).keys().find(w[1]))
	await wait.call(12)
	print("Fürth: ", m.track.id, " ", m.track.th.time, " Regen ", m.track.th.rain, " Runden ", m.hud.race_laps)
	m.hud.action.emit("opt")
	await wait.call(3)
	print("Einstellungen: ", m.hud.state, " ", m.hud.cond.text)
	m.hud.opt_btns["lang/en"].pressed.emit()
	m.hud.opt_sliders["mus"][0].value = 65
	await wait.call(3)
	print("  ", m.hud.state, " ", m.hud.cond.text, " Musik ", m.opt.mus)
	m.hud.action.emit("optx")
	await wait.call(4)
	while m.hud.state != "menu":
		await get_tree().process_frame
	print("  gebaut: ", m.built, " Regen ", m.track.th.rain, " ", m.hud.menu_text.text)
	m.hud.action.emit("race")
	m.game.count = 0.01
	for v in 3:
		key.call(KEY_C, true)
		key.call(KEY_C, false)
		await wait.call(3)
		print("  Sicht ", m.game.view, " / ", m.game.kv, " / ", m.hud.msg)
	key.call(KEY_F3, true)
	key.call(KEY_F3, false)
	await wait.call(4)
	print("  Diagnose ", m.hud.diag.visible, " ", m.hud.diag.n)
	m.hud.action.emit("opt")
	await wait.call(3)
	var s0: float = m.game.p.s
	await wait.call(5)
	print("  angehalten ", s0 == m.game.p.s, " ", m.hud.state, " nur Menü sichtbar: ", m.hud.opt_groups[0][0].visible)
	key.call(KEY_ESCAPE, true)
	key.call(KEY_ESCAPE, false)
	await wait.call(3)
	print("  zurück: ", m.hud.state, "   fehlende Texte: ", T.missing.keys())
	m.set_opt("lang", "de")
	for k: String in m.OPT0:
		m.set_opt(k, m.OPT0[k])


## -- opt x : Bild des Einstellungsfensters
func opt(_a: PackedStringArray) -> void:
	if OS.get_environment("ER_LANG"):
		main.opt.lang = OS.get_environment("ER_LANG")
		T.lang = main.opt.lang
	await main.load_track("costa", true)
	for q: String in ["menu", "opt"]:
		if q == "opt":
			main.set_opt("diag", "1")
			main.open_opt()
		for i in 3:
			main.hud.tick(0.02)
			main.hud.diag.frame(0.02, true)
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/tmp/opt_%s.png" % q)
	main.set_opt("diag", "0")


## -- ampel stadt : Wer bei Rot wartet, darf nicht getroffen werden
func ampel(a: PackedStringArray) -> void:
	main.track.load_track(a[1], main.cond())
	var g: Game = main.game
	g.load_track()
	var r := {"warten": 0, "Treffer": 0, "grün": 0, "fahren": 0, "Unfall": 0, "Verkehr hält": 0}
	for k in 160:
		g.setup("endlos")
		g.count = 0.0
		var c: Dictionary = main.track.cross[k % main.track.cross.size()]
		g.p.s = main.track.wrap(c.s - 420.0)
		g.p.prog = g.p.s
		g.p.v = 72.0
		g.junction(0.0)
		g.xred = true
		var wait := k % 2 == 0
		var hit := [false]
		var f := func(why: String, _l: int) -> void: hit[0] = hit[0] or why == "Quer"
		g.crashed.connect(f)
		var held := false
		for i in 60 * 14:
			g.clock = 20.0
			g.p.dmg = 0.0
			g.ghost = 0.0
			var d: float = main.track.rel(c.s, g.p.s)
			g.inp_brake = wait and g.xst != "G" and d < 130.0 and d > 14.0
			g.inp_st = clampf((1.9 - g.p.d) * 0.4, -1, 1)
			if wait and g.xst == "R" and d < 22.0 and d > 10.0:
				g.p.v = 0.0
			g.update(1.0 / 60.0)
			for e in g.traffic:
				held = held or (e.active and e.v < 0.6 and absf(main.track.rel(e.s, c.s)) < 60.0 and not e.wreck)
			if OS.has_environment("ER_LOG") and not wait and d < 4.0 and d + g.p.v / 60.0 >= 4.0:
				print(" ".join([snappedf(g.xt, 0.1), g.xst, g.p.wreck, roundi(g.p.v), snappedf(g.p.d, 0.1), g.crossing.filter(func(e: Game.Ent) -> bool: return e.active and e.xs == c.s).map(func(e: Game.Ent) -> String: return str(roundi(e.d * e.xdir)))]))
			if g.xst == "G" and wait and g.xt > 7.0:
				r["grün"] += 1
				g.xt = 0.5
			if d < -30.0 or hit[0]:
				break
		g.crashed.disconnect(f)
		r["warten" if wait else "fahren"] += 1
		if hit[0]:
			r["Treffer" if wait else "Unfall"] += 1
		if held:
			r["Verkehr hält"] += 1
	print(r)


## -- pegel x : Lautstärke von Musik und Fahrgeräuschen bei Vollgas
func pegel(_a: PackedStringArray) -> void:
	main.track.load_track("costa", main.cond())
	var g: Game = main.game
	g.load_track()
	g.setup("endlos")
	g.auto = true
	main.snd.start()
	main.snd.music.seek(35.0)
	var m := {"Musik": [], "Fahrt": [], "Master": []}
	for i in 900:
		g.p.inv = 9.0
		g.clock = 20.0
		g.update(1.0 / 60.0)
		await get_tree().process_frame
		if i > 400:
			for b: String in m:
				m[b].append(AudioServer.get_bus_peak_volume_left_db(AudioServer.get_bus_index(b), 0))
	for b: String in m:
		m[b].sort()
		print(b, " mittlerer Spitzenpegel ", snappedf(m[b][m[b].size() / 2], 0.1), " dB")
