extends GutTest
## Simulation des Verkehrs ohne Fenster und Spieler: echter Spawner + echtes Traffic-Modul laufen
## mit einem Schein-Host (Spieler steht neben der Straße, fährt konstant). Gemessen wird pro Stufe
## die Zahl der Autos und der Überholmanöver, und ob sich Autos dabei überlappen.

const Traffic := preload("res://traffic.gd")
const Spawner := preload("res://spawner.gd")
const Cfg := preload("res://cfg.gd")
const Difficulty := preload("res://difficulty.gd")
const Rules := preload("res://traffic_rules.gd")

const DT := 1.0 / 30.0
const SECONDS := 60.0
const REPORT := "res://tests/_sim_report.txt"


class FakeCourse:
	extends RefCounted
	func rise_at(_d): return 0.0
	func bend_at(_d): return 0.0
	func grade_at(_d): return 0.0
	func slope_at(_d): return 0.0


class FakeRamps:
	extends RefCounted
	func height_at(_x, _z): return 0.0
	func spawn(_x, _z): pass


class FakeFlight:
	extends RefCounted
	var height := 0.0
	var airborne := false


class Stub:
	extends RefCounted
	func spawn(): pass
	func play_sfx(_a, _b = 0.0, _c = 1.0): pass


class FakeEvents:
	func lane_blocked(_x): return false
	func jam_ahead(): return false
	func quiet_ahead(): return false
	func zone_at(_s): return ""


class FakeHost:
	extends Node3D
	const ROAD_HALF := 7.5
	const CAR_W := 2.6
	const CAR_L := 5.2
	const SPAWN_Z := -200.0
	const LANES := [-5.0, 0.0, 5.0]
	const BASE_SPEED := 60.0
	const LEVEL_LEN := 2500.0
	var rng := RandomNumberGenerator.new()
	var cur_speed := 50.0
	var distance := 0.0
	var level := 1
	var finishing := false
	var trk := {}
	var trk_len := 0.0
	var trk_starts := []
	var enemy_colors: Array[Color] = [Color.RED]
	var player := Node3D.new()
	var course := FakeCourse.new()
	var ramps := FakeRamps.new()
	var flight := FakeFlight.new()
	var goodies := Stub.new()
	var audio := Stub.new()
	var events := FakeEvents.new()
	var traffic
	func award(_p, _t): pass
	func add_boost(_a): pass


## Läuft eine Simulation und liefert {avg, max, overtakes, overlaps, cars_seen}.
func _simulate(level: int, seed_value: int, overtaking := true) -> Dictionary:
	Cfg.f("traffic_level")   # Einstellungen laden, bevor sie überschrieben werden
	var saved: Dictionary = Cfg.values["game"].duplicate()
	Cfg.values["game"] = Cfg.defaults("game")
	Cfg.values["game"]["traffic_level"] = float(level)
	var host := FakeHost.new()
	add_child_autofree(host)
	host.player.position = Vector3(100.0, 0.0, 0.0)   # neben der Straße: stört nicht
	host.add_child(host.player)
	host.rng.seed = seed_value
	var traffic := Traffic.new(host)
	traffic.overtaking = overtaking
	traffic.headless = true
	host.traffic = traffic
	var spawner := Spawner.new(host)
	var sum := 0.0
	var ticks := 0
	var peak := 0
	var overtakes := 0
	var overlap_ticks := 0
	var was_passing := {}
	var seen := {}
	var t := 0.0
	while t < SECONDS:
		spawner.hunter_t = 1e9   # keine Jäger: es geht um normalen Verkehr
		spawner.update(DT)
		traffic.update(DT)
		host.distance += host.cur_speed * DT
		var count := 0
		var cars: Array = traffic.list
		for i in cars.size():
			var a = cars[i]
			if a.hunter or a.flung:
				continue
			count += 1
			seen[a.get_instance_id()] = true
			var was: bool = was_passing.get(a.get_instance_id(), false)
			if a.passing and not was:
				overtakes += 1
			was_passing[a.get_instance_id()] = a.passing
			for j in range(i + 1, cars.size()):
				var b = cars[j]
				if b.hunter or b.flung:
					continue
				if absf(a.x - b.x) < host.CAR_W - 0.2 and absf(a.z - b.z) < host.CAR_L - 0.4:
					overlap_ticks += 1
		sum += count
		peak = maxi(peak, count)
		ticks += 1
		t += DT
	Cfg.values["game"] = saved
	return {"avg": sum / float(ticks), "max": peak, "overtakes": overtakes, "overlaps": overlap_ticks, "cars": seen.size()}


func _report(level: int) -> void:
	var r := {"avg": 0.0, "max": 0, "overtakes": 0, "overlaps": 0, "cars": 0}
	var base_overlaps := 0
	for s in 2:
		base_overlaps += _simulate(level, 1000 + s, false)["overlaps"]
		var one := _simulate(level, 1000 + s)
		r["avg"] += one["avg"] / 2.0
		r["max"] = maxi(r["max"], one["max"])
		r["overtakes"] += one["overtakes"]
		r["overlaps"] += one["overlaps"]
		r["cars"] += one["cars"]
	var line := "Stufe %d: im Schnitt %.1f Autos, max %d (Limit %d), %d Autos gesehen, %d Überholmanöver, Überlappungs-Ticks: %d mit Überholen, %d ohne\n" % [level, r["avg"], r["max"], Rules.max_cars(level), r["cars"], r["overtakes"], r["overlaps"], base_overlaps]
	var fa := FileAccess.open(REPORT, FileAccess.READ_WRITE if FileAccess.file_exists(REPORT) else FileAccess.WRITE)
	if fa:
		fa.seek_end()
		fa.store_string(line)
	assert_true(r["max"] <= Rules.max_cars(level) + int(Difficulty.f("cars")), "Limit eingehalten")
	assert_eq(r["overlaps"], 0, "Stufe %d: Autos dürfen sich nicht überlappen" % level)


func test_level_1() -> void: _report(1)
func test_level_2() -> void: _report(2)
func test_level_3() -> void: _report(3)
func test_level_4() -> void: _report(4)
func test_level_5() -> void: _report(5)


## Schwierigkeit "Schwer" auf der normalen Dichtestufe: mehr Autos, trotzdem keine Überlappungen.
func test_hard_difficulty_on_default_density() -> void:
	Difficulty.ensure()
	var old := Difficulty.level
	Difficulty.level = 2
	_report(3)
	Difficulty.level = old
