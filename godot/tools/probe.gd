extends Node
## Testläufe ohne Bedienung.
##   -- sim costa,wald race,jagd        Autopilot fährt, Ausgabe von Kennzahlen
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
			g.setup(m)
			g.auto = true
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


func shot(a: PackedStringArray) -> void:
	main.track.load_track(a[1])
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
		call(a[5])
	var t := 0.0
	var i := 0
	for x in a[4].split(","):
		while t < float(x):
			main.step(1.0 / 60.0)
			main.hud.tick(1.0 / 60.0)
			t += 1.0 / 60.0
		await RenderingServer.frame_post_draw
		if i == 0:
			for k in 3:
				await RenderingServer.frame_post_draw
		main.step(1.0 / 60.0)
		main.hud.tick(1.0 / 60.0)
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/tmp/%s_%d.png" % [a[1] if a.size() < 6 else a[5], i])
		i += 1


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
