extends GutTest
const Gates := preload("res://gates.gd")

class Course:
	extends RefCounted
	func bend_at(d: float) -> float: return d * 0.1
	func rise_at(d: float) -> float: return d * 0.03
	func grade_at(_d: float) -> float: return 0.03
	func slope_at(_d: float) -> float: return 0.1

class Host:
	extends Node3D
	var cur_speed := 105.0
	var distance := 0.0
	var course := Course.new()

class Probe:
	extends Gates
	var checkpoints := 0
	var finishes := 0
	func _checkpoint() -> void: checkpoints += 1
	func _finish() -> void: finishes += 1

func test_high_speed_hint_precedes_geometry_and_selects_the_next_gate() -> void:
	var host := Host.new()
	add_child_autofree(host)
	var gates := Gates.new(host)
	gates.list = [
		{"s": 300.0, "kind": "cp", "done": false, "caption": "ZEIT +15s"},
		{"s": 420.0, "kind": "finish", "done": false, "caption": "ZIEL"}]
	var hint := gates.upcoming_hint()
	assert_eq(hint["text"], "ZEIT +15s")
	assert_gte(hint["distance"] / host.cur_speed, 2.8, "notice is readable before the gate appears at 245m")
	host.cur_speed = 50
	assert_true(gates.upcoming_hint().is_empty())
	host.cur_speed = 150
	gates.list[0]["done"] = true
	assert_eq(gates.upcoming_hint()["text"], "ZIEL")
	host.distance = 425
	assert_true(gates.upcoming_hint().is_empty(), "passed gates do not linger")

func test_fast_crossing_triggers_each_gate_once_and_follows_the_road() -> void:
	var host := Host.new()
	add_child_autofree(host)
	var gates := Probe.new(host)
	for point in [[100.0, "cp"], [130.0, "finish"]]:
		var node := Node3D.new()
		host.add_child(node)
		gates.list.append({"s": point[0], "kind": point[1], "done": false, "node": node})
	gates.update()
	var gate: Node3D = gates.list[0]["node"]
	assert_eq(gate.position, Vector3(10, 3, -100))
	assert_almost_eq(gate.rotation.x, atan(0.03), 0.0001)
	assert_almost_eq(gate.rotation.y, -atan(0.1), 0.0001)
	host.distance = 140
	gates.update()
	gates.update()
	assert_false(gate.visible, "gate left behind is culled")
	assert_eq(gates.checkpoints, 1)
	assert_eq(gates.finishes, 1)
