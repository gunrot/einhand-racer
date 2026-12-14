extends GutTest
## Schadensmodell: Unfälle geben Schaden nach Wucht, bei 100 % Totalschaden; Schwierigkeit skaliert den Schaden.

const Collisions := preload("res://collisions.gd")
const Difficulty := preload("res://difficulty.gd")
const PlayerCar := preload("res://player_car.gd")


func test_damage_values_are_graded_by_severity() -> void:
	assert_lt(Collisions.DMG_BARRIER, Collisions.DMG_HUNTER, "Absperrung harmloser als Jäger")
	assert_lt(Collisions.DMG_HUNTER, Collisions.DMG_CRASH, "Jäger harmloser als frontal")
	assert_gte(int(ceil(1.0 / Collisions.DMG_BARRIER)), 6, "eine Baustelle allein zerstört das Auto nicht sofort")


func test_difficulty_scales_damage() -> void:
	Difficulty.ensure()
	var old := Difficulty.level
	var vals: Array = []
	for l in 3:
		Difficulty.level = l
		vals.append(Difficulty.f("damage"))
	Difficulty.level = old
	assert_lt(vals[0], vals[1])
	assert_lt(vals[1], vals[2])


func test_damaged_car_smokes_and_sags() -> void:
	var holder := Node3D.new()
	add_child_autofree(holder)
	var car := PlayerCar.new()
	car.build(holder)
	car.update_damage(0.0, 50.0)
	assert_false(car._smoke.emitting, "heil: kein Rauch")
	car.update_damage(0.6, 50.0)
	assert_true(car._smoke.emitting, "ab 40 %: Rauch")
	assert_false(car._sparks.emitting)
	car.update_damage(0.9, 50.0)
	assert_true(car._sparks.emitting, "ab 75 %: Funken")
	var part: Node3D = car._body_visuals[0]
	assert_lt(part.scale.y, (car._rest[part][1] as Vector3).y, "Karosserie sackt ein")
	car.update_damage(0.0, 50.0)
	assert_almost_eq(part.scale.y, (car._rest[part][1] as Vector3).y, 0.0001, "repariert: wieder gerade")
