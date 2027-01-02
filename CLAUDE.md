# Einhand-Racer: Hinweise für Claude Code

3D-Arcade-Racer, der sich mit einer Hand spielen lässt. Antworten auf Deutsch und knapp.
README auf Englisch, Commit-Nachrichten auf Deutsch, das Spiel auf Deutsch und Englisch.
Was fertig ist und was noch ansteht, steht in `PLAN.md`.

## Regeln
- Committen und pushen erst nach einem ausdrücklichen Ja. Ein Push auf `main` stellt das Spiel sofort auf GitHub Pages online.
- Dateien einzeln stagen, nie `git add -A`.
- Die Doku beschreibt nur den heutigen Stand, keine Vorgeschichte (die steht in git). Ändert sich etwas, das hier oder in `docs/technik/` steht, die Stelle gleich mit ändern. `PLAN.md` nach jeder Aufgabe nachführen.
- Nur selbst angelegte Dateien löschen. Vom Nutzer gestartete Programme nicht beenden.
- Benachbarte Demo-Projekte sind nur Quelle: Daten und Modelle daraus übernehmen, dort nichts ändern, keinen Code kopieren.
- Karten nur aus offenen Daten mit Quellenangabe, keine Daten aus Google Maps oder Street View.
- Fremdes Material immer an allen Stellen eintragen: `CREDITS.md`, `web3d/CREDITS.txt`, `web3d/js/credits.js` (mit Übersetzung in `i18n.js`).
- Keine Markennamen, Embleme oder echten Ladennamen im Spiel. Der SUV heißt nur „SUV“.
- Neue Musik hört der Nutzer zuerst an.
- Vor jedem Commit an `web3d/` die Version in `web3d/js/version.js` anpassen (Nummer = `git rev-list --count HEAD` plus 1, Datum von heute). Sie steht oben rechts auf der Startseite. In der Abschlussantwort die Nummer nennen.
- Ein wichtiges Merkmal des Spiels sind die Zeittore. Wer weder Turbo noch Bremse benutzt, soll auch auf „Leicht“ nicht gewinnen. Dafür sorgt `aktiv` in `gateBonus()` in `game.js`: Ohne beides gibt das nächste Tor im Rennen auf „Leicht“ weniger Zeit. Die Tore nicht pauschal kürzen, das trifft vor allem Fahrer mit Turbo.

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
| `land.js` | baut den Hickengrund aus `hickengrund.js` oder `niederdresselndorf.js` (`TH.map === 2`) |
| `urwald.js` | Pflanzen, Bauwerke und Tiere im Lianental (`TH.dschungel`) |
| `detroit.js` | Bauwerke, Rauch und Feuer in Detroit (`TH.rost`) |
| `savanne.js` | Bauten, Pflanzen, Boden, Markt und Gleis in Jua Kali (`TH.savanne`) |
| `detroitspiel.js` | Bauwerke und Spielregeln der Routen `detroit2` und `detroit3`: Kran, Schiff, Kanal, Steilkurve, Hochautobahn, Fließband, Abrissbirne |
| `savannenspiel.js` | Spielregeln und Formen der Routen `savanne2` und `savanne3`: Strauße, Windhosen, Lavabrocken, Lavastrom |
| `tiere.js` | Tiere und Zug in Jua Kali, mit den Spielregeln für Herde, Elefanten und Bahnübergang, Fell und Gang im Shader (`fell()`) |
| `tierformen.js` | Formen von Gnu, Zebra, Giraffe, Elefant, Löwe, Flamingo, Affe und Vögeln: Hüllen aus Knochen, Haarsträhnen, Ohren, Augen |
| `garten.js` | Boden, Pflanzen, Bauten, Abflussrohr und Jahreszeiten in „Hinterm Haus“ (`TH.garten`) |
| `urwaldbau.js` | Riesenschlange, Tempel über der Straße, Rutsche und Grotte der Routen `urwald2` und `urwald3` |
| `urwaldspiel.js` | Spielregeln und Formen für Krokodile und Steinkugel |
| `gartenspiel.js` | Spielregeln in „Hinterm Haus“: Katze, Rasensprenger, Schnecke, Eis |
| `gartentiere.js` | Katze, Igel, Frosch, Schnecke und Falter als weiche Hüllen aus Knochen |
| `watt.js` | Schlick, Wasserstand, Spielregeln und Bauten in „Ebbe und Flut“ (`TH.watt`) |
| `friedhof.js` | Friedhof an der Straße nach Lützeln (`F.grab`) |
| `car.js`, `suv.js`, `cockpit.js` | Autos und Cockpit, jeder Außenspiegel mit eigenem Bild (`mirror()`), Innenraum aus `leder()` mit Stichen aus `naht()` |
| `hand.js` | Hand am Lenkrad aus einer Abstandsfunktion: Gelenke und Dicken in `FINGER`, `DAUMEN`, `HAND`, dazu Nägel. Haut und Ärmel in `cockpit.js` |
| `i18n.js` | Übersetzungen, der deutsche Text ist der Schlüssel |
| `liste.js` | zentrale Bestenliste, spricht mit dem Dienst in `bestenliste/`. Leeres `DIENST` schaltet sie ab |
| `garage.js` | Garage: Aussehen je Auto, dazu das kleine Bild des Autos im Menü |
| `version.js` | Versionsnummer und Datum für die Startseite |
| `solid.js` | Umrisse der Autos für Rempler, Wände und Bodenkontakt |
| `fx.js`, `post.js` | Rauch, Funken, Flammen, Bodenschatten; Bildnachbearbeitung |
| `audio.js` | Motor, Wind, Reifen und Aufprall (live erzeugt), dazu die Musikstücke |
| `util.js`, `diag.js`, `credits.js` | kleine Helfer, Anzeige hinter F3, Abspann |
| `sw.js` | Offline-Speicher |
| `tex/szene/` | Bilder der Szenenkarten im Menü, aus dem Spiel aufgenommen (328 × 220). Jede Szene in `ORDER` braucht eins |
| `tex/auto/` | Bilder der Autos ab Werk für die Autoliste im Menü, aus `bild()` in `garage.js` (224 × 96, WebP). Jedes Auto in `CARS` braucht eins |

