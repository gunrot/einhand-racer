extends Control
## Arcade-Anzeige: Punkte oben links, Herzen oben Mitte, Tempo-Anzeige unten rechts,
## Powerups als leuchtende Balken unten links. Alles wird im Code gezeichnet.
## main.gd füllt jeden Frame die Felder und ruft queue_redraw() auf.

var score := 0
var best := 0
var record_flash := false
var health := 5
var max_health := 5
var kmh := 0.0
var kmh_max := 200.0
var pedal := ""
var turbo_on := false
var cockpit := false       # Cockpit-Ansicht: Streckenleiste oben statt unten, damit sie das Armaturenbrett nicht verdeckt
var hide_speedo := false   # im Cockpit zeigt das Kombiinstrument das Tempo
var trick := ""
var trick_a := 0.0
var safe_t := 0.0
var powers: Array = []        # je Eintrag: [Name, Restzeit, Farbe]
var _pw_max := {}             # größte beobachtete Dauer je Powerup (für die Balkenlänge)
var _safe_max := 1.0
var _t := 0.0
var _shown_score := 0.0
var _hurt := 0.0
var _last_health := -1

# Strecken-Modus
var track := false
var track_name := ""
var time_left := 0.0
var progress := 0.0
var marks := PackedFloat32Array()
var marks_done := 0
var sect := 1
var sect_n := 1
var diff := 0.0
var pop_a := 0.0
var pop_v := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _process(delta: float) -> void:
	_t += delta
	# Punkte zählen sichtbar hoch
	_shown_score = move_toward(_shown_score, float(score), maxf(30.0, absf(float(score) - _shown_score) * 8.0) * delta)
	if _last_health >= 0 and health < _last_health:
		_hurt = 1.0
	_last_health = health
	_hurt = maxf(0.0, _hurt - delta * 1.6)


func _txt(text: String, pos: Vector2, size: int, col: Color, outline: int = 8, align: int = HORIZONTAL_ALIGNMENT_LEFT, width: float = -1.0) -> void:
	var f := ThemeDB.fallback_font
	draw_string_outline(f, pos, text, align, width, size, outline, Color(0.05, 0.03, 0.10, 0.95))
	draw_string(f, pos, text, align, width, size, col)


func _heart(c: Vector2, s: float, fill: Color, edge: Color) -> void:
	var tri := PackedVector2Array([c + Vector2(-0.50, -0.04) * s, c + Vector2(0.50, -0.04) * s, c + Vector2(0.0, 0.56) * s])
	var lobe := 0.29 * s
	for k in 2:   # Umriss zuerst, etwas größer
		var grow := 1.0 if k == 0 else 0.0
		var col := edge if k == 0 else fill
		var e := 0.07 * s * grow
		draw_circle(c + Vector2(-0.24, -0.12) * s, lobe + e, col)
		draw_circle(c + Vector2(0.24, -0.12) * s, lobe + e, col)
		var t2 := PackedVector2Array([c + Vector2(-0.52, -0.02) * s + Vector2(-e, 0), c + Vector2(0.52, -0.02) * s + Vector2(e, 0), c + Vector2(0.0, 0.60) * s + Vector2(0, e * 1.6)])
		if k == 1:
			t2 = tri
		draw_colored_polygon(t2, col)


