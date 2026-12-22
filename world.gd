extends RefCounted
## StraÃŸe und Umgebung: StraÃŸenstÃ¼cke, Bewuchs und HÃ¤user je Umgebung (Wald, WÃ¼ste, Schnee, Stadt, Alpen),
## Schilder mit SprÃ¼chen und das Mitlaufen aller Teile beim Fahren.
## Aus main.gd herausgelÃ¶st. `host` ist der Main-Node (liefert Kurven/HÃ¶hen, distance, add_child, make_box).

const Gfx := preload("res://gfx.gd")
const Cfg := preload("res://cfg.gd")
const Course := preload("res://course.gd")
const Geometry := preload("res://gfx/geometry.gd")
const Materials := preload("res://gfx/materials.gd")
const RoadVisuals := preload("res://gfx/road.gd")
const Constants := preload("res://gfx/constants.gd")
const Village := preload("res://gfx/village.gd")
const Town := preload("res://gfx/town.gd")
const Coast := preload("res://gfx/coast.gd")
const Autumn := preload("res://gfx/autumn.gd")
const FOLIAGE_BATCH_DEPTH := 16.0

var host   # Main-Node (untypisiert: Zustand wird dynamisch gelesen)
var rng: RandomNumberGenerator
var ROAD_HALF: float
var SEG_LEN: float
var SEG_COUNT: int

var segments: Array[Node3D] = []
var grass: Array[Node3D] = []
var scenery: Array[Node3D] = []
var foliage_batches: Array[Dictionary] = []
var sign_spots: Array[Vector2] = []
var sign_pool: Array[Node3D] = []
var piers := {}   # StraÃŸenstÃ¼ck-Nummer -> BrÃ¼ckenpfeiler
var lakes := {}   # One continuous lake surface, independent of the recycled road grid.
var lake_shore: MeshInstance3D
var lake_shore_zone := INF
var tunnel_fill: OmniLight3D


func _init(h) -> void:
	host = h
	rng = h.rng
	ROAD_HALF = h.ROAD_HALF
	SEG_LEN = h.SEG_LEN
	SEG_COUNT = h.SEG_COUNT


func build_road() -> void:
	if Gfx.biome == 4:
		tunnel_fill = OmniLight3D.new()
		tunnel_fill.name = "TunnelFill"
		tunnel_fill.light_color = Color("d7e4e1")
		tunnel_fill.light_energy = 1.8
		tunnel_fill.omni_range = 22.0
		tunnel_fill.shadow_enabled = false
		tunnel_fill.visible = false
		host.add_child(tunnel_fill)
	# Tiefe GrundflÃ¤che, damit man in Senken nicht ins Leere schaut.
	var base_col: Color = (Color(0.40, 0.46, 0.60) if Gfx.night else Color(0.85, 0.88, 0.93)) if Gfx.biome == 2 else ((Color(0.06, 0.07, 0.12) if Gfx.night else Color(0.40, 0.41, 0.44)) if Gfx.biome == 3 else ((Color(0.05, 0.08, 0.10) if Gfx.night else Color(0.25, 0.38, 0.14)) if Gfx.biome == 4 else (Color(0.05, 0.08, 0.12) if Gfx.night else (Color(0.62, 0.48, 0.30) if Gfx.biome == 1 else Color(0.15, 0.21, 0.11)))))
	if Gfx.biome == Gfx.BIOME_VILLAGE:
		base_col = Color(0.05, 0.08, 0.10) if Gfx.night else Color(0.24, 0.36, 0.14)
	elif Gfx.biome == Gfx.BIOME_TOWN:
		base_col = Color(0.07, 0.07, 0.10) if Gfx.night else Color(0.46, 0.43, 0.39)
	elif Gfx.biome == Gfx.BIOME_COAST:
		base_col = Color(0.03, 0.06, 0.10) if Gfx.night else Color(0.10, 0.28, 0.40)
	elif Gfx.biome == Gfx.BIOME_AUTUMN:
		base_col = Color(0.05, 0.07, 0.09) if Gfx.night else Color(0.30, 0.28, 0.14)
	if Gfx.rain:   # nass: dunkler, wie die BodenstÃ¼cke davor (Gfx.ground_mat), sonst leuchtet der Horizont
		base_col = Color(base_col.r * 0.70, base_col.g * 0.70, base_col.b * 0.72)
	if Gfx.tod == Gfx.TOD_EVENING and not Gfx.rain:   # tiefe Sonne fÃ¤rbt den Boden wÃ¤rmer und dunkler
		base_col = Color(base_col.r * 0.85, base_col.g * 0.72, base_col.b * 0.66)
	var base = host.make_box(Vector3(4000.0 if Gfx.sky3d else 900.0, 0.1, 4000.0 if Gfx.sky3d else 900.0), base_col, Vector3(0, -40.0, -150))
	base.material_override.metallic_specular = 0.0   # kein Glanz: sonst spiegelt der Boden am Horizont den dunklen Himmel
	host.add_child(base)
	# Die StraÃŸe besteht aus StÃ¼cken, die einzeln Kurven und HÃ¼geln folgen.
	for i in SEG_COUNT:
		var z := 16.0 - i * SEG_LEN
		var gnode := Coast.ground_piece(SEG_LEN, ROAD_HALF) if Gfx.biome == Gfx.BIOME_COAST else Gfx.make_ground_piece(SEG_LEN, i)
		gnode.position = Vector3(0, 0, z)
		host.add_child(gnode)
		grass.append(gnode)

		var seg := Gfx.make_road_piece(SEG_LEN, ROAD_HALF, i)
		seg.position = Vector3(0, 0, z)
		host.add_child(seg)
		segments.append(seg)
		if Gfx.biome == 4 and i % 3 == 0:   # BrÃ¼ckenpfeiler (nur sichtbar, wenn das StÃ¼ck zur BrÃ¼cke gehÃ¶rt)
			var pier := Gfx.make_pier()
			host.add_child(pier)
			piers[i] = pier
		if Gfx.biome == 4 and i == 0:
			# One continuous surface: a 3-piece water grid cannot wrap with 32 road pieces.
			var lake := Gfx.make_lake(BRIDGE_LEN + SEG_LEN * 8.0)
			host.add_child(lake)
			lakes[i] = lake
			lake_shore = RoadVisuals.make_lake_shore(BRIDGE_LEN)
			host.add_child(lake_shore)


## Bewuchsdichte: ein Teil der Pflanzen wird weggelassen, wenn die Dichte unter 1 liegt.
func _skip_plant(kind: String) -> bool:
	var dens := Cfg.f("plant_density")
	if dens >= 0.999:
		return false
	if not (kind in ["pine", "leaf", "birch", "spine", "bush", "fern"]):
		return false
	return rng.randf() > dens


func _build_desert_scenery() -> void:
	# WÃ¼ste: lockere Gruppen aus Kakteen, DornbÃ¼schen und roten Felsen, weit hinten Tafelberge.
	for side in [-1.0, 1.0]:
		var sd: float = side
		var z := -rng.randf_range(2.0, 10.0)
		while z > -190.0:
			var roll := rng.randf()
			var kinds: Array = []
			var count := 0
			var radius := 6.0
			if roll < 0.38:
				kinds = ["cactus", "cactus", "cactus", "drybush", "drock"]
				count = rng.randi_range(3, 6)
				radius = rng.randf_range(5.0, 9.0)
			elif roll < 0.62:
				kinds = ["drybush", "drybush", "drock", "deadtree"]
				count = rng.randi_range(4, 7)
				radius = rng.randf_range(5.0, 8.0)
			elif roll < 0.80:
				kinds = ["drock", "drock", "drybush"]
				count = rng.randi_range(2, 4)
				radius = rng.randf_range(3.0, 5.0)
			elif roll < 0.94:
				kinds = ["butte"]
				count = 1
			else:
				kinds = ["sign"]
				count = 1
			var cx: float = sd * (ROAD_HALF + rng.randf_range(8.0, 40.0))
			if kinds[0] == "butte":
				cx = sd * (ROAD_HALF + rng.randf_range(36.0, 70.0))
			elif kinds[0] == "sign":
				cx = sd * (ROAD_HALF + 8.4)
			var placed: Array[Vector2] = []
			var tries := 0
			while placed.size() < count and tries < 70:
				tries += 1
				var ang := rng.randf() * TAU
				var dist := radius * sqrt(rng.randf())
				var o := Vector2(cos(ang), sin(ang)) * dist
				if count == 1:
					o = Vector2.ZERO
				var px: float = cx + o.x
				if absf(px) < ROAD_HALF + 4.0:
					continue
				var ok := true
				for q in placed:
					if q.distance_to(o) < 2.6:
						ok = false
						break
				if not ok:
					continue
				if _near_sign(px, fposmod(z + o.y, 196.0) - 196.0):
					continue
				placed.append(o)
				var kind: String = kinds[rng.randi() % kinds.size()]
				if kind == "sign":
					continue   # Schilder werden getrennt platziert (_place_signs)
				if _skip_plant(kind):
					continue
				var item := Gfx.scenery_item(rng, kind)
				item.set_meta("bx", px)
				var pz: float = fposmod(z + o.y, 196.0) - 196.0
				item.position = Vector3(px, 0, pz)
				host.add_child(item)
				scenery.append(item)
			z -= rng.randf_range(7.0, 17.0) + radius * 0.4


