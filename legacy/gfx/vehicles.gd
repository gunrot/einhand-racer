extends RefCounted
## Fahrzeugmodelle, Varianten, Radknoten und gecachte PackedScene-Vorlagen.

const Constants := preload("res://gfx/constants.gd")
const Geometry := preload("res://gfx/geometry.gd")
const Materials := preload("res://gfx/materials.gd")
const Cfg := preload("res://cfg.gd")
const Settings := preload("res://gfx/settings.gd")

static var _cache := {}

static func _traffic_detail() -> int:
	var scale := Cfg.f("render_scale")
	return 0 if scale <= 0.8 else (1 if scale <= 0.9 else 2)


static func _body_col(t: float, sn: float, _y: float) -> Color:
	var sill := smoothstep(-0.45, -0.85, sn)
	var ends := smoothstep(0.10, 0.03, t) + smoothstep(0.90, 0.97, t)
	var d := clampf(maxf(sill, ends * (1.0 if sn < 0.15 else 0.0)), 0.0, 1.0)
	return Color.WHITE.lerp(Color(0.12, 0.12, 0.14), d)


static func _cabin_col(t: float, sn: float, _y: float) -> Color:
	var roof := smoothstep(0.66, 0.86, sn) * smoothstep(0.14, 0.28, t) * smoothstep(0.80, 0.70, t)
	return Color(0.05, 0.08, 0.13).lerp(Color.WHITE, roof)


## Parameter einer Station bei beliebigem z (linear zwischen den Nachbarn, Flags vom vorderen Nachbarn).
static func _station_at(sts: Array, z: float) -> Array:
	for i in range(sts.size() - 1):
		var s0: Array = sts[i]
		var s1: Array = sts[i + 1]
		var z0: float = s0[0]
		var z1: float = s1[0]
		if z >= z0 and z <= z1 and z1 > z0:
			var t := (z - z0) / (z1 - z0)
			return [z, lerpf(float(s0[1]), float(s1[1]), t), lerpf(float(s0[2]), float(s1[2]), t),
				lerpf(float(s0[3]), float(s1[3]), t), lerpf(float(s0[4]), float(s1[4]), t), s0[5], s0[6]]
	return sts[sts.size() - 1]


## Halbes Querschnittsprofil (rechte Seite, von der Bodenmitte über die Seite bis zur Dachmitte).
## Rund geführte Punkte; doppelte Punkte ("d") sorgen für scharfe Farbwechsel bei weicher Schattierung.
static func _half_profile(st: Array, y0: float = -1.0) -> Array:
	var wb: float = st[1]
	var yb: float = st[2]
	var dk: float = st[3]
	var rf: float = st[4]
	var gs: float = st[5]
	var gt: float = st[6]
	var gh := maxf(rf - dk, 0.0)
	var k := smoothstep(0.0, 0.10, gh)
	var kx := smoothstep(0.0, 0.012, gh)   # Breite der Scheiben sofort voll, damit der Scheibenrand unten nicht nach innen knickt
	var kt := smoothstep(0.0, 0.45, gh)   # Scheiben unten breit (Ecken nach außen), oben schmaler wie bei einem echten Auto
	var kp := smoothstep(0.0, 0.30, gh)   # eine gemeinsame Größe für Breite UND Höhe der Scheibenkante: sonst macht der A-Pfosten unten einen Haken
	var top := dk + gh
	var hs := maxf(dk - yb, 0.05)
	if y0 < 0.0:
		y0 = yb
	var cl_top := maxf(y0, yb) + 0.045   # nur ein schmaler dunkler Schwellerstreifen, am Radlauf als dünne Leiste um den Ausschnitt
	var white := Color.WHITE
	var glass := Color(0.15, 0.21, 0.29)
	var under := Color(0.07, 0.07, 0.08)
	var clad := Color(0.16, 0.16, 0.18)
	var frame := Color(0.10, 0.10, 0.11)
	var f_s := gs >= 1.5   # Rahmen-Station: nur dort Rahmen, wo sich das jeweilige Glas wirklich ändert
	var f_t := gt >= 1.5
	var gse := gs - 2.0 if gs >= 1.5 else gs
	var gte := gt - 2.0 if gt >= 1.5 else gt
	var fr := white.lerp(frame, gse)
	var gl := white.lerp(frame if f_s else glass, gse)
	var rc := white.lerp(frame if f_t else glass, gte)
	var fr_side := white.lerp(frame, maxf(gse, gte)) if absf(gse - gte) > 0.01 else rc
	if gse > 0.5 and gte > 0.5:
		fr_side = white   # Front-/Heckscheibe und Seitenfenster: dazwischen eine lackierte A-/C-Säule
	var sx := lerpf(0.86, 0.84, k)
	var sy := dk + lerpf(0.015, 0.0, k)
	var pa := Vector2(wb * lerpf(0.76, 0.70, kp), lerpf(dk + 0.055, dk + gh * 0.89, kp))   # Ende des Seitenglases
	var pb := Vector2(wb * lerpf(0.72, 0.645, kp), lerpf(dk + 0.065, dk + gh * 0.94, kp))   # Anfang des Dach-/Frontglases
	var frame_edge := white.lerp(frame, maxf(gse, gte))   # schmale dunkle Dichtung beidseitig der lackierten Säule
	var pts := [
		[0.0, yb, under],
		[wb * 0.80, yb, under],
		[wb * 0.95, yb + hs * 0.08, under],
		[wb * 0.95, yb + hs * 0.08, clad if yb + hs * 0.08 <= cl_top else white],
		[wb * 0.995, yb + hs * 0.25, clad if yb + hs * 0.25 <= cl_top else white],
		[wb, yb + hs * 0.42, clad if yb + hs * 0.42 <= cl_top else white],
		[wb, yb + hs * 0.42, white],
		[wb * 0.985, yb + hs * 0.82, white],
		[wb * 0.95, yb + hs * 0.95, white],
		[wb * sx, sy, white],
		[wb * sx, sy, fr],
		[lerpf(wb * sx, wb * lerpf(0.80, 0.74, kp), 0.09), lerpf(sy, lerpf(dk + 0.045, dk + gh * 0.40, kp), 0.09), fr],
		[lerpf(wb * sx, wb * lerpf(0.80, 0.74, kp), 0.09), lerpf(sy, lerpf(dk + 0.045, dk + gh * 0.40, kp), 0.09), gl],
		[wb * lerpf(0.80, 0.74, kp), lerpf(dk + 0.045, dk + gh * 0.40, kp), gl],
		[wb * lerpf(0.76, 0.70, kp), lerpf(dk + 0.055, dk + gh * 0.89, kp), gl],
		[pa.x, pa.y, frame_edge],
		[lerpf(pa.x, pb.x, 0.22), lerpf(pa.y, pb.y, 0.22), frame_edge],
		[lerpf(pa.x, pb.x, 0.22), lerpf(pa.y, pb.y, 0.22), fr_side],
		[lerpf(pa.x, pb.x, 0.78), lerpf(pa.y, pb.y, 0.78), fr_side],
		[lerpf(pa.x, pb.x, 0.78), lerpf(pa.y, pb.y, 0.78), frame_edge],
		[pb.x, pb.y, frame_edge],
		[pb.x, pb.y, rc],
		[wb * lerpf(0.30, 0.52, kx), lerpf(dk + 0.075, top - 0.008, k), rc],
		[wb * lerpf(0.14, 0.28, kx), lerpf(dk + 0.08, top + 0.012, k), rc],
		[0.0, lerpf(dk + 0.082, top + 0.016, k), rc],
	]
	return pts


## Rundet die Silhouette: zwischen den Stationen werden Zwischenstationen mit weich verlaufenden Werten
## (Breite, Unterkante, Haube, Dach) eingefügt. Doppelte z-Werte bleiben harte Absätze (Scheibenwechsel).
static func _smooth_stations(stations: Array) -> Array:
	var n := stations.size()
	var out: Array = []
	for i in range(n - 1):
		var a: Array = stations[i]
		var b: Array = stations[i + 1]
		out.append(a)
		var za: float = a[0]
		var zb: float = b[0]
		var gap := zb - za
		if gap < 0.12:
			continue
		var steps := clampi(int(round(gap / 0.07)), 2, 12)   # dichter unterteilt: Rahmen- und Glaskanten laufen sonst als Polygonzug mit Knicken
		var has_prev := i > 0 and za - float((stations[i - 1] as Array)[0]) > 0.015
		var has_next := i + 2 < n and float((stations[i + 2] as Array)[0]) - zb > 0.015
		for q in range(1, steps):
			var u := float(q) / float(steps)
			var vals := [0.0, 0.0, 0.0, 0.0]
			for k in 4:
				var idx := k + 1
				var p0: float = a[idx]
				var p1: float = b[idx]
				var d := p1 - p0
				var m0 := 0.0
				var m1 := 0.0
				if has_prev:
					var pp: Array = stations[i - 1]
					var dl: float = (p0 - float(pp[idx])) / (za - float(pp[0]))
					var dc := d / gap
					if dl * dc > 0.0:
						m0 = 2.0 * dl * dc / (dl + dc)
				if has_next:
					var pn: Array = stations[i + 2]
					var dr: float = (float(pn[idx]) - p1) / (float(pn[0]) - zb)
					var dc2 := d / gap
					if dr * dc2 > 0.0:
						m1 = 2.0 * dr * dc2 / (dr + dc2)
				var u2 := u * u
				var u3 := u2 * u
				vals[k] = (2.0 * u3 - 3.0 * u2 + 1.0) * p0 + (u3 - 2.0 * u2 + u) * m0 * gap + (-2.0 * u3 + 3.0 * u2) * p1 + (u3 - u2) * m1 * gap
			out.append([lerpf(za, zb, u), vals[0], vals[1], vals[2], vals[3], a[5], a[6]])
	out.append(stations[n - 1])
	return out


## Fensterrahmen entlang der Länge: Wo an einem z-Wert das Glas beginnt oder endet, kommt ein schmales
## dunkles Band (Rahmen/Säule) davor oder dahinter. Rahmen-Stationen tragen Flags + 2.
static func _add_frames(sts: Array, width: float = 0.018) -> Array:
	var out: Array = []
	var n := sts.size()
	var i := 0
	var w := width
	while i < n:
		var a: Array = sts[i]
		if i + 1 < n and absf(float((sts[i + 1] as Array)[0]) - float(a[0])) < 0.015:
			var b: Array = sts[i + 1]
			var sa := float(a[5]) + float(a[6])
			var sb := float(b[5]) + float(b[6])
			if absf(sa - sb) > 0.01 or float(a[5]) != float(b[5]) or float(a[6]) != float(b[6]):
				var z: float = a[0]
				var uf: float = float(a[5])
				if float(a[5]) != float(b[5]):
					uf = maxf(float(a[5]), float(b[5])) + 2.0
				var ut: float = float(a[6])
				if float(a[6]) != float(b[6]):
					ut = maxf(float(a[6]), float(b[6])) + 2.0
				if sb >= sa:   # Glas beginnt: Rahmen dahinter
					var zn := z + w
					if i + 2 < n:
						zn = minf(zn, z + 0.45 * (float((sts[i + 2] as Array)[0]) - z))
					out.append(a)
					out.append([z, b[1], b[2], b[3], b[4], uf, ut])
					var m := _station_at(sts, zn)
					out.append([zn, m[1], m[2], m[3], m[4], uf, ut])
					out.append([zn, m[1], m[2], m[3], m[4], b[5], b[6]])
				else:   # Glas endet: Rahmen davor
					var zp := z - w
					if i > 0:
						zp = maxf(zp, z - 0.45 * (z - float((sts[i - 1] as Array)[0])))
					var m2 := _station_at(sts, zp)
					out.append([zp, m2[1], m2[2], m2[3], m2[4], a[5], a[6]])
					out.append([zp, m2[1], m2[2], m2[3], m2[4], uf, ut])
					out.append([z, a[1], a[2], a[3], a[4], uf, ut])
					out.append(b)
				i += 2
				continue
		out.append(a)
		i += 1
	return out


## Karosserie: runde Querschnitte entlang der Länge, Radausschnitte, Enden als abgerundete Kappen.
## Stationen: [z, halbe Breite, Unterkante, Höhe Motorhaube/Kofferraum, Dachhöhe, Seitenfenster, Front-/Heckscheibe]
## Tieferlegung aller Karosserien (lokale Einheiten, mal CAR_SCALE ca. 8 cm): weniger Bodenfreiheit.
const RIDE_DROP := 0.055
## Räder weiter außen: Reifenflanke bündig mit der Karosserie.
const WHEEL_X := 0.82


static func _car_loft(mb: Geometry.MB, stations: Array, lid: Array = [], player_body: bool = false, is_van: bool = false) -> void:
	# Zusatzstationen für die Radausschnitte
	var sts: Array = _smooth_stations(stations)
	sts = _add_frames(sts, 0.024 if player_body else 0.018)
	for wz in [-Constants.WHEEL_Z, Constants.WHEEL_Z]:
		for dz in [-0.36, -0.345, -0.31, -0.25, -0.17, -0.09, 0.0, 0.09, 0.17, 0.25, 0.31, 0.345, 0.36]:
			var z: float = wz + dz
			var near := false
			for s in sts:
				if absf(float(s[0]) - z) < 0.015:
					near = true
			if near:
				continue
			var ns := _station_at(sts, z)
			var at := sts.size()
			for i in sts.size():
				if float(sts[i][0]) > z:
					at = i
					break
			sts.insert(at, ns)
	var rings := []
	var colrings := []
	var hps := []   # Profile je Station, für die Kofferraum-Fugen
	for st in sts:
		var s: Array = (st as Array).duplicate()
		s[2] = float(s[2]) - RIDE_DROP   # tiefergelegt: Schweller dicht über der Straße
		var z: float = s[0]
		var yb: float = s[2]
		for wz in [-Constants.WHEEL_Z, Constants.WHEEL_Z]:
			var dz := absf(z - float(wz))
			if dz < Constants.ARCH_R:
				yb = maxf(yb, Constants.WHEEL_R + sqrt(Constants.ARCH_R * Constants.ARCH_R - dz * dz))
		var y_orig: float = s[2]
		s[2] = minf(yb, float(s[3]) - 0.06)
		var hp := _half_profile(s, y_orig)
		_player_glazing(hp, s, player_body)
		_shoulder_and_hips(hp, s, y_orig, z, player_body, is_van)
		# Keep the central floor low. Only the outer wheelhouse rises over
		# the tyre; lifting the whole ring produced a hollow, SUV-like belly.
		hp[0][1] = y_orig
		hp[1][0] = float(s[1]) * 0.64
		hp[1][1] = y_orig
		hp.insert(2, [float(s[1]) * 0.64, float(s[2]), Color(0.035, 0.04, 0.045)])
		var ring := []
		var cr := []
		for q in hp.size():
			var pt: Array = hp[q]
			ring.append(Vector3(pt[0], pt[1], z))
			cr.append(pt[2])
		for q in range(hp.size() - 2, 0, -1):
			var pt2: Array = hp[q]
			ring.append(Vector3(-float(pt2[0]), pt2[1], z))
			cr.append(pt2[2])
		rings.append(ring)
		colrings.append(cr)
		hps.append([z, hp, float(s[1]), float(s[3])])
	# Abgerundete Enden: Ringe schrumpfen zu einem Punkt
	# Painted bumper caps must not inherit the underside's dark wedges.
	for end in [0, colrings.size() - 1]:
		for i in colrings[end].size(): colrings[end][i] = Color.WHITE
	mb.add_grid(rings, colrings)
	_end_cap(mb, rings[0], colrings[0], -1.0)
	_end_cap(mb, rings[rings.size() - 1], colrings[colrings.size() - 1], 1.0)
	if lid.size() == 2:
		_trunk_lid(mb, sts, hps, float(lid[0]), float(lid[1]))