func _draw() -> void:
	var vs := size
	var k := clampf(vs.y / 720.0, 0.75, 2.2)
	var m := 26.0 * k

	# ---- Punkte (oben links)
	_txt("SCORE", Vector2(m, m + 18.0 * k), int(22 * k), Color(1.0, 0.55, 0.25), int(7 * k))
	var sc_col := Color(1.0, 0.92, 0.35)
	if record_flash and int(_t * 5.0) % 2 == 0:
		sc_col = Color(0.55, 1.0, 0.55)
	_txt("%d" % int(round(_shown_score)), Vector2(m, m + 78.0 * k), int(64 * k), sc_col, int(12 * k))
	_txt("BEST %d" % maxi(best, score), Vector2(m, m + 108.0 * k), int(22 * k), Color(0.65, 0.85, 1.0), int(7 * k))
	if trick != "" and trick_a > 0.0:
		var a := clampf(trick_a * 2.0, 0.0, 1.0)
		_txt(trick, Vector2(m, m + 148.0 * k), int(30 * k), Color(1.0, 0.62, 0.15, a), int(9 * k))

	# ---- Leben (oben Mitte): Herzen
	var hs := 38.0 * k
	var gap := hs * 1.18
	var hx := vs.x * 0.5 - gap * (float(max_health) - 1.0) * 0.5
	var hy := m + 16.0 * k
	for i in max_health:
		var c := Vector2(hx + gap * float(i), hy)
		var full := i < health
		var pulse := 1.0
		if full and health <= 1:
			pulse = 1.0 + 0.10 * sin(_t * 9.0)   # letztes Leben pocht
		if full:
			_heart(c, hs * pulse, Color(1.0, 0.2, 0.28), Color(0.25, 0.02, 0.08))
			draw_circle(c + Vector2(-0.30, -0.22) * hs, 0.08 * hs, Color(1.0, 0.8, 0.85, 0.9))
		else:
			_heart(c, hs * 0.92, Color(0.14, 0.10, 0.16, 0.75), Color(0.45, 0.40, 0.50, 0.9))
	if _hurt > 0.0:
		var fl := Color(1.0, 0.1, 0.1, _hurt * 0.25)
		draw_rect(Rect2(Vector2.ZERO, vs), fl)

	# ---- Unverletzlich (unter den Herzen)
	if safe_t > 0.0:
		_safe_max = maxf(_safe_max, safe_t)
		var bw := 300.0 * k
		var bh := 18.0 * k
		var bx := vs.x * 0.5 - bw * 0.5
		var by := hy + hs * 0.95
		var f := clampf(safe_t / _safe_max, 0.0, 1.0)
		var blink := 1.0
		if safe_t < 1.0:
			blink = 0.55 + 0.45 * sin(_t * 18.0)   # läuft gleich ab: blinkt
		draw_rect(Rect2(bx - 3, by - 3, bw + 6, bh + 6), Color(0.05, 0.03, 0.10, 0.85))
		draw_rect(Rect2(bx, by, bw * f, bh), Color(0.35, 0.95, 1.0, blink))
		draw_rect(Rect2(bx, by, bw * f, bh * 0.4), Color(1.0, 1.0, 1.0, 0.35 * blink))
		_txt("UNVERLETZLICH  %.1f" % safe_t, Vector2(bx, by + bh + 22.0 * k), int(22 * k), Color(0.7, 1.0, 1.0, blink), int(7 * k), HORIZONTAL_ALIGNMENT_CENTER, bw)
	else:
		_safe_max = 1.0

	# ---- Tempo (unten rechts): Bogen-Tacho
	if not hide_speedo:
		var r := 92.0 * k
		var cc := Vector2(vs.x - m - r - 8.0 * k, vs.y - m - r * 0.78)
		var a0 := deg_to_rad(135.0)
		var a1 := deg_to_rad(405.0)
		var fr := clampf(kmh / maxf(kmh_max, 1.0), 0.0, 1.0)
		draw_arc(cc, r, a0, a1, 48, Color(0.05, 0.03, 0.10, 0.75), 20.0 * k, true)
		var gcol := Color(0.35, 1.0, 0.45).lerp(Color(1.0, 0.85, 0.2), clampf(fr * 2.0, 0.0, 1.0)).lerp(Color(1.0, 0.25, 0.15), clampf(fr * 2.0 - 1.0, 0.0, 1.0))
		if turbo_on:
			gcol = Color(1.0, 0.55 + 0.25 * sin(_t * 30.0), 0.1)
		if fr > 0.01:
			draw_arc(cc, r, a0, a0 + (a1 - a0) * fr, 48, gcol, 14.0 * k, true)
		for i in 11:   # Skalenstriche
			var an := a0 + (a1 - a0) * float(i) / 10.0
			var d := Vector2(cos(an), sin(an))
			draw_line(cc + d * (r + 14.0 * k), cc + d * (r + (24.0 if i % 5 == 0 else 19.0) * k), Color(1, 1, 1, 0.55), 2.0 * k)
		_txt("%d" % int(round(kmh)), cc + Vector2(-r, 14.0 * k), int(60 * k), Color(1, 1, 1), int(11 * k), HORIZONTAL_ALIGNMENT_CENTER, r * 2.0)
		_txt("KM/H", cc + Vector2(-r, 44.0 * k), int(20 * k), Color(0.65, 0.85, 1.0), int(7 * k), HORIZONTAL_ALIGNMENT_CENTER, r * 2.0)
		if pedal != "":
			_txt(pedal, cc + Vector2(-r * 1.6, -r - 30.0 * k), int(20 * k), Color(1.0, 0.9, 0.5), int(7 * k), HORIZONTAL_ALIGNMENT_CENTER, r * 3.2)

	if track:
		_draw_track(vs, k, m)

	# ---- Powerups (unten links): Balken mit Restzeit
	var cw := 270.0 * k
	var ch := 34.0 * k
	var py := vs.y - m - 70.0 * k
	var seen := {}
	for p in powers:
		var nm: String = p[0]
		var tt: float = p[1]
		var col: Color = p[2]
		seen[nm] = true
		_pw_max[nm] = maxf(float(_pw_max.get(nm, 0.0)), tt)
		var fq := clampf(tt / maxf(float(_pw_max[nm]), 0.01), 0.0, 1.0)
		var blink := 1.0
		if tt < 2.0:
			blink = 0.5 + 0.5 * sin(_t * 16.0)
		var x := m
		draw_rect(Rect2(x - 3, py - 3, cw + 6, ch + 6), Color(0.05, 0.03, 0.10, 0.85))
		draw_rect(Rect2(x, py, cw, ch), col.darkened(0.65))
		draw_rect(Rect2(x, py, cw * fq, ch), Color(col.r, col.g, col.b, blink))
		draw_rect(Rect2(x, py, cw * fq, ch * 0.38), Color(1, 1, 1, 0.28 * blink))
		_txt(nm, Vector2(x + 10.0 * k, py + ch - 8.0 * k), int(22 * k), Color.WHITE, int(7 * k))
		_txt("%.1f" % tt, Vector2(x, py + ch - 8.0 * k), int(22 * k), Color.WHITE, int(7 * k), HORIZONTAL_ALIGNMENT_RIGHT, cw - 10.0 * k)
		py -= ch + 12.0 * k
	for nm in _pw_max.keys():
		if not seen.has(nm):
			_pw_max.erase(nm)


