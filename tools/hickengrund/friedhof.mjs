// Friedhof an der Straße nach Lützeln (Niederdresselndorf): Wege, Grabreihen, Hecke, Trauerhalle und Ehrenmal.
// Läuft nach nachtrag.mjs und luft.mjs, darf mehrfach laufen. Schreibt das Feld `grab` in web3d/js/hickengrund.js und ergänzt Bäume.
// Lage aus dem amtlichen Luftbild (Geobasis NRW, dl-de/zero-2.0) und OpenStreetMap (ODbL). Aussehen der Steine, Tore und Halle ist angenommen.
import fs from 'node:fs';
const ZIEL = new URL('../../web3d/js/hickengrund.js', import.meta.url), { F } = await import(ZIEL.href);
// Zwei Ausschnitte des Luftbilds, je Punkt in Bildpunkten: a = 10 cm, o = 7,5 cm
const r1 = v => +v.toFixed(1), a = (u, v) => [r1(1283 + u * .1), r1(1619 + v * .1)], o = (u, v) => [r1(1368 + u * .075), r1(1614 + v * .075)];
const NR = 1; // laufende Nummer in zier.fried
const weg = [ // Breite, Punkte
  [2.4, a(455, 215), a(470, 262), a(490, 360), a(505, 425), a(545, 480), a(545, 575), a(575, 670), a(610, 780), a(640, 890), a(655, 985)],
  [2.0, a(545, 480), a(640, 500), a(740, 505), a(868, 487)],
  [1.4, a(625, 226), a(752, 188)], [1.2, a(630, 752), a(865, 684)], [1.2, a(700, 868), a(850, 812)], [1.2, a(440, 822), a(560, 780)]];
// Reihe: Anfang, Ende, Art (0 = kleine Steine im Rasen, 1 = Einzelgräber, 2 = breite Familiengräber), Anteil belegt, Blickrichtung
const reihe = [
  [a(172, 386), a(275, 350), 2, .75, 1], [a(200, 480), a(355, 432), 0, .95, 1], [a(395, 412), a(465, 393), 0, .9, 1], [a(200, 512), a(290, 486), 0, .9, 1], [a(410, 440), a(478, 420), 0, .9, 1],
  [a(232, 606), a(355, 574), 1, .85, 1], [a(330, 610), a(440, 582), 2, .95, 1], [a(455, 612), a(505, 598), 2, .8, 1], [a(238, 636), a(300, 622), 2, .8, 1],
  [a(282, 774), a(345, 757), 1, .9, 1], [a(402, 742), a(430, 734), 1, .9, 1], [a(462, 746), a(545, 716), 2, .85, 1], [a(288, 846), a(328, 832), 1, .9, 1], [a(352, 822), a(425, 802), 2, .95, 1],
  [a(445, 800), a(562, 762), 2, .95, -1], [a(440, 842), a(575, 796), 2, .95, 1], [a(465, 995), a(508, 980), 1, .9, 1],
  [a(628, 212), a(752, 172), 1, 1, -1], [a(634, 244), a(765, 204), 1, 1, 1], [a(655, 268), a(780, 230), 1, .7, 1], [a(490, 252), a(560, 232), 0, .8, 1],
  [a(515, 330), a(610, 285), 0, .85, 1], [a(520, 362), a(620, 332), 0, .85, 1], [a(605, 506), a(700, 482), 0, .9, 1], [a(605, 530), a(785, 486), 0, .9, 1], [a(600, 580), a(785, 528), 0, .95, 1],
  [a(605, 638), a(760, 590), 2, .75, 1], [a(785, 580), a(835, 566), 2, .8, 1], [a(730, 630), a(885, 588), 0, .8, 1],
  [a(628, 738), a(860, 670), 1, .95, -1], [a(636, 768), a(868, 698), 1, .95, 1], [a(690, 852), a(845, 798), 1, .8, -1], [a(705, 882), a(800, 850), 1, .6, 1]];
const hecke = [ // Schnitthecke mit Lücken an den Toren
  [a(158, 385), a(172, 480), a(200, 600), a(235, 730), a(262, 850), a(285, 930)], [a(762, 140), a(780, 200), a(805, 275), a(822, 335), a(850, 400), a(868, 462)], [a(882, 515), a(905, 580), a(940, 635), a(975, 675), a(988, 710), a(978, 765), a(950, 805), a(900, 850), a(780, 905), a(690, 935)],
  [a(615, 965), a(500, 1000), a(390, 990), a(285, 930)]];
