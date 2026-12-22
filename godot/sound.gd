class_name Sound
extends Node
## Ton: Motor, Wind, Reifen, Aufprall als Schleifen und Einzelklänge, dazu drei Rockstücke (CC0).

var loops := {}
var hits: Array[AudioStreamPlayer] = []
var _h := 0
var music := AudioStreamPlayer.new()
var music_on := true
var song := 0
var rpm := 0.3
var _lp := AudioEffectLowPassFilter.new()
var _mlp := AudioEffectLowPassFilter.new()


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for b: Array in [["Motor", _lp], ["Musik", _mlp]]:
		AudioServer.add_bus()
		var i := AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, b[0])
		AudioServer.add_bus_effect(i, b[1])
	AudioServer.add_bus_effect(0, AudioEffectHardLimiter.new())
	_mlp.cutoff_hz = 20000.0
	for n: String in ["engine", "wind", "skid", "scrape", "turbo", "siren"]:
		var a := AudioStreamPlayer.new()
		var w: AudioStreamWAV = load("res://audio/%s.wav" % n).duplicate()
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_end = w.data.size() / 2
		a.stream = w
		a.volume_linear = 0.0
		if n == "engine":
			a.bus = "Motor"
		add_child(a)
		loops[n] = a
	for i in 10:
		var a := AudioStreamPlayer.new()
		add_child(a)
		hits.append(a)
	music.bus = "Musik"
	music.volume_linear = 0.42
	music.finished.connect(next)
	add_child(music)
	song = randi() % 3


func start() -> void:
	for n: String in loops:
		if not loops[n].playing:
			loops[n].play()
	if not music.playing:
		next()


func next() -> void:
	song = (song + 1) % 3
	music.stream = load("res://audio/m%d.mp3" % (song + 1))
	if music_on:
		music.play()


func toggle_music() -> bool:
	music_on = not music_on
	if music_on:
		next()
	else:
		music.stop()
	return music_on


func pause(on: bool) -> void:
	for n: String in loops:
		loops[n].stream_paused = on
	music.stream_paused = on


func _one(n: String, vol: float, pitch := 1.0) -> void:
	_h = (_h + 1) % hits.size()
	hits[_h].stream = load("res://audio/%s.wav" % n)
	hits[_h].volume_linear = vol
	hits[_h].pitch_scale = pitch
	hits[_h].play()


func hit(a := 1.0, low := 1.0) -> void:
	_one("hit", a, (0.75 + 0.3 * low) * randf_range(0.92, 1.08))


func blip(p := 1.0) -> void:
	_one("blip", 0.2, p)


func whoosh() -> void:
	_one("whoosh", 0.4)


func _vol(n: String, v: float, real: float) -> void:
	loops[n].volume_linear = Game.damp(loops[n].volume_linear, v, 18.0, real)


func update(g: Game, real: float) -> void:
	var p := g.p
	var menu := g.mode == "menu"
	var sp := p.v / 76.0
	var gears := [0.0, 0.17, 0.33, 0.5, 0.68, 0.86, 1.45]
	var k := 0
	while k < 5 and sp > gears[k + 1]:
		k += 1
	var u := clampf((sp - gears[k]) / (gears[k + 1] - gears[k]), 0.0, 1.0)
	rpm = Game.damp(rpm, (0.5 if k else 0.2) + u * (0.5 if k else 0.8) + (0.15 if p.air else 0.0), 9.0, real)
	var rate := 0.45 + 0.55 * g.slow
	var ld := 0.0 if p.wreck else (0.45 if p.brake else 1.0)
	loops.engine.pitch_scale = (58.0 + rpm * 175.0) / 120.0 * rate
	_lp.cutoff_hz = (500.0 + rpm * 2300.0 * ld + (1800.0 if p.boosting else 0.0)) * rate
	_vol("engine", 0.0 if menu else (0.03 if p.wreck else 0.22 + 0.1 * ld), real)
	_vol("wind", 0.02 if menu else minf(0.24, sp * sp * 0.15), real)
	loops.wind.pitch_scale = 0.7 + sp * 0.8
	_vol("skid", 0.0 if p.air or menu else clampf((p.slip - 0.12) * 1.1, 0.0, 0.32) * minf(1.0, p.v / 30.0), real)
	_vol("scrape", p.scrape * 0.2, real)
	_vol("turbo", 0.5 if p.boosting else 0.0, real)
	_vol("siren", g.siren * 0.09, real)
	_mlp.cutoff_hz = Game.damp(_mlp.cutoff_hz, 480.0 if g.slow < 0.5 else 20000.0, 8.0, real)
