extends Node
## Ton: Soundeffekte, Motor, Wind, Reifenquietschen, Turbo, Regen und Musik.
## Die Berechnung der Lautstärken ist statisch und damit ohne Spiel testbar;
## `host` (Main) liefert nur Tempo, Gas und Lenkzustand.

const Cfg := preload("res://cfg.gd")
const Gfx := preload("res://gfx.gd")
const Sfx := preload("res://audio.gd")
const MusicPlayer := preload("res://music_player.gd")

var host   # Main-Node (untypisiert: Tempo, Gas, Lenkung und Turbo werden dynamisch gelesen)
var sfx: Dictionary = {}
var sfx_pool: Array = []
var sfx_i := 0
var eng_lo: AudioStreamPlayer
var eng_hi: AudioStreamPlayer
var wind_p: AudioStreamPlayer
var skid_p: AudioStreamPlayer
var turbo_p: AudioStreamPlayer
var rain_p: AudioStreamPlayer
var music: Node   # MusicPlayer: Stücke aus audio/music mit Überblendung und Crash-Tiefpass
var eng_db := 0.0
var skid_vol := 0.0
var turbo_vol := 0.0

## Explicitly release both looping and pooled playback before leaving the tree.
func shutdown() -> void:
	for child in get_children():
		if child is AudioStreamPlayer:
			child.stop()
			child.stream = null

func _exit_tree() -> void:
	shutdown()


## Normiertes Tempo 0..1 für Motor und Wind.
static func speed_norm(cur_speed: float, min_speed: float, max_speed: float) -> float:
	return clampf((cur_speed - min_speed) / (max_speed * 1.5 - min_speed), 0.0, 1.0)


## Ziel-Lautstärke des Quietschens (0..0.9): beim Bremsen, starkem Lenken und Rutschen, nur schnell und am Boden.
static func skid_target(speed: float, airborne: bool, braking: bool, yaw: float, slide_x: float) -> float:
	if speed <= 45.0 or airborne:
		return 0.0
	var t := 0.7 if braking else 0.0
	t = maxf(t, clampf((absf(sin(yaw)) - 0.25) * 3.0, 0.0, 0.6))
	return maxf(t, clampf(absf(slide_x) / 5.0, 0.0, 0.9))


## Tonhöhe und Lautstärke (dB) der beiden Motorschichten: {lo_pitch, hi_pitch, lo_db, hi_db}.
static func engine_params(n: float, gas: float, eng_db: float) -> Dictionary:
	return {
		"lo_pitch": lerpf(0.8, 2.8, n) + 0.1 * gas,
		"hi_pitch": lerpf(0.9, 2.6, n) + 0.1 * gas,
		"lo_db": linear_to_db(lerpf(1.0, 0.4, n)) - 12.0 + eng_db + 2.0 * gas,
		"hi_db": linear_to_db(maxf(lerpf(0.02, 1.0, n), 0.001)) - 13.0 + eng_db + 2.0 * gas,
	}


## Fertige Klänge: werden einmal synthetisiert und bei jedem weiteren Start wiederverwendet (das Erzeugen dauerte
## gemessen etwa 1,1 s pro Start, mehr als der ganze übrige Szenenaufbau). Streams sind unveränderliche Ressourcen,
## jeder Player spielt seine eigene Wiedergabe davon.
static var _snd := {}


static func cached(key: String, make: Callable) -> AudioStream:
	if not _snd.has(key):
		_snd[key] = make.call()
	return _snd[key]