## Zeit oben rechts, Fortschrittsleiste mit Checkpoint-Marken unten in der Mitte.
func _draw_track(vs: Vector2, k: float, m: float) -> void:
	var low := time_left < 10.0
	var tc := Color(1.0, 0.95, 0.5)
	if low:
		tc = Color(1.0, 0.25, 0.2) if int(_t * 4.0) % 2 == 0 else Color(1.0, 0.7, 0.2)
	var mins := int(time_left) / 60
	var secs := fmod(time_left, 60.0)
	_txt("ZEIT", Vector2(vs.x - m - 150.0 * k, m + 18.0 * k), int(22 * k), Color(0.65, 0.85, 1.0), int(7 * k), HORIZONTAL_ALIGNMENT_RIGHT, 150.0 * k)
	_txt("%d:%04.1f" % [mins, secs], Vector2(vs.x - m - 260.0 * k, m + 78.0 * k), int(64 * k), tc, int(12 * k), HORIZONTAL_ALIGNMENT_RIGHT, 260.0 * k)
	if pop_a > 0.0:
		var a := clampf(pop_a, 0.0, 1.0)
		var up := (2.0 - pop_a) * 18.0 * k
		_txt("+%d s" % int(round(pop_v)), Vector2(vs.x - m - 260.0 * k, m + 118.0 * k - up), int(40 * k), Color(0.4, 1.0, 0.5, a), int(10 * k), HORIZONTAL_ALIGNMENT_RIGHT, 260.0 * k)

	_draw_countdown(vs, k)
	var bw := minf(vs.x * 0.34, 480.0 * k)
	var bh := 16.0 * k
	var bx := vs.x * 0.5 - bw * 0.5
	var by := vs.y - m - 30.0 * k
	if cockpit:
		bh = 9.0 * k
		by = 6.0 * k
	draw_rect(Rect2(bx - 4, by - 4, bw + 8, bh + 8), Color(0.05, 0.03, 0.10, 0.85))
	draw_rect(Rect2(bx, by, bw, bh), Color(0.16, 0.13, 0.26))
	draw_rect(Rect2(bx, by, bw * progress, bh), Color(1.0, 0.8, 0.2))
	draw_rect(Rect2(bx, by, bw * progress, bh * 0.4), Color(1, 1, 1, 0.3))
	for i in marks.size():
		var mx := bx + bw * marks[i]
		var passed := i < marks_done
		draw_rect(Rect2(mx - 2.0 * k, by - 7.0 * k, 4.0 * k, bh + 14.0 * k), Color(0.3, 1.0, 0.8) if passed else Color(0.9, 0.95, 1.0))
	# Zielflagge
	var fx := bx + bw
	draw_rect(Rect2(fx + 6.0 * k, by - 10.0 * k, 4.0 * k, bh + 20.0 * k), Color(0.9, 0.9, 0.95))
	for ry in 3:
		for cx in 3:
			var cc := Color(0.05, 0.05, 0.06) if (ry + cx) % 2 == 0 else Color(1, 1, 1)
			draw_rect(Rect2(fx + 10.0 * k + 6.0 * k * float(cx), by - 10.0 * k + 6.0 * k * float(ry), 6.0 * k, 6.0 * k), cc)
	# Wagenmarke
	var px := bx + bw * progress
	if cockpit:
		draw_rect(Rect2(px - 3.0 * k, by - 4.0 * k, 6.0 * k, bh + 8.0 * k), Color(1.0, 0.3, 0.25))
		_txt("ETAPPE %d/%d" % [sect, sect_n], Vector2(bx - 190.0 * k, by + bh + 2.0 * k), int(18 * k), Color(0.85, 0.92, 1.0), int(6 * k), HORIZONTAL_ALIGNMENT_RIGHT, 180.0 * k)
		return
	draw_colored_polygon(PackedVector2Array([Vector2(px, by - 4.0 * k), Vector2(px - 9.0 * k, by - 18.0 * k), Vector2(px + 9.0 * k, by - 18.0 * k)]), Color(1.0, 0.3, 0.25))
	_txt("%s   ETAPPE %d/%d" % [track_name, sect, sect_n], Vector2(bx, by - 26.0 * k), int(20 * k), Color(0.85, 0.92, 1.0), int(7 * k), HORIZONTAL_ALIGNMENT_CENTER, bw)
	# Schwierigkeit
	var dn := clampi(int(ceil(diff * 4.0)), 1, 5)
	var dx := bx + bw * 0.5 - 2.0 * 14.0 * k
	for d in 5:
		draw_circle(Vector2(dx + 14.0 * k * float(d), by + bh + 16.0 * k), 4.5 * k, Color(1.0, 0.45, 0.15) if d < dn else Color(0.25, 0.22, 0.35))


