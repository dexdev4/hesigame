#!/usr/bin/env python3
"""Body lines: crisp shut lines for every car body.

The imported bodies carry their panel gaps as thin strips of dark
triangles (the "dark~050506" surface: the shut lines painted into the source
   textures, 2.6 mm wide and broken into dashes by the conversion). Drawn as
   triangles they break up and shimmer, so the game hides that surface and
   shaders/car_paint.gdshader draws the lines instead. This finds them: each
   line becomes a polyline in car space, and the shader works out how far each
   pixel is from it, so a gap is crisp up close and fades evenly with distance,
   with rolled panel edges either side that catch the light.
   They are stored for the right half of the car (x >= 0; the shader mirrors
   them), and the fuel flap, the one thing on one side only, as a ring.
   The textures leave out the bumpers' seams, so they are added from the body's
   own shape (where it has no line near already): a seam up from each wheel
   arch to the lamps, and the bumper's top line under the lamps and round the
   corner to it. They are cut out of the paint itself, so they lie on it.

Output: assets/models/body_lines.json, each body by its mesh path:
  {"z0": z where the bins start, "bin": bins per metre, "bins": [first line of each bin..., end],
   "seg": [[ax, ay, az, 0, bx, by, bz, 0], ...], "flap": [cx, cy, cz, r, nx, ny, nz, 0]}

Run:  python3 tools/body_lines.py                  (the shut lines of every body)
      python3 tools/body_lines.py pulse vector     (only bodies whose file name holds one of these; the rest are kept)
Needs numpy and scipy.
"""
import glob
import json
import os
import re
import struct
import sys

import numpy as np
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components, dijkstra, minimum_spanning_tree
from scipy.spatial import cKDTree

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
OUT = os.path.join(ROOT, "assets", "models", "body_lines.json")
LINE_SURFACE = "dark~050506"   # the surface the converter put the texture's shut lines in
NBINS = 16


def read_mesh(path):
    """The surfaces of a CPE2 body: [(name, positions, normals, triangles, offset of the normals in the file)]."""
    d = open(path, "rb").read()
    assert d[:4] == b"CPE2", path
    o = 4

    def u32():
        nonlocal o
        v = struct.unpack_from("<I", d, o)[0]
        o += 4
        return v
    out = []
    for _ in range(u32()):
        n = u32()
        name = d[o:o + n].decode()
        o += n
        nv = u32()
        P = np.frombuffer(d, np.float32, nv * 3, o).reshape(-1, 3).astype(np.float64)
        o += nv * 12
        n_at = o
        N = np.frombuffer(d, np.float32, nv * 3, o).reshape(-1, 3).astype(np.float64)
        o += nv * 12
        ni = u32()
        I = np.frombuffer(d, np.int32, ni, o).reshape(-1, 3)
        o += ni * 4
        out.append((name, P, N, I, n_at))
    return out


def tri_components(P, T):
    key = np.round(P / 1e-4).astype(np.int64)
    _, inv = np.unique(key, axis=0, return_inverse=True)
    TT = inv.ravel()[T]
    n = TT.max() + 1
    r = np.concatenate([TT[:, 0], TT[:, 1], TT[:, 2]])
    c = np.concatenate([TT[:, 1], TT[:, 2], TT[:, 0]])
    _, lab = connected_components(coo_matrix((np.ones(len(r)), (r, c)), shape=(n, n)), directed=False)
    return lab[TT[:, 0]]


def simplify(pts, tol):
    """Douglas-Peucker."""
    if len(pts) < 3:
        return pts
    a, b = pts[0], pts[-1]
    ab = b - a
    L2 = float(ab @ ab)
    if L2 < 1e-12:
        d = np.linalg.norm(pts - a, axis=1)
    else:
        t = np.clip(((pts - a) @ ab) / L2, 0, 1)
        d = np.linalg.norm(pts - (a + t[:, None] * ab), axis=1)
    i = int(np.argmax(d))
    if d[i] <= tol:
        return np.array([a, b])
    left = simplify(pts[:i + 1], tol)
    right = simplify(pts[i:], tol)
    return np.vstack([left[:-1], right])


