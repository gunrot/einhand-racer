class_name Credits
extends RefCounted
## Abspann: alles, was nicht aus diesem Projekt stammt (wie web3d/js/credits.js). Neue Quellen hier und in CREDITS.txt ergänzen.

const PH := "https://polyhaven.com/a/"
## Reihenfolge = Dateien audio/m1.mp3, m2.mp3 …
const SONGS := [
	["Super Wreck Roadway", "Umplix", "https://opengameart.org/content/super-wreck-roadway", "CC0 1.0"],
	["Rock City Ransom", "Ragnar Random", "https://ragnarrandom.itch.io/rock-music-for-games", "CC0 1.0"],
	["Hammer of the Berserker", "Ragnar Random", "https://ragnarrandom.itch.io/rock-music-for-games", "CC0 1.0"],
	["Bustin Loose W Lead", "Jason Shaw, Audionautix.com", "https://audionautix.com/free-music/rock", "CC BY 4.0"],
	["Line Of Fire", "Jason Shaw, Audionautix.com", "https://audionautix.com/free-music/rock", "CC BY 4.0"],
	["Rock Your World", "Jason Shaw, Audionautix.com", "https://audionautix.com/free-music/rock", "CC BY 4.0"],
	["Punk", "HoliznaCC0", "https://freemusicarchive.org/music/holiznacc0/rock-montage", "CC0 1.0"],
	["Classic", "HoliznaCC0", "https://freemusicarchive.org/music/holiznacc0/rock-montage", "CC0 1.0"],
	["Grunge", "HoliznaCC0", "https://freemusicarchive.org/music/holiznacc0/rock-montage", "CC0 1.0"],
	["Jams", "HoliznaCC0", "https://freemusicarchive.org/music/holiznacc0/rock-montage", "CC0 1.0"],
	["Americana", "HoliznaCC0", "https://freemusicarchive.org/music/holiznacc0/rock-montage", "CC0 1.0"],
]
## Überschrift, Zeilen (Name, Urheber, Adresse), Lizenz
const LIST := [
	["Idee und Spielleitung", [["gunrot", "", "https://github.com/gunrot/einhand-racer"]], ""],
	["Programm", [["Claude", "Anthropic", "https://claude.ai"]], ""],
	["Musik", [], "CC0 1.0"],
	["Musik", [], "CC BY 4.0"],
	["Oberflächen und Pflanzen", [
		["Asphalt 02", "Rob Tuytel", PH + "asphalt_02"],
		["Plastered Wall", "Amal Kumar", PH + "plastered_wall"],
		["Clay Roof Tiles 02", "Amal Kumar", PH + "clay_roof_tiles_02"],
		["Old Stone Wall", "Charlotte Baglioni", PH + "old_stone_wall"],
		["Leafy Grass", "Charlotte Baglioni", PH + "leafy_grass"],
		["Shrub 04", "Rico Cilliers", PH + "shrub_04"],
		["Island Tree 02", "Rico Cilliers, Rob Tuytel", PH + "island_tree_02"],
		["Fir Tree 01", "Rico Cilliers, Rob Tuytel", PH + "fir_tree_01"]], "Poly Haven · CC0 1.0"],
	["Karte von Fürth", [["Bayerische Vermessungsverwaltung", "Häuser: Grundrisse, Höhen und Dächer, verändert", "https://www.geodaten.bayern.de"]], "CC BY 4.0"],
	["Karte von Fürth", [["© OpenStreetMap-Mitwirkende", "Straßen, Bahn, Bäume und Grünflächen", "https://www.openstreetmap.org/copyright"]], "ODbL 1.0"],
	["Felsen", [["Rock 030", "ambientCG", "https://ambientcg.com/view?id=Rock030"]], "CC0 1.0"],
	["Schrift", [["Barlow Condensed", "The Barlow Project Authors", "https://github.com/jpt/barlow"]], "SIL Open Font License 1.1"],
	["3D-Technik", [["Godot Engine", "Juan Linietsky, Ariel Manzur, Godot Engine contributors", "https://godotengine.org/license"]], "MIT"],
	["Selbst gemacht", [["Autos, Strecken, Häuser und Fahrgeräusche", "erzeugt das Spiel selbst", ""]], ""],
]


static func song(k: int) -> String:
	return "♪ %s · %s" % [SONGS[k][0], SONGS[k][1]]


## Zeilen eines Abschnitts, die Musik kommt nach Lizenz sortiert aus SONGS
static func rows(s: Array) -> Array:
	return SONGS.filter(func(x: Array) -> bool: return x[3] == s[2]) if s[0] == "Musik" else s[1]
