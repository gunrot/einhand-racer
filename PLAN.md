# Plan

Was fertig ist und was noch ansteht. Regeln und Aufbau stehen in `CLAUDE.md`, Einzelheiten in `docs/technik/`.
Nach jeder Aufgabe nachführen: Erledigtes nach unten in einen Satz fassen, Überholtes löschen.

## Zu tun

### Prüfen, das kann nur der Nutzer
- [ ] Echtes Handy: Vollbild, Bildrate, Bedienung der Garage
- [ ] Motorklang von Kleinwagen, Achtzylinder, Stromer und Pick-up anhören

### Mögliche nächste Schritte, noch nicht beauftragt
- [ ] Sportwagen in „Detroit“ gewinnt mit Turbo nur etwa jedes vierte Rennen, in „Hochhausen“ jedes dritte. Mehr Torzeit hilft nicht: In Detroit gewinnt dann Nur-Lenken, in der Stadt gehen die Autos kaputt
- [ ] Testfahrer in Jua Kali stößt am Bahnübergang zu oft mit dem Zug zusammen
- [ ] Die zweiten und dritten Routen ebenso messen
- [ ] Dritte Route im Hickengrund
- [ ] Weitere Routen in Fürth, dort gibt es nur eine
- [ ] Wetterwechsel während einer Endlosfahrt

### Entscheiden
- [ ] `tools/musik/` (Versuche mit eigener Musik, nicht im Repository): behalten oder löschen
- [ ] `_to_delete/` (18 MB, nicht im Repository): behalten oder löschen

## Fertig

| Bereich | Stand |
|---|---|
| Strecken | 14 Umgebungen mit 39 Routen: zwölf Umgebungen mit je drei, Hickengrund mit zwei, Fürth mit einer |
| Spielarten | Rennen, Jagd (zählt Abschüsse), Endlos (zählt Meter). Drei Schwierigkeiten mit gestaffelter Lenkhilfe |
| Autos | Sportwagen, SUV, Kleinwagen, Achtzylinder, Stromer, Pick-up, jedes mit eigenen Stärken und eigenem Cockpit |
| Garage | Lack, Zweitfarbe, Oberfläche, Felgen, Reifenring, Turbolicht und Kennzeichen je Auto, kleines Bild des Autos im Menü |
| Startseite | Drei Gruppen: Strecke (Umgebung, Route, Tageszeit, Wetter, Jahreszeit), Auto (Auswahl, Werte, Garage), Spielart (Schwierigkeit, Start) |
| Auswahllisten | Autos mit Bild, auch umgestaltet, Routen und Bestenliste mit Streckenform |
| Zeittore | Auf allen 14 Hauptstrecken mit allen sechs Autos gemessen („Leicht“): Nur lenken gewinnt nirgends, mit Turbo gewinnt der Testfahrer meist 35 bis 65 % der Rennen |
| Licht und Wetter | Jede Strecke zu jeder Tageszeit, in vier Jahreszeiten und bei jedem Wetter, Qualität bis „Ultra“ |
| Bestenliste | Dienst bei Cloudflare, je Route, Spielart und Schwierigkeit eine Liste, je Auto ein Eintrag |
| App | Läuft ohne Netz, auf Handy und PC installierbar, Deutsch und Englisch |
| Tests | `tools/test.mjs` mit 78 Prüfungen, räumt seine Browser-Ordner selbst auf |