## Letzte 10 Sekunden: riesige Zahl in der Bildmitte, pocht bei jedem Sekundenwechsel.
func _draw_countdown(vs: Vector2, k: float) -> void:
	if time_left <= 0.0 or time_left > 10.0:
		return
	var n := int(ceil(time_left))
	var frac := time_left - floorf(time_left)          # 0.99 direkt nach dem Wechsel, fällt auf 0
	var base := 230.0 * k
	var sz := int(base * (1.0 + 0.40 * pow(frac, 6.0)))
	var col := Color(1.0, 0.25, 0.2) if n > 3 else Color(1.0, 0.12, 0.1)
	col.a = 0.55 + 0.45 * smoothstep(0.0, 0.5, frac) if n > 3 else 0.95
	var w := 420.0 * k
	var cy := vs.y * 0.36 + float(sz) * 0.36
	_txt("%d" % n, Vector2(vs.x * 0.5 - w * 0.5, cy), sz, col, int(26.0 * k), HORIZONTAL_ALIGNMENT_CENTER, w)
	_txt("ZEIT!" if n > 3 else "ZEIT!!!", Vector2(vs.x * 0.5 - w * 0.5, cy + 52.0 * k), int(40 * k), Color(1.0, 0.9, 0.5, 0.95), int(10 * k), HORIZONTAL_ALIGNMENT_CENTER, w)
