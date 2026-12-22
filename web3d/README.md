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

## Als App installieren

`.github/workflows/pages.yml` stellt diesen Ordner nach jedem Push auf GitHub Pages bereit
(einmalig unter Settings > Pages als Source "GitHub Actions" wählen). Danach die Adresse öffnen:

- iPhone: Safari, Teilen, Zum Home-Bildschirm
- Android und PC: Chrome oder Edge, App installieren

`bereitstellen.sh` stellt die Seite zusammen und trägt alle Dateien in `sw.js` ein. Dadurch läuft das
Spiel nach dem ersten Laden auch ohne Internet, neue Fassungen gelten ab dem übernächsten Start.

## Quellen und Lizenzen

Musik und Texturen sind CC0, three.js steht unter MIT, die Schrift unter SIL OFL. Einzelheiten in `CREDITS.txt`.