const tor = [[...a(874, 488), 1.28], [...a(652, 952), -.3]]; // Mitte, Richtung der Durchfahrt quer dazu
const platz = [[o(118, 772), o(205, 786), o(312, 750), o(304, 702), o(432, 655), o(470, 640), o(514, 792), o(552, 797), o(385, 842), o(300, 868), o(215, 912), o(140, 880), o(100, 810)], [o(766, 588), o(866, 572), o(912, 728), o(790, 748)], [o(165, 466), o(240, 446), o(330, 420), o(352, 498), o(268, 528), o(250, 488), o(165, 490)], [a(495, 430), a(575, 415), a(600, 470), a(545, 500), a(505, 470)]];
const halle = [...o(627, 675), 21.2, 12, -.272], laterne = [...o(610, 680), 12.6, 8.6]; // Mitte, Länge, Tiefe, Drehung; aufgesetztes Walmdach
const mal = [...o(312, 494), -.272], glocke = o(268, 716), bank = [[...a(568, 480), 1.3], [...o(330, 680), -.27], [...o(418, 656), -.27], [...a(863, 262), .5]];
const baum = [[a(480, 330), 7], [a(505, 520), 13], [a(575, 530), 12], [a(575, 740), 11], [a(655, 845), 9], [a(660, 430), 14], [a(835, 495), 10], [a(345, 525), 6.5], [a(385, 650), 5.5], [a(430, 785), 6], [a(475, 905), 6], [a(600, 965), 11], [a(735, 915), 10], [a(850, 870), 10], [a(940, 690), 7], [a(945, 800), 9],
  [o(270, 885), 9.5], [o(385, 895), 9.5], [o(585, 850), 10.5], [o(740, 825), 10], [o(890, 795), 10], [o(280, 645), 9], [o(385, 610), 9.5], [o(175, 725), 9], [o(490, 580), 8.5], [o(575, 555), 8.5], [o(820, 535), 9.5], [o(110, 480), 12], [o(450, 390), 12], [o(460, 480), 10]];
// Baumgürtel zur Straße: im Spiel ist sie breiter, deshalb rückt er auf 15 bis 19 m. In Höhe des Hauptwegs bleibt eine Lücke, damit man den Friedhof sieht.
const n = F.x.length, neben = (i, d) => { const x = F.x[i + 1] - F.x[i - 1], z = F.z[i + 1] - F.z[i - 1], L = Math.hypot(x, z); return [r1(F.x[i] + z / L * d), r1(F.z[i] - x / L * d)]; };
for (const [i, d, h] of [[422.5, 16.5, 9], [424, 18.5, 10], [425.6, 15.6, 8], [434.4, 15.4, 8.5], [436, 17.4, 10.5], [437.8, 15.6, 9], [439.4, 17, 10], [441.2, 15.4, 8.5]]) { const k = Math.floor(i), t = i - k, p = neben(k, d), q = neben(k + 1, d); baum.push([[r1(p[0] + (q[0] - p[0]) * t), r1(p[1] + (q[1] - p[1]) * t)], h]); }
if (n < 450) throw Error('Strecke fehlt');
const B = Buffer.from(F.trees, 'base64'), A = new Int16Array(B.buffer.slice(B.byteOffset, B.byteOffset + B.length)), neu = [];
for (const [[x, z], h] of baum) { let frei = true; for (const L of [A, neu]) for (let i = 0; i < L.length; i += 3) if (Math.hypot(L[i] * .2 - x, L[i + 1] * .2 - z) < 4.6) frei = false; if (frei) neu.push(Math.round(x * 5), Math.round(z * 5), Math.round(h * 10)); }
const grab = { nr: NR, weg: weg.map(([b, ...P]) => [b, P]), reihe, hecke, tor, platz, halle, laterne, mal, glocke, bank };
// Die Wege rund um den Friedhof sind laut OpenStreetMap asphaltiert, bau.py führt sie als Feldweg (Breite unter 0)
const TEER = [[1391.7, 1630.3], [1388.1, 1688.2], [1385.8, 1676.5], [1383.5, 1701.2]], wege = JSON.stringify(F.ways), teer = JSON.stringify(F.ways.map(([b, q]) => [TEER.some(p => { for (let i = 0; i < q.length; i += 2) if (Math.hypot(q[i] - p[0], q[i + 1] - p[1]) < 1.5) return true; }) ? Math.abs(b) : b, Math.hypot(q[0] - 1380, q[1] - 1676) < 1.5 && q[2] > 1382 && q[3] < 1680 ? [q[0], q[1], q[0] + 2, q[1]] : q])); // der Stich zur Halle liegt unter dem Vorplatz
let t = fs.readFileSync(ZIEL, 'utf8').replace(/\n grab: [^\n]*/, ''); if (!/\n br: /.test(t)) throw Error('Feld br fehlt');
t = t.replace(/\n br: /, () => `\n grab: ${JSON.stringify(grab)},\n br: `).replace(F.trees, () => Buffer.concat([B, Buffer.from(new Int16Array(neu).buffer)]).toString('base64'));
if (!t.includes(wege)) throw Error('Feld ways'); t = t.replace(wege, () => teer); fs.writeFileSync(ZIEL, t); console.log('Friedhof:', reihe.length, 'Reihen,', neu.length / 3, 'neue Bäume');
