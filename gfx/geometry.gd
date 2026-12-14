extends RefCounted
## Gemeinsamer Mesh-Baukasten, Primitive, Verschmelzen und PackedScene-Vorlagen.

const Constants := preload("res://gfx/constants.gd")


## Bounds in the node's local space, including nested, rotated and scaled mesh children.
## Include the origin so empty roots and asymmetrical objects remain conservative.
static func local_bounds(node: Node3D) -> AABB:
	var bounds := node.get_aabb() as AABB if node is MeshInstance3D and node.mesh != null else AABB()
	for child in node.get_children():
		if child is Node3D:
			bounds = bounds.merge(child.transform * local_bounds(child))
	return bounds


static func plane(size: Vector2, m: Material, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = size
	mi.mesh = pm
	mi.material_override = m
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static func box(size: Vector3, m: Material, pos: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = m
	mi.position = pos
	return mi


static func cylinder(top_r: float, bottom_r: float, h: float, m: Material, pos: Vector3 = Vector3.ZERO, segs: int = 12) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = top_r
	cm.bottom_radius = bottom_r
	cm.height = h
	cm.radial_segments = segs
	cm.rings = 1
	mi.mesh = cm
	mi.material_override = m
	mi.position = pos
	return mi


static func sphere(r: float, m: Material, pos: Vector3 = Vector3.ZERO, squash: float = 1.0, segs: int = 12, rings: int = 6) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0 * squash
	sm.radial_segments = segs
	sm.rings = rings
	mi.mesh = sm
	mi.material_override = m
	mi.position = pos
	return mi


# ---------------------------------------------------------------- Eigene Körper (flach schattiert)
## Konvexer Körper aus Punkten und Flächen (Indexlisten). Normalen zeigen nach außen.
static func poly(verts: Array, faces: Array, m: Material) -> MeshInstance3D:
	var center := Vector3.ZERO
	for v in verts:
		center += v as Vector3
	center /= float(verts.size())
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for f in faces:
		var order: Array = (f as Array).duplicate()
		var a: Vector3 = verts[order[0]]
		var b: Vector3 = verts[order[1]]
		var c: Vector3 = verts[order[2]]
		var n := (b - a).cross(c - a).normalized()
		var centroid := Vector3.ZERO
		for idx in order:
			centroid += verts[idx] as Vector3
		centroid /= float(order.size())
		if n.dot(centroid - center) > 0.0:
			order.reverse()   # Normale zeigt schon nach außen = gegen den Uhrzeigersinn; Godot will im Uhrzeigersinn
		else:
			n = -n            # Normale für die Beleuchtung nach außen drehen
		for k in range(1, order.size() - 1):
			for idx in [order[0], order[k], order[k + 1]]:
				st.set_normal(n)
				st.add_vertex(verts[idx])
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = m
	return mi


## Kasten, der oben einen anderen (z. B. kleineren, verschobenen) Querschnitt hat als unten.
static func frustum(by: float, ty: float, bz0: float, bz1: float, bhw: float,
		tz0: float, tz1: float, thw: float, m: Material) -> MeshInstance3D:
	var verts := [
		Vector3(-bhw, by, bz0), Vector3(bhw, by, bz0), Vector3(bhw, by, bz1), Vector3(-bhw, by, bz1),
		Vector3(-thw, ty, tz0), Vector3(thw, ty, tz0), Vector3(thw, ty, tz1), Vector3(-thw, ty, tz1),
	]
	var faces := [[0, 1, 2, 3], [4, 5, 6, 7], [0, 1, 5, 4], [3, 2, 6, 7], [0, 3, 7, 4], [1, 2, 6, 5]]
	return poly(verts, faces, m)


# ---------------------------------------------------------------- Mesh-Baukasten
## Sammelt Dreiecke (mit Normalen und Vertexfarben) zu einem einzigen Mesh.
class MB:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()

	## rows: Liste von Ringen (jeder Ring = Liste von Punkten, geschlossen). colors: gleiche Form.
	## flat = true: Kanten bleiben hart (Felsen), sonst glatte Schattierung.
	func add_grid(rows: Array, colors: Array, flat: bool = false, closed: bool = true, center_override: Vector3 = Vector3.INF) -> void:
		var nr := rows.size()
		var nc := (rows[0] as Array).size()
		var ncq := nc if closed else nc - 1   # Zahl der Vierecke je Ring
		var mid := nr / 2
		var center := Vector3.ZERO
		for p in rows[mid]:
			center += p as Vector3
		center /= float(nc)
		if center_override != Vector3.INF:
			center = center_override
		# Ausrichtung an einer Stelle prüfen, die nicht entartet ist (doppelte Ringe/Punkte erlaubt)
		var oi := mid
		for i0 in range(nr - 1):
			var ii := (mid + i0) % (nr - 1)
			if ((rows[ii + 1][0] as Vector3) - (rows[ii][0] as Vector3)).length() > 1e-4 and ((rows[ii][1] as Vector3) - (rows[ii][0] as Vector3)).length() > 1e-4:
				oi = ii
				break
		var a: Vector3 = rows[oi][0]
		var b: Vector3 = rows[oi + 1][0]
		var c: Vector3 = rows[oi + 1][1]
		# s = +1: (a,b,c) läuft gegen den Uhrzeigersinn von außen gesehen (Godot will im Uhrzeigersinn)
		var s := 1.0 if (b - a).cross(c - a).dot(a - center) > 0.0 else -1.0
		var base := verts.size()
		var acc := PackedVector3Array()
		acc.resize(nr * nc)
		for i in range(nr - 1):
			for j in range(ncq):
				var j1 := (j + 1) % nc
				var p00: Vector3 = rows[i][j]
				var p01: Vector3 = rows[i][j1]
				var p10: Vector3 = rows[i + 1][j]
				var p11: Vector3 = rows[i + 1][j1]
				var n1 := (p10 - p00).cross(p11 - p00) * s
				var n2 := (p11 - p00).cross(p01 - p00) * s
				if flat:
					_tri(p00, p11, p10, n1, colors[i][j], colors[i + 1][j1], colors[i + 1][j], s)
					_tri(p00, p01, p11, n2, colors[i][j], colors[i][j1], colors[i + 1][j1], s)
				else:
					acc[i * nc + j] += n1 + n2
					acc[(i + 1) * nc + j] += n1
					acc[(i + 1) * nc + j1] += n1 + n2
					acc[i * nc + j1] += n2
		if flat:
			return
		for i in range(nr):
			for j in range(nc):
				verts.append(rows[i][j])
				norms.append(acc[i * nc + j].normalized())
				cols.append(colors[i][j])
		for i in range(nr - 1):
			for j in range(ncq):
				var j1 := (j + 1) % nc
				var q00 := base + i * nc + j
				var q01 := base + i * nc + j1
				var q10 := base + (i + 1) * nc + j
				var q11 := base + (i + 1) * nc + j1
				if s > 0.0:
					idx.append_array([q00, q11, q10, q00, q01, q11])
				else:
					idx.append_array([q00, q10, q11, q00, q11, q01])

	func _tri(a: Vector3, b: Vector3, c: Vector3, n: Vector3, ca: Color, cb: Color, cc: Color, s: float) -> void:
		var base := verts.size()
		var nn := n.normalized()
		var col := Color((ca.r + cb.r + cc.r) / 3.0, (ca.g + cb.g + cc.g) / 3.0, (ca.b + cb.b + cc.b) / 3.0)
		if s > 0.0:
			verts.append_array([a, b, c])
		else:
			verts.append_array([a, c, b])
		for k in 3:
			norms.append(nn)
			cols.append(col)
		idx.append_array([base, base + 1, base + 2])

	func build() -> ArrayMesh:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_NORMAL] = norms
		arrays[Mesh.ARRAY_COLOR] = cols
		arrays[Mesh.ARRAY_INDEX] = idx
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		return m


## Normalen glätten: Punkte an derselben Stelle (doppelte Ringe an Fenster- und Farbwechseln) bekommen eine gemeinsame
## Normale, solange ihre Normalen weniger als `max_angle` Grad auseinanderliegen; schärfere Kanten bleiben hart.
## Beseitigt die senkrechten Schattierungsstreifen an den Stationen der Karosserie.
static func weld_normals(m: ArrayMesh, max_angle: float = 50.0) -> ArrayMesh:
	var out := ArrayMesh.new()
	var limit := cos(deg_to_rad(max_angle))
	for si in m.get_surface_count():
		var arr: Array = m.surface_get_arrays(si)
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var norms: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var groups := {}
		for i in verts.size():
			var v := verts[i]
			var key := Vector3i(roundi(v.x * 2000.0), roundi(v.y * 2000.0), roundi(v.z * 2000.0))
			if groups.has(key):
				(groups[key] as PackedInt32Array).append(i)
			else:
				groups[key] = PackedInt32Array([i])
		var result := norms.duplicate()
		for key in groups:
			var g: PackedInt32Array = groups[key]
			if g.size() < 2:
				continue
			for i in g:
				var acc := Vector3.ZERO
				for j in g:
					if norms[i].dot(norms[j]) >= limit:
						acc += norms[j]
				if acc.length_squared() > 1e-8:
					result[i] = acc.normalized()
		arr[Mesh.ARRAY_NORMAL] = result
		arr[Mesh.ARRAY_TANGENT] = null
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		out.surface_set_material(si, m.surface_get_material(si))
	return out


## Weiche Zwischenwerte aus Stützpunkten [[t, wert], ...].
static func _interp(keys: Array, t: float) -> float:
	if t <= (keys[0] as Array)[0]:
		return (keys[0] as Array)[1]
	for i in range(1, keys.size()):
		var kb: Array = keys[i]
		if t <= kb[0]:
			var ka: Array = keys[i - 1]
			var u: float = (t - float(ka[0])) / (float(kb[0]) - float(ka[0]))
			u = u * u * (3.0 - 2.0 * u)
			return lerpf(float(ka[1]), float(kb[1]), u)
	return (keys[keys.size() - 1] as Array)[1]


static func _interp_lin(keys: Array, t: float) -> float:
	if t <= (keys[0] as Array)[0]:
		return (keys[0] as Array)[1]
	for i in range(1, keys.size()):
		var kb: Array = keys[i]
		if t <= kb[0]:
			var ka: Array = keys[i - 1]
			var u: float = (t - float(ka[0])) / (float(kb[0]) - float(ka[0]))
			return lerpf(float(ka[1]), float(kb[1]), u)
	return (keys[keys.size() - 1] as Array)[1]


## Karosserie-Körper: Querschnitte (abgerundete Rechtecke) entlang der Fahrzeuglänge.
## p: z0, z1, top, bot (Stützpunkte über t=0..1), w (halbe Breite), wpow (Rundung der Enden),
## n (2 = Ellipse, größer = kantiger), colfn (optional: Color(t, sn, y)).
static func _loft(mb: MB, p: Dictionary) -> void:
	var z0: float = p["z0"]
	var z1: float = p["z1"]
	var top: Array = p["top"]
	var bot: Array = p["bot"]
	var w: float = p["w"]
	var wpow: float = p.get("wpow", 3.0)
	var wexp: float = p.get("wexp", 0.45)
	var n: float = p.get("n", 3.0)
	var stations: int = p.get("stations", 18)
	var ncols: int = p.get("cols", 24)
	var colfn: Callable = p.get("colfn", Callable())
	var rows := []
	var colrows := []
	for s in range(stations + 1):
		var t := float(s) / float(stations)
		var z := lerpf(z0, z1, t)
		var wt := w * pow(maxf(0.0, 1.0 - pow(absf(2.0 * t - 1.0), wpow)), wexp)
		var yt := _interp(top, t)
		var yb := _interp(bot, t)
		var yc := (yt + yb) * 0.5
		var hb := maxf((yt - yb) * 0.5, 0.005)
		var ring := []
		var cring := []
		for k in range(ncols):
			var ang := TAU * float(k) / float(ncols)
			var cs := cos(ang)
			var sn := sin(ang)
			var x := wt * signf(cs) * pow(absf(cs), 2.0 / n)
			var y := yc + hb * signf(sn) * pow(absf(sn), 2.0 / n)
			ring.append(Vector3(x, y, z))
			cring.append(colfn.call(t, sn, y) if colfn.is_valid() else Color.WHITE)
		rows.append(ring)
		colrows.append(cring)
	mb.add_grid(rows, colrows)


## Auto: Das verschmolzene Modell gibt es je Art und Stil nur einmal als Vorlage (mit einem Platzhalter-Lack), jedes
## Auto ist eine Kopie, die Meshes und Materialien teilt und nur den Lack tauscht. Das Verschmelzen kostet beim Bauen
## einige Millisekunden und darf nicht bei jedem neuen Gegner passieren (siehe prewarm_cars).
static func _pack_template(root: Node3D) -> PackedScene:
	# PackedScene besitzt die Vorlage als referenzgezählte Ressource statt als
	# verwaisten Knotenbaum. Alle Nachkommen müssen zum gepackten Root gehören.
	var pending: Array[Node] = []
	pending.assign(root.get_children())
	while not pending.is_empty():
		var child: Node = pending.pop_back()
		child.owner = root
		pending.append_array(child.get_children())
	var scene := PackedScene.new()
	var error := scene.pack(root)
	root.free()
	assert(error == OK, "Grafikvorlage konnte nicht gepackt werden")
	return scene


## Fasst alle einfachen Kinder (mit eigenem Material, ohne eigene Kinder) zusammen: ein Mesh ohne Schatten, eines mit
## Schatten, je eine Fläche pro Material. Ohne `any_mesh` nur Ebenen und Boxen; Hügel mit Shader-Parametern und
## Knoten mit Kindern (Radnaben) bleiben unverändert.
static func merge_static_children(n: Node3D, any_mesh: bool = false) -> void:
	var parts := {false: [], true: []}   # Schlüssel: wirft Schatten?
	var merged: Array[Node] = []
	for c in n.get_children():
		var mi := c as MeshInstance3D
		if mi == null or mi.get_child_count() > 0 or mi.material_override == null or not mi.visible:
			continue
		if mi.mesh == null or not (any_mesh or mi.mesh is PlaneMesh or mi.mesh is BoxMesh):
			continue
		var casts: bool = mi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parts[casts].append([mi.mesh, mi.transform, mi.material_override])
		merged.append(mi)
	for c in merged:
		n.remove_child(c)
		c.free()
	for casts in [false, true]:
		var list: Array = parts[casts]
		if list.is_empty():
			continue
		var out := MeshInstance3D.new()
		out.mesh = _merge_meshes(list)
		if not casts:
			out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(out)


## Fertiges Bauteil: Boxen zusammenfassen, weiche Sichtgrenze setzen, zunächst verborgen.
static func _feature_finish(n: Node3D) -> Node3D:
	merge_static_children(n)
	for c in n.get_children():
		var g := c as GeometryInstance3D
		if g != null:
			g.visibility_range_end = Constants.FEAT_FADE_END
			g.visibility_range_end_margin = 20.0
			g.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	n.visible = false
	return n


static func _rot_box(size: Vector3, m: Material, pos: Vector3, rz: float) -> MeshInstance3D:
	var mi := box(size, m, pos)
	mi.rotation.z = rz
	return mi


## Felsböschung vom Wiesenrand schräg hinunter in die Schlucht. Richtung dir (waagerechter Anteil) zeigt zum See.
static func _slope_box(m: Material, start: Vector3, dir_h: Vector3, size_across: float, y_tilt_axis: int) -> MeshInstance3D:
	var dir := dir_h * cos(Constants.BANK_ANGLE) + Vector3(0.0, -sin(Constants.BANK_ANGLE), 0.0)
	var up := Vector3(0.0, cos(Constants.BANK_ANGLE), 0.0) + dir_h * sin(Constants.BANK_ANGLE)
	var centre := start + dir * (Constants.BANK_LEN * 0.5) - up * 0.5
	var mi: MeshInstance3D
	if y_tilt_axis == 0:   # Böschung quer zur Straße (lange Seite in x)
		mi = box(Vector3(size_across, 1.0, Constants.BANK_LEN), m, centre)
		mi.rotation.x = dir_h.z * Constants.BANK_ANGLE
	else:   # Böschung längs der Straße (lange Seite in z)
		mi = box(Vector3(Constants.BANK_LEN, 1.0, size_across), m, centre)
		mi.rotation.z = -dir_h.x * Constants.BANK_ANGLE
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # sonst zeichnen die Stoßfugen der Stücke dunkle Linien
	return mi


## Dreiecke [a, b, c, Farbe a, b, c, Außennormale] zu einem Netz mit der Windung, die Godot als Vorderseite zeichnet.
static func _mesh_from_tris(tris: Array) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for t in tris:
		var a: Vector3 = t[0]
		var b: Vector3 = t[1]
		var c3: Vector3 = t[2]
		var ca: Color = t[3]
		var cb: Color = t[4]
		var cc: Color = t[5]
		var nrm: Vector3 = t[6]
		# Godot: Vorderseite = im Uhrzeigersinn von außen gesehen -> (b-a)x(c-a) zeigt dann nach innen
		if (b - a).cross(c3 - a).dot(nrm) > 0.0:
			var tmp := b
			b = c3
			c3 = tmp
			var tc := cb
			cb = cc
			cc = tc
		var pts := [a, b, c3]
		var cs := [ca, cb, cc]
		for k in 3:
			st.set_color(cs[k])
			st.set_normal(nrm)
			st.add_vertex(pts[k])
	return st.commit()


# ---------------------------------------------------------------- Landschaft
static func _tube(mb: MB, a: Vector3, b: Vector3, r0: float, r1: float, col: Color, ncols: int = 7, flare: float = 0.0, col_top: Color = Color(-1, 0, 0)) -> void:
	var axis := b - a
	var dir := axis.normalized()
	var up := Vector3.UP if absf(dir.y) < 0.99 else Vector3.RIGHT
	var u := dir.cross(up).normalized()
	var v := dir.cross(u).normalized()
	var rows := []
	var colrows := []
	var steps := [0.0, 0.12, 0.45, 0.8, 1.0, 1.0]
	for si in steps.size():
		var sv: float = steps[si]
		var c := a + axis * sv
		var r := lerpf(r0, r1, sv) + flare * maxf(0.0, 1.0 - sv * 6.0)
		if si == steps.size() - 1:
			r = 0.001   # oberes Ende schließen
		var ring := []
		var cring := []
		for k in ncols:
			var ang := TAU * float(k) / float(ncols)
			ring.append(c + (u * cos(ang) + v * sin(ang)) * r)
			var cc := col
			if col_top.r >= 0.0:
				cc = col.lerp(col_top, sv)
			cring.append(cc.darkened(0.35 * maxf(0.0, 1.0 - sv * 4.0)))
		rows.append(ring)
		colrows.append(cring)
	mb.add_grid(rows, colrows)


static func _blob(mb: MB, c: Vector3, r: float, squash: float, amp: float, col_top: Color, col_bot: Color,
		nz: FastNoiseLite, rows_n: int = 7, cols_n: int = 10, flat: bool = false) -> void:
	var rows := []
	var colrows := []
	for i in range(rows_n + 1):
		var phi := PI * float(i) / float(rows_n)
		var ring := []
		var cring := []
		for j in cols_n:
			var th := TAU * float(j) / float(cols_n)
			var dir := Vector3(sin(phi) * cos(th), cos(phi), sin(phi) * sin(th))
			var f := 1.0 + nz.get_noise_3d(dir.x * 1.8 + c.x * 0.37, dir.y * 1.8 + c.y * 0.37, dir.z * 1.8 + c.z * 0.37) * amp
			ring.append(c + Vector3(dir.x * r * f, dir.y * r * f * squash, dir.z * r * f))
			var cc := col_bot.lerp(col_top, smoothstep(-0.7, 0.9, dir.y))
			var vv := 1.0 + nz.get_noise_3d(dir.x * 4.0 + 9.0, dir.y * 4.0, dir.z * 4.0) * 0.24
			cring.append(Color(cc.r * vv, cc.g * vv, cc.b * vv))
		rows.append(ring)
		colrows.append(cring)
	mb.add_grid(rows, colrows, flat)


static func _noise(seed_value: int) -> FastNoiseLite:
	var nz := FastNoiseLite.new()
	nz.seed = seed_value
	nz.frequency = 1.0
	return nz


## Sammelt die Eckpunkte aller Teile mit demselben Material (für _merge_meshes).
class MergeGroup:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var t := PackedFloat32Array()
	var c := PackedColorArray()
	var u := PackedVector2Array()
	var i := PackedInt32Array()
	var has_color := false


class CardMB:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()

	## Karte mit Mittelpunkt c, halber Breite ax und halber Länge ay (ay zeigt zur Spitze, uv.y = 0).
	func add_card(c: Vector3, ax: Vector3, ay: Vector3, crown: Vector3, up_bias: float, col: Color) -> void:
		var base := verts.size()
		var corners := [c - ax - ay, c + ax - ay, c - ax + ay, c + ax + ay]
		var cuv := [Vector2(0, 1), Vector2(1, 1), Vector2(0, 0), Vector2(1, 0)]
		for i in 4:
			var p: Vector3 = corners[i]
			var n := ((p - crown) + Vector3(0, up_bias, 0)).normalized()
			verts.append(p)
			norms.append(n)
			cols.append(col)
			uvs.append(cuv[i])
		idx.append_array([base, base + 1, base + 2, base + 1, base + 3, base + 2])

	func add_to(m: ArrayMesh, mat: Material) -> void:
		if verts.is_empty():
			return
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_NORMAL] = norms
		arrays[Mesh.ARRAY_COLOR] = cols
		arrays[Mesh.ARRAY_TEX_UV] = uvs
		arrays[Mesh.ARRAY_INDEX] = idx
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		m.surface_set_material(m.get_surface_count() - 1, mat)


