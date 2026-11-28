# Einhand Racer (Prototyp)

Fun-Racer in 3D von hinten, spielbar mit **einer Hand**. Gebaut mit **Godot 4.3+** (GDScript).

## Starten
1. Godot 4 (Standard-Version, nicht .NET) von godotengine.org laden.
2. Godot starten → *Import* → `project.godot` wählen → F5.

## Steuerung
- Lenken: `←` `→` oder `A` `D`; Gas: `↑` oder `W`; Bremse: `↓` oder `S` (alles mit einer Hand)
- Gamepad: linker Stick/Steuerkreuz lenkt, rechter Trigger/A = Gas, linker Trigger/B = Bremse.
- In den Einstellungen (`C`, Gruppe »Steuerung«): Lenk-Ansprechen und -Rückstellung (weicher/direkter), Lenkung bei Tempo dämpfen, seitliches Tempo, Schleuderstärke (bei hartem Lenken und hohem Tempo bricht das Heck aus), Maus/Finger-Empfindlichkeit und »Automatisches Gas« (nur noch bremsen).
- `M` schaltet den Ton aus und an, `N` nur die Musik, `B` wechselt die Umgebung (Wüste → Schnee → Wald, startet neu), `Q` Grafikqualität (niedrig/mittel/hoch, startet neu), `C` Einstellungsseite (alle Parameter in Gruppen; Seite »Spiel« und Seite »Qualität« mit je eigenen speicherbaren Presets, gespeichert in `user://einhand_config.json`; »Übernehmen & Neustart«, Esc oder C schließt), `F3` Bildraten-Anzeige (FPS, längster Frame, Ruckler), `F11` Vollbild.
- Nur im Editor-Lauf (Debug): `K` explodieren, `P` Autos aufstellen, `O` Fotomodus, `T` Bäume/Blumen einzeln anschauen (dann `Y` = nächstes Objekt). `I` alle Fahrzeugarten und Varianten einzeln umkreisen (`Y` = nächstes Auto), `V` Debug-Ansicht (unshaded/Drahtgitter).
- Hinweis zum Auto-Shader: Der Lack-Shader (`PAINT_SHADER`) darf `ALPHA` nicht schreiben, sonst behandelt Godot das Auto als transparent und zeichnet Innenflächen über die Außenhaut. Nur die Geist-Variante ist durchsichtig.
- Nach jeder Runde wechselt die Umgebung automatisch: Wald mit Bergen, verschneite Fichtenlandschaft mit Schneetreiben oder staubige Wüste mit Tafelbergen, Kakteen und Sandwehen.
- Oder: linke Maustaste gedrückt halten und waagerecht ziehen (Auto folgt der Mausposition).
  Gedrückt halten = Gas, unteres Viertel des Bildschirms = Bremse.
  Das ist zugleich die spätere Touch-Steuerung für das iPhone (ein Finger).
- Neustart: Leertaste / Enter / Klick

## Spielregeln
- Die Strecke hat **Kurven** und **Hügel**: Bergauf wird das Auto langsamer, bergab schneller; in Kurven drückt es nach außen.
- **Rampen** (orange) lassen das Auto abheben. In der Luft fliegst du über Gegner und Goodies hinweg, lenkst aber kaum; es gibt Bonuspunkte für die Flugzeit. Landest du von oben auf einem Auto, kostet das kein Leben: Das Auto fliegt weg, du bekommst +150 (Jäger +250) und federst wieder hoch.
- **Letztes Leben weg:** Das Auto explodiert (Feuerball, Rauch, Trümmer), danach kommt Game Over.
- **Salto:** In der Luft dreht `↑` das Auto vorwärts, `↓` rückwärts (Maus/Finger: oberes bzw. unteres Viertel des Bildschirms). Landest du nach vollen Umdrehungen wieder auf den Rädern, gibt es 100 Punkte (2 Saltos 400, 3 Saltos 900 …). Wer beim Absprung noch Gas gibt (`↑`) oder bremst, dreht dadurch nicht ungewollt: Die Salto-Eingabe zählt erst, nachdem die Taste nach dem Absprung einmal losgelassen war. Ohne Eingabe dreht sich das Auto von selbst zurück. Landest du schief (mehr als ca. 57°), überschlägt es sich: 1 Leben weg und Tempo runter (ein Schild fängt das ab). Auch ein Auffahrunfall ab ca. 120 km/h endet im Überschlag.
- Seitlich in Gegner fahren = **von der Fahrbahn schubsen** (+25).
- Von hinten auffahren = Schaden (5 Leben), außer mit Turbo oder Schild oder bei einem Annäherungstempo unter 30 km/h (nur Rempler; einstellbar).
- Goodies (leuchtende Würfel):
  - Orange = **Turbo** (4 s schneller, rammt alles weg, +50 je Auto)
  - Blau = **Schild** (8 s, fängt einen Auffahrunfall ab)
  - Grün = **Reparatur** (+1 Leben)
  - Gold = **Münze** (+150 Punkte, mit Kombo-Faktor)
  - Violett »x2« = **Doppelte Punkte** (12 s)
  - Schwarze Kugel mit Lunte = **Bombe** (schleudert alle Autos auf der Straße weg, +30 je Auto)
  - Rotes Hufeisen = **Magnet** (25 s, zieht Goodies zu deiner Spur)
  - Türkise Sanduhr = **Zeitlupe** (8 s), hellgrüne Feder = **Sprungfeder** (hoher Sprung von der Straße), weißes Gespenst = **Geist** (7 s, du fährst durch Autos hindurch)
  - Blaue Stoppuhr = **Zeit-Goodie** (+8 s, nur auf den Strecken)
  - Im Editor-Lauf reiht die Taste `G` alle Goodie-Arten zum Anschauen vor dir auf.

