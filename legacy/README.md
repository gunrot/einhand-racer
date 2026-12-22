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
  Auf Touch-Geräten gilt die gleiche Steuerung mit einem Finger. Der zuerst aufgelegte Finger steuert bis zum Loslassen; weitere Finger übernehmen die Steuerung nicht. Bei abgebrochener Berührung, App-Unterbrechung, Fokusverlust oder Pause wird die Geste zurückgesetzt. Danach erneut aufsetzen.
  Im Flug löst das obere Viertel einen Vorwärts-, das untere Viertel einen Rückwärtssalto aus.
  Fahrt, Streckenauswahl und Ergebnisdialog verarbeiten native Touch-Ereignisse. Godots Touch-zu-Maus-Emulation bedient die nativen Schaltflächen und Regler; doppelte emulierte Mausereignisse werden in den übrigen Touch-Handlern ignoriert.
- Neustart: Leertaste / Enter oder die Schaltfläche „Nochmal“

HUD und Menüs teilen Typografie, abgerundete dunkle Karten, türkisfarbene Auswahl und bernsteinfarbene Hinweise aus `ui/style.gd`. Die Symbolleiste rechts oben bietet Pause, Einstellungen und Ton. Schaltflächen sind mindestens 48 Bildschirm-Pixel hoch (Start/Übernehmen: 56); das Layout berücksichtigt auch die Godot-Canvas-Skalierung auf Mobilgeräten. Einstellungen behalten ungespeicherte Werte beim Seitenwechsel und beim Drehen des Geräts. Tastaturbedienung bleibt verfügbar.

Der Punktestand steht kompakt oben in der Mitte; Scoring-Popups wie „+150 · KNAPP VORBEI“ erscheinen ebenfalls mittig oberhalb des Straßenfluchtpunkts. Ein kleiner Hinweis am Rand erklärt die einhändige Pfeiltasten-Steuerung: ←/→ lenken, ↑ Gas, ↓ Bremse; WASD bleibt eine Alternative. Touch-Hinweise erscheinen auf Mobilgeräten oder nach tatsächlicher Touch-Eingabe, nicht allein aufgrund einer schmalen Fensterbreite. Tempo-Streifen erscheinen nur am seitlichen Bildrand und werden bei Turbo bernsteinfarben. Wetterpartikel nutzen die Farben der Umgebung: warmer Wüstenstaub, kühler Stadtregen, grünlich gedämpfte Waldgischt und mineralische Alpengischt. Im Schneebiom ersetzt Schneefall den Regen. Kleine Reifenfahnen folgen der Fahrzeughöhe und stoppen im Flug oder Stillstand. Kollisionen erzeugen kurze gerichtete Metallfunken (türkis bei aktivem Schild) und weiche Kontaktwolken; abgeschlossene Partikeleffekte werden freigegeben.

Die Straßenkulisse nutzt gedämpfte Blattfarben, feine mipmapped Holzmaserung und gemeinsam genutzte Mesh-Varianten. Stadtbäume haben asymmetrische Kronengruppen, Häuser klarere Eingänge und gedeckte Markisen. Alpenchalets kombinieren sichtbares Holzfachwerk mit strukturierten Steinsockeln; kleine Geröllstücke und gerippte Kakteen ergänzen die Biome. Bei der Platzierung berücksichtigt `world.gd` die vollständigen gedrehten und skalierten Mesh-Grenzen: feste Kulissen halten mindestens zwei Meter Abstand zum Fahrbahnrand. Hintergrundwald, Nebel und Lichtstrahlen bleiben separat behandelt. Die vorhandenen LOD-Dreiecksbudgets gelten weiterhin.

