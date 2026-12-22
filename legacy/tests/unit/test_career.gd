extends GutTest
## Karriere: Stufen, Freischaltung über Sterne, alle Strecken eingeordnet.

const Career := preload("res://career.gd")
const Tracks := preload("res://tracks.gd")


func test_every_track_belongs_to_exactly_one_stage() -> void:
	var seen := {}
	for s in Career.STAGES:
		for id in s["tracks"]:
			assert_false(seen.has(id), "%s doppelt" % id)
			seen[id] = true
			assert_gte(Career.track_index(id), 0, "%s existiert" % id)
	assert_eq(Career.order().size(), Tracks.LIST.size(), "alle Strecken im Menü")


func test_stages_unlock_with_stars() -> void:
	assert_true(Career.unlocked(0, 0), "Stufe 1 immer offen")
	assert_false(Career.unlocked(1, 0))
	assert_true(Career.unlocked(1, int(Career.STAGES[1]["need"])))
	assert_eq(Career.open_stage(0), 0)
	assert_eq(Career.open_stage(999), Career.STAGES.size() - 1)


func test_later_stages_are_harder() -> void:
	for s in range(1, Career.STAGES.size()):
		var prev := 0.0
		var cur := 0.0
		for id in Career.STAGES[s - 1]["tracks"]:
			prev += float(Tracks.LIST[Career.track_index(id)]["d1"])
		for id2 in Career.STAGES[s]["tracks"]:
			cur += float(Tracks.LIST[Career.track_index(id2)]["d1"])
		assert_gt(cur / Career.STAGES[s]["tracks"].size(), prev / Career.STAGES[s - 1]["tracks"].size(), "Stufe %d schwerer" % (s + 1))


func test_results_are_stored_per_difficulty() -> void:
	assert_eq(Tracks.result_section("dorfrunde", 0), "strecke_dorfrunde_leicht")
	assert_eq(Tracks.result_section("dorfrunde", 1), "strecke_dorfrunde_normal")
	assert_eq(Tracks.result_section("dorfrunde", 2), "strecke_dorfrunde_schwer")
