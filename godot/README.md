# Einhand-Racer (Godot 4)

Dasselbe Spiel wie `web3d/`, umgesetzt mit Godot 4.7: gleiche Autos, Strecken, Texturen, Musik und Fahrregeln.
Öffnen: in Godot *Import* wählen, `godot/project.godot` angeben, F5. Es werden keine Addons gebraucht.

Steuerung: ← → lenken, ↑ Turbo, ↓ bremsen (mit Lenken: Drift), in der Luft ↑ ↓ Salto. Esc Pause, M Musik, F11 Vollbild.
Maus oder Finger: gedrückt halten und ziehen. Gas gibt das Auto selbst.

| Datei | Inhalt |
|---|---|
| `main.gd` | Start, Eingabe, Bildschirme, Qualitätsregelung |
| `game.gd` | Fahren, Verkehr, Gegner, Rampen, Salti, Leben, Zeittore, Kamera |
| `track.gd` | Streckendaten laden, Punkt und Höhe an jeder Stelle |
| `world.gd` | Strecke aufbauen: Netze, Materialien, Himmel, Sonne, Wasser, Wetter |
| `car.gd` | Autos aus Netz, Lack-Shader und Rädern |
| `fx.gd`, `blur.gd` | Rauch, Funken, Reifenspuren, Bewegungsunschärfe |
| `hud.gd`, `sound.gd` | Menü, Anzeige, Ton |
| `shaders/` | Gelände, Straße, Laub, Lack, Himmel, Wasser, Fassaden |
| `data/` | Strecken und Autos, aus der three.js-Fassung exportiert (`tools/datenexport/`) |

## Strecken ändern
Verlauf, Licht, Bewuchs und Bebauung stehen in `web3d/js/themes.js`. Danach neu exportieren:

    pip install playwright zstandard && playwright install chromium
    python godot/tools/datenexport/export.py

## Testen
`godot --headless --path godot -- sim costa,wald race,jagd` lässt den Autopiloten fahren und gibt Kennzahlen aus.
`godot --path godot -- shot costa race 0.12 1.5` speichert Bilder nach `/tmp` (Linux).
