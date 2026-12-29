# Einhand-Racer: Hinweise für Claude Code

3D-Arcade-Racer, der sich mit einer Hand spielen lässt. Antworten auf Deutsch und knapp.
README auf Englisch, Commit-Nachrichten auf Deutsch, das Spiel auf Deutsch und Englisch.

## Regeln
- Committen und pushen erst nach einem ausdrücklichen Ja. Ein Push auf `main` stellt das Spiel sofort auf GitHub Pages online.
- Dateien einzeln stagen, nie `git add -A`.
  Die Godot-Fassungen sind eingestellt: die erste unter der Marke `godot-v1` (Ordner `legacy/` nur noch lokal), die Portierung unter `godot-v2`.
- Nur selbst angelegte Dateien löschen. Vom Nutzer gestartete Programme nicht beenden.
- Benachbarte Demo-Projekte sind nur Quelle: Daten und Modelle daraus übernehmen, dort nichts ändern, keinen Code kopieren.
- Karten nur aus offenen Daten mit Quellenangabe, keine Daten aus Google Maps oder Street View.
- Fremdes Material immer an allen Stellen eintragen: `CREDITS.md`, `web3d/CREDITS.txt`, `web3d/js/credits.js` (mit Übersetzung in `i18n.js`).
- Keine Markennamen, Embleme oder echten Ladennamen im Spiel. Das zweite Auto heißt nur „SUV“.
- Neue Musik hört der Nutzer zuerst an.
- Vor jedem Commit an `web3d/` die Version in `web3d/js/version.js` anpassen (Nummer = `git rev-list --count HEAD` plus 1, Datum von heute). Sie steht oben rechts auf der Startseite. In der Abschlussantwort die Nummer nennen.
- Ein wichtiges Merkmal des Spiels sind die Zeittore. Wer weder Turbo noch Bremse benutzt, soll auch auf „Leicht“ nicht gewinnen. Dafür sorgt `aktiv` in `gateBonus()` in `game.js`: Ohne beides gibt das nächste Tor im Rennen auf „Leicht“ weniger Zeit. Die Tore nicht pauschal kürzen, das trifft vor allem Fahrer mit Turbo.
- Lenkhilfe: Das Auto folgt der Straße, in Kurven drückt `schub()` in `game.js` nach außen. `kurve` und `kmax` in `DIFF` staffeln das: „Leicht“ lenkt fast allein, auf „Normal“ muss man lenken, auf „Schwer“ lohnt sich Bremsen in engen Ecken. In der Luft gilt immer der einfache Wert. Den Hinweis dazu im Menü (`#hilf`) setzt `setDiff()` in `main.js`.

## Aufbau von `web3d/`
Reine ES-Module ohne Build-Schritt, three.js liegt in `vendor/`. Starten: `cd web3d && python -m http.server 8000`.