## Stadt: zwei HÃ¤userzeilen (vorn niedrig, dahinter HochhÃ¤user), Laternen und StraÃŸenbÃ¤ume am Rand.
func _build_city_scenery() -> void:
	for side in [-1.0, 1.0]:
		var sd: float = side
		var z := -rng.randf_range(0.0, 8.0)
		while z > -190.0:
			var item := Gfx.scenery_item(rng, "bldg")
			var hw: float = item.get_meta("hw")
			var hd: float = item.get_meta("hd")
			var px: float = sd * (ROAD_HALF + 7.0 + hw)
			var pz: float = z - hd * 0.5
			var blocked := false
			for k in [-0.5, 0.0, 0.5]:
				if _near_sign(sd * (ROAD_HALF + 8.0), fposmod(pz + k * hd, 196.0) - 196.0):
					blocked = true
			if blocked:
				item.free()
			else:
				item.set_meta("bx", px)
				item.position = Vector3(px, 0, fposmod(pz, 196.0) - 196.0)
				host.add_child(item)
				scenery.append(item)
			z -= hd + rng.randf_range(0.5, 5.0)
		# zweite Reihe: HochhÃ¤user weiter hinten
		z = -rng.randf_range(0.0, 20.0)
		while z > -190.0:
			var tw := Gfx.scenery_item(rng, "tower" if rng.randf() < 0.6 else "bldg")
			var thw: float = tw.get_meta("hw")
			var thd: float = tw.get_meta("hd")
			var tx: float = sd * (ROAD_HALF + 41.0 + thw + rng.randf_range(0.0, 8.0))
			var tz: float = z - thd * 0.5
			tw.set_meta("bx", tx)
			tw.position = Vector3(tx, 0, fposmod(tz, 196.0) - 196.0)
			host.add_child(tw)
			scenery.append(tw)
			z -= thd + rng.randf_range(4.0, 24.0)
		# Laternen am StraÃŸenrand (Arm zeigt zur StraÃŸe), dazwischen BÃ¤ume
		z = -rng.randf_range(2.0, 12.0)
		while z > -190.0:
			var lx: float = sd * (ROAD_HALF + 2.9)
			var lz: float = fposmod(z, 196.0) - 196.0
			if not _near_sign(lx, lz):
				var lamp := Gfx.scenery_item(rng, "lamp")
				if sd > 0.0:
					lamp.scale.x = -1.0
				lamp.set_meta("bx", lx)
				lamp.position = Vector3(lx, 0, lz)
				host.add_child(lamp)
				scenery.append(lamp)
			var ttx: float = sd * (ROAD_HALF + 4.8)
			var ttz: float = fposmod(z - 13.0, 196.0) - 196.0
			if rng.randf() < 0.75 and not _near_sign(ttx, ttz):
				var tr := Gfx.scenery_item(rng, "ctree")
				tr.set_meta("bx", ttx)
				tr.position = Vector3(ttx, 0, ttz)
				host.add_child(tr)
				scenery.append(tr)
			# Gehweg-MÃ¶bel: Hydrant, Bank oder MÃ¼lleimer, selten eine Bushaltestelle
			var pr := rng.randf()
			var pkind := "bench" if pr < 0.35 else ("bin" if pr < 0.7 else "hydrant")
			var qx: float = sd * (ROAD_HALF + (2.3 if pkind == "hydrant" else 6.0))
			var qz: float = fposmod(z - 6.5, 196.0) - 196.0
			if not _near_sign(qx, qz):
				var prop := Gfx.scenery_item(rng, pkind)
				if sd > 0.0:
					prop.scale.x = -1.0
				prop.set_meta("bx", qx)
				prop.position = Vector3(qx, 0, qz)
				host.add_child(prop)
				scenery.append(prop)
			var bx2: float = sd * (ROAD_HALF + 5.4)
			var bz2: float = fposmod(z - 19.5, 196.0) - 196.0
			if rng.randf() < 0.3 and not _near_sign(bx2, bz2):
				var bs := Gfx.scenery_item(rng, "busstop")
				if sd > 0.0:
					bs.scale.x = -1.0
				bs.set_meta("bx", bx2)
				bs.position = Vector3(bx2, 0, bz2)
				host.add_child(bs)
				scenery.append(bs)
			z -= 26.0
		# parkende Autos am Bordstein (nur Kulisse, ohne Kollision)
		z = -rng.randf_range(4.0, 20.0)
		while z > -190.0:
			var cx2: float = sd * (ROAD_HALF + 0.75)
			var cz2: float = fposmod(z, 196.0) - 196.0
			if not _near_sign(cx2, cz2):
				var pcar := Gfx.scenery_item(rng, "parked")
				pcar.set_meta("bx", cx2)
				pcar.position = Vector3(cx2, 0, cz2)
				host.add_child(pcar)
				scenery.append(pcar)
			z -= rng.randf_range(24.0, 48.0)


## Alpen: Fichtengruppen, Almwiesen mit KÃ¼hen und Blumen, HÃ¼tten, FelswÃ¤nde und Findlinge.
func _build_alpine_scenery() -> void:
	for side in [-1.0, 1.0]:
		var sd: float = side
		var z := -rng.randf_range(2.0, 10.0)
		while z > -190.0:
			var roll := rng.randf()
			var kinds: Array = []
			var count := 0
			var radius := 6.0
			var cx: float = sd * (ROAD_HALF + rng.randf_range(10.0, 26.0))
			if roll < 0.34:
				kinds = ["pine", "pine", "pine", "pine", "bush", "rock"]
				count = rng.randi_range(8, 12)
				radius = rng.randf_range(6.0, 9.0)
				cx = sd * (ROAD_HALF + rng.randf_range(10.0, 34.0))   # auch weiter hinten: dort steht der Wald am Hang
			elif roll < 0.62:
				kinds = ["flower", "flower", "flower", "flower", "cow", "cow", "bush"]
				count = rng.randi_range(8, 12)
				radius = rng.randf_range(6.0, 9.0)
				cx = sd * (ROAD_HALF + rng.randf_range(8.0, 20.0))
			elif roll < 0.74:
				kinds = ["chalet"]
				count = 1
				cx = sd * (ROAD_HALF + rng.randf_range(12.0, 22.0))
			elif roll < 0.84:
				kinds = ["cliff"]
				count = rng.randi_range(1, 2)
				radius = 4.0
				cx = sd * (ROAD_HALF + rng.randf_range(17.0, 24.0))
			elif roll < 0.94:
				kinds = ["rock", "rock", "bush"]
				count = rng.randi_range(3, 5)
				radius = rng.randf_range(3.0, 5.0)
			else:
				kinds = ["sign"]
				count = 1
				cx = sd * (ROAD_HALF + 8.4)
			var placed: Array[Vector2] = []
			var tries := 0
			while placed.size() < count and tries < 70:
				tries += 1
				var ang := rng.randf() * TAU
				var dist := radius * sqrt(rng.randf())
				var o := Vector2(cos(ang), sin(ang)) * dist
				if count == 1:
					o = Vector2.ZERO
				var px: float = cx + o.x
				if absf(px) < ROAD_HALF + 4.0:
					continue
				var ok := true
				for q in placed:
					if q.distance_to(o) < 2.6:
						ok = false
						break
				if not ok:
					continue
				if _near_sign(px, fposmod(z + o.y, 196.0) - 196.0):
					continue
				placed.append(o)
				var kind: String = kinds[rng.randi() % kinds.size()]
				if kind == "sign":
					continue   # Schilder werden getrennt platziert (_place_signs)
				if _skip_plant(kind):
					continue
				var item := Gfx.scenery_item(rng, kind)
				if kind == "chalet":   # Giebelseite mit Balkon zur StraÃŸe
					item.rotation.y = (PI * 0.5 if sd < 0.0 else -PI * 0.5) + rng.randf_range(-0.2, 0.2)
				item.set_meta("bx", px)
				item.set_meta("kind", kind)
				item.position = Vector3(px, 0, fposmod(z + o.y, 196.0) - 196.0)
				host.add_child(item)
				scenery.append(item)
			if rng.randf() < Gfx.ALPINE_FOGBANK_CHANCE:   # Nebelbank im Talgrund
				var fitem := Gfx.scenery_item(rng, "fogbank")
				var fpx: float = sd * (ROAD_HALF + rng.randf_range(22.0, 32.0))
				fitem.set_meta("bx", fpx)
				fitem.set_meta("kind", "fogbank")
				fitem.position = Vector3(fpx, 0, fposmod(z + rng.randf_range(-6.0, 6.0), 196.0) - 196.0)
				host.add_child(fitem)
				scenery.append(fitem)
			z -= rng.randf_range(7.0, 17.0) + radius * 0.4


## Schnee: verschneite FichtenwÃ¤lder, weiÃŸe Felsen, kahle BÃ¼sche, dazwischen freie FlÃ¤chen.
func _build_snow_scenery() -> void:
	for side in [-1.0, 1.0]:
		var sd: float = side
		var z := -rng.randf_range(2.0, 10.0)
		while z > -190.0:
			var roll := rng.randf()
			var kinds: Array = []
			var count := 0
			var radius := 7.0
			if roll < 0.55:
				kinds = ["spine", "spine", "spine", "spine", "spine", "spine", "drybush", "srock"]
				count = rng.randi_range(11, 16)
				radius = rng.randf_range(8.0, 12.0)
			elif roll < 0.75:
				kinds = ["srock", "srock", "drybush", "spine"]
				count = rng.randi_range(3, 5)
				radius = rng.randf_range(3.0, 5.0)
			elif roll < 0.94:
				kinds = ["spine", "spine", "deadtree", "srock", "drybush"]
				count = rng.randi_range(5, 8)
				radius = rng.randf_range(7.0, 10.0)
			else:
				kinds = ["sign"]
				count = 1
			var near := rng.randf() < 0.75
			var cx: float = sd * (rng.randf_range(ROAD_HALF + 7.0, ROAD_HALF + 13.0) if near else rng.randf_range(ROAD_HALF + 16.0, ROAD_HALF + 34.0))
			if kinds[0] == "sign":
				cx = sd * (ROAD_HALF + 8.4)
			var placed: Array[Vector2] = []
			var tries := 0
			while placed.size() < count and tries < 70:
				tries += 1
				var ang := rng.randf() * TAU
				var dist := radius * sqrt(rng.randf())
				var o := Vector2(cos(ang), sin(ang)) * dist
				if count == 1:
					o = Vector2.ZERO
				var px: float = cx + o.x
				if absf(px) < ROAD_HALF + 4.0:
					continue
				var ok := true
				for q in placed:
					if q.distance_to(o) < 2.3:
						ok = false
						break
				if not ok:
					continue
				if _near_sign(px, fposmod(z + o.y, 196.0) - 196.0):
					continue
				placed.append(o)
				var kind: String = kinds[rng.randi() % kinds.size()]
				if kind == "sign":
					continue   # Schilder werden getrennt platziert (_place_signs)
				if _skip_plant(kind):
					continue
				var item := Gfx.scenery_item(rng, kind)
				item.set_meta("bx", px)
				var pz: float = fposmod(z + o.y, 196.0) - 196.0
				item.position = Vector3(px, 0, pz)
				host.add_child(item)
				scenery.append(item)
			z -= rng.randf_range(5.0, 11.0) + radius * 0.4
	_build_forest_backdrop()   # auch im Schnee: Kulisse aus verschneiten Fichten in der Tiefe


