extends GutTest
## Tests für tracks.gd: Abschnitte, Kurven/Höhen, Checkpoints, Zeitformat.

const Tracks := preload("res://tracks.gd")

var sections: Array
var starts: PackedFloat32Array


func before_each() -> void:
	# [Länge, Kurve, Höhe, Verkehr]
	sections = [[100, 0.0, 0.0, 1.0], [200, 1.0, 10.0, 2.0], [100, -1.0, 4.0, 3.0]]
	starts = Tracks.starts_of(sections)


func test_starts_are_cumulative_and_end_with_total_length() -> void:
	assert_eq(starts, PackedFloat32Array([0.0, 100.0, 300.0, 400.0]))


func test_curve_is_zero_at_and_before_start() -> void:
	assert_eq(Tracks.curve_val(sections, starts, 0.0), 0.0)
	assert_eq(Tracks.curve_val(sections, starts, -50.0), 0.0)


func test_curve_inside_a_section_is_its_value() -> void:
	assert_eq(Tracks.curve_val(sections, starts, 200.0), 1.0)


func test_curve_blends_smoothly_at_section_borders() -> void:
	var mid := Tracks.curve_val(sections, starts, 100.0)
	assert_almost_eq(mid, 0.5, 0.001, "Mitte des Übergangs 0 → 1")
	var before := Tracks.curve_val(sections, starts, 100.0 - Tracks.BLEND + 1.0)
	var after := Tracks.curve_val(sections, starts, 100.0 + Tracks.BLEND - 1.0)
	assert_true(before < mid and mid < after)


func test_curve_is_straight_behind_the_finish() -> void:
	assert_eq(Tracks.curve_val(sections, starts, 500.0), 0.0)


func test_height_starts_flat_and_reaches_section_target() -> void:
	assert_eq(Tracks.height_val(sections, starts, 0.0), 0.0)
	assert_almost_eq(Tracks.height_val(sections, starts, 299.99), 10.0, 0.01)


func test_height_is_continuous_at_section_borders() -> void:
	var a := Tracks.height_val(sections, starts, 100.0 - 0.001)
	var b := Tracks.height_val(sections, starts, 100.0 + 0.001)
	assert_almost_eq(a, b, 0.01)


func test_height_stays_at_last_value_after_finish() -> void:
	assert_eq(Tracks.height_val(sections, starts, 999.0), 4.0)


func test_traffic_density_per_section() -> void:
	assert_eq(Tracks.traffic_at(sections, starts, 50.0), 1.0)
	assert_eq(Tracks.traffic_at(sections, starts, 150.0), 2.0)
	assert_eq(Tracks.traffic_at(sections, starts, 350.0), 3.0)
	assert_eq(Tracks.traffic_at(sections, starts, -5.0), 1.0)
	assert_eq(Tracks.traffic_at(sections, starts, 9999.0), 3.0)


func test_checkpoints_exclude_the_finish_zone() -> void:
	var cps := Tracks.checkpoints({"cp_every": 1000.0}, 4500.0)
	assert_eq(cps, PackedFloat32Array([1000.0, 2000.0, 3000.0, 4000.0]))
	assert_eq(Tracks.checkpoints({"cp_every": 1000.0}, 4100.0), PackedFloat32Array([1000.0, 2000.0, 3000.0]))


func test_format_time() -> void:
	assert_eq(Tracks.format_time(0.0), "0:00.0")
	assert_eq(Tracks.format_time(75.5), "1:15.5")
	assert_eq(Tracks.format_time(9.04), "0:09.0")


func test_all_tracks_are_well_formed() -> void:
	assert_gt(Tracks.LIST.size(), 0)
	for tr in Tracks.LIST:
		var st := Tracks.starts_of(tr["sections"])
		assert_gt(st[st.size() - 1], 0.0, tr["id"])
		assert_true(tr["gold"] < tr["silver"], "%s: Gold schneller als Silber" % tr["id"])
		for sec in tr["sections"]:
			assert_eq(sec.size(), 4, "%s: Abschnitt [Länge, Kurve, Höhe, Verkehr]" % tr["id"])
			assert_gt(float(sec[0]), 0.0)


