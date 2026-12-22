extends RefCounted
## Checkpoint- und Zielbögen entlang der Strecke.
## `host` ist der Main-Node (untypisiert: Spielzustand wird dynamisch gelesen).

const Cfg := preload("res://cfg.gd")
const Gfx := preload("res://gfx.gd")
const Tracks := preload("res://tracks.gd")
const Difficulty := preload("res://difficulty.gd")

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
		var seconds := Tracks.checkpoint_bonus(float(host.trk["cp_bonus"]), Cfg.f("time_factor") * Difficulty.f("time"), i + 1)
		var caption := "ZEIT +%ds" % roundi(seconds)
		var n: Node3D = Gfx.build_gate(false, host.ROAD_HALF, caption)
		n.visible = false
		host.add_child(n)
		list.append({"s": cps[i], "kind": "cp", "node": n, "done": false, "caption": caption})
		host.cp_marks.append(cps[i] / host.trk_len)
	var fin: Node3D = Gfx.build_gate(true, host.ROAD_HALF, "ZIEL")
	fin.visible = false
	host.add_child(fin)
	list.append({"s": host.trk_len, "kind": "finish", "node": fin, "done": false, "caption": "ZIEL"})

## Give fast approaches roughly three seconds of notice in the existing HUD strip.
func upcoming_hint() -> Dictionary:
	var reach := clampf(host.cur_speed * 3.0, 245.0, 450.0)
	var nearest := INF
	var hint := {}
	for gate in list:
		var d: float = float(gate["s"]) - host.distance
		if gate["done"] or d < 0 or d > reach or d >= nearest: continue
		nearest = d
		var finish: bool = gate["kind"] == "finish"
		hint = {"text": gate.get("caption", "ZIEL" if finish else "ZEIT"), "distance": d, "finish": finish}
	return hint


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
	var b: float = Tracks.checkpoint_bonus(float(host.trk["cp_bonus"]), Cfg.f("time_factor") * Difficulty.f("time"), host.cp_done)
	host.time_left += b
	host.time_pop = 2.0
	host.time_pop_val = b
	host.level = host.cp_done + 1
	host.award(100 * host.cp_done)
	host.show_banner("CHECKPOINT %d   +%d s" % [host.cp_done, int(round(b))])
	host.audio.play_sfx("salto", -2.0)
	host.audio.play_sfx("repair", -4.0, 1.4)
	host.fx.checkpoint(Vector3(host.course.bend_at(0.0), host.course.rise_at(0.0), 0), host.ROAD_HALF)


func _finish() -> void:
	host.finishing = true
	host.finish_t = 0.0
	host.show_banner("ZIEL!")
	host.audio.play_sfx("salto", 0.0)
	var cols := [Color("f2ce78"), Color("4edbc2")]
	for k in 4:   # restrained finish celebration above the verges
		var side := -1.0 if k % 2 == 0 else 1.0
		var d: float = host.rng.randf_range(35.0, 65.0)
		var p := Vector3(host.course.bend_at(d) + side * (host.ROAD_HALF + 6.0), host.rng.randf_range(9.0, 13.0) + host.course.rise_at(d), -d)
		var c: Color = cols[k % 2]
		host.fx.make_burst(p, 28, 0.9, Vector2(2.0, 5.0), 70.0, Vector3(0, -3.0, 0), Vector2(0.3, 0.6), c, Color(c, 0), true, true)