func _near_sign(px: float, pz: float) -> bool:
	for sp in sign_spots:
		if sign_sightline_blocked(Vector2(px, pz), sp):
			return true
	return false

static func sign_sightline_blocked(point: Vector2, sign_position: Vector2) -> bool:
	var ahead := fposmod(point.y - sign_position.y + 98.0, 196.0) - 98.0
	return absf(point.x - sign_position.x) < 9.0 and ahead > -12.0 and ahead < 32.0


func _make_sign(px: float, pos: Vector3, visible_now: bool) -> Node3D:
	var item := Gfx.scenery_item(rng, "sign")
	# Turn each face slightly toward approaching traffic, symmetrically on both verges.
	item.rotation.y = -signf(px) * 0.20
	px = roadside_offset(item, px, ROAD_HALF)
	item.set_meta("bx", px)
	item.set_meta("sign", true)
	Gfx.apply_ring_fade(item)
	item.position = Vector3(px, pos.y, pos.z)
	item.visible = visible_now
	host.add_child(item)
	return item


func _place_signs() -> void:
	var side := -1.0 if rng.randf() < 0.5 else 1.0
	for i in 2:
		var pz: float = -(45.0 + float(i) * 100.0 + rng.randf_range(-10.0, 10.0))
		var px: float = side * (ROAD_HALF + 8.4)   # die groÃŸen Schilder stehen weiter auÃŸen, sonst ragen sie in die Fahrbahn
		scenery.append(_make_sign(px, Vector3(px, 0, fposmod(pz, 196.0) - 196.0), i == 0))
		sign_spots.append(Vector2(px, pz))
		side = -side
	# Vorrat fertiger Schilder mit verschiedenen SprÃ¼chen: beim Umlaufen wird nur getauscht, nichts neu gebaut
	# (das Erzeugen der Texte mitten im Spiel hat vorher kurze Ruckler verursacht).
	for k in 8:
		sign_pool.append(_make_sign(0.0, Vector3(0.0, 0.0, -50.0), false))


## Beim Umlaufen gegen ein Schild aus dem Vorrat tauschen (anderer Spruch, meist unsichtbar).
func _respawn_sign(i: int, old: Node3D) -> void:
	var k := rng.randi() % sign_pool.size()
	var n: Node3D = sign_pool[k]
	var px: float = old.get_meta("bx")
	n.rotation.y = -signf(px) * 0.20
	px = roadside_offset(n, px, ROAD_HALF)
	old.visible = false
	sign_pool[k] = old
	n.set_meta("bx", px)
	n.position = old.position
	n.visible = rng.randf() < host.SIGN_CHANCE
	scenery[i] = n


func build_scenery() -> void:
	_build_scenery_items()
	for t in scenery:
		var kind := str(t.get_meta("kind", ""))
		if kind not in ["slab", "shaft", "fogbank", "foliage_batch"]:
			var px := roadside_offset(t, float(t.get_meta("bx", t.position.x)), ROAD_HALF)
			t.set_meta("bx", px)
			t.position.x = px
		if kind not in ["shaft", "fogbank", "foliage_batch"]:   # auch verschmolzene Wald-/Wüstenstücke weich im Nebel ausblenden
			Gfx.apply_ring_fade(t)
	_batch_distant_foliage()


func _batch_distant_foliage() -> void:
	if Gfx.biome not in [0, 2]:
		return
	var groups := {}
	var kept: Array[Node3D] = []
	for item in scenery:
		var far: MeshInstance3D
		for child in item.get_children():
			if child is MeshInstance3D and child.visibility_range_begin > 0.0:
				far = child
				break
		if far == null or far.mesh == null:
			kept.append(item)
			continue
		var slot := clampi(floori((item.position.z + 196.0) / FOLIAGE_BATCH_DEPTH), 0, 12)
		if not groups.has(slot):
			groups[slot] = {
				"items": [],
				"meshes": [],
				"materials": [],
				"transforms": [],
				"center_z": -196.0 + (float(slot) + 0.5) * FOLIAGE_BATCH_DEPTH,
			}
		groups[slot]["items"].append(item)
		groups[slot]["meshes"].append(far.mesh)
		groups[slot]["materials"].append(far.material_override)
		groups[slot]["transforms"].append(far.transform)
		item.remove_child(far)
		far.free()
		kept.append(item)
	scenery = kept
	for slot in groups:
		var group: Dictionary = groups[slot]
		var batch := MeshInstance3D.new()
		batch.mesh = _make_foliage_batch_mesh(group)
		batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		batch.visibility_range_begin = Constants.PINE_LOD_DIST
		batch.visibility_range_begin_margin = Constants.LOD_FADE
		batch.visibility_range_end = Constants.RING_FADE_END
		batch.visibility_range_end_margin = Constants.RING_FADE_LEN
		batch.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		batch.position = _foliage_batch_position(float(group["center_z"]))
		batch.set_meta("kind", "foliage_batch")
		batch.set_meta("bx", 0.0)
		host.add_child(batch)
		scenery.append(batch)
		group["node"] = batch
		group["cycle"] = floori((host.distance - batch.position.z) / 196.0)
		foliage_batches.append(group)


func _foliage_batch_position(center_z: float) -> Vector3:
	var d := -center_z
	return Vector3(host.course.bend_at(d), host.course.rise_at(d) - 0.3, center_z)


func _make_foliage_batch_mesh(group: Dictionary) -> ArrayMesh:
	var parts: Array = []
	var center_z: float = group["center_z"]
	var center := _foliage_batch_position(center_z)
	if group.has("node"):
		var batch: MeshInstance3D = group["node"]
		center = batch.position
	for i in group["items"].size():
		var item: Node3D = group["items"][i]
		var d := -item.position.z
		var item_origin := Vector3(
			float(item.get_meta("bx")) + host.course.bend_at(d),
			host.course.rise_at(d) - 0.3,
			item.position.z
		)
		var tree_xf := Transform3D(item.basis, item_origin - center)
		var xf: Transform3D = tree_xf * group["transforms"][i]
		var part: Array = [group["meshes"][i], xf]
		var override: Material = group["materials"][i]
		if override != null:
			part.append(override)
		parts.append(part)
	return Geometry._merge_meshes(parts)


func _update_foliage_batches() -> void:
	for group in foliage_batches:
		var batch: MeshInstance3D = group["node"]
		var batch_cycle := floori((host.distance - batch.position.z) / 196.0)
		if batch_cycle == int(group["cycle"]):
			continue
		var all_in_cycle := true
		for item in group["items"]:
			var source: Node3D = item
			if floori((host.distance - source.position.z) / 196.0) != batch_cycle:
				all_in_cycle = false
				break
		if all_in_cycle:
			batch.mesh = _make_foliage_batch_mesh(group)
			group["cycle"] = batch_cycle


## Keep a clear shoulder even when a crown, awning or boulder is wider than its root.
static func roadside_offset(item: Node3D, desired: float, road_half: float) -> float:
	if is_zero_approx(desired):
		return desired
	var bounds := Transform3D(item.basis, Vector3.ZERO) * Geometry.local_bounds(item)
	var clearance := road_half + 2.0
	return maxf(desired, clearance - bounds.position.x) if desired > 0.0 else minf(desired, -clearance - bounds.end.x)


