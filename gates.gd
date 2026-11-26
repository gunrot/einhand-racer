extends RefCounted
## Checkpoint- und Zielbögen entlang der Strecke.
## `host` ist der Main-Node (untypisiert: Spielzustand wird dynamisch gelesen).

const Cfg := preload("res://cfg.gd")
const Gfx := preload("res://gfx.gd")
const Tracks := preload("res://tracks.gd")

var host
var list: Array = []   # {s, kind, node, done}


func _init(h) -> void:
	host = h


## Checkpoint- und Zielbögen entlang der Strecke aufstellen.
func build() -> void:
	list.clear()
	host.cp_marks = PackedFloat32Array()
	if host.trk.is_empty():
		return
	var cps := Tracks.checkpoints(host.trk, host.trk_len)
	for i in cps.size():
		var n: Node3D = Gfx.build_gate(false, host.ROAD_HALF, "CHECKPOINT %d" % (i + 1))
		n.visible = false
		host.add_child(n)
		list.append({"s": cps[i], "kind": "cp", "node": n, "done": false})
		host.cp_marks.append(cps[i] / host.trk_len)
	var fin: Node3D = Gfx.build_gate(true, host.ROAD_HALF, "ZIEL")
	fin.visible = false
	host.add_child(fin)
	list.append({"s": host.trk_len, "kind": "finish", "node": fin, "done": false})


## Bögen mit der Straße mitbewegen; Checkpoint und Ziel lösen beim Durchfahren aus.
func update() -> void:
	for g in list:
		var d: float = float(g["s"]) - host.distance
		var n: Node3D = g["node"]
		n.visible = d < 245.0 and d > -30.0
		if n.visible:
			n.position = Vector3(host.course.bend_at(d), host.course.rise_at(d), -d)
			n.rotation = Vector3(atan(host.course.grade_at(d)), -atan(host.course.slope_at(d)), 0.0)
		if not g["done"] and d <= 0.0:
			g["done"] = true
			if g["kind"] == "cp":
				_checkpoint()
			else:
				_finish()


func _checkpoint() -> void:
	host.cp_done += 1
	var b: float = Tracks.checkpoint_bonus(float(host.trk["cp_bonus"]), Cfg.f("time_factor"), host.cp_done)
	host.time_left += b
	host.time_pop = 2.0
	host.time_pop_val = b
	host.level = host.cp_done + 1
	host.award(100 * host.cp_done)
	host.show_banner("CHECKPOINT %d   +%d s" % [host.cp_done, int(round(b))])
	host.audio.play_sfx("salto", -2.0)
	host.audio.play_sfx("repair", -4.0, 1.4)


func _finish() -> void:
	host.finishing = true
	host.finish_t = 0.0
	host.show_banner("ZIEL!")
	host.audio.play_sfx("salto", 0.0)
	var cols := [Color(3.0, 1.0, 0.4, 1.0), Color(0.6, 2.0, 3.0, 1.0), Color(3.0, 3.0, 0.6, 1.0), Color(2.5, 0.6, 2.5, 1.0)]
	for k in 7:   # Feuerwerk über dem Ziel
		var p := Vector3(host.course.bend_at(45.0) + host.rng.randf_range(-14.0, 14.0), host.rng.randf_range(7.0, 15.0) + host.course.rise_at(45.0), -host.rng.randf_range(35.0, 70.0))
		var c: Color = cols[k % 4]
		host.fx.make_burst(p, 90, 1.7, Vector2(6.0, 16.0), 180.0, Vector3(0, -6.0, 0), Vector2(0.3, 0.7), c, Color(c.r, c.g, c.b, 0.0), true, true)