Pickups verwenden schmale Farbringe mit dunklem Einsatz und klaren Symbolen. Die Palette in `gfx/objects.gd` gilt auch für HUD-Effektleisten und kurze Einsammelpartikel; langsames Pendeln hält die Symbole zum Fahrer ausgerichtet. Zeitgates kombinieren zur Umgebung passenden strukturierten Beton mit dunklen Tafeln, weißen Buchstaben, türkisfarbenen Uhren und der tatsächlich vergebenen Zeitgutschrift. Das Ziel verwendet goldene Akzente und ein schmales Schachbrettband. Beide Seiten tragen separat ausgerichtete, nach Breite eingepasste Schrift; Schnee liegt auf der Tafeloberkante im Schneebiom. Die schmale Streckenanzeige sitzt im Hochformat-Cockpit unter den Instrumenten, damit Gate-Titel im Sichtfeld frei bleiben. Bestätigungsfunken bleiben am Straßenrand. Rampen zeigen einen matten dunklen Belag, bernsteinfarbene Kanten und drei Pfeilmarkierungen entlang der tatsächlichen Neigung; Abmessungen und Sprungphysik bleiben erhalten.

Bei hohem Tempo zeigt dieselbe Streckenleiste das nächste Zeitgate mit Bonus beziehungsweise das Ziel mit Entfernung an. Die Vorwarnweite wächst mit dem Tempo bis ungefähr drei Sekunden Vorlauf; die Entfernung springt in ruhigen 10-m-Schritten. Größere, verkürzte Gate-Titel bleiben beim Näherkommen besser lesbar. Die Rahmen passen zwischen die Tunnelwände und auf die Brückenschultern, ohne die Fahrbahnbreite zu verringern. Es entstehen keine zusätzlichen HUD-Karten, Lichtquellen oder Partikeleffekte.

Die Cockpitkamera sitzt auf dem linken Fahrerplatz. Instrumente und Lenkrad liegen vor dem Fahrer, während Motorhaube, Türen und Windschutzscheibenrahmen um die Fahrzeugmitte angeordnet sind. Der Fahrerspiegel sitzt außen neben der linken A-Säule und ist zum Fahrer gedreht; der Beifahrerspiegel bleibt an der rechten Fahrzeugseite, auch wenn er dadurch außerhalb des schmaleren Sichtfelds liegt. Beide Spiegel werden nicht künstlich vor die Windschutzscheibe verschoben.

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
Beim Start wählst du mit ↑/↓ oder per Antippen **Endlos** oder eine der handgebauten Strecken (Daten in `tracks.gd`). Enter/Leertaste oder „Fahrt starten“ startet die Auswahl. Auf kleinen Bildschirmen lassen sich Streckenauswahl und Einstellungen mit dem Finger scrollen:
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
Der Ton (Motor, Wind, Reifen, Crash, Explosion, Goodies, Musik) wird in `audio.gd` beim Start im Code erzeugt. `main.gd` koordiniert die Spielmodule. Die Grafik wird überwiegend im Code erzeugt; der Himmel kommt vom Addon Sky3D, für die Alpen werden zusätzlich Felstexturen verwendet. Die Szene `main.tscn` enthält nur den Wurzelknoten.

`gfx.gd` bleibt die gemeinsame Schnittstelle für Spielcode und Tests. Die Implementierung liegt in diesen Modulen:

| Datei | Zuständigkeit |
| --- | --- |
| `gfx/vehicles.gd` | Fahrzeugmodelle, Varianten, Räder und Fahrzeugvorlagen |
| `gfx/road.gd` | Straße, Bodenstücke, Tunnel, Brücken, See und Ufer |
| `gfx/landscape.gd` | Vegetation, Felsen, Alpenobjekte und Landschafts-LOD |
| `gfx/materials.gd` | Wiederverwendbare Materialien, Texturen und Shader-Materialien |
| `gfx/biomes.gd` | Gemeinsame Oberflächenpaletten und Beleuchtungsziele je Umgebung |
| `gfx/city.gd` | Gebäude, Kreuzungen, Straßenrand und Stadt-Requisiten |
| `gfx/sky.gd` | Himmel, Licht, Sky3D-Anbindung, Berge und Wolken |
| `gfx/objects.gd` | Goodies, Rampen und Checkpoint-/Zielbögen |
| `gfx/geometry.gd` | Gemeinsame Primitive, Mesh-Baukasten, Mesh-Verschmelzung und Vorlagen-Packen |
| `gfx/settings.gd` | Gemeinsamer Grafikzustand und Tageszeit |
| `gfx/constants.gd`, `gfx/shaders.gd` | Gemeinsame Konstanten und Shader-Quelltexte |

