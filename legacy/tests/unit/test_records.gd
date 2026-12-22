extends GutTest
## Tests für records.gd: Rang-Titel und Speichern des Endlos-Rekords.

const Records := preload("res://records.gd")
const Tracks := preload("res://tracks.gd")
const PATH := "user://test_records.cfg"


func before_each() -> void:
	_cleanup()


func after_each() -> void:
	_cleanup()


func _cleanup() -> void:
	if FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))


func test_rank_titles_at_the_thresholds() -> void:
	assert_eq(Records.rank_title(0), "Fahrschüler")
	assert_eq(Records.rank_title(499), "Fahrschüler")
	assert_eq(Records.rank_title(500), "Sonntagsfahrer")
	assert_eq(Records.rank_title(1499), "Sonntagsfahrer")
	assert_eq(Records.rank_title(1500), "Raser")
	assert_eq(Records.rank_title(2999), "Raser")
	assert_eq(Records.rank_title(3000), "Straßenkönig")
	assert_eq(Records.rank_title(5999), "Straßenkönig")
	assert_eq(Records.rank_title(6000), "Legende")
	assert_eq(Records.rank_title(1000000), "Legende")


func test_missing_file_gives_zero() -> void:
	assert_eq(Records.load_best(PATH), 0)


func test_save_and_load_roundtrip() -> void:
	Records.save_best(1234, PATH)
	assert_eq(Records.load_best(PATH), 1234)


func test_saving_again_overwrites_the_record() -> void:
	Records.save_best(100, PATH)
	Records.save_best(900, PATH)
	assert_eq(Records.load_best(PATH), 900)


func test_saving_the_record_keeps_other_sections() -> void:
	var cf := ConfigFile.new()
	cf.set_value("strecke_staubtal", "bestzeit", 48.2)
	cf.set_value("strecke_staubtal", "sterne", 3)
	cf.save(PATH)
	Records.save_best(777, PATH)
	var check := ConfigFile.new()
	assert_eq(check.load(PATH), OK)
	assert_eq(check.get_value("strecke_staubtal", "bestzeit"), 48.2, "Streckenzeit darf nicht verloren gehen")
	assert_eq(check.get_value("strecke_staubtal", "sterne"), 3)
	assert_eq(Records.load_best(PATH), 777, "Rekord der aktuellen Stufe")
