// Autos: Karosserien als glatte Flächen aus Profilkurven, Details (Fugen, Lichter, Scheiben) im Shader.
// Lokale Achsen: +z vorn, +y oben, x quer. Ursprung am Boden in der Mitte zwischen den Achsen.
import { THREE, curve, merge, M, clamp, lerp } from './util.js';
import { W as lit, nurNah } from './light.js';

// ---- Formen: Profilkurven über die Länge z -------------------------------------------------------------
const SPORT = {
  id: 0, z0: -2.26, z1: 2.24, axF: 1.32, axR: -1.33, rF: .335, rR: .355, track: .835, tw: .28,
  W: [[-2.26, .90], [-1.95, .965], [-1.33, 1.0], [-.65, .955], [.25, .925], [1.3, .98], [1.75, .955], [2.05, .885], [2.24, .80]],
  sh: [[-2.26, .80], [-1.9, .865], [-1.33, .885], [-.7, .80], [.2, .735], [.75, .765], [1.3, .815], [1.7, .735], [2.02, .585], [2.24, .49]],
  c: [[-2.26, .82], [-1.8, .86], [-1.0, .84], [.3, .76], [.9, .69], [1.3, .625], [1.75, .535], [2.05, .455], [2.24, .41]],
  s: [[-2.26, .30], [-1.95, .20], [-1.5, .15], [1.7, .13], [2.24, .13]],
  roof: [[-1.75, .85], [-1.35, .945], [-.95, 1.055], [-.5, 1.145], [-.15, 1.17], [.12, 1.14], [.55, .955], [1.02, .69]],
  gw: [[-1.75, .50], [-1.3, .68], [-.8, .80], [.1, .825], [.6, .79], [1.02, .62]], gr: [[-1.75, .40], [-.8, .54], [0, .57], [.6, .60], [1.02, .55]], g0: -1.75, g1: 1.02,
  roofZ: [-.62, .08], pB: [-.62, -.5], sideR: [-1.02, .62],
};
const SEDAN = {
  id: 1, z0: -2.35, z1: 2.3, axF: 1.38, axR: -1.38, rF: .335, rR: .335, track: .78, tw: .22,
  W: [[-2.35, .80], [-2.0, .89], [-1.38, .925], [0, .92], [1.38, .925], [1.9, .885], [2.3, .74]],
  sh: [[-2.35, .90], [-1.9, .97], [-1.38, .975], [0, .945], [1.0, .91], [1.38, .90], [1.9, .81], [2.3, .68]],
  c: [[-2.35, .97], [-1.9, 1.01], [-1.2, 1.0], [.6, .98], [1.1, .95], [1.6, .89], [2.05, .79], [2.3, .68]],
  s: [[-2.35, .34], [-1.9, .24], [1.9, .20], [2.3, .24]],
  roof: [[-1.95, 1.0], [-1.45, 1.17], [-.95, 1.36], [-.5, 1.435], [0, 1.45], [.35, 1.40], [.8, 1.18], [1.22, .95]],
  gw: [[-1.95, .62], [-1.4, .74], [0, .80], [.7, .78], [1.22, .66]], gr: [[-1.95, .5], [-.9, .56], [0, .58], [.7, .60], [1.22, .60]], g0: -1.95, g1: 1.22,
  roofZ: [-.95, .28], pB: [-.22, -.12], sideR: [-1.38, .86],
};
const HATCH = {
  ...SEDAN, id: 2, z0: -1.95, z1: 2.0, axF: 1.27, axR: -1.27, rF: .32, rR: .32, track: .75,
  W: [[-1.95, .80], [-1.7, .87], [-1.27, .89], [0, .885], [1.27, .89], [1.7, .84], [2.0, .70]],
  sh: [[-1.95, .93], [-1.27, .99], [0, .96], [1.27, .91], [1.7, .82], [2.0, .68]],
  c: [[-1.95, 1.0], [-1.27, 1.03], [.6, 1.0], [1.1, .96], [1.6, .86], [2.0, .70]],
  s: [[-1.95, .33], [-1.6, .24], [1.6, .20], [2.0, .24]],
  roof: [[-1.88, 1.02], [-1.72, 1.24], [-1.45, 1.41], [-1.0, 1.475], [-.2, 1.50], [.3, 1.44], [.8, 1.2], [1.2, .95]],
  gw: [[-1.88, .66], [-1.4, .76], [0, .79], [.7, .76], [1.2, .64]], gr: [[-1.88, .54], [-.9, .6], [0, .6], [.7, .6], [1.2, .58]], g0: -1.88, g1: 1.2, roofZ: [-1.42, .2], pB: [-.3, -.2], sideR: [-1.5, .84],
  f: { ly: .68, ty: .84 },
};
const SUV = {
  ...SEDAN, id: 3, z0: -2.25, z1: 2.25, axF: 1.38, axR: -1.38, rF: .385, rR: .385, track: .82, tw: .25,
  W: [[-2.25, .86], [-1.95, .95], [-1.38, .985], [0, .97], [1.38, .98], [1.9, .93], [2.25, .80]],
  sh: [[-2.25, 1.10], [-1.38, 1.15], [0, 1.12], [1.38, 1.08], [1.9, 1.0], [2.25, .86]],
  c: [[-2.25, 1.15], [-1.38, 1.2], [.7, 1.18], [1.38, 1.13], [1.9, 1.05], [2.25, .88]],
  s: [[-2.25, .42], [-1.8, .32], [1.8, .28], [2.25, .34]],
  roof: [[-2.16, 1.18], [-1.98, 1.44], [-1.7, 1.66], [-1.2, 1.73], [-.2, 1.76], [.35, 1.69], [.85, 1.42], [1.25, 1.12]],
  gw: [[-2.16, .74], [-1.7, .83], [0, .86], [.8, .84], [1.25, .72]], gr: [[-2.16, .62], [-1, .67], [0, .67], [.8, .67], [1.25, .66]], g0: -2.16, g1: 1.25, roofZ: [-1.68, .26], pB: [-.3, -.2], sideR: [-1.8, .9],
  m: 1.3, f: { ly: .84, ty: .98, lo: .46, ky: .76, kv: .60, gy: .50, hy: 1.02, gs: .57, matt: 1 },
};
const VAN = {
  ...SEDAN, id: 4, z0: -2.55, z1: 2.5, axF: 1.62, axR: -1.58, rF: .36, rR: .36, track: .83, tw: .24,
  W: [[-2.55, .92], [-2.3, .985], [0, 1.0], [1.62, .99], [2.15, .94], [2.5, .80]],
  sh: [[-2.55, 1.18], [1.0, 1.18], [1.62, 1.12], [2.1, 1.0], [2.5, .82]],
  c: [[-2.55, 1.25], [1.2, 1.25], [1.75, 1.17], [2.1, 1.05], [2.5, .84]],
  s: [[-2.55, .36], [-2.1, .30], [2.1, .28], [2.5, .32]],
  roof: [[-2.64, 1.98], [-2.55, 2.12], [-2.2, 2.2], [0, 2.24], [.75, 2.18], [1.15, 1.92], [1.8, 1.18]],
  gw: [[-2.64, .885], [-2.2, .965], [0, .985], [.8, .975], [1.3, .94], [1.8, .80]], gr: [[-2.5, .84], [0, .84], [.8, .82], [1.8, .76]], g0: -2.64, g1: 1.8, roofZ: [-2.4, .8], pB: [-2.3, .22], sideR: [-2.45, 1.4],
  m: 1.7, f: { ly: .80, ty: .88, ky: .66, hy: .98, gs: .57, t: [.28, -1.05, .68, 9] },
};
const BUS = { ...VAN, m: 1.8, f: { ...VAN.f, bus: 1 } };
const KOMBI = {
  ...SEDAN, z0: -2.4,
  W: [[-2.4, .81], [-2.05, .89], [-1.38, .925], [0, .92], [1.38, .925], [1.9, .885], [2.3, .74]],
  sh: [[-2.4, .93], [-1.38, .975], [0, .945], [1.0, .91], [1.38, .90], [1.9, .81], [2.3, .68]],
  c: [[-2.4, 1.0], [-1.2, 1.02], [.6, .98], [1.1, .95], [1.6, .89], [2.05, .79], [2.3, .68]],
  roof: [[-2.33, 1.03], [-2.12, 1.26], [-1.8, 1.40], [-1.1, 1.465], [-.2, 1.475], [.35, 1.41], [.8, 1.18], [1.22, .95]],
  gw: [[-2.33, .67], [-1.7, .77], [0, .80], [.7, .78], [1.22, .66]], gr: [[-2.33, .54], [-1.5, .60], [.7, .60], [1.22, .60]], g0: -2.33, roofZ: [-1.8, .28], sideR: [-1.95, .86],
  f: { ty: .84 },
};
const KLEIN = {
  ...HATCH, z0: -1.72, z1: 1.72, axF: 1.14, axR: -1.14, rF: .30, rR: .30, track: .69, tw: .20,
  W: [[-1.72, .74], [-1.5, .80], [-1.14, .82], [0, .815], [1.14, .82], [1.5, .78], [1.72, .66]],
  sh: [[-1.72, .92], [-1.14, .97], [0, .95], [1.14, .93], [1.5, .85], [1.72, .72]],
  c: [[-1.72, 1.0], [-1.1, 1.02], [.6, 1.01], [1.1, .97], [1.45, .89], [1.72, .74]],
  s: [[-1.72, .32], [-1.4, .24], [1.4, .20], [1.72, .25]],
  roof: [[-1.66, 1.02], [-1.52, 1.26], [-1.28, 1.43], [-.8, 1.51], [-.1, 1.53], [.35, 1.45], [.8, 1.2], [1.15, .96]],
  gw: [[-1.66, .62], [-1.2, .70], [0, .73], [.7, .70], [1.15, .58]], gr: [[-1.66, .50], [-.8, .55], [.7, .55], [1.15, .52]], g0: -1.66, g1: 1.15, roofZ: [-1.28, .28], pB: [-.44, -.34], sideR: [-1.3, .84],
  m: .8, f: { ly: .70, ty: .85, lx: .55, t: [-.39, 9, -.12, 9] },
};
const COUPE = {
  ...SEDAN, z0: -2.2, z1: 2.25, rF: .34, rR: .34,
  W: [[-2.2, .82], [-1.9, .90], [-1.38, .945], [0, .91], [1.38, .93], [1.9, .88], [2.25, .75]],
  sh: [[-2.2, .87], [-1.38, .93], [0, .87], [1.0, .85], [1.38, .84], [1.9, .74], [2.25, .62]],
  c: [[-2.2, .93], [-1.6, .97], [.6, .92], [1.1, .89], [1.6, .81], [2.0, .72], [2.25, .62]],
  roof: [[-2.0, .95], [-1.5, 1.09], [-1.0, 1.22], [-.5, 1.295], [-.05, 1.31], [.3, 1.26], [.75, 1.08], [1.15, .88]],
  gw: [[-2.0, .60], [-1.4, .72], [0, .77], [.7, .75], [1.15, .62]], gr: [[-2.0, .48], [-.9, .54], [0, .56], [1.15, .56]], g0: -2.0, g1: 1.15, roofZ: [-.75, .16], pB: [-.50, -.42], sideR: [-1.2, .76],
  f: { ly: .60, ty: .77, kv: .42, gy: .34, hy: .80, t: [-.46, 9, -.18, 9] },
};
const PICKUP = {
  ...SUV, z0: -2.6, z1: 2.35, axF: 1.5, axR: -1.5, rF: .40, rR: .40,
  W: [[-2.6, .92], [-2.3, .97], [-1.5, .985], [0, .97], [1.5, .985], [2.0, .93], [2.35, .80]],
  sh: [[-2.6, 1.08], [0, 1.10], [1.5, 1.06], [2.0, .98], [2.35, .86]],
  c: [[-2.6, 1.12], [-.7, 1.13], [.8, 1.16], [1.5, 1.12], [2.0, 1.03], [2.35, .88]],
  s: [[-2.6, .48], [-2.0, .40], [2.0, .34], [2.35, .38]],
  roof: [[-.72, 1.40], [-.62, 1.62], [-.4, 1.73], [0, 1.77], [.45, 1.70], [.95, 1.42], [1.35, 1.12]],
  gw: [[-.72, .80], [0, .85], [.9, .83], [1.35, .72]], gr: [[-.72, .66], [0, .67], [1.35, .66]], g0: -.72, g1: 1.35, roofZ: [-.55, .36], pB: [-9, -9], sideR: [-.62, 1.0],
  m: 1.5, f: { ...SUV.f, ty: .94, t: [-.62, 9, -.30, 9], lade: [-2.42, -.88] },
};
const KLASSIK = {
  ...SEDAN, z0: -2.2, z1: 2.2, axF: 1.3, axR: -1.25, rF: .31, rR: .31, track: .71, tw: .19,
  W: [[-2.2, .78], [-2.0, .82], [-1.3, .84], [1.3, .84], [2.0, .82], [2.2, .76]],
  sh: [[-2.2, .90], [0, .93], [1.6, .90], [2.2, .84]], c: [[-2.2, .94], [-1.2, .97], [.8, .97], [1.6, .94], [2.2, .86]],
  s: [[-2.2, .36], [-1.9, .28], [1.9, .28], [2.2, .36]],
  roof: [[-1.45, .97], [-1.18, 1.24], [-.95, 1.38], [-.6, 1.43], [0, 1.44], [.35, 1.41], [.72, 1.2], [1.02, .95]],
  gw: [[-1.45, .66], [-1.0, .72], [0, .74], [.7, .72], [1.02, .66]], gr: [[-1.45, .60], [0, .63], [1.02, .62]], g0: -1.45, g1: 1.02, roofZ: [-.9, .30], pB: [-.2, -.12], sideR: [-1.0, .76],
  f: { ly: .72, ty: .74, lx: .57, kv: .54, ky: .57, rund: 1 },
};
const LKW = {
  ...SEDAN, z0: -3.3, z1: 2.75, axF: 1.95, axR: -1.95, rF: .44, rR: .44, track: .81, tw: .30,
  W: [[-3.3, .97], [0, 1.0], [2.0, 1.0], [2.45, .97], [2.75, .86]],
  sh: [[-3.3, .80], [.9, .80], [1.35, 1.18], [2.3, 1.18], [2.75, 1.0]], c: [[-3.3, .85], [.9, .85], [1.35, 1.24], [2.3, 1.24], [2.75, 1.02]],
  s: [[-3.3, .48], [-2.9, .42], [2.3, .34], [2.75, .38]],
  roof: [[1.2, 2.1], [1.32, 2.3], [1.6, 2.38], [1.95, 2.34], [2.2, 2.1], [2.6, 1.2]],
  gw: [[1.2, .93], [2.0, .93], [2.6, .82]], gr: [[1.2, .80], [2.0, .80], [2.6, .76]], g0: 1.2, g1: 2.6, roofZ: [0, 1.95], pB: [-9, -9], sideR: [1.2, 2.5],
  m: 2.4, koffer: [1.03, .92, 3.02, -3.32, 1.03], f: { ly: .80, ty: .72, lo: .44, ky: .575, kv: .56, gy: .46, hy: 1.06, gs: -1, lx: .72, t: [1.45, 9, 1.6, 9] }, // Koffer: halbe Breite, unten, oben, hinten, vorn
};
const FLOH = { // Kleinwagen des Spielers
  ...KLEIN, id: 7, z0: -1.74, z1: 1.76, axF: 1.16, axR: -1.14, rF: .32, rR: .32, track: .735, tw: .23,
  W: [[-1.74, .76], [-1.5, .835], [-1.14, .865], [-.5, .825], [.5, .825], [1.16, .865], [1.5, .82], [1.76, .69]],
  sh: [[-1.74, .90], [-1.14, .955], [0, .925], [.8, .915], [1.16, .91], [1.5, .85], [1.76, .74]],
  c: [[-1.74, .98], [-1.1, 1.0], [.6, .985], [1.1, .955], [1.45, .905], [1.76, .77]],
  s: [[-1.74, .31], [-1.4, .20], [1.4, .17], [1.76, .22]],
  roof: [[-1.70, 1.02], [-1.60, 1.24], [-1.40, 1.385], [-.95, 1.44], [-.1, 1.445], [.28, 1.395], [.72, 1.175], [1.08, .955]],
  gw: [[-1.70, .65], [-1.2, .72], [0, .74], [.7, .715], [1.08, .60]], gr: [[-1.70, .54], [-.8, .59], [.7, .59], [1.08, .55]], g0: -1.70, g1: 1.08, roofZ: [-1.50, .24], pB: [-.46, -.36], sideR: [-1.34, .80],
};
const BULLE = { // Achtzylinder des Spielers: lange Haube, kurzes Heck, breite Hüften
  ...COUPE, id: 8, z0: -2.34, z1: 2.38, axF: 1.42, axR: -1.34, rF: .345, rR: .365, track: .83, tw: .27,
  W: [[-2.34, .84], [-2.0, .925], [-1.34, .985], [-.6, .92], [.2, .905], [1.42, .965], [2.0, .93], [2.38, .83]],
  sh: [[-2.34, .86], [-1.9, .925], [-1.34, .965], [-.7, .885], [.2, .855], [1.0, .865], [1.42, .875], [2.0, .82], [2.38, .745]],
  c: [[-2.34, .93], [-1.9, .965], [-1.2, .97], [.5, .905], [1.0, .90], [1.42, .885], [2.0, .835], [2.38, .755]],
  s: [[-2.34, .27], [-1.95, .20], [2.0, .18], [2.38, .21]],
  roof: [[-2.02, .975], [-1.6, 1.07], [-1.1, 1.20], [-.6, 1.29], [-.2, 1.315], [.12, 1.275], [.50, 1.10], [.86, .90]],
  gw: [[-2.02, .60], [-1.4, .73], [-.2, .785], [.5, .76], [.86, .64]], gr: [[-2.02, .46], [-1.0, .53], [0, .56], [.86, .55]], g0: -2.02, g1: .86, roofZ: [-.78, .02], pB: [-.62, -.54], sideR: [-1.12, .50],
};
const BLITZ = { // Stromer des Spielers: langer Radstand, ein Bogen von der Haube bis zum Heck, Dach ganz aus Glas
  ...COUPE, id: 9, z0: -2.32, z1: 2.34, axF: 1.46, axR: -1.44, rF: .355, rR: .36, track: .82, tw: .25,
  W: [[-2.32, .81], [-2.0, .895], [-1.44, .955], [-.6, .925], [.3, .92], [1.46, .95], [2.0, .89], [2.34, .77]],
  sh: [[-2.32, .895], [-1.9, .935], [-1.44, .945], [-.6, .875], [.3, .84], [1.0, .835], [1.46, .835], [2.0, .745], [2.34, .635]],
  c: [[-2.32, .985], [-1.9, 1.0], [-1.2, .97], [.6, .915], [1.1, .885], [1.46, .85], [2.0, .76], [2.34, .655]],
  s: [[-2.32, .30], [-1.95, .19], [2.0, .15], [2.34, .18]],
  roof: [[-2.12, 1.0], [-1.7, 1.115], [-1.2, 1.245], [-.7, 1.335], [-.2, 1.375], [.2, 1.355], [.7, 1.205], [1.15, 1.0], [1.38, .885]],
  gw: [[-2.12, .58], [-1.5, .70], [-.2, .785], [.6, .765], [1.38, .60]], gr: [[-2.12, .44], [-1.0, .53], [0, .56], [.7, .57], [1.38, .53]], g0: -2.12, g1: 1.38, roofZ: [-1.0, .14], pB: [-.34, -.27], sideR: [-1.50, .92],
};
const BOCK = { // Pick-up des Spielers: hochgelegt, kantig, kurze Kabine, offene Ladefläche
  ...PICKUP, id: 10, z0: -2.50, z1: 2.36, axF: 1.50, axR: -1.50, rF: .43, rR: .43, track: .84, tw: .30,
  W: [[-2.5, .89], [-2.2, .94], [-1.5, .955], [0, .935], [1.5, .955], [2.0, .93], [2.36, .86]],
  sh: [[-2.5, 1.12], [0, 1.13], [1.0, 1.13], [1.5, 1.12], [2.0, 1.08], [2.36, 1.01]],
  c: [[-2.5, 1.15], [-.8, 1.16], [.8, 1.20], [1.5, 1.185], [2.0, 1.14], [2.36, 1.05]],
  s: [[-2.5, .58], [-2.0, .50], [2.0, .44], [2.36, .52]],
  roof: [[-.86, 1.48], [-.76, 1.70], [-.5, 1.80], [0, 1.835], [.40, 1.78], [.82, 1.50], [1.16, 1.18]],
  gw: [[-.86, .78], [0, .825], [.8, .81], [1.16, .72]], gr: [[-.86, .66], [0, .68], [1.16, .66]], g0: -.86, g1: 1.16, roofZ: [-.70, .32], pB: [-9, -9], sideR: [-.72, .93],
  f: { lade: [-2.40, -.98] },
};
export const SPECS = { SPORT, SEDAN, HATCH, SUV, VAN, BUS, KOMBI, KLEIN, COUPE, PICKUP, KLASSIK, LKW, FLOH, BULLE, BLITZ, BOCK };

