"""Builds LiftSnap/Resources/Body.bin from the MakeHuman base mesh (CC0).

Downloads the base mesh and a few targets from github.com/makehumancommunity/makehuman,
makes an athletic male and female body, labels each face with a muscle region
(see regions.py) and writes a small binary file the app loads into SceneKit.

    python3 tools/body/build_body.py /path/to/mh   # folder with base.obj and *.target
"""
import struct, sys, collections, os
import numpy as np
sys.path.insert(0, os.path.dirname(__file__))
from load import load, apply
from regions import REGIONS, classify, smooth

mh = sys.argv[1] if len(sys.argv) > 1 else '/tmp/mh'
V0, F, G = load(f'{mh}/base.obj')

def variant(sex, muscle):
    V = V0.copy()
    for e in ['caucasian', 'african', 'asian']:
        V = apply(V, f'{mh}/{e}-{sex}-young.target', 1 / 3)
    return apply(V, f'{mh}/universal-{sex}-young-maxmuscle-averageweight.target', muscle)

male, female = variant('male', 1.0), variant('female', 0.6)
body = [f for f, g in zip(F, G) if g == 'body']

# Regions are found on the male body and reused for the female one (same topology).
Jv = collections.defaultdict(set)
for f, g in zip(F, G):
    if g.startswith('joint-l-'):
        Jv[g[8:]].update(f)
J = {k: male[list(v)].mean(0) for k, v in Jv.items()}
Q = np.array(body); pts = male[Q]
C = pts.mean(1)
N = np.cross(pts[:, 2] - pts[:, 0], pts[:, 3] - pts[:, 1]); N /= np.linalg.norm(N, axis=1, keepdims=True)
R = smooth(classify(C, N, J), body)

used = sorted(set(i for f in body for i in f))
remap = {old: new for new, old in enumerate(used)}

def prepared(V):
    P = V[used].copy()
    lo, hi = P[:, 1].min(), P[:, 1].max()
    P -= np.array([0, (lo + hi) / 2, 0])
    P /= (hi - lo) / 2          # height spans -1...1
    Nv = np.zeros_like(P)
    for f in body:
        a, b, c, d = (remap[i] for i in f)
        n = np.cross(P[c] - P[a], P[d] - P[b])
        for i in (a, b, c, d): Nv[i] += n
    Nv /= np.linalg.norm(Nv, axis=1, keepdims=True) + 1e-9
    return P.astype('<f4'), Nv.astype('<f4')

groups = collections.OrderedDict((r, []) for r in REGIONS + ['none'])
for f, r in zip(body, R):
    a, b, c, d = (remap[i] for i in f)
    groups[r] += [a, b, c, a, c, d]

# Lines where two regions meet, drawn faintly so the muscles read as separate parts.
edge_faces = collections.defaultdict(list)
for fi, f in enumerate(body):
    for k in range(4):
        e = tuple(sorted((remap[f[k]], remap[f[(k + 1) % 4]])))
        edge_faces[e].append(fi)
lines = []
for e, fs in edge_faces.items():
    rs = {R[i] for i in fs}
    if len(rs) > 1 and rs != {'none'}:
        lines += list(e)
groups['_lines'] = lines

out = bytearray(b'LSB1')
out += struct.pack('<II', len(used), 2)
for V in (male, female):
    P, Nv = prepared(V)
    out += P.tobytes() + Nv.tobytes()
out += struct.pack('<I', len(groups))
for name, idx in groups.items():
    nb = name.encode()
    out += struct.pack('<B', len(nb)) + nb + struct.pack('<I', len(idx)) + np.array(idx, dtype='<u2').tobytes()
dest = os.path.join(os.path.dirname(__file__), '../../LiftSnap/Resources/Body.bin')
os.makedirs(os.path.dirname(dest), exist_ok=True)
open(dest, 'wb').write(out)
print(len(used), 'vertices', sum(len(v) for k, v in groups.items() if k != '_lines') // 3, 'triangles',
      len(lines) // 2, 'lines', len(out) // 1024, 'KB')
print({k: len(v) // 3 for k, v in groups.items()})