func setup(h) -> void:
	host = h
	sfx = {
		"crash": cached("crash", Callable(Sfx, "crash")), "bump": cached("bump", Callable(Sfx, "bump")),
		"explosion": cached("explosion", Callable(Sfx, "explosion")),
		"turbo": cached("turbo", Callable(Sfx, "pickup_turbo")), "shield": cached("shield", Callable(Sfx, "pickup_shield")),
		"repair": cached("repair", Callable(Sfx, "pickup_repair")),
		"tick": cached("tick", Callable(Sfx, "tick")), "alarm": cached("alarm", Callable(Sfx, "alarm")),
		"launch": cached("launch", Callable(Sfx, "launch")), "land": cached("land", Callable(Sfx, "land")),
		"salto": cached("salto", Callable(Sfx, "salto")), "siren": cached("siren", Callable(Sfx, "siren")),
	}
	for i in 8:
		var p := AudioStreamPlayer.new()
		add_child(p)
		sfx_pool.append(p)
	eng_db = Cfg.f("engine_db")
	eng_lo = _loop_player(cached("eng_lo", Callable(Sfx, "engine").bind(800, 14, 0.15, 55)), -12.0)
	eng_hi = _loop_player(cached("eng_hi", Callable(Sfx, "engine").bind(400, 18, 0.35, 110)), -80.0)
	wind_p = _loop_player(cached("wind", Callable(Sfx, "wind")), -80.0)
	skid_p = _loop_player(cached("skid", Callable(Sfx, "skid")), -80.0)
	turbo_p = _loop_player(cached("turbo_loop", Callable(Sfx, "turbo_loop")), -80.0)
	if Gfx.rain:
		sfx["thunder"] = cached("thunder", Callable(Sfx, "thunder"))
		rain_p = _loop_player(cached("rain_loop", Callable(Sfx, "rain_loop")), -14.0)
	music = MusicPlayer.new()
	add_child(music)
	music.setup(Cfg.f("music_db"), Cfg.b("music_on"), cached("music", Callable(Sfx, "music")))


func _loop_player(stream: AudioStream, db: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.volume_db = db
	add_child(p)
	p.play()
	return p


func play_sfx(key: String, db: float = 0.0, pitch: float = 1.0) -> void:
	if not sfx.has(key) or sfx_pool.is_empty():
		return
	var p: AudioStreamPlayer = sfx_pool[sfx_i]
	sfx_i = (sfx_i + 1) % sfx_pool.size()
	p.stream = sfx[key]
	p.volume_db = db
	p.pitch_scale = pitch
	p.play()
	if music != null and key in ["crash", "explosion"]:   # Musik wie bei Burnout kurz dumpf
		music.crash(1.0 if key == "explosion" or db >= -1.0 else 0.6)


## Musik an/aus (Taste N); liefert true, wenn sie jetzt pausiert ist.
func toggle_music() -> bool:
	return music.toggle()


func stop_music() -> void:
	music.stop()


## Motor, Wind, Reifenquietschen und Turbo folgen dem Fahrverhalten.
func update(delta: float) -> void:
	var n := speed_norm(host.cur_speed, host.MIN_SPEED, host.MAX_SPEED)
	var gas := 1.0 if host.throttle > 0.0 else 0.0
	var e := engine_params(n, gas, eng_db)
	eng_lo.pitch_scale = e["lo_pitch"]
	eng_hi.pitch_scale = e["hi_pitch"]
	eng_lo.volume_db = e["lo_db"]
	eng_hi.volume_db = e["hi_db"]
	wind_p.volume_db = linear_to_db(maxf(n * n, 0.001)) - 10.0
	var target := skid_target(host.speed, host.flight.airborne, host.throttle < 0.0, host.steer.yaw, host.steer.slide_x)
	skid_vol = move_toward(skid_vol, target, 4.0 * delta)
	skid_p.volume_db = linear_to_db(maxf(skid_vol, 0.0001)) - 8.0
	turbo_vol = move_toward(turbo_vol, 1.0 if host.power.turbo > 0.0 else 0.0, 3.0 * delta)
	turbo_p.volume_db = linear_to_db(maxf(turbo_vol, 0.0001)) - 14.0
	music.update(delta, host.power.turbo > 0.0)


## Motor, Wind, Quietschen und Turbo aus (Explosion, Spielende).
func silence_loops() -> void:
	for p in [eng_lo, eng_hi, wind_p, skid_p, turbo_p]:
		(p as AudioStreamPlayer).stop()
