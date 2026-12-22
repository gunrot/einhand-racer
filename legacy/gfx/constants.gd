extends RefCounted
## Abmessungen, Farben und Sichtweiten für die Grafikmodule.



## Tageszeit: 0 Morgen, 1 Tag, 2 Abend, 3 Nacht. `night` folgt daraus (set_tod), der Rest des Codes fragt weiter nur `night`.
const TOD_MORNING := 0


const TOD_DAY := 1


const TOD_EVENING := 2


const TOD_NIGHT := 3


const TOD_NAMES := ["Morgen", "Tag", "Abend", "Nacht"]


const SKY3D_PATH := "res://addons/sky_3d/src/Sky3D.gd"


## Karosserie im Low-Poly-Stil: wenige Querschnitte an den Knicklinien der Silhouette, flache
## Schattierung, scharfe Kanten. Fenster sind dunkle Flächen im Blech (Vertexfarbe), keine Aufsätze.
## Stationen: [z, halbe Breite, Unterkante, Höhe Motorhaube/Kofferraum, Dachhöhe, Seitenfenster, Frontscheibe/Heckfenster]
## Wichtig sind die Silhouette, die Proportionen und die Farben, nicht glatte Rundungen.
const WHEEL_Z := 1.22      # Achsabstand: Räder bei z = ±WHEEL_Z


const WHEEL_R := 0.29      # Reifenradius (Mittelpunkt liegt in derselben Höhe)


const ARCH_R := 0.312      # Radausschnitt in der Karosserie: eng um den Reifen (ca. 3 cm Spalt), wie bei Burnout


## kind: 0 = Limousine, 1 = Sportwagen, 2 = Transporter. Vorne ist -z, die Rücklichter bei +z.
const CAR_SCALE := 1.45


# ---------------------------------------------------------------- Alpen: Tunnel, Brücke (Bauteile je Straßenstück)
const TUN_HALF := 8.6      # halbe lichte Breite des Tunnels


const TUN_H := 8.4         # lichte Höhe (die Kamera hängt bei steiler Straße deutlich über dem Fahrbahnstück darunter)


const FEAT_FADE_END := 215.0   # Bauteile blenden zwischen 195 und 215 m weich ein und aus


const MOUND_HX := [64.0, 52.0, 40.0, 30.0, 22.0, 9.4, 7.0, 0.0]   # Halbprofil: Abstand von der Straßenmitte ...


const MOUND_HY := [-1.0, 8.0, 18.0, 29.0, 38.0, 43.0, 45.0, 46.0]   # ... und Höhe über der Fahrbahn


const MOUND_OPEN_Y := TUN_H + 1.3   # Oberkante der Tunnelöffnung (bleibt frei, auch wenn der Berg zum Portal hin flacher wird)


const BANK_ANGLE := 0.52   # Neigung der Uferböschung (rad, etwa 30 Grad)


const LAKE_HALF := 80.0    # halbe Breite des Sees (m): außerhalb bleibt die Wiese


const BANK_LEN := 40.0     # Länge der Böschung (reicht unter den Wasserspiegel)


const LAKE_W := 1400.0   # Breite der Wasserfläche (reicht bis zum Dunst)


const LAKE_DEPTH := 8.0   # so tief liegt der See unter der (waagerechten) Brücke


# ---------------------------------------------------------------- Alpen: Berghang
## Ein 8-m-Stück Berghang neben der Straße. Alle Stücke haben an den Z-Rändern dasselbe Querprofil und
## schließen daher nahtlos aneinander. Der Hang steigt direkt aus der Wiese auf: Gras -> Geröll -> Fels -> Schnee.
## Querprofil des Talhangs: Abstand von der Straßenmitte (m) und Höhe (m). Sanfter Fuß mit Wiese, dann Geröll, Fels, Schnee.
const HILL_U := [10.2, 14.0, 19.0, 25.0, 32.0, 40.0, 49.0, 58.0, 68.0, 79.0, 91.0, 104.0, 120.0]


const HILL_H := [-0.1, 0.8, 2.6, 6.0, 11.0, 18.0, 27.0, 37.0, 47.0, 55.0, 58.0, 48.0, -8.0]


const ALPINE_HAZE_TOP := 2.0        # Höhe (m, relativ zur Kamera), unter der der Talnebel dichter wird


const ALPINE_FOGBANK_CHANCE := 0.22   # Wahrscheinlichkeit je Gelände-Gruppe und Seite für eine Nebelbank


const ALPINE_HAZE_BASE := 0.0018     # Grunddichte des Talnebels


const ALPINE_HAZE_DENSITY := 0.016  # Zunahme der Nebeldichte je Meter unter der Obergrenze


const HILL_TREE_LINE := 11.5   # bis zu dieser Hanghöhe (m) wachsen Bäume


