extends GutTest
## Tests für die Goodie-Auswahl (goodies.gd): Gewichte und deterministische Wahl.

const Goodies := preload("res://goodies.gd")
const T := Goodies.GoodieType


func _types(table: Array) -> Array:
	return table.map(func(e): return e[0])


func test_repair_only_when_health_missing() -> void:
	assert_has(_types(Goodies.weights(false, false)), T.REPAIR)
	assert_does_not_have(_types(Goodies.weights(false, true)), T.REPAIR)


func test_time_goodie_only_on_tracks() -> void:
	assert_does_not_have(_types(Goodies.weights(false, false)), T.TIME)
	assert_has(_types(Goodies.weights(true, false)), T.TIME)


func test_roll_zero_gives_first_entry() -> void:
	assert_eq(Goodies.choose(0.0, false, false), T.TURBO)


func test_roll_near_one_gives_last_entry() -> void:
	assert_eq(Goodies.choose(0.9999, false, false), T.GHOST)
	assert_eq(Goodies.choose(0.9999, true, false), T.TIME)


func test_choose_never_returns_repair_with_full_health() -> void:
	for i in 200:
		assert_ne(Goodies.choose(float(i) / 200.0, true, true), T.REPAIR)


func test_every_entry_is_reachable() -> void:
	var seen := {}
	for i in 1000:
		seen[Goodies.choose(float(i) / 1000.0, true, false)] = true
	assert_eq(seen.size(), Goodies.weights(true, false).size())


func test_frequency_follows_weights() -> void:
	var table := Goodies.weights(false, false)
	var total := 0.0
	for e in table:
		total += e[1]
	var n := 10000
	var counts := {}
	for i in n:
		var t := Goodies.choose((float(i) + 0.5) / float(n), false, false)
		counts[t] = counts.get(t, 0) + 1
	for e in table:
		assert_almost_eq(float(counts[e[0]]) / n, e[1] / total, 0.002, "Art %d" % e[0])
