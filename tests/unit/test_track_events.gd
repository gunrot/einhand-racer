extends GutTest
## Tests der Strecken-Ereignisse (track_events.gd) und ihrer Festlegung in tracks.gd.

const TrackEvents := preload("res://track_events.gd")
const Tracks := preload("res://tracks.gd")

const KINDS := ["jump", "works", "jam", "pads", "oncoming"]


func test_endless_events_are_spaced_mixed_and_reproducible() -> void:
	var a := TrackEvents.endless_events(42, 30)
	assert_eq(a, TrackEvents.endless_events(42, 30), "gleicher Startwert: gleiche Abfolge")
	assert_gt(float(a[0][0]), 500.0, "die ersten Meter bleiben frei")
	for i in range(1, a.size()):
		assert_ne(a[i][1], a[i - 1][1], "keine zwei gleichen Ereignisse hintereinander")
		assert_gt(float(a[i][0]), float(a[i - 1][0]) + float(a[i - 1][2]) + 400.0, "genug Luft dazwischen")
	var seen := {}
	for e in a:
		seen[e[1]] = true
	assert_eq(seen.size(), KINDS.size(), "alle Arten kommen vor")


func test_every_track_has_valid_non_overlapping_events_before_the_finish() -> void:
	for t in Tracks.LIST:
		var evs: Array = t.get("events", [])
		assert_gt(evs.size(), 3, "%s hat eigene Ereignisse" % t["id"])
		var total: float = Tracks.starts_of(t["sections"])[t["sections"].size()]
		var end := 0.0
		for e in evs:
			assert_true(KINDS.has(e[1]), "%s: bekannte Art %s" % [t["id"], e[1]])
			assert_gt(float(e[0]), end + 200.0, "%s: Ereignisse überlappen nicht" % t["id"])
			end = float(e[0]) + (float(e[2]) if e.size() > 2 else 0.0)
		assert_lt(end, total - 200.0, "%s: letztes Ereignis vor dem Ziel" % t["id"])


func test_barrier_and_pad_models_build() -> void:
	var b := TrackEvents.barrier_node()
	var p := TrackEvents.pad_node()
	assert_gt(b.get_child_count(), 8)
	assert_gt(p.get_child_count(), 3)
	b.free()
	p.free()