## Kofferraumdeckel: dünne dunkle Fugen quer an der Scharnierkante (z_h) und links/rechts bis zum Heck (z_e),
## dicht über der Karosserie, folgen dem Querschnitt der Station.
static func _trunk_lid(mb: Geometry.MB, sts: Array, hps: Array, z_h: float, z_e: float) -> void:
	var dark := Color(0.03, 0.03, 0.04)
	var lift := Vector3(0.0, 0.012, 0.0)
	var hw := 0.011
	for sgn in [-1.0, 1.0]:
		var ra := []
		var rb := []
		for e in hps:
			var z: float = e[0]
			if z < z_h or z > z_e:
				continue
			var wb: float = e[2]
			var dk: float = e[3]
			for pt in e[1]:
				if absf(float(pt[0]) - wb * 0.76) < 1e-4 and float(pt[1]) > dk + 0.04:
					var p := Vector3(sgn * float(pt[0]), float(pt[1]), z) + lift
					ra.append(p + Vector3(-sgn * hw, 0.0, 0.0))
					rb.append(p + Vector3(sgn * hw, 0.0, 0.0))
					break
		if ra.size() > 1:
			var cc := []
			for i in ra.size():
				cc.append(dark)
			mb.add_grid([ra, rb], [cc, cc.duplicate()], false, false, Vector3(0, 0.3, (z_h + z_e) * 0.5))
	# Querfuge an der Scharnierkante
	var m := _station_at(sts, z_h)
	var hp := _half_profile(m)
	var wbm: float = m[1]
	var dkm: float = m[3]
	var half := []
	for pt in hp:
		if float(pt[0]) <= wbm * 0.78 + 1e-4 and float(pt[1]) >= dkm + 0.04:
			if half.is_empty() or absf(float(pt[0]) - float((half[half.size() - 1] as Vector2).x)) > 1e-4 or absf(float(pt[1]) - float((half[half.size() - 1] as Vector2).y)) > 1e-4:
				half.append(Vector2(pt[0], pt[1]))
	var full := []
	for i in range(half.size()):
		full.append(Vector2(-(half[i] as Vector2).x, (half[i] as Vector2).y))
	full.reverse()
	for i in range(1, half.size()):
		full.append(half[i])
	var rfa := []
	var rfb := []
	var cf := []
	for v in full:
		var p2 := Vector3((v as Vector2).x, (v as Vector2).y, z_h) + lift
		rfa.append(p2 + Vector3(0, 0, -hw))
		rfb.append(p2 + Vector3(0, 0, hw))
		cf.append(dark)
	if rfa.size() > 1:
		mb.add_grid([rfa, rfb], [cf, cf.duplicate()], false, false, Vector3(0, 0.3, z_h))


## Schulterlinie und Hüftschwung im halben Profil (nach dem Glas, vor dem Unterboden):
## - zwei dicht beieinander liegende Punkte knapp unter der Gürtellinie ergeben eine scharfe Lichtkante,
##   darüber neigt sich die Flanke nach innen (Tumblehome);
## - an den Rädern wird die Seitenwand breiter (hinten mehr als vorn), die Tür bleibt schmal.
const HIP_REAR := 0.045
const HIP_FRONT := 0.022
const HIP_LEN := 0.45


static func hip_at(z: float, player_body: bool = false) -> float:
	var rear := (HIP_REAR + (0.01 if player_body else 0.0)) * exp(-pow((z - Constants.WHEEL_Z) / HIP_LEN, 2.0))
	var front := HIP_FRONT * exp(-pow((z + Constants.WHEEL_Z) / HIP_LEN, 2.0))
	return rear + front


static func _shoulder_and_hips(hp: Array, st: Array, y_orig: float, z: float, player_body: bool, is_van: bool) -> void:
	var wb: float = st[1]
	var dk: float = st[3]
	var crease := maxf(y_orig + maxf(dk - y_orig, 0.05) * 0.80, float(hp[6][1]) + 0.02)
	crease = minf(crease, dk - 0.03)
	var white := Color.WHITE
	hp[7] = [wb, crease, hp[7][2]]
	hp.insert(8, [wb * 0.992, crease + 0.012, white])
	hp[9] = [wb * 0.93, maxf(float(hp[9][1]), crease + 0.05), hp[9][2]]
	if is_van:
		return
	var f := (wb + hip_at(z, player_body)) / wb
	for i in range(1, 9):
		hp[i][0] = float(hp[i][0]) * f


## Abgerundetes Ende (Front/Heck) als Viertel-Superellipse: das Profil schrumpft zum Schwerpunkt und rückt dabei
## nach außen (dir = -1 vorn, +1 hinten). Die Normalen werden ausgerechnet statt aus den Dreiecken gemittelt:
## so bleibt die Rundung ohne Facetten. Den Abschluss bildet eine flache Stirnfläche (Fächer mit Normale ±z).
const CAP_ANGLES := [0.0, 22.0, 44.0, 64.0, 80.0]
const CAP_DEPTH := 0.10
const CAP_P := 4.0


static func _end_cap(mb: Geometry.MB, ring: Array, cols: Array, dir: float) -> void:
	var n := ring.size()
	var cy := 0.0
	for p in ring:
		cy += (p as Vector3).y
	cy /= float(n)
	var z0: float = (ring[0] as Vector3).z
	var axis := Vector3(0, 0, dir)
	var centre := Vector3(0, cy, z0)
	# Seitliche Normale je Profilpunkt aus den Nachbarn (doppelte Punkte überspringen)
	var lat := []
	for i in n:
		var p: Vector3 = ring[i]
		var a: Vector3 = p
		var b: Vector3 = p
		for k in range(1, n):
			a = ring[(i - k + n) % n]
			if a.distance_to(p) > 1e-4: break
		for k in range(1, n):
			b = ring[(i + k) % n]
			if b.distance_to(p) > 1e-4: break
		var t := b - a
		var nl := Vector3(t.y, -t.x, 0.0).normalized()
		if nl.dot(Vector3(p.x, p.y - cy, 0.0)) < 0.0:
			nl = -nl
		lat.append(nl)
	var rows := []   # je Ring: [Punkte, Normalen]
	for ang in CAP_ANGLES:
		var th := deg_to_rad(float(ang))
		var sc := pow(cos(th), 2.0 / CAP_P)
		var dz := pow(sin(th), 2.0 / CAP_P) * CAP_DEPTH
		var pts := PackedVector3Array()
		var nrm := PackedVector3Array()
		for i in n:
			var p: Vector3 = ring[i]
			pts.append(Vector3(p.x * sc, cy + (p.y - cy) * sc, z0 + dir * dz))
			nrm.append(((lat[i] as Vector3) * cos(th) + axis * sin(th)).normalized())
		rows.append([pts, nrm])
	var last: PackedVector3Array = (rows[rows.size() - 1] as Array)[0]
	var face_z := last[0].z
	var tip := Vector3(0, cy, face_z)
	for r in range(rows.size() - 1):
		var p0: PackedVector3Array = rows[r][0]
		var n0: PackedVector3Array = rows[r][1]
		var p1: PackedVector3Array = rows[r + 1][0]
		var n1: PackedVector3Array = rows[r + 1][1]
		for i in n:
			var j := (i + 1) % n
			var ci: Color = cols[i]
			var cj: Color = cols[j]
			_cap_tri(mb, [p0[i], p1[i], p1[j]], [n0[i], n1[i], n1[j]], [ci, ci, cj])
			_cap_tri(mb, [p0[i], p1[j], p0[j]], [n0[i], n1[j], n0[j]], [ci, cj, cj])
	# flache Stirnfläche: eigene Punkte mit Normale entlang der Achse (harte, saubere Kante)
	for i in n:
		var j := (i + 1) % n
		_cap_tri(mb, [last[i], last[j], tip], [axis, axis, axis], [cols[i], cols[j], cols[i]])


## Dreieck mit vorgegebenen Normalen, im Uhrzeigersinn von außen (Godot-Vorderseite).
static func _cap_tri(mb: Geometry.MB, p: Array, nr: Array, c: Array) -> void:
	var a: Vector3 = p[0]
	var b: Vector3 = p[1]
	var d: Vector3 = p[2]
	var face := (b - a).cross(d - a)
	if face.length_squared() < 1e-12:
		return
	var avg: Vector3 = (nr[0] as Vector3) + (nr[1] as Vector3) + (nr[2] as Vector3)
	var order := [0, 1, 2] if face.dot(avg) < 0.0 else [0, 2, 1]
	for k in order:
		mb.verts.append(p[k])
		mb.norms.append(nr[k])
		mb.cols.append(c[k])
	var base := mb.verts.size() - 3
	mb.idx.append_array([base, base + 1, base + 2])


static func _shrink_ring(ring: Array, f: float, z: float) -> Array:
	var cy := 0.0
	for p in ring:
		cy += (p as Vector3).y
	cy /= float(ring.size())
	var out := []
	for p in ring:
		var v: Vector3 = p
		out.append(Vector3(v.x * f, cy + (v.y - cy) * f, z))
	return out


## Abgerundeter Quader (Superellipsoid): für den Kastenaufbau des Transporters.
static func _rbox(mb: Geometry.MB, half: Vector3, c: Vector3, n: float = 8.0) -> void:
	var e := 2.0 / n
	var rows := []
	var cols := []
	var nr := 16
	var nc := 32
	for i in range(nr + 1):
		var phi := -PI * 0.5 + PI * float(i) / float(nr)
		var sp := sin(phi)
		var cp := cos(phi)
		var z := half.z * signf(sp) * pow(absf(sp), e)
		var sc := pow(absf(cp), e)
		var ring := []
		var cring := []
		for j in nc:
			var th := TAU * float(j) / float(nc)
			var ct := cos(th)
			var st := sin(th)
			ring.append(c + Vector3(half.x * sc * signf(ct) * pow(absf(ct), e), half.y * sc * signf(st) * pow(absf(st), e), z))
			cring.append(Color.WHITE)
		rows.append(ring)
		cols.append(cring)
	mb.add_grid(rows, cols)


## Die Formen jeder Fahrzeugart werden einmal berechnet und dann geteilt.
static func _car_meshes(kind: int, player_body: bool = false) -> Array:
	var key := "car_mesh6_%d_%s" % [kind, player_body]
	if _cache.has(key):
		return _cache[key]
	var body := Geometry.MB.new()
	if player_body:
		_car_loft(body, _player_stations(), [], true)
		var result := [Geometry.weld_normals(body.build()), null, null]
		_cache[key] = result
		return result
	match kind:
		1:   # Sportwagen: flach, breit, lange Haube, Fließheck
			_car_loft(body, [
				[-1.74, 0.72, 0.30, 0.56, 0.56, 0, 0], [-1.56, 0.90, 0.27, 0.76, 0.76, 0, 0],
				[-1.00, 0.95, 0.26, 0.82, 0.82, 0, 0], [-0.52, 0.95, 0.26, 0.86, 0.86, 0, 0],
				[-0.52, 0.95, 0.26, 0.86, 0.86, 1, 1], [-0.08, 0.95, 0.26, 0.88, 1.22, 1, 1],
				[-0.08, 0.95, 0.26, 0.88, 1.22, 1, 0], [0.62, 0.95, 0.26, 0.90, 1.24, 1, 0],
				[0.62, 0.95, 0.26, 0.90, 1.24, 1, 1], [1.32, 0.95, 0.26, 0.92, 0.92, 1, 1],
				[1.32, 0.95, 0.26, 0.92, 0.92, 0, 0], [1.62, 0.93, 0.27, 0.90, 0.90, 0, 0],
				[1.74, 0.80, 0.32, 0.80, 0.80, 0, 0]], [1.40, 1.66])
		2:   # Transporter: Fahrerhaus vorn, dahinter kommt ein Kasten
			_car_loft(body, [
				[-1.74, 0.74, 0.32, 0.60, 0.60, 0, 0], [-1.56, 0.90, 0.28, 0.84, 0.84, 0, 0],
				[-1.32, 0.92, 0.27, 1.03, 1.03, 0, 0], [-1.32, 0.92, 0.27, 1.03, 1.03, 1, 1],
				[-0.72, 0.92, 0.27, 1.05, 1.92, 1, 1], [-0.72, 0.92, 0.27, 1.05, 1.92, 1, 0],
				[-0.40, 0.92, 0.27, 1.06, 1.92, 1, 0], [-0.40, 0.92, 0.27, 1.06, 1.06, 0, 0],
				[1.62, 0.92, 0.27, 1.06, 1.06, 0, 0], [1.74, 0.84, 0.30, 1.00, 1.00, 0, 0]], [], false, true)
		3:   # Kompaktwagen mit steilem Heck (Fließheck, kurze Haube)
			_car_loft(body, [
				[-1.74, 0.72, 0.30, 0.58, 0.58, 0, 0], [-1.56, 0.90, 0.28, 0.80, 0.80, 0, 0],
				[-1.00, 0.93, 0.27, 0.86, 0.86, 0, 0], [-0.85, 0.93, 0.27, 0.88, 0.88, 0, 0],
				[-0.85, 0.93, 0.27, 0.88, 0.88, 1, 1], [-0.30, 0.93, 0.27, 0.90, 1.36, 1, 1],
				[-0.30, 0.93, 0.27, 0.90, 1.36, 1, 0], [0.42, 0.93, 0.27, 0.91, 1.36, 1, 0], [0.42, 0.93, 0.27, 0.91, 1.36, 0, 0],
				[0.50, 0.93, 0.27, 0.92, 1.36, 0, 0], [0.50, 0.93, 0.27, 0.92, 1.36, 1, 0], [1.50, 0.93, 0.27, 0.94, 1.36, 1, 0],
				[1.50, 0.93, 0.27, 0.94, 1.36, 1, 1], [1.64, 0.93, 0.27, 0.94, 0.94, 1, 1],
				[1.64, 0.93, 0.27, 0.94, 0.94, 0, 0], [1.74, 0.84, 0.30, 0.88, 0.88, 0, 0]])
		4:   # kleiner, hoher Rundling
			_car_loft(body, [
				[-1.74, 0.70, 0.30, 0.62, 0.62, 0, 0], [-1.56, 0.88, 0.28, 0.84, 0.84, 0, 0],
				[-1.10, 0.92, 0.27, 0.90, 0.90, 0, 0], [-0.80, 0.92, 0.27, 0.92, 0.92, 0, 0],
				[-0.80, 0.92, 0.27, 0.92, 0.92, 1, 1], [-0.40, 0.92, 0.27, 0.94, 1.50, 1, 1],
				[-0.40, 0.92, 0.27, 0.94, 1.50, 1, 0], [0.30, 0.92, 0.27, 0.95, 1.50, 1, 0], [0.30, 0.92, 0.27, 0.95, 1.50, 0, 0],
				[0.38, 0.92, 0.27, 0.95, 1.50, 0, 0], [0.38, 0.92, 0.27, 0.95, 1.50, 1, 0], [1.05, 0.92, 0.27, 0.96, 1.50, 1, 0],
				[1.05, 0.92, 0.27, 0.96, 1.50, 1, 1], [1.50, 0.92, 0.27, 0.96, 0.96, 1, 1],
				[1.50, 0.92, 0.27, 0.96, 0.96, 0, 0], [1.62, 0.90, 0.28, 0.90, 0.90, 0, 0],
				[1.74, 0.78, 0.32, 0.80, 0.80, 0, 0]])
		_:   # Limousine
			_car_loft(body, [
				[-1.74, 0.72, 0.30, 0.60, 0.60, 0, 0], [-1.56, 0.90, 0.28, 0.78, 0.78, 0, 0],
				[-0.95, 0.93, 0.27, 0.84, 0.84, 0, 0], [-0.60, 0.93, 0.27, 0.88, 0.88, 0, 0],
				[-0.60, 0.93, 0.27, 0.88, 0.88, 1, 1], [-0.02, 0.93, 0.27, 0.90, 1.40, 1, 1],
				[-0.02, 0.93, 0.27, 0.90, 1.40, 1, 0], [0.36, 0.93, 0.27, 0.90, 1.40, 1, 0], [0.36, 0.93, 0.27, 0.90, 1.40, 0, 0],
				[0.44, 0.93, 0.27, 0.90, 1.40, 0, 0], [0.44, 0.93, 0.27, 0.90, 1.40, 1, 0], [0.82, 0.93, 0.27, 0.90, 1.40, 1, 0],
				[0.82, 0.93, 0.27, 0.90, 1.40, 1, 1], [1.22, 0.93, 0.27, 0.90, 0.90, 1, 1],
				[1.22, 0.93, 0.27, 0.90, 0.90, 0, 0], [1.60, 0.93, 0.28, 0.88, 0.88, 0, 0],
				[1.74, 0.80, 0.32, 0.78, 0.78, 0, 0]], [1.30, 1.66])
	var res := [Geometry.weld_normals(body.build()), null, null]
	if kind == 2:
		var cargo := Geometry.MB.new()
		_rbox(cargo, Vector3(0.84, 0.78, 1.11), Vector3(0, 1.40, 0.69), 8.0)
		res[1] = cargo.build()
	_cache[key] = res
	return res