func _build_scenery_items() -> void:
	_place_signs()
	if Gfx.biome == 1:
		_build_desert_scenery()
		_build_forest_backdrop()   # lockere Kulisse aus Kleinzeug in der Tiefe
		return
	if Gfx.biome == 2:
		_build_snow_scenery()
		return
	if Gfx.biome == 3:
		_build_city_scenery()
		return
	if Gfx.biome == 4:
		_build_alpine_scenery()
		return
	if Gfx.biome == Gfx.BIOME_VILLAGE:
		_build_village_scenery()
		return
	if Gfx.biome == Gfx.BIOME_TOWN:
		_build_town_scenery()
		return
	if Gfx.biome == Gfx.BIOME_COAST:
		_build_coast_scenery()
		return
	if Gfx.biome == Gfx.BIOME_AUTUMN:
		_build_autumn_scenery()
		return
	# Bewuchs in Gruppen statt einzeln: WÃ¤ldchen, Mischgruppen, Felsen mit BÃ¼schen, dazwischen freie Wiese.
	for side in [-1.0, 1.0]:
		var sd: float = side
		var z := -rng.randf_range(2.0, 10.0)
		while z > -190.0:
			var roll := rng.randf()
			var kinds: Array = []
			var count := 0
			var radius := 7.0
			if roll < 0.55:
				kinds = ["pine", "pine", "pine", "pine", "pine", "birch", "bush", "bush", "fern", "fern", "fern", "stump"]
				count = rng.randi_range(13, 19)
				radius = rng.randf_range(8.0, 12.0)
			elif roll < 0.78:
				kinds = ["leaf", "leaf", "birch", "bush", "bush", "pine", "pine", "fern", "fern", "log"]
				count = rng.randi_range(11, 15)
				radius = rng.randf_range(7.0, 10.0)
			elif roll < 0.94:
				kinds = ["rock", "rock", "bush", "bush", "stump", "log"]
				count = rng.randi_range(3, 5)
				radius = rng.randf_range(3.0, 5.0)
			else:
				kinds = ["sign"]
				count = 1
			var near := rng.randf() < 0.8
			var cx: float = sd * (rng.randf_range(ROAD_HALF + 7.0, ROAD_HALF + 13.0) if near else rng.randf_range(ROAD_HALF + 16.0, ROAD_HALF + 34.0))
			if kinds[0] == "sign":
				cx = sd * (ROAD_HALF + 8.4)
			var placed: Array[Vector2] = []
			var tries := 0
			while placed.size() < count and tries < 70:
				tries += 1
				var ang := rng.randf() * TAU
				var dist := radius * sqrt(rng.randf())
				var o := Vector2(cos(ang), sin(ang)) * dist
				if count == 1:
					o = Vector2.ZERO
				var px: float = cx + o.x
				if absf(px) < ROAD_HALF + 4.0:
					continue
				var ok := true
				for q in placed:
					if q.distance_to(o) < 2.1:
						ok = false
						break
				if not ok:
					continue
				if _near_sign(px, fposmod(z + o.y, 196.0) - 196.0):
					continue
				placed.append(o)
				var kind: String = kinds[rng.randi() % kinds.size()]
				if kind == "sign":
					continue   # Schilder werden getrennt platziert (_place_signs)
				if _skip_plant(kind):
					continue
				var item := Gfx.scenery_item(rng, kind)
				item.set_meta("kind", kind)
				item.set_meta("bx", px)
				var pz: float = fposmod(z + o.y, 196.0) - 196.0
				item.position = Vector3(px, 0, pz)
				host.add_child(item)
				scenery.append(item)
			# Lichtstrahl durch die BÃ¤ume
			if not Gfx.night and not Gfx.rain and rng.randf() < 0.22:   # nachts keine Sonnenstrahlen
				var sitem := Gfx.scenery_item(rng, "shaft")
				var spx: float = sd * (ROAD_HALF + rng.randf_range(5.0, 15.0))
				sitem.set_meta("kind", "shaft")
				sitem.set_meta("bx", spx)
				sitem.position = Vector3(spx, 0, fposmod(z + rng.randf_range(-4.0, 4.0), 196.0) - 196.0)
				host.add_child(sitem)
				scenery.append(sitem)
			# Blumen und Pilze am Wegrand
			if rng.randf() < 0.7:
				var fcx: float = sd * (ROAD_HALF + rng.randf_range(3.6, 9.0))
				var fcz: float = z + rng.randf_range(-5.0, 5.0)
				for fi in rng.randi_range(5, 9):
					var fk := "mushroom" if rng.randf() < 0.18 else "flower"
					var fitem := Gfx.scenery_item(rng, fk)
					fitem.set_meta("kind", fk)
					var fpx: float = fcx + rng.randf_range(-1.6, 1.6)
					if absf(fpx) < ROAD_HALF + 3.2:
						fitem.free()
						continue
					fitem.set_meta("bx", fpx)
					fitem.position = Vector3(fpx, 0, fposmod(fcz + rng.randf_range(-1.8, 1.8), 196.0) - 196.0)
					host.add_child(fitem)
					scenery.append(fitem)
			z -= rng.randf_range(5.0, 11.0) + radius * 0.4
	_build_forest_backdrop()


## Wald in der Tiefe: hinter dem Baumstreifen am StraÃŸenrand steht Wald bis weit nach auÃŸen. Je Seite 8 StÃ¼cke
## Ã  24,5 m (zusammen der Ring von 196 m), jedes ein einziges verschmolzenes Mesh aus groben BÃ¤umen.
func _build_forest_backdrop() -> void:
	var dens := clampf(Cfg.f("plant_density"), 0.3, 1.0)
	for side in [-1.0, 1.0]:
		var sd: float = side
		for k in 8:
			var item := MeshInstance3D.new()
			item.mesh = Gfx.desert_slab_mesh(2000 + rng.randi() % 6, dens) if Gfx.biome == 1 else Gfx.forest_slab_mesh(1000 + rng.randi() % 6, dens, Gfx.biome == 2)
			item.scale.x = sd   # linke Seite gespiegelt
			item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			item.set_meta("bx", 0.0)
			item.set_meta("kind", "slab")
			item.position = Vector3(0.0, 0.0, -(float(k) + 0.5) * Gfx.SLAB_LEN)
			host.add_child(item)
			scenery.append(item)


const WALL_BLK := 200.0    # LÃ¤nge eines Talabschnitts der Alpen
const WALL_RAMP := 60.0    # so lang lÃ¤uft ein Hang am Ende des Abschnitts aus


## Hat der Talabschnitt blk an dieser Seite (-1/+1) einen Hang? Etwa 45 % beidseitig (Tal), je 20 % einseitig, 15 % offen.
func _wall_has(blk: int, side: float) -> bool:
	if blk < 1:
		return false
	var hsh := fposmod(sin(float(blk) * 12.9898 + 4.1) * 43758.5453, 1.0)
	if hsh < 0.15:
		return false
	if hsh < 0.35:
		return side < 0.0
	if hsh < 0.55:
		return side > 0.0
	return true


const FEAT_PERIOD := Course.FEAT_PERIOD   # alle 640 m ein Platz: BrÃ¼cke, frei, Tunnel, frei
const TUNNEL_LEN := 144.0
const BRIDGE_LEN := Course.BRIDGE_LEN
const FEAT_RAMP := 40.0     # so lang blenden HÃ¤nge davor und danach ein oder aus


## Bauwerk-Zone an der Streckenposition s: x = Art (0 frei, 1 Tunnel, 2 BrÃ¼cke), y = Anfang, z = LÃ¤nge.
func feature_zone(s: float) -> Vector3:
	if Gfx.biome != 4:
		return Vector3.ZERO
	var k := int(floorf(s / FEAT_PERIOD))
	if k < 1:
		return Vector3.ZERO
	var a := float(k) * FEAT_PERIOD + Course.FEAT_OFFSET
	match (k - 1) % 4:   # feste Abfolge: BrÃ¼cke, frei, Tunnel, frei
		0:
			return Vector3(2.0, a, BRIDGE_LEN)
		2:
			return Vector3(1.0, a, TUNNEL_LEN)
	return Vector3.ZERO


## HÃ¶henfaktor des Bergs Ã¼ber dem Tunnel an Position s (zone = feature_zone): an den Portalen 0,5 (knapp Ã¼ber der
## Ã–ffnung, die Stirnwand bleibt niedrig), steigt sanft bis zur Tunnelmitte auf 1.
func _mound_k(zone: Vector3, s: float) -> float:
	var d := minf(s - zone.y, zone.y + zone.z - s)
	return lerpf(0.5, 1.0, smoothstep(0.0, 1.0, clampf(d / 72.0, 0.0, 1.0)))


## Art des Bauwerks genau an s (0 frei, 1 Tunnel, 2 BrÃ¼cke).
func feature_at(s: float) -> int:
	var z := feature_zone(s)
	if z.x > 0.0 and s >= z.y and s < z.y + z.z:
		return int(z.x)
	return 0


## 0..1: NÃ¤he zur Zone (1 in der Zone, lÃ¤uft Ã¼ber FEAT_RAMP davor und danach aus) und die Art der Zone.
func feature_ramp(s: float) -> Vector2:
	var z := feature_zone(s)
	if z.x == 0.0:
		return Vector2.ZERO
	var t := clampf(minf(s - (z.y - FEAT_RAMP), (z.y + z.z + FEAT_RAMP) - s) / FEAT_RAMP, 0.0, 1.0)
	return Vector2(z.x, smoothstep(0.0, 1.0, t))


## AusprÃ¤gung (0..1) des Hangs an Streckenposition s auf der Seite side. ZusammenhÃ¤ngende Abschnitte gehen ineinander Ã¼ber.
func _alpine_k(s: float, side: float) -> float:
	var k0 := _alpine_k_base(s, side)
	var fr := feature_ramp(s)
	if fr.x == 1.0:
		return maxf(k0, fr.y)   # Tunnel: beidseitig Hang, damit der ErdhÃ¼gel anschlieÃŸt
	if fr.x == 2.0:
		return k0 * (1.0 - fr.y)   # BrÃ¼cke: Schlucht, kein Hang
	return k0


func _alpine_k_base(s: float, side: float) -> float:
	var blk := int(floorf(s / WALL_BLK))
	if not _wall_has(blk, side):
		return 0.0
	var loc := s - float(blk) * WALL_BLK
	var kl := 1.0 if _wall_has(blk - 1, side) else clampf(loc / WALL_RAMP, 0.0, 1.0)
	var kr := 1.0 if _wall_has(blk + 1, side) else clampf((WALL_BLK - loc) / WALL_RAMP, 0.0, 1.0)
	var k := minf(kl, kr) * clampf((s - 200.0) / 60.0, 0.0, 1.0)
	return smoothstep(0.0, 1.0, k)


## Stadt: alle CITY_X_PERIOD m eine QuerstraÃŸe (die erste bei CITY_X_OFF). Abstand eines Weltpunkts zur nÃ¤chsten.
const CITY_X_PERIOD := 300.0
const CITY_X_OFF := 160.0


func city_x_dist(s: float) -> float:
	var k := maxf(roundf((s - CITY_X_OFF) / CITY_X_PERIOD), 0.0)
	return absf(s - (CITY_X_OFF + k * CITY_X_PERIOD))


func _set_vis(n: Node3D, v: bool) -> void:
	if n.visible != v:
		n.visible = v


