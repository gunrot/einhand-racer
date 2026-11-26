extends RefCounted
## Auswertung am Spielende: Titel, Punkte, Sterne und Tabellenzeilen für das Ergebnisbild.
## Reine Berechnung ohne Spielzustand und ohne Speichern; main.gd legt die Werte nur noch ab.

const Tracks := preload("res://tracks.gd")
const Records := preload("res://records.gd")


## Stand des Laufs, wie er zum Spielende vorliegt.
## `trk` ist leer im Endlos-Modus; `old_time` die bisherige Bestzeit der Strecke (0 = keine).
static func summarize(trk: Dictionary, score: int, best: int, kills: int, distance: float, level: int, run_time: float, time_left: float, end_kind: String, trk_len: float, cp_done: int, cp_total: int, old_time: float) -> Dictionary:
	var r := {
		"score": score, "best": best, "record": score > best, "tbonus": 0, "title": "GAME OVER", "sub": "",
		"extra": "", "good": false, "stars": -1, "rows": [], "rank": "", "finished": false, "new_best_time": false,
	}
	var rows: Array = []
	if not trk.is_empty():
		var fin := end_kind == "finish"
		r["finished"] = fin
		r["sub"] = str(trk["name"])
		if fin:
			var tbonus := int(time_left * 30.0)
			r["tbonus"] = tbonus
			r["score"] = score + tbonus
			r["record"] = r["score"] > best
			r["stars"] = 3 if run_time <= float(trk["gold"]) else (2 if run_time <= float(trk["silver"]) else 1)
			r["new_best_time"] = old_time <= 0.0 or run_time < old_time
			r["title"] = "ZIEL!"
			r["good"] = true
			r["extra"] = "NEUE BESTZEIT!" if r["new_best_time"] else ""
			rows = [["Zeit", Tracks.format_time(run_time)], ["Zeitbonus", str(tbonus)]]
		else:
			r["title"] = "ZEIT ABGELAUFEN" if end_kind == "time" else "GAME OVER"
			rows = [["Noch bis zum Ziel", "%d m" % maxi(int(trk_len - distance), 0)], ["Etappe", "%d / %d" % [cp_done + 1, cp_total + 1]]]
		if r["record"]:
			r["best"] = r["score"]
		rows.append(["Gegner abgeschossen", str(kills)])
		rows.append(["Rekord", str(r["best"])])
	else:
		if r["record"]:
			r["best"] = score
		r["rank"] = Records.rank_title(score)
		rows = [["Gefahren", "%d m" % int(distance)], ["Gegner abgeschossen", str(kills)], ["Abschnitt", str(level)], ["Rekord", str(r["best"])]]
	r["rows"] = rows
	return r