## Separate player proportions keep traffic silhouettes and their cached templates stable.
## Separate side panes, painted roof rails and neutral tinted glass.
static func _player_glazing(profile: Array, station: Array, player_pillar: bool = true) -> void:
	# A shared straight cross-section keeps seals parallel as the cabin tapers.
	# The generic profile used different easing curves for each edge, creating hooks.
	var width: float = station[1]
	var deck: float = station[3]
	var height := maxf(float(station[4]) - deck, 0.0)
	var taper := clampf(height / 0.30, 0.0, 1.0)
	var lower := Vector2(width * 0.84, deck + 0.015)
	var upper := Vector2(width * lerpf(0.76, 0.70, taper), deck + 0.055 + height * 0.78)
	var roof := Vector2(width * lerpf(0.72, 0.645, taper), deck + 0.065 + height * 0.80)
	for i in [9, 10]:
		profile[i][0] = lower.x
		profile[i][1] = lower.y
	for entry in [[11, 0.09], [12, 0.09], [13, 0.45], [14, 1.0], [15, 1.0]]:
		var point := lower.lerp(upper, float(entry[1]))
		profile[entry[0]][0] = point.x
		profile[entry[0]][1] = point.y
	for entry in [[16, 0.22], [17, 0.22], [18, 0.78], [19, 0.78], [20, 1.0], [21, 1.0]]:
		var point := upper.lerp(roof, float(entry[1]))
		profile[entry[0]][0] = point.x
		profile[entry[0]][1] = point.y
	for point in profile:
		var tint: Color = point[2]
		if tint.b - tint.r > 0.07:
			point[2] = Color(0.055, 0.085, 0.13)
	# The strip between side glass and roof belongs to the painted roof rail.
	profile[17][2] = Color.WHITE
	profile[18][2] = Color.WHITE
	# Keep a real black B-pillar between the door and rear quarter pane.
	if player_pillar and float(station[0]) >= 0.25 and float(station[0]) <= 0.34:
		for i in range(10, 17): profile[i][2] = Color(0.045, 0.045, 0.05)

static func _player_stations() -> Array:
	return [
		[-1.74, 0.76, 0.25, 0.59, 0.59, 0, 0], [-1.60, 0.88, 0.24, 0.65, 0.65, 0, 0],
		[-1.35, 0.95, 0.24, 0.73, 0.73, 0, 0], [-0.95, 0.95, 0.24, 0.77, 0.77, 0, 0],
		[-0.62, 0.91, 0.24, 0.80, 0.80, 0, 0], [-0.62, 0.91, 0.24, 0.80, 0.80, 1, 1],
		[-0.12, 0.91, 0.24, 0.82, 1.20, 1, 1], [-0.12, 0.91, 0.24, 0.82, 1.20, 1, 0],
		[0.249, 0.919, 0.24, 0.829, 1.239, 1, 0], [0.25, 0.919, 0.24, 0.829, 1.239, 1, 0],
		[0.34, 0.922, 0.24, 0.832, 1.238, 1, 0], [0.341, 0.922, 0.24, 0.832, 1.238, 1, 0],
		[0.58, 0.93, 0.24, 0.84, 1.22, 1, 0],
		[0.58, 0.93, 0.24, 0.84, 1.22, 1, 1],
		[0.98, 0.951, 0.24, 0.846, 1.00, 1, 1], [0.98, 0.951, 0.24, 0.846, 1.00, 0, 1],
		[1.08, 0.955, 0.24, 0.848, 0.94, 0, 1], [1.08, 0.955, 0.24, 0.848, 0.94, 0, 0],
		[1.28, 0.96, 0.24, 0.85, 0.85, 0, 0], [1.56, 0.94, 0.25, 0.84, 0.84, 0, 0],
		[1.74, 0.84, 0.27, 0.74, 0.74, 0, 0]]

## ---------------------------------------------------------------- Automodelle (Quaternius "Cars", CC0)
## Fertig modellierte Low-Poly-Autos statt der selbst gebauten Karosserien (der Transporter bleibt selbst gebaut).
## Die Modelle werden in das Auto-Koordinatensystem des Spiels umgerechnet (Front bei -z, Länge wie bisher 3,48
## Einheiten vor CAR_SCALE) und bekommen die Spielmaterialien: Lack (pro Auto umfärbbar), dunkles Glas,
## leuchtende Scheinwerfer und die Rücklichter, die beim Bremsen aufleuchten.
const MODEL_DIR := "res://models/cars/%s.fbx"
const MODEL_LENGTH := 3.48
const MODEL_PAINT := ["Orange", "DarkOrange", "White", "Blue", "LightBlue"]


## Welches Modell für Art/Stil? "" = selbst gebautes Auto.
static func model_for(kind: int, style: int, player_body: bool, hunter: bool) -> String:
	if player_body:
		return "g3d/muscle-car"
	if hunter:
		return "g3d/police-car"
	match kind:
		0:
			return "g3d/taxi" if style == 1 else "g3d/compact-car"
		1:
			return "g3d/coupe"
		2:
			return "g3d/delivery-van"
		3:
			return "g3d/station-wagon"
		4:
			return "g3d/rally-car"
	return ""


## Mesh in neue Koordinaten umrechnen (Punkte, Normalen) und je Fläche das passende Spielmaterial setzen.
static func _bake_mesh(src: Mesh, xf: Transform3D, mats: Dictionary) -> ArrayMesh:
	var out := ArrayMesh.new()
	var nb := xf.basis.inverse().transposed()
	for si in src.get_surface_count():
		var arr: Array = src.surface_get_arrays(si)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		arr[Mesh.ARRAY_VERTEX] = xf * v
		if arr[Mesh.ARRAY_NORMAL] != null:
			var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
			for i in n.size():
				n[i] = (nb * n[i]).normalized()
			arr[Mesh.ARRAY_NORMAL] = n
		arr[Mesh.ARRAY_TANGENT] = null
		# Spiegelung (negative Determinante) dreht die Umlaufrichtung: Dreiecke umdrehen
		if xf.basis.determinant() < 0.0 and arr[Mesh.ARRAY_INDEX] != null:
			var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
			for t in range(0, idx.size(), 3):
				var tmp := idx[t + 1]
				idx[t + 1] = idx[t + 2]
				idx[t + 2] = tmp
			arr[Mesh.ARRAY_INDEX] = idx
		if mats.has("_tangents"):   # Modelle mit Normal-Map (grab3d): schon weich, brauchen Tangenten
			var st := SurfaceTool.new()
			st.create_from_arrays(arr)
			st.generate_tangents()
			arr = st.commit_to_arrays()
		else:
			arr = _smooth_surface(arr, SMOOTH_ANGLE)
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var m := src.surface_get_material(si)
		var key := m.resource_name if m != null else ""
		var chosen: Material = mats.get(key, mats.get("_default"))
		if chosen == null and mats.has("_keep"):
			chosen = m
		out.surface_set_material(si, chosen)
	return out


## Weiche Schattierung für die kantigen Modelle: Übergänge bis SMOOTH_ANGLE werden weich, steilere Kanten
## bleiben scharf. Gemittelt wird nach Fläche × Eckwinkel, damit große Flächen (Dach, Haube, Türen) ruhig bleiben.
## Jede Oberfläche (Material) für sich: Grenzen zu Glas, Leuchten, Zierteilen bleiben immer hart.
const SMOOTH_ANGLE := 40.0

static func _smooth_surface(arr: Array, angle_deg: float) -> Array:
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(v.size()))
	var tri_count := idx.size() / 3
	if tri_count == 0:
		return arr
	var limit := cos(deg_to_rad(angle_deg))
	var face_n := PackedVector3Array()
	face_n.resize(tri_count)
	var weight := PackedFloat32Array()   # je Ecke: Fläche × Eckwinkel
	weight.resize(idx.size())
	var groups := {}   # verschweißte Position -> Ecken
	for t in tri_count:
		var p := [v[idx[t * 3]], v[idx[t * 3 + 1]], v[idx[t * 3 + 2]]]
		var cr: Vector3 = (p[2] - p[0]).cross(p[1] - p[0])   # Godot: Vorderseite im Uhrzeigersinn
		var area := cr.length()
		face_n[t] = cr / area if area > 1e-12 else Vector3.UP
		for c in 3:
			var e1: Vector3 = p[(c + 1) % 3] - p[c]
			var e2: Vector3 = p[(c + 2) % 3] - p[c]
			var ang := e1.angle_to(e2) if e1.length_squared() > 1e-14 and e2.length_squared() > 1e-14 else 0.0
			weight[t * 3 + c] = area * ang
			var q: Vector3 = p[c] * 10000.0
			var key := Vector3i(roundi(q.x), roundi(q.y), roundi(q.z))
			if not groups.has(key):
				groups[key] = PackedInt32Array()
			var g: PackedInt32Array = groups[key]
			g.append(t * 3 + c)
			groups[key] = g
	# je Ecke neue Normale; das Netz wird dafür entindiziert (jede Ecke ein eigener Punkt)
	var normals := PackedVector3Array()
	normals.resize(idx.size())
	for key in groups:
		var g: PackedInt32Array = groups[key]
		for corner in g:
			var fn := face_n[corner / 3]
			var sum := Vector3.ZERO
			for other in g:
				var on := face_n[other / 3]
				if fn.dot(on) >= limit:
					sum += on * weight[other]
			normals[corner] = sum.normalized() if sum.length_squared() > 1e-20 else fn
	var out: Array = []
	out.resize(Mesh.ARRAY_MAX)
	var nv := v.size()
	for a in Mesh.ARRAY_MAX:
		if a == Mesh.ARRAY_INDEX or a == Mesh.ARRAY_NORMAL or a == Mesh.ARRAY_TANGENT or arr[a] == null:
			continue
		var src_a = arr[a]
		var per := int(src_a.size() / nv)
		var dst = src_a.duplicate()
		dst.resize(idx.size() * per)
		for i in idx.size():
			for c in per:
				dst[i * per + c] = src_a[idx[i] * per + c]
		out[a] = dst
	out[Mesh.ARRAY_NORMAL] = normals
	return out


static func _model_materials(paint: Material, tail: Material, keep_body_colors: bool) -> Dictionary:
	var glass := Materials.glass_mat()
	var trim := Materials.shared("model_trim", Color(0.10, 0.10, 0.11), 0.2, 0.55)
	var grey := Materials.shared("model_grey", Color(0.36, 0.37, 0.39), 0.5, 0.45)
	var head := Materials.shared("model_head", Color("f2f4f0"), 0.1, 0.25, 1.1)
	var mats := {
		"Windows": glass, "Black": trim, "Grey": grey, "Headlights": head, "TailLights": tail,
		"Material.007": Materials.shared("model_light_trim", Color(0.80, 0.81, 0.82), 0.2, 0.45),
		"WhiteLights": Materials.shared("model_white_light", Color(0.95, 0.95, 0.95), 0.0, 0.3, 1.6),
		"BlueLights": Materials.shared("model_blue_light", Color(0.25, 0.45, 1.0), 0.0, 0.3, 2.2),
		"Yellow": Materials.shared("model_taxi", Color("e8c234"), 0.15, 0.35),
		"_default": paint,
	}
	for n in MODEL_PAINT:
		mats[n] = paint
	if keep_body_colors:   # Polizeiauto: eigene Farben statt Lack
		mats["White"] = Materials.shared("model_cop_white", Color(0.86, 0.86, 0.88), 0.2, 0.35)
		mats["Black"] = Materials.shared("model_cop_black", Color(0.05, 0.05, 0.06), 0.3, 0.3)
	return mats


static func _wheel_materials() -> Dictionary:
	var rubber := Materials.shared("rubber", Color(0.03, 0.03, 0.035), 0.0, 0.92)
	var rim := Materials.shared("rim", Color(0.72, 0.75, 0.78), 0.75, 0.30)
	return {"Black": rubber, "Grey": rim, "_default": rim}


