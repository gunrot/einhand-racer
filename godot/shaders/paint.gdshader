shader_type spatial;
render_mode cull_disabled;
#include "surface.gdshaderinc"
// Autolack: Fugen, Lichter, Scheiben, Streifen werden aus der Lage am Auto berechnet
uniform int kind; uniform vec3 tint; uniform vec3 uCol2; uniform float base_rough = .36; uniform float base_metal = .55; uniform vec4 uAx; uniform vec4 uSide; uniform vec4 uRoof; uniform float uCock = 0.;
instance uniform float uBrake = 0.; instance uniform float uHead = 1.; instance uniform float uDamage = 0.; instance uniform float uSiren = 0.;
varying vec3 vL; varying vec3 vNL; varying vec3 nw0; varying vec2 vU; varying float vPart;
void vertex(){ { float k = uDamage * uDamage * (.012 + .055 * smoothstep(.9, 2.2, abs(VERTEX.z))); vec3 q = VERTEX * vec3(4.1, 5.3, 3.7); vL = VERTEX; VERTEX += k * vec3(sin(q.z + q.y * 1.3), sin(q.x * 1.2 + q.z * 1.7) - .5, sin(q.x + q.y * 1.9) - .6 * sign(VERTEX.z)); }
  vU = UV; vPart = UV2.x; vNL = NORMAL; wp = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz; nw0 = MODEL_NORMAL_MATRIX * NORMAL; }
float sdBox2(vec2 p, vec2 c, vec2 b, float r){ vec2 q = abs(p - c) - b + r; return length(max(q, 0.)) + min(max(q.x, q.y), 0.) - r; }
float cov(float d){ float w = fwidth(d) + 1e-5; return clamp(.5 - d / w, 0., 1.); }
float line(float d, float t){ return cov(abs(d) - t); }
float sdSeg(vec2 p, vec2 a, vec2 b){ vec2 pa = p - a, ba = b - a; return length(pa - ba * clamp(dot(pa, ba) / dot(ba, ba), 0., 1.)); }
float sdTri(vec2 p, vec2 a, vec2 b, vec2 c){ vec2 e0=b-a,e1=c-b,e2=a-c,v0=p-a,v1=p-b,v2=p-c; vec2 q0=v0-e0*clamp(dot(v0,e0)/dot(e0,e0),0.,1.),q1=v1-e1*clamp(dot(v1,e1)/dot(e1,e1),0.,1.),q2=v2-e2*clamp(dot(v2,e2)/dot(e2,e2),0.,1.); float s=sign(e0.x*e2.y-e0.y*e2.x); vec2 d=min(min(vec2(dot(q0,q0),s*(v0.x*e0.y-v0.y*e0.x)),vec2(dot(q1,q1),s*(v1.x*e1.y-v1.y*e1.x))),vec2(dot(q2,q2),s*(v2.x*e2.y-v2.y*e2.x))); return -sqrt(d.x)*sign(d.y); }

