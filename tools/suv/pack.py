# Unsichtbares entfernen, Verdeckung je Ecke berechnen, kompakt speichern
import json, struct
import numpy as np
from embreex import rtcore_scene as rs
from embreex.mesh_construction import TriangleMesh

H = json.load(open('k.json')); B = open('k.bin', 'rb').read(); o = 0; Ps = []; Ns = []; Is = []; part = []; wh = []; nv = 0
DZ = .30  # Ursprung in die Mitte zwischen den Achsen
rng = np.random.default_rng(1)
for h in H:
    p = np.frombuffer(B, '<f4', h['nv'] * 3, o).reshape(-1, 3); o += h['nv'] * 12
    n = np.frombuffer(B, '<f4', h['nv'] * 3, o).reshape(-1, 3); o += h['nv'] * 12
    i = np.frombuffer(B, '<u4', h['ni'], o).reshape(-1, 3); o += h['ni'] * 4
    Ps.append(p + [0, 0, DZ]); Ns.append(n); Is.append(i.astype('i8') + nv)
    part.append(np.full(h['nv'], h['part'])); wh.append(np.full(h['nv'], h['wheel'])); nv += h['nv']
P = np.concatenate(Ps); N = np.concatenate(Ns); I = np.concatenate(Is); part = np.concatenate(part); wh = np.concatenate(wh)
N = N / (np.linalg.norm(N, axis=1)[:, None] + 1e-9)
print('vorher', len(I))
for k in np.unique(part): print(int(k), P[part == k].min(0).round(2).tolist(), P[part == k].max(0).round(2).tolist())
clear = part == 19

def frame(n):
    h = np.where(np.abs(n[:, :1]) < .9, [[1., 0, 0]], [[0, 1., 0]]); t = np.cross(h, n); t /= np.linalg.norm(t, axis=1)[:, None]
    return t, np.cross(n, t)

def offen(Pt, Nt, tri, k, both=False, far=6.):
    sc = rs.EmbreeScene(); TriangleMesh(sc, tri.astype('f4')); hit = np.zeros(len(Pt)); t, b = frame(Nt); w = 0
    for s in range(k):
        z = rng.random() * .98 + .02; a = rng.random() * 2 * np.pi; r = np.sqrt(1 - z * z)
        D = t * r * np.cos(a) + b * r * np.sin(a) + Nt * z; sg = -1 if both and s % 2 else 1; D = D * sg; g = 1 if both else z
        q = sc.run((Pt + D * .002 + Nt * sg * .001).astype('f4'), D.astype('f4'), query='OCCLUDED', dists=np.full(len(Pt), far, 'f4'))
        hit += (q == -1) * g; w += g
    return hit / w

body = ~wh[I[:, 0]]; W = I[~body]; ax = np.array([.77, .355, 1.335]); wt = P[W]
rad = np.concatenate([(wt - [ax[0], 0, ax[2]]) * [s, 1, 1] + [ax[0] * s, 0, z] for s in (1, -1) for z in (1.335, -1.335)])
solid = P[I[body & ~clear[I[:, 0]]]]

def cull(tris, scene):
    v = P[tris]; c = v.mean(1); n = np.cross(v[:, 1] - v[:, 0], v[:, 2] - v[:, 0]); n /= np.linalg.norm(n, axis=1)[:, None] + 1e-12; s = np.zeros(len(tris))
    for f in (0, .5, .85):
        for q in range(3 if f else 1): s = np.maximum(s, offen(c * (1 - f) + v[:, q] * f, n, scene, 90, both=True))
    return s

Ib = I[body]; Ib = Ib[cull(Ib, np.concatenate([solid, rad])) > .012]; print('Karosserie', body.sum(), '->', len(Ib))
W = W[cull(W, wt) > .012]; print('Rad', len(wt), '->', len(W))

def finish(I, scene):
    u, inv = np.unique(I, return_inverse=True); p, n, pt = P[u], N[u], part[u]
    return p, n, pt, offen(p, n, scene, 220, far=1.6), inv.reshape(-1, 3)

b = finish(Ib, np.concatenate([solid, rad])); w = finish(W, wt); head = []; buf = b''
for name, (p, n, pt, ao, I) in (('body', b), ('rad', w)):
    if name == 'rad': p = p - ax
    cl = pt[I[:, 0]] == 19; I = np.concatenate([I[~cl], I[cl]])  # klare Abdeckungen zum Schluss, eigenes Material
    used, first = np.unique(I.ravel(), return_index=True); od = used[np.argsort(first)]; re = np.empty(len(p), int); re[od] = np.arange(len(od)); I = re[I]; p, n, pt, ao = p[od], n[od], pt[od], ao[od]
    assert len(p) < 65536, len(p)
    head.append(dict(n=name, v=len(p), i=int(I.size), klar=int(cl.sum() * 3)))
    for a in (np.round(p * 12000).astype('<i2'), np.round(n * 127).astype('i1'), pt.astype('u1'), np.round(np.clip(ao, 0, 1) * 255).astype('u1'), I.astype('<u2')):
        buf += a.tobytes(); buf += b'\0' * (-len(buf) % 4)
h = json.dumps(head).encode(); h += b' ' * (-len(h) % 4); open('suv.bin', 'wb').write(struct.pack('<I', len(h)) + h + buf); print(head, len(buf) // 1024, 'KB')
p, pt = b[0], b[2]
for z in np.arange(-2.2, 2.3, .2):
    m = (np.abs(p[:, 2] - z) < .08) & (pt != 13); q = p[m]; g = p[m & (pt == 15)[m] if False else (np.abs(p[:, 2] - z) < .08) & (pt == 15)]
    if len(q): print(round(float(z), 1), 'x', q[:, 0].max().round(3), 'y', q[:, 1].min().round(3), q[:, 1].max().round(3), 'Breite oben', q[q[:, 1] > q[:, 1].max() - .04][:, 0].max().round(2), 'Glas', (g[:, 1].min().round(2), g[:, 1].max().round(2)) if len(g) else '')
al = p[(pt == 14) & (p[:, 2] < -1.9)]; print('Auspuff', al.min(0).round(2), al.max(0).round(2))