const cr = (a, b, c, d, t) => .5 * ((2 * b) + (-a + c) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (-a + 3 * b - 3 * c + d) * t * t * t);
// Halber Querschnitt (Stützpunkte) -> n+1 Punkte, gespiegelt zum geschlossenen Ring
function ring(P, n) {
  const k = P.length - 1, half = [];
  for (let i = 0; i <= n; i++) {
    const f = i / n * k, j = Math.min(Math.floor(f), k - 1), t = f - j;
    const g = q => q < 0 ? [-P[-q][0], P[-q][1]] : q > k ? [-P[2 * k - q][0], P[2 * k - q][1]] : P[q];
    const a = g(j - 1), b = g(j), c = g(j + 1), d = g(j + 2);
    half.push([Math.max(0, cr(a[0], b[0], c[0], d[0], t)), cr(a[1], b[1], c[1], d[1], t), i / n]);
  }
  half[0][0] = 0; half[n][0] = 0; return half;
}
function loft(rings, closedBottom, part) { // rings: [{z(x,y), h:[[x,y,u]..]}]
  const n = rings[0].length, m = rings.length, full = closedBottom ? 2 * n - 2 : 2 * n - 1, pos = [], uv = [], idx = [];
  for (const h of rings) for (let i = 0; i < full; i++) { const mir = i >= n, q = h[mir ? 2 * n - 2 - i : i]; pos.push(mir ? -q[0] : q[0], q[1], q[3]); uv.push(q[2], mir ? -1 : 1); }
  const seg = closedBottom ? full : full - 1;
  for (let r = 0; r < m - 1; r++) for (let i = 0; i < seg; i++) { const a = r * full + i, b = r * full + (i + 1) % full, c = a + full, d = b + full; idx.push(a, b, c, b, d, c); }
  const g = new THREE.BufferGeometry(); g.setAttribute('position', new THREE.Float32BufferAttribute(pos, 3)); g.setAttribute('uv', new THREE.Float32BufferAttribute(uv, 2)); g.setIndex(idx); g.computeVertexNormals();
  g.setAttribute('part', new THREE.Float32BufferAttribute(new Float32Array(pos.length / 3).fill(part), 1)); return g;
}
function shell(S, q) {
  const W = curve(S.W), sh = curve(S.sh), c = curve(S.c), s = curve(S.s), NZ = Math.round(110 * q), NU = Math.round(44 * q), CAP = Math.round(14 * q) + 3, rings = [];
  const sec = z => { const w = W(z), a = s(z), b = sh(z), t = c(z), y = f => lerp(a, b, f); return ring([[0, a], [.45 * w, a], [.80 * w, a + .005], [.945 * w, a + .045], [.985 * w, y(.30)], [.972 * w, y(.58)], [w, y(.83)], [.968 * w, y(.955)], [.86 * w, lerp(b, t, .08) + .008], [.62 * w, lerp(b, t, .62) + .006], [.32 * w, t + .004], [0, t]], NU); };
  const add = (z, k, zo, bow) => { const h = sec(z), cy = lerp(s(z), c(z), .5), w = W(z); rings.push(h.map(p => { const x = p[0] * k, y = cy + (p[1] - cy) * k; return [x, y, p[2], zo - bow * Math.pow(Math.abs(x) / w, 2.4)]; })); };
  const f = .16, bowR = -.16, bowF = .26; // Endkappen: gerundet, in der Draufsicht gewölbt
  const kap = i => { const k = .001 + .999 * (1 - (1 - i / CAP) ** 2); return [k, f * .45 * Math.cos(Math.asin(Math.pow(k, 1 / .42)))]; }; // Ringe zum Rand hin dichter, sonst zeichnet sich ein X ab
  for (let i = 0; i < CAP; i++) { const [k, z] = kap(i); add(S.z0, k, S.z0 - z, bowR); }
  for (let i = 0; i <= NZ; i++) { const z = lerp(S.z0, S.z1, i / NZ), e0 = Math.max(0, 1 - (z - S.z0) / .9), e1 = Math.max(0, 1 - (S.z1 - z) / 1.0); add(z, 1, z, bowR * e0 * e0 + bowF * e1 * e1); }
  for (let i = CAP - 1; i >= 0; i--) { const [k, z] = kap(i); add(S.z1, k, S.z1 + z, bowF); }
  return loft(rings, true, 0);
}
function canopy(S, q) {
  const R = curve(S.roof), gw = curve(S.gw), gr = curve(S.gr), sh = curve(S.sh), c = curve(S.c), N = Math.round(64 * q), U = Math.round(30 * q), rings = [], W = curve(S.W), bow = (x, z) => .16 * clamp(1 - (z - S.z0) / .9, 0, 1) ** 2 * Math.pow(x / W(Math.max(z, S.z0)), 2.4);
  for (let i = 0; i <= N; i++) {
    const z = lerp(S.g0, S.g1, i / N), b = Math.min(sh(z), c(z)) - .10, t = R(z), h = t - b, w = gw(z), r = Math.min(gr(z), w);
    const P = [[w + .015, b], [w - .01, b + h * .28], [lerp(w, r, .42), b + h * .58], [lerp(w, r, .85), b + h * .84], [r * .84, b + h * .955], [r * .45, b + h * .995], [0, b + h]];
    const k = P.length - 1, H = [];
    for (let j = 0; j <= U; j++) { const f = j / U * k, a = Math.min(Math.floor(f), k - 1), v = f - a, g = q => q < 0 ? [2 * P[0][0] - P[1][0], 2 * P[0][1] - P[1][1]] : q > k ? [-P[2 * k - q][0], P[2 * k - q][1]] : P[q]; const A = g(a - 1), B = g(a), C = g(a + 1), D = g(a + 2); H.push([Math.max(0, cr(A[0], B[0], C[0], D[0], v)), cr(A[1], B[1], C[1], D[1], v), j / U, z]); }
    for (const p of H) p[3] += bow(p[0], z); // Heck gewölbt wie die Karosserie
    H[U][0] = 0; rings.push(H);
  }
  const e = rings[0], cy = e[0][1]; for (const k of [.985, .95, .75, .5, .25, .01]) rings.unshift(e.map(p => [p[0] * k, cy + (p[1] - cy) * k, p[2], S.g0 + bow(p[0] * k, S.g0) - Math.min(1 - k, .05) * .5]));
  return loft(rings, false, 1);
}
const box = (w, h, d) => new THREE.BoxGeometry(w, h, d);
function extras(S, kind) { // Anbauteile: Teil 2 = schwarz matt, 3 = Lack ohne Muster, 4 = Metall, 5 = Blau, 6 = Rot
  const L = [], a = (g, m, part) => L.push({ g, m, part }), sh = curve(S.sh), W = curve(S.W), s = curve(S.s);
  for (const [z, r] of [[S.axF, S.rF], [S.axR, S.rR]]) for (const x of [-1, 1]) { // Radkästen
    const aus = kind === 'BULLE' ? .04 : 0 /* breite Hüften: Radkasten weiter nach außen */, g = new THREE.CylinderGeometry(r + .06, r + .06, .26 + aus, 28, 1, true, 0, Math.PI); g.rotateZ(Math.PI / 2); a(g, M(x * (W(z) - .22 + aus / 2), r, z), 2);
    const u = Math.asin((r - s(z)) / (r + .07)); a(new THREE.CircleGeometry(r + .07, 28, -u, Math.PI + 2 * u), M(x * (W(z) - .345), r, z, 0, x * Math.PI / 2, 0), 2);
  }
  const ell = new THREE.SphereGeometry(1, 18, 12), mz = S.sideR[1] - .02, my = sh(mz) + (kind === 'SPORT' ? .13 : kind === 'FLOH' ? .105 : .15), mx = W(mz);
  { const P = ell.attributes.position, N = ell.attributes.normal; for (let i = 0; i < P.count; i++) if (P.getZ(i) < -.3) { P.setZ(i, -.3); N.setXYZ(i, 0, 0, -1); } } // Gehäuse hinten flach, dort sitzt das Spiegelglas
  const glas = new THREE.CircleGeometry(1, 28).rotateY(Math.PI).translate(0, 0, -.33);
  for (const x of [-1, 1]) { const O = M(x * (mx + .05), my, mz, 0, x * .12, 0, .115, .062, .075); a(ell, O, 3); a(glas, O.clone().multiply(new THREE.Matrix4().makeScale(.86, .82, 1)), 7); { const A = new THREE.Vector3(x * (mx - .07), sh(mz) - .05, mz + .05), E = new THREE.Vector3(x * (mx - .02), my - .02, mz + .025), D = E.clone().sub(A), L = D.length(); a(new THREE.CylinderGeometry(.020, .034, L, 12), new THREE.Matrix4().compose(A.add(E).multiplyScalar(.5), new THREE.Quaternion().setFromUnitVectors(new THREE.Vector3(0, 1, 0), D.normalize()), new THREE.Vector3(1, 1, 1.7)), 2); } /* Arm reicht von der Schulter bis in den Spiegel */ }
  if (kind === 'SPORT') {
    a(box(1.36, .018, .30), M(0, .128, 1.98, .04), 2);                       // Frontlippe
    for (const x of [-.52, -.26, 0, .26, .52]) a(box(.018, .13, .34), M(x, .275, -2.16, .35), 2); // Diffusor
    for (const x of [-1, 1]) { a(box(.10, .035, 1.72), M(x * .90, .165, 0), 2); a(new THREE.TorusGeometry(.062, .012, 8, 24), M(x * .17, .43, -2.37), 4); a(new THREE.CylinderGeometry(.06, .06, .12, 20, 1, true), M(x * .17, .43, -2.32, Math.PI / 2), 4); a(new THREE.CircleGeometry(.06, 20), M(x * .17, .43, -2.33, 0, Math.PI), 2); }
    // Heckflügel: Profil über die Breite leicht gewölbt
    const wing = box(1.78, .028, .30, 1, 1, 1); a(wing, M(0, 1.095, -2.08, .13), 2); for (const x of [-1, 1]) { a(box(.022, .17, .36), M(x * .895, 1.07, -2.08, .05), 3); a(box(.03, .27, .16), M(x * .48, .96, -2.02, .25), 2); }
  }
  const rohr = (r, l) => new THREE.CylinderGeometry(r, r, l, 28, 1, true).rotateX(Math.PI / 2);
  const flach = (w, h, d, fn) => { const g = new THREE.BoxGeometry(w, h, d, 24, 1, 1), p = g.attributes.position; for (let i = 0; i < p.count; i++) { const [y, z] = fn(p.getX(i), p.getZ(i)); p.setY(i, p.getY(i) + y); p.setZ(i, p.getZ(i) + z); } g.computeVertexNormals(); return g; }; // Platte, über die Breite gebogen
  if (kind === 'FLOH') {
    a(flach(1.16, .020, .16, x => [0, -.30 * Math.pow(Math.abs(x) / .69, 2.4)]), M(0, .195, 1.715), 2); a(new THREE.TorusGeometry(.034, .009, 8, 24), M(-.46, .30, 1.70, .3, .5), 6); // Frontlippe, Abschlepphaken
    for (const x of [-1, 1]) {
      a(rohr(.078, .09), M(x * .215, .625, 1.845), 2); a(new THREE.SphereGeometry(.078, 24, 8, 0, 6.2832, 0, Math.PI / 2).rotateX(-Math.PI / 2), M(x * .215, .625, 1.80, 0, 0, 0, 1, 1, .5), 2); a(new THREE.TorusGeometry(.078, .009, 8, 32), M(x * .215, .625, 1.89), 4); a(new THREE.CircleGeometry(.075, 28), M(x * .215, .625, 1.886), 9); // Zusatzscheinwerfer
      a(new THREE.TorusGeometry(.052, .010, 8, 24), M(x * .078, .315, -1.815), 4); a(rohr(.05, .14), M(x * .078, .315, -1.75), 4); a(new THREE.CircleGeometry(.05, 20), M(x * .078, .315, -1.76, 0, Math.PI), 2); // Doppelrohr in der Mitte
      a(new THREE.CapsuleGeometry(.011, .13, 4, 10).rotateX(Math.PI / 2), M(x * (W(-.28) + .008), .815, -.28, 0, 0, 0, .8, 1, 1), 4); // Türgriff
      a(box(.20, .17, .010), M(x * .735, .205, -1.505, .08), 2); // Schmutzfänger
      a(box(.46, .010, .016), M(x * .25 + .03, 1.020 - .02, .985, .5, 0, -.075 * x), 2); a(box(.014, .014, .10), M(x * .25 + .20, .975, 1.03, .45, .25), 2); // Scheibenwischer
    }
    a(flach(1.06, .030, .34, (x, z) => [-.085 * x * x / .28 - (z < 0 ? 0 : .012), z < 0 ? .07 * x * x / .28 : 0]), M(0, 1.392, -1.525, -.06), 3); a(box(.34, .014, .012), M(0, 1.380, -1.694), 9); // Dachspoiler mit drittem Bremslicht
    a(new THREE.CylinderGeometry(.003, .005, .34, 8), M(0, 1.58, -1.27, -.45), 2); a(new THREE.SphereGeometry(.016, 12, 8), M(0, 1.432, -1.20), 2); // Antenne
  }
  if (kind === 'BULLE') {
    const R = curve(S.roof), rund = (w, h, d, fn) => { const g = new THREE.SphereGeometry(1, 40, 24), p = g.attributes.position; for (let i = 0; i < p.count; i++) { const v = [p.getX(i), p.getY(i), p.getZ(i)], r = v.reduce((q, x) => q + x ** 6, 0) ** (-1 / 6), [x, y, z] = v.map(q => q * r); p.setXYZ(i, x * w, y * h * fn(z), z * d); } g.computeVertexNormals(); return g; }; // Quader mit runden Kanten
    a(rund(.185, .085, .27, z => .72 + .28 * z), M(0, .925, 1.33, .03), 3); a(rund(.150, .030, .02, () => 1), M(0, .955, 1.592), 2); // Lufthutze, vorn offen
    a(flach(1.22, .020, .20, x => [0, -.30 * Math.pow(Math.abs(x) / .83, 2.4)]), M(0, .200, 2.315), 2); // Frontlippe
    a(flach(1.22, .030, .20, x => [-.085 * x * x / .53, .17 * Math.pow(Math.abs(x) / .84, 2.4)]), M(0, .955, -2.315, .30), 3); a(box(.42, .013, .012), M(0, .980, -2.411), 9); // Abrisskante mit drittem Bremslicht
    for (let z = -1.84; z < -.9; z += .17) a(flach(1.5 * curve(S.gr)(z), .012, .125, x => [-.035 * x * x / .16, 0]), M(0, R(z) + .030, z, -.02), 2); // Lamellen über der Heckscheibe
    for (const x of [-1, 1]) {
      a(box(.022, .020, 1.06), M(x * .27, R(-1.42) + .012, -1.42, -.245), 2);
      for (const d of [-.056, .056]) { a(new THREE.TorusGeometry(.047, .009, 8, 24), M(x * .50 + d, .310, -2.395), 4); a(rohr(.046, .16), M(x * .50 + d, .310, -2.315), 4); a(new THREE.CircleGeometry(.046, 20), M(x * .50 + d, .310, -2.345, 0, Math.PI), 2); } // zwei Doppelrohre
      a(new THREE.CapsuleGeometry(.011, .13, 4, 10).rotateX(Math.PI / 2), M(x * (W(-.42) + .006), .775, -.42, 0, 0, 0, .8, 1, 1), 4); // Türgriff
      a(new THREE.CylinderGeometry(.020, .020, .012, 16), M(x * .535, curve(S.c)(2.02) - .012, 2.02, .12), 4); // Haubenhalter
      a(box(.48, .010, .016), M(x * .26 + .03, R(.75) - .008, .765, .5, 0, -.075 * x), 2); // Scheibenwischer
    }
  }
  if (kind === 'BLITZ') {
    const R = curve(S.roof), c = curve(S.c);
    a(flach(1.24, .018, .18, x => [0, -.26 * Math.pow(Math.abs(x) / .77, 2.4)]), M(0, .172, 2.30), 2); // Frontlippe
    a(flach(1.16, .026, .20, x => [-.11 * x * x / .53, .16 * Math.pow(Math.abs(x) / .81, 2.4)]), M(0, c(-2.25) + .022, -2.285, .24), 3); a(box(.50, .010, .012), M(0, c(-2.25) + .043, -2.381), 9); // Abrisskante mit drittem Bremslicht
    for (const x of [-.45, -.15, .15, .45]) a(box(.016, .10, .30), M(x, .300, -2.19, .32), 2); // Diffusor
    a(new THREE.SphereGeometry(1, 16, 12), M(0, R(-1.12) + .012, -1.14, -.25, 0, 0, .016, .050, .095), 2); // Antenne als Flosse
    for (const x of [-1, 1]) a(box(.50, .010, .016), M(x * .25 + .03, R(1.27) - .006, 1.285, .5, 0, -.075 * x), 2); // Scheibenwischer
  }
  if (kind === 'BOCK') {
    const R = curve(S.roof), stab = (A, B, r, part = 2) => { const D = new THREE.Vector3(...B).sub(new THREE.Vector3(...A)), l = D.length(); a(new THREE.CylinderGeometry(r, r, l + r, 14), new THREE.Matrix4().compose(new THREE.Vector3(...A).addScaledVector(D, .5), new THREE.Quaternion().setFromUnitVectors(new THREE.Vector3(0, 1, 0), D.normalize()), new THREE.Vector3(1, 1, 1)), part); };
    for (const z of [S.axF, S.axR]) for (const x of [-1, 1]) a(new THREE.TorusGeometry(S.rF + .085, .034, 10, 36, Math.PI * .94).rotateZ(Math.PI * .03).rotateY(Math.PI / 2), M(x * (W(z) + .005), S.rF - .01, z, 0, 0, 0, 2.1, 1, 1), 2); // Kotflügel
    a(flach(1.78, .15, .14, x => [0, -.30 * Math.pow(Math.abs(x) / .89, 2.4)]), M(0, .515, 2.66), 2); a(box(1.50, .16, .50), M(0, .50, 2.20), 2); a(box(.40, .09, .12), M(0, .600, 2.66), 2); a(box(.20, .045, .012), M(0, .600, 2.724), 4); // Stoßstange mit Winde
    for (const x of [-1, 1]) { a(new THREE.TorusGeometry(.036, .012, 10, 24), M(x * .60, .470, 2.63, 0, Math.PI / 2), 6); stab([x * .40, .56, 2.66], [x * .37, .96, 2.74], .024); } stab([-.37, .96, 2.74], [.37, .96, 2.74], .024); // Abschlepphaken, Bügel
    a(flach(1.74, .12, .16, x => [0, .20 * Math.pow(Math.abs(x) / .87, 2.4)]), M(0, .535, -2.72), 2); a(box(1.46, .14, .46), M(0, .52, -2.36), 2); a(box(.46, .012, .14), M(0, .600, -2.73), 4); // Stoßstange hinten mit Trittblech
    for (const x of [-1, 1]) { stab([x * .97, .44, -.72], [x * .97, .44, .80], .036); for (const z of [-.5, .58]) stab([x * .97, .44, z], [x * .78, .52, z], .020); } // Trittrohre
    for (const x of [-1, 1]) { stab([x * .70, 1.05, -1.06], [x * .62, 1.90, -1.06], .030); stab([x * .64, 1.86, -1.08], [x * .72, 1.10, -1.86], .026); } stab([-.62, 1.90, -1.06], [.62, 1.90, -1.06], .030); // Überrollbügel
    a(box(1.04, .070, .075), M(0, R(.16) + .070, .16), 2); a(box(.98, .046, .010), M(0, R(.16) + .070, .2005), 9); for (const x of [-.46, .46]) a(box(.03, .06, .05), M(x, R(.16) + .02, .15), 2); // Lichtbalken
    a(new THREE.TorusGeometry(.285, .115, 16, 40).rotateX(Math.PI / 2), M(-.22, .875, -1.62), 2); a(new THREE.CylinderGeometry(.19, .19, .10, 28), M(-.22, .885, -1.62), 4); a(new THREE.CylinderGeometry(.05, .05, .13, 16), M(-.22, .90, -1.62), 2); // Ersatzrad
    for (const z of [-1.30, -1.54]) { a(box(.16, .36, .20), M(.56, .94, z), 6); a(box(.10, .03, .05), M(.56, 1.135, z), 2); a(rohr(.022, .05).rotateX(Math.PI / 2), M(.56, 1.14, z + .07), 2); } a(box(.40, .22, .26), M(.48, .87, -2.14), 2); // Kanister und Kiste
    for (let x = -.66; x <= .67; x += .12) a(box(.035, .012, 1.38), M(x, .760, -1.69), 2); // Rippen im Boden
    for (const x of [-1, 1]) { a(box(.46, .010, .016), M(x * .25 + .03, R(1.06) - .004, 1.075, .6, 0, -.07 * x), 2); a(new THREE.TorusGeometry(.046, .009, 8, 24), M(x * .58, .415, -2.66), 4); a(rohr(.044, .36), M(x * .58, .415, -2.48), 4); a(new THREE.CircleGeometry(.044, 20), M(x * .58, .415, -2.60, 0, Math.PI), 2); a(box(.24, .26, .012), M(x * .84, .36, -2.06, .06), 2); } // Scheibenwischer, Auspuff, Schmutzfänger
  }
  if (kind === 'POLICE') { a(box(1.12, .035, .26), M(0, 1.475, -.3), 2); a(box(.46, .095, .2), M(.29, 1.53, -.3), 5); a(box(.46, .095, .2), M(-.29, 1.53, -.3), 6); for (const x of [-.27, .27]) a(box(.05, .36, .12), M(x, .47, 2.40), 2); for (const y of [.36, .50, .63]) a(box(.78, .035, .035), M(0, y, 2.45), 2); }
  if (kind === 'KOMBI') for (const x of [-.50, .50]) { a(box(.035, .03, 1.5), M(x, 1.468, -.55), 4); for (const z of [-1.24, -.55, .14]) a(box(.03, .07, .08), M(x, 1.44, z), 2); } // Dachreling
  if (kind === 'KLASSIK') for (const [z, b] of [[2.31, -.26], [-2.31, .16]]) { const g = new THREE.BoxGeometry(1.62, .10, .07, 14), p = g.attributes.position; for (let i = 0; i < p.count; i++) p.setZ(i, p.getZ(i) + b * Math.pow(Math.abs(p.getX(i)) / .8, 2.4)); g.computeVertexNormals(); a(g, M(0, .44, z), 4); } // Stoßstangen aus Chrom
  if (S.f?.lade) { const [h, v] = S.f.lade, l = v - h, m = (h + v) / 2; a(box(1.52, .03, l), M(0, .74, m), 2); for (const x of [-.75, .75]) a(box(.03, .37, l), M(x, .92, m), 2); for (const z of [h, v]) a(box(1.52, .37, .03), M(0, .92, z), 2); if (kind === 'PICKUP') { a(box(1.5, .05, .05), M(0, 1.62, -.80), 2); for (const x of [-.72, .72]) a(box(.05, .54, .05), M(x, 1.36, -.80), 2); } } // Ladefläche und Bügel
  if (S.koffer) { const [w, u, o, h, v] = S.koffer; a(box(2 * w, o - u, v - h), M(0, (u + o) / 2, (h + v) / 2), 8); }
  if (kind === 'TAXI') { a(box(.44, .03, .18), M(0, 1.46, -.2), 2); a(box(.42, .13, .14), M(0, 1.535, -.2), 7); }
  return L.map(e => { const n = e.g.attributes.position.count; return { ...e, g: e.g }; });
}

