extends Node
## Musik: echte Stücke aus res://audio/music/ (OGG, freie Lizenzen, siehe LICENSE.txt dort) in gemischter
## Reihenfolge mit Überblendung. Reagiert aufs Spiel wie bei Burnout: bei Crashs kurz dumpf und leiser
## (Tiefpass), mit Turbo etwas lauter. Ohne Stücke im Ordner läuft die alte, im Code erzeugte Musik.

const MUSIC_DIR := "res://audio/music/"
const BUS := "Music"
const FADE := 2.0            # Überblendung zwischen zwei Stücken (s)
const CRASH_CUTOFF := 700.0  # Tiefpass beim Crash (Hz)
const OPEN_CUTOFF := 20000.0
const DUCK_DB := -7.0        # so viel leiser direkt nach einem Crash
const BOOST_DB := 2.0        # so viel lauter mit Turbo

var tracks: Array[String] = []
var order: Array[int] = []
var pos := -1
var base_db := -14.0
var players: Array[AudioStreamPlayer] = []
var cur := 0                 # Index des gerade führenden Players (0/1)
var fade_t := 0.0            # läuft von FADE bis 0 während einer Überblendung
var hit := 0.0               # 1 direkt nach einem Crash, klingt ab
var boost_k := 0.0
var paused := false
var _rng := RandomNumberGenerator.new()
var _lowpass: AudioEffectLowPassFilter


## Liste der Stücke (sortiert); in exportierten Spielen liefert list_directory die Originalnamen.
static func list_tracks(dir: String = MUSIC_DIR) -> Array[String]:
	var out: Array[String] = []
	if not DirAccess.dir_exists_absolute(dir):
		return out
	for f in ResourceLoader.list_directory(dir):
		if f.get_extension().to_lower() in ["ogg", "mp3", "wav"]:
			out.append(dir + f)
	out.sort()
	return out


## Gemischte Reihenfolge, ohne dass das letzte Stück der alten Runde gleich wieder als erstes kommt.
static func shuffled(n: int, rng: RandomNumberGenerator, avoid_first: int = -1) -> Array[int]:
	var a: Array[int] = []
	for i in n:
		a.append(i)
	for i in range(n - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t := a[i]
		a[i] = a[j]
		a[j] = t
	if n > 1 and a[0] == avoid_first:
		var t2 := a[0]
		a[0] = a[n - 1]
		a[n - 1] = t2
	return a


## Lautstärke (dB) aus Grundwert, Crash-Abklingen (0..1) und Turbo (0..1).
static func level_db(base: float, hit_k: float, boost: float) -> float:
	return base + DUCK_DB * hit_k + BOOST_DB * boost


## Tiefpass-Grenzfrequenz: nach dem Crash dumpf, dann logarithmisch wieder offen.
static func cutoff_hz(hit_k: float) -> float:
	return exp(lerpf(log(OPEN_CUTOFF), log(CRASH_CUTOFF), clampf(hit_k, 0.0, 1.0)))


func setup(db: float, on: bool, fallback: AudioStream) -> void:
	base_db = db
	_rng.randomize()
	_ensure_bus()
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.bus = BUS
		p.volume_db = -80.0
		add_child(p)
		players.append(p)
		p.finished.connect(_on_finished.bind(i))
	tracks = list_tracks()
	if tracks.is_empty():
		players[0].stream = fallback   # alte Code-Musik (läuft in Schleife)
		players[0].volume_db = base_db
		players[0].play()
	else:
		order = shuffled(tracks.size(), _rng)
		_next(true)
	set_paused(not on)


func _ensure_bus() -> void:
	var idx := AudioServer.get_bus_index(BUS)
	if idx < 0:
		AudioServer.add_bus()
		idx = AudioServer.bus_count - 1
		AudioServer.set_bus_name(idx, BUS)
		AudioServer.set_bus_send(idx, "Master")
		var lp := AudioEffectLowPassFilter.new()
		lp.cutoff_hz = OPEN_CUTOFF
		AudioServer.add_bus_effect(idx, lp)
	_lowpass = AudioServer.get_bus_effect(idx, 0) as AudioEffectLowPassFilter


## Nächstes Stück starten; mit Überblendung, außer beim allerersten.
func _next(first: bool = false) -> void:
	if tracks.is_empty():
		return
	pos += 1
	if pos >= order.size():
		order = shuffled(tracks.size(), _rng, order[order.size() - 1])
		pos = 0
	var stream: AudioStream = load(tracks[order[pos]])
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = false
	var nxt := cur if first else 1 - cur
	players[nxt].stream = stream
	players[nxt].volume_db = level_db(base_db, hit, boost_k) if first else -60.0
	players[nxt].play()
	if not first:
		cur = nxt
		fade_t = FADE


func _on_finished(i: int) -> void:
	if i == cur and not tracks.is_empty():
		_next()


## Stück kurz vor dem Ende überblenden, Crash- und Turbo-Wirkung nachführen.
func update(delta: float, boosting: bool) -> void:
	if players.is_empty():
		return
	hit = move_toward(hit, 0.0, delta / 1.6)
	boost_k = move_toward(boost_k, 1.0 if boosting else 0.0, delta * 2.0)
	if _lowpass != null:
		_lowpass.cutoff_hz = cutoff_hz(hit)
	var target := level_db(base_db, hit, boost_k)
	var p: AudioStreamPlayer = players[cur]
	if fade_t > 0.0:
		fade_t = maxf(fade_t - delta, 0.0)
		var k := 1.0 - fade_t / FADE
		p.volume_db = lerpf(-60.0, target, sqrt(k))
		var old: AudioStreamPlayer = players[1 - cur]
		old.volume_db = lerpf(target, -60.0, k * k)
		if fade_t <= 0.0:
			old.stop()
	else:
		p.volume_db = target
	# kurz vor dem Ende schon das nächste Stück einblenden
	if not tracks.is_empty() and fade_t <= 0.0 and p.playing and p.stream != null:
		var left := p.stream.get_length() - p.get_playback_position()
		if left < FADE and left > 0.0:
			_next()


## Crash/Explosion: Musik kurz dumpf und leiser (stärker = näher an 1).
func crash(strength: float = 1.0) -> void:
	hit = maxf(hit, clampf(strength, 0.0, 1.0))


func set_paused(v: bool) -> void:
	paused = v
	for p in players:
		p.stream_paused = v


func toggle() -> bool:
	set_paused(not paused)
	return paused


func stop() -> void:
	for p in players:
		p.stop()
	tracks.clear()