func _update_lake() -> void:
	if lakes.is_empty(): return
	var lake: Node3D = lakes[0]
	var zone := feature_zone(host.distance + SEG_COUNT * SEG_LEN * 0.5)
	var near_edge: float = host.distance - 32.0
	var far_edge: float = host.distance + SEG_COUNT * SEG_LEN
	lake.visible = zone.x == 2.0 and zone.y < far_edge and zone.y + zone.z > near_edge
	if lake_shore != null: lake_shore.visible = lake.visible
	if lake.visible:
		var level: float = host.course.elevation(zone.y) - host.course.elevation(host.distance)
		lake.position = Vector3(0, level - Gfx.LAKE_DEPTH, host.distance - zone.y - zone.z * 0.5)
		if lake_shore != null and lake_shore_zone != zone.y:
			var shaped := RoadVisuals.make_lake_shore(zone.z, host.course, zone.y)
			lake_shore.mesh = shaped.mesh
			shaped.free()
			lake_shore_zone = zone.y
		if lake_shore != null: lake_shore.position = lake.position + Vector3(0, Gfx.LAKE_DEPTH, 0)

func scroll(dz: float) -> void:
	_update_lake()
	if Gfx.biome == Gfx.BIOME_VILLAGE:
		_update_village_signs()
	elif Gfx.biome == Gfx.BIOME_TOWN:
		_update_town_gates()
	elif Gfx.biome == Gfx.BIOME_COAST:
		_update_sea()
	Materials.update_ground(host.distance)
	if Gfx.biome == 4 and not lakes.is_empty():
		var env: Environment = host.get_world_3d().environment
		if env != null:
			Materials.update_lake_weather(env.fog_light_color, Gfx.rain, Cfg.f("render_scale"), host.distance)
	if tunnel_fill != null:
		tunnel_fill.visible = feature_at(host.distance) == 1 or feature_at(host.distance + 12) == 1
		tunnel_fill.position = Vector3(host.course.bend_at(10), host.course.rise_at(10) + 4.5, -10)
	var seg_span := SEG_COUNT * SEG_LEN
	for i in segments.size():
		var seg := segments[i]
		var gr := grass[i]
		seg.position.z += dz
		if seg.position.z > 16.0:
			seg.position.z -= seg_span
		var d := -seg.position.z
		var h: float = host.course.rise_at(d)
		var pitch := atan(host.course.grade_at(d))
		var bx: float = host.course.bend_at(d)
		seg.position.x = bx
		seg.position.y = h
		seg.rotation = Vector3(pitch, -atan(host.course.slope_at(d)), 0.0)
		gr.position = Vector3(bx, h, seg.position.z)
		gr.rotation = Vector3(pitch, 0.0, 0.0)
		if seg.has_meta("feat"):
			var ft: Dictionary = seg.get_meta("feat")
			var sc: float = host.distance + d
			var fc := feature_at(sc)
			var fprev := feature_at(sc - SEG_LEN)
			var fnext := feature_at(sc + SEG_LEN)
			_set_vis(ft["tun"], fc == 1)
			_set_vis(ft["mound"], fc == 1)
			if fc == 1:   # Berg: zu den Portalen hin flacher, in der Mitte voll hoch
				var mz := feature_zone(sc)
				var mnode: GeometryInstance3D = ft["mound"]
				mnode.set_instance_shader_parameter("k_far", _mound_k(mz, sc + SEG_LEN * 0.5))
				mnode.set_instance_shader_parameter("k_near", _mound_k(mz, sc - SEG_LEN * 0.5))
				if fprev != 1:   # Stirnseiten am Portal: HÃ¶he wie das BergstÃ¼ck dort
					var cin: GeometryInstance3D = ft["pin_cap"]
					cin.set_instance_shader_parameter("k_far", _mound_k(mz, sc - SEG_LEN * 0.5))
					cin.set_instance_shader_parameter("k_near", _mound_k(mz, sc - SEG_LEN * 0.5))
				if fnext != 1:
					var cout: GeometryInstance3D = ft["pout_cap"]
					cout.set_instance_shader_parameter("k_far", _mound_k(mz, sc + SEG_LEN * 0.5))
					cout.set_instance_shader_parameter("k_near", _mound_k(mz, sc + SEG_LEN * 0.5))
			_set_vis(ft["pin"], fc == 1 and fprev != 1)
			_set_vis(ft["pout"], fc == 1 and fnext != 1)
			_set_vis(ft["brg"], fc == 2)
			if seg.has_meta("roadside"):
				_set_vis(seg.get_meta("roadside"), fc == 0)
			if gr.has_meta("centre"):   # Alpen: nur die Mitte der Wiese fÃ¤llt weg, auÃŸen bleibt sie; dazu die Ufer des Sees
				# The basin supplies its own land; pitched grass strips must not intersect it.
				gr.visible = lake_shore == null or not lake_shore.visible or absf(gr.position.z - lake_shore.position.z) >= BRIDGE_LEN * 0.5 + 58.0
				_set_vis(gr.get_meta("centre"), fc != 2)
			else:
				gr.visible = fc != 2
			if piers.has(i):
				var pr: Node3D = piers[i]
				pr.visible = fc == 2
				if fc == 2:
					pr.position = Vector3(bx, h - 1.0, seg.position.z)
					pr.rotation.y = -atan(host.course.slope_at(d))
		if seg.has_meta("xing"):   # Stadt: dieses StÃ¼ck ist (oder ist nicht) eine Kreuzung
			var is_x: bool = city_x_dist(host.distance + d) < SEG_LEN * 0.5
			_set_vis(seg.get_meta("xing"), is_x)
			_set_vis(seg.get_meta("sidew"), not is_x)
			if seg.has_meta("zebra"):
				_set_vis(seg.get_meta("zebra"), not is_x)
		if seg.has_meta("hills"):
			var hills: Array = seg.get_meta("hills")
			var sf: float = host.distance + d + SEG_LEN * 0.5 + 0.3   # hinterer (ferner) Rand
			var sn: float = host.distance + d - SEG_LEN * 0.5 - 0.3   # vorderer (naher) Rand
			for hi in 2:
				var hside := -1.0 if hi == 0 else 1.0
				var kf: float = _alpine_k(sf, hside)
				var kn: float = _alpine_k(sn, hside)
				var hnode: GeometryInstance3D = hills[hi]
				hnode.visible = maxf(kf, kn) > 0.01
				if hnode.visible:
					hnode.set_instance_shader_parameter("k_far", kf)
					hnode.set_instance_shader_parameter("k_near", kn)
	for si in scenery.size():
		var t: Node3D = scenery[si]
		t.position.z += dz
		if t.position.z > 14.0:
			t.position.z -= 196.0
			if t.has_meta("sign"):
				_respawn_sign(si, t)
				t = scenery[si]
		var kind := str(t.get_meta("kind", ""))
		var base_x := float(t.get_meta("bx"))
		var td := -t.position.z
		t.position.x = base_x + host.course.bend_at(td)
		t.position.y = host.course.rise_at(td) - 0.3
		var world_s: float = host.distance + td
		var scenery_cycle: int = floori(world_s / 196.0)
		if Gfx.biome == 3 and not t.has_meta("sign"):   # an der QuerstraÃŸe HÃ¤user, Laternen und BÃ¤ume weglassen
			if int(t.get_meta("city_x_cycle", -2147483648)) != scenery_cycle:
				var gone: bool = absf(base_x) < ROAD_HALF + Gfx.CITY_X_REACH \
						and city_x_dist(world_s) < 8.5 + float(t.get_meta("hd", 0.0)) * 0.5
				t.set_meta("city_x_cycle", scenery_cycle)
				t.set_meta("city_x_gone", gone)
			var gone: bool = bool(t.get_meta("city_x_gone", false))
			if gone != t.has_meta("xh"):
				t.visible = not gone
				if gone:
					t.set_meta("xh", true)
				else:
					t.remove_meta("xh")
		if t.has_meta("sea"):   # Küste: Boote und Felsen schwimmen auf dem Meer
			t.position.y = sea_y() + float(t.get_meta("sea"))
		if t.has_meta("zone"):   # Dorf/Kleinstadt: Häuser nur im Ort bzw. in der Gasse, Felder/Marktplatz nur dazwischen
			if int(t.get_meta("zone_cycle", -2147483648)) != scenery_cycle:
				t.set_meta("zone_cycle", scenery_cycle)
				_set_vis(t, zone_shown(str(t.get_meta("zone")), world_s))
			if t.has_meta("pitch"):   # Felder liegen flach auf dem Boden und kippen mit dem Hang
				t.rotation.x = atan(host.course.grade_at(td))
		if Gfx.biome == 4:   # im Talhang: BÃ¤ume und BÃ¼sche wachsen am unteren Hang, alles andere verschwindet darin
			if int(t.get_meta("alpine_cycle", -2147483648)) != scenery_cycle:
				var kk := _alpine_k(world_s, signf(base_x))
				var vis := true
				var y_offset := 0.0
				if kk > 0.01 and absf(base_x) > 9.9:
					var hh := Gfx.hill_height(absf(base_x)) * kk
					if kind in ["chalet", "cow", "cliff", "sign"] or hh > Gfx.HILL_TREE_LINE:
						vis = false
					else:
						y_offset = hh - 0.3
				var zf := feature_zone(world_s)
				if zf.x > 0.0:
					var pad := 30.0 if kind == "fogbank" else 6.0   # NebelbÃ¤nke sind breit
					if world_s > zf.y - pad and world_s < zf.y + zf.z + pad and (zf.x == 2.0 or absf(base_x) < 24.0):
						vis = false   # BrÃ¼ckenschlucht: kein Boden; Tunnel: im ErdhÃ¼gel
				t.set_meta("alpine_cycle", scenery_cycle)
				t.set_meta("alpine_y_offset", y_offset)
				t.set_meta("alpine_visible", vis)
			t.position.y += float(t.get_meta("alpine_y_offset", 0.0))
			_set_vis(t, bool(t.get_meta("alpine_visible", true)))
	_update_foliage_batches()


