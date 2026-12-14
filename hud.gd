extends Control
## Centered score, health at left, toolbar at right, speed and powers below.
## Drawing uses the shared UI palette; toolbar buttons consume GUI input before driving.
## main.gd füllt jeden Frame die Felder und ruft queue_redraw() auf.

const UI := preload("res://ui/style.gd")
signal pause_requested
signal settings_requested
signal mute_requested
var _actions: Array[Button] = []
var event_text := ""
var combo_text := ""
var combo_fraction := 0.0

var score := 0
var best := 0
var record_flash := false
var condition := 1.0   # Zustand des Autos: 1 = heil, 0 = Schrott
var kmh := 0.0
var kmh_max := 200.0
var pedal := ""
var turbo_on := false
var boost := 0.0        # Füllstand der Boost-Leiste (0..1)
var boost_chain := 0    # laufende Boost-Kette
var big_text := ""      # großer Schriftzug in der Bildmitte (TAKEDOWN!)
var big_t := 0.0        # Restzeit des Schriftzugs (s, echte Zeit)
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
var _last_condition := -1.0

# Strecken-Modus
var track := false
var track_name := ""
var gate_hint: Dictionary = {}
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
	for entry in [["pause", "Pause", pause_requested], ["settings", "Einstellungen", settings_requested], ["sound", "Ton", mute_requested]]:
		var button := UI.button("", entry[0])
		button.tooltip_text = entry[1]
		button.pressed.connect(func(): entry[2].emit())
		add_child(button)
		_actions.append(button)
	resized.connect(_layout_actions)
	call_deferred("_layout_actions")


func _process(delta: float) -> void:
	_t += delta
	if big_t > 0.0:   # echte Zeit: der Schriftzug läuft auch in der Takedown-Zeitlupe normal ab
		big_t = maxf(0.0, big_t - delta / maxf(Engine.time_scale, 0.05))
		queue_redraw()
	# Punkte zählen sichtbar hoch
	_shown_score = move_toward(_shown_score, float(score), maxf(30.0, absf(float(score) - _shown_score) * 8.0) * delta)
	if _last_condition >= 0.0 and condition < _last_condition - 0.001:
		_hurt = 1.0
	_last_condition = condition
	_hurt = maxf(0.0, _hurt - delta * 1.6)


static func layout_rects(view: Vector2, k: float) -> Dictionary:
	var compact := view.x / k < 700.0
	var m := 12.0 * k if compact else 20.0 * k
	var score_w := minf(208.0 * k, view.x * 0.60)
	var health_w := minf(140.0 * k, (view.x - 2 * m - 8 * k) * 0.5) if compact else 190.0 * k
	var speed_w := minf(104.0 * k, view.x * 0.27) if compact else 148.0 * k
	return {
		"score": Rect2((view.x - score_w) * 0.5, m, score_w, 42.0 * k),
		"health": Rect2(m, m + 50 * k if compact else m, health_w, 54.0 * k),
		"actions": Rect2(view.x - m - 156.0 * k, m + 50.0 * k if compact else m, 156.0 * k, 48.0 * k),
		"time": Rect2(m if compact else view.x - m - 208.0 * k, m + 112.0 * k if compact else m + 60.0 * k, health_w if compact else 208.0 * k, 76.0 * k),
		"speed": Rect2(view.x - m - speed_w, view.y - m - (114.0 if compact else 158.0) * k, speed_w, (64.0 if compact else 106.0) * k),
		"route": Rect2((view.x - minf(view.x - 2.0 * m, 550.0 * k)) * 0.5, view.y - m - 42.0 * k, minf(view.x - 2.0 * m, 550.0 * k), 42.0 * k),
	}


static func scoring_popup_rect(view: Vector2, k: float) -> Rect2:
	var compact := view.x / k < 700.0
	var width := minf(view.x - 24 * k, 420 * k)
	return Rect2((view.x - width) * 0.5, maxf((216 if compact else 150) * k, view.y * 0.25), width, 36 * k)


func _layout_actions() -> void:
	var k := UI.scale_for_control(self)
	var r: Rect2 = layout_rects(size, k)["actions"]
	for i in _actions.size():
		_actions[i].theme = UI.theme(k)
		_actions[i].custom_minimum_size = Vector2(48, 48) * k
		_actions[i].position = r.position + Vector2(float(i) * 54.0 * k, 0)
		_actions[i].size = Vector2(48, 48) * k


func set_actions_enabled(on: bool) -> void:
	for button in _actions:
		button.disabled = not on