void fragment(){ if (uCock > .5 && vL.z < 1. && (abs(vL.x) < .80 || (vPart > .5 && vPart < 1.5))) discard; // Cockpit
 vec3 gEmit = vec3(0.); float gRough = base_rough, gMetal = base_metal, gClear = 1.; vec3 outc;
{ vec3 p = vL; float ax = abs(p.x); vec3 col = tint; float black = 0., gloss = 0., lamp = 0.; int part = int(vPart + .5);
      float zr = uRoof.z, zf = uRoof.w;
      if (part == 0) {
        // Radausschnitte
        float a1 = length(p.zy - vec2(uAx.x, uAx.y - .062)) - uAx.y, a2 = length(p.zy - vec2(uAx.z, uAx.w - .062)) - uAx.w, arch = min(a1, a2);
        if (arch < 0. && ax > (kind == 0 ? .69 : .5)) discard; float lipA = cov(abs(arch - .012) - .010); col *= 1. - .25 * lipA;
        float side = smoothstep(.45, .7, abs(vNL.x));
        if (kind == 0) {
          black = max(black, cov(p.y - .235 - .05 * smoothstep(1.4, 2.2, p.z)));                                       // Schweller
          // Lufteinlass hinter der Tür
          float it = sdTri(p.zy, vec2(-.38, .36), vec2(-.92, .70), vec2(-.86, .34)); black = max(black, cov(it) * side);
          // Fugen
          float dl = min(sdSeg(p.zy, vec2(.78, .27), vec2(.84, .60)), min(sdSeg(p.zy, vec2(.84, .60), vec2(.62, .74)), min(sdSeg(p.zy, vec2(-.32, .27), vec2(-.42, .50)), sdSeg(p.zy, vec2(-.42, .50), vec2(-.36, .80)))));
          col *= 1. - .85 * cov(dl - .004) * side;
          float hl = abs(ax - mix(.50, .66, smoothstep(2., .9, p.z))); if (p.z > .95 && p.z < 1.98 && vNL.y > .4) col *= 1. - .8 * cov(hl - .0035);
          // Hauben-Auslässe
          float hv = sdBox2(vec2(ax - (p.z - 1.45) * -.25, p.z), vec2(.30, 1.45), vec2(.085, .16), .03); if (vNL.y > .4) black = max(black, cov(hv));
          float fr = smoothstep(1.55, 1.8, p.z), rr = smoothstep(-1.75, -1.95, p.z);
          // Front: Einlässe und schmale Scheinwerfer
          float gr = sdBox2(vec2(ax, p.y), vec2(0., .245), vec2(.40, .055), .03), gs = sdTri(vec2(ax, p.y), vec2(.50, .18), vec2(.80, .20), vec2(.80, .37)) - .012;
          black = max(black, fr * cov(min(gr, gs)));
          float hp = p.y - (.475 + (ax - .5) * .30 ); float hb = max(abs(hp) - .034, max(.46 - ax, ax - .90)); black = max(black, fr * cov(hb - .012) * .98); gloss = max(gloss, fr * cov(hb - .012));
          float drl = max(abs(hp + .016) - .0075, max(.48 - ax, ax - .885)); lamp = fr * cov(drl); gEmit += vec3(1., .97, .92) * lamp * 7. * uHead;
          float lens = length(vec2(fract((ax - .52) / .095) - .5, (hp - .012) / .095)) - .15; if (ax > .52 && ax < .80) gEmit += vec3(1., .96, .9) * fr * cov(lens) * 5. * uHead;
          // Heck: durchgehendes Leuchtband, schwarze Blende, Lamellen
          float bp = sdBox2(vec2(ax, p.y), vec2(0., .595), vec2(.80, .125), .05); black = max(black, rr * cov(bp)); 
          float lb = max(abs(p.y - .675 - .02 * smoothstep(.5, .85, ax)) - .013, ax - .83), lb2 = max(abs(ax - .70) - .13, abs(p.y - .625) - .011);
          float tl = rr * max(cov(lb), cov(lb2)); black = max(black, tl); gEmit += vec3(1., .025, .012) * tl * (2.2 + 9. * uBrake); black = max(black, rr * cov(p.y - .40));
          float sl = step(.5, fract(p.z * 13.)); if (p.z < -1.2 && p.z > -1.75 && vNL.y > .5 && ax < .42) { black = 1.; }
          // Zierstreifen
          float st = min(abs(ax - .16) - .075, 1.); if (vNL.y > .25 || rr + fr > .5) col = mix(col, uCol2, cov(st) * step(.38, p.y) * step(-1.2, p.z));
        } else {
          float sy = kind == 4 ? .1 : 0.; float lo = (kind == 3) ? .46 : .30;
          black = max(black, cov(p.y - lo));
          if (kind == 3) black = max(black, cov(arch - .055) * side);
          float d1 = abs(p.z - (uSide.y + .03)), d2 = abs(p.z - (uSide.z + uSide.w) * .5), d3 = abs(p.z - (uAx.z + uAx.w + .12)); if (kind == 4) { d2 = abs(p.z - .28); d3 = abs(p.z + 1.05); }
          float dd = min(d1, min(d2, d3)); if (p.y > lo + .03) col *= 1. - .8 * cov(dd - .004) * side;
          float hd = min(sdBox2(p.zy, vec2(d1 < 9. ? uSide.y - .72 : 0., .86 + (kind == 3 ? .16 : 0.) + (kind == 4 ? .12 : 0.)), vec2(.09, .012), .01), sdBox2(p.zy, vec2(uSide.z - .62, .87 + (kind == 3 ? .16 : 0.)), vec2(.09, .012), .01)); black = max(black, cov(hd) * side);
          float fr = smoothstep(zf - .55, zf - .3, p.z), rr = smoothstep(zr + .4, zr + .2, p.z); float ly = (kind == 3) ? .84 : (kind == 4 ? .80 : (kind == 2 ? .68 : .665));
          float hl = sdBox2(vec2(ax, p.y - (ax - .6) * .16), vec2(.66, ly), vec2(.17, .055), .035); black = max(black, fr * cov(hl)); gloss = max(gloss, fr * cov(hl));
          gEmit += vec3(1., .95, .85) * fr * (cov(sdBox2(vec2(ax, p.y - (ax - .6) * .16), vec2(.66, ly - .036), vec2(.15, .008), .006)) * 5. + cov(length(vec2(ax - .60, p.y - ly - .004)) - .030) * 6.) * uHead;
          float gr = sdBox2(vec2(ax, p.y), vec2(0., ly - .02), vec2(.42, .06), .03), g2 = sdBox2(vec2(ax, p.y), vec2(0., .40 + (kind == 3 ? .1 : 0.)), vec2(.62, .075), .04); black = max(black, fr * cov(min(gr, g2)));
          float ty = (kind == 3) ? .98 : (kind == 4 ? 1.02 : (kind == 2 ? .84 : .80));
          float tb = kind == 4 ? sdBox2(vec2(ax, p.y), vec2(.86, ty), vec2(.05, .17), .02) : sdBox2(vec2(ax, p.y), vec2(.68, ty), vec2(.20, .055), .03); float tl = rr * cov(tb); gloss = max(gloss, tl); col = mix(col, vec3(.25, .01, .01), tl); black *= 1. - tl;
          gEmit += vec3(1., .03, .015) * tl * (.55 + 5. * uBrake);
          float pl = max(sdBox2(vec2(ax, p.y), vec2(0., .56 + (kind == 3 ? .2 : 0.) + sy), vec2(.26, .058), .01), 0.); float plm = rr * cov(pl); col = mix(col, vec3(.72, .72, .68), plm); if (plm > .5) { black = 0.; }
          if (kind == 5) {
            float wd = step(uSide.x + .25, p.z) * step(p.z, uSide.y + .03) * step(.42, p.y) * step(p.y, .93) * side; col = mix(col, vec3(.8), wd);
          }
          if (kind == 6) {
            vec2 ck = floor(vec2(p.z * 14., (p.y - .60) * 14.)); float cb = step(.60, p.y) * step(p.y, .742) * side; col = mix(col, vec3(mod(ck.x + ck.y, 2.) * .85 + .02), cb * step(-1.0, p.z) * step(p.z, .95));
          }
        }
      } else if (part == 1) {
        float u = vU.x, z = p.z; // u: 0 Gürtellinie .. 1 Dachmitte
        float railLo = .545, railHi = .665;
        float glassSide = max(max(u - railLo, uSide.x + (u * .55) - z), z - uSide.y + u * .62), top = railHi - u;
        if (kind == 0) {
          glassSide = max(u - railLo, max(uSide.x + u * .25 - z, z - uSide.y - .5));
        }
        glassSide = max(glassSide, -(max(uSide.z - z, z - uSide.w)));
        float ws = max(top, uRoof.y - z + .0), rw = max(top, z - uRoof.x);
        if (kind == 0) {
          rw = max(rw, -1.08 - z); float lou = max(top, max(z + 1.12, -1.68 - z)); if (cov(lou) > .5) { black = 1.; gloss = step(.42, fract(z * 11.)); }
          if (z > uRoof.x && z < uRoof.y && u > railHi) { col = mix(col, uCol2, cov(abs(ax - .16) - .075)); }
        }
        if (kind == 4) {
          rw = max(top, .2 - z) + 9.; glassSide = max(max(u - railLo, .36 - z), z - uSide.y + u * .62);
        }
        float gl = max(cov(glassSide), max(cov(ws), cov(rw))); black = max(black, gl); gloss = max(gloss, gl);
        if (kind == 5) {
          col = mix(col, vec3(.8), step(uRoof.x, z) * step(z, uRoof.y) * step(railLo, u));
        }
      } else if (part == 2) { black = 1.; }
      else if (part == 4) { col = vec3(.62); gRough = .22; gMetal = 1.; gClear = 0.; }
      else if (part == 5) { col = vec3(.02, .06, .35); gEmit += vec3(.05, .25, 1.) * 14. * step(0., uSiren) * uSiren; }
      else if (part == 6) { col = vec3(.35, .02, .02); gEmit += vec3(1., .04, .02) * 12. * max(-uSiren, 0.); }
      else if (part == 7) { col = vec3(.9, .75, .3); gEmit += vec3(1., .7, .25) * 1.6; }
      col = mix(col, mix(vec3(.012), vec3(.006, .008, .010), gloss), black); gRough = mix(gRough, mix(.62, .05, gloss), black); gMetal = mix(gMetal, 0., black); gClear *= mix(1., gloss, black);
      // Schmutz und Kratzer
      float n = texture(t_noise, p.xz * .13 + p.y * .11).r * .55 + texture(t_noise, vec2(p.x + p.y, p.z) * .9).g * .45; float dm = uDamage * smoothstep(.62 - uDamage * .2, .70, n + uDamage * .06); col = mix(col, vec3(.05, .048, .045), dm * .8); gRough = mix(gRough, .8, dm); gClear *= 1. - dm;
      col = mix(col, vec3(.09, .075, .06), .28 * smoothstep(.45, .12, p.y)); gClear *= 1. - .5 * smoothstep(.45, .12, p.y);
       outc = col; }
  ROUGHNESS = gRough; METALLIC = gMetal; CLEARCOAT = gClear; CLEARCOAT_ROUGHNESS = .035; v_lit.y = gClear; FINISH(outc, normalize(nw0) * (FRONT_FACING ? 1. : -1.), gEmit) }
#include "light.gdshaderinc"