## Mesh nach Seiten trennen (Dreiecke links/rechts von x = 0). Liefert je Seite [Mesh, Mittelpunkt];
## die Punkte jedes Teils sind um seinen Mittelpunkt verschoben, damit es sich um die eigene Achse dreht.
static func _split_by_side(src: ArrayMesh) -> Array:
	var result: Array = []
	for side in [-1.0, 1.0]:
		var out := ArrayMesh.new()
		var centre := Vector3.ZERO
		var count := 0
		var parts: Array = []
		for si in src.get_surface_count():
			var arr: Array = src.surface_get_arrays(si)
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(v.size()))
			var keep := PackedInt32Array()
			for t in range(0, idx.size(), 3):
				var cx := (v[idx[t]].x + v[idx[t + 1]].x + v[idx[t + 2]].x) / 3.0
				if signf(cx) == side:
					keep.append_array([idx[t], idx[t + 1], idx[t + 2]])
			for k in keep:
				centre += v[k]
				count += 1
			parts.append([arr, keep, src.surface_get_material(si)])
		if count == 0:
			continue
		centre /= float(count)
		centre.y = 0.0
		centre.z = 0.0
		for part in parts:
			var arr: Array = (part[0] as Array).duplicate()
			var keep: PackedInt32Array = part[1]
			if keep.is_empty():
				continue
			# Nur die benutzten Punkte übernehmen (sonst umfasst die Hülle des Rads beide Seiten)
			var index_map := {}
			var order := PackedInt32Array()
			var new_idx := PackedInt32Array()
			for k in keep:
				if not index_map.has(k):
					index_map[k] = order.size()
					order.append(k)
				new_idx.append(index_map[k])
			var nv: int = (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
			for a in Mesh.ARRAY_MAX:
				if a == Mesh.ARRAY_INDEX or arr[a] == null:
					continue
				var src_a = arr[a]
				var per := int(src_a.size() / nv)
				var dst = src_a.duplicate()
				dst.resize(order.size() * per)
				for i in order.size():
					for c in per:
						dst[i * per + c] = src_a[order[i] * per + c]
				arr[a] = dst
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			for i in v.size():
				v[i] -= centre
			arr[Mesh.ARRAY_VERTEX] = v
			arr[Mesh.ARRAY_INDEX] = new_idx
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			out.surface_set_material(out.get_surface_count() - 1, part[2])
		result.append([out, centre])
	return result


## Modelle von grab3d.com („Cozy Cars Kit“, CC0): glatte Karosserie mit Textur; die Lackflächen stehen in einer
## eigenen Maske (models/cars/g3d/<name>_mask.png: R = Lack, G = Helligkeit), damit jede Spielfarbe möglich ist.
const G3D_DIR := "res://models/cars/g3d/%s.glb"
const G3D_MASK := "res://models/cars/g3d/%s_mask.png"
const G3D_KEEP_COLORS := ["taxi", "police-car"]
## Bauteile, die aus einem Modell entfernt werden (Bereich in Modellkoordinaten, Front bei +z):
## beim Muscle Car die Hutze auf der Motorhaube.
const G3D_REMOVE := {"muscle-car": [AABB(Vector3(-0.3, 0.86, 0.85), Vector3(0.6, 0.2, 0.75))]}

static func _collect_meshes(n: Node, xf: Transform3D, out: Array) -> void:
	for c in n.get_children():
		var cx: Transform3D = xf * (c as Node3D).transform if c is Node3D else xf
		if c is MeshInstance3D and (c as MeshInstance3D).mesh != null:
			out.append([c, cx])
		_collect_meshes(c, cx, out)


static func _build_g3d_car(model: String, player_body: bool) -> Node3D:
	var name := model.trim_prefix("g3d/")
	var src: Node3D = (load(G3D_DIR % name) as PackedScene).instantiate()
	var parts: Array = []
	_collect_meshes(src, Transform3D.IDENTITY, parts)
	var box := AABB()
	var first := true
	var floor_y := INF
	for p in parts:
		var b: AABB = (p[1] as Transform3D) * (p[0] as MeshInstance3D).get_aabb()
		floor_y = minf(floor_y, b.position.y)   # Räder stehen auf der Straße
		if str((p[0] as Node).name).contains("wheel"):
			continue
		box = b if first else box.merge(b)   # Länge nur von der Karosserie
		first = false
	var s := MODEL_LENGTH / maxf(box.size.z, 0.01)
	var m := Transform3D(Basis(Vector3.UP, PI).scaled(Vector3.ONE * s), Vector3(0, -floor_y * s, 0))
	var car := Node3D.new()
	var body_src: StandardMaterial3D = null
	for p in parts:
		var mesh: Mesh = (p[0] as MeshInstance3D).mesh
		for si in mesh.get_surface_count():
			var sm := mesh.surface_get_material(si)
			if sm != null and sm.resource_name.ends_with("_body_pbr"):
				body_src = sm as StandardMaterial3D
	var paint := Materials.g3d_paint(name, Color(0.5, 0.5, 0.5), body_src, load(G3D_MASK % name))
	if name in G3D_KEEP_COLORS:   # Taxi und Polizei behalten ihre Lackierung
		paint.set_shader_parameter("recolor", 0.0)
		(paint.get_meta("ghost") as ShaderMaterial).set_shader_parameter("recolor", 0.0)
		car.set_meta("keep_paint", true)
	car.set_meta("paint", paint)
	car.set_meta("g3d", name)
	car.set_meta("player_body", player_body)
	car.set_meta("model", model)
	var tail_mat := Materials.mat(Color("b5292d"), 0.05, 0.30, 1.1)
	car.set_meta("tail_mat", tail_mat)
	var mats := {"_tangents": true, "_keep": true, "_default": null}
	if body_src != null:
		mats[body_src.resource_name] = paint
	mats["%s_window_glass_x" % name] = Materials.glass_mat()
	# Felgen und Radkappen in einheitlichem Silber statt der Modellfarbe; Reifen bleiben
	var rim := Materials.shared("rim", Color(0.72, 0.75, 0.78), 0.75, 0.30)
	for p in parts:
		var pm: Mesh = (p[0] as MeshInstance3D).mesh
		for si in pm.get_surface_count():
			var sm := pm.surface_get_material(si)
			if sm == null:
				continue
			if sm.resource_name.contains("_rim") or sm.resource_name.contains("_hubcap"):
				mats[sm.resource_name] = rim
			elif sm.resource_name.contains("_paint_"):   # einfarbige Lackteile (z. B. Schiebetür): normaler Lack
				if not car.has_meta("paint_flat"):
					car.set_meta("paint_flat", Materials._paint_mat(Color(0.51, 0.5, 0.5)))
				mats[sm.resource_name] = car.get_meta("paint_flat")
	var lamp_img: Image = (load(G3D_MASK % name) as Texture2D).get_image()
	if lamp_img.is_compressed():
		lamp_img.decompress()
	var wheels: Array = []
	var plates: Array = []
	for p in parts:
		var mi: MeshInstance3D = p[0]
		var xf: Transform3D = m * (p[1] as Transform3D)
		if str(mi.name).contains("wheel"):
			var pivot := Node3D.new()
			pivot.name = "Wheel%d" % wheels.size()
			pivot.position = xf.origin
			var w := MeshInstance3D.new()
			w.mesh = _with_lods(_bake_mesh(mi.mesh, Transform3D(xf.basis, Vector3.ZERO), mats))
			pivot.add_child(w)
			car.add_child(pivot)
			wheels.append(pivot)
		else:
			var body := MeshInstance3D.new()
			var src_mesh: Mesh = mi.mesh
			if G3D_REMOVE.has(name):
				src_mesh = _remove_components(src_mesh, G3D_REMOVE[name])
			var baked := _bake_mesh(src_mesh, xf, mats)
			if name == "police-car" and body_src != null and body_src.albedo_texture != null:
				baked = _split_sirens(baked, paint, body_src.albedo_texture, car)
			body.mesh = _with_lods(_split_g3d_lamps(baked, paint, lamp_img, tail_mat, plates))
			car.add_child(body)
	src.free()
	# Kennzeichen: die weißen Schildflächen der Modelle bekommen ein lesbares Schild
	var variant := name.length() % 4
	for pl in plates:
		var face := _plate_face(pl[1], variant, pl[0])
		if pl[2] < 0.0:
			face.rotation.y = PI
		face.name = "Plate"
		car.add_child(face)
	car.set_meta("wheels", wheels)
	car.scale = Vector3.ONE * Constants.CAR_SCALE
	return car


## Zusammenhängende Bauteile entfernen, deren Mitte in einem der Bereiche liegt und die breiter als 0,3 sind
## (schmale Zierstreifen bleiben).
static func _remove_components(mesh: Mesh, regions: Array) -> ArrayMesh:
	var out := ArrayMesh.new()
	for si in mesh.get_surface_count():
		var arr: Array = mesh.surface_get_arrays(si)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(v.size()))
		var n := idx.size() / 3
		var parent := PackedInt32Array()
		parent.resize(n)
		for i in n:
			parent[i] = i
		var owner_of := {}
		for t in n:
			for k in 3:
				var q := v[idx[t * 3 + k]]
				var key := Vector3i(roundi(q.x * 1000.0), roundi(q.y * 1000.0), roundi(q.z * 1000.0))
				if owner_of.has(key):
					var ra: int = owner_of[key]
					while parent[ra] != ra:
						ra = parent[ra]
					var rb := t
					while parent[rb] != rb:
						rb = parent[rb]
					parent[rb] = ra
				else:
					owner_of[key] = t
		var roots := PackedInt32Array()
		roots.resize(n)
		var boxes := {}
		for t in n:
			var r := t
			while parent[r] != r:
				r = parent[r]
			roots[t] = r
			for k in 3:
				var q := v[idx[t * 3 + k]]
				boxes[r] = AABB(q, Vector3.ZERO) if not boxes.has(r) else (boxes[r] as AABB).expand(q)
		var drop := {}
		for r in boxes:
			var b: AABB = boxes[r]
			for reg in regions:
				if (reg as AABB).has_point(b.get_center()) and b.size.x > 0.3:
					drop[r] = true
		var keep := PackedInt32Array()
		for t in n:
			if not drop.has(roots[t]):
				keep.append_array([idx[t * 3], idx[t * 3 + 1], idx[t * 3 + 2]])
		var a := arr.duplicate()
		a[Mesh.ARRAY_INDEX] = keep
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		out.surface_set_material(si, mesh.surface_get_material(si))
	return out


## Blaulichtbalken des Polizeiautos: die roten und blauen Flächen ganz oben auf dem Dach als eigene, leuchtende
## Flächen herauslösen (car-Meta "siren_mats" = [rot, blau]), damit der Jäger sie blinken lassen kann.
static func _split_sirens(mesh: ArrayMesh, paint: Material, albedo: Texture2D, car: Node3D) -> ArrayMesh:
	var img := albedo.get_image()
	if img == null:
		return mesh
	if img.is_compressed():
		img.decompress()
	var w := img.get_width()
	var h := img.get_height()
	var top := mesh.get_aabb().end.y
	var red := Materials.mat(Color(0.75, 0.08, 0.06), 0.0, 0.3, 0.6)
	var blue := Materials.mat(Color(0.10, 0.22, 0.80), 0.0, 0.3, 0.6)
	red.set_meta("on", Color(1.0, 0.12, 0.08))
	red.set_meta("off", Color(0.30, 0.04, 0.03))
	blue.set_meta("on", Color(0.20, 0.45, 1.0))
	blue.set_meta("off", Color(0.04, 0.07, 0.25))
	var out := ArrayMesh.new()
	var extra: Array = []
	for si in mesh.get_surface_count():
		var arr: Array = mesh.surface_get_arrays(si)
		var mat := mesh.surface_get_material(si)
		if mat != paint:
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			out.surface_set_material(out.get_surface_count() - 1, mat)
			continue
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(v.size()))
		var keep := PackedInt32Array()
		var r_idx := PackedInt32Array()
		var b_idx := PackedInt32Array()
		for t in range(0, idx.size(), 3):
			var tri := PackedInt32Array([idx[t], idx[t + 1], idx[t + 2]])
			var cy := (v[idx[t]].y + v[idx[t + 1]].y + v[idx[t + 2]].y) / 3.0
			if cy > top - 0.25:
				var cu := (uv[idx[t]] + uv[idx[t + 1]] + uv[idx[t + 2]]) / 3.0
				var c := img.get_pixel(clampi(int(cu.x * w), 0, w - 1), clampi(int(cu.y * h), 0, h - 1))
				if c.r > c.g + 0.2 and c.r > c.b + 0.2:
					r_idx.append_array(tri)
					continue
				if c.b > c.r + 0.2 and c.b > c.g + 0.05:
					b_idx.append_array(tri)
					continue
			keep.append_array(tri)
		var a1 := arr.duplicate()
		a1[Mesh.ARRAY_INDEX] = keep
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a1)
		out.surface_set_material(out.get_surface_count() - 1, mat)
		for pair in [[r_idx, red], [b_idx, blue]]:
			if not (pair[0] as PackedInt32Array).is_empty():
				var a2 := arr.duplicate()
				a2[Mesh.ARRAY_INDEX] = pair[0]
				extra.append([a2, pair[1]])
	for e in extra:
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, e[0])
		out.surface_set_material(out.get_surface_count() - 1, e[1])
	if not extra.is_empty():
		car.set_meta("siren_mats", [red, blue])
	return out


## Vereinfachte Detailstufen (LOD) erzeugen: Godot zeigt entfernte Autos automatisch mit weniger Dreiecken
## (wichtig fürs iPhone; die grab3d-Modelle haben 15 000 – 35 000 Dreiecke). Stufe über Cfg "lod".
static func _with_lods(mesh: ArrayMesh) -> ArrayMesh:
	var im := ImporterMesh.new()
	for si in mesh.get_surface_count():
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, mesh.surface_get_arrays(si), [], {}, mesh.surface_get_material(si))
	im.generate_lods(25.0, 60.0, [])
	return im.get_mesh()


## Rückleuchten der grab3d-Modelle (in der Maske blau markiert, hinten, nach hinten gerichtet) als eigene Fläche
## mit dem Bremslicht-Material, damit sie beim Bremsen und nachts leuchten.
static func _split_g3d_lamps(mesh: ArrayMesh, paint: Material, mask: Image, tail: Material, plates: Array = []) -> ArrayMesh:
	var out := ArrayMesh.new()
	var plate_tris := [[], []]   # hinten, vorn: Dreiecke (je drei Punkte) der weißen Schildflächen
	var lamp_parts: Array = []
	var head_parts: Array = []
	var head_mat := Materials.shared("model_head", Color("f2f4f0"), 0.1, 0.25, 1.1)
	var w := mask.get_width()
	var h := mask.get_height()
	for si in mesh.get_surface_count():
		var arr: Array = mesh.surface_get_arrays(si)
		var mat := mesh.surface_get_material(si)
		if mat != paint:
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			out.surface_set_material(out.get_surface_count() - 1, mat)
			continue
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(v.size()))
		var keep := PackedInt32Array()
		var lamp := PackedInt32Array()
		var head := PackedInt32Array()
		var loose := PackedInt32Array()   # rote Stellen in der hinteren Hälfte, falls keine klar nach hinten zeigt
		for t in range(0, idx.size(), 3):
			var a := v[idx[t]]
			var b := v[idx[t + 1]]
			var c := v[idx[t + 2]]
			var zc := (a.z + b.z + c.z) / 3.0
			var target := 0   # 0 = Lack, 1 = Rücklicht, 2 = Scheinwerfer (Packed-Arrays werden kopiert, daher Kennzahl)
			if absf(zc) > MODEL_LENGTH * 0.33:
				var nz := (c - a).cross(b - a).normalized().z
				var cu := (uv[idx[t]] + uv[idx[t + 1]] + uv[idx[t + 2]]) / 3.0
				var px := mask.get_pixel(clampi(int(cu.x * w), 0, w - 1), clampi(int(cu.y * h), 0, h - 1))
				if absf(nz) > 0.5 and px.b > 0.15 and px.b < 0.35 and signf(nz) == signf(zc):   # weiße Fläche am Ende
					(plate_tris[0 if zc > 0.0 else 1] as Array).append([a, b, c])
				if zc > 0.0 and nz > 0.3 and px.b > 0.75:   # hinten, nach hinten gerichtet, rot markiert
					target = 1
				elif zc > 0.0 and px.b > 0.75:
					loose.append(t)
				elif zc < 0.0 and nz < -0.3 and px.b > 0.3 and px.b < 0.7:   # vorn: Scheinwerfer
					target = 2
			var tri := PackedInt32Array([idx[t], idx[t + 1], idx[t + 2]])
			if target == 1:
				lamp.append_array(tri)
			elif target == 2:
				head.append_array(tri)
			else:
				keep.append_array(tri)
		if lamp.is_empty() and not loose.is_empty():
			var rest := PackedInt32Array()
			var lset := {}
			for t in loose:
				lset[t] = true
			# Dreiecke aus "loose" vom Lack in die Leuchte verschieben
			keep = PackedInt32Array()
			for t in range(0, idx.size(), 3):
				var tri := PackedInt32Array([idx[t], idx[t + 1], idx[t + 2]])
				if lset.has(t):
					lamp.append_array(tri)
				else:
					rest.append_array(tri)
			keep = rest
			# Scheinwerfer-Dreiecke wieder aus dem Lack nehmen
			if not head.is_empty():
				var hset := {}
				for k in range(0, head.size(), 3):
					hset["%d_%d_%d" % [head[k], head[k + 1], head[k + 2]]] = true
				var rest2 := PackedInt32Array()
				for k in range(0, keep.size(), 3):
					if not hset.has("%d_%d_%d" % [keep[k], keep[k + 1], keep[k + 2]]):
						rest2.append_array([keep[k], keep[k + 1], keep[k + 2]])
				keep = rest2
		var a1 := arr.duplicate()
		a1[Mesh.ARRAY_INDEX] = keep
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a1)
		out.surface_set_material(out.get_surface_count() - 1, mat)
		if not lamp.is_empty():
			var a2 := arr.duplicate()
			a2[Mesh.ARRAY_INDEX] = lamp
			lamp_parts.append(a2)
		if not head.is_empty():
			var a3 := arr.duplicate()
			a3[Mesh.ARRAY_INDEX] = head
			head_parts.append(a3)
	for a2 in lamp_parts:
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a2)
		out.surface_set_material(out.get_surface_count() - 1, tail)
	for a3 in head_parts:
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a3)
		out.surface_set_material(out.get_surface_count() - 1, head_mat)
	for e in 2:
		var bx := _plate_cluster(plate_tris[e])
		if bx.size != Vector3.ZERO:
			var z := bx.end.z + 0.006 if e == 0 else bx.position.z - 0.006
			plates.append([Vector3(bx.get_center().x, bx.get_center().y, z), Vector2(bx.size.x * 0.96, bx.size.y * 0.92), 1.0 if e == 0 else -1.0])
	return out


