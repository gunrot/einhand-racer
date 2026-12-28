// Straßenfronten der Schwabacher Straße in Fürth, je Haus nach freien Fotos (Wikimedia Commons, siehe credits.js) beschrieben.
// fassade() macht daraus Fronten für eckhaus.js. Schlüssel: Ursprung des Hauses in fuerth.js. Maße in echten Metern, links und rechts von der Straße aus gesehen.
// n Geschosse mit Erdgeschoss, c Wandfarbe, s Farbe der Rahmen und Gesimse, e Farbe des Erdgeschosses, putz glatte Wand statt Quader, man Farbe eines Mansardgeschosses ganz oben
// ax Fenster je Gruppe von links, og je Obergeschoss von unten ein Zeichen (oder ein Wort mit einem je Gruppe): - glatt, g d s Gesims, Dreieck, Bogen über jedem Fenster, G D S über der Gruppe, r Rundbogen
// bal Geschosse mit Brüstung, lis Wandstreifen, balk [Gruppe, Geschoss], erk [Gruppe, Breite, von, bis, Tiefe, Form 0 Kasten 1 schräg 2 rund, Dach], gieb [Lage 0–1, Breite, Höhe, Form 0 Dreieck 1 geschweift 2 rund]
// ecke: auch abgeschrägte Ecke und Seitenstraße bauen, eck [ab Geschoss, Dach, Turmhöhe, Form] Erker an der abgeschrägten Ecke, klapp Fensterläden im Erdgeschoss, kurz Kürzung am rechten Ende (der Nachbar ragt hinein), zieg Ziegelfelder in der Seitenstraße, auf Fenster über der Traufe
// eg Erdgeschoss von links: [Art, Breite, Farbe, Schild oder [Schild, Farbe], Markise]. s Schaufenster, r mit Bogen, l Ladentür, f Fenster, t Haustür, T Haustür mit Bogen, b dunkle Durchfahrt; egS für die Seitenstraße
export const WORTE = ['INTERNET', 'WELLNESS', 'APOTHEKE', 'METZGEREI', 'IMBISS', 'FAHRRÄDER', 'FAHRSCHULE', 'MOTORRÄDER', 'SCHLÜSSELDIENST', 'OBST & GEMÜSE', 'DROGERIE', 'TEPPICHE', 'REISEBÜRO', 'MASSAGE', 'BÄCKEREI', 'BLUMEN', 'FRISEUR', 'SCHUHE', 'BÜCHER', 'OPTIK', 'MODE', 'CAFÉ', 'SPIELWAREN', 'UHREN'];
const SAND = [.53, .395, .265], HELL = [.60, .49, .365], GRAU = [.44, .37, .285], GELB = [.56, .41, .245], ROT = [.45, .30, .21], BRAUN = [.41, .305, .215], DUNKEL = [.27, .23, .185], ALT = [.47, .385, .33], SCHIEFER = [.075, .08, .09], KUPFER = [.30, .33, .31];
const blau = [.05, .13, .42], gelb = [.78, .52, .05], rot = [.45, .04, .03], gruen = [.05, .22, .12], weiss = [.72, .71, .68], schwarz = [.03, .032, .035], grau = [.22, .23, .24], holz = [.14, .06, .03], creme = [.72, .62, .42], orange = [.72, .20, .03], tuerkis = [.03, .30, .32], stahl = [.12, .125, .13];
const eins = n => Array(n).fill(1), F = (n, b = 1) => Array(n).fill(['f', b]);
const H = {
  // Fußgängerzone, stadtauswärts links
  '-488_-707': { n: 3, c: ROT, ax: eins(8), og: '--', ecke: 1, eg: [['s', 3.4, stahl, 'OBST & GEMÜSE', gelb], ['s', 3, stahl, , creme], ['l', 1.1, stahl], ['s', 3.4, stahl, 'IMBISS', gruen], ['s', 3, stahl]] },
  '-481_-675': { n: 3, c: ROT, ax: eins(7), og: '--', eg: [['s', 1.8, stahl, 'OPTIK'], ['l', 1.1, stahl], ['s', 2.2, stahl], ['s', 1.8, rot, 'REISEBÜRO'], ['l', 1.1, rot], ['s', 2.4, rot]] },
  '-481_-645': { n: 3, c: SAND, ax: eins(8), og: '--', eg: [['s', 2.2, stahl, , creme], ['s', 2, stahl, , creme], ['b', 2.4], ['s', 2.2, holz, 'CAFÉ', creme], ['l', 1.1, holz], ['s', 2.4, holz, , creme]] },
  '-484_-627': { n: 3, c: GRAU, ax: eins(11), og: '--', eg: [['s', 2.6, stahl, , rot], ...Array(8).fill(['s', 1.4, rot])] },
  '-478_-574': { n: 3, c: BRAUN, ax: eins(5), og: 'g-', eg: [['s', 2.6, stahl, 'UHREN'], ['l', 1.1, stahl], ['s', 3, stahl, , creme]] },
  '-481_-556': { n: 3, c: SAND, ax: eins(15), og: '--', eg: [['s', 2.4, gruen, 'BLUMEN', gruen], ['l', 1.1, weiss], ['s', 2.4, weiss, 'IMBISS'], ['l', 1.1, weiss], ['s', 2.4, weiss, 'APOTHEKE'], ['s', 2.4, weiss], ['l', 1.1, weiss], ['s', 2.4, rot, 'REISEBÜRO'], ['s', 2.4, rot], ['l', 1.1, weiss], ['s', 3, stahl]] },
  '-480_-465': { n: 4, c: BRAUN, ax: eins(6), og: 'g--', eg: [['s', 3, stahl, 'SCHUHE'], ['l', 1.1, stahl], ['s', 3, stahl], ['s', 3, stahl]] },
  '-481_-443': { n: 3, c: SAND, ax: eins(7), og: 'g-', eg: [['s', 2.6, stahl, 'OPTIK'], ['l', 1.1, stahl], ['s', 3.6, stahl, 'MODE', creme], ['s', 2.6, stahl, , creme]] },
  '-485_-425': { n: 3, c: BRAUN, ax: eins(8), og: 'g-', eg: [['s', 3, stahl, 'SCHUHE'], ['l', 1.1, stahl], ['s', 3, stahl], ['s', 3, gelb, 'BÄCKEREI', creme], ['l', 1.1, gelb]] },
  '-482_-401': { n: 4, c: GELB, ax: eins(3), og: 'gg-', ecke: 1, eg: [['s', 2.2, tuerkis, 'APOTHEKE', tuerkis], ['s', 2.2, tuerkis, , tuerkis]], egS: [['s', 3, tuerkis, 'APOTHEKE', tuerkis], ['s', 2.4, tuerkis], ['s', 2.4, stahl], ['l', 1.1, stahl], ['s', 2.4, stahl]] },
  '-497_-368': { n: 4, c: HELL, ax: [1, 2, 2, 1], og: 'g--', ecke: 1, lis: 1, eg: [['s', 2.6, rot, 'CAFÉ', rot], ['l', 1.1, stahl], ['s', 2.6, stahl, , creme], ['s', 2.6, stahl, 'IMBISS', creme]] },
  '-502_-344': { n: 4, c: HELL, ax: [2, 2, 2], og: 'g--', lis: 1, eg: [['s', 3, stahl, , creme], ['s', 3, rot, 'IMBISS', rot], ['l', 1.1, stahl], ['s', 2.6, gelb, 'BÄCKEREI', creme]] },
  '-508_-325': { n: 2, c: GELB, ax: eins(7), og: '-', rahmen: holz, auf: [[4.6, 5.6, 6.9, 8.4], [7, 8, 6.9, 8.4], [9.4, 10.4, 6.9, 8.4]], eg: [['s', 1.6, stahl, 'BÜCHER'], ['s', 1.6, stahl], ['t', 1.2, holz], ['s', 1.4, stahl], ['l', 1.1, stahl, 'IMBISS', orange], ['s', 1.8, stahl]] },
  '-510_-303': { n: 3, c: SAND, ax: eins(8), og: 'g-', eg: [['s', 3.4, stahl, 'MODE', creme], ['l', 1.1, stahl], ['s', 3.4, stahl], ['T', 1.4, holz], ['s', 3.4, stahl, 'UHREN']] },
  '-514_-284': { n: 4, c: SAND, ax: eins(6), og: '---', man: SCHIEFER, eg: [['s', 1.8, stahl, 'OPTIK', tuerkis], ['s', 1.8, stahl, , tuerkis], ['l', 1.3, stahl], ['s', 1.8, stahl, , tuerkis], ['s', 1.8, stahl]] },
  '-518_-265': { n: 3, c: SAND, ax: eins(7), og: 'g-', lis: 1, eg: [['T', 1.4, holz], ['s', 3.2, stahl, 'IMBISS', creme], ['l', 1.1, stahl], ['s', 3.6, stahl, 'CAFÉ', creme], ['s', 2.6, stahl]] },
  '-524_-249': { n: 4, c: SAND, ax: eins(8), og: '---', man: weiss, eg: [['b', 2], ['s', 3.8, stahl, 'MODE', creme], ['l', 1.3, stahl, , creme], ['s', 4.4, stahl, , creme]] },
  '-529_-220': { n: 3, c: ROT, ax: eins(10), og: '--', rahmen: holz, eg: [['s', 2, weiss, 'FRISEUR'], ['t', 1.1, holz], ['s', 2, weiss], ['s', 4, creme, 'TEPPICHE', creme], ['l', 1.3, creme, , creme], ['s', 4.6, creme, , creme]] },
  '-535_-198': { n: 3, c: ROT, ax: eins(7), og: '--', eg: [['s', 1.8, gelb, 'REISEBÜRO'], ['l', 1.3, gelb], ['s', 1.8, gelb], ['t', 1.4, holz], ['s', 1.9, weiss, 'OPTIK'], ['l', 1.4, blau], ['s', 1.9, weiss]] },
  '-535_-181': { n: 3, c: HELL, putz: 1, ax: eins(3), og: '--', eg: [['s', 2.6, stahl, 'SCHUHE'], ['l', 1.1, stahl], ['s', 2.4, stahl]] },
  '-544_-166': { n: 4, c: [.33, .225, .16], ax: eins(7), og: '---', erk: [[2, 2.2, 3, 3, .8, 1, SCHIEFER]], eg: [['s', 2, weiss, 'OPTIK', creme], ['l', 1.1, weiss], ['s', 1.8, weiss], ['T', 1.8, grau], ['s', 3.2, stahl, 'SPIELWAREN', creme], ['s', 3.2, stahl, , creme]] },
  '-547_-141': { n: 3, c: ROT, ax: eins(11), og: '--', eg: [['s', 1.6, weiss, 'BLUMEN'], ['s', 1.6, weiss], ['s', 1.6, weiss], ['t', 1.3, holz], ['s', 2.8, weiss, 'MODE'], ['l', 1.1, weiss], ['s', 3, weiss]] },
  '-555_-123': { n: 3, c: ROT, ax: [2, 2, 2], og: 'S-', eg: [['T', 1.8, holz], ['r', 3, holz, 'CAFÉ', creme], ['l', 1.1, holz], ['r', 3.2, stahl, , creme]] },
  '-559_-100': { n: 3, c: [.36, .325, .23], ax: eins(7), og: '-g', ecke: 1, eg: [['s', 2.4, stahl, , creme], ['l', 1.1, stahl, , creme], ['s', 3, stahl, 'BÄCKEREI', creme], ['s', 3, stahl, , creme], ['s', 1.8, stahl]] },
  // Fußgängerzone, stadtauswärts rechts
  '-530_-688': { n: 3, c: SAND, e: [.62, .57, .47], ax: eins(6), og: '--', eg: [['s', 2, weiss], ['s', 2, weiss], ['l', 1.4, weiss, 'MODE'], ['s', 1.8, weiss], ['s', 1.8, weiss]] },
  '-531_-676': { n: 3, c: GRAU, ax: eins(4), og: 'dg', lis: 1, eg: [['s', 3.6, stahl, 'SCHUHE'], ['l', 1.1, stahl]] },
  '-529_-658': { n: 3, c: SAND, ax: eins(7), og: '--', eg: [['s', 3, stahl, 'MODE'], ['l', 1.1, stahl], ['s', 3, stahl], ['s', 3, stahl, 'UHREN', creme], ['l', 1.1, stahl]] },
  '-532_-641': { n: 3, c: SAND, ax: eins(6), og: '--', eg: [['s', 3.8, stahl, 'BÄCKEREI', gruen], ['t', 1.2, holz], ['s', 3.4, stahl, 'BLUMEN']] },
  '-533_-626': { n: 3, c: HELL, putz: 1, ax: eins(3), og: 'g-', eg: [['s', 2.8, stahl, 'UHREN'], ['l', 1.1, stahl], ['s', 1.8, stahl]] },
  '-534_-611': { n: 3, c: SAND, ax: eins(9), og: '--', eg: [['r', 1.6, weiss], ['r', 1.6, weiss, 'MODE'], ['r', 1.6, stahl], ['r', 1.6, stahl], ['r', 1.2, stahl], ['r', 1.6, weiss], ['r', 1.6, weiss, 'SCHUHE'], ['r', 1.6, weiss]] },
  '-535_-600': { n: 3, c: GELB, ax: eins(3), og: 'gg', eg: [['s', 2.4, rot, 'REISEBÜRO'], ['t', 1.1, weiss]] },
  '-528_-580': { n: 3, c: ROT, ax: eins(7), og: '--', eg: [['s', 3.4, stahl, 'MODE', gruen], ['l', 1.1, stahl], ['s', 3, stahl, , gruen], ['s', 3, rot, 'SCHUHE', gruen]] },
  '-530_-566': { n: 3, c: SAND, ax: eins(6), og: 'gg', lis: 1, eg: [['s', 3.4, holz, 'DROGERIE', orange], ['l', 1.1, holz], ['s', 3.8, holz, , gruen]] },
  '-533_-558': { n: 4, c: HELL, ax: [1, 3, 1], og: 'rr-', man: SCHIEFER, balk: [[1, 1]], gieb: [.5, 5, 2.4, 1], eg: [['s', 2.6, stahl], ['r', 3, stahl, 'BÜCHER'], ['s', 2.6, stahl]] },
  '-527_-532': { n: 3, c: GELB, ax: eins(9), og: 'rr', eg: [['s', 3.4, schwarz, 'MODE'], ['l', 1.3, schwarz], ['s', 3.4, schwarz], ['s', 3.4, schwarz], ['s', 3.4, schwarz]] },
  '-534_-494': { n: 4, c: SAND, putz: 1, ax: eins(8), og: '---', ecke: 1, eg: [['s', 3.6, stahl, 'BÜCHER'], ['l', 1.3, stahl], ['s', 3.6, stahl], ['s', 3.6, stahl, 'MODE'], ['s', 3.6, stahl]] },
  '-529_-512': { n: 3, c: SAND, ax: eins(5), og: 'g-', eg: [['s', 3, stahl, 'FRISEUR'], ['l', 1.1, stahl], ['s', 3.4, stahl, , creme]] },
  '-546_-438': { n: 3, c: BRAUN, ax: [1, 1, 1, 3, 1, 1, 1], og: 'g-', gieb: [.5, 8, 1.7, 0], eg: [['s', 4.6, weiss, 'DROGERIE', weiss], ['s', 3.6, stahl, , weiss], ['l', 1.4, stahl, 'DROGERIE'], ['s', 3.6, stahl, , weiss], ['s', 4.6, weiss]] },
  '-553_-401': { n: 3, c: GELB, ax: eins(9), og: 'rr', ecke: 1, eg: [['r', 2, stahl], ['r', 2, stahl, 'OPTIK'], ['r', 2, stahl], ['r', 2, stahl], ['r', 2, stahl, 'UHREN'], ['r', 2, stahl]], egS: [['r', 2, stahl], ['r', 2, stahl, 'OPTIK'], ['r', 2, stahl]] },
  '-550_-356': { n: 4, c: HELL, ax: [1, 2, 1, 2, 1], og: ['dDdDd', 'g', '-'], lis: 1, bal: '1', erk: [[2, 2.4, 1, 3, .8, 1, SCHIEFER]], ecke: 1, eck: [1, SCHIEFER, 4.5], eg: [['s', 3, rot, 'MODE'], ['l', 1.3, rot], ['s', 3, rot], ['s', 3, stahl, , creme], ['l', 1.1, stahl]] },
  '-572_-333': { n: 5, c: [.60, .49, .31], e: [.30, .125, .085], ax: [2, 1, 2], og: 'Gg--', man: SCHIEFER, bal: '1', balk: [[1, 1]], erk: [[1, 2.8, 2, 3, .9, 1, SCHIEFER]], gieb: [.5, 5, 4, 1], eg: [['s', 1.5, weiss], ['s', 1.5, weiss], ['s', 1.5, weiss], ['r', 2.4, holz, 'MODE'], ['s', 1.5, weiss], ['s', 1.5, weiss], ['s', 1.5, weiss]] },
  '-568_-309': { n: 3, c: GELB, ax: eins(7), og: '--', eg: [['s', 2.4, rot, 'SPIELWAREN'], ['l', 1.1, stahl], ['s', 2.4, stahl], ['t', 1.2, holz], ['s', 2.4, stahl, 'UHREN'], ['l', 1.1, stahl], ['s', 2.4, stahl]] },
  '-563_-292': { n: 4, c: GELB, ax: [1, 1, 1], og: 'g--', man: SCHIEFER, eg: [['r', 2.8, blau, 'FRISEUR'], ['T', 1.4, holz]] },
  '-571_-280': { n: 4, c: GELB, ax: [1, 1, 4, 1, 1], og: 'gs-', man: SCHIEFER, gieb: [.5, 5.6, 3.6, 1], eg: [['r', 3.8, blau, 'REISEBÜRO'], ['r', 3.8, blau], ['r', 3.2, blau], ['r', 3.2, blau, 'IMBISS']] },
  '-576_-250': { n: 4, c: GELB, ax: [1, 1, 1, 4, 1, 1], og: '---', man: [.55, .49, .40], gieb: [.5, 6, 2.6, 1], eg: [['s', 3.6, gelb, 'REISEBÜRO', blau], ['l', 1.3, gelb], ['T', 2, holz], ['s', 3, gruen, 'SCHUHE'], ['l', 1.1, gruen], ['s', 3, stahl]] },
  '-585_-225': { n: 4, c: BRAUN, ax: eins(8), og: 'g--', eg: [['s', 3, stahl, 'DROGERIE'], ['l', 1.3, stahl], ['s', 3.2, stahl], ['s', 3.2, stahl], ['T', 1.6, holz]] },
  '-587_-186': { n: 4, c: SAND, ax: eins(7), og: '---', man: SCHIEFER, ecke: 1, eg: [['s', 2.8, weiss, 'SPIELWAREN', creme], ['t', 1.2, holz], ['s', 2.2, stahl, , creme], ['s', 2.8, stahl, 'BÜCHER', creme], ['l', 1.1, stahl]] },
  '-595_-172': { n: 4, c: HELL, putz: 1, ax: [2], og: '---', eg: [['s', 2.6, stahl, 'UHREN'], ['l', 1.1, stahl]] },
  '-614_-68': { n: 4, c: DUNKEL, ax: eins(5), og: 'ddr', bal: '12', erk: [[2, 1.8, 1, 2, .8, 0]], eg: [['s', 3, blau, 'SCHLÜSSELDIENST'], ['l', 1.1, blau], ['s', 3, blau], ['b', 2]] },
  '-619_-50': { n: 3, c: GRAU, ax: [1, 1, 1, 2, 1, 1, 1], og: '-g', gieb: [.5, 3.6, 1, 0], eg: [['s', 4.8, blau, 'BÄCKEREI'], ['b', 2.6], ['s', 4.8, blau, 'SCHLÜSSELDIENST']] },
  '-622_-27': { n: 3, c: GRAU, ax: [1, 1, 1, 2, 1, 1, 1], og: 'gg', lis: 1, eg: [['s', 3, rot, 'UHREN', gruen], ['l', 1.6, stahl], ['s', 4.4, blau, 'OBST & GEMÜSE', gelb], ['s', 3.4, blau, , gelb]] },
  '-611_-79': { n: 4, c: SAND, ax: eins(5), og: 'gd-', lis: 1, ecke: 1, eg: [['s', 2.6, stahl, 'BLUMEN'], ['l', 1.1, stahl], ['s', 2.6, stahl]] },
  // Südlich der Bahn, links
  '-641_213': { n: 2, c: [.35, .27, .20], ax: eins(4), og: '-', klapp: [.24, .075, .05], eg: F(4) },
  // Neubauten und Häuser ohne freies Foto: schlicht
  '-645_239': { n: 6, c: HELL, putz: 1, ax: eins(7), og: '-----', eg: F(7) },
  '-737_421': { n: 4, c: HELL, putz: 1, ax: eins(10), og: '---', ecke: 1, eg: F(10) },
  '-748_456': { n: 4, c: SAND, putz: 1, ax: eins(12), og: '---', ecke: 1, eg: F(12) },
  '-647_264': { n: 5, c: SAND, ax: [2, 2, 2, 2], og: '----', man: [.36, .13, .08], erk: [[1, 2.9, 2, 3, .7, 1], [2, 2.9, 2, 3, .7, 1]], eg: [['s', 2, stahl], ['s', 2.4, blau, 'REISEBÜRO'], ['T', 1.5, holz], ['s', 1.3, stahl], ['s', 3.4, schwarz, 'FRISEUR']] },
  '-653_281': { n: 4, c: HELL, ax: [2, 1, 1, 2], og: ['GggG', 'DdsD', '-'], bal: '12', lis: 1, erk: [[1, 1.9, 1, 2, .8, 0]], gieb: [.36, 2.6, 1.9, 1], eg: [['f', 1], ['f', 1], ['s', 1.7, weiss, 'MOTORRÄDER'], ['l', 1, weiss], ['s', 2, weiss, 'MOTORRÄDER'], ['b', 2.7]] },
  '-658_303': { n: 4, c: GRAU, e: [.56, .54, .48], ax: [1, 2, 2, 1], og: 'dg-', bal: '12', lis: 1, ecke: 1, balk: [[1, 2]], eg: [['s', 2.2, stahl, 'APOTHEKE'], ['s', 2, stahl], ['s', 2, gelb], ['s', 2, gelb, 'IMBISS']], egS: [['s', 2.2, blau, 'IMBISS'], ['s', 2.2, rot], ['s', 2.2, stahl], ['f', 1], ['t', 1.2, holz]] },
  '-668_338': { n: 5, c: [.62, .55, .42], e: [.10, .15, .27], ax: [1, 2, 2, 2], og: '----', ecke: 1, erk: [[3, 3, 2, 4, .7, 1]], gieb: [.84, 5, 4.8, 1], eg: [['s', 2.6, blau, 'MASSAGE'], ['s', 2, weiss], ['l', 1.1, stahl], ['s', 2, stahl], ['s', 2.8, tuerkis, 'FRISEUR']], egS: [['s', 2.4, gelb], ['s', 2.4, gelb], ['f', 1], ['f', 1]] },
  '-672_364': { n: 4, c: SAND, ax: [2, 1, 2], og: ['GdG', 'DgD', '-'], bal: '1', lis: 1, erk: [[1, 2, 1, 2, .7, 0]], eg: [['s', 1.7, gelb, 'OPTIK'], ['l', 1, gelb], ['s', 1, gelb], ['s', 1, gelb], ['t', 1.9, holz]] },
  '-676_380': { n: 4, c: GRAU, ax: [2, 1, 2], og: 'dgs', lis: 1, bal: '1', ecke: 1, eg: [['s', 2.6, stahl, 'BLUMEN'], ['l', 1.1, stahl], ['s', 2.6, stahl]] },
  '-686_426': { n: 4, kurz: 2.3, c: ALT, ax: [1, 1, 1, 1, 1], og: 'gd-', lis: 1, bal: '12', ecke: 1, erk: [[1, 2.4, 1, 2, .8, 1]], balk: [[3, 2]], eg: [['s', 1.4, weiss], ['l', 1.1, weiss], ['s', 2.8, weiss], ['T', 1.4, holz], ['f', 1]] },
  '-689_439': { n: 4, c: HELL, ax: [1, 1, 1], og: 'gd-', bal: '1', erk: [[1, 2.4, 1, 2, .7, 0]], eg: [['b', 1.8], ['f', .9], ['f', .9], ['t', 1, holz], ['s', 1.9, orange, 'UHREN']] },
  '-691_450': { n: 4, c: [.33, .29, .23], ax: eins(6), og: 'sg-', rahmen: [.30, .14, .05], eg: [['s', 2, schwarz, 'MASSAGE'], ['s', 2, schwarz], ['s', 2, schwarz], ['l', 1, schwarz], ['T', 2, [.42, .24, .11]]], e: [.09, .095, .10] },
  '-696_468': { n: 4, c: [.66, .57, .41], ax: eins(6), og: 'sg-', eg: [['t', 2.1, rot], ['s', 2.4, schwarz], ...F(3)] },
  '-699_484': { n: 4, c: GELB, ax: eins(6), og: ['dsdsds', 'g', '-'], eg: [['s', 2.6, weiss, 'METZGEREI'], ['l', 1.1, blau], ['s', 3, weiss, 'IMBISS'], ['T', 2, grau]] },
  '-702_502': { n: 4, c: HELL, ax: [2, 1, 1, 1, 2], og: ['DgSgD', 'G', '-'], bal: '1', erk: [[2, 1.6, 1, 2, .35, 0]], eg: [['b', 2.4], ...F(5)] },
  '-706_517': { n: 5, c: BRAUN, ax: [1, 2, 1], og: '----', erk: [[1, 2.7, 1, 2, .7, 0], [1, 2.1, 3, 4, .8, 2, [.17, .19, .16]]], gieb: [.6, 6.4, 4, 2], eg: [['s', 2.2, weiss, 'FAHRSCHULE'], ['s', 2.4, blau, 'FAHRSCHULE'], ['t', 1.8, schwarz]] },
  '-715_530': { n: 5, c: SAND, ax: [2, 1, 1, 2], og: 'g---', eg: [['s', 2.4, stahl, 'BLUMEN'], ['f', 1], ['f', 1], ['T', 1.5, holz], ['f', 1], ['f', 1]] },
  '-704_566': { n: 5, c: GELB, ax: [1, 2, 1, 1], og: '----', erk: [[1, 3, 1, 3, .7, 0]], balk: [[2, 2]], gieb: [.38, 4.6, 1.9, 2], eg: [['f', 1.1], ['f', 1], ['l', 1, weiss], ['s', 2.4, rot, 'IMBISS'], ['T', 1.7, holz]] },
  // Südlich der Bahn, rechts
  '-685_206': { n: 4, c: GRAU, ax: [1, 2, 2, 1], og: 'dG-', bal: '1', lis: 1, ecke: 1, eg: [['T', 1.7, holz], ...F(5)] },
  '-694_227': { n: 4, c: [.49, .41, .31], putz: 1, ax: [2, 1, 2], og: 'gs-', erk: [[1, 2.2, 1, 2, .8, 1, [.36, .20, .10]]], gieb: [.5, 5, 5, 1], eg: [['s', 1.5, gruen], ['l', 1, holz], ['s', 1.3, gruen], ['l', 1, holz], ['s', 1.8, gruen], ['T', 1.8, holz]] },
  '-696_242': { n: 5, c: [.42, .33, .215], ax: [1, 2, 1, 1], og: '----', erk: [[0, 2.5, 2, 3, .8, 2], [2, 2.3, 1, 4, .8, 1, [.33, .12, .07]]], balk: [[1, 3]], eg: [['b', 2.2], ['r', 2.7, schwarz, 'MODE', weiss], ['l', 1, stahl], ['r', 2.7, schwarz, , weiss]] },
  '-702_260': { n: 5, c: [.39, .32, .235], ax: [1, 1, 1, 1], og: '----', erk: [[0, 2.2, 1, 4, .8, 1, [.33, .12, .07]], [1, 2.4, 2, 2, .8, 0]], eg: [['b', 1.5], ['r', 2.6, schwarz, 'UHREN', orange], ['r', 3.1, holz, 'BÜCHER', orange]] },
  '-704_279': { n: 5, c: [.36, .295, .225], e: [.45, .36, .235], ax: [2, 1, 2, 2], og: '----', ecke: 1, eck: [2, KUPFER, 0, 1], erk: [[1, 1.2, 3, 4, .45, 0, KUPFER]], balk: [[0, 4]], gieb: [.23, 6.6, 5.6, 0], eg: [['s', 2.8, gelb, ['INTERNET', gelb], creme], ['t', 1, holz], ['b', 2.3], ['f', .9], ['f', .9]], egS: [['f', .9], ['r', 1.9, holz, , rot], ['r', 1.9, holz, , rot], ['s', 2.2, gelb, 'INTERNET']] },
  '-713_316': { n: 4, c: GRAU, ax: [1, 2, 1], og: 'gd-', bal: '1', lis: 1, ecke: 1, eg: [['s', 2.4, stahl, 'BLUMEN'], ['l', 1.1, stahl], ['f', 1]] },
  '-718_334': { n: 4, c: [.50, .42, .305], ax: [1, 2, 2, 1], og: ['-', 'sdds', '-'], bal: '2', lis: 1, eg: [['f', 1.1], ['s', 2.4, grau, 'FRISEUR'], ['s', 2, grau], ['l', 1, grau], ['t', 2.1, [.24, .045, .035]]] },
  '-727_348': { n: 4, c: [.53, .47, .355], ax: [1, 2, 2, 1], og: ['-', 'sdds', '-'], bal: '2', lis: 1, eg: [['t', 1.7, [.10, .06, .04]], ['s', 2.7, blau, ['WELLNESS', [.22, .50, .05]]], ['s', 2.2, blau, ['MASSAGE', [.50, .34, .09]]], ['l', 1.1, blau], ['f', .9]] },
  '-725_369': { n: 4, c: GRAU, ax: [1, 2, 1, 1], og: ['dSdd', 'gSgg', '-'], lis: 1, bal: '1', ecke: 1, eck: [1, GRAU, 2.7, 0], zieg: [.36, .115, .06], eg: [['s', 1.6, stahl, ['FAHRRÄDER', gelb], blau], ['s', 1.6, stahl, , blau], ['l', 1.2, [.45, .03, .18]], ['s', 1.4, [.45, .03, .18]], ['t', 1.2, holz]], egS: [['f', 1], ['f', 1], ['f', 1], ['s', 2.2, stahl, , blau], ['s', 2.2, stahl, ['FAHRRÄDER', gelb], blau]] },
};

