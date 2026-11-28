extends RefCounted
## Straße und Umgebung: Straßenstücke, Bewuchs und Häuser je Umgebung (Wald, Wüste, Schnee, Stadt, Alpen),
## Schilder mit Sprüchen und das Mitlaufen aller Teile beim Fahren.
## Aus main.gd herausgelöst. `host` ist der Main-Node (liefert Kurven/Höhen, distance, add_child, make_box).

const Gfx := preload("res://gfx.gd")
const Cfg := preload("res://cfg.gd")

var host   # Main-Node (untypisiert: Zustand wird dynamisch gelesen)
var rng: RandomNumberGenerator
var ROAD_HALF: float
var SEG_LEN: float
var SEG_COUNT: int

var segments: Array[Node3D] = []
var grass: Array[Node3D] = []
var scenery: Array[Node3D] = []
var sign_spots: Array[Vector2] = []
var sign_pool: Array[Node3D] = []


func _init(h) -> void:
	host = h
	rng = h.rng
	ROAD_HALF = h.ROAD_HALF
	SEG_LEN = h.SEG_LEN
	SEG_COUNT = h.SEG_COUNT


func build_road() -> void:
	# Tiefe Grundfläche, damit man in Senken nicht ins Leere schaut.
	var base_col: Color = (Color(0.40, 0.46, 0.60) if Gfx.night else Color(0.85, 0.88, 0.93)) if Gfx.biome == 2 else ((Color(0.06, 0.07, 0.12) if Gfx.night else Color(0.40, 0.41, 0.44)) if Gfx.biome == 3 else ((Color(0.05, 0.08, 0.10) if Gfx.night else Color(0.25, 0.38, 0.14)) if Gfx.biome == 4 else (Color(0.05, 0.08, 0.12) if Gfx.night else (Color(0.62, 0.48, 0.30) if Gfx.biome == 1 else Color(0.15, 0.21, 0.11)))))
	if Gfx.rain:   # nass: dunkler, wie die Bodenstücke davor (Gfx.ground_mat), sonst leuchtet der Horizont
		base_col = Color(base_col.r * 0.70, base_col.g * 0.70, base_col.b * 0.72)
	if Gfx.tod == Gfx.TOD_EVENING and not Gfx.rain:   # tiefe Sonne färbt den Boden wärmer und dunkler
		base_col = Color(base_col.r * 0.85, base_col.g * 0.72, base_col.b * 0.66)
	var base = host.make_box(Vector3(4000.0 if Gfx.sky3d else 900.0, 0.1, 4000.0 if Gfx.sky3d else 900.0), base_col, Vector3(0, -40.0, -150))
	base.material_override.metallic_specular = 0.0   # kein Glanz: sonst spiegelt der Boden am Horizont den dunklen Himmel
	host.add_child(base)
	# Die Straße besteht aus Stücken, die einzeln Kurven und Hügeln folgen.
	for i in SEG_COUNT:
		var z := 16.0 - i * SEG_LEN
		var gnode := Gfx.make_ground_piece(SEG_LEN, i)
		gnode.position = Vector3(0, 0, z)
		host.add_child(gnode)
		grass.append(gnode)

		var seg := Gfx.make_road_piece(SEG_LEN, ROAD_HALF, i)
		seg.position = Vector3(0, 0, z)
		host.add_child(seg)
		segments.append(seg)


## Bewuchsdichte: ein Teil der Pflanzen wird weggelassen, wenn die Dichte unter 1 liegt.
func _skip_plant(kind: String) -> bool:
	var dens := Cfg.f("plant_density")
	if dens >= 0.999:
		return false
	if not (kind in ["pine", "leaf", "birch", "spine", "bush", "fern"]):
		return false
	return rng.randf() > dens


func _build_desert_scenery() -> void:
	# Wüste: lockere Gruppen aus Kakteen, Dornbüschen und roten Felsen, weit hinten Tafelberge.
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


## Stadt: zwei Häuserzeilen (vorn niedrig, dahinter Hochhäuser), Laternen und Straßenbäume am Rand.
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
		# zweite Reihe: Hochhäuser weiter hinten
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
		# Laternen am Straßenrand (Arm zeigt zur Straße), dazwischen Bäume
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
			# Gehweg-Möbel: Hydrant, Bank oder Mülleimer, selten eine Bushaltestelle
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


## Alpen: Fichtengruppen, Almwiesen mit Kühen und Blumen, Hütten, Felswände und Findlinge.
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
				if kind == "chalet":   # Giebelseite mit Balkon zur Straße
					item.rotation.y = (PI * 0.5 if sd < 0.0 else -PI * 0.5) + rng.randf_range(-0.2, 0.2)
				item.set_meta("bx", px)
				item.set_meta("kind", kind)
				item.position = Vector3(px, 0, fposmod(z + o.y, 196.0) - 196.0)
				host.add_child(item)
				scenery.append(item)
			if rng.randf() < Gfx.ALPINE_FOGBANK_CHANCE:   # Nebelbank im Talgrund
				var fitem := Gfx.scenery_item(rng, "fogbank")
				var fpx: float = sd * (ROAD_HALF + rng.randf_range(3.0, 12.0))
				fitem.set_meta("bx", fpx)
				fitem.set_meta("kind", "fogbank")
				fitem.position = Vector3(fpx, 0, fposmod(z + rng.randf_range(-6.0, 6.0), 196.0) - 196.0)
				host.add_child(fitem)
				scenery.append(fitem)
			z -= rng.randf_range(7.0, 17.0) + radius * 0.4