func _txt(value: String, pos: Vector2, fs: int, color: Color, _outline: int = 0, align: int = HORIZONTAL_ALIGNMENT_LEFT, width: float = -1.0) -> void:
	UI.text(self, value, pos, fs, color, width, align, fs >= 26)


func _draw() -> void:
	var k := UI.scale_for_control(self)
	var compact := size.x / k < 700.0
	var rects := layout_rects(size, k)
	var r: Rect2 = rects["score"]
	UI.panel(self, r)
	UI.draw_icon(self, "star", Rect2(r.position + Vector2(10, 12) * k, Vector2(18, 18) * k), UI.ACCENT)
	UI.text(self, str(int(round(_shown_score))), r.position + Vector2(36, 29) * k, int(22 * k), UI.TEAL if record_flash else UI.TEXT, r.size.x - 46 * k, HORIZONTAL_ALIGNMENT_LEFT, true)
	r = rects["health"]
	UI.panel(self, r)
	var hc: Color = UI.TEAL if condition > 0.5 else (UI.ACCENT if condition > 0.25 else UI.DANGER)
	UI.draw_icon(self, "health", Rect2(r.position + Vector2(12, 10) * k, Vector2(22, 22) * k), hc)
	UI.text(self, "ZUSTAND", r.position + Vector2(42, 20) * k, int(11 * k), UI.MUTED)
	UI.text(self, "%d %%" % roundi(condition * 100.0), r.position + Vector2(42, 37) * k, int(16 * k), UI.DANGER if condition <= 0.25 else UI.TEXT, r.size.x - 52 * k, HORIZONTAL_ALIGNMENT_LEFT, true)
	var segs := 10   # Balken in Zehnteln: man sieht, wie viel noch geht
	for i in segs:
		var w := (r.size.x - 24.0 * k) / float(segs)
		var on := float(i) + 0.5 < condition * float(segs)
		draw_rect(Rect2(r.position + Vector2(12 * k + float(i) * w, 45 * k), Vector2(w - 2 * k, 3 * k)), hc if on else UI.EDGE)
	# Status pills sit below the centered score, or below the right toolbar on phones.
	r = rects["actions"] if compact else rects["score"]
	var by := r.end.y + 8.0 * k
	if safe_t > 0.0:
		UI.panel(self, Rect2(r.position.x, by, r.size.x, 30 * k))
		UI.draw_icon(self, "shield", Rect2(r.position.x + 8 * k, by + 6 * k, 18 * k, 18 * k), UI.TEAL)
		UI.text(self, "SICHER %.1f s" % safe_t, Vector2(r.position.x + 32 * k, by + 21 * k), int(12 * k), UI.TEAL)
		by += 36.0 * k
	if combo_text != "":
		UI.panel(self, Rect2(r.position.x, by, r.size.x, 32 * k))
		UI.text(self, combo_text, Vector2(r.position.x + 12 * k, by + 21 * k), int(14 * k), UI.ACCENT, r.size.x - 24 * k, HORIZONTAL_ALIGNMENT_LEFT, true)
		draw_rect(Rect2(r.position.x + 12 * k, by + 27 * k, (r.size.x - 24 * k) * combo_fraction, 2 * k), UI.ACCENT)
	if _hurt > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(1.0, 0.12, 0.12, _hurt * 0.07))

	if not hide_speedo:
		r = rects["speed"]
		UI.panel(self, r)
		UI.text(self, "TEMPO", r.position + Vector2(12 if compact else 14, 14 if compact else 22) * k, int((10 if compact else 12) * k), UI.MUTED)
		UI.text(self, str(roundi(kmh)), r.position + Vector2(12 if compact else 14, 42 if compact else 67) * k, int((30 if compact else 44) * k), UI.ACCENT if turbo_on else UI.TEXT, r.size.x - 28 * k, HORIZONTAL_ALIGNMENT_RIGHT, true)
		UI.text(self, "km/h", r.position + Vector2(14, 54 if compact else 87) * k, int((10 if compact else 13) * k), UI.MUTED, r.size.x - 28 * k, HORIZONTAL_ALIGNMENT_RIGHT)
		draw_rect(Rect2(r.position + Vector2(14, 59 if compact else 95) * k, Vector2(r.size.x - 28 * k, 3 * k)), UI.EDGE)
		draw_rect(Rect2(r.position + Vector2(14, 59 if compact else 95) * k, Vector2((r.size.x - 28 * k) * clampf(kmh / maxf(kmh_max, 1.0), 0, 1), 3 * k)), UI.ACCENT if turbo_on else UI.TEAL)
	_draw_boost(rects["speed"], k)   # auch im Cockpit (dort ohne Tacho-Panel darüber)
	if track:
		_draw_track(size, k, 12 * k)

	var y := size.y - 62.0 * k
	var max_powers := 3 if compact else 5
	for i in mini(powers.size(), max_powers):
		var p: Array = powers[i]
		var name: String = p[0]
		var remaining: float = p[1]
		_pw_max[name] = maxf(float(_pw_max.get(name, 0.0)), remaining)
		var width := minf(220.0 * k, size.x * 0.42)
		var pr := Rect2(12 * k, y - 40 * k, width, 34 * k)
		UI.panel(self, pr)
		var symbol := "shield" if name in ["SCHILD", "GEIST"] else ("clock" if name.contains("ZEIT") else "bolt")
		UI.draw_icon(self, symbol, Rect2(pr.position + Vector2(8, 7) * k, Vector2(20, 20) * k), p[2])
		UI.text(self, name, pr.position + Vector2(34, 21) * k, int(11 * k), UI.TEXT, width - 82 * k)
		UI.text(self, "%.0fs" % remaining, pr.position + Vector2(0, 21) * k, int(12 * k), UI.MUTED, width - 10 * k, HORIZONTAL_ALIGNMENT_RIGHT)
		draw_rect(Rect2(pr.position + Vector2(8, 30) * k, Vector2((width - 16 * k) * clampf(remaining / maxf(float(_pw_max[name]), 0.01), 0, 1), 2 * k)), p[2])
		y -= 40 * k
	if powers.size() > max_powers:
		UI.text(self, "+%d Effekte" % (powers.size() - max_powers), Vector2(18 * k, y - 12 * k), int(12 * k), UI.TEXT)
	if big_t > 0.0:
		_draw_big(k)
	if event_text != "" or (trick != "" and trick_a > 0.0):
		var message := event_text if event_text != "" else trick
		# Scoring feedback belongs in the middle, above the road's vanishing point.
		var plus := message.rfind("+")
		if plus > 0:
			message = message.substr(plus) + " · " + message.left(plus).strip_edges()
		var event := scoring_popup_rect(size, k)
		if compact and cockpit and track:
			event.position.y = maxf(event.position.y, 260 * k)
		var w := event.size.x
		UI.panel(self, event)
		UI.text(self, message, event.position + Vector2(10, 25) * k, int(17 * k), UI.ACCENT, w - 20 * k, HORIZONTAL_ALIGNMENT_CENTER, true)


