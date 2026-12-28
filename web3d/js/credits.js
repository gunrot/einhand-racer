// Abspann: alles, was nicht aus diesem Projekt stammt. Texte in Deutsch, englische Fassung in i18n.js.
// Neue Quelle: hier und in ../CREDITS.txt ergänzen, für Godot in godot/credits.gd.
import { tr, known } from './i18n.js';
const PH = 'https://polyhaven.com/a/';
// Reihenfolge = Dateien audio/m1.mp3, m2.mp3 …
export const SONGS = [
  ['Super Wreck Roadway', 'Umplix', 'https://opengameart.org/content/super-wreck-roadway', 'CC0 1.0'],
  ['Rock City Ransom', 'Ragnar Random', 'https://ragnarrandom.itch.io/rock-music-for-games', 'CC0 1.0'],
  ['Hammer of the Berserker', 'Ragnar Random', 'https://ragnarrandom.itch.io/rock-music-for-games', 'CC0 1.0'],
  ['Bustin Loose W Lead', 'Jason Shaw, Audionautix.com', 'https://audionautix.com/free-music/rock', 'CC BY 4.0'],
  ['Line Of Fire', 'Jason Shaw, Audionautix.com', 'https://audionautix.com/free-music/rock', 'CC BY 4.0'],
  ['Rock Your World', 'Jason Shaw, Audionautix.com', 'https://audionautix.com/free-music/rock', 'CC BY 4.0'],
  ['Punk', 'HoliznaCC0', 'https://freemusicarchive.org/music/holiznacc0/rock-montage', 'CC0 1.0'],
  ['Classic', 'HoliznaCC0', 'https://freemusicarchive.org/music/holiznacc0/rock-montage', 'CC0 1.0'],
  ['Grunge', 'HoliznaCC0', 'https://freemusicarchive.org/music/holiznacc0/rock-montage', 'CC0 1.0'],
  ['Jams', 'HoliznaCC0', 'https://freemusicarchive.org/music/holiznacc0/rock-montage', 'CC0 1.0'],
  ['Americana', 'HoliznaCC0', 'https://freemusicarchive.org/music/holiznacc0/rock-montage', 'CC0 1.0'],
];
export const songText = k => '♪ ' + SONGS[k][0] + ' · ' + SONGS[k][1];
// Überschrift, Zeilen (Name, Rolle oder Titel, Adresse), Lizenz
const LIST = [
  ['Idee und Spielleitung', [['gunrot', '', 'https://github.com/gunrot/einhand-racer']], ''],
  ['Programm', [['Claude', 'Anthropic', 'https://claude.ai']], ''],
  ...['CC0 1.0', 'CC BY 4.0'].map(l => ['Musik', SONGS.filter(s => s[3] === l).map(([t, w, u]) => [t, w, u]), l]).filter(s => s[1].length),
  ['Oberflächen und Pflanzen', [
    ['Asphalt 02', 'Rob Tuytel', PH + 'asphalt_02'], ['Plastered Wall', 'Amal Kumar', PH + 'plastered_wall'], ['Clay Roof Tiles 02', 'Amal Kumar', PH + 'clay_roof_tiles_02'],
    ['Old Stone Wall', 'Charlotte Baglioni', PH + 'old_stone_wall'], ['Leafy Grass', 'Charlotte Baglioni', PH + 'leafy_grass'], ['Shrub 04', 'Rico Cilliers', PH + 'shrub_04'],
    ['Island Tree 02', 'Rico Cilliers, Rob Tuytel', PH + 'island_tree_02'], ['Fir Tree 01', 'Rico Cilliers, Rob Tuytel', PH + 'fir_tree_01']], 'Poly Haven · CC0 1.0'],
  ['SUV', [['Opel Grandland X', 'Nieve5677, verändert: ohne Embleme und Schriftzüge, vereinfacht, eigene Farben. Keine Verbindung zum Hersteller.', 'https://sketchfab.com/3d-models/opel-grandland-x-9df13722a944446e80093c5edcc397cd']], 'CC BY 4.0'],
  ['Karte von Fürth', [['Bayerische Vermessungsverwaltung', 'Häuser, Dachfarben, Bäume, Gelände und Luftbild, verändert', 'https://www.geodaten.bayern.de']], 'CC BY 4.0'],
  ['Karte von Fürth', [['Denkmalliste (BLfD), über Wikipedia', 'Wand, Geschosse, Erker und Balkone der Baudenkmäler', 'https://de.wikipedia.org/wiki/Liste_der_Baudenkm%C3%A4ler_in_F%C3%BCrth']], 'CC BY-SA 4.0'],
  ['Karte von Fürth', [['© OpenStreetMap-Mitwirkende', 'Straßen, Bahn, Gewässer, Läden, Zäune und einzelne Häuser', 'https://www.openstreetmap.org/copyright']], 'ODbL 1.0'],
  ['Karte von Fürth', [['Gliwi, Janericloebe, Wofro', 'Fotos auf Wikimedia Commons als Vorlage für die Häuser der Schwabacher Straße', 'https://commons.wikimedia.org']], 'CC BY-SA 3.0, CC BY 3.0'],
  ['Karte vom Hickengrund', [['© OpenStreetMap-Mitwirkende', 'Straßen, Häuser, Wald, Bäche und Bahn, verändert', 'https://www.openstreetmap.org/copyright']], 'ODbL 1.0'],
  ['Karte vom Hickengrund', [['Terrain Tiles', 'Höhen: EU-DEM, Copernicus-Daten, gefördert von der Europäischen Union; SRTM, U.S. Geological Survey', 'https://registry.opendata.aws/terrain-tiles/']], ''],
  ['Karte vom Hickengrund', [['Geobasis NRW', 'Boden, Kahlflächen, Bäume, Dachfarben und Haushöhen aus Luftbild und Höhenmodell, verändert', 'https://www.opengeodata.nrw.de/produkte/geobasis/']], 'Datenlizenz Deutschland – Zero – 2.0'],
  ['Karte vom Hickengrund', [['Otto Domes, Lutz, Thariama, Sabine Röhrig, Dbawwsnrw, Jan-Torben Becker', 'Fotos auf Wikimedia Commons als Vorlage für Häuser, Kirchen, Theater und Denkmal', 'https://commons.wikimedia.org/wiki/Category:Burbach_(Siegerland)']], 'CC BY-SA 4.0, CC BY-SA 3.0, CC BY-SA 2.0 DE, CC BY 3.0'],
  ['Felsen', [['Rock 030', 'ambientCG', 'https://ambientcg.com/view?id=Rock030']], 'CC0 1.0'],
  ['Schrift', [['Barlow Condensed', 'The Barlow Project Authors', 'https://github.com/jpt/barlow']], 'SIL Open Font License 1.1'],
  ['3D-Technik', [['three.js', 'three.js authors', 'https://threejs.org']], 'MIT'],
  ['Selbst gemacht', [['Übrige Autos, Strecken, Häuser und Fahrgeräusche', 'erzeugt das Spiel selbst', '']], ''],
];
export function creditsHTML() {
  return `<h2>Einhand-Racer</h2>` + LIST.map(([h, rows, lic]) => `<section><h3>${tr(h)}</h3>${rows.map(([a, b, u]) => { const t = u ? `<a href="${u}" target="_blank" rel="noopener">${a}</a>` : tr(a); return `<div><b>${t}</b>${b ? `<span>${known(b) ? tr(b) : b}</span>` : ''}</div>`; }).join('')}${lic ? `<small>${lic}</small>` : ''}</section>`).join('') + `<p>${tr('Danke an alle, die ihre Arbeit verschenken.')}</p><p>${tr('Und danke fürs Fahren. Mit einer Hand.')}</p>`;
}