func test_alpine_track_exists_and_uses_the_alps() -> void:
	var found := false
	for tr in Tracks.LIST:
		if tr["id"] == "alpenpass":
			found = true
			assert_eq(int(tr["biome"]), 4, "Alpen-Umgebung")
			var st := Tracks.starts_of(tr["sections"])
			assert_almost_eq(st[st.size() - 1], 7000.0, 0.01)
			assert_almost_eq(Tracks.height_val(tr["sections"], st, 9999.0), 0.0, 0.01, "endet auf Starthöhe")
	assert_true(found)


func test_track_ids_are_unique() -> void:
	var seen := {}
	for tr in Tracks.LIST:
		assert_false(seen.has(tr["id"]), tr["id"])
		seen[tr["id"]] = true


func test_checkpoint_bonus_decreases_but_has_a_floor() -> void:
	assert_almost_eq(Tracks.checkpoint_bonus(15.0, 1.0, 1), 15.0, 0.0001)
	assert_almost_eq(Tracks.checkpoint_bonus(15.0, 1.0, 2), 15.0 * 0.97, 0.0001)
	assert_almost_eq(Tracks.checkpoint_bonus(15.0, 1.0, 100), 7.5, 0.0001)   # nie unter der Hälfte
	assert_almost_eq(Tracks.checkpoint_bonus(15.0, 2.0, 1), 30.0, 0.0001)   # Zeitfaktor aus den Einstellungen


func test_difficulty_runs_from_d0_to_d1() -> void:
	var tr := {"d0": 0.25, "d1": 0.75}
	assert_almost_eq(Tracks.difficulty(tr, 0.0, 1000.0), 0.25, 0.0001)
	assert_almost_eq(Tracks.difficulty(tr, 500.0, 1000.0), 0.5, 0.0001)
	assert_almost_eq(Tracks.difficulty(tr, 1000.0, 1000.0), 0.75, 0.0001)
	assert_almost_eq(Tracks.difficulty(tr, 5000.0, 1000.0), 0.75, 0.0001)   # hinter dem Ziel bleibt es dabei


func test_alpine_track_has_short_alternating_s_curves() -> void:
	for tr in Tracks.LIST:
		if tr["id"] != "alpenpass":
			continue
		var flips := 0
		var last := 0.0
		for sec in tr["sections"]:
			assert_lte(float(sec[0]), 400.0, "kurze Abschnitte: Kurven wechseln oft")
			var c := float(sec[1])
			if c != 0.0:
				if last != 0.0 and signf(c) != signf(last):
					flips += 1
				last = c
		assert_gte(flips, 12, "viele Richtungswechsel (S-Kurven)")


func test_crests_stay_on_the_track_and_away_from_events() -> void:
	for tr in Tracks.LIST:
		var total: float = Tracks.starts_of(tr["sections"])[tr["sections"].size()]
		for c in tr.get("crests", []):
			var a := float(c[0])
			var b := a + float(c[1])
			assert_gt(a, 400.0, "%s: Start bleibt flach" % tr["id"])
			assert_lt(b, total - 100.0, "%s: Kuppe vor dem Ziel" % tr["id"])
			assert_lte(absf(float(c[2])), 10.0)
			for e in tr.get("events", []):
				var ea := float(e[0]) - 60.0
				var eb := float(e[0]) + (float(e[2]) if e.size() > 2 else 0.0) + 60.0
				assert_true(b < ea or a > eb, "%s: Kuppe bei %d trifft Ereignis bei %d" % [tr["id"], int(a), int(e[0])])


func test_tracks_have_tight_curves_and_real_height_changes() -> void:
	for tr in Tracks.LIST:
		var sharp := 0
		var lo := 0.0
		var hi := 0.0
		for sec in tr["sections"]:
			if absf(float(sec[1])) * (1.8 if int(tr["biome"]) == 4 else 1.0) >= 1.4:   # Alpen: Kurven 1,8-fach
				sharp += 1
			lo = minf(lo, float(sec[2]))
			hi = maxf(hi, float(sec[2]))
		if float(tr["d1"]) >= 0.8:   # leichte Strecken dürfen sanft bleiben
			assert_gte(sharp, 2, "%s: enge Kurven" % tr["id"])
		assert_gte(hi - lo, 8.0, "%s: Höhenunterschied" % tr["id"])
