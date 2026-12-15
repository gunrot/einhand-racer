extends GutTest
## Musik: Reihenfolge, Lautstärke und Crash-Tiefpass (statische Rechnungen, ohne Ton).

const MusicPlayer := preload("res://music_player.gd")


func test_shuffle_contains_every_track_once_and_avoids_repeat() -> void:
	var rng := RandomNumberGenerator.new()
	for s in 20:
		rng.seed = s
		var a := MusicPlayer.shuffled(5, rng, 3)
		var sorted := a.duplicate()
		sorted.sort()
		assert_eq(sorted, [0, 1, 2, 3, 4])
		assert_ne(a[0], 3, "das zuletzt gespielte Stück kommt nicht sofort wieder")


func test_crash_ducks_and_muffles_then_recovers() -> void:
	assert_eq(MusicPlayer.level_db(-14.0, 0.0, 0.0), -14.0)
	assert_lt(MusicPlayer.level_db(-14.0, 1.0, 0.0), -18.0, "nach dem Crash deutlich leiser")
	assert_gt(MusicPlayer.level_db(-14.0, 0.0, 1.0), -14.0, "mit Turbo lauter")
	assert_almost_eq(MusicPlayer.cutoff_hz(0.0), MusicPlayer.OPEN_CUTOFF, 1.0)
	assert_almost_eq(MusicPlayer.cutoff_hz(1.0), MusicPlayer.CRASH_CUTOFF, 1.0)
	assert_lt(MusicPlayer.cutoff_hz(0.5), 5000.0, "halb abgeklungen noch hörbar dumpf")


func test_music_folder_holds_tracks_with_license() -> void:
	var tracks := MusicPlayer.list_tracks()
	assert_gt(tracks.size(), 0, "Stücke in audio/music")
	assert_true(FileAccess.file_exists(MusicPlayer.MUSIC_DIR + "LICENSE.txt"), "Lizenzen der Stücke")