static func track_route_rect(view: Vector2, k: float, cockpit_view: bool) -> Rect2:
	var rect: Rect2 = layout_rects(view, k)["route"]
	if cockpit_view:
		if view.x / k < 700:
			rect.size.y = 30 * k
			rect.position.y = view.y - 12 * k - rect.size.y
		else:
			rect.position.y = 120 * k
	return rect

## Großer Schriftzug: springt groß auf, federt auf Normalgröße zurück und blendet am Ende aus.
func _draw_big(k: float) -> void:
	var age := 1.2 - big_t
	var pop := 1.0 + 0.6 * exp(-age * 9.0)            # Aufspringen
	var alpha := clampf(big_t / 0.3, 0.0, 1.0)         # Ausblenden
	# feste Schriftgröße, skaliert per Transformation: jede neue Größe würde einen eigenen Glyphen-Cache anlegen
	var fs := int(58.0 * k)
	var center := Vector2(size.x * 0.5, size.y * 0.43)
	draw_set_transform(center * (1.0 - pop), 0.0, Vector2(pop, pop))
	var y := center.y + fs * 0.35
	var col := Color(1.0, 0.62, 0.15, alpha)
	UI.text(self, big_text, Vector2(4 * k, y + 4 * k), fs, Color(0, 0, 0, 0.55 * alpha), size.x, HORIZONTAL_ALIGNMENT_CENTER, true)
	UI.text(self, big_text, Vector2(0, y), fs, col, size.x, HORIZONTAL_ALIGNMENT_CENTER, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Boost-Leiste direkt unter dem Tacho: füllt sich orange, pulsiert kurz vor voll, beim Boost leuchtet sie.
func _draw_boost(r: Rect2, k: float) -> void:
	var bar := Rect2(r.position + Vector2(0, r.size.y + 6 * k), Vector2(r.size.x, 18 * k))
	var fill := clampf(boost, 0.0, 1.0)
	var col := Color(1.0, 0.55, 0.12)
	var glow := 0.0
	if turbo_on:
		fill = 1.0
		col = Color(1.0, 0.82, 0.32).lerp(Color(1.0, 0.42, 0.08), 0.5 + 0.5 * sin(_t * 18.0))
		glow = 1.0
	elif boost > 0.8:
		var p := 0.5 + 0.5 * sin(_t * 12.0)
		col = col.lerp(Color(1.0, 0.92, 0.55), p)
		glow = 0.5 * p
	if glow > 0.0:   # Schein um die Leiste
		draw_rect(bar.grow(4 * k), Color(col, 0.18 * glow))
	draw_rect(bar, Color(0.02, 0.03, 0.04, 0.80))
	# schräge Segmente wie bei einer Arcade-Anzeige
	var inner := Rect2(bar.position + Vector2(3, 3) * k, bar.size - Vector2(6, 6) * k)
	var segs := 12
	var sw := inner.size.x / float(segs)
	for i in segs:
		var f0 := float(i) / float(segs)
		if f0 >= fill:
			break
		var w := minf(sw, inner.size.x * fill - sw * float(i)) - 2 * k
		if w <= 1.0:
			break
		var x0 := inner.position.x + sw * float(i)
		var pts := PackedVector2Array([Vector2(x0 + 3 * k, inner.position.y), Vector2(x0 + w + 3 * k, inner.position.y), Vector2(x0 + w, inner.end.y), Vector2(x0, inner.end.y)])
		draw_colored_polygon(pts, col)
	var label := "BOOST ×%d" % boost_chain if turbo_on and boost_chain > 1 else "BOOST"
	UI.text(self, label, bar.position + Vector2(0, bar.size.y + 15 * k), int(13 * k), col if (turbo_on or boost > 0.8) else UI.MUTED, -1.0, HORIZONTAL_ALIGNMENT_LEFT, true)


func _draw_track(view: Vector2, k: float, _margin: float) -> void:
	var rects := layout_rects(view, k)
	var r: Rect2 = rects["time"]
	UI.panel(self, r)
	UI.draw_icon(self, "clock", Rect2(r.position + Vector2(12, 12) * k, Vector2(18, 18) * k), UI.DANGER if time_left < 10 else UI.MUTED)
	UI.text(self, "+%ds ZEIT" % roundi(pop_v) if pop_a > 0.0 else "RESTZEIT", r.position + Vector2(38, 25) * k, int(11 * k), UI.TEAL if pop_a > 0.0 else UI.MUTED, r.size.x - 50 * k)
	var fs := 28 if view.x / k < 700 else 34
	UI.text(self, "%d:%04.1f" % [int(time_left) / 60, fmod(maxf(time_left, 0.0), 60.0)], r.position + Vector2(12, 60) * k, int(fs * k), UI.DANGER if time_left < 10 else UI.TEXT, r.size.x - 24 * k, HORIZONTAL_ALIGNMENT_LEFT, true)
	r = track_route_rect(view, k, cockpit)
	var slim := r.size.y < 40 * k
	var hint_color := UI.ACCENT if gate_hint.is_empty() or gate_hint.get("finish", false) else UI.TEAL
	var caption := "%s · %d/%d" % [track_name, sect, sect_n]
	if not gate_hint.is_empty():
		# Ten-metre increments stay readable instead of flickering at motorway speed.
		caption = "%s · %dm" % [gate_hint["text"], ceili(maxf(gate_hint["distance"], 0) / 10.0) * 10]
	UI.panel(self, r)
	UI.draw_icon(self, "clock" if not gate_hint.is_empty() and not gate_hint.get("finish", false) else "flag", Rect2(r.position + Vector2(10, 5 if slim else 9) * k, Vector2(18 if slim else 20, 18 if slim else 20) * k), hint_color)
	UI.text(self, caption, r.position + Vector2(38, 19 if slim else 22) * k, int(12 * k), UI.TEXT, r.size.x - 52 * k, HORIZONTAL_ALIGNMENT_LEFT, not gate_hint.is_empty())
	var bar := Rect2(r.position + Vector2(38, 24 if slim else 30) * k, Vector2(r.size.x - 52 * k, (2 if slim else 3) * k))
	draw_rect(bar, UI.EDGE)
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * progress, bar.size.y)), UI.TEAL)
	for mark in marks:
		draw_circle(bar.position + Vector2(bar.size.x * mark, 1.5 * k), 3 * k, UI.MUTED)
	_draw_countdown(view, k)


func _draw_countdown(view: Vector2, k: float) -> void:
	if time_left <= 0.0 or time_left > 10.0:
		return
	# Keep urgency inside the timer card instead of covering other HUD fields on phones.
	var r: Rect2 = layout_rects(view, k)["time"]
	draw_rect(Rect2(r.position + Vector2(12 * k, r.size.y - 5 * k), Vector2(r.size.x - 24 * k, 2 * k)), UI.DANGER)
