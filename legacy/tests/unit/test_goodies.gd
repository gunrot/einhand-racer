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


func test_goodie_copies_share_their_meshes_but_are_separate_nodes() -> void:
	const GfxM := preload("res://gfx.gd")
	for t in 11:
		var a: Node3D = GfxM.build_goodie(t)
		var c: Node3D = GfxM.build_goodie(t)
		assert_ne(a, c, "Art %d: zwei eigene Knoten" % t)
		assert_eq(a.get_child_count(), c.get_child_count(), "Art %d: gleicher Aufbau" % t)
		for i in a.get_child_count():
			var ma := a.get_child(i) as MeshInstance3D
			var mc := c.get_child(i) as MeshInstance3D
			if ma != null and mc != null:
				assert_same(ma.mesh, mc.mesh, "Art %d: Mesh wird geteilt (kein Neubau)" % t)
		a.position = Vector3(5, 0, 0)
		assert_eq(c.position, Vector3.ZERO, "Art %d: Bewegen betrifft nur die Kopie" % t)
		a.free()
		c.free()


func test_ramp_copies_are_separate_nodes_with_the_same_shape() -> void:
	const GfxM := preload("res://gfx.gd")
	var a: Node3D = GfxM.build_ramp(2.3, 6.0, 1.6)
	var c: Node3D = GfxM.build_ramp(2.3, 6.0, 1.6)
	assert_ne(a, c)
	assert_eq(a.get_child_count(), c.get_child_count())
	a.position.z = -9.0
	assert_eq(c.position.z, 0.0)
	var big: Node3D = GfxM.build_ramp(2.3, 6.0, 2.4)
	assert_ne((big.get_child(0) as MeshInstance3D).mesh, (a.get_child(0) as MeshInstance3D).mesh, "andere Maße: andere Vorlage")
	a.free()
	c.free()
	big.free()
