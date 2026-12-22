# Einhand-Racer (Web-Fassung)

Neuaufbau des Spiels mit three.js, läuft im Browser auf PC und Handy. Das Godot-Projekt im
übergeordneten Ordner bleibt davon unberührt (`.gdignore` hält Godot aus diesem Ordner heraus).

Starten (Module laden nicht direkt per Doppelklick, daher ein kleiner Server):

    cd web3d
    python -m http.server 8000

Dann http://localhost:8000 öffnen.

| Datei | Inhalt |
|---|---|
| `js/themes.js` | Alle Strecken: Verlauf, Licht, Farben, Bewuchs, Bebauung (neue Strecke = neuer Eintrag), dazu Tageszeit, Wetter und Winter |
| `js/track.js` | Streckenverlauf, Geländehöhe, Rampen, Zeittore und Ampelkreuzungen |
| `js/light.js` | Himmel, Dunst, gebackene Schatten |
| `js/world.js` | Gelände, Straße, Wasser, Bewuchs, Bauwerke |
| `js/car.js` | Karosserien, Lack, Räder |
| `js/cockpit.js` | Cockpit: Innenraum, Instrumente, Rückspiegel |
| `js/game.js` | Fahren, Verkehr, Gegner, Rampen, Leben, Ampeln mit Querverkehr, Kamera |
| `js/post.js` | Leuchten, Bewegungsunschärfe, Farbstimmung |
| `js/fx.js`, `js/audio.js` | Effekte und Ton |
| `js/main.js`, `index.html` | Menü, Einstellungen, Anzeige, Bedienung |
| `js/diag.js` | Diagnoseanzeige (F3): Bildrate, Ruckler |

Quellen und Lizenzen: `CREDITS.txt`
