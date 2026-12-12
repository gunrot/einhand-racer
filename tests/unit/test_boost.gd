extends GutTest
## Tests der Boost-Leiste (boost.gd).

const Boost := preload("res://boost.gd")


func test_fills_and_ignites_when_full() -> void:
	var b := Boost.new()
	for i in 5:
		assert_false(b.add(0.18), "noch nicht voll")
	assert_true(b.add(0.18), "sechstes Knapp-Vorbei füllt die Leiste")
	assert_eq(b.meter, 0.0, "nach dem Zünden leer")
	assert_eq(b.chain, 1)


func test_chain_grows_while_boosting_and_ends_after() -> void:
	var b := Boost.new()
	b.add(1.0)
	b.update(0.1, 0.0, true)
	assert_true(b.add(1.0))
	assert_eq(b.chain, 2, "während des Boosts wieder voll: Kette")
	b.update(0.1, 0.0, false)
	assert_eq(b.chain, 0, "Boost vorbei: Kette endet")


func test_trickles_only_at_high_speed() -> void:
	var b := Boost.new()
	b.update(1.0, 0.5, false)
	assert_eq(b.meter, 0.0, "langsam: nichts")
	b.update(1.0, 1.0, false)
	assert_almost_eq(b.meter, Boost.TRICKLE, 0.0001)