Die Module importieren die Fassade nicht zurück. Grafikzustand und Tageszeit werden über `gfx/settings.gd` geteilt; die Eigenschaften in `gfx.gd` reichen Lese- und Schreibzugriffe weiter. Ressourcen-Caches gehören zum jeweiligen Fachmodul. Fahrzeug-, Goodie- und Rampenvorlagen bleiben referenzgezählte `PackedScene`-Ressourcen.

Die GUT-Suite lässt sich mit `godot --headless --path . -s addons/gut/gut_cmdln.gd -gexit` ausführen.

Regen- und Tunnelvorschauen mit 18 Verkehrsfahrzeugen prüft `python tools/check_wet_preview.py --godot <Godot-Konsole.exe>` im Hochformat bei Tag und Nacht. `--case tunnel-night --repeat 2 --stop-game-time` prüft zusätzlich das Beenden bei Pause und angehaltener Spielzeit. `--all-biomes` prüft trockene Tag-/Nachtfahrten in Wald, Wüste, Schnee, Stadt und Alpen; mit `--biome 0` bis `--biome 4` lassen sich einzelne Umgebungen auswählen. Die Szene wird verzögert freigegeben; die anschließende Wartezeit verwendet Echtzeit und benötigt kein Kamera-/Render-Signal. Der Runner prüft Exit-Code 0, `scene_freed=true` und fehlerfreie Logs unter `build/preview-shutdown-*.log`. Bei einem Timeout beendet er nur den selbst gestarteten Prozessbaum. Die Vorschauwerkzeuge sind aus Release-Exporten ausgeschlossen.

Die automatischen Grafikvorschauen starten mit Godots Dummy-Audiotreiber, damit sie kein Windows-Audiogerät öffnen. Lack und Scheiben verwenden zurückhaltendere Glanzanteile; die kompakte Tempoanzeige sitzt im Hochformat unterhalb des Spielerautos und oberhalb der Streckenleiste.

Mit `--quality Niedrig` oder `--quality Mittel` verwendet die Vorschau das jeweilige Grafikprofil; `--profile` protokolliert nach der Aufwärmphase mediane und 95%-Framezeiten. Verkehrsfahrzeuge reduzieren je nach Renderauflösung die Unterteilung bündiger Leuchten und der Räder. Vorlagen und Leuchtenmeshes werden getrennt nach Detailstufe geteilt; Bremslichtmaterialien bleiben pro Fahrzeug unabhängig.

Das Schutzblinken nach Kollisionen betrifft nur Karosserie und Räder; Scheinwerfer und andere Effekte behalten ihren eigenen Zustand. Tunnelvorschauen fahren während der Messung langsamer und prüfen die tatsächliche Tunnelposition vor der Aufnahme.

Der erste Alpen-Grafikpass verwendet gemeinsam genutzte 128×128-Texturen für Asphaltfarbe, feine Normalen und Rauheit. Sie werden deterministisch beim ersten Gebrauch erzeugt und gecacht; nasse und trockene Straßenmaterialien teilen die Texturen. Ein opaker Shader blendet Asphalt über Schotter in die Wiese. Die vorhandenen CC0-Felstexturen werden mit einer abgestimmten Kalkstein-Palette und dezenteren Normalen genutzt. Sky3D und der einfache Himmel haben angepasste Alpenbeleuchtung; Lack, Glas, Reifen und Metall verwenden unterschiedliche Oberflächeneigenschaften. Die Mesh-Verschmelzung erhält Tangenten, damit Normalenkarten nach dem Zusammenfassen weiter funktionieren.