| Datei | Inhalt |
|---|---|
| `main.js` | Menü, Einstellungen, Start, Bildschleife |
| `game.js` | Fahren, Verkehr, Unfälle, Spielarten. `FEEL` ist das Fahrgefühl je Auto |
| `themes.js` | Szenen, Tageszeit, Wetter |
| `track.js`, `world.js`, `light.js` | Strecke und Gelände, Umgebung und Materialien, Licht und Lampen |
| `wiese.js` | Grashalme am Straßenrand, wandern mit der Kamera mit |
| `stadtplan.js` | baut Fürth aus `fuerth.js` (`TH.map === 1`) |
| `eckhaus.js` | einzeln vermessene Fronten in Fürth, baut auch die Teile für `fassaden.js` |
| `fassaden.js` | Häuser der Schwabacher Straße nach freien Fotos, eine Zeile je Haus |
| `land.js` | baut den Hickengrund aus `hickengrund.js` (`TH.map === 2`) |
| `urwald.js` | Pflanzen, Bauwerke und Tiere im Lianental (`TH.dschungel`) |
| `detroit.js` | Bauwerke, Rauch und Feuer in Detroit (`TH.rost`) |
| `savanne.js` | Bauten, Pflanzen, Boden, Markt und Gleis in Jua Kali (`TH.savanne`) |
| `tiere.js` | Tiere und Zug in Jua Kali, mit den Spielregeln für Herde, Elefanten und Bahnübergang, Fell und Gang im Shader (`fell()`) |
| `tierformen.js` | Formen von Gnu, Zebra, Giraffe, Elefant, Löwe, Flamingo, Affe und Vögeln: Hüllen aus Knochen, Haarsträhnen, Ohren, Augen |
| `garten.js` | Boden, Pflanzen, Bauten, Abflussrohr und Jahreszeiten in „Hinterm Haus“ (`TH.garten`) |
| `gartenspiel.js` | Spielregeln in „Hinterm Haus“: Katze, Rasensprenger, Schnecke, Eis |
| `gartentiere.js` | Katze, Igel, Frosch, Schnecke und Falter als weiche Hüllen aus Knochen |
| `friedhof.js` | Friedhof an der Straße nach Lützeln (`F.grab`) |
| `car.js`, `suv.js`, `cockpit.js` | Autos und Cockpit, jeder Außenspiegel mit eigenem Bild (`mirror()`), Innenraum aus `leder()` mit Stichen aus `naht()` |
| `hand.js` | Hand am Lenkrad aus einer Abstandsfunktion: Gelenke und Dicken in `FINGER`, `DAUMEN`, `HAND`, dazu Nägel. Haut und Ärmel in `cockpit.js` |
| `i18n.js` | Übersetzungen, der deutsche Text ist der Schlüssel |
| `liste.js` | zentrale Bestenliste, spricht mit dem Dienst in `bestenliste/`. Leeres `DIENST` schaltet sie ab |
| `version.js` | Versionsnummer und Datum für die Startseite |
| `sw.js` | Offline-Speicher |
| `tex/szene/` | Bilder der Szenenkarten im Menü, aus dem Spiel aufgenommen (328 × 220). Jede Szene in `ORDER` braucht eins |

- `fuerth.js`, `hickengrund.js`, `tex/fuerth.jpg`, `tex/hickengrund.jpg` und `models/suv.bin` werden erzeugt. Nicht von Hand ändern, sondern über `tools/` (je Ordner ein README).
  Die großen Quelldaten sind nicht im Repository.