## Zusammenhängende weiße Flächen finden (gemeinsame Punkte) und die nehmen, die wie ein Kennzeichen aussieht:
## mittig, flach und in Schildgröße. Weiße Stoßstangen (Taxi, Polizei) fallen so heraus.
static func _plate_cluster(tris: Array) -> AABB:
	var n := tris.size()
	if n == 0:
		return AABB()
	var parent := PackedInt32Array()
	parent.resize(n)
	for i in n:
		parent[i] = i
	var owner_of := {}
	for i in n:
		for q in tris[i]:
			var k := Vector3i(roundi(q.x * 2000.0), roundi(q.y * 2000.0), roundi(q.z * 2000.0))
			if owner_of.has(k):
				var ra: int = owner_of[k]
				while parent[ra] != ra:
					ra = parent[ra]
				var rb := i
				while parent[rb] != rb:
					rb = parent[rb]
				parent[rb] = ra
			else:
				owner_of[k] = i
	var boxes := {}
	for i in n:
		var r := i
		while parent[r] != r:
			r = parent[r]
		for q in tris[i]:
			boxes[r] = AABB(q, Vector3.ZERO) if not boxes.has(r) else (boxes[r] as AABB).expand(q)
	var best := AABB()
	var best_area := 0.0
	for r in boxes:
		var bx: AABB = boxes[r]
		if bx.size.x > 0.15 and bx.size.x < 0.75 and bx.size.y > 0.04 and bx.size.y < 0.26 and absf(bx.get_center().x) < 0.25:
			if bx.size.x * bx.size.y > best_area:
				best_area = bx.size.x * bx.size.y
				best = bx
	return best


## Ein Modellauto zusammensetzen: Karosserie (umgerechnet), drei Radknoten (die Hinterräder sind ein Teil).
static func _build_model_car(model: String, paint: Material, player_body: bool) -> Node3D:
	if model.begins_with("g3d/"):
		return _build_g3d_car(model, player_body)
	var scene: PackedScene = load(MODEL_DIR % model)
	var src: Node3D = scene.instantiate()
	# Länge des Modells bestimmen (alle Teile)
	var box := AABB()
	var first := true
	for c in src.get_children():
		if c is MeshInstance3D:
			var b: AABB = (c as MeshInstance3D).transform * (c as MeshInstance3D).get_aabb()
			box = b if first else box.merge(b)
			first = false
	var s := MODEL_LENGTH / maxf(box.size.z, 0.01)
	# Front liegt im Modell bei +z, im Spiel bei -z: um 180 Grad drehen; Unterkante auf y = 0
	var m := Transform3D(Basis(Vector3.UP, PI).scaled(Vector3.ONE * s), Vector3(0, -box.position.y * s, 0))
	var car := Node3D.new()
	car.set_meta("paint", paint)
	car.set_meta("player_body", player_body)
	car.set_meta("model", model)
	var tail_mat := Materials.mat(Color("b5292d"), 0.05, 0.30, 1.1)
	car.set_meta("tail_mat", tail_mat)
	var mats := _model_materials(paint, tail_mat, model == "Cop")
	var wmats := _wheel_materials()
	var wheels: Array = []
	for c in src.get_children():
		var mi := c as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		var xf: Transform3D = m * mi.transform
		if str(mi.name).contains("Wheel"):
			var baked := _bake_mesh(mi.mesh, Transform3D(xf.basis, Vector3.ZERO), wmats)
			# Hinterräder sind im Modell ein Teil: in linkes und rechtes Rad trennen (jedes Rad ein eigener Knoten)
			var parts: Array = _split_by_side(baked) if str(mi.name).contains("BackWheels") else [[baked, Vector3.ZERO]]
			for part in parts:
				var pivot := Node3D.new()
				pivot.name = "Wheel%d" % wheels.size()
				pivot.position = xf.origin + (part[1] as Vector3)
				var w := MeshInstance3D.new()
				w.mesh = part[0]
				pivot.add_child(w)
				car.add_child(pivot)
				wheels.append(pivot)
		else:
			var body := MeshInstance3D.new()
			body.mesh = _bake_mesh(mi.mesh, xf, mats)
			car.add_child(body)
			_model_plates(car, body.mesh, mats.get("Grey"), MODEL_PAINT.size() + model.length())
	src.free()
	car.set_meta("wheels", wheels)
	car.scale = Vector3.ONE * Constants.CAR_SCALE
	return car


## Die grauen Kennzeichenflächen der Modelle (vorn und hinten) bekommen ein lesbares Schild.
## Gesucht werden graue Dreiecke ganz am Wagenende, deren Fläche nach außen zeigt.
static func _model_plates(car: Node3D, mesh: ArrayMesh, grey: Material, variant: int) -> void:
	if grey == null:
		return
	for end in [1.0, -1.0]:   # +z hinten, -z vorn
		var box := AABB()
		var found := false
		for si in mesh.get_surface_count():
			if mesh.surface_get_material(si) != grey:
				continue
			var arr: Array = mesh.surface_get_arrays(si)
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(v.size()))
			for t in range(0, idx.size(), 3):
				var a := v[idx[t]]
				var b := v[idx[t + 1]]
				var c := v[idx[t + 2]]
				var nrm := (b - a).cross(c - a)
				if nrm.length() < 1e-9 or (a.z + b.z + c.z) / 3.0 * end < MODEL_LENGTH * 0.40:
					continue
				if absf(nrm.normalized().z) < 0.8:
					continue
				for p in [a, b, c]:
					if not found:
						box = AABB(p, Vector3.ZERO)
						found = true
					else:
						box = box.expand(p)
		if not found or box.size.x < 0.15 or box.size.x > 0.7 or box.size.y < 0.04 or box.size.y > 0.25:
			continue
		var size := Vector2(box.size.x * 0.94, box.size.y * 0.9)
		var z := box.end.z + 0.004 if end > 0.0 else box.position.z - 0.004
		var face := _plate_face(size, variant % 4, Vector3(box.get_center().x, box.get_center().y, z))
		if end < 0.0:
			face.rotation.y = PI
		face.name = "Plate"
		car.add_child(face)


static func build_player_car(color: Color) -> Node3D:
	return _instantiate_car(1, color, 0, true)

static func build_car(kind: int, color: Color, _stripes: bool = false, style: int = 0) -> Node3D:
	return _instantiate_car(kind, color, style, false, _stripes and kind == 1)   # _stripes bei Art 1: Jäger

static func _instantiate_car(kind: int, color: Color, style: int, player_body: bool, hunter: bool = false) -> Node3D:
	var model := model_for(kind, style, player_body, hunter)
	var key := "car_tpl_%d_%d_%s_q%d_%s" % [kind, style, player_body, _traffic_detail(), model]
	if not _cache.has(key):
		var placeholder := Materials._paint_mat(Color(0.5, 0.5, 0.5))
		var template := _build_model_car(model, placeholder, player_body) if model != "" else _build_car_uncached(kind, placeholder, style, player_body)
		# Radknoten gehören zur jeweiligen Instanz und werden unten neu verknüpft.
		template.remove_meta("wheels")
		_cache[key] = Geometry._pack_template(template)
	var car := (_cache[key] as PackedScene).instantiate() as Node3D
	var placeholder: Material = car.get_meta("paint")
	var paint: Material = Materials._paint_mat(color)
	if car.has_meta("keep_paint"):
		paint = placeholder
	elif car.has_meta("g3d"):
		paint = Materials.g3d_paint(car.get_meta("g3d"), color, null, null, placeholder)
	var flat: Material = car.get_meta("paint_flat") if car.has_meta("paint_flat") else null
	var template_tail: Material = car.get_meta("tail_mat")
	var tail: StandardMaterial3D = template_tail.duplicate()
	car.set_meta("tail_mat", tail)
	var wheels: Array = []
	for c in car.get_children():
		if c.name.begins_with("Wheel"):
			wheels.append(c)
		elif c is MeshInstance3D and (c as MeshInstance3D).mesh != null:
			var mi := c as MeshInstance3D
			for k in mi.mesh.get_surface_count():
				if mi.mesh.surface_get_material(k) == placeholder:
					mi.set_surface_override_material(k, paint)
				elif flat != null and mi.mesh.surface_get_material(k) == flat:
					mi.set_surface_override_material(k, Materials._paint_mat(color))
				elif mi.mesh.surface_get_material(k) == template_tail:
					mi.set_surface_override_material(k, tail)
	car.set_meta("wheels", wheels)
	if Settings.rain:
		_add_wet_streaks(car, tail)
	return car


## Nasse Straße: die Rücklichter spiegeln sich als lange, rote Leuchtstreifen auf dem Asphalt (wie bei Burnout).
## Ein vorgetäuschter Reflex ist billig, funktioniert auf jedem Renderer und ist aus der Verfolgerkamera viel
## deutlicher als echte Bildschirm-Spiegelungen.
static func _add_wet_streaks(car: Node3D, tail: StandardMaterial3D) -> void:
	var box := AABB()
	var first := true
	for c in car.get_children():
		if c is MeshInstance3D and not c.name.begins_with("Wheel"):
			var b: AABB = (c as MeshInstance3D).transform * (c as MeshInstance3D).get_aabb()
			box = b if first else box.merge(b)
			first = false
	if first:
		return
	var rear := box.end.z
	var hx := box.size.x * 0.5 * 0.72
	var streaks: Array = []
	car.set_meta("streaks", streaks)
	for sx in [-1.0, 1.0]:
		var mi := MeshInstance3D.new()
		mi.name = "WetStreak"
		mi.mesh = _streak_mesh()
		mi.material_override = wet_streak_mat(tail)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = Vector3(box.get_center().x + sx * hx, 0.03, rear + 1.5)
		car.add_child(mi)
		streaks.append(mi)


## Leuchtstreifen nur, solange das Auto auf der Straße steht (nicht weggeschleudert, nicht in der Luft).
static func set_streaks_visible(car: Node3D, on: bool) -> void:
	if car == null or not car.has_meta("streaks"):
		return
	for mi in car.get_meta("streaks"):
		if (mi as Node3D).visible != on:
			(mi as Node3D).visible = on


static func _streak_mesh() -> QuadMesh:
	if not _cache.has("streak_mesh"):
		var q := QuadMesh.new()
		q.size = Vector2(0.6, 3.4)
		q.orientation = PlaneMesh.FACE_Y
		_cache["streak_mesh"] = q
	return _cache["streak_mesh"]