## Strecken (Startmenü)
Beim Start wählst du mit ↑/↓ und Enter/Leertaste/Klick **Endlos** oder eine von drei handgebauten Strecken (Daten in `tracks.gd`):
- **Staubtal-Sprint** (Wüste, leicht, 4,5 km), **Schneepass** (Schnee, mittel, 6 km), **Waldrausch** (Wald, schwer, 8 km), **Alpenpass** (Alpen, schwer, 7 km).
- Ein **Zeitlimit** läuft herunter. Jeder **Checkpoint-Bogen** gibt Zusatzzeit (später etwas weniger) und Punkte, Stoppuhr-Goodies geben noch mehr.
- Der **Verkehr wird entlang der Strecke dichter** und die Jäger häufiger. Ist die Zeit um, ist die Fahrt vorbei.
- Im **Ziel** gibt es Zeitbonus, bis zu 3 Sterne (nach Zielzeit) und die Bestzeit wird gespeichert.
- `Tab` nach dem Ende = zurück zum Menü, `R` im Menü löscht die Rekorde der Strecke. Zeitvorgabe und Stoppuhr-Sekunden stehen in den Einstellungen (`C`) unter „Strecke“.
- Test (nur Editor-Lauf): `L` springt kurz vor das Ziel; dieser Lauf wird nicht gespeichert.

## Gegner und Motivation
- **Jäger** (orange, blinkendes Rotlicht): tauchen von hinten auf, mit Warnung und Sirene. Sie fahren neben dich und lenken dann in dich hinein (1 Leben). Lenkst du im richtigen Moment selbst in sie hinein (oder hast Turbo/Schild), schießt du sie ab: +150.
- **Kombo:** Jeder Treffer, jedes Goodie und jeder Trick verlängert den Kombo (5 s). Alle 3 Ereignisse steigt der Faktor, bis ×6. Schaden setzt ihn zurück.
- **Knapp vorbei** an einem Auto ohne Berührung: +15.
- **Abschnitte** alle 1500 m: Bonus, mehr Verkehr, häufiger Jäger.
- **Rekord** wird gespeichert (`user://einhand_racer.cfg`). Game Over zeigt Rang, Strecke und abgeschossene Gegner.

## Aufbau
Der Ton (Motor, Wind, Reifen, Crash, Explosion, Goodies, Musik) wird in `audio.gd` beim Start im Code erzeugt. Die Spiellogik steckt in `main.gd`, die gesamte Grafik (Autos, Straße, Landschaft, Himmel, Goodies, Rampen) wird in `gfx.gd` im Code erzeugt – es gibt keine eigenen Bilder oder Modelle. Nur der Himmel kommt vom Addon Sky3D (siehe Credits). Die Szene `main.tscn` enthält nur den Wurzelknoten.
Wichtige Stellschrauben stehen oben als Konstanten (Tempo, Spuren, Dauer der Goodies).
Kollisionen sind bewusst einfache Rechteck-Prüfungen, keine Physik-Engine.

## Credits
- **Sky3D** (Himmel, Sonne, Mond, Tageszeit): Addon von Cory Petkovsek und Mitwirkenden, MIT-Lizenz, <https://github.com/TokisanGames/Sky3D>. Liegt in `addons/sky_3d`, Lizenz und Drittquellen stehen dort in `LICENSE.txt` und `ThirdParty.md`.
- **Milchstraßen-Panorama** (Sternenhimmel bei Nacht, über Sky3D): „The Milky Way panorama“ von ESO/S. Brunier, <https://www.eso.org/public/images/eso0932a/>, Lizenz [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/).
- **Mondtextur** (über Sky3D): Copyright (c) 2019 GPoSM, MIT-Lizenz.

## Nächste Schritte
- Eigene 3D-Modelle statt Boxen
- Mehr Goodies (Mega-Auto, Ölfleck als Falle)
- iPhone: Godot-iOS-Export-Templates + Mac mit Xcode; Hochformat in den Projekteinstellungen
- Lizenz festlegen (Vorschlag: MIT)