- Hausdatensatz in `fuerth.js`: `haus()` in `tools/fuerth/bau.py` schreibt ihn, `stadtplan.js` liest ihn. Immer beide zusammen ändern.
- Fachwerk in Fürth: Muster 8 (ganzes Haus) und 9 (nur Giebel) in `stil.json`, gebaut in `fachwand()` und `fachgiebel()` in `stadtplan.js`. Bis 60 m neben der Strecke Balken mit Tiefe, weiter weg flach.
- Häuser in Fürth bis 60 m neben der Strecke stellt `sockel()` in `stadtplan.js` beim Aufbau auf Gehweghöhe (Dächer bleiben), schmale Spalten zwischen Nachbarn schließt die Schleife über `enden`. Vor Schildern und Bannern wachsen keine Bäume (`verdeckt()` in `world.js`).
- Schwabacher Straße: Tabelle `H` in `fassaden.js`, Schlüssel `ox_oz` = Ursprung des Hauses in `fuerth.js`. Ändert sich der nach einem `bau.py`, greift der Eintrag nicht mehr und das Haus sieht wieder allgemein aus. Links und rechts von der Straße aus gesehen, die Felder erklärt der Kopf der Datei. Neue Schildwörter in `WORTE`, `WARE` (was im Schaufenster liegt) und `i18n.js`. `passt()` in `eckhaus.js` und `laden()` in `light.js` rechnen die Ware gleich, immer beide ändern.
- `tools/fuerth/nachtrag.mjs` läuft nach jedem `bau.py`: ergänzt fehlende Wände, einzelne Häuser und Zäune (`zaun`) in `fuerth.js`. Bit 14 und 15 der Höhe gehören ihm.
- Hickengrund: nach jedem `bau.py` erst `tools/hickengrund/nachtrag.mjs` (Häuser am Kirchplatz, Hof der Tankstelle `hof`, Haustyp 10 = Tankstelle, 11 = Apotheke, Aussehen einzelner Häuser nach freien Fotos `BILD` und Schilder ohne echte Namen `SCHILD`, zusammen als `vor`, Giebel, Türme und Vordächer `BAU` als `bau`, dazu `bunker`, gebaut in `anbau()` und in `laeden()` in `land.js`; Kirchenformen `KIRCHE`, Industriegleis, Friedhöfe, Haltestellen, Tore, Flughafen, Ehrenmal, Freibad `BAD`, Salzsilos, Ruine, Stromleitung, Parkplätze, Hecken und Lücken in den Mauern `frei` als `zier`, gebaut in `kirchen()`, `zierde()` und `freizeit()`), dann `tools/hickengrund/luft.mjs`: Kahlflächen (Art 7), Nadelwald (8), Bäume, Dachfarben (`dach`, `dachf`), Haushöhen und das Bodenbild aus amtlichen Luftbildern. Zuletzt `tools/hickengrund/friedhof.mjs` (ohne Zusatzdaten): Wege, Grabreihen, Hecke, Trauerhalle, Ehrenmal und Bäume des Friedhofs als `grab`.
- Jahreszeiten: `mood()` in `themes.js` setzt `spring`, `autumn` oder `ice`, das geht in jeder Szene. Laub und Blüten färbt `laubFarbe()` in `world.js`. Sie ändern nur das Aussehen, allein der Winter senkt die Haftung. Zufallszahlen in jeder Jahreszeit gleich oft ziehen, sonst stehen Bäume und Häuser woanders. Eigene Sommerfarben einer Szene stehen unter `gruen`. Im Winter tauscht `leafMat()` das Laub von Bäumen und Büschen (`tex.leaf`, `tex.bush`) gegen verschneite Zweige aus `kahlTex()`, nur Oliven und das Lianental bleiben grün. Hecken werden braun, den Schnee darauf macht `HSCHNEE` in `light.js`.
- Lianental (`urwald`): erfunden, ohne fremdes Material. `fluss` (Station, Querlage), `dorf`, `tempel`, `tor`, `kronen` (Blätterdach) und `holz` (Holzbrücken) stehen in `themes.js`, `flussbau()` in `track.js` gräbt das Flussbett. Das Blätterdach (`dach`) verschwindet nur in der Übersicht. `track.js` hält große Rampen von ihm fern und alle Rampen von Tempel-Tor und Seilbrücke (keine Kollision). Flache Teile auf der Fahrbahn mit `neig()` in `world.js` an ihre Schräge anpassen. Über der Fahrbahn hängt nichts tiefer als etwa 6,5 m.
- Detroit (`detroit`): erfunden, ohne fremdes Material. Die Abschnitte `halle`, `hoch`, `klappe`, `werk`, `bahnhof`, `schrott`, `viertel` stehen als Anteile der Runde in `themes.js`, dazu `ueber` (Bauwerk über der Fahrbahn, dort keine Rampen und die Kamera tiefer). `track.js` liefert `PFEILER` (Stützen in der Fahrbahnmitte, alle 24 m unter `hoch`), `T.ueb` und `T.loch` (hinter der Klappe fehlt rechts die Fahrbahn). Zusammenstöße: `pfeiler()`, `loch()` und `klemme()` in `game.js`. Der Sprung über die Klappe gelingt bei jedem Tempo, links bleibt eine normale Fahrbahn. Wer daneben sanft an die Kante gerät, schrammt am Bordstein entlang, nur kräftiges Einlenken (über 9 m/s zur Seite) endet im Fluss. Züge, Rauch und Flammen laufen im Shader. `leuchten` setzt nachts das Lampenlicht an Bauwerken (von, bis, Schritt, Querlagen).
- Jua Kali (`savanne`): erfunden, ohne fremdes Material. Anteile der Runde in `themes.js`: `baobab`, `herde`, `fels` (Absprung am Löwenfelsen), `salz`, `furt`, `bue` (Bahnübergang), `eben` (Straße auf fester Höhe), dazu `vulkan`, `see`, `gleis`, `fluss` als [Station, Querlage …]. `track.js` baut daraus `T.vulk`, `T.see` und `GLEIS`. Herde, Elefanten und Zug laufen auf der CPU in `takt()` und `bild()` in `tiere.js`, die anderen Autos fragen `tempo()` und `elefantVor()`. Die Flamingos laufen ganz im Shader und richten sich nach `uHeadP`. Kein Tier wird verletzt: Gnus kosten nur Tempo, am Elefanten geht nur das Auto kaputt.
- Tiere: `huelle()` in `gartentiere.js` macht aus Knochen eine glatte Haut, `tierformen.js` und der Garten nutzen sie. `part` trägt Zone und Gewicht (`teil()`), danach schwingen Beine und Rüssel in `fell()`, `uv` trägt Lage und Stärke des Musters (negativ = glänzt). `fern()` baut die einfache Fassung: ab rund 75 m und auf dem Handy, sonst kostet die Herde Bildzeit. Die Höhen in `flamingo()` hängen am Shader in `tiere.js`. `huelle()` nimmt mit `form` auch geschnittene Formen (Löwenkopf in `loewe()`: Querschnitte `PR` nach Fotos, Maße vom Augenabstand aus). Ergibt `form` NaN, hängt `netz()` endlos.
- Hinterm Haus (`garten`): erfunden, ohne fremdes Material. Spielzeugauto im Garten, Maßstab 1 : 60 (Auto 7,5 cm). Anteile der Runde in `themes.js`, dazu `zonen` (`platte`, `beet`, `sand`, `teich`): `track.js` formt dort das Gelände, `zone(x, z)` sagt, wo man ist. Rampen sind Holzlineale (`lineal()`), bei `fels` ein Sandhaufen (`sand()`). Neue Formen mit weicher Haut über `netz()` in `hand.js`, das auch die Hand am Lenkrad baut: danach das Cockpit ansehen. Glühwürmchen und Falter kommen aus `gluehen()` und `fliegen()` in `urwald.js`, Änderungen treffen auch das Lianental. Blumen: `SORTEN` in `pflanzen()`, eine Zeile je Sorte, `da` sagt, welche in welcher Jahreszeit blühen. Links vor Katze und Sprenger bleiben sie weg, damit man die Gefahr kommen sieht.
- Regeln in `gartenspiel.js`: Die Katze droht einer Fahrbahnhälfte (Schatten, Meldung mit Richtung), die andere bleibt frei. `STRAHL` gilt für den Shader in `garten.js` und die Regel zugleich. `takt()` setzt `g.grip` jeden Takt neu. Testfahrer, Gegner und Verkehr fragen `imWeg()` über `hindernis()` in `game.js`. Der Schnecke passiert nichts, im Winter liegen statt Sprenger und Schnecke zwei Eisflächen (`EIS`), mit Bremsen kommt man dazwischen durch.
- Schatten: zwei Karten. `sun` ist scharf und reicht rund 90 m, `sonne2` leuchtet nicht und liefert grob die Schatten bis etwa 350 m. Sie wird nur alle 60 m neu gezeichnet (`shade()` in `main.js`), den Übergang macht `lights_fragment_begin` in `light.js`. Alles, was sich bewegt und Schatten wirft, mit `nurNah()` aus der fernen Karte heraushalten. `bias` der scharfen Karte (`main.js`) nicht größer machen, sonst zerfallen flache Schatten neben Fensterläden zu Gittern, kleiner gibt Streifen auf Wänden. Für die kleinere Karte bei niedriger Qualität erhöht `quality()` nur `normalBias`.
- Farben macht `agx()` in `post.js` (Filmkurve, liefert schon Bildschirmwerte, danach kein Gamma mehr). Nachts senkt `frame()` in `main.js` die Belichtung. Splitt, Risse und Bremsspuren im Asphalt stehen in `buildRoad()`.
- Belichtungsautomatik: `mess` in `post.js` misst die Bildhelligkeit, `uAuto` in `frame()` sagt, wie stark sie wirkt (tags voll, abends etwa halb, nachts fast nicht). Neue Szenen deshalb nicht über `exp` allein heller machen. Das Himmelslicht auf matten Flächen ist in `light.js` halb entfärbt, sonst werden Schatten blau.
- Gras: `wiese.js` hält 24 Reihen zu 4 m um die Kamera, `wieseHier()` in `world.js` sagt, wo Halme wachsen (nicht im Winter, in Städten, Detroit und Staubtal, nicht auf dem Handy). Die Bodenfarbe `rasen()` gilt für Gelände und Halme zugleich.
- Fenster haben Tiefe: `FENSTER` in `light.js` (`nische()` Laibung und Rahmen, `zimmer()` Raum mit Vorhang, `laden()` Verkaufsraum) rechnet alles im Shader, ohne zusätzliche Dreiecke. Genutzt in `facadeMat()` und `scheibe()` in `world.js` (auch von `eckhaus.js`) und in `dorfMat()` in `land.js`. Läden und Fenster gehen glatt auf jede Wand auf: `block()` in `world.js`, `lad` in `stadtplan.js`. Schriften der Ladenschilder: `LADEN` in `world.js`, nur allgemeine Wörter. Hauswände werfen Schatten mit beiden Seiten (`shadowSide`), sonst entstehen Zacken oder Lücken.
- Umgebungsverdeckung (weiche Schatten in Ecken) rechnet `post.js` aus der Bildtiefe, `quality()` in `main.js` schaltet sie über `post.tief` (Handy nur bei „Hoch“). Wände, Dächer und Mauern bekommen ihr Relief über `RELIEF`, Fensterscheiben ihre Wellen über `GLAS` in `light.js`. Die Häuser- und Baumkante in `makeSky()` steht nur in Spiegelungen.
- Bäume in `buildPlants()` (`world.js`): `fein()` und `nah` liefern die feine Fassung für Abschnitte bis 70 m vor der Kamera (nur bei voller Sichtweite, nicht auf dem Handy), mit eigenem Zufall `RN`. Den Zufall `R` nicht öfter oder seltener ziehen, sonst stehen alle Bäume woanders. Tannen baut `tanne()`, Nadeln zeichnet `nadelTex()` (Pinie, mit `1` Zypresse), `kipp` in `crown()` stellt Zweige aufrecht. Bäume an fernen Hängen und im Fernwald: `fernBaum()` mit drei gekreuzten Karten, Bild aus `fernTex()`. Kennzeichen beider Autos und des Verkehrs: `kennzeichen()` in `car.js`, erfundene Kennung. Laub (`tex.leaf`, `tex.bush`) setzt `zweigTex()` beim Laden aus den Einzelblättern der Fotos zu Zweigen zusammen, Hecken nehmen das rohe Foto `tex.hecke`. `leafMat` blendet Karten aus, die man von der Kante sieht. Bilder ferner Bäume tragen `map.baum`, `leafMat` setzt dafür `FERN` (stehen ganz im Bergschatten).
- Andere Autos: Formen und Werte in `car.js` (`SPECS`, dazu POLICE und TAXI auf Basis von SEDAN). `f` hält Höhen von Lichtern, Schürze und Schildern, `m` die Masse. Neue Modelle dort eintragen und in `kinds` in `game.js` aufnehmen, sie teilen sich den Shader mit `KIND` 1. Nicht viel länger als der Lastwagen (6 m), Abstände im Verkehr rechnen damit.
- Fels an steilen Hängen: Bänke, Fugen und Klüfte rechnet `terrainMat()` in `world.js` für alle erfundenen Strecken, im Lianental enger und mit Moos. Ab 150 m kommen Rinnen und Grate dazu (`fk`, nur zwei Texturzugriffe, mehr kostet spürbar Bildzeit). Der Farbanteil des Bodenlichts (.25) steht im Himmel in `light.js` und in `unten()` in `world.js`, immer beide ändern.
- Tunnel: Wo Tageslicht in Lampenlicht übergeht, sagt auf der Fahrbahn `sTun` (`buildRoad()`), an der Wand `uTun`. Beides ab dem Portal gerechnet, nicht aus der Geländehöhe. Teile an der Tunnelwand wie `wand()` in `savanne.js` auf die ebenen Flächen der Röhre legen, sonst verschwinden sie stückweise. In Galerien wächst nichts (`inGalerie()`).
- Regen, Schnee, Laub (`buildWeather()` in `world.js`) und Turboflammen (`flame()` in `fx.js`) schreiben Alpha gegen 0, sonst verwischt sie die Bewegungsunschärfe der Straße dahinter. Die Streifen brauchen `DoubleSide`. Bei bedecktem Himmel nimmt `uGlanz` in `light.js` der Sonne die Spiegelung.
- Salz in Jua Kali: `salzGlsl()` in `world.js` liefert Kruste und Farbe für Ebene, Fahrbahn und Wälle zugleich.
- Routen: `ROUTEN` in `themes.js`, eigener Eintrag (etwa `costa2`) mit `basis`, übernimmt alles, was nicht dasteht. Rekorde und Bestenliste hängen an der Kennung, die Hauptstrecke behält ihre. `verlauf()` in `track.js` rechnet den Weg, auch für den Umriss im Menü. `n` = Zahl der Stützpunkte, der Verlauf bleibt sternförmig. `eck()` macht aus einem Vieleck echte Ecken, `weich` rundet sie. `kuppen` = Stellen, an denen das Auto ohne Rampe abhebt. Brücken nur auf fast gerade, wenig geneigte Stücke legen, sonst stoßen die Bögen durch die Fahrbahn. `race` und `clock` nach dem Abstand der Tore abstimmen. Die Kennung auch in `bestenliste/src/index.js` eintragen und den Dienst vor dem Spiel hochladen.
- Qualität „Ultra“ (`tier` -1, nicht auf Touch-Geräten): volle Auflösung, Schatten 4096, feine Bäume bis 200 m.
- Engstellen: `eng` in `themes.js` (Anteile der Runde), Breite `ENG` in `track.js`. `quer()` rückt Bauteile am Rand nach, `rueck()` Häuser und Zäune, `stauch()` in `game.js` die Spuren. Nicht auf Kreuzungen, Ecken, Unterführungen oder vermessene Fronten legen.
- `plan()` in `track.js` ebnet im Hickengrund das Gelände unter Freibad und Tennisplätzen.
- Bodenbilder der Karten lädt `ladeBoden()` in `util.js` vor dem Aufbau, sonst ist der Boden anfangs schwarz. Zufall in Shadern mit ganzen Zahlen rechnen (`hi()` in `light.js`), sonst entstehen auf manchen Grafikkarten Kanten.
- `stil.json` (Baustil, Geschosse, Farben, Muster, Läden je Haus) entsteht in `luft.py`; fehlen die Demo-Daten, gilt die vorhandene Datei.
- `bestenliste/`: Cloudflare Worker mit D1 (Anleitung im README dort). Neue Szene, Spielart oder Schwierigkeit auch in `src/index.js` eintragen. Bringt etwas mehr Punkte, dort `SOCKEL` und `JE_SEKUNDE` prüfen. Das Geheimnis `GEHEIM` nie ins Repository.