- `fuerth.js`, `hickengrund.js`, `niederdresselndorf.js`, `tex/fuerth.jpg`, `tex/hickengrund.jpg` und `models/suv.bin` werden erzeugt. Nicht von Hand ändern, sondern über `tools/` (je Ordner ein README).
  Die großen Quelldaten sind nicht im Repository.
- `bestenliste/`: Cloudflare Worker mit D1 (Anleitung im README dort). Neue Route, Spielart, Schwierigkeit oder neues Auto auch in `src/index.js` eintragen. Bringt etwas mehr Punkte, dort `SOCKEL` und `JE_SEKUNDE` prüfen. Hochladen nur nach einem Ja und vor dem Spiel, vorher die Datenbank sichern: Die vorhandenen Einträge müssen erhalten bleiben. Das Geheimnis `GEHEIM` nie ins Repository.

## Einzelheiten in `docs/technik/`
Vor einer Änderung an einem dieser Themen die passende Datei lesen, sonst keine davon. Neue technische Hinweise dort eintragen, nicht hier.

| Thema | Datei |
|---|---|
| Lenkhilfe, Spielarten Endlos und Jagd, Rekorde | `spielarten.md` |
| Neue oder geänderte Route, Verlauf, Torzeiten, Engstellen | `routen.md` |
| Autos, Cockpit, Garage, Verkehrsautos, Lack | `autos.md` |
| Licht, Schatten, Farben, Bäume, Gras, Wände, Fels, Tunnel, Wetter, Jahreszeiten | `grafik.md` |
| Fürth | `fuerth.md` |
| Hickengrund, Dorfrunde | `hickengrund.md` |
| Lianental | `lianental.md` |
| Detroit | `detroit.md` |
| Jua Kali | `jua-kali.md` |
| Hinterm Haus | `garten.md` |
| Ebbe und Flut | `ebbe.md` |
| Tierformen und Fell, in allen Szenen | `tiere.md` |

Gilt überall:
- Manche Werte stehen an zwei Stellen (Shader und Spielregel, Werkzeug und Spiel). Welche, steht in der passenden Datei unter „immer beide ändern“.
- Zufallszahlen beim Aufbau einer Szene gleich oft ziehen, sonst stehen Bäume und Häuser woanders.
- Hindernisse lassen eine Fahrbahnhälfte frei. Testfahrer, Gegner und Verkehr fragen `imWeg()`.
- Kennungen von Routen nie für einen anderen Verlauf wiederverwenden, daran hängen Rekorde und Bestenliste.

## Testen
- `node tools/test.mjs` lädt jede Strecke in einem unsichtbaren Chrome, fährt darauf Endlos, Jagd und ein Rennen auf „Leicht“ ohne Turbo und Bremse (das darf niemand gewinnen) und prüft Menü, Rückfragen, Bildautomatik und Offline-Speicher. Mit Namen dahinter nur diese Strecken. Der volle Lauf dauert vier bis sechs Minuten, fährt selbst mehrere Strecken zugleich und muss daher am Stück laufen. Vor jedem Push laufen lassen, bei einem neuen Fehler dort den Fall ergänzen.
- Startet ein Skript ein eigenes Chrome-Profil, `putzer(prof, chrome)` aus `tools/putzer.mjs` aufrufen. Das löscht den Ordner in Temp auch nach einem Abbruch.
- `index.html?shot&fix&t=fuerth` lädt eine Szene ohne Bildschleife. Fertig ist sie, wenn der Titel `ok` lautet. Weitere Kürzel stehen in `themes.js`.
- Danach ist das Spiel als `__g` erreichbar: `__g.setup('race' | 'jagd' | 'endlos')`, `__g.setCar('sport' | 'suv' | 'klein' | 'acht' | 'strom' | 'pick')`, `__g.inp`, `__g.update(1/60)`; `__f(1/60)` zeichnet ein Bild.
  `__o({ land: 'fruehling' | 'sommer' | 'herbst' | 'winter', time, sky }, 'wald')` lädt eine Szene mit Jahreszeit, Tageszeit und Wetter.
  So lassen sich Rennen im Schnelldurchlauf mit einem automatischen Fahrer testen, etwa mit Playwright.
- Nach Änderungen prüfen: keine Seitenfehler, kein NaN, Zeichenaufrufe und Dreiecke etwa wie vorher, Bilder bei Tag, Nacht und Winter, auch eine andere Szene.
- F3 zeigt im Spiel Bildrate und Ruckler.