Wüste, Schnee, Wald und Stadt nutzen denselben Materialbaukasten mit eigenen Paletten: Sandrippeln und warmer Sandstein, weiche Schneestruktur mit kühlem Asphalt, erdige Waldsäume und gedämpfter Stein sowie Stadtasphalt mit gekacheltem Pflaster und feiner Fassadenstruktur. Texturen für Bodenfarbe, Normalen und Rauheit entstehen einmalig in 128×128 Pixeln. Stadtfassaden teilen ein Shader-Objekt; nasse und trockene Varianten bleiben getrennt. Straßen und Stadt-Kreuzungen verwenden dieselbe Texturdichte. `gfx/biomes.gd` hält Farb- und Lichtziele zentral, die sowohl Sky3D als auch der einfache Himmel verwenden. Nachtstimmung entsteht durch Beleuchtung, ohne die physischen Straßenmaterialien zusätzlich blau einzufärben.

Wichtige Stellschrauben stehen oben als Konstanten (Tempo, Spuren, Dauer der Goodies).
Kollisionen sind bewusst einfache Rechteck-Prüfungen, keine Physik-Engine.

## Exportprofile

Die Profile für Windows, Web, Android und Linux behalten `all_resources`, damit auch dynamisch geladene Grafikressourcen enthalten bleiben. Sie schließen `tests/`, `.gutconfig.json`, `addons/gut/`, `addons/godot_ai/`, Demos und lokale Arbeits-/Ausgabeordner (`_incoming/`, `_to_delete/`, `build/`, `web/`, `export/`) aus. Die Filter gelten auch für Debug-Exporte; im Editor sind Tests und Entwicklungswerkzeuge weiterhin verfügbar.

Das aktivierte Godot-AI-Editorplugin entfernt seinen Autoload mit dem vorhandenen Export-Hook aus den exportierten Projekteinstellungen und stellt ihn anschließend im Editor wieder her. `project.godot` behält die Autoload-Einbindung für lokale Entwicklungsläufe. Daher beim Export nicht nur den Addon-Ordner ausschließen, sondern auch diesen Editor-Hook aktiviert lassen.

Lokale Addon-Korrekturen für Headless-Exporte: Der deaktivierte Terrain3D-Ressourcen-Hook benötigt kein ausgewähltes Terrain. Der Road-Generator gibt sein `ConnectionTool` beim Beenden frei, verwirft offene Vorschauen und räumt die ungeparentete Fahrbahnmarkierungs-Vorlage seines Gizmos auf. Diese Korrekturen bei Addon-Updates berücksichtigen.

## Credits
- **Sky3D** (Himmel, Sonne, Mond, Tageszeit): Addon von Cory Petkovsek und Mitwirkenden, MIT-Lizenz, <https://github.com/TokisanGames/Sky3D>. Liegt in `addons/sky_3d`, Lizenz und Drittquellen stehen dort in `LICENSE.txt` und `ThirdParty.md`.
- **Milchstraßen-Panorama** (Sternenhimmel bei Nacht, über Sky3D): „The Milky Way panorama“ von ESO/S. Brunier, <https://www.eso.org/public/images/eso0932a/>, Lizenz [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/).
- **Mondtextur** (über Sky3D): Copyright (c) 2019 GPoSM, MIT-Lizenz.

## Nächste Schritte
- Eigene 3D-Modelle statt Boxen
- Mehr Goodies (Mega-Auto, Ölfleck als Falle)
- iPhone: Godot-iOS-Export-Templates + Mac mit Xcode; Hochformat in den Projekteinstellungen
- Lizenz festlegen (Vorschlag: MIT)

Verkehrsfahrzeuge haben kontrastierende Lampenfassungen, helle LED-Scheinwerfer und eigene Bremslichtmaterialien pro Auto. Beim Verzögern leuchten die Rücklichter kräftiger, ohne andere Fahrzeuge zu beeinflussen. Dachreling, Transporter-Reflektoren und unterschiedliche Heckformen unterstützen die Silhouetten. Jäger tragen eine graphitfarbene Karosserie mit bernsteinfarbenen Seitenmarkierungen, Frontschutz und Heckspoiler sowie langsam wechselnden bernsteinfarbenen Dachleuchten.