## Testen
- `node tools/test.mjs` lädt jede Strecke in einem unsichtbaren Chrome, fährt darauf Endlos und ein Rennen auf „Leicht“ ohne Turbo und Bremse (das darf niemand gewinnen) und prüft Menü, Rückfragen, Bildautomatik und Offline-Speicher. Mit Namen dahinter nur diese Strecken. Vor jedem Push laufen lassen, bei einem neuen Fehler dort den Fall ergänzen.
- `index.html?shot&fix&t=fuerth` lädt eine Szene ohne Bildschleife. Fertig ist sie, wenn der Titel `ok` lautet. Weitere Kürzel stehen in `themes.js`.
- Danach ist das Spiel als `__g` erreichbar: `__g.setup('race' | 'jagd' | 'endlos')`, `__g.setCar('suv' | 'sport')`, `__g.inp`, `__g.update(1/60)`; `__f(1/60)` zeichnet ein Bild.
  `__o({ land: 'fruehling' | 'sommer' | 'herbst' | 'winter', time, sky }, 'wald')` lädt eine Szene mit Jahreszeit, Tageszeit und Wetter.
  So lassen sich Rennen im Schnelldurchlauf mit einem automatischen Fahrer testen, etwa mit Playwright.
- Nach Änderungen prüfen: keine Seitenfehler, kein NaN, Zeichenaufrufe und Dreiecke etwa wie vorher, Bilder bei Tag, Nacht und Winter, auch eine andere Szene.
- F3 zeigt im Spiel Bildrate und Ruckler.

## Offene Punkte
- Fürth auf „Normal“ schafft der automatische Testfahrer fast nie. Der Nutzer hat es am 26.12.2026 gewonnen, mit 149.000 Punkten (Auto unbekannt). Der Testfahrer taugt dort also nicht als Maß für die Schwierigkeit.
- Vollbild und Bildrate auf einem echten Handy sind noch nicht bestätigt.