const STREAK_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform vec3 col : source_color = vec3(1.0, 0.15, 0.1);
uniform float energy = 1.0;
void fragment() {
	float along = 1.0 - UV.y;                  // 1 am Auto, 0 zur Kamera hin
	float across = 1.0 - abs(UV.x * 2.0 - 1.0);
	float a = smoothstep(1.0, 0.85, along) * pow(along, 1.4) * pow(across, 3.0);
	a *= 0.75 + 0.25 * sin(UV.y * 23.0 + TIME * 9.0);   // leicht unruhig wie Wasser auf dem Asphalt
	float fade = 1.0 - smoothstep(60.0, 140.0, length(VERTEX));
	ALBEDO = col * (0.35 + 0.22 * energy) * a * fade;   // Bremsen: heller, aber nie grell
}
"""


## Material eines Leuchtstreifens. Folgt der Bremslicht-Helligkeit (Material der Rücklichter als Vorlage).
static func wet_streak_mat(tail: StandardMaterial3D) -> ShaderMaterial:
	if not tail.has_meta("streak"):
		if not _cache.has("streak_shader"):
			var sh := Shader.new()
			sh.code = STREAK_SHADER
			_cache["streak_shader"] = sh
		var m := ShaderMaterial.new()
		m.shader = _cache["streak_shader"]
		tail.set_meta("streak", m)
	var sm: ShaderMaterial = tail.get_meta("streak")
	sm.set_shader_parameter("energy", tail.emission_energy_multiplier)
	return sm


static var warmed := {}   # Kombinationen, die in dieser Sitzung schon einmal angewärmt wurden (siehe main.gd)


## Baut alle Fahrzeugvorlagen im Voraus (beim Streckenstart), damit sie nicht mitten im Rennen ruckeln.
static func prewarm_cars() -> void:
	for ks in [[0, 3], [1, 2], [2, 4], [3, 3], [4, 3]]:
		for st in int(ks[1]):
			build_car(int(ks[0]), Color(0.5, 0.5, 0.5), false, st).free()
	build_player_car(Color(0.62, 0.07, 0.06)).free()
	build_car(1, Color("344650"), true).free()   # Jäger (Polizeimodell)


static func _build_car_uncached(kind: int, paint: Material, style: int = 0, player_body: bool = false) -> Node3D:
	var car := Node3D.new()
	car.set_meta("paint", paint)
	var meshes := _car_meshes(kind, player_body)
	car.set_meta("player_body", player_body)
	var body := MeshInstance3D.new()
	body.mesh = meshes[0]
	body.material_override = paint
	car.add_child(body)
	if kind == 2:   # Kastenaufbau mit runden Kanten
		var cargo := MeshInstance3D.new()
		cargo.mesh = meshes[1]
		cargo.material_override = Materials.shared("cargo", Color(0.90, 0.90, 0.92) if style != 2 else Color(0.93, 0.88, 0.74), 0.15, 0.5)
		car.add_child(cargo)
		car.add_child(Geometry.box(Vector3(0.025, 1.0, 0.03), Materials.shared("seam", Color(0.25, 0.25, 0.27), 0.0, 0.6), Vector3(0, 1.55, 1.805)))
	var dark := Materials.shared("plastic", Color(0.055, 0.06, 0.065), 0.0, 0.76)
	var head := Materials.shared("traffic_led", Color("e3eef0"), 0.1, 0.25, 1.2)
	var tail_mat := Materials.mat(Color("b5292d"), 0.05, 0.30, 1.1)
	car.set_meta("tail_mat", tail_mat)

	if kind == 1 and not player_body:   # dezenter Heckspoiler auf dem Kofferraum
		var lip := Geometry.box(Vector3(1.20, 0.035, 0.16), paint, Vector3(0, 0.91 if player_body else 0.975, 1.62))
		lip.rotation.x = -0.10
		car.add_child(lip)

	# Scheinwerfer und Rücklichter, Kühlergrill, Stoßfänger, Außenspiegel
	var fy := 0.50
	match kind:
		1: fy = 0.44
		2: fy = 0.56
		3: fy = 0.52
		4: fy = 0.54
	var ry := 0.62 if kind != 2 else 1.20
	var bump := Materials.shared("bumper", Color(0.07, 0.075, 0.08), 0.0, 0.82)
	for sx in [-1.0, 1.0]:
		if player_body:
			_player_lamps_and_mirror(car, sx, paint, tail_mat)
			continue
		_traffic_lamps(car, kind, sx, tail_mat)
		# Außenspiegel
		var mz := -0.42
		var my := 0.92
		match kind:
			1: mz = -0.36
			2: mz = -1.08
			3: mz = -0.66
			4: mz = -0.62
		if kind == 2:
			my = 1.10
		var dkv := 0.88
		if player_body: dkv = 0.82
		match kind:
			2: dkv = 1.06
			4: dkv = 0.92
		var mbx := 0.80 if kind != 2 else 0.79   # Türkante am Gürtellinienrand
		var my2 := dkv + 0.065
		# Sockel: kurzer, kräftiger Block in Wagenfarbe, geht direkt in die Tür über (kein sichtbarer Stiel)
		var base := Geometry.box(Vector3(0.16, 0.10, 0.22), paint, Vector3(sx * (mbx + 0.01), dkv + 0.03, mz + 0.03))
		base.rotation.z = sx * 0.15
		car.add_child(base)
		var housing := Geometry.sphere(1.0, paint, Vector3(sx * (mbx + 0.06), my2 + 0.005, mz), 1.0, 16, 8)
		housing.scale = Vector3(0.105, 0.052, 0.075)
		housing.rotation.y = sx * 0.10
		car.add_child(housing)
		var glass := Geometry.sphere(1.0, Materials.shared("mirror_glass", Color(0.10, 0.12, 0.15), 0.6, 0.15), Vector3(sx * (mbx + 0.06), my2 + 0.005, mz + 0.066), 1.0, 12, 6)
		glass.scale = Vector3(0.085, 0.035, 0.008)
		glass.rotation.y = sx * 0.10
		car.add_child(glass)
	if player_body:
		_player_bumpers(car)
		_player_panel_details(car, paint)
		_player_rear_details(car, paint)
	else:
		_flush_player_lens(car, Vector2(0, 0.37), Vector2(0.66, 0.035), true, bump, 0.003, false, kind)
		_flush_player_lens(car, Vector2(0, 0.37), Vector2(0.66, 0.035), false, bump, 0.003, false, kind)
		_flush_player_lens(car, Vector2(0, 0.445), Vector2(0.30, 0.045), true, bump, 0.003, false, kind)
	# Kennzeichen
	if not player_body:
		car.add_child(Geometry.box(Vector3(0.40, 0.11, 0.02), Materials.shared("plate", Color(0.92, 0.92, 0.88), 0.0, 0.6), Vector3(0, ry - 0.20 if kind != 2 else 0.62, 1.84 if kind != 2 else 1.88)))

	# Class-specific silhouettes remain compact enough to match existing collision bounds.
	var roof_y: float = body.mesh.get_aabb().end.y
	if kind in [3, 4]:
		for side in [-1.0, 1.0]:
			car.add_child(Geometry.box(Vector3(0.065, 0.075, 1.25), dark, Vector3(side * 0.55, roof_y + 0.025, 0)))
	elif kind == 2:
		var reflector := Materials.shared("van_reflector", Color("d8b46a"), 0, 0.75, 0.15)
		for side in [-1.0, 1.0]:
			_flush_player_lens(car, Vector2(side * 0.73, 0.68), Vector2(0.025, 0.18), false, reflector, 0.006, false, kind)
	# Van doors carry a high central lamp; other cars retain clean rear-window silhouettes.
	if kind == 2:
		car.add_child(Geometry.box(Vector3(0.40, 0.045, 0.025), tail_mat, Vector3(0, 1.98, 1.82)))
	_car_details(car, kind, paint, bump, ry, fy, player_body)
	if style > 0:
		_car_style(car, kind, style, paint)

	# Räder (drehen sich: Pivot-Knoten werden in main.gd gedreht)
	var rubber := Materials.shared("rubber", Color(0.03, 0.03, 0.035), 0.0, 0.92)
	rubber.metallic_specular = 0.25
	var rim := Materials.shared("rim", Color(0.72, 0.75, 0.78), 0.75, 0.30)
	var chrome_cap := Materials.shared("chrome", Color(0.80, 0.82, 0.86), 0.9, 0.22)
	var wheels: Array = []
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var pivot := Node3D.new()
			pivot.name = "Wheel%d" % wheels.size()
			var hip := 0.0 if kind == 2 and not player_body else hip_at(sz * Constants.WHEEL_Z, player_body) * 0.75   # Rad folgt dem Kotflügel
			pivot.position = Vector3(sx * (WHEEL_X + hip), Constants.WHEEL_R, sz * Constants.WHEEL_Z)
			if player_body:
				_build_player_wheel(pivot, sx)
				car.add_child(pivot)
				wheels.append(pivot)
				continue
			var wheel_segments: int = [16, 20, 28][_traffic_detail()]
			var tire := Geometry.cylinder(Constants.WHEEL_R, Constants.WHEEL_R, 0.25, rubber, Vector3.ZERO, wheel_segments)
			tire.rotation.z = PI * 0.5
			pivot.add_child(tire)
			var lip := Geometry.cylinder(0.205, 0.205, 0.256, rim, Vector3.ZERO, mini(wheel_segments, 24))   # Felgenhorn
			lip.rotation.z = PI * 0.5
			pivot.add_child(lip)
			var dish := Geometry.cylinder(0.172, 0.172, 0.262, dark, Vector3.ZERO, mini(wheel_segments, 24))   # dunkles Felgenbett zwischen den Speichen
			dish.rotation.z = PI * 0.5
			pivot.add_child(dish)
			for sp in 5:
				var an := float(sp) * TAU / 5.0
				var spoke := Geometry.box(Vector3(0.02, 0.04, 0.17), rim, Vector3(sx * 0.134, 0.095 * cos(an), 0.095 * sin(an)))
				spoke.rotation.x = an - PI * 0.5   # Speiche zeigt von der Nabe nach außen
				pivot.add_child(spoke)
			var cap := Geometry.cylinder(0.06, 0.06, 0.275, chrome_cap, Vector3.ZERO, 14)   # Nabenkappe
			cap.rotation.z = PI * 0.5
			pivot.add_child(cap)
			Geometry.merge_static_children(pivot, true)   # 9 Teile je Rad -> eine Fläche je Material
			car.add_child(pivot)
			wheels.append(pivot)
	car.set_meta("wheels", wheels)
	Geometry.merge_static_children(car, true)   # ~80 Einzelteile -> eine Fläche je Material (Räder bleiben eigene Knoten)
	car.scale = Vector3.ONE * Constants.CAR_SCALE   # alle Autos etwas größer
	return car


## Project panel details onto the actual skin (top: x/z, side: y/z).
static func _player_skin_at(uv: Vector2, top: bool, kind: int = -1) -> Vector3:
	var key := "player_skin_projection_%d_%s" % [kind, top]
	if not _cache.has(key):
		var mesh: ArrayMesh = _car_meshes(kind if kind >= 0 else 1, kind < 0)[0]
		var arrays := mesh.surface_get_arrays(0)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var triangles := []
		for i in range(0, indices.size(), 3):
			var a := vertices[indices[i]]
			var b := vertices[indices[i + 1]]
			var c := vertices[indices[i + 2]]
			var p := Vector2(a.x if top else a.y, a.z)
			var ab := Vector2(b.x - a.x if top else b.y - a.y, b.z - a.z)
			var ac := Vector2(c.x - a.x if top else c.y - a.y, c.z - a.z)
			var determinant := ab.cross(ac)
			if absf(determinant) < 0.00000001: continue
			var end := p + ab
			var other := p + ac
			var minimum := Vector2(minf(p.x, minf(end.x, other.x)), minf(p.y, minf(end.y, other.y)))
			var maximum := Vector2(maxf(p.x, maxf(end.x, other.x)), maxf(p.y, maxf(end.y, other.y)))
			triangles.append([a, b, c, p, ab, ac, 1.0 / determinant, Rect2(minimum, maximum - minimum).grow(0.00001)])
		_cache[key] = triangles
	var surface := -INF
	for triangle in _cache[key]:
		if not (triangle[7] as Rect2).has_point(uv): continue
		var ap := uv - (triangle[3] as Vector2)
		var u: float = ap.cross(triangle[5]) * triangle[6]
		var v: float = (triangle[4] as Vector2).cross(ap) * triangle[6]
		if u < -0.0001 or v < -0.0001 or u + v > 1.0001: continue
		var a: Vector3 = triangle[0]
		var point := a + u * ((triangle[1] as Vector3) - a) + v * ((triangle[2] as Vector3) - a)
		surface = maxf(surface, point.y if top else point.x)
	assert(is_finite(surface), "Panel detail must lie on the body")
	return Vector3(uv.x, surface + 0.003, uv.y) if top else Vector3(surface + 0.003, uv.x, uv.y)

static func _player_panel_seam(car: Node3D, path: Array, top: bool, side: float, width: float, material: Material) -> void:
	var builder := Geometry.MB.new()
	for i in range(path.size() - 1):
		var a: Vector2 = path[i]
		var b: Vector2 = path[i + 1]
		var normal := (b - a).normalized().orthogonal() * width * 0.5
		var rows := []
		var colors := []
		var steps := maxi(2, int(a.distance_to(b) / 0.01))
		for j in range(steps + 1):
			var uv := a.lerp(b, float(j) / float(steps))
			var p := _player_skin_at(uv - normal, top)
			var q := _player_skin_at(uv + normal, top)
			if not top:
				p.x *= side
				q.x *= side
			rows.append([p, q])
			colors.append([Color.WHITE, Color.WHITE])
		builder.add_grid(rows, colors, false, false, Vector3.ZERO)
	var node := MeshInstance3D.new()
	node.mesh = builder.build()
	node.material_override = material
	car.add_child(node)

static func _player_panel_details(car: Node3D, paint: Material) -> void:
	var seam := Materials.shared("player_panel_gap", Color("383034"), 0.0, 0.8)
	var pocket := Materials.shared("player_handle_pocket", Color("302b2d"), 0.0, 0.75)
	for side in [-1.0, 1.0]:
		_player_panel_seam(car, [Vector2(0.80, -0.48), Vector2(0.51, -0.46), Vector2(0.38, -0.30), Vector2(0.37, 0.25), Vector2(0.49, 0.34), Vector2(0.83, 0.34)], false, side, 0.0035, seam)
		# A shallow body-coloured pull in a small dark finger recess.
		_player_panel_seam(car, [Vector2(0.738, 0.12), Vector2(0.738, 0.26)], false, side, 0.026, pocket)
		var position := _player_skin_at(Vector2(0.744, 0.19), false)
		position.x = side * (position.x + 0.006)
		_rounded_detail(car, Vector3(0.008, 0.009, 0.062), position, paint)
	_player_panel_seam(car, [Vector2(-0.57, -0.66), Vector2(-0.64, -1.30), Vector2(-0.54, -1.58), Vector2(0.54, -1.58), Vector2(0.64, -1.30), Vector2(0.57, -0.66), Vector2(-0.57, -0.66)], true, 1.0, 0.0035, seam)
	_player_panel_seam(car, [Vector2(-0.60, 1.14), Vector2(-0.64, 1.52), Vector2(-0.56, 1.68), Vector2(0.56, 1.68), Vector2(0.64, 1.52), Vector2(0.60, 1.14), Vector2(-0.60, 1.14)], true, 1.0, 0.0035, seam)

static func _player_rear_details(car: Node3D, paint: Material) -> void:
	var trim := Materials.shared("player_rear_trim", Color("25272a"), 0.05, 0.78)
	var metal := Materials.shared("player_exhaust_steel", Color("777b7e"), 0.7, 0.42)
	var cavity := Materials.shared("player_exhaust_inside", Color("111214"), 0.0, 0.95)
	# A small moulded lip grows out of the deck and tapers into both shoulders.
	var spoiler := Geometry.MB.new()
	var rows := []
	var colors := []
	var sections := [[1.53, 0.001], [1.59, 0.030], [1.645, 0.050], [1.675, 0.001]]   # deutliche Abrisskante (Ducktail)
	var samples := []
	for i in range(sections.size() - 1):
		for j in 6:
			var t := float(j) / 6.0
			samples.append([lerpf(sections[i][0], sections[i + 1][0], t), lerpf(sections[i][1], sections[i + 1][1], t)])
	samples.append(sections.back())
	for section in samples:
		var row := []
		var tint := []
		for i in 33:
			var x := (float(i) / 32.0 * 2.0 - 1.0) * 0.63
			var skin := _player_skin_at(Vector2(x, section[0]), true)
			skin.y += float(section[1]) * pow(maxf(0.0, 1.0 - pow(x / 0.63, 4.0)), 0.6)
			row.append(skin)
			tint.append(Color.WHITE)
		rows.append(row)
		colors.append(tint)
	spoiler.add_grid(rows, colors, false, false, Vector3.ZERO)
	var lip := MeshInstance3D.new()
	lip.mesh = spoiler.build()
	lip.material_override = paint
	car.add_child(lip)
	# Diffusor: breite schwarze Zone unten am Heck mit vier senkrechten Finnen
	_flush_player_lens(car, Vector2(0, 0.27), Vector2(0.60, 0.045), false, trim, 0.0022)
	for fx in [-0.24, -0.08, 0.08, 0.24]:
		_flush_player_lens(car, Vector2(fx, 0.265), Vector2(0.008, 0.038), false, Materials.shared("player_diffuser_fin", Color("3a3d42"), 0.3, 0.5), 0.012)
	for x in [-0.46, 0.46]:
		_flush_player_lens(car, Vector2(x, 0.325), Vector2(0.069, 0.05), false, trim, 0.003)
		var mouth := maxf(_player_lamp_surface(x - 0.043, 0.34, false), _player_lamp_surface(x + 0.043, 0.34, false)) + 0.018
		var tube := Geometry.MB.new()
		var tube_rows := []
		var tube_colors := []
		for section in [[mouth - 0.07, 0.042], [mouth - 0.003, 0.043], [mouth, 0.039], [mouth - 0.002, 0.032], [mouth - 0.055, 0.032]]:
			var ring := []
			var tint := []
			for i in 32:
				var angle := TAU * float(i) / 32.0
				ring.append(Vector3(x + float(section[1]) * cos(angle), 0.325 + float(section[1]) * sin(angle), section[0]))
				tint.append(Color.WHITE)
			tube_rows.append(ring)
			tube_colors.append(tint)
		tube.add_grid(tube_rows, tube_colors, false, true, Vector3(x, 0.325, mouth - 0.035))
		var pipe := MeshInstance3D.new()
		pipe.mesh = tube.build()
		pipe.material_override = metal
		car.add_child(pipe)
		var inside := Geometry.cylinder(0.031, 0.031, 0.002, cavity, Vector3(x, 0.325, mouth - 0.045), 32)
		inside.rotation.x = PI * 0.5
		car.add_child(inside)
	# A thin standard-format plate, small fasteners and readable characters.
	_flush_player_lens(car, Vector2(0, 0.455), Vector2(0.235, 0.058), false, trim, 0.003)
	_flush_player_lens(car, Vector2(0, 0.455), Vector2(0.222, 0.047), false, Materials.shared("player_plate_face", Color("deded4"), 0.0, 0.65, 0.10), 0.0045)
	for x in [-0.19, 0.19]:
		_flush_player_lens(car, Vector2(x, 0.485), Vector2(0.004, 0.004), false, metal, 0.006, true)
	var text := Label3D.new()
	text.text = "ER 2048"
	text.font_size = 48
	text.pixel_size = 0.0015
	text.outline_size = 0
	text.modulate = Color("202328")
	text.shaded = true
	text.position = Vector3(0, 0.451, _player_lamp_surface(0, 0.455, false) + 0.009)
	car.add_child(text)

static func _player_bumpers(car: Node3D) -> void:
	var trim := Materials.shared("player_bumper_trim", Color("24272a"), 0.05, 0.75)
	var slat := Materials.shared("player_grille_slat", Color("555b60"), 0.45, 0.5)
	# Body-coloured fascia follows the end caps; only the lower insert is dark.
	_flush_player_lens(car, Vector2(0, 0.32), Vector2(0.69, 0.018), true, trim, 0.003)
	_flush_player_lens(car, Vector2(0, 0.35), Vector2(0.64, 0.028), false, trim, 0.003)
	_flush_player_lens(car, Vector2(0, 0.395), Vector2(0.34, 0.047), true, trim, 0.003)
	for y in [0.37, 0.395, 0.42]:
		_flush_player_lens(car, Vector2(0, y), Vector2(0.31, 0.003), true, slat, 0.0045)

static func _rounded_detail(parent: Node3D, half: Vector3, position: Vector3, material: Material) -> MeshInstance3D:
	var builder := Geometry.MB.new()
	_rbox(builder, half, Vector3.ZERO, 4.0)
	var node := MeshInstance3D.new()
	node.mesh = builder.build()
	node.material_override = material
	node.position = position
	parent.add_child(node)
	return node

## Follow the actual end-cap surface instead of placing boxes in front of it.
static func _player_lamp_surface(x: float, y: float, front: bool, kind: int = -1) -> float:
	var key := "lamp_triangles_%d_%s" % [kind, front]
	if not _cache.has(key):
		var triangles := []
		for mesh in _car_meshes(kind if kind >= 0 else 1, kind < 0):
			if mesh == null: continue
			var arrays: Array = mesh.surface_get_arrays(0)
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			for i in range(0, indices.size(), 3):
				var a := vertices[indices[i]]
				var b := vertices[indices[i + 1]]
				var c := vertices[indices[i + 2]]
				if (front and maxf(a.z, maxf(b.z, c.z)) < -1.5) or (not front and minf(a.z, minf(b.z, c.z)) > 1.5):
					var minimum := Vector2(minf(a.x, minf(b.x, c.x)), minf(a.y, minf(b.y, c.y)))
					var maximum := Vector2(maxf(a.x, maxf(b.x, c.x)), maxf(a.y, maxf(b.y, c.y)))
					triangles.append([a, b, c, Rect2(minimum, maximum - minimum).grow(0.00001)])
		_cache[key] = triangles
	var surface := INF if front else -INF
	for triangle in _cache[key]:
		if not (triangle[3] as Rect2).has_point(Vector2(x, y)): continue
		var a: Vector3 = triangle[0]
		var b: Vector3 = triangle[1]
		var c: Vector3 = triangle[2]
		var ab := Vector2(b.x - a.x, b.y - a.y)
		var ac := Vector2(c.x - a.x, c.y - a.y)
		var ap := Vector2(x - a.x, y - a.y)
		var determinant := ab.cross(ac)
		if absf(determinant) < 0.00000001: continue
		var u := ap.cross(ac) / determinant
		var v := ab.cross(ap) / determinant
		if u < -0.0001 or v < -0.0001 or u + v > 1.0001: continue
		var z := a.z + u * (b.z - a.z) + v * (c.z - a.z)
		surface = minf(surface, z) if front else maxf(surface, z)
	return surface

static func _flush_player_lens(car: Node3D, center: Vector2, half: Vector2, front: bool, material: Material, lift: float, round_lens: bool = false, kind: int = -1) -> void:
	var detail := _traffic_detail() if kind >= 0 else 2
	var key := "flush_patch_%s" % [str([kind, center, half, front, lift, round_lens, detail])]
	if _cache.has(key):
		var cached := MeshInstance3D.new()
		cached.mesh = _cache[key]
		cached.material_override = material
		car.add_child(cached)
		return
	var builder := Geometry.MB.new()
	var rows := []
	var colors := []
	var columns: int = [16, 24, 48][detail] if kind >= 0 else 16
	var row_count: int = [8, 12, 24][detail] if kind >= 0 else 8
	for j in range(row_count + 1):
		var v := float(j) / float(row_count) * 2.0 - 1.0
		var width := sqrt(maxf(1.0 - v * v, 0.0001)) if round_lens else 1.0 - 0.12 * pow(absf(v), 8.0)
		var row := []
		var tint := []
		for i in range(columns + 1):
			var x := center.x + (float(i) / float(columns) * 2.0 - 1.0) * half.x * width
			var y := center.y + v * half.y
			var z := _player_lamp_surface(x, y, front, kind)
			assert(is_finite(z), "Lamp patch must stay on the body surface")
			row.append(Vector3(x, y, z + (-lift if front else lift)))
			tint.append(Color.WHITE)
		rows.append(row)
		colors.append(tint)
	builder.add_grid(rows, colors, false, false, Vector3.ZERO)
	var node := MeshInstance3D.new()
	node.mesh = builder.build()
	node.material_override = material
	_cache[key] = node.mesh
	car.add_child(node)

## Thin lens layers conform to the body; mirrors retain their separate door mounts.
static func _traffic_lamps(car: Node3D, kind: int, side: float, tail: Material) -> void:
	var seal := Materials.shared("traffic_lamp_seal", Color("24272c"), 0.05, 0.65)
	var head := Materials.shared("traffic_head_lens", Color("e2e7df"), 0.05, 0.25, 0.9)
	var amber := Materials.shared("traffic_indicator_lens", Color("cb8436"), 0.05, 0.4, 0.12)
	var reverse := Materials.shared("traffic_reverse_lens", Color("bbc1bc"), 0.05, 0.4)
	var hx := side * 0.55
	var round_head := kind >= 3
	var head_size := Vector2(0.105, 0.087) if round_head else Vector2(0.155, 0.048)
	var reflector := Materials.shared("traffic_lamp_reflector", Color("8a9096"), 0.75, 0.22)
	var tail_glass := Materials.shared("traffic_tail_glass", Color("520d10"), 0.1, 0.15, 0.12)
	_flush_player_lens(car, Vector2(hx, 0.56), head_size + Vector2(0.008, 0.008), true, seal, 0.009, round_head, kind)
	if round_head:   # Rundscheinwerfer: Chromreflektor, darin die leuchtende Linse
		_flush_player_lens(car, Vector2(hx, 0.56), head_size, true, reflector, 0.012, true, kind)
		_flush_player_lens(car, Vector2(hx, 0.56), head_size * 0.62, true, head, 0.016, true, kind)
	else:   # Breitband: Chromreflektor mit zwei runden Projektoren
		_flush_player_lens(car, Vector2(hx, 0.56), head_size, true, reflector, 0.012, false, kind)
		for off in [-0.07, 0.06]:
			_flush_player_lens(car, Vector2(hx + side * off, 0.56), Vector2(0.034, 0.034), true, head, 0.016, true, kind)
	var rear_center := Vector2(side * (0.73 if kind == 2 else 0.55), 1.20 if kind == 2 else 0.67)
	var rear_half := Vector2(0.045, 0.21) if kind == 2 else Vector2(0.185, 0.059)
	_flush_player_lens(car, rear_center, rear_half + Vector2(0.007, 0.007), false, seal, 0.005, false, kind)
	# Rücklicht: dunkelrotes Glas mit zwei leuchtenden Lichtbändern (leuchten beim Bremsen heller)
	_flush_player_lens(car, rear_center, rear_half, false, tail_glass, 0.008, false, kind)
	if kind == 2:
		for off in [-0.09, 0.09]:
			_flush_player_lens(car, rear_center + Vector2(0, off), Vector2(0.030, 0.045), false, tail, 0.011, false, kind)
	else:
		for off in [0.022, -0.020]:
			_flush_player_lens(car, rear_center + Vector2(side * 0.02, off), Vector2(rear_half.x * 0.78, 0.011), false, tail, 0.011, false, kind)
	var indicator := rear_center + Vector2(0, -0.13) if kind == 2 else rear_center + Vector2(side * 0.13, -0.012)
	var reverse_center := rear_center + Vector2(0, 0.13) if kind == 2 else rear_center - Vector2(side * 0.12, 0.012)
	_flush_player_lens(car, indicator, Vector2(0.027, 0.017), false, amber, 0.011, false, kind)
	_flush_player_lens(car, reverse_center, Vector2(0.025, 0.017), false, reverse, 0.011, false, kind)

static func _player_lamps_and_mirror(car: Node3D, side: float, paint: Material, tail: Material) -> void:
	var seal := Materials.shared("player_lamp_seal", Color("202328"), 0.05, 0.55)
	var reflector := Materials.shared("player_lamp_reflector", Color("797e84"), 0.7, 0.25)
	var head := Materials.shared("player_head_lens", Color("e2e7df"), 0.05, 0.2, 0.9)
	var amber := Materials.shared("player_indicator", Color("cb8436"), 0.05, 0.35, 0.12)
	var reverse := Materials.shared("player_reverse_lens", Color("b5bbb6"), 0.05, 0.35)
	var hx := side * 0.55
	_flush_player_lens(car, Vector2(hx, 0.51), Vector2(0.178, 0.059), true, seal, 0.0015)
	_flush_player_lens(car, Vector2(hx, 0.51), Vector2(0.171, 0.052), true, reflector, 0.003)
	for offset in [-0.07, 0.045]:
		_flush_player_lens(car, Vector2(hx + side * offset, 0.51), Vector2(0.033, 0.033), true, head, 0.0045, true)
	_flush_player_lens(car, Vector2(hx + side * 0.14, 0.51), Vector2(0.009, 0.032), true, amber, 0.0045)
	# Two separate inset clusters instead of a protruding full-width red bar.
	var tx := side * 0.55
	_flush_player_lens(car, Vector2(tx, 0.625), Vector2(0.199, 0.067), false, seal, 0.0015)
	# Rücklicht: dunkelrotes Glas mit zwei leuchtenden Ringen und einem Lichtband darunter (leuchten beim Bremsen auf)
	var lens := Materials.shared("player_tail_lens", Color("4a0b0e"), 0.1, 0.12, 0.15)
	_flush_player_lens(car, Vector2(tx, 0.625), Vector2(0.192, 0.060), false, lens, 0.003)
	for ring in [-0.075, 0.035]:
		_flush_player_lens(car, Vector2(tx + side * ring, 0.630), Vector2(0.036, 0.036), false, tail, 0.0042, true)
		_flush_player_lens(car, Vector2(tx + side * ring, 0.630), Vector2(0.020, 0.020), false, lens, 0.0050, true)
	_flush_player_lens(car, Vector2(tx - side * 0.02, 0.578), Vector2(0.15, 0.008), false, tail, 0.0042)
	if side > 0.0:   # Lichtband quer über das Heck zwischen den beiden Leuchten (einmal, in der Mitte)
		_flush_player_lens(car, Vector2(0, 0.625), Vector2(0.40, 0.024), false, lens, 0.0025)
		_flush_player_lens(car, Vector2(0, 0.625), Vector2(0.33, 0.0065), false, tail, 0.0035)
	_flush_player_lens(car, Vector2(tx + side * 0.135, 0.612), Vector2(0.027, 0.018), false, amber, 0.0045)
	_flush_player_lens(car, Vector2(tx - side * 0.125, 0.612), Vector2(0.025, 0.018), false, reverse, 0.0045)
	# A small triangular mounting pad leads into a short stalk and a flattened shell.
	_rounded_detail(car, Vector3(0.035, 0.052, 0.07), Vector3(side * 0.78, 0.858, -0.35), seal)
	var stem := _rounded_detail(car, Vector3(0.066, 0.018, 0.025), Vector3(side * 0.835, 0.87, -0.34), seal)
	stem.rotation.z = side * 0.12
	var housing := _rounded_detail(car, Vector3(0.101, 0.051, 0.068), Vector3(side * 0.927, 0.90, -0.345), paint)
	housing.rotation.y = side * 0.14
	var rim := _rounded_detail(car, Vector3(0.091, 0.043, 0.009), Vector3(side * 0.922, 0.90, -0.278), seal)
	rim.rotation.y = side * 0.14
	var glass := _rounded_detail(car, Vector3(0.080, 0.033, 0.004), Vector3(side * 0.921, 0.90, -0.269), Materials.shared("player_mirror_lens", Color("657681"), 0.8, 0.12))
	glass.rotation.y = side * 0.14

## Rounded tyre shoulders and a recessed alloy face, keeping the original rolling radius.
static func _build_player_wheel(pivot: Node3D, side: float) -> void:
	var rubber := Materials.shared("player_tyre", Color("222326"), 0.0, 0.87)
	var alloy := Materials.shared("player_alloy", Color("a5a9ad"), 0.72, 0.32)
	var recess := Materials.shared("player_wheel_recess", Color("282b2f"), 0.30, 0.55)
	var brake := Materials.shared("player_brake", Color("5c5d5f"), 0.6, 0.65)
	var tyre := Geometry.MB.new()
	var rows := []
	var colors := []
	for section in [[-0.115, 0.185], [-0.129, 0.215], [-0.128, 0.251], [-0.108, 0.278], [-0.075, 0.29], [0.075, 0.29], [0.108, 0.278], [0.128, 0.251], [0.129, 0.215], [0.115, 0.185]]:
		var ring := []
		var tint := []
		for i in 40:
			var angle := TAU * float(i) / 40.0
			ring.append(Vector3(section[0], section[1] * cos(angle), section[1] * sin(angle)))
			tint.append(Color.WHITE)
		rows.append(ring)
		colors.append(tint)
	tyre.add_grid(rows, colors)
	var tyre_node := MeshInstance3D.new()
	tyre_node.mesh = tyre.build()
	tyre_node.material_override = rubber
	pivot.add_child(tyre_node)
	for part in [[0.187, 0.224, recess], [0.143, 0.19, brake]]:
		var disc := Geometry.cylinder(part[0], part[0], part[1], part[2], Vector3.ZERO, 40)
		disc.rotation.z = PI * 0.5
		pivot.add_child(disc)
	var lip := MeshInstance3D.new()
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 0.174
	ring_mesh.outer_radius = 0.193
	ring_mesh.rings = 40
	ring_mesh.ring_segments = 8
	lip.mesh = ring_mesh
	lip.material_override = alloy
	lip.position.x = side * 0.121
	lip.rotation.z = PI * 0.5
	pivot.add_child(lip)
	for i in 5:
		for split in [-1.0, 1.0]:
			var angle: float = TAU * float(i) / 5.0 + float(split) * 0.075
			var spoke := Geometry.box(Vector3(0.018, 0.021, 0.128), alloy, Vector3(side * 0.119, 0.111 * cos(angle), 0.111 * sin(angle)))
			spoke.rotation.x = angle - PI * 0.5
			pivot.add_child(spoke)
	var hub := Geometry.cylinder(0.048, 0.048, 0.253, alloy, Vector3.ZERO, 24)
	hub.rotation.z = PI * 0.5
	pivot.add_child(hub)
	for i in 5:
		var angle := TAU * float(i) / 5.0
		var bolt := Geometry.cylinder(0.008, 0.008, 0.012, recess, Vector3(side * 0.131, 0.032 * cos(angle), 0.032 * sin(angle)), 8)
		bolt.rotation.z = PI * 0.5
		pivot.add_child(bolt)
	Geometry.merge_static_children(pivot, true)


## Kleinteile: Auspuff, Diffusor, Blinker, Rückfahrlicht, Kennzeichen mit Rahmen und Ziffern, Türgriffe,
## Nebelscheinwerfer, Kühlerlamellen, Dachantenne, Schlammlappen und Türgriffe am Transporter.
## Kennzeichen-Fläche nach hinten (+z) mit einem der vier Schilder aus dem Atlas.
static func _plate_face(size: Vector2, variant: int, pos: Vector3) -> MeshInstance3D:
	var key := "plate_face_%d_%s" % [variant, size]
	if not _cache.has(key):
		var hx := size.x * 0.5
		var hy := size.y * 0.5
		var v0 := float(variant) * 0.25
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(-hx, -hy, 0), Vector3(hx, -hy, 0), Vector3(-hx, hy, 0), Vector3(hx, hy, 0)])
		arrays[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector3.BACK])
		arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0, v0 + 0.25), Vector2(1, v0 + 0.25), Vector2(0, v0), Vector2(1, v0)])
		arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 2, 1, 1, 2, 3])   # im Uhrzeigersinn von hinten gesehen
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		_cache[key] = m
	if not _cache.has("plate_tex_mat"):
		var pm := StandardMaterial3D.new()
		pm.albedo_texture = load("res://textures/cars/plates.png")
		pm.roughness = 0.55
		pm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		_cache["plate_tex_mat"] = pm
	var mi := MeshInstance3D.new()
	mi.mesh = _cache[key]
	mi.material_override = _cache["plate_tex_mat"]
	mi.position = pos
	return mi


static func _car_details(car: Node3D, kind: int, paint: Material, bump: Material, ry: float, fy: float, player_body: bool = false) -> void:
	var chrome := Materials.shared("chrome", Color(0.80, 0.82, 0.86), 0.9, 0.22)
	var black := Materials.shared("plastic", Color(0.07, 0.07, 0.08), 0.0, 0.55)
	var amber := Materials.mat(Color(1.0, 0.52, 0.06), 0.0, 0.4, 0.5)
	var rev := Materials.mat(Color(0.95, 0.95, 0.90), 0.0, 0.3, 0.35)
	var refl := Materials.mat(Color(0.8, 0.05, 0.04), 0.0, 0.3, 0.4)
	var fog := Materials.shared("head", Color(1.0, 0.95, 0.78), 0.0, 0.3, 0.8)
	var plate_dark := Materials.shared("plate_dark", Color(0.10, 0.10, 0.12), 0.0, 0.6)
	# --- Heck
	if kind != 2:
		# Diffusor und Auspuff
		if not player_body: car.add_child(Geometry.box(Vector3(1.0, 0.05, 0.16), black, Vector3(0, 0.30, 1.78)))
		var pipes: Array = []
		match kind:
			1: pipes = [-0.46, 0.46]
			0: pipes = [0.56]
			_: pipes = [-0.56]
		if player_body: pipes = []
		for px in pipes:
			var pr := 0.055 if kind == 1 else 0.045
			var pipe := Geometry.cylinder(pr, pr, 0.16, chrome, Vector3(px, 0.27, 1.83), 14)
			pipe.rotation.x = PI * 0.5
			car.add_child(pipe)
			var hole := Geometry.cylinder(pr * 0.65, pr * 0.65, 0.165, black, Vector3(px, 0.27, 1.835), 12)
			hole.rotation.x = PI * 0.5
			car.add_child(hole)
		# Reflektoren im hinteren Stoßfänger
		for sx in [-1.0, 1.0]:
			if player_body:
				_flush_player_lens(car, Vector2(sx * 0.66, 0.39), Vector2(0.047, 0.015), false, refl, 0.003)
				continue
			car.add_child(Geometry.box(Vector3(0.10, 0.04, 0.012), refl, Vector3(sx * 0.66, 0.40, 1.856)))
		# drittes Bremslicht (Limousine, Coupé)
		if kind == 0:
			var brake_y := _player_skin_at(Vector2(0, 1.30), true, kind).y + 0.014
			car.add_child(Geometry.box(Vector3(0.34, 0.022, 0.03), car.get_meta("tail_mat"), Vector3(0, brake_y, 1.30)))
		elif kind == 1:
			var brake_y := 0.975 if player_body else _player_skin_at(Vector2(0, 1.38), true, kind).y + 0.014
			car.add_child(Geometry.box(Vector3(0.34, 0.022, 0.03), car.get_meta("tail_mat"), Vector3(0, brake_y, 1.20 if player_body else 1.38)))
	else:
		# Transporter: Türgriffe und Riegel hinten, Rücklicht-Details, Schlammlappen, Trittstufe
		for sx in [-1.0, 1.0]:
			car.add_child(Geometry.box(Vector3(0.03, 0.20, 0.03), chrome, Vector3(sx * 0.07, 1.22, 1.825)))
			var flap := Geometry.box(Vector3(0.26, 0.30, 0.02), black, Vector3(sx * 0.78, 0.30, Constants.WHEEL_Z + 0.44))
			car.add_child(flap)
		car.add_child(Geometry.box(Vector3(1.0, 0.05, 0.16), black, Vector3(0, 0.30, 1.80)))   # Trittstufe
		var pipe2 := Geometry.cylinder(0.045, 0.045, 0.16, chrome, Vector3(-0.55, 0.27, 1.85), 14)
		pipe2.rotation.x = PI * 0.5
		car.add_child(pipe2)
	# Kennzeichen: Rahmen und Ziffern
	var pz := 1.84 if kind != 2 else 1.88
	var py := ry - 0.20 if kind != 2 else 0.62
	if not player_body: car.add_child(Geometry.box(Vector3(0.45, 0.16, 0.014), plate_dark, Vector3(0, py, pz - 0.006)))
	if not player_body:   # Schild mit lesbarer Nummer (textures/cars/plates.png, vier ausgedachte Kennzeichen)
		car.add_child(_plate_face(Vector2(0.40, 0.10), kind % 4, Vector3(0, py, pz + 0.0105)))
	# --- Seiten: Türgriffe und Tankklappe
	var door_z := -0.60
	match kind:
		1: door_z = -0.30
		2: door_z = -1.05
		3: door_z = -0.45
		4: door_z = -0.45
	var hy := 0.74 if kind != 2 else 0.88
	for sx in [-1.0, 1.0]:
		if player_body: continue
		car.add_child(Geometry.box(Vector3(0.025, 0.030, 0.13), chrome, Vector3(sx * (0.913 if player_body else 0.935), hy, door_z + 0.55)))
		if kind != 1 and kind != 2:
			car.add_child(Geometry.box(Vector3(0.025, 0.030, 0.13), chrome, Vector3(sx * 0.935, hy, door_z + 1.25)))
	var fuel_position := Vector3(0.93, 0.72, 0.90) if player_body else Vector3(0.925, 0.80 if kind != 2 else 0.9, 1.25 if kind != 2 else 1.1)
	if player_body:
		_player_panel_seam(car, [Vector2(0.76, 0.865), Vector2(0.76, 0.925), Vector2(0.75, 0.935), Vector2(0.70, 0.935), Vector2(0.69, 0.925), Vector2(0.69, 0.865), Vector2(0.70, 0.855), Vector2(0.75, 0.855), Vector2(0.76, 0.865)], false, 1.0, 0.003, Materials.shared("player_panel_gap", Color("383034"), 0.0, 0.8))
	else:
		var cap := Geometry.cylinder(0.055, 0.055, 0.02, black, fuel_position, 12)
		cap.rotation.z = PI * 0.5
		car.add_child(cap)
	# --- Dach: Antenne (Limousine, Fließheck, Rundling) bzw. Haifischflosse
	match kind:
		0:
			car.add_child(Geometry.box(Vector3(0.06, 0.05, 0.18), black, Vector3(0, 1.47, 0.62)))
		1:
			car.add_child(Geometry.box(Vector3(0.05, 0.035, 0.14), black, Vector3(0, 1.26, 0.50)))
		3:
			car.add_child(Geometry.box(Vector3(0.05, 0.04, 0.16), black, Vector3(0, 1.42, 1.15)))
		4:
			var ant := Geometry.cylinder(0.008, 0.008, 0.40, black, Vector3(0.28, 1.70, 1.00), 6)
			car.add_child(ant)


## Varianten je Fahrzeugart (style 1, 2 ...): Taxi, Dachgepäck, Heckflügel, Dachträger, Lieferwagen mit Streifen,
## Warnleuchte, Surfbrett, Dachbox, Koffer, Wimpel. So sieht man Gegner schon von weitem an.
static func _car_style(car: Node3D, kind: int, style: int, paint: Material) -> void:
	var black := Materials.shared("plastic", Color(0.07, 0.07, 0.08), 0.0, 0.55)
	var chrome := Materials.shared("chrome", Color(0.80, 0.82, 0.86), 0.9, 0.22)
	var rail := Materials.shared("rack", Color(0.12, 0.12, 0.13), 0.5, 0.4)
	match kind:
		0:
			if style == 1:   # Taxi: Dachschild und Schachbrett-Streifen
				car.add_child(Geometry.box(Vector3(0.44, 0.14, 0.20), Materials.mat(Color(1.0, 0.92, 0.55), 0.0, 0.4, 0.9), Vector3(0, 1.52, 0.30)))
				car.add_child(Geometry.box(Vector3(0.46, 0.035, 0.22), black, Vector3(0, 1.445, 0.30)))
				var chk := Materials.mat(Color(1.0, 0.92, 0.55), 0.0, 0.5)
				for sx in [-1.0, 1.0]:
					car.add_child(Geometry.box(Vector3(0.012, 0.075, 2.0), black, Vector3(sx * 0.951, 0.70, 0.0)))
					for ci in 10:
						for ri in 2:
							if (ci + ri) % 2 == 0:
								car.add_child(Geometry.box(Vector3(0.014, 0.037, 0.2), chk, Vector3(sx * 0.952, 0.6815 + 0.037 * float(ri), -0.9 + 0.2 * float(ci))))
			else:   # Dachgepäck
				for sx in [-1.0, 1.0]:
					car.add_child(Geometry.box(Vector3(0.035, 0.035, 1.0), rail, Vector3(sx * 0.34, 1.47, 0.35)))
				for zz in [0.10, 0.60]:
					car.add_child(Geometry.box(Vector3(0.74, 0.03, 0.05), rail, Vector3(0, 1.47, zz)))
				car.add_child(Geometry.box(Vector3(0.74, 0.22, 0.46), Materials.shared("luggage", Color(0.45, 0.28, 0.14), 0.0, 0.7), Vector3(0, 1.60, 0.30)))
				car.add_child(Geometry.box(Vector3(0.76, 0.04, 0.06), black, Vector3(0, 1.60, 0.30)))
		1:
			# Heckflügel auf Stützen (Sportwagen)
			var wing_c := Materials.shared("carbon", Color(0.05, 0.05, 0.06), 0.4, 0.35)
			for sx in [-1.0, 1.0]:
				car.add_child(Geometry.box(Vector3(0.03, 0.22, 0.05), wing_c, Vector3(sx * 0.48, 1.0, 1.55)))
				car.add_child(Geometry.box(Vector3(0.04, 0.16, 0.34), paint, Vector3(sx * 0.80, 1.14, 1.60)))
			car.add_child(Geometry.box(Vector3(1.60, 0.05, 0.32), wing_c, Vector3(0, 1.12, 1.60)))
			car.add_child(Geometry.box(Vector3(1.56, 0.02, 0.05), paint, Vector3(0, 1.145, 1.50)))
		2:
			var cargo_top := 2.20
			if style == 1:   # Dachträger mit Leiter
				for sx in [-1.0, 1.0]:
					car.add_child(Geometry.box(Vector3(0.04, 0.04, 1.9), rail, Vector3(sx * 0.55, cargo_top + 0.03, 0.85)))
				for ci in 5:
					car.add_child(Geometry.box(Vector3(1.12, 0.03, 0.04), rail, Vector3(0, cargo_top + 0.03, 0.05 + 0.4 * float(ci))))
				for sx in [-1.0, 1.0]:
					car.add_child(Geometry.box(Vector3(0.03, 0.03, 1.7), chrome, Vector3(sx * 0.18, cargo_top + 0.09, 0.85)))
				for ci in 6:
					car.add_child(Geometry.box(Vector3(0.36, 0.025, 0.025), chrome, Vector3(0, cargo_top + 0.09, 0.1 + 0.3 * float(ci))))
			elif style == 2:   # Lieferwagen: farbiges Band um den Kasten
				var band := Materials.shared("band", Color(0.85, 0.12, 0.10), 0.0, 0.5)
				for sx in [-1.0, 1.0]:
					car.add_child(Geometry.box(Vector3(0.02, 0.30, 1.5), band, Vector3(sx * 0.922, 1.45, 0.80)))
				car.add_child(Geometry.box(Vector3(1.3, 0.30, 0.02), band, Vector3(0, 1.45, 1.812)))
			else:   # Pannenhelfer: orange Rundumleuchte auf dem Fahrerhaus
				var lamp := Geometry.cylinder(0.08, 0.10, 0.10, Materials.mat(Color(1.0, 0.55, 0.05), 0.0, 0.3, 2.2), Vector3(0, 1.16, -0.95), 12)
				car.add_child(lamp)
				car.add_child(Geometry.box(Vector3(0.30, 0.04, 0.16), black, Vector3(0, 1.10, -0.95)))
		3:
			if style == 1:   # Dachbox
				for sx in [-1.0, 1.0]:
					car.add_child(Geometry.box(Vector3(0.03, 0.04, 1.2), rail, Vector3(sx * 0.40, 1.44, 0.6)))
				for zz in [0.25, 0.95]:
					car.add_child(Geometry.box(Vector3(0.84, 0.03, 0.05), rail, Vector3(0, 1.46, zz)))
				car.add_child(Geometry.box(Vector3(0.70, 0.18, 1.00), Materials.shared("roofbox", Color(0.10, 0.11, 0.13), 0.3, 0.4), Vector3(0, 1.56, 0.6)))
				car.add_child(Geometry.box(Vector3(0.68, 0.02, 0.04), chrome, Vector3(0, 1.65, 0.6)))
			else:   # Surfbrett längs auf dem Dach, vorn und hinten spitz, mit Finne und Gurten
				var bmat := Materials.shared("board", Color(0.95, 0.95, 0.90), 0.0, 0.4)
				var board := Geometry.sphere(1.0, bmat, Vector3(0, 1.53, 0.55), 1.0, 14, 8)
				board.scale = Vector3(0.20, 0.035, 1.20)
				board.rotation.x = 0.04
				car.add_child(board)
				var bstripe := Geometry.sphere(1.0, Materials.shared("boardstripe", Color(0.12, 0.55, 0.85), 0.0, 0.4), Vector3(0, 1.545, 0.55), 1.0, 14, 8)
				bstripe.scale = Vector3(0.07, 0.03, 0.95)
				bstripe.rotation.x = 0.04
				car.add_child(bstripe)
				car.add_child(Geometry.box(Vector3(0.02, 0.10, 0.14), bmat, Vector3(0, 1.47, 1.45)))   # Finne
				for zz in [0.1, 1.0]:
					car.add_child(Geometry.box(Vector3(0.62, 0.03, 0.04), rail, Vector3(0, 1.465, zz)))
					car.add_child(Geometry.box(Vector3(0.30, 0.012, 0.035), Materials.shared("strap", Color(0.9, 0.35, 0.1), 0.0, 0.6), Vector3(0, 1.563, zz)))
		4:
			if style == 1:   # bunte Koffer auf dem Dach
				for sx in [-1.0, 1.0]:
					car.add_child(Geometry.box(Vector3(0.035, 0.035, 0.95), rail, Vector3(sx * 0.32, 1.52, 0.35)))
				for zz in [-0.05, 0.75]:
					car.add_child(Geometry.box(Vector3(0.72, 0.03, 0.04), rail, Vector3(0, 1.52, zz)))
				car.add_child(Geometry.box(Vector3(0.70, 0.22, 0.46), Materials.shared("case1", Color(0.80, 0.15, 0.15), 0.0, 0.6), Vector3(0, 1.66, 0.35)))
				car.add_child(Geometry.box(Vector3(0.56, 0.20, 0.40), Materials.shared("case2", Color(0.15, 0.45, 0.80), 0.0, 0.6), Vector3(0.02, 1.87, 0.33)))
				car.add_child(Geometry.box(Vector3(0.74, 0.04, 0.06), black, Vector3(0, 1.66, 0.35)))
			else:   # Wimpel an der Antenne
				var flag := Geometry.box(Vector3(0.02, 0.14, 0.26), Materials.mat(Color(1.0, 0.85, 0.1), 0.0, 0.5, 0.3), Vector3(0.28, 2.0, 1.12))
				car.add_child(flag)


## Lamps are instanced per car; braking never changes another vehicle's lights.
static func set_braking(car: Node3D, braking: bool) -> void:
	if not car.has_meta("tail_mat"):
		return
	var tail: StandardMaterial3D = car.get_meta("tail_mat")
	tail.albedo_color = Color("f34e43") if braking else Color("b5292d")
	tail.emission = tail.albedo_color
	tail.emission_energy_multiplier = 3.2 if braking else 1.1
	if tail.has_meta("streak"):
		(tail.get_meta("streak") as ShaderMaterial).set_shader_parameter("energy", tail.emission_energy_multiplier)

## Purposeful graphite/amber pursuit kit; no transparent halos or roadway beams.
static func decorate_hunter(car: Node3D) -> void:
	if car.has_meta("model"):   # Polizeimodell bringt Lichtbalken und Lackierung schon mit
		car.set_meta("hunter", true)
		return
	var amber := Materials.shared("hunter_trim", Color("f9b357"), 0.15, 0.65, 0.18)
	var graphite := Materials.shared("hunter_kit", Color("15232b"), 0.25, 0.75)
	for side in [-1.0, 1.0]:
		car.add_child(Geometry.box(Vector3(0.045, 0.13, 2.55), amber, Vector3(side * 0.92, 0.56, 0)))
		car.add_child(Geometry.box(Vector3(0.15, 0.34, 0.10), graphite, Vector3(side * 0.45, 0.52, -1.87)))
	car.add_child(Geometry.box(Vector3(1.4, 0.07, 0.35), graphite, Vector3(0, 1.02, 1.45)))
	car.add_child(Geometry.box(Vector3(1.4, 0.09, 0.10), amber, Vector3(0, 0.36, -1.86)))
	car.set_meta("hunter", true)
