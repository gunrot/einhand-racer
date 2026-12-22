extends GutTest
## Tests der Spielende-Auswertung (results.gd).

const Results := preload("res://results.gd")

var trk := {"name": "TESTSTRECKE", "gold": 30.0, "silver": 45.0}


func _endless(score: int, best: int) -> Dictionary:
	return Results.summarize({}, score, best, 3, 1234.5, 2, 0.0, 0.0, "", 0.0, 0, 0, 0.0)


func _track(kind: String, score: int, best: int, run_time: float, time_left: float, old_time: float) -> Dictionary:
	return Results.summarize(trk, score, best, 2, 800.0, 1, run_time, time_left, kind, 1000.0, 1, 4, old_time)


func test_endless_without_record() -> void:
	var r := _endless(500, 900)
	assert_false(r["record"])
	assert_eq(r["best"], 900)
	assert_eq(r["title"], "GAME OVER")
	assert_eq(r["sub"], "")
	assert_eq(r["stars"], -1)


func test_endless_record_updates_best_and_shows_it() -> void:
	var r := _endless(1500, 900)
	assert_true(r["record"])
	assert_eq(r["best"], 1500)
	assert_eq(r["rows"][3], ["Rekord", "1500"])


func test_endless_rows_and_rank() -> void:
	var r := _endless(1500, 900)
	assert_eq(r["rows"][0], ["Gefahren", "1234 m"])
	assert_eq(r["rows"][1], ["Gegner abgeschossen", "3"])
	assert_eq(r["rows"][2], ["Abschnitt", "2"])
	assert_ne(r["rank"], "")


func test_track_finish_adds_time_bonus_and_stars() -> void:
	var r := _track("finish", 1000, 0, 28.0, 10.0, 0.0)
	assert_true(r["finished"])
	assert_eq(r["tbonus"], 300)
	assert_eq(r["score"], 1300)
	assert_eq(r["stars"], 3)
	assert_eq(r["title"], "ZIEL!")
	assert_true(r["good"])
	assert_eq(r["sub"], "TESTSTRECKE")


func test_track_stars_by_time() -> void:
	assert_eq(_track("finish", 0, 0, 30.0, 0.0, 0.0)["stars"], 3)
	assert_eq(_track("finish", 0, 0, 31.0, 0.0, 0.0)["stars"], 2)
	assert_eq(_track("finish", 0, 0, 45.0, 0.0, 0.0)["stars"], 2)
	assert_eq(_track("finish", 0, 0, 46.0, 0.0, 0.0)["stars"], 1)


func test_track_new_best_time() -> void:
	assert_true(_track("finish", 0, 0, 40.0, 0.0, 0.0)["new_best_time"])   # noch keine Bestzeit
	assert_true(_track("finish", 0, 0, 40.0, 0.0, 50.0)["new_best_time"])
	assert_false(_track("finish", 0, 0, 40.0, 0.0, 35.0)["new_best_time"])
	assert_eq(_track("finish", 0, 0, 40.0, 0.0, 35.0)["extra"], "")
	assert_eq(_track("finish", 0, 0, 40.0, 0.0, 50.0)["extra"], "NEUE BESTZEIT!")


func test_track_time_up_and_crash() -> void:
	var t := _track("time", 400, 1000, 60.0, 0.0, 0.0)
	assert_eq(t["title"], "ZEIT ABGELAUFEN")
	assert_false(t["finished"])
	assert_eq(t["stars"], -1)
	assert_eq(t["tbonus"], 0)
	var c := _track("", 400, 1000, 20.0, 5.0, 0.0)
	assert_eq(c["title"], "GAME OVER")


func test_track_unfinished_rows() -> void:
	var r := _track("time", 400, 1000, 60.0, 0.0, 0.0)
	assert_eq(r["rows"][0], ["Noch bis zum Ziel", "200 m"])
	assert_eq(r["rows"][1], ["Etappe", "2 / 5"])


func test_track_remaining_distance_never_negative() -> void:
	var r := Results.summarize(trk, 0, 0, 0, 5000.0, 1, 60.0, 0.0, "time", 1000.0, 0, 4, 0.0)
	assert_eq(r["rows"][0][1], "0 m")


func test_track_record_replaces_best() -> void:
	var r := _track("finish", 1000, 1100, 28.0, 10.0, 0.0)   # 1000 + 300 > 1100
	assert_true(r["record"])
	assert_eq(r["best"], 1300)
	assert_eq(r["rows"][r["rows"].size() - 1], ["Rekord", "1300"])