static func _rand_basis(rng: RandomNumberGenerator) -> Basis:
	var axis := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized()
	return Basis(axis, rng.randf() * TAU)


## Einzelnes Dreieck mit flacher Schattierung; die Vorderseite zeigt zur Seite von `hint`.
static func _ftri(mb: MB, a: Vector3, b: Vector3, c: Vector3, col: Color, hint: Vector3) -> void:
	var n := (c - a).cross(b - a)
	if n.length() < 0.000001:
		return
	var bb := b
	var cc := c
	if n.dot(hint) < 0.0:
		bb = c
		cc = b
		n = -n
	mb._tri(a, bb, cc, n, col, col, col, 1.0)


## Blattbüschel/Zweig: gefaltete, spitze Raute (4 Dreiecke) von `root` nach außen, Spitze hängt durch.
static func _slab(mb: MB, root: Vector3, dir: Vector3, length: float, width: float, droop: float, col: Color) -> void:
	var tip := root + dir * length + Vector3(0, -droop * length, 0)
	var side := Vector3.UP.cross(dir).normalized()
	var mid := root + dir * length * 0.42 + Vector3(0, -droop * length * 0.30, 0)
	var ridge := mid + Vector3(0, width * 0.30, 0)
	var ml := mid + side * width
	var mr := mid - side * width
	var lt := Color(col.r * 1.10, col.g * 1.10, col.b * 1.10)
	var dk := Color(col.r * 0.88, col.g * 0.88, col.b * 0.88)
	_ftri(mb, root, ml, ridge, lt, Vector3.UP)
	_ftri(mb, ml, tip, ridge, col, Vector3.UP)
	_ftri(mb, tip, mr, ridge, dk, Vector3.UP)
	_ftri(mb, mr, root, ridge, col, Vector3.UP)


