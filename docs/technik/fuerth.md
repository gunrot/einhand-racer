# Fürth

- Auf „Normal“ schafft der automatische Testfahrer die Strecke fast nie, Menschen gewinnen dort. Für die Schwierigkeit taugt er hier nicht als Maß.
- Hausdatensatz in `fuerth.js`: `haus()` in `tools/fuerth/bau.py` schreibt ihn, `stadtplan.js` liest ihn. Immer beide zusammen ändern.
- Fachwerk in Fürth: Muster 8 (ganzes Haus) und 9 (nur Giebel) in `stil.json`, gebaut in `fachwand()` und `fachgiebel()` in `stadtplan.js`. Bis 60 m neben der Strecke Balken mit Tiefe, weiter weg flach.
- Häuser in Fürth bis 60 m neben der Strecke stellt `sockel()` in `stadtplan.js` beim Aufbau auf Gehweghöhe (Dächer bleiben), schmale Spalten zwischen Nachbarn schließt die Schleife über `enden`. Vor Schildern und Bannern wachsen keine Bäume (`verdeckt()` in `world.js`, vor Sprücheschildern in jeder Szene, im Hickengrund auch vor Orts- und Wegweisern).
- Schwabacher Straße: Tabelle `H` in `fassaden.js`, Schlüssel `ox_oz` = Ursprung des Hauses in `fuerth.js`. Ändert sich der nach einem `bau.py`, greift der Eintrag nicht mehr und das Haus sieht wieder allgemein aus. Links und rechts von der Straße aus gesehen, die Felder erklärt der Kopf der Datei. Neue Schildwörter in `WORTE`, `WARE` (was im Schaufenster liegt) und `i18n.js`. `passt()` in `eckhaus.js` und `laden()` in `light.js` rechnen die Ware gleich, immer beide ändern.
- `tools/fuerth/nachtrag.mjs` läuft nach jedem `bau.py`: ergänzt fehlende Wände, einzelne Häuser und Zäune (`zaun`) in `fuerth.js`. Bit 14 und 15 der Höhe gehören ihm.
- `stil.json` (Baustil, Geschosse, Farben, Muster, Läden je Haus) entsteht in `luft.py`; fehlen die Demo-Daten, gilt die vorhandene Datei.