## Schnee: verschneite Fichtenwälder, weiße Felsen, kahle Büsche, dazwischen freie Flächen.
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
		var dz := absf(fposmod(pz - sp.y + 98.0, 196.0) - 98.0)
		if absf(px - sp.x) < 8.0 and dz < 7.0:
			return true
	return false


func _make_sign(px: float, pos: Vector3, visible_now: bool) -> Node3D:
	var item := Gfx.scenery_item(rng, "sign")
	item.set_meta("bx", px)
	item.set_meta("sign", true)
	Gfx.apply_ring_fade(item)
	item.position = pos
	item.visible = visible_now
	host.add_child(item)
	return item


func _place_signs() -> void:
	var side := -1.0 if rng.randf() < 0.5 else 1.0
	for i in 2:
		var pz: float = -(45.0 + float(i) * 100.0 + rng.randf_range(-10.0, 10.0))
		var px: float = side * (ROAD_HALF + 8.4)   # die großen Schilder stehen weiter außen, sonst ragen sie in die Fahrbahn
		scenery.append(_make_sign(px, Vector3(px, 0, fposmod(pz, 196.0) - 196.0), i == 0))
		sign_spots.append(Vector2(px, pz))
		side = -side
	# Vorrat fertiger Schilder mit verschiedenen Sprüchen: beim Umlaufen wird nur getauscht, nichts neu gebaut
	# (das Erzeugen der Texte mitten im Spiel hat vorher kurze Ruckler verursacht).
	for k in 8:
		sign_pool.append(_make_sign(0.0, Vector3(0.0, 0.0, -50.0), false))


## Beim Umlaufen gegen ein Schild aus dem Vorrat tauschen (anderer Spruch, meist unsichtbar).
func _respawn_sign(i: int, old: Node3D) -> void:
	var k := rng.randi() % sign_pool.size()
	var n: Node3D = sign_pool[k]
	var px: float = old.get_meta("bx")
	old.visible = false
	sign_pool[k] = old
	n.set_meta("bx", px)
	n.position = old.position
	n.visible = rng.randf() < host.SIGN_CHANCE
	scenery[i] = n


func build_scenery() -> void:
	_build_scenery_items()
	for t in scenery:
		if str(t.get_meta("kind", "")) != "slab":   # Waldkulissen verstecken sich im Nebel
			Gfx.apply_ring_fade(t)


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
	# Bewuchs in Gruppen statt einzeln: Wäldchen, Mischgruppen, Felsen mit Büschen, dazwischen freie Wiese.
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
			# Lichtstrahl durch die Bäume
			if not Gfx.night and not Gfx.rain and rng.randf() < 0.22:   # nachts keine Sonnenstrahlen
				var sitem := Gfx.scenery_item(rng, "shaft")
				var spx: float = sd * (ROAD_HALF + rng.randf_range(5.0, 15.0))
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
						continue
					fitem.set_meta("bx", fpx)
					fitem.position = Vector3(fpx, 0, fposmod(fcz + rng.randf_range(-1.8, 1.8), 196.0) - 196.0)
					host.add_child(fitem)
					scenery.append(fitem)
			z -= rng.randf_range(5.0, 11.0) + radius * 0.4
	_build_forest_backdrop()


## Wald in der Tiefe: hinter dem Baumstreifen am Straßenrand steht Wald bis weit nach außen. Je Seite 8 Stücke
## à 24,5 m (zusammen der Ring von 196 m), jedes ein einziges verschmolzenes Mesh aus groben Bäumen.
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


const WALL_BLK := 200.0    # Länge eines Talabschnitts der Alpen
const WALL_RAMP := 60.0    # so lang läuft ein Hang am Ende des Abschnitts aus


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


## Ausprägung (0..1) des Hangs an Streckenposition s auf der Seite side. Zusammenhängende Abschnitte gehen ineinander über.
func _alpine_k(s: float, side: float) -> float:
	var blk := int(floorf(s / WALL_BLK))
	if not _wall_has(blk, side):
		return 0.0
	var loc := s - float(blk) * WALL_BLK
	var kl := 1.0 if _wall_has(blk - 1, side) else clampf(loc / WALL_RAMP, 0.0, 1.0)
	var kr := 1.0 if _wall_has(blk + 1, side) else clampf((WALL_BLK - loc) / WALL_RAMP, 0.0, 1.0)
	var k := minf(kl, kr) * clampf((s - 200.0) / 60.0, 0.0, 1.0)
	return smoothstep(0.0, 1.0, k)


func scroll(dz: float) -> void:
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
		var td := -t.position.z
		t.position.x = float(t.get_meta("bx")) + host.course.bend_at(td)
		t.position.y = host.course.rise_at(td) - 0.3
		if Gfx.biome == 4:   # im Talhang: Bäume und Büsche wachsen am unteren Hang, alles andere verschwindet darin
			var tbx := float(t.get_meta("bx"))
			var kk := _alpine_k(host.distance + td, signf(tbx))
			var vis := true
			if kk > 0.01 and absf(tbx) > 9.9:
				var hh := Gfx.hill_height(absf(tbx)) * kk
				var kd := str(t.get_meta("kind", ""))
				if kd in ["chalet", "cow", "cliff", "sign"] or hh > Gfx.HILL_TREE_LINE:
					vis = false
				else:
					t.position.y += hh - 0.3
			t.visible = vis