def chains(pts, link, minlen, clear):
    """Polylines through a cloud of points lying along lines (the dashes of a shut line, with gaps between them):
    the longest path through each spanning tree, again and again, each time dropping the points it passed."""
    out = []
    if len(pts) < 3:
        return out
    pairs = np.array(sorted(cKDTree(pts).query_pairs(link)))
    if len(pairs) == 0:
        return out
    w = np.linalg.norm(pts[pairs[:, 0]] - pts[pairs[:, 1]], axis=1) + 1e-6
    G = coo_matrix((w, (pairs[:, 0], pairs[:, 1])), shape=(len(pts), len(pts))).tocsr()
    mst = minimum_spanning_tree(G)
    mst = (mst + mst.T).tocsr()
    alive = np.ones(len(pts), bool)
    _, lab = connected_components(mst, directed=False)
    for k in np.unique(lab):
        nodes = np.where(lab == k)[0]
        for _ in range(40):
            nodes = nodes[alive[nodes]]
            if len(nodes) < 3:
                break
            sub = mst[nodes][:, nodes]
            d0 = dijkstra(sub, indices=0)
            d0[np.isinf(d0)] = -1
            a = int(np.argmax(d0))
            da, pred = dijkstra(sub, indices=a, return_predecessors=True)
            da[np.isinf(da)] = -1
            b = int(np.argmax(da))
            if da[b] < minlen:
                break
            path = [b]
            while path[-1] != a:
                path.append(pred[path[-1]])
            gp = pts[nodes[path]]
            out.append(gp)
            alive[nodes[cKDTree(gp).query(pts[nodes])[0] < clear]] = False
    return out


def downsample(pts, cell):
    g = np.floor(pts / cell).astype(np.int64)
    _, inv = np.unique(g, axis=0, return_inverse=True)
    inv = inv.ravel()
    ds = np.zeros((inv.max() + 1, 3))
    np.add.at(ds, inv, pts)
    return ds / np.bincount(inv)[:, None]


# ------------------------------------------------------------------ shut lines

def shut_lines(surfs):
    lines = [(P, I) for name, P, N, I, _ in surfs if name.startswith(LINE_SURFACE)]
    if not lines:
        return [], None
    base = np.cumsum([0] + [len(p) for p, _ in lines])
    P = np.vstack([p for p, _ in lines])
    T = np.vstack([t + base[i] for i, (_, t) in enumerate(lines)])
    V = P[T]
    lab = tri_components(P, T)
    area = np.linalg.norm(np.cross(V[:, 1] - V[:, 0], V[:, 2] - V[:, 0]), axis=1) / 2
    pts = []
    flap = None
    for k in np.unique(lab):
        s = lab == k
        q = V[s].reshape(-1, 3)
        L = np.linalg.norm(np.ptp(q, 0))
        c = q.mean(0)
        # the fuel flap: a small ring on the side of the car
        if 0.06 < L < 0.3 and abs(c[0]) > 0.5 and s.sum() > 12:
            r = np.linalg.norm(q - c, axis=1)
            if r.min() > 0.25 * r.max():
                _, evec = np.linalg.eigh((q - c).T @ (q - c))
                n = evec[:, 0] * (1.0 if evec[0, 0] * c[0] >= 0 else -1.0)   # (its plane's normal, outwards)
                if flap is None or L > flap[1]:
                    flap = ([*c, float(r.mean())], L, [*n, 0.0])
                continue
        if area[s].sum() / max(L, 1e-6) > 0.008:
            continue   # not a line
        pts.append(V[s].mean(1))
    if not pts:
        return [], flap
    pts = np.vstack(pts)
    pts[:, 0] = np.abs(pts[:, 0])
    ds = downsample(pts, 0.005)
    pls = chains(ds, link=0.07, minlen=0.05, clear=0.012)
    return [simplify(p, 0.002) for p in pls], flap


def wheels_of():
    """From scripts/car_model.gd's PROFILES: each body's wheel [radius, rear axle d, front axle d] (d = -z), and
    whether it is a truck (no bumpers of that kind)."""
    src = open(os.path.join(ROOT, "scripts", "car_model.gd")).read()
    out = {}
    for m in re.finditer(r'"mesh": "res://assets/models/(car_\w+\.mesh)"(.*?)\n\t"', src, re.S):
        w = re.search(r'"wheel": \[([^\]]*)\]', m.group(2))
        if w:
            out[m.group(1)] = ([float(x) for x in w.group(1).split(",")], '"truck": true' in m.group(2))
    return out


def plane_cut(V, Nv, axis, value):
    """Points (and normals) where the plane coord[axis] = value crosses the triangles V."""
    s = V[:, :, axis] - value
    cut = (s > 0).any(1) & ~(s > 0).all(1)
    Vc, Nc, sc = V[cut], Nv[cut], s[cut]
    P_out, N_out = [], []
    for e0, e1 in ((0, 1), (1, 2), (2, 0)):
        a, b = sc[:, e0], sc[:, e1]
        m = (a > 0) != (b > 0)
        t = (a[m] / (a[m] - b[m]))[:, None]
        P_out.append(Vc[m, e0] + (Vc[m, e1] - Vc[m, e0]) * t)
        N_out.append(Nc[m, e0] + (Nc[m, e1] - Nc[m, e0]) * t)
    return np.vstack(P_out), np.vstack(N_out)


