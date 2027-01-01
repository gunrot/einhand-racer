# Plan

Was fertig ist und was noch ansteht. Regeln und Aufbau stehen in `CLAUDE.md`, Einzelheiten in `docs/technik/`.
Nach jeder Aufgabe nachführen: Erledigtes nach unten in einen Satz fassen, Überholtes löschen.

## Zu tun

### Prüfen, das kann nur der Nutzer
- [ ] Echtes Handy: Vollbild, Bildrate, Bedienung der Garage
- [ ] Motorklang von Kleinwagen, Achtzylinder, Stromer und Pick-up anhören

### Mögliche nächste Schritte, noch nicht beauftragt
- [ ] Alle sechs Autos auf den übrigen Strecken mit je mindestens 40 Rennen messen. So genau belegt ist nur die Hauptstrecke im Lianental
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
| Zeittore | Nur lenken gewinnt auf „Leicht“ nirgends. Im Lianental gewinnt der Testfahrer mit Turbo je Auto etwa jedes zweite Rennen |
| Licht und Wetter | Jede Strecke zu jeder Tageszeit, in vier Jahreszeiten und bei jedem Wetter, Qualität bis „Ultra“ |
| Bestenliste | Dienst bei Cloudflare, je Route, Spielart und Schwierigkeit eine Liste, je Auto ein Eintrag |
| App | Läuft ohne Netz, auf Handy und PC installierbar, Deutsch und Englisch |
| Tests | `tools/test.mjs` mit 78 Prüfungen, räumt seine Browser-Ordner selbst auf |
