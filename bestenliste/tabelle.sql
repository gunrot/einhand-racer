-- Bestenliste: je Spieler, Brett (Szene.Spielart.Schwierigkeit) und Auto nur der beste Lauf
CREATE TABLE IF NOT EXISTS eintrag (
  nr INTEGER PRIMARY KEY AUTOINCREMENT,
  brett TEXT NOT NULL,
  spieler TEXT NOT NULL, -- Prüfsumme des Zufallsschlüssels, der Schlüssel selbst bleibt beim Spieler
  name TEXT NOT NULL,
  punkte INTEGER NOT NULL,
  zeit INTEGER NOT NULL,
  auto TEXT NOT NULL,
  fassung INTEGER NOT NULL,
  lauf TEXT NOT NULL UNIQUE, -- jeder Lauf zählt nur einmal
  tag TEXT NOT NULL,
  UNIQUE (spieler, brett, auto)
);
CREATE INDEX IF NOT EXISTS rang ON eintrag (brett, punkte DESC, nr);
