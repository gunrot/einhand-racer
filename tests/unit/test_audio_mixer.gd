extends GutTest
## Tests der reinen Berechnungen in audio_mixer.gd (ohne Spiel und ohne Audiogeräte).

const AudioMixer := preload("res://audio_mixer.gd")

func test_shutdown_releases_loop_and_effect_streams_and_is_repeatable() -> void:
	var mixer := AudioMixer.new()
	add_child_autofree(mixer)
	for looping in [false, true]:
		var stream := AudioStreamWAV.new()
		stream.format = AudioStreamWAV.FORMAT_16_BITS
		stream.mix_rate = 8000
		stream.data = PackedByteArray([0, 0, 0, 0])
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD if looping else AudioStreamWAV.LOOP_DISABLED
		stream.loop_end = 2
		var player := AudioStreamPlayer.new()
		player.stream = stream
		mixer.add_child(player)
		player.play()
	mixer.shutdown()
	mixer.shutdown()
	for player in mixer.get_children():
		assert_false(player.playing)
		assert_null(player.stream, "shutdown drops the player-owned playback resource")


func test_speed_norm_clamps_and_scales() -> void:
	assert_eq(AudioMixer.speed_norm(10.0, 15.0, 105.0), 0.0)
	assert_eq(AudioMixer.speed_norm(15.0, 15.0, 105.0), 0.0)
	assert_eq(AudioMixer.speed_norm(1000.0, 15.0, 105.0), 1.0)
	assert_almost_eq(AudioMixer.speed_norm(15.0 + (105.0 * 1.5 - 15.0) * 0.5, 15.0, 105.0), 0.5, 0.0001)


func test_skid_silent_when_slow_or_airborne() -> void:
	assert_eq(AudioMixer.skid_target(40.0, false, true, 0.4, 5.0), 0.0)
	assert_eq(AudioMixer.skid_target(80.0, true, true, 0.4, 5.0), 0.0)


func test_skid_braking_gives_base_level() -> void:
	assert_almost_eq(AudioMixer.skid_target(80.0, false, true, 0.0, 0.0), 0.7, 0.0001)
	assert_eq(AudioMixer.skid_target(80.0, false, false, 0.0, 0.0), 0.0)


func test_skid_from_steering_and_sliding() -> void:
	# Kleiner Lenkeinschlag: unter der Schwelle -> still
	assert_eq(AudioMixer.skid_target(80.0, false, false, 0.2, 0.0), 0.0)
	# Voller Einschlag (0.45 rad): sin ~0.435 -> (0.435-0.25)*3 ~ 0.55
	assert_almost_eq(AudioMixer.skid_target(80.0, false, false, 0.45, 0.0), (sin(0.45) - 0.25) * 3.0, 0.0001)
	# Rutschen: slide_x 2.5 -> 0.5, gedeckelt bei 0.9
	assert_almost_eq(AudioMixer.skid_target(80.0, false, false, 0.0, 2.5), 0.5, 0.0001)
	assert_almost_eq(AudioMixer.skid_target(80.0, false, false, 0.0, -50.0), 0.9, 0.0001)


func test_skid_takes_the_loudest_source() -> void:
	assert_almost_eq(AudioMixer.skid_target(80.0, false, true, 0.0, 4.0), 0.8, 0.0001)


func test_engine_pitch_rises_with_speed_and_gas() -> void:
	var idle := AudioMixer.engine_params(0.0, 0.0, 0.0)
	var fast := AudioMixer.engine_params(1.0, 0.0, 0.0)
	var gas := AudioMixer.engine_params(0.0, 1.0, 0.0)
	assert_almost_eq(idle["lo_pitch"], 0.8, 0.0001)
	assert_almost_eq(fast["lo_pitch"], 2.8, 0.0001)
	assert_almost_eq(gas["lo_pitch"], 0.9, 0.0001)
	assert_gt(fast["hi_pitch"], idle["hi_pitch"])


func test_engine_layers_crossfade() -> void:
	var idle := AudioMixer.engine_params(0.0, 0.0, 0.0)
	var fast := AudioMixer.engine_params(1.0, 0.0, 0.0)
	assert_gt(idle["lo_db"], fast["lo_db"])   # tiefe Schicht wird leiser
	assert_gt(fast["hi_db"], idle["hi_db"])   # hohe Schicht wird lauter


func test_engine_db_offset_and_gas_boost() -> void:
	var base := AudioMixer.engine_params(0.5, 0.0, 0.0)
	var loud := AudioMixer.engine_params(0.5, 0.0, 6.0)
	var gas := AudioMixer.engine_params(0.5, 1.0, 0.0)
	assert_almost_eq(loud["lo_db"] - base["lo_db"], 6.0, 0.0001)
	assert_almost_eq(gas["hi_db"] - base["hi_db"], 2.0, 0.0001)


func test_cached_builds_a_sound_only_once() -> void:
	var counter := [0]
	var make := func() -> AudioStream:
		counter[0] += 1
		return AudioStreamWAV.new()
	var a: AudioStream = AudioMixer.cached("test_once_%d" % get_instance_id(), make)
	var b: AudioStream = AudioMixer.cached("test_once_%d" % get_instance_id(), make)
	assert_same(a, b, "zweiter Aufruf liefert dieselbe Ressource")
	assert_eq(counter[0], 1, "nur einmal erzeugt")


func test_cached_keeps_different_keys_apart() -> void:
	var a: AudioStream = AudioMixer.cached("test_k1_%d" % get_instance_id(), func() -> AudioStream: return AudioStreamWAV.new())
	var b: AudioStream = AudioMixer.cached("test_k2_%d" % get_instance_id(), func() -> AudioStream: return AudioStreamWAV.new())
	assert_not_same(a, b)