# ---------------------------------------------------------------- Dorf
const VILLAGE_FIRST := 380.0     # Dorf-Umgebung: erste Ortsdurchfahrt
const VILLAGE_PERIOD := 1000.0   # danach alle 1000 m ein Ort ...
const VILLAGE_LEN := 340.0       # ... von 340 m Länge, dazwischen Felder, Höfe und Hecken

var village_signs := {}          # Ortsnummer -> [Ortseingang, Ortsende] (vorab gebaut: Texte erzeugen ruckelt)


static func village_index(s: float) -> int:
	return floori((s - VILLAGE_FIRST) / VILLAGE_PERIOD)


static func village_at(s: float) -> bool:
	return s >= VILLAGE_FIRST and fposmod(s - VILLAGE_FIRST, VILLAGE_PERIOD) < VILLAGE_LEN


func _add_item(item: Node3D, kind: String, px: float, pz: float, zone: String) -> void:
	item.set_meta("kind", kind)
	item.set_meta("bx", px)
	item.set_meta("zone", zone)
	item.position = Vector3(px, 0, fposmod(pz, 196.0) - 196.0)
	host.add_child(item)
	scenery.append(item)


## Gebäude mit der Vorderseite zur Straße drehen.
func _face_road(item: Node3D, sd: float) -> void:
	item.rotation.y = PI * 0.5 if sd < 0.0 else -PI * 0.5


## Dorf: zwei Schichten im selben 196-m-Ring. "dorf" (Häuserzeilen, Kirche, Laternen, Gartenzäune) ist nur in den
## Ortsdurchfahrten sichtbar, "land" (Felder, Heuballen, Hecken, Höfe, Obstbäume, Kühe) nur dazwischen.
func _build_village_scenery() -> void:
	for side in [-1.0, 1.0]:
		var sd: float = side
		# --- Land
		var z := -rng.randf_range(0.0, 6.0)
		while z > -190.0:
			var roll := rng.randf()
			var used := 10.0
			if roll < 0.55:   # Feld, oft mit Heuballen
				var maize := rng.randf() < 0.22
				var f := Gfx.scenery_item(rng, "maize" if maize else "field")
				var fw := 17.0 if maize else float((f.get_child(0) as MeshInstance3D).mesh.size.x)
				var fl := 19.0 if maize else float((f.get_child(0) as MeshInstance3D).mesh.size.y)
				var fx: float = sd * (ROAD_HALF + 4.5 + fw * 0.5 + rng.randf_range(0.0, 4.0))
				_add_item(f, "maize" if maize else "field", fx, z - fl * 0.5, "land")
				if not maize and int(f.get_meta("crop")) in [0, 4] and rng.randf() < 0.7:
					for b in rng.randi_range(2, 5):
						var hb := Gfx.scenery_item(rng, "haybale")
						_add_item(hb, "haybale", fx + rng.randf_range(-fw * 0.35, fw * 0.35), z - rng.randf_range(2.0, fl - 2.0), "land")
				if false:   # (äußere Felder kommen aus der eigenen Reihe unten)
					var f2 := Gfx.scenery_item(rng, "field")
					var fw2 := float((f2.get_child(0) as MeshInstance3D).mesh.size.x)
					_add_item(f2, "field", fx + sd * (fw * 0.5 + fw2 * 0.5 + 1.5), z - fl * 0.5 + rng.randf_range(-3.0, 3.0), "land")
				used = fl + rng.randf_range(1.0, 4.0)
			elif roll < 0.66:   # Hecke am Feldrand mit ein paar Bäumen
				var h := Gfx.scenery_item(rng, "hedge")
				_add_item(h, "hedge", sd * (ROAD_HALF + rng.randf_range(4.5, 7.0)), z - 6.0, "land")
				for t in rng.randi_range(1, 3):
					_add_item(Gfx.scenery_item(rng, "leaf"), "leaf", sd * (ROAD_HALF + rng.randf_range(7.0, 12.0)), z - rng.randf_range(0.0, 14.0), "land")
				used = 16.0
			elif roll < 0.76:   # Streuobstwiese
				for oi in rng.randi_range(5, 9):
					var tr := Gfx.scenery_item(rng, "leaf")
					tr.scale *= 0.75
					_add_item(tr, "leaf", sd * (ROAD_HALF + 6.0 + float(oi % 3) * 6.0 + rng.randf_range(-1.0, 1.0)), z - float(oi / 3) * 7.0 - rng.randf_range(0.0, 2.0), "land")
				used = 22.0
			elif roll < 0.84:   # Bauernhof: Haus und Scheune etwas zurückgesetzt
				var hs := Gfx.scenery_item(rng, "fhouse")
				_face_road(hs, sd)
				_add_item(hs, "fhouse", sd * (ROAD_HALF + 12.0 + float(hs.get_meta("hw"))), z - float(hs.get_meta("hd")) * 0.5, "land")
				var bn := Gfx.scenery_item(rng, "barn")
				_face_road(bn, sd)
				_add_item(bn, "barn", sd * (ROAD_HALF + 24.0 + float(bn.get_meta("hw"))), z - float(hs.get_meta("hd")) - 2.0, "land")
				used = float(hs.get_meta("hd")) + 8.0
			elif roll < 0.94:   # Weide mit Kühen
				for ci in rng.randi_range(2, 5):
					var cow := Gfx.scenery_item(rng, "cow")
					cow.rotation.y = rng.randf() * TAU
					_add_item(cow, "cow", sd * (ROAD_HALF + rng.randf_range(7.0, 20.0)), z - rng.randf_range(0.0, 14.0), "land")
				used = 16.0
			else:   # einzelner großer Baum
				var big := Gfx.scenery_item(rng, "leaf")
				big.scale *= 1.3
				_add_item(big, "leaf", sd * (ROAD_HALF + rng.randf_range(6.0, 10.0)), z, "land")
				used = 8.0
			z -= used + rng.randf_range(2.0, 6.0)
		# --- Land und Dorf: große Felder weiter draußen bis zum Horizont (hinter den Häusern sieht man sie auch)
		z = -rng.randf_range(0.0, 10.0)
		while z > -190.0:
			var of := Gfx.scenery_item(rng, "field")
			var ofp := (of.get_child(0) as MeshInstance3D)
			(ofp.mesh as PlaneMesh).size = Vector2(rng.randf_range(24.0, 28.0), rng.randf_range(20.0, 24.0))
			var ofs: Vector2 = (ofp.mesh as PlaneMesh).size
			ofp.material_override = Village._field_mat(int(of.get_meta("crop")), ofs.x, ofs.y)
			_add_item(of, "field", sd * (ROAD_HALF + 58.0 + rng.randf_range(-1.5, 0.0)), z - ofs.y * 0.5, "")
			of.remove_meta("zone")
			z -= ofs.y + rng.randf_range(0.5, 2.5)
		# --- Dorf: Häuserzeile an der Straße
		z = -rng.randf_range(0.0, 6.0)
		var church_done := sd > 0.0   # Kirche nur auf der linken Seite (höchstens eine je Ring)
		while z > -190.0:
			var kind := "fhouse"
			var r2 := rng.randf()
			if not church_done and r2 < 0.12 and z < -30.0 and z > -150.0:
				kind = "church"
				church_done = true
			elif r2 < 0.18:
				kind = "barn"
			var b := Gfx.scenery_item(rng, kind)
			_face_road(b, sd)
			var hw := float(b.get_meta("hw"))
			var hd := float(b.get_meta("hd"))
			var set_back := 12.0 if kind == "church" else rng.randf_range(5.0, 8.5)
			_add_item(b, kind, sd * (ROAD_HALF + set_back + hw), z - hd * 0.5, "dorf")
			if kind == "fhouse" and rng.randf() < 0.6:   # Vorgarten mit Zaun
				var fc := Gfx.scenery_item(rng, "fence")
				_add_item(fc, "fence", sd * (ROAD_HALF + 3.6), z - hd * 0.5, "dorf")
			var gap := rng.randf_range(1.5, 6.0)
			if rng.randf() < 0.25:   # Hofeinfahrt mit Baum oder Maibaum
				gap += 6.0
				var tk := "maypole" if rng.randf() < 0.15 else "leaf"
				_add_item(Gfx.scenery_item(rng, tk), tk, sd * (ROAD_HALF + 7.0), z - hd - gap * 0.5, "dorf")
			z -= hd + gap
		# zweite Reihe hinten: Häuser, Scheunen, Bäume
		z = -rng.randf_range(0.0, 15.0)
		while z > -190.0:
			var k2 := "barn" if rng.randf() < 0.35 else "fhouse"
			var b2 := Gfx.scenery_item(rng, k2)
			_face_road(b2, sd)
			_add_item(b2, k2, sd * (ROAD_HALF + rng.randf_range(24.0, 32.0) + float(b2.get_meta("hw"))), z - float(b2.get_meta("hd")) * 0.5, "dorf")
			if rng.randf() < 0.5:
				_add_item(Gfx.scenery_item(rng, "leaf"), "leaf", sd * (ROAD_HALF + rng.randf_range(18.0, 22.0)), z - rng.randf_range(0.0, 8.0), "dorf")
			z -= float(b2.get_meta("hd")) + rng.randf_range(3.0, 12.0)
		# Laternen (abwechselnd links und rechts)
		z = -14.0 - (0.0 if sd < 0.0 else 17.0)
		while z > -190.0:
			var lx: float = sd * (ROAD_HALF + 2.6)
			if not _near_sign(lx, fposmod(z, 196.0) - 196.0):
				var lamp := Gfx.scenery_item(rng, "lamp")
				if sd > 0.0:
					lamp.scale.x = -1.0
				_add_item(lamp, "lamp", lx, z, "dorf")
			z -= 34.0
	_build_forest_backdrop()