## Verschmilzt mehrere Meshes zu einem: parts = Liste von [Mesh, Transform3D]. Teile mit demselben Material
## landen in derselben Fläche, die Zeichenaufrufe hängen also nur an der Zahl der Materialien, nicht der Bäume.
static func _merge_meshes(parts: Array) -> ArrayMesh:
	var groups := {}
	for part in parts:
		var mesh: Mesh = part[0]
		var xf: Transform3D = part[1]
		for si in mesh.get_surface_count():
			var mat: Material = part[2] if part.size() > 2 else mesh.surface_get_material(si)
			var arr: Array = mesh.surface_get_arrays(si)
			if not groups.has(mat):
				groups[mat] = MergeGroup.new()
			var g: MergeGroup = groups[mat]
			var base := g.v.size()
			var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			g.v.append_array(xf * verts)
			var norms = arr[Mesh.ARRAY_NORMAL]
			if norms != null:
				var nb := xf.basis.inverse().transposed()   # stimmt auch bei ungleichmäßiger Skalierung
				var nt: PackedVector3Array = Transform3D(nb, Vector3.ZERO) * (norms as PackedVector3Array)
				if not nb.get_scale().is_equal_approx(Vector3.ONE):
					for ni in nt.size():
						nt[ni] = nt[ni].normalized()
				g.n.append_array(nt)
			var cols = arr[Mesh.ARRAY_COLOR]
			# Normal-mapped surfaces need their tangent basis after batching too.
			var tangents = arr[Mesh.ARRAY_TANGENT]
			if tangents != null:
				var source_t: PackedFloat32Array = tangents
				var handedness := -1.0 if xf.basis.determinant() < 0.0 else 1.0
				for ti in range(0, source_t.size(), 4):
					var direction := (xf.basis * Vector3(source_t[ti], source_t[ti + 1], source_t[ti + 2])).normalized()
					g.t.append_array(PackedFloat32Array([direction.x, direction.y, direction.z, source_t[ti + 3] * handedness]))
			if cols != null:
				g.c.append_array(cols as PackedColorArray)
				g.has_color = true
			else:
				var white := PackedColorArray()
				white.resize(verts.size())
				white.fill(Color.WHITE)
				g.c.append_array(white)   # Teile ohne Vertexfarbe: weiß, damit die Felder gleich lang bleiben
			var uvs = arr[Mesh.ARRAY_TEX_UV]
			if uvs != null:
				g.u.append_array(uvs as PackedVector2Array)
			var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX].duplicate()
			for ii in idx.size():
				idx[ii] += base
			g.i.append_array(idx)
	var out := ArrayMesh.new()
	for mat in groups:
		var g: MergeGroup = groups[mat]
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = g.v
		if g.n.size() == g.v.size():
			arrays[Mesh.ARRAY_NORMAL] = g.n
		if g.t.size() == g.v.size() * 4:
			arrays[Mesh.ARRAY_TANGENT] = g.t
		if g.has_color and g.c.size() == g.v.size():
			arrays[Mesh.ARRAY_COLOR] = g.c
		if g.u.size() == g.v.size():
			arrays[Mesh.ARRAY_TEX_UV] = g.u
		arrays[Mesh.ARRAY_INDEX] = g.i
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		out.surface_set_material(out.get_surface_count() - 1, mat)
	return out