const mix = (c, k) => c.map(v => v * k);
// Teile einer Wand: W breit, h hoch, art 0 Hauptfront, 1 Seitenstraße, 2 abgeschrägte Ecke
function teile(D, W, h, art) {
  const { n } = D, E = h / (n + .15) * 1.15, g = (h - E) / (n - 1), y = f => E + (f - 1) * g, L = [], ax = art === 2 || W < 3 ? [1] : art ? eins(Math.max(1, Math.round(W / 2.5))) : D.ax, st = D.s || mix(D.c, 1.13);
  const last = D.man ? n - 1 : n, u = (W - .5) / ax.reduce((s, a) => s + .35 + a * .65, 0), fw = Math.min(1.15, u * .5), fen = D.rahmen || 0; let x = .25; const G = ax.map(a => { const b = u * (.35 + a * .65), m = x + b / 2; x += b; return { m, a, x0: x - b, x1: x, f: Array.from({ length: a }, (_, i) => m + (i - (a - 1) / 2) * u * .68) }; });
  if (W < .9) return L;
  const erk = art ? art === 2 && D.eck ? [[0, W + (D.eck[3] ? 1.6 : .5), D.eck[0], n - 1, D.eck[3] ? .9 : .55, D.eck[3] || 0, D.eck[1], D.eck[2]]] : [] : D.erk || [];
  const im = (f, a, b) => erk.some(e => f >= e[2] && f <= e[3] && b > G[e[0]].m - e[1] / 2 - .1 && a < G[e[0]].m + e[1] / 2 + .1);
  if (D.e) L.push(['P', 0, W, 0, E, D.e]); if (D.man) L.push(['P', 0, W, y(last), h, D.man]); if (art === 1 && D.zieg) for (const q of G) L.push(['P', q.x0 + .2, q.x1 - .2, E + .2, h - .5, D.zieg]);
  for (let f = 1; f < n; f++) { const o = D.og[f - 1] || '-', man = f >= last;
    G.forEach((q, i) => { const c = man ? '-' : art ? o[0].toLowerCase() : o[i % o.length], hoch = 'gds'.includes(c.toLowerCase()), y0 = y(f) + g * .17, y1 = y0 + Math.min(2.5, g * (hoch ? .53 : .60)), v = 'gds'.indexOf(c.toLowerCase());
      for (const m of q.f) { const a = m - fw / 2, b = m + fw / 2; if (im(f, a, b)) continue; L.push(['W', a, b, y0, c === 'r' ? y1 + .1 : y1, c === 'r' ? 48 : 32, fen]); if (v >= 0 && c > 'Z') L.push(['Q', a - .28, b + .28, y1 + .28, y1 + (v ? .82 : .46), v]); }
      const a = q.f[0] - fw / 2, b = q.f[q.a - 1] + fw / 2; if (im(f, a, b)) return; if (v >= 0 && c < 'Z') L.push(['Q', a - .3, b + .3, y1 + .28, y1 + (v ? 1.0 : .46), v]); if (D.bal?.includes(f)) L.push(['B', a - .2, b + .2, y(f) + .12, y0 - .15]); });
    L.push(['G', 0, W, y(f) - (f > 1 ? .1 : .3), y(f) + .08, f > 1 ? 10 : 24]); }
  { const t = D.man ? y(last) : h; L.push(['G', 0, W, t - .42, t + .02, 24], ['G', 0, W, t - .14, t + .04, 48]); for (let i = 0, k = Math.round(W / .75); i < k; i++) L.push(['G', (i + .36) * W / k, (i + .64) * W / k, t - .4, t - .14, 40]); if (D.man) L.push(['G', 0, W, h - .12, h + .02, 20]);
    if (D.lis && W > 3) for (const p of [.2, ...G.slice(1).map(q => q.x0), W - .2]) if (!im(1, p, p)) L.push(['G', p - .19, p + .19, E + .1, t - .42, 7]); }
  for (const e of erk) { const b = e[1], m = G[e[0]].m; L.push(['K', m - b / 2, m + b / 2, y(e[2]) - .05, e[3] === n - 1 && art === 2 ? h + (e[7] || 0) : y(e[3]) + g * .97, e[5], { t: e[4], n: e[3] - e[2] + 1 + (e[7] ? 1 : 0), g, dach: e[6], turm: e[7], y: y(e[2]) }]); }
  if (!art) { for (const [i, f] of D.balk || []) L.push(['Y', G[i].x0 + .1, G[i].x1 - .1, y(f) + .05, y(f) + 1.1]); if (D.gieb) { const [p, b, hh, form] = D.gieb; L.push(['Z', p * W - b / 2, p * W + b / 2, h, h + hh, form, { t: form ? .6 : 4.5 }]); } for (const a of D.auf || []) L.push(['F', ...a]); }
  // Erdgeschoss: Breiten einpassen, Rest als Pfeiler verteilen
  const eg = art === 2 ? D.eg.some(t => 'sr'.includes(t[0])) ? [['l', 1.2, D.eg[0][2]]] : [] : art ? D.egS || F(ax.length) : D.eg, su = eg.reduce((s, t) => s + t[1], 0), k = Math.min(1, (W - .28 * (eg.length + 1)) / su), pf = (W - su * k) / (eg.length + 1); x = pf; let wa = ware(eg.find(t => t[3])) || 0;
  for (const [t, b0, c, wort, mark] of eg) { if (wort) wa = ware([0, 0, 0, wort]); const b = b0 * k, a = x, z = x + b, yo = Math.min(E - .95, 3.3); x = z + pf; const kf = c || holz;
    if (t === 's') L.push(['S', a, z, .5, yo, wa, kf]); else if (t === 'l') L.push(['S', a, z, .06, yo, wa + 1, kf]); else if (t === 'r') L.push(['W', a, z, .5, Math.min(E - .5, yo + .45), 48 + 512 + wa * 512, kf]);
    else if (t === 'f') { L.push(['W', a, z, 1.0, Math.min(yo, 2.95), 32, fen]); if (D.klapp) for (const p of [a - .72, z + .22]) L.push(['G', p, p + .5, 1, 2.9, 6, D.klapp]); }
    else L.push(['W', a, z, .05, t === 't' ? Math.min(yo, 2.9) : Math.min(E - .5, yo + .3), (t === 't' ? 32 : 48) + 64 + (t === 'b' ? 256 : 128), kf]);
    if (wort) { const w = Math.min(Math.max(b + .1, 1.7), W - .2), m = Math.min(Math.max((a + z) / 2, w / 2 + .1), W - w / 2 - .1); L.push(['N', m - w / 2, m + w / 2, t === 'r' ? E - .4 : yo + .1, t === 'r' ? E + .08 : yo + .56, WORTE.indexOf([wort].flat()[0]), wort[1].length > 1 ? wort[1] : c]); }
    if (mark && 'srl'.includes(t)) L.push(['M', a - .12, z + .12, yo - .32, yo + .06, 0, mark]); }
  return L;
}
// Ware im Schaufenster nach dem Schild, siehe passt() in eckhaus.js
const WARE = { BÜCHER: 1, SCHUHE: 2, SPIELWAREN: 2, FAHRRÄDER: 2, MOTORRÄDER: 2, SCHLÜSSELDIENST: 2, TEPPICHE: 2, UHREN: 2, BLUMEN: 3, METZGEREI: 3, IMBISS: 3, 'OBST & GEMÜSE': 3, DROGERIE: 3, APOTHEKE: 3, BÄCKEREI: 3, CAFÉ: 3, MODE: 5 }, ware = t => t && (WARE[[t[3]].flat()[0]] || 4) * 2;
// Sucht die Straßenwände des Hauses und ersetzt sie durch Fronten. kanten: diese Wände zeichnet stadtplan.js nicht mehr
export function fassade(ox, oz, faces, y0, strasse) {
  const D = H[ox + '_' + oz]; if (!D) return null;
  const K = []; for (const q of faces) q.forEach((a, i) => { const b = q[(i + 1) % q.length], dx = b[0] - a[0], dz = b[2] - a[2], L = Math.hypot(dx, dz); if (a[3] && L > .2 && !faces.some(p => p !== q && p.some((c, j) => { const d = p[(j + 1) % p.length]; return Math.hypot(c[0] - b[0], c[2] - b[2]) + Math.hypot(d[0] - a[0], d[2] - a[2]) < .3; }))) K.push({ a, b, L, t: [dx / L, dz / L], ea: Math.min(a[1], b[1]) }); });
  let best = null, m = 0; for (const k of K) { const [ex, ez, d] = strasse((k.a[0] + k.b[0]) / 2, (k.a[2] + k.b[2]) / 2), v = d > 24 ? 0 : k.L * Math.max(0, (-k.t[1] * ex + k.t[0] * ez) / Math.hypot(ex, ez) - .5); if (v > m) { m = v; best = k; } } if (!best) return null;
  const fronten = [], kanten = new Map(), nah = (p, q, r) => Math.hypot(p[0] - q[0], p[2] - q[2]) < r;
  // Kanten in einer Flucht zusammenfassen
  const gruppe = s => { const M = [s], quer = k => (k.a[0] - s.a[0]) * -s.t[1] + (k.a[2] - s.a[2]) * s.t[0]; for (let neu = 1; neu;) { neu = 0; for (const k of K) if (!M.includes(k) && !kanten.has(k.a) && k.t[0] * s.t[0] + k.t[1] * s.t[1] > .97 && k.ea > s.ea - .8 && Math.abs(quer(k)) < .8 && M.some(o => nah(o.a, k.b, .8) || nah(o.b, k.a, .8))) { M.push(k); neu = 1; } } return M; };
  const bau = (s, art) => { const M = gruppe(s), l = p => (p[0] - s.a[0]) * s.t[0] + (p[2] - s.a[2]) * s.t[1], P = M.flatMap(k => [k.a, k.b]).sort((p, q) => l(p) - l(q)), A = P[0], B = P.at(-1).map((v, i) => v - (art ? 0 : (D.kurz || 0) * 1.3) * [s.t[0], 0, s.t[1]][i]), dx = B[0] - A[0], dz = B[2] - A[2], L = Math.hypot(dx, dz), a = [dx / L, dz / L], n = [-a[1], a[0]], vor = Math.max(...P.map(p => (p[0] - A[0]) * n[0] + (p[2] - A[2]) * n[1])) + .02, h = Math.min(...M.map(k => k.ea)) - y0; if (h < 3) return null;
    for (const k of M) kanten.set(k.a, y0 + h); fronten.push({ o: [A[0] + n[0] * vor, A[2] + n[1] * vor], a, n, y: y0, w: D.c, stein: D.s || mix(D.c, 1.13), quader: !D.putz, frei: 1, offen: [.1, .1], zu: [], eg: D.e && [h / 1.12 / (D.n + .15) * 1.15, D.e], wand: [[0, L / 1.3, 0, 0, h / 1.12]], teile: teile(D, L / 1.3, h / 1.12, art) }); return [A, B, a]; };
  const r = bau(best, 0); if (!r) return null;
  if (D.ecke) for (const e of [0, 1]) { let [A, B, t] = r; for (let i = 0; i < 4; i++) { const k = K.find(k => !kanten.has(k.a) && (e ? nah(k.a, B, .9) : nah(k.b, A, .9))); if (!k || k.t[0] * r[2][0] + k.t[1] * r[2][1] < -.5) break; const breit = gruppe(k).reduce((s, q) => s + q.L, 0), q = bau(k, breit < 5 ? 2 : 1); if (!q) break; [A, B, t] = q; const v = fronten[fronten.length - 1], u = i ? fronten[fronten.length - 2] : fronten[0], [li, re] = e ? [u, v] : [v, u], w = li.wand[0]; li.offen[1] = re.offen[0] = 0; // Lücke zwischen den beiden Fronten an der Ecke
    const dx = re.o[0] - li.o[0], dz = re.o[1] - li.o[1]; li.zu.push([[w[1], 0], [(dx * li.a[0] + dz * li.a[1]) / 1.3, (dx * li.n[0] + dz * li.n[1]) / 1.3], Math.min(w[4], re.wand[0][4])]); } }
  return { fronten, kanten, c: D.c };
}