## Ortsschilder: für die nächsten Orte vorab bauen (Ortseingang rechts, Ortsende rechts) und mitschieben.
func _update_village_signs() -> void:
	var first := maxi(village_index(host.distance - 30.0), 0)
	for idx in [first, first + 1]:
		if not village_signs.has(idx):
			var name: String = Village.NAMES[idx % Village.NAMES.size()]
			var pair := [Village.ortsschild(name, false), Village.ortsschild(name, true)]
			for s in pair:
				s.visible = false
				host.add_child(s)
				Gfx.apply_ring_fade(s)
			village_signs[idx] = pair
	for idx2 in village_signs.keys():
		var pair2: Array = village_signs[idx2]
		var start: float = VILLAGE_FIRST + float(idx2) * VILLAGE_PERIOD
		for k in 2:
			var sgn: Node3D = pair2[k]
			var d: float = start + (VILLAGE_LEN if k == 1 else 0.0) - float(host.distance)
			var show: bool = d > -12.0 and d < 230.0
			_set_vis(sgn, show)
			if show:
				sgn.position = Vector3(host.course.bend_at(d) + ROAD_HALF + 2.4, host.course.rise_at(d) - 0.3, -d)
				sgn.rotation.y = -atan(host.course.slope_at(d))
		if idx2 < first - 1:   # alte Schilder wegräumen
			for s2 in pair2:
				s2.queue_free()
			village_signs.erase(idx2)


# ---------------------------------------------------------------- Kleinstadt
const MARKET_FIRST := 700.0      # Kleinstadt: erster Marktplatz
const MARKET_PERIOD := 900.0     # danach alle 900 m ...
const MARKET_LEN := 150.0        # ... ein Platz von 150 m Länge, dazwischen geschlossene Häuserzeilen
const GATE_FIRST := 300.0        # Stadttore über der Straße
const GATE_PERIOD := 1500.0

var town_gates: Array[Node3D] = []


static func market_at(s: float) -> bool:
	return s >= MARKET_FIRST and fposmod(s - MARKET_FIRST, MARKET_PERIOD) < MARKET_LEN


## Ist ein Kulissenteil der Schicht `zone` an der Streckenposition s sichtbar?
static func zone_shown(zone: String, s: float) -> bool:
	match zone:
		"dorf":
			return village_at(s)
		"land":
			return not village_at(s)
		"markt":
			return market_at(s)
		"gasse":
			return not market_at(s)
		"hafen":
			return harbor_at(s)
		"kueste":
			return not harbor_at(s)
		"weinberg":
			return wine_at(s)
		"herbstwald":
			return not wine_at(s)
	return true


## Kleinstadt: geschlossene Zeilen schmaler Giebelhäuser direkt hinter dem Gehweg ("gasse"), alle 900 m ein Marktplatz
## mit Rathaus, Brunnen, Ständen und Cafés ("markt"). Laternen stehen überall, Wimpelketten hängen über den Gassen.
func _build_town_scenery() -> void:
	var front := ROAD_HALF + 5.5   # Hausfront
	for side in [-1.0, 1.0]:
		var sd: float = side
		# --- Gasse: Häuserzeile ohne Lücken (nur an Schildern eine Gasse frei)
		var z := -rng.randf_range(0.0, 4.0)
		while z > -190.0:
			var h := Gfx.scenery_item(rng, "thouse")
			_face_road(h, sd)
			var hw := float(h.get_meta("hw"))
			var hd := float(h.get_meta("hd"))
			var pz := z - hd * 0.5
			if _near_sign(sd * (ROAD_HALF + 8.0), fposmod(pz, 196.0) - 196.0):
				h.free()
				z -= 6.0
				continue
			_add_item(h, "thouse", sd * (front + hw), pz, "gasse")
			if rng.randf() < 0.12:   # Café-Tische vor dem Haus
				var cf := Gfx.scenery_item(rng, "cafe")
				_add_item(cf, "cafe", sd * (ROAD_HALF + 4.0), pz, "gasse")
			z -= hd + rng.randf_range(0.0, 0.15)
		# zweite Reihe: Dächer und ab und zu ein Kirchturm über den Häusern
		z = -rng.randf_range(0.0, 10.0)
		var church_done := sd > 0.0
		while z > -190.0:
			var k := "thouse"
			if not church_done and rng.randf() < 0.2:
				k = "tchurch"
				church_done = true
			var b := Gfx.scenery_item(rng, k)
			_face_road(b, sd)
			var bhd := float(b.get_meta("hd"))
			_add_item(b, k, sd * (front + 14.0 + float(b.get_meta("hw")) + rng.randf_range(0.0, 2.0)), z - bhd * 0.5, "gasse")
			z -= bhd + rng.randf_range(0.5, 6.0)
		# --- Markt: Pflasterfläche, hinten Häuser bzw. Rathaus, davor Brunnen, Stände, Cafés, Bäume
		z = 0.0
		while z > -196.0:
			_add_item(Gfx.scenery_item(rng, "plaza"), "plaza", sd * (ROAD_HALF + 1.8 + 15.0), z - 15.0, "markt")
			z -= 29.9
		z = -rng.randf_range(0.0, 6.0)
		var hall_done := sd > 0.0
		while z > -190.0:
			var mk := "thouse"
			if not hall_done and z < -40.0:
				mk = "rathaus"
				hall_done = true
			var mb := Gfx.scenery_item(rng, mk)
			_face_road(mb, sd)
			var mhd := float(mb.get_meta("hd"))
			_add_item(mb, mk, sd * (ROAD_HALF + 32.0 + float(mb.get_meta("hw"))), z - mhd * 0.5, "markt")
			if mk == "rathaus":   # Brunnen vor dem Rathaus
				_add_item(Gfx.scenery_item(rng, "fountain"), "fountain", sd * (ROAD_HALF + 17.0), z - mhd * 0.5, "markt")
			z -= mhd + rng.randf_range(0.0, 0.3)
		z = -rng.randf_range(4.0, 12.0)
		while z > -190.0:
			var r := rng.randf()
			var sk := "stall" if r < 0.55 else ("cafe" if r < 0.8 else "planter")
			var it := Gfx.scenery_item(rng, sk)
			it.rotation.y = rng.randf_range(-0.3, 0.3) + (PI * 0.5 if sd < 0.0 else -PI * 0.5)
			_add_item(it, sk, sd * (ROAD_HALF + rng.randf_range(6.5, 26.0)), z, "markt")
			z -= rng.randf_range(4.0, 9.0)
		# --- Laternen (überall), versetzt links und rechts
		z = -8.0 - (0.0 if sd < 0.0 else 11.0)
		while z > -190.0:
			var lx: float = sd * (ROAD_HALF + 2.6)
			if not _near_sign(lx, fposmod(z, 196.0) - 196.0):
				var lamp := Gfx.scenery_item(rng, "lantern")
				if sd > 0.0:
					lamp.scale.x = -1.0
				_add_item(lamp, "lantern", lx, z, "")
				lamp.remove_meta("zone")
			z -= 22.0
	# Wimpelketten quer über die Gasse
	var bz := -rng.randf_range(10.0, 25.0)
	while bz > -190.0:
		_add_item(Gfx.scenery_item(rng, "bunting"), "bunting", 0.0, bz, "gasse")
		bz -= rng.randf_range(30.0, 55.0)


## Stadttore: zwei vorgebaute Tore wandern mit und stehen alle 1500 m über der Straße.
func _update_town_gates() -> void:
	if town_gates.is_empty():
		for i in 2:
			var g := Town.gate(ROAD_HALF)
			g.visible = false
			Gfx.apply_ring_fade(g)
			host.add_child(g)
			town_gates.append(g)
	var k0 := maxi(floori((float(host.distance) - 40.0 - GATE_FIRST) / GATE_PERIOD), -1)
	for i in 2:
		var g2: Node3D = town_gates[i]
		var d: float = GATE_FIRST + float(k0 + i) * GATE_PERIOD - float(host.distance)
		var show: bool = k0 + i >= 0 and d > -40.0 and d < 250.0
		_set_vis(g2, show)
		if show:
			g2.position = Vector3(host.course.bend_at(d), host.course.rise_at(d) - 0.3, -d)
			g2.rotation = Vector3(atan(host.course.grade_at(d)), -atan(host.course.slope_at(d)), 0.0)


# ---------------------------------------------------------------- Küste
const HARBOR_FIRST := 500.0      # Küste: erstes Fischerdorf
const HARBOR_PERIOD := 1200.0    # danach alle 1200 m ...
const HARBOR_LEN := 260.0        # ... ein Dorf von 260 m Länge, dazwischen Pinien, Zypressen, Oliven und Villen

var sea: MeshInstance3D


static func harbor_at(s: float) -> bool:
	return s >= HARBOR_FIRST and fposmod(s - HARBOR_FIRST, HARBOR_PERIOD) < HARBOR_LEN


## Meereshöhe relativ zum Auto (die Welt bewegt sich, das Meer bleibt auf seiner absoluten Höhe).
func sea_y() -> float:
	return Coast.SEA_ABS - float(host.course.elevation(host.distance))


func _add_sea_item(item: Node3D, kind: String, px: float, pz: float, zone: String, dy: float = 0.0) -> void:
	_add_item(item, kind, px, pz, zone)
	item.set_meta("sea", dy)
	if zone == "":
		item.remove_meta("zone")