export const KENN = 'vec4 kenn(vec2 p, vec2 h){ vec2 k = vec2(p.x * -sign(vL.z), p.y) / h; vec4 t = texture2D(tKenn, vec2(k.x * -.5 + .5, 1. - (uKenn + .5 - clamp(k.y, -1., 1.) * .5) / 8.)); return vec4(t.rgb, cov(max((abs(k.x) - 1.) * h.x, (abs(k.y) - 1.) * h.y))); }';
let kennTex = null; // Kennzeichen, acht untereinander. Das oberste gehört dem Spieler
export const EIGEN = 'EH  R 1'; // das erste Schild gehört dem Spieler, schild() schreibt es neu
export function kennzeichen() {
  if (kennTex) return kennTex; const w = 512, h = 112, n = 8, cv = document.createElement('canvas'); cv.width = w; cv.height = h * n; const x = cv.getContext('2d'); x.textAlign = 'center'; x.textBaseline = 'middle';
  (kennTex = new THREE.CanvasTexture(cv)).schild = (t, i) => { const y = i * h; x.fillStyle = '#e9e9e4'; x.fillRect(0, y, w, h); x.strokeStyle = '#15161a'; x.lineWidth = 7; x.strokeRect(5, y + 5, w - 10, h - 10); x.fillStyle = '#23428f'; x.fillRect(9, y + 9, 38, h - 18); x.fillStyle = '#101114'; x.font = 'bold 84px "Barlow Condensed", sans-serif'; x.fillText(t, w / 2 + 20, y + h / 2 + 5, w - 90); kennTex.needsUpdate = true; };
  [EIGEN, 'EH  KL 84', 'EH  TU 310', 'EH  B 772', 'EH  MO 59', 'EH  XA 406', 'EH  P 93', 'EH  WE 28'].forEach(kennTex.schild); kennTex.colorSpace = THREE.SRGBColorSpace; kennTex.anisotropy = 8; return kennTex;
}
// ---- Lackmaterial: ein Shader für alle Karosserien ------------------------------------------------------
const BODY_GLSL = /* glsl */`
float sdBox2(vec2 p, vec2 c, vec2 b, float r){ vec2 q = abs(p - c) - b + r; return length(max(q, 0.)) + min(max(q.x, q.y), 0.) - r; }
float cov(float d){ float w = fwidth(d) + 1e-5; return clamp(.5 - d / w, 0., 1.); }
float wabe(vec2 p, float s){ p /= s; const vec2 r = vec2(1., 1.732); vec2 a = mod(p, r) - r * .5, b = mod(p - r * .5, r) - r * .5, g = dot(a, a) < dot(b, b) ? a : b; g = abs(g); float d = .5 - max(g.x, dot(g, vec2(.5, .866))); return (1. - smoothstep(.07, .07 + fwidth(p.x) * 1.5, d)) * clamp(1.6 - fwidth(p.x) * 2.6, 0., 1.); } // Wabengitter
float line(float d, float t){ return cov(abs(d) - t); }
float sdSeg(vec2 p, vec2 a, vec2 b){ vec2 pa = p - a, ba = b - a; return length(pa - ba * clamp(dot(pa, ba) / dot(ba, ba), 0., 1.)); }
float lerp1(float a, float b, float t){ return mix(a, b, clamp(t, 0., 1.)); }
float sdTri(vec2 p, vec2 a, vec2 b, vec2 c){ vec2 e0=b-a,e1=c-b,e2=a-c,v0=p-a,v1=p-b,v2=p-c; vec2 q0=v0-e0*clamp(dot(v0,e0)/dot(e0,e0),0.,1.),q1=v1-e1*clamp(dot(v1,e1)/dot(e1,e1),0.,1.),q2=v2-e2*clamp(dot(v2,e2)/dot(e2,e2),0.,1.); float s=sign(e0.x*e2.y-e0.y*e2.x); vec2 d=min(min(vec2(dot(q0,q0),s*(v0.x*e0.y-v0.y*e0.x)),vec2(dot(q1,q1),s*(v1.x*e1.y-v1.y*e1.x))),vec2(dot(q2,q2),s*(v2.x*e2.y-v2.y*e2.x))); return -sqrt(d.x)*sign(d.y); }
`;
export function paintMaterial(kind, color, opt = {}) {
  const S = SPECS[kind === 'POLICE' || kind === 'TAXI' ? 'SEDAN' : kind];
  const m = new THREE.MeshPhysicalMaterial({ color, metalness: opt.metal ?? .78, roughness: opt.rough ?? .36, clearcoat: 1, clearcoatRoughness: .035, envMapIntensity: 1.0, side: THREE.DoubleSide });
  const u = m.userData.u = { uBrake: { value: 0 }, uHead: { value: 1 }, uAx: { value: new THREE.Vector4(S.axF, S.rF + .062, S.axR, S.rR + .062) }, uSide: { value: new THREE.Vector4(S.sideR[0], S.sideR[1], S.pB[0], S.pB[1]) }, uRoof: { value: new THREE.Vector4(S.roofZ[0], S.roofZ[1], S.z0, S.z1) }, uCol2: { value: new THREE.Color(opt.color2 ?? color) }, uDamage: { value: 0 }, uSiren: { value: 0 }, uTurbo: { value: 0 }, uMask: { value: opt.own ? 0 : 1 }, uCock: { value: 0 }, tKenn: { value: kennzeichen() }, uKenn: { value: opt.own ? 0 : 1 + Math.floor(Math.random() * 7) } };
  const f = { ly: .665, ty: .80, lo: .30, ky: .56, kv: .50, lx: .66, gy: .40, hy: .86, gs: .47, matt: 0, rund: 0, bus: 0, t: [(S.pB[0] + S.pB[1]) / 2, S.axR + S.rR + .182, S.sideR[1] - .72, S.pB[0] - .62], lade: [9, 9], ...S.f }; // Höhen von Lichtern, Schürze, Schildern, Griffen und Fuge, dazu Türfugen und Griffe längs
  Object.assign(u, { uF1: { value: new THREE.Vector4(f.ly, f.ty, f.lo, f.gs) }, uF2: { value: new THREE.Vector4(f.ky, f.kv, f.lx, f.gy) }, uF3: { value: new THREE.Vector4(f.hy, f.matt, f.rund, f.bus) }, uTuer: { value: new THREE.Vector4(...f.t) }, uLade: { value: new THREE.Vector2(...f.lade) } });
  m.defines = { KIND: { SPORT: 0, VAN: 4, BUS: 4, POLICE: 5, TAXI: 6, FLOH: 7, BULLE: 8, BLITZ: 9, BOCK: 10 }[kind] ?? 1 }; // die übrigen Modelle teilen sich einen Shader
  m.onBeforeCompile = sh => {
    Object.assign(sh.uniforms, u);
    sh.vertexShader = sh.vertexShader.replace('#include <common>', '#include <common>\nattribute float part; varying vec3 vL; varying vec2 vU; varying float vPart; varying vec3 vNL; uniform float uDamage;').replace('#include <begin_vertex>', '#include <begin_vertex>\n{ float k = uDamage * uDamage * (.012 + .055 * smoothstep(.9, 2.2, abs(position.z))); vec3 q = position * vec3(4.1, 5.3, 3.7); transformed += k * vec3(sin(q.z + q.y * 1.3), sin(q.x * 1.2 + q.z * 1.7) - .5, sin(q.x + q.y * 1.9) - .6 * sign(position.z)); }\nvL = position; vU = uv; vPart = part; vNL = normal;');
    sh.fragmentShader = sh.fragmentShader.replace('#include <common>', '#include <common>\nvarying vec3 vL; varying vec2 vU; varying float vPart; varying vec3 vNL; uniform sampler2D tNoise; uniform float uBrake,uHead,uDamage,uSiren,uMask,uCock,uTurbo; uniform vec4 uAx,uSide,uRoof,uF1,uF2,uF3,uTuer; uniform vec2 uLade; uniform vec3 uCol2; uniform sampler2D tKenn; uniform float uKenn;\nfloat gTief; vec3 gEmit; float gRough, gMetal, gClear;\n' + BODY_GLSL + KENN)
      .replace('#include <color_fragment>', /* glsl */`#include <color_fragment>
      if (uCock > .5 && vL.z < (KIND == 7 ? 1.1 : KIND == 9 ? 1.45 : KIND == 10 ? 1.25 : 1.0) && (vL.z < (KIND == 9 ? 1.35 : .86) && abs(vL.x) < (KIND == 9 && vPart < .5 ? .93 - .10 * smoothstep(.95, 1.35, vL.z) : .80 - .12 * smoothstep(.55, .80, vL.z)) || (vPart > .5 && vPart < 1.5) || (KIND == 10 && vPart > 1.5 && vL.y > 1.15))) discard; // Cockpit: nur Haube, Flanken und Spiegel bleiben
      gEmit = vec3(0.); gTief = 0.; gRough = roughness; gMetal = metalness; gClear = 1.;
      { vec3 p = vL; float ax = abs(p.x); vec3 col = diffuseColor.rgb; float black = 0., gloss = 0., lamp = 0., gitter = 0.; int part = int(vPart + .5);
      float zr = uRoof.z, zf = uRoof.w;
      if (part == 0) {
        // Radausschnitte
        float a1 = length(p.zy - vec2(uAx.x, uAx.y - .062)) - uAx.y, a2 = length(p.zy - vec2(uAx.z, uAx.w - .062)) - uAx.w, arch = min(a1, a2);
        if (arch < 0. && ax > (KIND == 0 ? .69 : .5)) discard; float lipA = cov(abs(arch - .012) - .010); col *= 1. - .25 * lipA;
        float side = smoothstep(.45, .7, abs(vNL.x));
        #if KIND == 0
          black = max(black, cov(p.y - .235 - .05 * smoothstep(1.4, 2.2, p.z)));                                       // Schweller
          // Lufteinlass hinter der Tür
          float it = sdTri(p.zy, vec2(-.38, .36), vec2(-.92, .70), vec2(-.86, .34)); black = max(black, cov(it) * side);
          // Fugen
          float dl = min(sdSeg(p.zy, vec2(.78, .27), vec2(.84, .60)), min(sdSeg(p.zy, vec2(.84, .60), vec2(.62, .74)), min(sdSeg(p.zy, vec2(-.32, .27), vec2(-.42, .50)), sdSeg(p.zy, vec2(-.42, .50), vec2(-.36, .80)))));
          float oben = smoothstep(.45, .7, vNL.y);
          dl = min(dl, min(sdSeg(p.zy, vec2(-1.72, .56), vec2(-2.02, .585)), sdSeg(p.zy, vec2(1.70, .43), vec2(1.98, .40))));            // Stoßfänger
          if (p.x > 0.) dl = min(dl, abs(length(p.zy - vec2(-1.02, .795)) - .062));                                                   // Tankdeckel
          float gf = sdBox2(p.zy, vec2(-.22, .665), vec2(.075, .013), .012); black = max(black, cov(gf) * side);                       // Griffmulde
          float dk = max(abs(ax - lerp1(.60, .66, (p.z + 2.2) / 1.0)), max(p.z + 1.20, -2.16 - p.z)); dk = min(dk, max(abs(p.z + 2.14), ax - .60)); // Motorhaube
          gTief = max(smoothstep(.013, .0, dl), smoothstep(.016, -.004, gf)) * side;
          col *= 1. - .85 * max(cov(dl - .0035) * side, cov(dk - .0035) * oben);
          float hl = abs(ax - mix(.50, .66, smoothstep(2., .9, p.z))); if (p.z > .95 && p.z < 1.98 && vNL.y > .4) { col *= 1. - .8 * cov(hl - .0035); gTief = max(gTief, smoothstep(.013, .0, hl)); }
          // Hauben-Auslässe
          float hv = sdBox2(vec2(ax - (p.z - 1.45) * -.25, p.z), vec2(.30, 1.45), vec2(.085, .16), .03); if (vNL.y > .4) black = max(black, cov(hv));
          float fr = smoothstep(1.55, 1.8, p.z), rr = smoothstep(-1.75, -1.95, p.z);
          // Front: Einlässe und schmale Scheinwerfer
          float gr = sdBox2(vec2(ax, p.y), vec2(0., .245), vec2(.40, .055), .03), gs = sdTri(vec2(ax, p.y), vec2(.50, .18), vec2(.80, .20), vec2(.80, .37)) - .012;
          black = max(black, fr * cov(min(gr, gs))); gitter = max(gitter, fr * cov(min(gr, gs) + .012) * wabe(vec2(p.x, p.y), .034));
          float hp = p.y - (.475 + (ax - .5) * .30 ); float hb = max(abs(hp) - .034, max(.46 - ax, ax - .90)); black = max(black, fr * cov(hb - .012) * .98); gloss = max(gloss, fr * cov(hb - .012));
          float drl = max(abs(hp + .016) - .0075, max(.48 - ax, ax - .885)); lamp = fr * cov(drl); gEmit += vec3(1., .97, .92) * lamp * 7. * uHead;
          float lens = length(vec2(fract((ax - .52) / .095) - .5, (hp - .012) / .095)) - .15; if (ax > .52 && ax < .80) gEmit += vec3(1., .96, .9) * fr * cov(lens) * 5. * uHead;
          // Heck: durchgehendes Leuchtband, schwarze Blende, Lamellen
          float bp = sdBox2(vec2(ax, p.y), vec2(0., .595), vec2(.80, .125), .05); black = max(black, rr * cov(bp)); gTief = max(gTief, rr * smoothstep(.012, .0, abs(bp))); gitter = max(gitter, rr * cov(sdBox2(vec2(ax, p.y), vec2(0., .545), vec2(.77, .062), .03)) * wabe(vec2(p.x, p.y), .036));
          float lb = max(abs(p.y - .675 - .02 * smoothstep(.5, .85, ax)) - .013, ax - .83), lb2 = max(abs(ax - .70) - .13, abs(p.y - .625) - .011);
          float hk = step(p.z, -1.9), tl = hk * max(cov(lb), cov(lb2)), glas = hk * cov(min(lb, lb2) - .020); black = max(black, glas); gloss = max(gloss, glas); gitter *= 1. - glas;
          float kern = exp(-pow((p.y - .675 - .02 * smoothstep(.5, .85, ax)) / .0085, 2.)), led = .72 + .28 * smoothstep(.12, .3, abs(fract(ax / .034) - .5)) * clamp(1.5 - fwidth(ax) / .010, 0., 1.);
          gEmit += vec3(1., .022, .010) * (cov(lb) * hk * (.42 + 1.5 * kern * led + 8.5 * uBrake) + cov(lb2) * hk * (.75 * led + 8. * uBrake) + glas * (.03 + .35 * uBrake));
          { float rs = sdBox2(vec2(ax, p.y), vec2(.70, .455), vec2(.085, .013), .006); float rm = hk * cov(rs); col = mix(col, vec3(.42, .015, .01), rm); black *= 1. - rm; gloss = max(gloss, rm); } // Rückstrahler
          vec4 kz = kenn(vec2(p.x, p.y - .553), vec2(.205, .044)); float km = hk * kz.a; black = max(black, hk * cov(sdBox2(vec2(ax, p.y), vec2(0., .553), vec2(.216, .054), .008))); black = max(black, rr * cov(p.y - .40));
          float sl = step(.5, fract(p.z * 13.)); if (p.z < -1.2 && p.z > -1.75 && vNL.y > .5 && ax < .42) { black = 1.; } if (km > 0.) { col = mix(col, kz.rgb * .85, km); black *= 1. - km; gitter *= 1. - km; gEmit += kz.rgb * km * .05 * uHead; }
          // Zierstreifen
          float st = min(abs(ax - .16) - .075, 1.); if (vNL.y > .25 || rr + fr > .5) col = mix(col, uCol2, cov(st) * step(.38, p.y) * step(-1.2, p.z));
        #elif KIND == 7
          float fr = smoothstep(zf - .50, zf - .28, p.z), rr = smoothstep(zr + .34, zr + .16, p.z), oben = smoothstep(.45, .7, vNL.y), ende = smoothstep(.55, .25, min(p.z - zr, zf - p.z));
          black = max(black, max(cov(p.y - .285 - .10 * ende), cov(arch - .050) * side));                                     // Schürze und Radläufe
          // Streifen über Haube und Heck, Startnummer auf der Tür
          float st = abs(ax - .175) - .075; if (vNL.y > .25 || rr + fr > .5) col = mix(col, uCol2, cov(st) * step(.42, p.y));
          { vec2 q = vec2(-sign(p.x) * (p.z - .22), p.y - .625); float kr = length(q); col = mix(col, uCol2, cov(kr - .150) * side); col = mix(col, vec3(dot(uCol2, vec3(.33)) > .08 ? .015 : .8), side * max(cov(abs(kr - .135) - .004), cov(min(sdSeg(q, vec2(-.052, .078), vec2(.052, .078)), sdSeg(q, vec2(.052, .078), vec2(-.018, -.085))) - .016))); }
          { float zl = cov(abs(p.y - .375) - .012) * step(-.74, p.z) * step(p.z, .76) * side; col = mix(col, uCol2, zl); }
          // Fugen: Tür, Stoßfänger, Tankdeckel, Haube, Heckklappe
          float dl = min(min(sdSeg(p.zy, vec2(.79, .34), vec2(.80, .93)), sdSeg(p.zy, vec2(-.57, .34), vec2(.79, .34))), min(sdSeg(p.zy, vec2(-.57, .34), vec2(-.60, .55)), sdSeg(p.zy, vec2(-.60, .55), vec2(-.47, .93))));
          dl = min(dl, min(sdSeg(p.zy, vec2(1.45, .545), vec2(1.95, .545)), sdSeg(p.zy, vec2(-1.95, .545), vec2(-1.43, .545)))); if (p.x < 0.) dl = min(dl, abs(length(p.zy - vec2(-1.02, .815)) - .055));
          float gf = sdBox2(p.zy, vec2(-.28, .812), vec2(.095, .024), .022); black = max(black, cov(gf) * side);
          float hb = min(max(abs(ax - .565), max(.92 - p.z, p.z - 1.50)), max(abs(p.z - 1.50 - .05 * smoothstep(.55, .0, ax)), ax - .565)), hk = min(max(abs(ax - .535), .545 - p.y), max(abs(p.y - .545), ax - .535)), hv = sdBox2(vec2(ax - (p.z - 1.2) * -.12, p.z), vec2(.385, 1.20), vec2(.040, .12), .03);
          if (vNL.y > .4) black = max(black, cov(hv)); gitter = max(gitter, step(.4, vNL.y) * cov(hv + .008) * step(.45, fract(p.z * 26.)));
          gTief = max(max(smoothstep(.013, .0, dl), smoothstep(.018, -.004, gf)) * side, max(smoothstep(.013, .0, hb) * oben, smoothstep(.013, .0, hk) * rr)); col *= 1. - .82 * max(cov(dl - .0035) * side, max(cov(hb - .0035) * oben, cov(hk - .0035) * rr)); { float sf = max(abs(p.y - .545), ax - .47); col *= 1. - .8 * fr * cov(sf - .0035); gTief = max(gTief, fr * smoothstep(.013, .0, sf)); }
          // Front: runde Augen im Chromring, breiter Grill, Lufteinlass
          float hr = length(vec2(ax - .520, p.y - .685)), wi = atan(p.y - .685, ax - .520), lin = fr * cov(hr - .112), ch = fr * cov(abs(hr - .117) - .010);
          float gr = sdBox2(vec2(ax, p.y), vec2(0., .640), vec2(.345, .062), .045), g2 = sdBox2(vec2(ax, p.y), vec2(0., .315), vec2(.47, .060), .04), ne = length(vec2(ax - .575, p.y - .345)) - .045;
          black = max(black, fr * cov(min(gr, min(g2, ne)))); gitter = max(gitter, fr * cov(min(gr, g2) + .008) * wabe(p.xy, .030)); float cg = fr * cov(abs(gr - .004) - .0065) * (1. - lin);
          black = max(black, lin); gloss = max(gloss, max(lin, fr * cov(ne))); { float fa = .5 + .5 * sin(wi * 22.) * sin(hr * 260.); col = mix(col, vec3(.10 + .22 * fa), lin); black *= 1. - .55 * lin * smoothstep(.040, .060, hr); }
          gEmit += vec3(1., .97, .92) * uHead * fr * (cov(abs(hr - .094) - .0070) * 6. + cov(hr - .040) * 7. + cov(ne + .022) * 2.5); gEmit += vec3(1., .42, .04) * uHead * .5 * cov(sdBox2(p.zy, vec2(1.00, .795), vec2(.040, .010), .008)) * side;
          // Heck: aufrechte Leuchten mit Lichtring, Kennzeichen, Diffusor
          float tb = sdBox2(vec2(ax, p.y), vec2(.635, .745), vec2(.062, .135), .050), tl = rr * cov(tb), mu = .75 + .25 * smoothstep(.1, .3, abs(fract(p.y / .026) - .5)) * clamp(1.5 - fwidth(p.y) / .008, 0., 1.), rf = cov(abs(p.y - .665) - .022) * cov(tb + .024);
          black = max(black, rr * cov(tb - .006)) * (1. - tl); ch = max(ch, rr * cov(abs(tb - .010) - .0055)); gloss = max(gloss, tl); col = mix(col, mix(vec3(.22, .008, .008), vec3(.5), rf), tl);
          gEmit += vec3(1., .03, .015) * tl * (1. - rf) * (.14 * mu + 1.7 * cov(abs(tb + .018) - .0065) + 5. * uBrake * mu);
          float rs = rr * cov(sdBox2(vec2(ax, p.y), vec2(.56, .435), vec2(.075, .013), .006)), di = rr * step(p.y, .375) * step(ax, .50); gitter = max(gitter, di * step(.72, fract(ax * 11. + .5)) * .9); col = mix(col, vec3(.42, .015, .01), rs); black *= 1. - rs;
          float ky = p.z > 0. ? .475 : .640, plr = fr + rr, pl = sdBox2(vec2(ax, p.y), vec2(0., ky), vec2(.225, .050), .008), plm = plr * cov(pl); vec4 kz = kenn(vec2(p.x, p.y - ky), vec2(.225, .050)); black = max(black, plr * cov(pl - .010)) * (1. - plm); gitter *= 1. - plr * cov(pl - .010); gTief *= 1. - plm; col = mix(col, kz.rgb * .85, plm); gEmit += kz.rgb * plm * .05 * uHead;
          ch = max(ch, cg) * (1. - plm); col = mix(col, vec3(.66), ch); black *= 1. - ch; gitter *= 1. - ch; gRough = mix(gRough, .12, ch); gMetal = mix(gMetal, 1., ch); // Chrom
        #elif KIND == 8
          float fr = smoothstep(zf - .50, zf - .28, p.z), rr = smoothstep(zr + .34, zr + .16, p.z), oben = smoothstep(.45, .7, vNL.y);
          black = max(black, cov(p.y - .265 - .06 * smoothstep(.55, .25, zf - p.z) - .135 * smoothstep(.50, .20, p.z - zr)));             // Schweller, hinten hochgezogen
          col = mix(col, uCol2, cov(abs(ax - .175) - .075) * step(.42, p.y) * (vNL.y > .25 || rr + fr > .5 ? 1. : 0.)); // Streifen, ab Werk in Wagenfarbe
          // Mattschwarze Haube mit Randstreifen, Band an der Schulter wird zur Hüfte hin breiter, Schriftzug V8
          { float hw = mix(.30, .42, smoothstep(2.3, 1.0, p.z)), hs = min(ax - hw, abs(ax - hw - .045) - .010), sb = max(abs(p.y - .735 - .075 * smoothstep(-.2, -1.4, p.z)) - mix(.014, .060, smoothstep(.3, -1.3, p.z)), max(p.z - 1.02, -1.98 - p.z)); black = max(black, max(cov(hs) * step(.84, p.z) * step(.69, p.y) * oben, cov(sb) * side));
            vec2 q = vec2(-sign(p.x) * (p.z - .84), p.y - .585); float v8 = min(min(sdSeg(q, vec2(-.085, .040), vec2(-.050, -.040)), sdSeg(q, vec2(-.015, .040), vec2(-.050, -.040))), min(abs(length(q - vec2(.045, .022)) - .020), abs(length(q - vec2(.045, -.020)) - .023))) - .0065; float vm = cov(v8) * side; col = mix(col, vec3(.66), vm); gMetal = mix(gMetal, 1., vm); gRough = mix(gRough, .14, vm); }
          // Fugen: Tür, Stoßfänger, Tankdeckel, Haube, Heckklappe
          float dl = min(min(sdSeg(p.zy, vec2(.62, .33), vec2(.66, .87)), sdSeg(p.zy, vec2(-.62, .33), vec2(.62, .33))), min(sdSeg(p.zy, vec2(-.62, .33), vec2(-.69, .58)), sdSeg(p.zy, vec2(-.69, .58), vec2(-.60, .90))));
          dl = min(dl, min(sdSeg(p.zy, vec2(1.86, .505), vec2(2.6, .505)), sdSeg(p.zy, vec2(-2.6, .60), vec2(-1.78, .60)))); if (p.x < 0.) dl = min(dl, abs(length(p.zy - vec2(-1.72, .80)) - .055));
          float gf = sdBox2(p.zy, vec2(-.42, .772), vec2(.095, .024), .022); black = max(black, cov(gf) * side);
          float hb = min(max(abs(ax - .64), max(.90 - p.z, p.z - 2.12)), max(abs(p.z - 2.12 - .05 * smoothstep(.6, .0, ax)), ax - .64)), hk = max(abs(ax - .66), max(p.z + 1.98, -2.30 - p.z));
          gTief = max(max(smoothstep(.013, .0, dl), smoothstep(.018, -.004, gf)) * side, smoothstep(.013, .0, min(hb, hk)) * oben); col *= 1. - .82 * max(cov(dl - .0035) * side, cov(min(hb, hk) - .0035) * oben);
          // Kiemen hinter dem Vorderrad
          { float ki = max(abs(abs(p.z - .925 - (p.y - .44) * .25) - .024) - .010, abs(p.y - .44) - .065); black = max(black, cov(ki) * side); gTief = max(gTief, smoothstep(.006, -.004, ki) * side); }
          // Front: durchgehender Grill mit vier runden Scheinwerfern, darunter der Lufteinlass
          float gr = sdBox2(vec2(ax, p.y), vec2(0., .600), vec2(.735, .078), .045), g2 = sdBox2(vec2(ax, p.y), vec2(0., .300), vec2(.50, .045), .03), hr = length(vec2(abs(ax - .565) - .082, p.y - .600)), wi = atan(p.y - .600, abs(ax - .565) - .082), lin = fr * cov(hr - .064);
          black = max(black, fr * cov(min(gr, g2))); gitter = max(gitter, fr * cov(min(gr, g2) + .010) * step(.40, fract(p.y * 42.)) * clamp(1.5 - fwidth(p.y) * 70., 0., 1.)) * (1. - lin); float ch = fr * max(cov(abs(hr - .068) - .0065), cov(abs(gr - .003) - .0060));
          gloss = max(gloss, lin); { float fa = .5 + .5 * sin(wi * 18.) * sin(hr * 300.); col = mix(col, vec3(.10 + .22 * fa), lin); black *= 1. - .55 * lin * smoothstep(.024, .040, hr); }
          gEmit += vec3(1., .96, .88) * uHead * fr * (cov(abs(hr - .054) - .0045) * 4.5 + cov(hr - .026) * 7.); gEmit += vec3(1., .42, .04) * uHead * .5 * cov(sdBox2(p.zy, vec2(2.06, .610), vec2(.050, .013), .008)) * side;
          // Heck: schwarze Blende mit vier eckigen Leuchten, Kennzeichen darunter
          float bp = sdBox2(vec2(ax, p.y), vec2(0., .740), vec2(.745, .078), .035), tb = sdBox2(vec2(abs(ax - .500) - .115, p.y), vec2(0., .740), vec2(.078, .034), .022), tl = rr * cov(tb), mu = .75 + .25 * smoothstep(.1, .3, abs(fract(ax / .026) - .5)) * clamp(1.5 - fwidth(ax) / .008, 0., 1.), rf = cov(abs(ax - .300) - .015) * cov(tb + .02);
          black = max(black, rr * cov(bp)); gitter = max(gitter, rr * cov(bp + .012) * (1. - cov(tb - .016)) * wabe(p.xy, .030) * .8); ch = max(ch, rr * cov(abs(tb - .008) - .0050)); gloss = max(gloss, tl); gTief = max(gTief, (fr + rr) * smoothstep(.012, .0, abs(p.z > 0. ? gr : bp)));
          col = mix(col, mix(vec3(.22, .008, .008), vec3(.5), rf), tl); black *= 1. - tl; gEmit += vec3(1., .03, .015) * tl * (1. - rf) * (.14 * mu + 1.7 * cov(abs(tb + .016) - .0060) + 5. * uBrake * mu);
          float rs = rr * cov(sdBox2(vec2(ax, p.y), vec2(.60, .440), vec2(.080, .012), .006)); col = mix(col, vec3(.42, .015, .01), rs); black *= 1. - rs;
          float ky = p.z > 0. ? .430 : .505, plr = fr + rr, pl = sdBox2(vec2(ax, p.y), vec2(0., ky), vec2(.225, .050), .008), plm = plr * cov(pl); vec4 kz = kenn(vec2(p.x, p.y - ky), vec2(.225, .050)); black = max(black, plr * cov(pl - .010)) * (1. - plm); gitter *= 1. - plr * cov(pl - .010); gTief *= 1. - plm; col = mix(col, kz.rgb * .85, plm); gEmit += kz.rgb * plm * .05 * uHead;
          ch *= 1. - plm; col = mix(col, vec3(.66), ch); black *= 1. - ch; gitter *= 1. - ch; gRough = mix(gRough, .12, ch); gMetal = mix(gMetal, 1., ch); // Chrom
        #elif KIND == 9
          float fr = smoothstep(zf - .50, zf - .28, p.z), rr = smoothstep(zr + .34, zr + .16, p.z), oben = smoothstep(.45, .7, vNL.y);
          black = max(black, cov(p.y - .245 - .03 * smoothstep(.55, .25, zf - p.z) - .135 * smoothstep(.50, .20, p.z - zr)));             // Schweller, hinten hochgezogen
          { float zl = cov(max(abs(p.y - .268) - .006, abs(p.z - .02) - .94)) * side; col = mix(col, uCol2, zl); gEmit += uCol2 * zl * (.6 * uHead + 9. * uTurbo); } // Lichtlinie darüber, bei Turbo hell
          // Fugen: vier Türen, Stoßfänger, Haube, Heckklappe, bündige Griffe
          float dl = min(min(sdSeg(p.zy, vec2(.86, .32), vec2(.90, .84)), sdSeg(p.zy, vec2(-.94, .32), vec2(.86, .32))), min(min(sdSeg(p.zy, vec2(-.28, .32), vec2(-.305, .89)), sdSeg(p.zy, vec2(-.94, .32), vec2(-.975, .50))), min(sdSeg(p.zy, vec2(-.975, .50), vec2(-1.11, .67)), sdSeg(p.zy, vec2(-1.11, .67), vec2(-1.06, .93)))));
          dl = min(dl, min(sdSeg(p.zy, vec2(1.91, .475), vec2(2.6, .475)), sdSeg(p.zy, vec2(-2.6, .55), vec2(-1.87, .55))));
          float gf = min(sdBox2(p.zy, vec2(-.14, .765), vec2(.095, .015), .014), sdBox2(p.zy, vec2(-.88, .790), vec2(.095, .015), .014)); col *= 1. - .25 * cov(gf) * side; dl = min(dl, abs(gf));
          float hb = min(max(abs(ax - .67), max(.95 - p.z, p.z - 2.06)), max(abs(p.z - 2.06 - .06 * smoothstep(.6, .0, ax)), ax - .67)), hk = min(max(abs(ax - .60), .665 - p.y), max(abs(p.y - .665), ax - .60));
          gTief = max(smoothstep(.013, .0, dl) * side, max(smoothstep(.013, .0, hb) * oben, smoothstep(.013, .0, hk) * rr)); col *= 1. - .82 * max(cov(dl - .0030) * side, max(cov(hb - .0035) * oben, cov(hk - .0035) * rr));
          // Ladebuchse: ihr Ring leuchtet auf, wenn das Bremsen den Akku lädt
          if (p.x < 0.) { float lk = length(p.zy - vec2(-1.66, .800)), ri = cov(abs(lk - .044) - .0055) * side; black = max(black, cov(lk - .060) * side); gloss = max(gloss, cov(lk - .060) * side); gEmit += vec3(.05, 1., .72) * ri * (.5 + 5. * uBrake); }
          // Front ohne Grill: Lichtband über die ganze Breite, darunter Scheinwerfer in dunklen Mulden und ein flacher Lufteinlass
          float lb = max(abs(p.y - .588 - .030 * smoothstep(.45, .85, ax)) - .0070, ax - .84), pod = sdBox2(vec2(ax, p.y - (ax - .62) * .10), vec2(.615, .500), vec2(.125, .034), .030), g2 = sdBox2(vec2(ax, p.y), vec2(0., .265), vec2(.52, .034), .03), ec = sdTri(vec2(ax, p.y), vec2(.60, .225), vec2(.76, .235), vec2(.75, .385)) - .010;
          black = max(black, fr * max(cov(min(pod, min(g2, ec))), cov(lb - .010))); gloss = max(gloss, fr * max(cov(pod), cov(lb - .010))); gitter = max(gitter, fr * cov(min(g2, ec) + .008) * step(.42, fract(ax * 30.)) * clamp(1.5 - fwidth(ax) * 50., 0., 1.));
          { float q = (ax - .505) / .074, li = length(vec2((fract(q) - .5) * .074, p.y - (ax - .62) * .10 - .500)), da = step(0., q) * step(q, 3.); gEmit += vec3(.92, .97, 1.) * uHead * fr * (cov(lb) * 5. + da * (cov(li - .0185) * 6. + cov(abs(li - .026) - .0020) * .8)); gEmit += vec3(1., .42, .04) * uHead * .5 * cov(sdBox2(p.zy, vec2(1.99, .590), vec2(.060, .006), .005)) * side; }
          // Heck: Leuchtband aus schrägen Strichen, Kennzeichen darunter, Diffusor
          float bp = sdBox2(vec2(ax, p.y), vec2(0., .785), vec2(.80, .046), .030), tb = max(abs(p.y - .785) - .024, ax - .775), tl = rr * cov(tb), lin = rr * cov(max(abs(p.y - .785) - .0055, ax - .775)), mu = smoothstep(.16, .26, abs(fract((ax + (p.y - .785) * .6) / .040) - .5)), rf = cov(abs(ax - .30) - .035) * cov(tb + .004);
          mu = mix(.62, mu, clamp(1.6 - fwidth(ax) / .010, 0., 1.)); black = max(black, rr * cov(bp)) * (1. - tl); gloss = max(gloss, rr * cov(bp)); gTief = max(gTief, rr * smoothstep(.012, .0, abs(bp))); col = mix(col, vec3(.20, .008, .008), tl); gEmit += vec3(1., .03, .015) * (tl * mu * (.35 + 5.5 * uBrake) + lin * 2.2);
          { float st = max(abs(p.y - .345) - .010, ax - .56), sm = rr * cov(st); black = max(black, sm); gloss = max(gloss, sm); gEmit += uCol2 * sm * (.25 * uHead + 11. * uTurbo); } // Lichtstreifen in der Schürze
          float rs = rr * cov(sdBox2(vec2(ax, p.y), vec2(.62, .425), vec2(.085, .010), .006)); col = mix(col, vec3(.42, .015, .01), rs); black *= 1. - rs;
          float ky = p.z > 0. ? .385 : .545, plr = fr + rr, pl = sdBox2(vec2(ax, p.y), vec2(0., ky), vec2(.225, .050), .008), plm = plr * cov(pl); vec4 kz = kenn(vec2(p.x, p.y - ky), vec2(.225, .050)); black = max(black, plr * cov(pl - .010)) * (1. - plm); gitter *= 1. - plr * cov(pl - .010); gTief *= 1. - plm; col = mix(col, kz.rgb * .85, plm); gEmit += kz.rgb * plm * .05 * uHead;
        #elif KIND == 10
          if (p.z > uLade.x && p.z < uLade.y && ax < .75 && vNL.y > .3 && p.y > .8) discard; // offene Ladefläche
          float fr = smoothstep(zf - .50, zf - .28, p.z), rr = smoothstep(zr + .34, zr + .16, p.z), oben = smoothstep(.45, .7, vNL.y);
          black = max(black, cov(p.y - .545 - .035 * smoothstep(.55, .25, min(zf - p.z, p.z - zr))));             // Schweller
          // Zweifarbig: helles Band zwischen zwei Sicken, vorn läuft es in den Kühlergrill
          { float ba = abs(p.y - .815) - .115; col = mix(col, uCol2, cov(ba) * side * (1. - rr)); float si = abs(ba) - .0045; gTief = max(gTief, smoothstep(.012, .0, abs(ba)) * side); col *= 1. - .35 * cov(si) * side; }
          // Fugen: Tür, Trennung zur Ladefläche, Haube, Heckklappe, Tankdeckel
          float dl = min(min(sdSeg(p.zy, vec2(.90, .60), vec2(.96, 1.10)), sdSeg(p.zy, vec2(-.68, .60), vec2(.90, .60))), min(sdSeg(p.zy, vec2(-.68, .60), vec2(-.72, 1.12)), sdSeg(p.zy, vec2(-.93, .50), vec2(-.93, 1.2)))); if (p.x < 0.) dl = min(dl, abs(sdBox2(p.zy, vec2(-1.09, .99), vec2(.065, .050), .02)));
          float gf = sdBox2(p.zy, vec2(-.52, 1.005), vec2(.095, .030), .020), gb = sdBox2(p.zy, vec2(-.52, 1.010), vec2(.080, .011), .010); black = max(black, cov(gf) * side * (1. - cov(gb)));
          float hb = min(max(abs(ax - .70), max(1.16 - p.z, p.z - 2.22)), max(abs(p.z - 2.22 - .04 * smoothstep(.6, .0, ax)), ax - .70)), hk = abs(sdBox2(vec2(ax, p.y), vec2(0., .875), vec2(.680, .215), .03)), hm = abs(sdBox2(vec2(ax, p.y), vec2(0., .880), vec2(.56, .115), .03)), hs = abs(abs(ax - .30) - .11) - .004;
          gTief = max(max(gTief, max(smoothstep(.013, .0, dl), smoothstep(.018, -.004, gf)) * side), max(smoothstep(.013, .0, hb) * oben, rr * max(smoothstep(.014, .0, hk), .6 * smoothstep(.020, .0, hm)))); col *= 1. - .82 * max(cov(dl - .0035) * side, max(cov(hb - .0035) * oben, rr * cov(hk - .004)));
          { float hu = sdBox2(vec2(ax, p.z), vec2(.34, 1.42), vec2(.10, .035), .02); if (vNL.y > .5) { black = max(black, cov(hu)); gitter = max(gitter, cov(hu + .008) * step(.5, fract(ax * 40.))); } } // Schlitze in der Haube
          // Front: schwarzer Grill über die ganze Breite, eckige Scheinwerfer mit Lichtrahmen, helle Spange
          float gr = sdBox2(vec2(ax, p.y), vec2(0., .855), vec2(.775, .105), .035), hl = sdBox2(vec2(ax, p.y), vec2(.625, .855), vec2(.105, .072), .022), lin = fr * cov(hl), ch = fr * max(cov(abs(gr - .004) - .0085), cov(max(abs(abs(p.y - .855) - .034) - .0065, ax - .500)));
          black = max(black, fr * cov(gr)); gitter = max(gitter, fr * cov(gr + .012) * step(.36, fract(ax * 23.)) * clamp(1.5 - fwidth(ax) * 40., 0., 1.)) * (1. - lin); gloss = max(gloss, lin); { float fa = .5 + .5 * sin(ax * 170.) * sin(p.y * 190.); col = mix(col, vec3(.09 + .20 * fa), lin); black *= 1. - .5 * lin * smoothstep(-.030, -.045, hl); }
          gEmit += vec3(1., .96, .88) * uHead * fr * (cov(abs(hl + .012) - .0055) * 5. + cov(max(abs(abs(ax - .625) - .038) - .022, abs(p.y - .855) - .020)) * 6.5); gEmit += vec3(1., .42, .04) * uHead * .5 * cov(sdBox2(p.zy, vec2(2.13, .915), vec2(.045, .016), .010)) * side;
          // Heck: hohe Leuchten an den Ecken, Kennzeichen in der Klappe
          float tb = sdBox2(vec2(ax, p.y), vec2(.785, .905), vec2(.058, .155), .020), tl = rr * cov(tb), mu = .75 + .25 * smoothstep(.1, .3, abs(fract(p.y / .028) - .5)) * clamp(1.5 - fwidth(p.y) / .008, 0., 1.), rf = cov(abs(p.y - .825) - .024) * cov(tb + .016);
          black = max(black, rr * cov(tb - .012)) * (1. - tl); gloss = max(gloss, tl); col = mix(col, mix(vec3(.22, .008, .008), vec3(.5), rf), tl); gEmit += vec3(1., .03, .015) * tl * (1. - rf) * (.14 * mu + 1.7 * cov(abs(tb + .014) - .0060) + 5. * uBrake * mu);
          { float hg = sdBox2(vec2(ax, p.y), vec2(0., 1.035), vec2(.10, .022), .012); black = max(black, rr * cov(hg)); } // Griff der Klappe
          float ky = p.z > 0. ? .655 : .880, plr = fr + rr, pl = sdBox2(vec2(ax, p.y), vec2(0., ky), vec2(.225, .050), .008), plm = plr * cov(pl); vec4 kz = kenn(vec2(p.x, p.y - ky), vec2(.225, .050)); black = max(black, plr * cov(pl - .010)) * (1. - plm); gitter *= 1. - plr * cov(pl - .010); gTief *= 1. - plm; col = mix(col, kz.rgb * .85, plm); gEmit += kz.rgb * plm * .05 * uHead;
          ch *= (1. - plm) * (1. - lin); col = mix(col, uCol2, ch); black *= 1. - ch; gitter *= 1. - ch;
        #else
          if (p.z > uLade.x && p.z < uLade.y && ax < .75 && vNL.y > .3 && p.y > .8) discard; // offene Ladefläche
          float lo = uF1.z;
          black = max(black, cov(p.y - lo - .11 * smoothstep(.55, .25, min(p.z - zr, zf - p.z)))); // Schürze vorn und hinten höher
          black = max(black, uF3.y * cov(arch - .055) * side);
          float d1 = abs(p.z - (uSide.y + .03)), d2 = abs(p.z - uTuer.x), d3 = abs(p.z - uTuer.y);
          float dd = min(d1, min(d2, d3)); { float hz = smoothstep(zr + .45, zr + .2, p.z), kl = KIND == 4 ? ax : max(abs(ax - .47), uF1.w - p.y), sf = abs(p.y - uF1.w); float hq = min(kl, sf); gTief = max(gTief, hz * smoothstep(.013, .0, hq)); col *= 1. - .75 * hz * cov(hq - .0035); } gTief += smoothstep(.013, .0, dd) * side * step(lo + .03, p.y); if (p.y > lo + .03) col *= 1. - .8 * cov(dd - .004) * side;
          float hd = min(sdBox2(p.zy, vec2(uTuer.z, uF3.x), vec2(.09, .012), .01), sdBox2(p.zy, vec2(uTuer.w, uF3.x + .01), vec2(.09, .012), .01)); black = max(black, cov(hd) * side);
          float fr = smoothstep(zf - .55, zf - .3, p.z), rr = smoothstep(zr + .4, zr + .2, p.z); float ly = uF1.x, lx = uF2.z;
          float hl = sdBox2(vec2(ax, p.y - (ax - lx + .06) * .16), vec2(lx, ly), vec2(.17, .055), .035), hr = length(vec2(ax - lx, p.y - ly)); if (uF3.z > .5) { hl = hr - .092; col = mix(col, vec3(.6), fr * cov(hr - .108)); } black = max(black, fr * cov(hl)); gloss = max(gloss, fr * cov(hl));
          gEmit += vec3(1., .95, .85) * fr * (uF3.z > .5 ? cov(hr - .078) * 3. : cov(sdBox2(vec2(ax, p.y - (ax - lx + .06) * .16), vec2(lx, ly - .036), vec2(.15, .008), .006)) * 5. + cov(length(vec2(ax - lx + .06, p.y - ly - .004)) - .030) * 6.) * uHead;
          float gr = sdBox2(vec2(ax, p.y), vec2(0., ly - .02), vec2(lx - .24, .06), .03), g2 = sdBox2(vec2(ax, p.y), vec2(0., uF2.w), vec2(lx - .04, .075), .04); black = max(black, fr * cov(min(gr, g2))); gitter = max(gitter, fr * cov(min(gr, g2) + .01) * step(.35, fract(p.y * 32.)) * clamp(1.5 - fwidth(p.y) * 60., 0., 1.));
          float ty = uF1.y;
          float tb = KIND == 4 ? sdBox2(vec2(ax, p.y), vec2(.86, ty), vec2(.05, .17), .02) : sdBox2(vec2(ax, p.y), vec2(lx + .02, ty), vec2(.20, .055), .03); float tl = rr * cov(tb); gloss = max(gloss, tl); black = max(black, rr * cov(tb - .012)); col = mix(col, vec3(.25, .01, .01), tl); black *= 1. - tl;
          { float rg = cov(abs(tb + .020) - .0065), qf = KIND == 4 ? p.y : ax, mu = .75 + .25 * smoothstep(.1, .3, abs(fract(qf / .03) - .5)) * clamp(1.5 - fwidth(qf) / .009, 0., 1.), rf = step(KIND == 4 ? abs(p.y - ty + .06) : abs(ax - lx + .10), .035) * cov(tb + .032); // LED-Ring, Prismen, Rückfahrlicht
          col = mix(col, vec3(.55), tl * rf); gEmit += vec3(1., .03, .015) * tl * (1. - rf) * (.16 * mu + 1.5 * rg + 4.6 * uBrake * mu); }
          float ky = p.z > 0. ? uF2.y : uF2.x, pl = sdBox2(vec2(ax, p.y), vec2(0., ky), vec2(.26, .058), .01), re = rr + fr, plm = re * cov(pl); vec4 kz = kenn(vec2(p.x, p.y - ky), vec2(.26, .058)); black = max(black, re * cov(pl - .010)) * (1. - plm); gitter *= 1. - re * cov(pl - .010); gTief *= 1. - plm; col = mix(col, kz.rgb * .85, plm); gEmit += kz.rgb * plm * .05 * uHead; // vorn und hinten, mit dunklem Rahmen
          #if KIND == 5
            float wd = step(uSide.x + .25, p.z) * step(p.z, uSide.y + .03) * step(.42, p.y) * step(p.y, .93) * side; col = mix(col, vec3(.8), wd);
          #endif
          #if KIND == 6
            vec2 ck = floor(vec2(p.z * 14., (p.y - .60) * 14.)); float cb = step(.60, p.y) * step(p.y, .742) * side; col = mix(col, vec3(mod(ck.x + ck.y, 2.) * .85 + .02), cb * step(-1.0, p.z) * step(p.z, .95));
          #endif
        #endif
      } else if (part == 1) {
        float u = vU.x, z = p.z; // u: 0 Gürtellinie .. 1 Dachmitte
        float railLo = .545, railHi = .665;
        float glassSide = max(max(u - railLo, uSide.x + (u * .55) - z), z - uSide.y + u * .62), top = railHi - u;
        #if KIND == 0
          glassSide = max(u - railLo, max(uSide.x + u * .25 - z, z - uSide.y - .5));
        #endif
        glassSide = max(glassSide, -(max(uSide.z - z, z - uSide.w)));
        float ws = max(top, uRoof.y - z + .0), rw = max(top, z - uRoof.x);
        #if KIND == 0
          rw = max(rw, -1.08 - z); float lou = max(top, max(z + 1.12, -1.68 - z)); if (cov(lou) > .5) { black = 1.; gloss = step(.42, fract(z * 11.)); }
        #endif
        #if KIND == 0 || KIND == 8
          if (z > uRoof.x && z < uRoof.y && u > railHi) { col = mix(col, uCol2, cov(abs(ax - (KIND == 8 ? .175 : .16)) - .075)); }
        #endif
        #if KIND == 4
          rw = max(top, .2 - z) + 9.; glassSide = max(max(u - railLo, .36 - z), z - uSide.y + u * .62); if (uF3.w > .5) glassSide = min(glassSide, max(max(u - railLo, .12 - u), max(max(-2.32 - z, z - .20), .045 - abs(mod(z + 2.32, .84) - .42 + .42 * sign(.42 - mod(z + 2.32, .84)))))); // Kleinbus mit Fensterreihe
          if (vNL.z < -.6 && z < -1.8) { glassSide = sdBox2(vec2(ax, p.y), vec2(.41, 1.70), vec2(.31, .24), .05); col *= 1. - .75 * cov(ax - .0035); } // Hecktüren mit Fenstern
        #endif
        if (uLade.x < 8. && z < uRoof.x && vNL.z < -.5) { rw = sdBox2(vec2(ax, p.y), vec2(0., KIND == 10 ? 1.48 : 1.43), vec2(.56, .16), .05); glassSide = 9.; } // Heckscheibe des Pickups
        #if KIND == 10
          bool wand = z < uRoof.x && vNL.z < -.5; if (!wand && z < uRoof.x + .02) rw = 9.; // Rückwand der Kabine in Wagenfarbe
        #endif
        float gl = max(cov(glassSide), max(cov(ws), cov(rw))); black = max(black, gl); gloss = max(gloss, gl);
        #if KIND == 9
          { float gd = cov(railHi - u); black = max(black, gd); gloss = max(gloss, gd); gTief = max(gTief, gd * smoothstep(.012, .0, min(abs(z - uRoof.y), abs(z - uRoof.x)))); } // Glasdach
        #endif
        #if KIND == 7 || KIND == 9
          { float sf = cov(max(u - railLo - .02, max(uSide.x - .06 + u * .55 - z, z - uSide.y + u * .62 - .03))); black = max(black, sf); gloss = max(gloss, sf * .35); } // Säule und Fensterrahmen dunkel
        #endif
        #if KIND == 10
          if (!wand) col = mix(col, uCol2, step(railLo, u));
        #endif
        #if KIND == 1 || KIND == 7
          if (uF1.w > 0.) col = mix(col, uCol2, step(railLo, u)); // Dach in Zweitfarbe, beim Lastwagen gehört sie dem Koffer
        #endif
        #if KIND == 5
          col = mix(col, vec3(.8), step(uRoof.x, z) * step(z, uRoof.y) * step(railLo, u));
        #endif
      } else if (part == 2) { black = 1.; }
      else if (part == 4) { col = vec3(.62); gRough = .22; gMetal = 1.; gClear = 0.; }
      else if (part == 7) { if (uCock > .5) discard; col = vec3(.80, .84, .88); gRough = .03; gMetal = 1.; gClear = 0.; } // Spiegelglas, im Cockpit ersetzt durch das echte Spiegelbild
      else if (part == 5) { col = vec3(.02, .06, .35); gEmit += vec3(.05, .25, 1.) * 14. * step(0., uSiren) * uSiren; }
      else if (part == 6) { col = vec3(.35, .02, .02); gEmit += vec3(1., .04, .02) * 12. * max(-uSiren, 0.); }
      else if (part == 7) { vec2 q = vec2(p.x * sign(vNL.z) + .15, p.y - 1.535); float tx = min(min(sdSeg(q, vec2(-.035, .035), vec2(.035, .035)), sdSeg(q, vec2(0., .035), vec2(0., -.035))), sdSeg(q, vec2(.300, .035), vec2(.300, -.035))); q.x -= .1; tx = min(tx, min(min(sdSeg(q, vec2(-.032, -.035), vec2(0., .035)), sdSeg(q, vec2(.032, -.035), vec2(0., .035))), sdSeg(q, vec2(-.018, -.012), vec2(.018, -.012)))); q.x -= .1; tx = min(tx, min(sdSeg(q, vec2(-.03, -.035), vec2(.03, .035)), sdSeg(q, vec2(.03, -.035), vec2(-.03, .035)))); // Schriftzug TAXI
        float sm = cov(tx - .008) * step(.7, abs(vNL.z)); col = mix(vec3(.9, .72, .25), vec3(.01), sm); gEmit += vec3(1., .66, .20) * .7 * (1. - sm); }
      else if (part == 9) { vec2 q = p.xy - vec2(sign(p.x) * .215, .625); float r = length(q); if (p.z > 0.) { col = vec3(.55 + .2 * sin(q.x * 420.)); gRough = .08; gMetal = .6; gEmit += vec3(1., .95, .82) * uHead * (1.1 + 7. * exp(-r * r * 2600.)); } else { col = vec3(.25, .01, .01); gMetal = 0.; gEmit += vec3(1., .03, .015) * (.15 + 7. * uBrake); } } // Zusatzscheinwerfer, drittes Bremslicht
      else if (part == 8) { // Koffer des Lastwagens
        vec2 k = vec2(abs(vNL.x) > .5 ? abs(p.z + 1.145) - 2.175 : ax - 1.03, abs(p.y - 1.97) - 1.05); float rand = max(k.x, k.y), hin = step(vNL.z, -.5), st = abs(vNL.x) > .5 ? cov(abs(p.y - 1.55 - (p.z + 1.1) * .22) - .16) : 0.;
        float fu = min(mix(9., ax, hin), abs(vNL.x) > .5 ? abs(fract((p.z + 3.32) / 1.0875 + .5) - .5) * 1.0875 : 9.), stg = hin * cov(min(abs(ax - .30), abs(ax - .72)) - .014);
        col = mix(uCol2, diffuseColor.rgb, st); col *= 1. - .5 * cov(fu - .004); col = mix(col, vec3(.34), max(cov(-rand - .045) * step(abs(vNL.y), .5), stg)); gRough = .5; gMetal = 0.; gClear = .3; }
      col = mix(col, mix(vec3(.012), vec3(.006, .008, .010), gloss), black); gRough = mix(gRough, mix(.62, .05, gloss), black); gMetal = mix(gMetal, 0., black); gClear *= mix(1., gloss, black); col += gitter * .055; gRough = mix(gRough, .38, gitter); gTief = max(gTief, gitter * -.6);
      // Schmutz und Kratzer
      float n = texture2D(tNoise, p.xz * .13 + p.y * .11).r * .55 + texture2D(tNoise, vec2(p.x + p.y, p.z) * .9).g * .45; float dm = uDamage * smoothstep(.62 - uDamage * .2, .70, n + uDamage * .06); col = mix(col, vec3(.05, .048, .045), dm * .8); gRough = mix(gRough, .8, dm); gClear *= 1. - dm;
      col = mix(col, vec3(.09, .075, .06), .28 * smoothstep(.45, .12, p.y)); gClear *= 1. - .5 * smoothstep(.45, .12, p.y);
      diffuseColor.rgb = col; }`)
      .replace('#include <roughnessmap_fragment>', 'float roughnessFactor = gRough;').replace('#include <metalnessmap_fragment>', 'float metalnessFactor = gMetal;')
      .replace('#include <emissivemap_fragment>', 'totalEmissiveRadiance += gEmit;')
      .replace('#include <clearcoat_normal_fragment_maps>', `#include <clearcoat_normal_fragment_maps>
      { vec3 px = dFdx(-vViewPosition), py = dFdy(-vViewPosition), r1 = cross(py, normal), r2 = cross(normal, px); float de = dot(px, r1), h = -.0035 * gTief * clamp(1.5 - max(length(px), length(py)) * 330., 0., 1.); vec3 g = sign(de) * (dFdx(h) * r1 + dFdy(h) * r2); normal = normalize(abs(de) * normal - g); clearcoatNormal = normalize(abs(de) * clearcoatNormal - g); } // Fugen und Gitter als Relief
      { float fl = clamp(1.4 - length(fwidth(vL)) * 260., 0., 1.) * gMetal * gClear; if (fl > 0.) { vec3 z = floor(vL * 420.); vec3 r = fract(sin(vec3(dot(z, vec3(12.99, 78.23, 37.72)), dot(z, vec3(39.35, 11.14, 83.16)), dot(z, vec3(73.16, 52.24, 9.15)))) * 43758.5453) - .5; normal = normalize(normal + r * .16 * fl); } } // Metallflitter unter dem Klarlack
      diffuseColor.rgb *= mix(1., .62, gMetal * pow(1. - abs(dot(normal, normalize(vViewPosition))), 2.5));`)
      .replace('#include <lights_physical_fragment>', '#include <lights_physical_fragment>\nmaterial.clearcoat *= gClear;')
      .replace('#include <dithering_fragment>', '#include <dithering_fragment>\ngl_FragColor.a = uMask;');
  };
  m.customProgramCacheKey = () => 'paint' + m.defines.KIND; return lit(m);
}

