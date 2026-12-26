-- Einmalig für Datenbanken von vor Version 158: ein Eintrag je Spieler, Brett und Auto statt je Spieler und Brett. Alle Einträge bleiben.
CREATE TABLE eintrag_neu (
  nr INTEGER PRIMARY KEY AUTOINCREMENT,
  brett TEXT NOT NULL,
  spieler TEXT NOT NULL,
  name TEXT NOT NULL,
  punkte INTEGER NOT NULL,
  zeit INTEGER NOT NULL,
  auto TEXT NOT NULL,
  fassung INTEGER NOT NULL,
  lauf TEXT NOT NULL UNIQUE,
  tag TEXT NOT NULL,
  UNIQUE (spieler, brett, auto)
);
INSERT INTO eintrag_neu (nr, brett, spieler, name, punkte, zeit, auto, fassung, lauf, tag) SELECT nr, brett, spieler, name, punkte, zeit, auto, fassung, lauf, tag FROM eintrag;
DROP TABLE eintrag;
ALTER TABLE eintrag_neu RENAME TO eintrag;
CREATE INDEX rang ON eintrag (brett, punkte DESC, nr);