## Sprüche auf den Schildern: kleine, freundliche Frechheiten an den Fahrer (obere Zeile klein, untere groß).
const SIGN_JOKES := [
	["Fahrschule Müller:", "Nicht bestanden"],
	["Na, Rennfahrer?", "Lenkrad ist rund"],
	["Tipp des Tages:", "Lenk mal richtig"],
	["Noch ein Crash?", "Bravo, Profi"],
	["Blinker erfunden", "seit 1920"],
	["Gas ist rechts", "Bremse links"],
	["Der Jäger lacht", "über dich"],
	["Dein Fahrstil:", "wie Oma beim Parken"],
	["Gratulation:", "wieder daneben"],
	["Deine Reifen", "weinen schon"],
	["Wir haben Mitleid", "mit deinem Auto"],
	["Kurve kommt", "überraschend, oder?"],
	["Kleiner Tipp:", "Wände bremsen nie"],
	["Führerschein", "aus der Tüte?"],
	["Dein Navi sagt:", "Such dir ein Hobby"],
	["Das Lenkrad ist", "kein Deko-Artikel"],
	["Rückspiegel?", "Nie gehört, was?"],
	["Der Hintermann:", "hat Mitleid"],
	["Du fährst wie", "ein Sack Kartoffeln"],
	["Dein Gaspedal", "hat Heimweh"],
	["Schneller als Oma?", "Fast."],
	["Bremsen kosten", "extra, oder?"],
	["Achtung:", "Fahrer im Anmarsch"],
	["Das Auto kann das", "Du leider nicht"],
	["Fahrstunde 47:", "wieder nix"],
	["Gruß von", "der Leitplanke"],
	["Der Baum war", "zuerst da"],
	["Schilder lesen", "kannst du auch nicht"],
	["Hupen hilft", "dir auch nicht"],
	["Dein Auto will", "den Fahrer wechseln"],
	["Koffein wirkt", "bei dir nicht"],
	["Kurven sind", "nicht optional"],
	["Nur Mut,", "Lenken kommt noch"],
	["Dein Fahrstil", "ist Kunst. Schlechte."],
	["Hier könnte", "dein Können stehen"],
	["Fahrverhalten:", "experimentell"],
	["Danke für", "die Show"],
	["Tipp vom Schild:", "schau nach vorn"],
	["Schnell fahren", "kann jeder. Du nicht."],
	["Rennfahrer wirst du", "in der Fahrschule"],
	["Wer hat dir", "das Lenken erklärt?"],
	["Noch jemand da?", "Ach, nur du"],
	["Dein Auto fragt:", "Wer fährt hier?"],
	["Pssst:", "Die Straße ist links"],
	["Rechts, links, egal", "Du triffst eh"],
	["Seit wann fährst du", "mit geschlossenen Augen?"],
	["Ich bin ein Schild", "und fahre besser"],
	["Dein Fahrlehrer", "hat gekündigt"],
]


const CITY_X_REACH := 40.0   # Länge der Querstraße ab dem Fahrbahnrand (bis vor die zweite Häuserreihe)


const C_WALL := Color(0, 0, 0, 1)


const C_ROOF := Color(1, 0, 0, 1)


const C_TRIM := Color(0, 0, 1, 1)


const C_AWN := Color(0, 1, 0, 1)


const C_METAL := Color(0, 0, 0, 0)


## Entfernung (m), ab der Kiefern durch ihre grobe Fernversion ersetzt werden, und Sichtgrenze fürs Kleinzeug
## (Farne, Blumen, Pilze, Büsche): dahinter ist es auf dem Bild nur ein paar Pixel groß.
const PINE_LOD_DIST := 70.0
const LEAF_LOD_DIST := 95.0   # Laubbäume (Wechsel fiel stärker auf)


const SNOW_PINE_VARIANTS := 6   # Zahl der verschneiten Fichten (Nah-, LOD- und Fernversion)


const LOD_FADE := 10.0   # Überblendzone (m) zwischen Nah- und Fernversion


const RING_FADE_END := 170.0   # ab hier blenden Bäume am fernen Ende des Szenerie-Rings aus ...


const RING_FADE_LEN := 26.0   # ... und sind bei 196 m (Umsetzpunkt) unsichtbar


const SLAB_LEN := 24.5   # Länge eines Waldstücks; 8 davon ergeben den Szenerie-Ring von 196 m


const SLAB_NEAR := Vector2(56.0, 100.0)   # Abstand von der Straßenmitte: grobe Bäume


const SLAB_FAR := Vector2(100.0, 150.0)   # dahinter: nur Silhouetten


const DSLAB_NEAR := Vector2(48.0, 110.0)   # Wüste: Abstand von der Straßenmitte, Kakteen/Büsche/Felsen


const DSLAB_FAR := Vector2(110.0, 230.0)   # dahinter: nur noch vereinzelt Kakteen und Felsen


const PINE_VARIANTS := 10   # Anzahl verschiedener Kiefern, Laubbäume und Birken im Wald


const LEAF_VARIANTS := 12


const BIRCH_VARIANTS := 5


const SMALL_VIS_DIST := 95.0
