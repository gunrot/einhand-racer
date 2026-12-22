extends RefCounted
## Alle Klänge werden beim Start im Code erzeugt (keine Audiodateien nötig):
## Motor, Wind, Reifen, Crash, Explosion, Goodies und eine kleine Musikschleife.

const RATE := 22050

static var _rng := RandomNumberGenerator.new()


# ---------------------------------------------------------------- Helfer
static func _buf(seconds: float) -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(int(seconds * RATE))
	return b


static func _wav(s: PackedFloat32Array, loop: bool = false, peak: float = 0.9) -> AudioStreamWAV:
	var m := 0.0001
	for v in s:
		m = maxf(m, absf(v))
	var g := peak / m
	var bytes := PackedByteArray()
	bytes.resize(s.size() * 2)
	for i in s.size():
		bytes.encode_s16(i * 2, int(clampf(s[i] * g, -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = bytes
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = s.size()
	return w


static func _noise(s: PackedFloat32Array, lp: float, gain: float, env_k: float, start: int = 0) -> void:
	## Rauschen mit Tiefpass (lp 0..1, kleiner = dumpfer) und exponentiellem Abklingen
	var y := 0.0
	for i in range(start, s.size()):
		var t := float(i - start) / RATE
		y += lp * (_rng.randf_range(-1.0, 1.0) - y)
		s[i] += y * gain * exp(-t * env_k)


static func _tone(s: PackedFloat32Array, start_s: float, dur: float, f0: float, f1: float, amp: float,
		decay_k: float = 3.0, harm: float = 0.0, attack: float = 0.004) -> void:
	## Ton mit gleitender Frequenz, optionalen Obertönen (harm) und Hüllkurve
	var i0 := int(start_s * RATE)
	var n := int(dur * RATE)
	var ph := 0.0
	for k in n:
		var i := i0 + k
		if i >= s.size():
			break
		var t := float(k) / RATE
		var u := float(k) / float(maxi(n - 1, 1))
		ph += TAU * lerpf(f0, f1, u) / RATE
		var v := sin(ph)
		if harm > 0.0:
			v += harm * sin(ph * 2.0) + harm * 0.5 * sin(ph * 3.0)
		var env := minf(t / attack, 1.0) * exp(-t * decay_k)
		s[i] += v * amp * env


# ---------------------------------------------------------------- Dauerklänge (Schleifen)
## Ein Motorzyklus wird oft wiederholt: sauber loopbar, die Tonhöhe folgt später dem Tempo.
static func engine(period: int, harmonics: int, bright: float, cycles: int) -> AudioStreamWAV:
	_rng.seed = 5 + period
	var one := PackedFloat32Array()
	one.resize(period)
	var phases := []
	for k in harmonics:
		phases.append(_rng.randf() * TAU)
	for i in period:
		var x := float(i) / float(period)
		var v := 0.0
		for k in range(1, harmonics + 1):
			var a := 1.0 / pow(float(k), 1.0 - bright)
			if k % 2 == 0:
				a *= 1.5   # gerade Obertöne betonen = Zündimpulse
			if k == 1:
				a *= 0.25   # tiefster Grundton: kaum hörbar, würde nur Lautstärke fressen
			v += a * sin(TAU * float(k) * x + float(phases[k - 1]))
		one[i] = tanh(v * 0.38)
	var s := PackedFloat32Array()
	s.resize(period * cycles)
	for c in cycles:
		var amp := _rng.randf_range(0.88, 1.12)
		for i in period:
			s[c * period + i] = one[i] * amp
	return _wav(s, true, 0.8)


static func wind() -> AudioStreamWAV:
	_rng.seed = 21
	var n := RATE * 2
	var s := PackedFloat32Array()
	s.resize(n)
	var y := 0.0
	for i in n:
		y += 0.18 * (_rng.randf_range(-1.0, 1.0) - y)
		s[i] = y
	# Nahtlos machen: Ende in den Anfang überblenden
	var fade := 2000
	for i in fade:
		var u := float(i) / float(fade)
		s[i] = s[i] * u + s[n - fade + i] * (1.0 - u) * 1.0
	var out := s.slice(0, n - fade)
	return _wav(out, true, 0.7)


static func skid() -> AudioStreamWAV:
	_rng.seed = 33
	var n := RATE * 2
	var s := PackedFloat32Array()
	s.resize(n)
	var y := 0.0
	var z := 0.0
	for i in n:
		var w := _rng.randf_range(-1.0, 1.0)
		y += 0.5 * (w - y)
		z += 0.08 * (y - z)
		var t := float(i) / RATE
		s[i] = (y - z) * (0.8 + 0.2 * sin(TAU * 7.0 * t)) + 0.3 * sin(TAU * 1180.0 * t + 2.0 * sin(TAU * 3.0 * t))
	var fade := 2000
	for i in fade:
		var u := float(i) / float(fade)
		s[i] = s[i] * u + s[n - fade + i] * (1.0 - u)
	return _wav(s.slice(0, n - fade), true, 0.6)


# ---------------------------------------------------------------- Einzelklänge
static func rain_loop() -> AudioStreamWAV:
	_rng.seed = 61
	var n := RATE * 3
	var s := PackedFloat32Array()
	s.resize(n)
	var lo := 0.0
	for i in n:
		var w := _rng.randf_range(-1.0, 1.0)
		lo += 0.12 * (w - lo)
		s[i] = (w - lo) * 0.6 + lo * 0.25   # Rauschen mit betonten Höhen
	# einzelne Tropfen, die aufplatschen
	for k in 260:
		var i0 := _rng.randi_range(0, n - 200)
		var amp := _rng.randf_range(0.15, 0.6)
		for j in _rng.randi_range(20, 90):
			s[i0 + j] += _rng.randf_range(-1.0, 1.0) * amp * exp(-float(j) / 25.0)
	var fade := 2000
	for i in fade:
		var u := float(i) / float(fade)
		s[i] = s[i] * u + s[n - fade + i] * (1.0 - u)
	return _wav(s.slice(0, n - fade), true, 0.6)


static func thunder() -> AudioStreamWAV:
	_rng.seed = 71
	var n := int(5.0 * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var y := 0.0
	for i in n:
		var t := float(i) / RATE
		var lp := 0.02 + 0.10 * exp(-t * 0.8)
		y += lp * (_rng.randf_range(-1.0, 1.0) - y)
		var roll := 0.6 + 0.4 * sin(t * 9.0 + sin(t * 3.0) * 2.0)   # Grollen
		s[i] = y * roll * 3.0 * minf(t / 0.05, 1.0) * exp(-t * 0.65)
	for i in int(0.15 * RATE):   # scharfer Knall am Anfang
		var t2 := float(i) / RATE
		s[i] += _rng.randf_range(-1.0, 1.0) * 0.8 * exp(-t2 * 30.0)
	_tone(s, 0.0, 3.0, 58.0, 28.0, 1.0, 0.9)
	return _wav(s)


static func crash() -> AudioStreamWAV:
	_rng.seed = 41
	var s := _buf(0.8)
	_noise(s, 0.4, 1.3, 6.0)
	_noise(s, 0.9, 0.5, 20.0)
	_tone(s, 0.0, 0.5, 90.0, 38.0, 1.4, 7.0)
	for f in [310.0, 517.0, 911.0, 1470.0]:
		_tone(s, 0.0, 0.4, f, f * 0.97, 0.18, 16.0)
	return _wav(s)


static func bump() -> AudioStreamWAV:
	_rng.seed = 42
	var s := _buf(0.35)
	_noise(s, 0.5, 0.9, 14.0)
	_tone(s, 0.0, 0.25, 140.0, 60.0, 1.0, 12.0)
	_tone(s, 0.0, 0.2, 640.0, 600.0, 0.12, 20.0)
	return _wav(s)


static func explosion() -> AudioStreamWAV:
	_rng.seed = 43
	var n := int(2.4 * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var y := 0.0
	for i in n:
		var t := float(i) / RATE
		var lp := 0.04 + 0.6 * exp(-t * 3.5)   # erst scharf, dann dumpf
		y += lp * (_rng.randf_range(-1.0, 1.0) - y)
		s[i] = y * 1.6 * minf(t / 0.004, 1.0) * exp(-t * 1.9)
	_tone(s, 0.0, 1.8, 62.0, 24.0, 1.6, 1.4)
	_tone(s, 0.0, 0.5, 130.0, 50.0, 1.0, 5.0)
	# Knistern und Trümmer
	for k in 40:
		var at := _rng.randf_range(0.25, 1.9)
		var i0 := int(at * RATE)
		var amp := _rng.randf_range(0.1, 0.45) * exp(-at * 0.9)
		var len := _rng.randi_range(80, 500)
		for j in len:
			if i0 + j < n:
				s[i0 + j] += _rng.randf_range(-1.0, 1.0) * amp * exp(-float(j) / 90.0)
	return _wav(s)


static func pickup_turbo() -> AudioStreamWAV:
	var s := _buf(0.55)
	_tone(s, 0.0, 0.45, 300.0, 1500.0, 0.6, 2.5, 0.5)
	_tone(s, 0.06, 0.4, 450.0, 2200.0, 0.3, 3.0, 0.3)
	_rng.seed = 51
	_noise(s, 0.25, 0.5, 4.0)
	return _wav(s)


static func _saturate(s: PackedFloat32Array, drive: float) -> void:
	## weiche Sättigung: macht Töne dichter und „fetter“
	var n := tanh(drive)
	for i in s.size():
		s[i] = tanh(s[i] * drive) / n


static func tick() -> AudioStreamWAV:
	## Countdown-Piep: tief, voll und lang genug zum Klingen. Mehrere leicht verstimmte Schichten
	## (Schwebung), Oktave und Sub darunter, dazu weiche Sättigung. Höher wird er über pitch_scale.
	var s := _buf(0.5)
	_tone(s, 0.0, 0.42, 440.0, 430.0, 0.60, 3.2, 0.85, 0.004)
	_tone(s, 0.0, 0.42, 444.0, 434.0, 0.50, 3.2, 0.85, 0.004)
	_tone(s, 0.0, 0.42, 220.0, 215.0, 0.70, 3.0, 0.45, 0.004)
	_tone(s, 0.0, 0.36, 110.0, 108.0, 0.55, 3.0, 0.0, 0.004)
	_tone(s, 0.0, 0.12, 1320.0, 1290.0, 0.12, 14.0, 0.2, 0.002)
	_saturate(s, 1.9)
	return _wav(s, false, 0.97)


static func alarm() -> AudioStreamWAV:
	## Letzte Sekunden: dringender Doppelpiep im selben fetten Klang, etwas höher
	var s := _buf(0.62)
	for off in [0.0, 0.26]:
		_tone(s, off, 0.21, 660.0, 640.0, 0.60, 4.0, 0.9, 0.003)
		_tone(s, off, 0.21, 665.0, 645.0, 0.50, 4.0, 0.9, 0.003)
		_tone(s, off, 0.21, 330.0, 320.0, 0.70, 3.8, 0.45, 0.003)
		_tone(s, off, 0.18, 165.0, 160.0, 0.55, 3.5, 0.0, 0.003)
		_tone(s, off, 0.09, 1980.0, 1920.0, 0.12, 14.0, 0.2, 0.002)
	_saturate(s, 2.0)
	return _wav(s, false, 0.97)


static func pickup_shield() -> AudioStreamWAV:
	var s := _buf(0.7)
	_tone(s, 0.0, 0.6, 660.0, 660.0, 0.7, 5.0, 0.15)
	_tone(s, 0.09, 0.6, 990.0, 990.0, 0.6, 5.0, 0.15)
	_tone(s, 0.0, 0.7, 1320.0, 1320.0, 0.25, 4.0)
	return _wav(s)


static func pickup_repair() -> AudioStreamWAV:
	var s := _buf(0.6)
	_tone(s, 0.00, 0.2, 523.0, 523.0, 0.7, 7.0, 0.2)
	_tone(s, 0.08, 0.2, 659.0, 659.0, 0.7, 7.0, 0.2)
	_tone(s, 0.16, 0.4, 784.0, 784.0, 0.7, 6.0, 0.2)
	return _wav(s)


static func launch() -> AudioStreamWAV:
	_rng.seed = 61
	var s := _buf(0.5)
	_noise(s, 0.2, 0.7, 5.0)
	_tone(s, 0.0, 0.4, 180.0, 520.0, 0.35, 5.0, 0.4)
	return _wav(s)


static func land() -> AudioStreamWAV:
	_rng.seed = 62
	var s := _buf(0.4)
	_noise(s, 0.3, 0.8, 16.0)
	_tone(s, 0.0, 0.3, 100.0, 45.0, 1.2, 9.0)
	return _wav(s)


static func siren() -> AudioStreamWAV:
	## Sanftes Warn-Glockenspiel (zwei fallende Töne, zweimal) statt greller Sirene
	var s := _buf(1.5)
	var notes := [523.25, 392.0, 523.25, 392.0]
	var times := [0.0, 0.26, 0.72, 0.98]
	for k in 4:
		var f: float = notes[k]
		_tone(s, times[k], 0.5, f, f, 0.5, 6.0, 0.18, 0.012)
	return _wav(s, false, 0.6)


static func salto() -> AudioStreamWAV:
	var s := _buf(0.7)
	for k in 4:
		var f := 523.0 * pow(2.0, [0, 4, 7, 12][k] / 12.0)
		_tone(s, float(k) * 0.08, 0.35, f, f, 0.55, 6.0, 0.25)
	return _wav(s)


static func turbo_loop() -> AudioStreamWAV:
	_rng.seed = 71
	var n := RATE
	var s := PackedFloat32Array()
	s.resize(n)
	var y := 0.0
	for i in n:
		var t := float(i) / RATE
		y += 0.3 * (_rng.randf_range(-1.0, 1.0) - y)
		s[i] = y * 0.6 + 0.25 * sin(TAU * 220.0 * t) * (1.0 + 0.5 * sin(TAU * 8.0 * t))
	return _wav(s, true, 0.6)


# ---------------------------------------------------------------- Musik
## Ruhige Fahrmusik: 92 BPM, weiche Akkordfläche, tiefer Bass, sanfter Puls, spärliche Melodie, Echo.
static func music() -> AudioStreamWAV:
	_rng.seed = 81
	var bpm := 92.0
	var beat := 60.0 / bpm
	var bars := 8
	var s := _buf(beat * 4.0 * float(bars))
	var roots := [110.0, 87.31, 130.81, 98.0]                # A2 F2 C3 G2
	var chords := [[220.0, 261.63, 329.63, 392.0], [174.61, 220.0, 261.63, 329.63], [261.63, 329.63, 392.0, 493.88], [196.0, 246.94, 293.66, 392.0]]
	var penta := [440.0, 523.25, 587.33, 659.25, 783.99]    # a-Moll-Pentatonik
	var mel := [[3, -1, -1, 1, -1, 2, -1, -1], [1, -1, -1, 0, -1, -1, 1, -1], [2, -1, 3, -1, -1, 4, -1, -1], [3, -1, -1, 2, -1, 1, -1, -1]]
	for bar in bars:
		var t0 := float(bar) * 4.0 * beat
		var ci := bar % 4
		var chord: Array = chords[ci]
		# weiche Fläche (langsames Einschwingen)
		for f3 in chord:
			_tone(s, t0, beat * 4.0, float(f3), float(f3), 0.05, 0.25, 0.0, 0.9)
		# Bass: zwei lange, runde Töne pro Takt
		_tone(s, t0, beat * 2.2, roots[ci], roots[ci], 0.30, 1.4, 0.12, 0.02)
		_tone(s, t0 + beat * 2.5, beat * 1.4, roots[ci], roots[ci], 0.22, 2.0, 0.12, 0.02)
		# sanfter Puls auf 1 und 3
		_tone(s, t0, 0.25, 75.0, 42.0, 0.22, 11.0)
		_tone(s, t0 + beat * 2.0, 0.25, 75.0, 42.0, 0.16, 11.0)
		# Melodie: wenige gezupfte Töne (zweite Hälfte rückwärts gespielt)
		var pat: Array = mel[ci]
		for e in 8:
			var idx: int = pat[e] if bar < 4 else pat[7 - e]
			if idx < 0:
				continue
			var fm: float = penta[idx]
			_tone(s, t0 + float(e) * beat * 0.5, 0.6, fm, fm, 0.10, 4.5, 0.22, 0.012)
	# Echo (schleifensicher): zwei Wiederholungen
	var n := s.size()
	var dry := s.duplicate()
	var d1 := int(beat * 0.75 * RATE)
	for i in n:
		s[i] += 0.30 * dry[(i - d1 + n) % n] + 0.14 * dry[(i - 2 * d1 + n * 2) % n]
	return _wav(s, true, 0.7)
