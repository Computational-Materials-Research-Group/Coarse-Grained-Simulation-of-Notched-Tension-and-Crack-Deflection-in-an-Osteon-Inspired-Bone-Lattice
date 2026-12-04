#!/usr/bin/env python3
"""
Osteon-inspired architected lattice (2D transverse section of cortical bone)
for LAMMPS, as a breakable spring network (BPM package, bond_style bpm/spring).

Structure
  * interstitial matrix : triangular lattice, spacing a = 1
  * osteons             : concentric ring "lamellae" (spacing ~a) around an empty
                          Haversian canal
  * cement line         : one extra ring around each osteon; every bond that
                          touches it is a separate bond type, so it can be made
                          softer and weaker than the rest
The nodes are joined by a Delaunay triangulation (triangulated = rigid with
central springs only); edges longer than 1.6a and triangles inside canals are
dropped. An edge notch is cut from the left side at mid-height.

Bond types: 1 matrix, 2 osteon lamellae, 3 cement line
Atom types: 1 matrix, 2 osteon, 3 cement, 4 bottom grip, 5 top grip
(molecule ID = osteon number, 0 for matrix, so OVITO can colour osteons)

Usage
  python make_osteon_lattice.py --case osteon --out osteon.data
  python make_osteon_lattice.py --case plain  --out plain.data
"""
import argparse, math
import numpy as np
from scipy.spatial import Delaunay

p = argparse.ArgumentParser()
p.add_argument("--case", choices=["plain", "osteon"], default="osteon")
p.add_argument("--W", type=float, default=120.0)
p.add_argument("--H", type=float, default=80.0)
p.add_argument("--n_osteons", type=int, default=8)
p.add_argument("--r_canal", type=float, default=2.5)
p.add_argument("--r_osteon", type=float, default=9.0, help="outer lamella radius")
p.add_argument("--gap", type=float, default=3.0, help="min matrix gap between cement lines")
p.add_argument("--notch", type=float, default=0.25, help="notch length / W")
p.add_argument("--grip", type=float, default=2.0, help="grip thickness at top and bottom")
p.add_argument("--seed", type=int, default=7)
p.add_argument("--out", default="osteon.data")
a = p.parse_args()

W, H = a.W, a.H
rng = np.random.default_rng(a.seed)
r_cl = a.r_osteon + 1.0               # cement-line ring radius
notch_len = a.notch * W

# ---------- osteon centres (random, non-overlapping, ahead of the notch tip) ----------
centres = []
if a.case == "osteon":
    tries = 0
    while len(centres) < a.n_osteons and tries < 200000:
        tries += 1
        c = np.array([rng.uniform(r_cl + 2, W - r_cl - 2), rng.uniform(r_cl + a.grip + 2, H - r_cl - a.grip - 2)])
        if all(np.linalg.norm(c - q) > 2 * r_cl + a.gap for q in centres):
            centres.append(c)
    centres = np.array(centres)
    assert len(centres) == a.n_osteons, "could not place all osteons; lower n_osteons"

# ---------- nodes ----------
pts, kind, ost = [], [], []      # kind: 1 matrix, 2 osteon, 3 cement
# matrix: triangular lattice outside every cement line (+ half spacing)
ny = int(H / (math.sqrt(3) / 2)) + 1
for j in range(ny + 1):
    y = j * math.sqrt(3) / 2
    if y > H + 1e-9:
        break
    x0 = 0.5 * (j % 2)
    for i in range(int(W) + 2):
        x = x0 + i
        if x > W + 1e-9:
            continue
        q = np.array([x, y])
        if len(centres) and np.min(np.linalg.norm(centres - q, axis=1)) < r_cl + 0.75:
            continue
        pts.append(q); kind.append(1); ost.append(0)
# osteons: rings from canal to outer lamella, then cement ring
for k, c in enumerate(centres, 1):
    radii = list(np.arange(a.r_canal, a.r_osteon + 1e-6, 1.0)) + [r_cl]
    for ir, r in enumerate(radii):
        n = max(6, int(round(2 * math.pi * r)))
        ph = rng.uniform(0, 2 * math.pi)
        for t in range(n):
            th = ph + 2 * math.pi * t / n
            pts.append(c + r * np.array([math.cos(th), math.sin(th)]))
            kind.append(3 if ir == len(radii) - 1 else 2)
            ost.append(k)
pts, kind, ost = np.array(pts), np.array(kind), np.array(ost)

# ---------- triangulate ----------
tri = Delaunay(pts)
edges = set()
for s in tri.simplices:
    cen = pts[s].mean(0)
    if len(centres) and np.min(np.linalg.norm(centres - cen, axis=1)) < a.r_canal:
        continue                                   # inside a canal
    for u, v in ((s[0], s[1]), (s[1], s[2]), (s[0], s[2])):
        if np.linalg.norm(pts[u] - pts[v]) < 1.6:
            edges.add((min(u, v), max(u, v)))

# ---------- notch: drop edges crossing y = H/2 for x < notch_len ----------
yn = H / 2 + 0.01


def crosses_notch(u, v):
    (x1, y1), (x2, y2) = pts[u], pts[v]
    if (y1 - yn) * (y2 - yn) >= 0:
        return False
    xc = x1 + (yn - y1) * (x2 - x1) / (y2 - y1)
    return xc < notch_len


edges = [(u, v) for u, v in sorted(edges) if not crosses_notch(u, v)]

# bond type
btype = []
for u, v in edges:
    if kind[u] == 3 or kind[v] == 3:
        btype.append(3)
    elif kind[u] == 2 and kind[v] == 2:
        btype.append(2)
    else:
        btype.append(1)

# atom type with grips
atype = kind.copy()
atype[pts[:, 1] < a.grip] = 4
atype[pts[:, 1] > H - a.grip] = 5

with open(a.out, "w") as f:
    f.write(f"Osteon lattice case={a.case} n_osteons={len(centres)} seed={a.seed}\n\n")
    f.write(f"{len(pts)} atoms\n{len(edges)} bonds\n\n5 atom types\n3 bond types\n\n")
    f.write(f"-5 {W + 5} xlo xhi\n-30 {H + 30} ylo yhi\n-0.5 0.5 zlo zhi\n\nMasses\n\n")
    for t in range(1, 6):
        f.write(f"{t} 1.0\n")
    f.write("\nAtoms # bond\n\n")
    for i, (q, t, m) in enumerate(zip(pts, atype, ost), 1):
        f.write(f"{i} {m} {t} {q[0]:.5f} {q[1]:.5f} 0.0\n")
    f.write("\nBonds\n\n")
    for i, ((u, v), t) in enumerate(zip(edges, btype), 1):
        f.write(f"{i} {t} {u + 1} {v + 1}\n")

nb = np.bincount(btype, minlength=4)
area_solid = W * H - len(centres) * math.pi * a.r_canal ** 2
print(f"{a.case}: {len(pts)} nodes, {len(edges)} bonds (matrix {nb[1]}, osteon {nb[2]}, cement {nb[3]}), "
      f"{len(centres)} osteons, bonds per unit area {len(edges) / (W * H):.3f}")
np.savetxt(a.out.replace(".data", "_osteons.txt"), centres if len(centres) else np.zeros((0, 2)),
           header="osteon centre x y", fmt="%.4f")
