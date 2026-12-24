class_name Sound
extends Node
## Ton: Motor, Wind, Reifen, Aufprall als Schleifen und Einzelklänge, dazu Rockstücke (CC0, siehe credits.gd).

signal song_changed

var loops := {}
var hits: Array[AudioStreamPlayer] = []
var _h := 0
var music := AudioStreamPlayer.new()
var music_on := true
var song := -1
var bag: Array = []     # gemischt, jedes Stück einmal, dann neu
var rpm := 0.3
var vol := {"all": 90.0, "mus": 80.0, "eng": 60.0, "fx": 70.0}
var still := false
var _probe := 0.0
var _lp := AudioEffectLowPassFilter.new()
var _mlp := AudioEffectLowPassFilter.new()


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Motor und Geräusche laufen durch einen eigenen Begrenzer, die Musik daran vorbei. So drückt der Motor sie nicht weg.
	var comp := AudioEffectCompressor.new()
	comp.threshold = -16.0
	comp.ratio = 6.0
	for b: Array in [["Fahrt", comp, "Master"], ["Klang", null, "Fahrt"], ["Motor", _lp, "Fahrt"], ["Musik", _mlp, "Master"]]:
		AudioServer.add_bus()
		var i := AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, b[0])
		AudioServer.set_bus_send(i, b[2])
		if b[1]:
			AudioServer.add_bus_effect(i, b[1])
	AudioServer.add_bus_effect(0, AudioEffectHardLimiter.new())
	_mlp.cutoff_hz = 20000.0
	for n: String in ["engine", "wind", "skid", "scrape", "turbo", "siren", "rain"]:
		var a := AudioStreamPlayer.new()
		var w: AudioStreamWAV = load("res://audio/%s.wav" % n).duplicate()
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_end = w.data.size() / 2
		a.stream = w
		a.volume_linear = 0.0
		a.bus = "Motor" if n == "engine" else "Klang"
		add_child(a)
		loops[n] = a
	for i in 10:
		var a := AudioStreamPlayer.new()
		a.bus = "Klang"
		add_child(a)
		hits.append(a)
	music.bus = "Musik"
	music.finished.connect(next)
	add_child(music)
	volume()


## Regler 0..100; quadratisch, damit sie sich gleichmäßig anfühlen
func volume(v := {}) -> void:
	vol.merge(v, true)
	for b: Array in [["Master", "all", 1.2], ["Musik", "mus", 1.6], ["Motor", "eng", 0.75], ["Klang", "fx", 1.0]]:
		var q: float = pow(vol[b[1]] / 100.0, 2.0) * b[2]
		if still and b[1] == "eng" and _probe <= 0.0:
			q = 0.0
		AudioServer.set_bus_volume_linear(AudioServer.get_bus_index(b[0]), q)


## Einstellungen offen: Fahrgeräusche aus, Musik läuft zum Probehören
func preview(on: bool) -> void:
	still = on
	_probe = 0.0
	for n: String in loops:
		if on:
			loops[n].volume_linear = 0.0
	volume()


func test(k: String) -> void:
	if k == "fx":
		hit(0.5)
	elif k == "eng":
		_probe = 1.3
		loops.engine.volume_linear = 0.32
		loops.engine.pitch_scale = 1.4
		_lp.cutoff_hz = 1900.0
		volume()


func _process(dt: float) -> void:
	if _probe > 0.0:
		_probe -= dt
		if _probe <= 0.0:
			volume()


func thunder(delay: float) -> void:
	await get_tree().create_timer(delay).timeout
	_one("thunder", 1.4 / (1.0 + delay * 0.4), randf_range(0.8, 1.05))


func start() -> void:
	for n: String in loops:
		if not loops[n].playing:
			loops[n].play()
	if not music.playing:
		next()


func next() -> void:
	if bag.is_empty():
		bag = range(Credits.SONGS.size())
		bag.shuffle()
		if bag[-1] == song:
			bag.reverse()
	song = bag.pop_back()
	music.stream = load("res://audio/m%d.mp3" % (song + 1))
	if music_on:
		music.play()
		song_changed.emit()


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
	_vol("rain", 0.0 if menu or g.trk.kind[int(p.s / g.trk.ds) % g.trk.n] in [1, 4, 6] else g.trk.th.rain * 0.16, real)
	_vol("siren", g.siren * 0.09, real)
	_mlp.cutoff_hz = Game.damp(_mlp.cutoff_hz, 480.0 if g.slow < 0.5 else 20000.0, 8.0, real)