// ---- Räder ----------------------------------------------------------------------------------------------
// Farbe der Felgen und der Reifenflanke am Auto des Spielers, a = 0: ab Werk. Das SUV liest sie in suv.js
export const RAD = { uFelge: { value: new THREE.Vector4() }, uFlanke: { value: new THREE.Vector4() } };
let wheelCache = {};
const mats = {};
export function wheelMats() {
  if (mats.tire) return mats;
  mats.tire = lit(new THREE.MeshStandardMaterial({ color: 0x141415, roughness: .88 }), s => { s.vertexShader = s.vertexShader.replace('#include <common>', '#include <common>\nvarying vec3 vRe;').replace('#include <begin_vertex>', '#include <begin_vertex>\nvRe = position;'); s.fragmentShader = s.fragmentShader.replace('#include <common>', '#include <common>\nvarying vec3 vRe;').replace('#include <color_fragment>', `#include <color_fragment>
    { float r = length(vRe.yz), a = atan(vRe.y, vRe.z), lauf = smoothstep(.312, .320, r), x = abs(vRe.x), fa = clamp(1.6 - fwidth(vRe.x) * 90., 0., 1.); float ri = max(smoothstep(.007, .004, abs(x - .030)), smoothstep(.007, .004, abs(x - .082))), qu = smoothstep(.10, .07, abs(fract(a * 11.14 + x * 7.) - .5)) * step(.045, x); // Längsrillen, Querprofil
      float fl = (.5 + .5 * sin(r * 520.)) * smoothstep(.255, .262, r) * smoothstep(.312, .305, r); diffuseColor.rgb *= mix(.9 + .5 * fl * fa, 1.25 - .95 * max(ri, qu * .8) * fa, lauf); }`); }, 'reifen');
  mats.rim = new THREE.MeshStandardMaterial({ color: 0x7b7e86, roughness: .24, metalness: .95 });
  mats.rimS = new THREE.MeshStandardMaterial({ color: 0xb4b7bc, roughness: .28, metalness: .95 });
  mats.disc = new THREE.MeshStandardMaterial({ color: 0x6b6b6e, roughness: .35, metalness: .9 });
  mats.cal = new THREE.MeshStandardMaterial({ color: 0xc8a016, roughness: .4 });
  for (const k in mats) if (k !== 'tire') lit(mats[k], null, 'w' + k); mats.all = lit(new THREE.MeshStandardMaterial({ color: 0xffffff, vertexColors: true, roughness: .5, metalness: .3 }), null, 'wall');
  // Räder des Spielerautos: von der Bewegungsunschärfe ausgenommen
  mats.own = {}; for (const k of ['tire', 'rim', 'disc', 'cal']) mats.own[k] = lit(Object.assign(mats[k].clone(), { onBeforeCompile: mats[k].onBeforeCompile, customProgramCacheKey: mats[k].customProgramCacheKey }), s => { s.fragmentShader = s.fragmentShader.replace('#include <dithering_fragment>', 'gl_FragColor.a = 0.;'); if (k === 'tire') { s.uniforms.uFlanke = RAD.uFlanke; s.vertexShader = s.vertexShader.replace('varying vec3 vRe;', 'varying vec3 vRe; varying float vQu;').replace('vRe = position;', 'vRe = position; vQu = uv.y;'); s.fragmentShader = s.fragmentShader.replace('varying vec3 vRe;', 'varying vec3 vRe; varying float vQu; uniform vec4 uFlanke;').replace('#include <roughnessmap_fragment>', 'diffuseColor.rgb = mix(diffuseColor.rgb, uFlanke.rgb, uFlanke.a * smoothstep(.80, .815, vQu) * smoothstep(.925, .91, vQu));\n#include <roughnessmap_fragment>'); } }, 'own' + k);
  return mats;
}
function wheelGeo(r, w, sport) {
  const k = [r, w, sport].join(); if (wheelCache[k]) return wheelCache[k];
  const stahl = sport === 3, R = r * (stahl ? .62 : sport ? .74 : .66), hw = w / 2, V = (x, y) => new THREE.Vector2(x, y);
  const tire = new THREE.LatheGeometry([V(R, -hw * .8), V(R + (r - R) * .45, -hw), V(r * .97, -hw * .86), V(r, -hw * .6), V(r, hw * .6), V(r * .97, hw * .86), V(R + (r - R) * .45, hw), V(R, hw * .8)], 40); tire.rotateZ(-Math.PI / 2);
  const parts = [], lip = new THREE.LatheGeometry([V(R * .90, -hw * .7), V(R * .93, hw * .55), V(R * .97, hw * .82), V(R * 1.01, hw * .82), V(R * 1.01, hw * .7)], 40); lip.rotateZ(-Math.PI / 2); parts.push({ g: lip });
  const aero = sport === 2, n = sport ? 5 : 6, sp = new THREE.Shape(), [b0, b1] = aero ? [.022, R * .50] : [.034, .021]; sp.moveTo(-b0, .04); sp.lineTo(-b1, R * (aero ? .80 : .95)); if (aero) sp.lineTo(0, R * .95); sp.lineTo(b1, R * (aero ? .80 : .95)); sp.lineTo(b0, .04);
  const eg = new THREE.ExtrudeGeometry(sp, { depth: .028, bevelEnabled: true, bevelSize: .006, bevelThickness: .007, bevelSegments: 2 }); eg.rotateY(Math.PI / 2);
  if (stahl) { const s = new THREE.Shape().absarc(0, 0, R * .93, 0, 2 * Math.PI, false); for (let i = 0; i < 8; i++) { const a = i * Math.PI / 4; s.holes.push(new THREE.Path().absarc(Math.cos(a) * R * .66, Math.sin(a) * R * .66, R * .135, 0, 2 * Math.PI, true)); } parts.push({ g: new THREE.ExtrudeGeometry(s, { depth: .02, bevelEnabled: false, curveSegments: 20 }).rotateY(Math.PI / 2), m: M(hw * .30) }, { g: new THREE.TorusGeometry(R * .97, .012, 8, 40).rotateY(Math.PI / 2), m: M(hw * .84) }); for (let i = 0; i < 16; i++) { const a = i * Math.PI / 8; parts.push({ g: new THREE.CylinderGeometry(.008, .008, .014, 8).rotateZ(Math.PI / 2), m: M(hw * .90, Math.cos(a) * R * .97, Math.sin(a) * R * .97) }); } } // Stahlfelge mit Löchern und verschraubtem Ring
  else for (let i = 0; i < n; i++) for (const o of sport && !aero ? [-.17, .17] : [0]) { const a = (i / n) * Math.PI * 2 + o; parts.push({ g: eg, m: new THREE.Matrix4().makeRotationX(a).multiply(M(hw * .42, 0, 0, 0, 0, .10)) }); }
  const hub = new THREE.CylinderGeometry(.06, .075, .06, 20); hub.rotateZ(-Math.PI / 2); parts.push({ g: hub, m: M(hw * .5) });
  const disc = new THREE.CylinderGeometry(R * .74, R * .74, .03, 32); disc.rotateZ(Math.PI / 2);
  const cal = merge([{ g: box(.09, R * .62, .11), m: M(0, 0, -R * .62) }]);
  return wheelCache[k] = { tire, rim: merge(parts), disc, cal };
}
export function makeWheel(r, w, sport, own, simple) {
  const G = wheelGeo(r, w, sport), m = own ? wheelMats().own : wheelMats();
  if (simple) { G.one ||= merge([{ g: G.tire, color: [.045, .045, .048] }, { g: G.rim, color: sport ? [.12, .125, .14] : [.5, .51, .53] }, { g: G.disc, color: [.2, .2, .21] }], ['position', 'normal', 'uv', 'color']); const o = new THREE.Group(), sp = new THREE.Mesh(G.one, m.all); sp.castShadow = true; o.add(nurNah(sp)); o.userData.spin = sp; return o; }
  const o = new THREE.Group(), spin = new THREE.Group();
  const t = new THREE.Mesh(G.tire, m.tire), rm = new THREE.Mesh(G.rim, sport ? m.rim : m.rimS || m.rim), d = new THREE.Mesh(G.disc, m.disc), c = new THREE.Mesh(G.cal, m.cal);
  t.castShadow = true; spin.add(nurNah(t), rm, d); o.add(spin); if (sport && sport !== 3) o.add(c); o.userData.spin = spin; return o;
}
// Andere Felgen am Auto des Spielers (c = userData aus makeCar() oder makeSuv()), art wie in makeCar(), null = ab Werk
export function felgen(c, art) { for (const w of c.wheels) { const D = w.userData, W = D.werk ||= { teile: [...w.children], spin: D.spin }; w.clear(); if (art === null) { w.add(...W.teile); D.spin = W.spin; } else { const n = makeWheel(D.r, c.S.tw * (D.front || !art ? 1 : 1.15), art, true); w.add(...n.children); D.spin = n.userData.spin; } } }
const geoCache = {};
export function bodyGeo(kind, q) {
  const k = kind + q; if (geoCache[k]) return geoCache[k]; const base = kind === 'POLICE' || kind === 'TAXI' ? 'SEDAN' : kind, S = SPECS[base];
  return geoCache[k] = merge([{ g: shell(S, q) }, { g: canopy(S, q) }, ...extras(S, kind)], ['position', 'normal', 'uv', 'part']);
}
export function makeCar(kind, color, opt = {}) {
  const base = kind === 'POLICE' || kind === 'TAXI' ? 'SEDAN' : kind, S = SPECS[base], q = opt.q ?? .6, sport = base === 'BOCK' ? 3 : base === 'BLITZ' ? 2 : base === 'SPORT' || base === 'FLOH' || base === 'BULLE'; // 2 = Felgen fast geschlossen, 3 = Stahlfelgen
  const car = new THREE.Group(), body = new THREE.Group(), mat = paintMaterial(kind, color, opt), mesh = new THREE.Mesh(bodyGeo(kind, q), mat);
  mesh.castShadow = mesh.receiveShadow = true; body.add(nurNah(mesh)); car.add(body); const wheels = [];
  for (const [z, r, f] of [[S.axF, S.rF, 1], [S.axR, S.rR, 0]]) for (const x of [1, -1]) { const w = makeWheel(r, S.tw * (f || !sport ? 1 : 1.15), sport, opt.own, opt.simple); w.position.set(x * S.track, r, z); if (x < 0) w.scale.x = -1; w.userData.front = f; w.userData.r = r; car.add(w); wheels.push(w); }
  car.userData = { body, mesh, mat, u: mat.userData.u, wheels, S, kind }; return car;
}