## Küste: links Land (Pinien, Zypressenreihen, Olivenhaine, Agaven, Villen; im Fischerdorf bunte Häuserzeilen),
## rechts hinter Mauer und Klippe das Meer mit Segelbooten, Fischerbooten, Felsen und ab und zu einem Leuchtturm.
func _build_coast_scenery() -> void:
	var sd := -1.0
	# --- Land: Küstenlandschaft
	var z := -rng.randf_range(0.0, 6.0)
	while z > -190.0:
		var roll := rng.randf()
		var used := 10.0
		if roll < 0.28:   # Pinienhain
			for k in rng.randi_range(3, 6):
				_add_item(Gfx.scenery_item(rng, "upine"), "upine", sd * (ROAD_HALF + rng.randf_range(7.0, 28.0)), z - rng.randf_range(0.0, 16.0), "kueste")
			used = 18.0
		elif roll < 0.46:   # Zypressenreihe an einem Weg
			var cx: float = sd * (ROAD_HALF + rng.randf_range(8.0, 14.0))
			for k2 in rng.randi_range(5, 8):
				_add_item(Gfx.scenery_item(rng, "cypress"), "cypress", cx, z - float(k2) * 4.0, "kueste")
			used = 32.0
		elif roll < 0.64:   # Olivenhain hinter einer Trockenmauer
			for k3 in rng.randi_range(6, 10):
				_add_item(Gfx.scenery_item(rng, "olive"), "olive", sd * (ROAD_HALF + 8.0 + float(k3 % 3) * 6.5 + rng.randf_range(-1.0, 1.0)), z - float(k3 / 3) * 6.5, "kueste")
			var wall := Gfx.scenery_item(rng, "drywall")
			_add_item(wall, "drywall", sd * (ROAD_HALF + 5.2), z - float(wall.get_meta("hd")) * 0.5, "kueste")
			used = 22.0
		elif roll < 0.80:   # Villa mit Zypressen
			var v := Gfx.scenery_item(rng, "villa")
			_face_road(v, sd)
			var vx: float = sd * (ROAD_HALF + rng.randf_range(11.0, 18.0) + float(v.get_meta("hw")))
			_add_item(v, "villa", vx, z - float(v.get_meta("hd")) * 0.5, "kueste")
			for k4 in 2:
				_add_item(Gfx.scenery_item(rng, "cypress"), "cypress", vx, z + 2.0 - float(k4) * (float(v.get_meta("hd")) + 4.0), "kueste")
			used = float(v.get_meta("hd")) + 8.0
		else:   # Agaven und Felsen am Straßenrand
			for k5 in rng.randi_range(3, 6):
				var kk := "agave" if rng.randf() < 0.6 else "rock"
				_add_item(Gfx.scenery_item(rng, kk), kk, sd * (ROAD_HALF + rng.randf_range(4.0, 9.0)), z - rng.randf_range(0.0, 10.0), "kueste")
			used = 12.0
		z -= used + rng.randf_range(2.0, 6.0)
	# --- Land: Fischerdorf (bunte, schmale Häuser dicht an dicht, dahinter eine zweite, höhere Reihe)
	for row in 2:
		z = -rng.randf_range(0.0, 4.0)
		while z > -190.0:
			var h := Gfx.scenery_item(rng, "fisher")
			_face_road(h, sd)
			var hd := float(h.get_meta("hd"))
			var front := ROAD_HALF + (6.0 if row == 0 else 16.0)
			if row == 1:
				h.scale.y = 1.3
			_add_item(h, "fisher", sd * (front + float(h.get_meta("hw"))), z - hd * 0.5, "hafen")
			z -= hd + rng.randf_range(0.0, 0.6 if row == 0 else 3.0)
	# --- Meer: Boote, Felsen, Leuchtturm
	z = -rng.randf_range(0.0, 20.0)
	while z > -190.0:
		var r2 := rng.randf()
		if r2 < 0.35:
			_add_sea_item(Gfx.scenery_item(rng, "sailboat"), "sailboat", ROAD_HALF + rng.randf_range(70.0, 170.0), z, "")
		elif r2 < 0.6:
			var rk := Gfx.scenery_item(rng, "rock")
			rk.scale *= rng.randf_range(3.0, 6.0)
			_add_sea_item(rk, "rock", ROAD_HALF + rng.randf_range(55.0, 140.0), z, "", -1.5)
		z -= rng.randf_range(14.0, 30.0)
	z = -rng.randf_range(0.0, 10.0)
	while z > -190.0:   # Fischerboote vor dem Dorf
		_add_sea_item(Gfx.scenery_item(rng, "boat"), "boat", ROAD_HALF + rng.randf_range(50.0, 90.0), z, "hafen")
		z -= rng.randf_range(10.0, 22.0)
	if rng.randf() < 0.7:
		var lh := Gfx.scenery_item(rng, "lighthouse")
		lh.rotation.y = PI
		_add_item(lh, "lighthouse", ROAD_HALF + 6.8, -rng.randf_range(40.0, 160.0), "kueste")


## Meer mitführen: feste absolute Höhe, Wellen laufen mit der gefahrenen Strecke.
func _update_sea() -> void:
	if sea == null:
		sea = Coast.sea()
		host.add_child(sea)
	sea.position = Vector3(0.0, sea_y(), -800.0)
	var m := Coast.sea_mat()
	var env: Environment = host.get_world_3d().environment
	if m != null and env != null:
		m.set_shader_parameter("haze_c", env.fog_light_color)
		m.set_shader_parameter("wet", 1.0 if Gfx.rain else 0.0)
		m.set_shader_parameter("course_distance", host.distance)
		m.set_shader_parameter("fine_detail", Cfg.f("render_scale") >= 0.8)


# ---------------------------------------------------------------- Herbstwald und Weinberge
const WINE_FIRST := 450.0        # Herbst: erster Weinberg
const WINE_PERIOD := 1100.0      # danach alle 1100 m ...
const WINE_LEN := 450.0          # ... 450 m Weinberge mit Winzerhäusern, dazwischen bunter Herbstwald


static func wine_at(s: float) -> bool:
	return s >= WINE_FIRST and fposmod(s - WINE_FIRST, WINE_PERIOD) < WINE_LEN


## Herbst: zwei Schichten im 196-m-Ring. "herbstwald": dichte Gruppen bunter Laubbäume, dazwischen Fichten und Birken,
## Laubhaufen, Büsche und Felsen, selten eine Wegkapelle. "weinberg": Rebzeilen-Blöcke, Lesekisten und Fässer,
## Winzerhäuser in Fachwerk, einzelne Bäume am Weg.
func _build_autumn_scenery() -> void:
	for side in [-1.0, 1.0]:
		var sd: float = side
		# --- Herbstwald
		var z := -rng.randf_range(0.0, 6.0)
		while z > -190.0:
			var roll := rng.randf()
			var used := 10.0
			if roll < 0.62:   # Baumgruppe
				var cx: float = sd * (ROAD_HALF + rng.randf_range(7.0, 16.0))
				for k in rng.randi_range(5, 9):
					var kind := "atree" if rng.randf() < 0.75 else ("pine" if rng.randf() < 0.6 else "birch")
					var t := Gfx.scenery_item(rng, kind)
					_add_item(t, kind, cx + sd * rng.randf_range(-3.0, 12.0), z - rng.randf_range(0.0, 16.0), "herbstwald")
				used = 18.0
			elif roll < 0.82:   # Laub, Büsche und Felsen am Straßenrand
				for k2 in rng.randi_range(2, 4):
					var kk := "leaves" if rng.randf() < 0.6 else ("bush" if rng.randf() < 0.6 else "rock")
					_add_item(Gfx.scenery_item(rng, kk), kk, sd * (ROAD_HALF + rng.randf_range(4.0, 9.0)), z - rng.randf_range(0.0, 10.0), "herbstwald")
				used = 12.0
			elif roll < 0.88:   # Wegkapelle
				var ch := Gfx.scenery_item(rng, "chapel")
				_face_road(ch, sd)
				_add_item(ch, "chapel", sd * (ROAD_HALF + 9.0), z - 3.0, "herbstwald")
				_add_item(Gfx.scenery_item(rng, "atree"), "atree", sd * (ROAD_HALF + 14.0), z - 8.0, "herbstwald")
				used = 14.0
			else:   # einzelner großer Baum
				var big := Gfx.scenery_item(rng, "atree")
				big.scale *= 1.35
				_add_item(big, "atree", sd * (ROAD_HALF + rng.randf_range(7.0, 11.0)), z, "herbstwald")
				used = 9.0
			z -= used + rng.randf_range(1.0, 5.0)
		# --- Weinberg: zwei Reihen Rebzeilen-Blöcke
		for row in 2:
			z = -rng.randf_range(0.0, 3.0)
			while z > -190.0:
				var v := Gfx.scenery_item(rng, "vines")
				_add_item(v, "vines", sd * (ROAD_HALF + (14.5 if row == 0 else 34.0)), z - 10.5, "weinberg")
				z -= 21.0 + rng.randf_range(0.0, 1.5)
		# Lesekisten, Fässer, Winzerhäuser und Bäume am Weg
		z = -rng.randf_range(0.0, 10.0)
		while z > -190.0:
			var r2 := rng.randf()
			if r2 < 0.35:
				_add_item(Gfx.scenery_item(rng, "crates"), "crates", sd * (ROAD_HALF + 4.5), z, "weinberg")
				z -= 14.0
			elif r2 < 0.55:
				var br := Gfx.scenery_item(rng, "barrels")
				br.rotation.y = PI * 0.5
				_add_item(br, "barrels", sd * (ROAD_HALF + 4.8), z, "weinberg")
				z -= 12.0
			elif r2 < 0.75:   # Winzerhaus oben am Weinberg (hinter den Rebzeilen)
				var hs := Gfx.scenery_item(rng, "fhouse")
				_face_road(hs, sd)
				_add_item(hs, "fhouse", sd * (ROAD_HALF + 44.0 + float(hs.get_meta("hw"))), z - float(hs.get_meta("hd")) * 0.5, "weinberg")
				z -= 10.0
			else:
				_add_item(Gfx.scenery_item(rng, "atree"), "atree", sd * (ROAD_HALF + 4.8), z, "weinberg")
				z -= 10.0
	_build_forest_backdrop()