Brücken, Pfeiler und Tunnelportale verwenden gemeinsam genutzte, matte Betontexturen. Dunkle Brückenabdeckungen und schmale Reflektoren halten die Fahrbahnkanten erkennbar. Tunnel kombinieren gedämpfte Deckenleuchten mit dünnen bernsteinfarbenen Wandmarkierungen und einem einzelnen lokalen Fülllicht, das nur am Tunnel aktiv ist. Seen haben strukturierte Steinufer und zwei langsam gegenläufige, weltbezogene Normalenschichten: Wasserbewegung bleibt über Segmentgrenzen hinweg kontinuierlich. Gedämpftes Petrol, weichere Reflexe und zur Atmosphäre passender Wasserdunst vermeiden helle Spiegelungen neben der Straße.

Die Alpenseebrücke besitzt eine schlankere Fahrbahnplatte mit zwei Längsträgern, runde Pfeiler und eine niedrige Betonbrüstung mit offenem Stahlgeländer. Auf Brücken ersetzen Betonrandstreifen die normalen begrünten Straßenschultern und Leitplanken. Gestufte Felsufer mit feuchtem Unterrand und gebündelten Uferfelsen gehen in eine türkisfarbene Flachwasserzone über. Das Wasser bleibt eine opake Fläche ohne zusätzliche Reflexionskamera. `tools/alpine_water_preview.tscn` zeigt Fahr-, Hochformat- und seitliche Seeansichten; `ATM_TOD`, `ATM_QUALITY` und `ATM_LABEL` steuern die Vorschau.

Das rote Spielerauto besitzt eine eigene zwischengespeicherte Karosserie mit flacherer Front, sanft gewölbtem Dach und fließenden Übergängen zum Heck. Die Radläufe bilden eigene Radhäuser; der mittlere Unterboden bleibt durchgehend tief. Radpositionen, Fahrzeugmaßstab und Kollisionsgeometrie bleiben erhalten.

Die Cockpitansicht (`V`) ist im schlichten Serienauto-Stil aufgebaut: ein durchgehendes mattes Armaturenbrett, waagerechte Lüftungsdüsen und hinter einer geformten Haube eingelassene Instrumente. Ein geschlossenes rundes Dreispeichenlenkrad mit schlichtem Hupenpolster ersetzt das offene Sportlenkrad. Rundinstrumente und digitale Geschwindigkeit sind weiß/grau gehalten; Gang und wichtige Brems-/Turbomeldungen stehen oben und bleiben oberhalb des Lenkradkranzes lesbar. Türbrüstungen und A-Säulen schließen an die Armaturenbrettschale an. Bei Nacht, Regen und in Tunneln dimmen Instrumente und Spiegel. Das Cockpit behält seine Bildgröße beim Tempo-Sichtfeldwechsel; im Hochformat verkleinert sich das komplette Instrumentenmodul ohne abgeschnittene Skalen. Das einzige Instrumenten-SubViewport bleibt bei 768×256 Pixeln und rendert nur bei sichtbarem Cockpit. Die schmale Streckenleiste sitzt im Hochformat unter den Instrumenten.

Straßenschilder und Spruchtafeln verwenden die gemeinsame Schrift mit türkisfarbener Kopfzeile und heller Hauptzeile auf dunklen, matten Tafeln (`gfx/signs.gd`). Text wird anhand echter Schriftmaße eingepasst und bei Bedarf ausgewogen auf zwei Zeilen verteilt. Beide Seiten bleiben ohne durchscheinende Rückseiten lesbar; Schneeschilder behalten ihre Schneehaube. Die Tafeln stehen außerhalb des Fahrbahnrandes und sind zur ankommenden Fahrt gedreht. Bewuchs und Stadtobjekte halten auch den Sichtkorridor vor dem Schild frei. Beim Umlaufen der Szenerie bleiben Ausrichtung und Abstand erhalten.