def seams(surfs, wheel, have):
    """The bumper seams the textures leave out (see the notes at the top), as polylines on the paint."""
    r, d_rear, d_front = wheel
    zf, zr, yc = -d_front, -d_rear, r
    paint = [(P, N, I) for name, P, N, I, _ in surfs if name.split("~")[0] == "paint"]
    if not paint:
        return []
    V = np.vstack([P[I] for P, N, I in paint])
    Nv = np.vstack([N[I] for P, N, I in paint])
    keep = V[:, :, 0].mean(1) > 0.0
    V, Nv = V[keep], Nv[keep]

    def lamp_low(kinds):
        pts = np.vstack([P for name, P, N, I, _ in surfs if name.split("~")[0] in kinds] or [np.zeros((0, 3))])
        pts = pts[pts[:, 0] > 0.0]
        if len(pts) < 4:
            return None
        outer = pts[pts[:, 0] > 0.55 * pts[:, 0].max()]
        return float(outer[:, 1].min())
    head_lo, tail_lo = lamp_low(("head", "headlens")), lamp_low(("tail",))
    reach = 0.85 * r   # (the seams stand this far out from the axles, just past the arches)
    cuts = []
    if head_lo is not None:
        yb = head_lo - 0.02
        cuts.append((2, zf - reach, lambda p, n: (p[:, 1] > yc + 0.3 * r) & (p[:, 1] < yb) & (n[:, 0] > 0.35)))
        cuts.append((1, yb, lambda p, n: p[:, 2] < zf - reach))
    if tail_lo is not None:
        yb = tail_lo - 0.025
        cuts.append((2, zr + reach, lambda p, n: (p[:, 1] > yc + 0.3 * r) & (p[:, 1] < yb) & (n[:, 0] > 0.35)))
        cuts.append((1, yb, lambda p, n: p[:, 2] > zr + reach))
    near = cKDTree(np.vstack(have)) if have else None
    out = []
    for axis, value, region in cuts:
        P, N = plane_cut(V, Nv, axis, value)
        m = region(P, N)
        if near is not None and m.any():
            m[m] = near.query(P[m])[0] > 0.03   # (a line is there already)
        P = P[m]
        if len(P) < 4:
            continue
        P = downsample(P, 0.004)
        for pl in chains(P, link=0.03, minlen=0.08, clear=0.01):
            out.append(simplify(pl, 0.002))
    return out


def pack(gaps, flap):
    segs = [[*a, 0.0, *b, 0.0] for pl in gaps for a, b in zip(pl[:-1], pl[1:])]
    if not segs and flap is None:
        return None
    S = np.array(segs) if segs else np.zeros((0, 8))
    margin = 0.02   # (a pixel this near a line along the car still finds it in its bin)
    z_lo = np.minimum(S[:, 2], S[:, 6]) - margin
    z_hi = np.maximum(S[:, 2], S[:, 6]) + margin
    z0 = float(z_lo.min()) if len(S) else 0.0
    z1 = float(z_hi.max()) if len(S) else 1.0
    per_m = NBINS / max(z1 - z0, 0.1)
    order, bins = [], [0]
    for b in range(NBINS):
        b0, b1 = z0 + b / per_m, z0 + (b + 1) / per_m
        order += [i for i in range(len(S)) if z_lo[i] < b1 and z_hi[i] > b0]
        bins.append(len(order))
    entry = {"z0": round(z0, 4), "bin": round(per_m, 5), "bins": bins,
             "seg": [[round(float(x), 4) for x in S[i]] for i in order]}
    if flap is not None:
        entry["flap"] = [round(float(x), 4) for x in flap[0] + flap[2]]
    return entry


# ------------------------------------------------------------------ main

def main():
    only = sys.argv[1:]
    data = json.load(open(OUT)) if os.path.exists(OUT) and only else {}
    wheel_data = wheels_of()
    for path in sorted(glob.glob(os.path.join(ROOT, "assets", "models", "car_*.mesh"))):
        name = os.path.basename(path)
        if name.endswith("_lq.mesh") or (only and not any(o in name for o in only)):
            continue
        key = "res://assets/models/" + name
        surfs = read_mesh(path)
        gaps, flap = shut_lines(surfs)
        added = []
        if name in wheel_data and not wheel_data[name][1]:
            added = seams(surfs, wheel_data[name][0], gaps)
        e = pack(gaps + added, flap)
        if e is None:
            data.pop(key, None)
        else:
            data[key] = e
        print("%-28s shut lines %2d (%3d segments)  seams added %d  flap %s" % (
            name, len(gaps), sum(len(g) - 1 for g in gaps), len(added), "yes" if flap else "no "))
    with open(OUT, "w") as f:
        json.dump(data, f, separators=(",", ":"), sort_keys=True)
    print("wrote", os.path.relpath(OUT, ROOT))


if __name__ == "__main__":
    main()