Crash- und Bombeneffekte verwenden gestaffelte, aufsteigende Feuerbälle mit bewegten orangefarbenen Flammen und heißen Kernen sowie offene Druckringe. Die Feuerbälle teilen ein kleines Kugelmesh und einen Shader; Partikelzahl und acht Trümmerteile bleiben begrenzt. Eine Nahkamera-Ausblendung hält die Cockpitsicht beim Bombeneinsatz frei. Der Bombenblitz über dem ganzen Bildschirm entfällt; tödliche Unfälle haben nur einen schwachen, sehr kurzen Lichtimpuls. Rauch bleibt klein und kurzlebig, Kamerawackeln und Lichtreichweite sind begrenzt. Kettenexplosionen teilen ein Budget für aktive Partikelemitter und Effektmeshes. Abgeschlossene Effekte werden freigegeben, Kamera und Licht am Ende zurückgesetzt.

Bei verzögerten Kettenexplosionen beginnen Feuer, Funken und dünner Rauch gemeinsam an der aktuellen Position des weggeschleuderten Autos. Bereits entfernte Fahrzeuge erzeugen keinen schwebenden Nachzügler-Effekt. Niedrige/mittlere/hohe Qualität begrenzt die Kette auf 12/18/24 Effektmeshes einschließlich der Spieler-Druckwelle und auf 8/12/16 Ketten-Partikelemitter; die zwei Spieler-Emitter kommen hinzu. Rückseiten der geschlossenen Feuerkugeln werden nicht gerendert, und Kettenexplosionen erzeugen keine zusätzlichen Lichter.

Die abschließende Sichtprüfung umfasst alle fünf Biome bei Tag sowie Waldnacht, Wüstenmorgen, Schneewetter, Stadtnacht und Alpendämmerung, einschließlich voller HUD-Belegung auf schmalen Bildschirmen. Die Zeitwarnung bleibt im Timerfeld, statt andere Anzeigen zu überdecken. Der aktive Schild zeichnet nur einen schwachen türkisfarbenen Rand; kurze, weich ausblendende Turbo-Partikel verwenden dieselbe Bernstein-/Korallpalette wie die übrigen Effekte und überstrahlen die Fahrbahn nicht.

Himmel und Atmosphäre teilen ihre Farb- und Nebelprofile in `gfx/atmosphere.gd`: kühler Morgen mit pfirsichfarbenem Horizont, violetter Abend, ruhigere Wolkenschichten und reduzierte Sternhelligkeit über der Stadt. Sky3D und der einfache Ersatzhimmel verwenden dieselbe leichte Distanznebelebene; zusätzlicher bildfüllender Sky3D-Nebel ist abgeschaltet. Neutrales Dämmerungslicht hält die Straße lesbar. Alpennebel bleibt dünn und abseits der Fahrbahn. Der Ersatzhimmel nutzt weiche mipmapped Wolkentexturen.

Der untere Himmel geht in allen Biomen weich in die aktuelle Distanznebelfarbe über. Dadurch entfällt der blaue Streifen zwischen Landschaft und Horizont, auch bei Regen und wechselnder Tageszeit. Diese Überblendung betrifft nur den Himmel und erhöht den Nebel über der Fahrbahn nicht; der Ersatzhimmel verwendet ebenfalls dieselbe Horizont- und Nebelfarbe.

Flache Bergstrahlen, die ihr adaptives Schrittbudget ausschöpfen, prüfen die verbleibende Distanz mit einer begrenzten Nachsuche. Das verhindert blaue Lücken unter den Bergflanken auch aus der niedrigen Cockpitkamera. Im Hochformat stehen die vier gezeichneten Pfeiltasten in zwei Reihen rechts neben dem Timer; der Hinweis bleibt oberhalb von Streckenanzeige und Straßenfluchtpunkt.

Niedrige und mittlere Grafikqualität verwenden zwei bzw. drei statt vier Gelände-Noise-Oktaven und höchstens 10 bzw. 14 Nachsuchschritte. Die sanfte Himmelsüberblendung verdeckt kleine Restlücken am Fuß der groben Kulisse, ohne Nebel über der Straße zu verstärken. FSR wird nur mit Forward+ aktiviert; der Mobile-Renderer verwendet den unterstützten bilinearen Upscaler.
