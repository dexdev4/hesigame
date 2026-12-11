#!/usr/bin/env python3
"""The light (far away) version of a car body: its vertices merged on a grid, keeping what the eye still sees from 20-60 m.

A plain grid merge (every surface on its own, every vertex of a cell to one point, the normals summed) broke what is thin or
sharp: the two skins of a wing or a mirror cap fell into the same cells and averaged their normals to garbage (a black
blade), a box's corners got averaged normals (the lorry's trailer shaded like a pillow), and two surfaces that met at an
edge each moved their side of it to a point of their own (gaps along every window). So here:

- it is the model's positions that are merged, each once, whichever surfaces and faces use it: what the model shares (the
  edge where the glass meets the paint, a hard edge) goes to one point, so nothing that was closed opens;
- a cell keeps a point per surface (a decal or a trim stays off the paint under it), per side (the points that face
  against the way most of the cell faces, the far skin of a wing, get their own) and per layer along that way;
- a point that takes in an edge stands on that edge, at the middle of the cell's run of it: at the middle of all its
  points, an edge across the cells became a staircase of 11 cm steps (the black trims round the wheel arches, a pillar
  beside the glass); it costs no triangle. That is the edge where two surfaces meet (paint and a trim, the glass) and the
  model's own open edge, where a surface ends without sharing its points (the paint tucked under a window's chrome
  strip, the lip of a wheel arch): both sides of a seam the model has not joined stand on it, so it stays shut (on the
  shared edge alone, the paint under Copperhead's side windows stood on its edge with the trim below and opened a slit
  under the glass). But a seam of a surface with itself (two runs of its triangles meeting without sharing points, the
  surface going on past the side) whose other side is in the same point closes by itself: where the point also has an
  edge with another surface, it does not pull the point off that edge (the lorry's cab, strips that meet so, pulled the
  paint 2 cm off the windscreen's side and opened a wedge by the glass). A triangle turned over only by its corners
  standing on the edge (the middle of its cells kept it) is laid the other way round with the one it folded into, two
  triangles over the same four points, so no seam opens;
- a thin piece (a roof rail, a wing's post, a mirror) keeps a point per way it faces (its top and its sides), and the
  number plate and the lamps (plate~, tail~, brake~) are merged only on a fine grid: a plate stays a plate; and an exhaust
  (its steel tip and the soot and bore in it, which the converter marks) on one TIP times finer: on the coarse grid a tip,
  a few centimetres across, fell into one or two cells and its dark bore into the steel, a solid silver stud (its pipe,
  whose end is inside the tip, stays a thin piece);
- the normals are summed only over corners that face the same way, so a hard edge stays hard;
- a triangle the merge turns over is left out (it would show its back), and the triangles a merge makes the same (many
  small ones of a flat patch) are drawn once.

    python3 tools/lq_weld.py NEAR.mesh OUT_lq.mesh [grid=0.11]

rebuilds a light version from a near CPE2 mesh (the lorry's, which is not a designer car); tools/convert_garage.py uses
weld() for the designer cars'. That command also mends the seams the merge leaves open round the lorry cab's windows
(close_seams, in CAB only: the designer cars never go through it).
"""
import struct
import sys

import numpy as np

EXACT = ("plate", "tail", "brake")   # (surfaces merged only on a fine grid)
LAMPS = EXACT + ("head", "headlens")   # (surfaces the game fits its far lamps and the plate to: their points keep to the shared edge)
THIN = 2.0   # (a piece less than THIN cells across both ways is thin)
TIP = 4.0   # (an exhaust is merged on a grid TIP times finer: open, its ring whole)
TAIL = 0.5   # (an exhaust's pieces: those of its marked corners this near the tail, metres, under THIN cells every way)
LAYER = 0.3   # (points of a cell this many cells apart along the way they face are two layers)
CAB = ((-1.5, 0.9, -11.2), (1.5, 2.9, -9.0))   # (the lorry's cab round its windows, lo and hi: where the command closes seams)


def _axis_class(n):
    """Which way each normal faces: 2 * its main axis, + 1 when it points down that axis."""
    a = np.argmax(np.abs(n), 1)
    return a * 2 + (n[np.arange(len(n)), a] < 0)


def _group_sum(g, x, n):
    return np.stack([np.bincount(g, weights=x[:, a], minlength=n) for a in range(x.shape[1])], 1)


def _pieces(tri, n):
    """Which piece (a run of triangles joined by shared corners) each of n points is in: the lowest point of it."""
    a = tri.reshape(-1)
    b = np.roll(tri, 1, axis=1).reshape(-1)
    lab = np.arange(n)
    while True:
        m = np.minimum(lab[a], lab[b])
        new = lab.copy()
        np.minimum.at(new, a, m)
        np.minimum.at(new, b, m)
        new = new[new[new]]
        if np.array_equal(new, lab):
            return lab
        lab = new


def weld(names, res, grid, fine=5, exhaust=None):
    """res: surface name -> (positions (n*3, 3), normals), a triangle's corners in turn. Gives [(name, P, N, idx)] for the
    surfaces that keep a triangle, in the order of names. The plate and the lamps are merged on a grid fine times finer, and
    the exhausts on one TIP times finer: exhaust, surface name -> whether each corner is an exhaust's (a piece with one is,
    where it is small and at the tail)."""
    names = list(names)
    P = np.concatenate([res[k][0] for k in names]).astype(np.float64)
    Nn = np.concatenate([res[k][1] for k in names]).astype(np.float64)
    Nn /= np.maximum(np.linalg.norm(Nn, axis=1, keepdims=True), 1e-9)
    S = np.concatenate([np.full(len(res[k][0]), i) for i, k in enumerate(names)])
    # the model's positions (exact to 0.05 mm), each merged once whichever surface or face uses it
    _, pu = np.unique(np.round(P * 20000).astype(np.int64), axis=0, return_inverse=True)
    pu = pu.reshape(-1)
    U = pu.max() + 1
    upos = _group_sum(pu, P, U) / np.bincount(pu, minlength=U)[:, None]
    # the way each position faces: its triangles' own normals, by their size (where a wing's skin meets the narrow end of
    # it, the skin's way)
    t = P.reshape(-1, 3, 3)
    fa = np.repeat(np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0]), 3, axis=0)
    # (a corner whose normal points against its triangle, as at the sharp trailing edge of a wing, takes the triangle's:
    # merged, that sliver can become a big triangle)
    Nn = np.where((np.sum(Nn * fa, 1) < 0)[:, None], fa / np.maximum(np.linalg.norm(fa, axis=1, keepdims=True), 1e-12), Nn)
    un = _group_sum(pu, fa, U)
    wt = np.bincount(pu, weights=np.linalg.norm(fa, axis=1), minlength=U)
    un /= np.maximum(np.linalg.norm(un, axis=1, keepdims=True), 1e-12)
    # how each position is merged: the plate and the lamps on a grid `fine` times finer (level 2), an exhaust's tip on one TIP
    # times finer (level 3), a thin piece (a roof rail, a wing's post, a mirror: under THIN cells across both ways) apart from
    # the rest (level 1)
    level = np.zeros(U, np.int64)
    rear = upos[:, 2].max()
    start = 0
    for i, k in enumerate(names):
        n = len(res[k][0])
        tu = pu[start:start + n].reshape(-1, 3)
        start += n
        if k.split("~")[0] in EXACT:
            level[tu.reshape(-1)] = 2
            continue
        lab = _pieces(tu, U)
        pts = np.unique(tu.reshape(-1))
        _, pc = np.unique(lab[pts], return_inverse=True)
        lo = np.full((pc.max() + 1, 3), np.inf)
        hi = np.full((pc.max() + 1, 3), -np.inf)
        np.minimum.at(lo, pc, upos[pts])
        np.maximum.at(hi, pc, upos[pts])
        thin = np.sort(hi - lo, 1)[:, 1] < THIN * grid
        level[pts[thin[pc]]] = np.maximum(level[pts[thin[pc]]], 1)
        if exhaust is not None and k in exhaust and np.any(exhaust[k]):   # (an exhaust: on its own fine grid)
            mark = np.zeros(U, bool)
            mark[tu.reshape(-1)[np.asarray(exhaust[k], bool)]] = True
            ex = np.zeros(len(lo), bool)
            ex[pc[mark[pts]]] = True
            ex &= (np.max(hi - lo, 1) < THIN * grid) & (hi[:, 2] > rear - TAIL)
            level[pts[ex[pc]]] = 3
    own = np.full(U, len(names))
    np.minimum.at(own, pu, S)
    # the positions of a cell (of the first surface that has them), and the way most of them face
    cell = np.round(upos / np.array([grid, grid, grid / fine, grid / TIP])[level][:, None]).astype(np.int64)
    _, gid = np.unique(np.concatenate([cell, level[:, None], own[:, None]], 1), axis=0, return_inverse=True)
    gid = gid.reshape(-1)
    G = gid.max() + 1
    M = _group_sum(gid, (wt[:, None, None] * un[:, :, None] * un[:, None, :]).reshape(-1, 9), G).reshape(-1, 3, 3)
    ax = _group_sum(gid, wt[:, None] * un, G) + np.array([0.0, 1e-9, 0.0])
    for _ in range(6):
        ax = np.einsum("gij,gj->gi", M, ax) + ax * 1e-6
        ax /= np.maximum(np.linalg.norm(ax, axis=1, keepdims=True), 1e-12)
    # ...those that face the other way (the far skin of a wing) get a point of their own; on a thin piece, or the plate,
    # each of the six ways it can face does (a rail keeps its top and its sides)
    side = np.where(level > 0, _axis_class(un), np.sum(un * ax[gid], 1) < -0.25)
    _, pc = np.unique(np.stack([gid, side], 1), axis=0, return_inverse=True)
    pc = pc.reshape(-1)
    # ...and of those, the ones that lie a layer apart along that way (a wing over the boot lid, a sill under a skirt)
    d = np.sum(upos * ax[gid], 1) / np.array([grid, grid, grid / fine, grid / TIP])[level]
    o = np.lexsort((d, pc))
    new = np.ones(U, bool)
    new[1:] = (pc[o][1:] != pc[o][:-1]) | (np.diff(d[o]) > LAYER)
    cl = np.empty(U, np.int64)
    cl[o] = np.cumsum(new) - 1
    C = cl.max() + 1
    cmid = _group_sum(cl, upos, C) / np.bincount(cl, minlength=C)[:, None]
    # ...but a point with a run of an edge in it stands on that edge (at the middle of its run), so the edge is a line
    # through the cells, not a staircase round them: the edge between two surfaces (positions two surfaces use), and the
    # model's open edge (positions on a side only one triangle has), so that both sides of a seam the model has not joined
    # stand on it. A point the plate or a lamp uses keeps to the shared edge alone (those surfaces stay as they were). An
    # open side that is a seam of the surface with itself, its other side in the same point, does not take a point that
    # has a shared edge off it.
    top = np.full(U, -1)
    np.maximum.at(top, pu, S)
    shared = (top != own) & (level == 0)
    tp = pu.reshape(-1, 3)
    sides, hs, ht = _open_sides(S, tp, upos)
    rim = np.zeros(U, bool)
    rim[sides.reshape(-1)] = True
    has = np.bincount(cl, weights=shared.astype(np.float64), minlength=C) > 0
    for j in range(2):
        a = sides[hs, j]
        inner = a[np.any(cl[tp[ht]] == cl[a][:, None], 1)]
        rim[inner[has[cl[inner]]]] = False
    lamp = np.array([k.split("~")[0] in LAMPS for k in names])
    lit = np.zeros(U, bool)
    lit[pu[lamp[S]]] = True
    lit = np.bincount(cl, weights=lit.astype(np.float64), minlength=C) > 0
    edge = shared | (rim & (level == 0) & ~lit[cl])
    ne = np.bincount(cl, weights=edge.astype(np.float64), minlength=C)
    cpos = np.where((ne > 0)[:, None], _group_sum(cl, upos * edge[:, None], C) / np.maximum(ne, 1.0)[:, None], cmid)
    # a vertex: a point and a surface, its normal the sum of its corners'; corners far off that (a hard edge, the corner
    # of a box) are vertices of their own, by the way they face
    vc = cl[pu]
    _, hid = np.unique(np.stack([S, vc], 1), axis=0, return_inverse=True)
    hid = hid.reshape(-1)
    hm = _group_sum(hid, Nn, hid.max() + 1)
    hm /= np.maximum(np.linalg.norm(hm, axis=1, keepdims=True), 1e-9)
    face = np.where(np.sum(Nn * hm[hid], 1) < 0.77, _axis_class(Nn) + 1, 0)
    _, vid = np.unique(np.stack([hid, face], 1), axis=0, return_inverse=True)
    vid = vid.reshape(-1)
    V = vid.max() + 1
    vn = _group_sum(vid, Nn, V)
    vn /= np.maximum(np.linalg.norm(vn, axis=1, keepdims=True), 1e-9)
    vpt = np.zeros(V, np.int64)
    vpt[vid] = vc
    out = []
    start = 0
    for i, k in enumerate(names):
        n = len(res[k][0])
        tri = vid[start:start + n].reshape(-1, 3)
        tc = vpt[tri]
        fs = fa[start:start + n:3]
        q = cpos[tc]   # (a triangle the merge turns over would show its back: it is left out, the fold it is in covers it)
        whole = (tc[:, 0] != tc[:, 1]) & (tc[:, 1] != tc[:, 2]) & (tc[:, 0] != tc[:, 2])
        ok = whole & (np.sum(np.cross(q[:, 1] - q[:, 0], q[:, 2] - q[:, 0]) * fs, 1) > 0)
        if not lamp[i]:   # (...but one only standing on an edge turned over, the middle of its cells kept, is turned back)
            q = cmid[tc]
            was = whole & ~ok & (np.sum(np.cross(q[:, 1] - q[:, 0], q[:, 2] - q[:, 0]) * fs, 1) > 0)
            if np.any(was):
                tri, tc, ok = _turn(tri, tc, ok, was, fs, cpos)
        start += n
        tri = tri[ok]
        tc = tc[ok]
        if len(tri) == 0:
            continue   # (a small part merged away to nothing)
        r = np.argmin(tc, 1)   # (the same triangle twice, turned round its corners, is drawn once)
        tc = np.stack([tc[np.arange(len(tc)), (r + j) % 3] for j in range(3)], 1)
        _, first = np.unique(tc, axis=0, return_index=True)
        tri = tri[np.sort(first)]
        used = np.unique(tri.reshape(-1))
        remap = np.full(V, -1, np.int64)
        remap[used] = np.arange(len(used))
        out.append((k, cpos[vpt[used]].astype(np.float32), vn[used].astype(np.float32), remap[tri].reshape(-1).astype(np.uint32)))
    return out


def _open_sides(S, tp, upos, probe=0.003, tol=0.0015, h=0.05):
    """S: each corner's surface, tp: each triangle's corners (positions), upos: the positions. Gives the sides only one
    triangle has (n, 2), and the pairs (side, triangle) where the side is a seam of its surface with itself: probe metres
    beyond the side, in its triangle's plane, lies within tol of that other triangle of the same surface."""
    tri = np.tile(np.arange(len(tp)), 3)
    sides = np.concatenate([tp[:, [0, 1]], tp[:, [1, 2]], tp[:, [2, 0]]])
    far = np.concatenate([tp[:, 2], tp[:, 0], tp[:, 1]])
    _, inv, uses = np.unique(np.sort(sides, 1), axis=0, return_inverse=True, return_counts=True)
    one = uses[inv.reshape(-1)] == 1
    sides, far, tri = sides[one], far[one], tri[one]
    a, b = upos[sides[:, 0]], upos[sides[:, 1]]
    e = b - a
    w = (a + b) / 2 - upos[far]
    w -= e * (np.sum(w * e, 1) / np.maximum(np.sum(e * e, 1), 1e-18))[:, None]
    pr = (a + b) / 2 + probe * w / np.maximum(np.linalg.norm(w, axis=1, keepdims=True), 1e-12)
    T = upos[tp]
    ts = S[::3]
    # (each triangle listed in the cells of a grid h that its box, grown by tol, touches; a probe looks in its own cell)
    lo = np.floor((T.min(1) - tol) / h).astype(np.int64)
    span = np.floor((T.max(1) + tol) / h).astype(np.int64) - lo + 1
    n = np.prod(span, 1)
    ti = np.repeat(np.arange(len(T)), n)
    k = np.arange(n.sum()) - np.repeat(np.cumsum(n) - n, n)
    cc = lo[ti] + np.stack([k % span[ti, 0], k // span[ti, 0] % span[ti, 1], k // (span[ti, 0] * span[ti, 1])], 1)
    key = np.array([1, 1 << 12, 1 << 24], np.int64)   # (12 bits a way: 200 m of cells)
    kt = (cc + 2048) @ key + ts[ti].astype(np.int64) * (1 << 36)
    kp = (np.floor(pr / h).astype(np.int64) + 2048) @ key + S[tri * 3].astype(np.int64) * (1 << 36)
    o = np.argsort(kt)
    kt = kt[o]
    first = np.searchsorted(kt, kp, "left")
    n = np.searchsorted(kt, kp, "right") - first
    pi = np.repeat(np.arange(len(pr)), n)
    tj = ti[o[np.repeat(first, n) + np.arange(n.sum()) - np.repeat(np.cumsum(n) - n, n)]]
    pi, tj = pi[tj != tri[pi]], tj[tj != tri[pi]]
    t = T[tj]
    nn = np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0])
    ln = np.linalg.norm(nn, axis=1)
    nn /= np.maximum(ln, 1e-18)[:, None]
    dp = np.sum((pr[pi] - t[:, 0]) * nn, 1)
    q = pr[pi] - dp[:, None] * nn
    ins = (np.abs(dp) < tol) & (ln > 1e-12)
    for j in range(3):
        u, v, z = t[:, j], t[:, (j + 1) % 3], t[:, (j + 2) % 3]
        m = np.cross(nn, v - u)
        m *= np.sign(np.sum((z - u) * m, 1))[:, None]
        m /= np.maximum(np.linalg.norm(m, axis=1, keepdims=True), 1e-18)
        ins &= np.sum((q - u) * m, 1) > -tol / 3
    return sides, pi[ins], tj[ins]


def _turn(tri, tc, ok, was, fs, cpos):
    """tri, tc: a surface's triangles (vertices, points), ok: those kept, was: those turned over only by standing on an
    edge, fs: their faces' own ways. Such a triangle (p, q, r) had its corner r carried over its side p-q, into the
    triangle beyond it (q, p, z): the two are laid the other way round, (p, z, r) and (z, q, r), when both then face the
    way the surface does. The points and the number of triangles stay; the surface is closed where it was."""
    tri = tri.tolist()
    tc = tc.tolist()
    ok = ok.tolist()
    way = (fs / np.maximum(np.linalg.norm(fs, axis=1, keepdims=True), 1e-12)).tolist()
    side = {}
    for t in range(len(tc)):
        if ok[t]:
            for j in range(3):
                side[(tc[t][j], tc[t][(j + 1) % 3])] = t

    def faces(c, w):
        a, b, d = cpos[c[0]], cpos[c[1]], cpos[c[2]]
        return float(np.dot(np.cross(b - a, d - a), w)) > 0

    for t in np.nonzero(was)[0]:
        for j in range(3):
            p, q, r = tc[t][j], tc[t][(j + 1) % 3], tc[t][(j + 2) % 3]
            u = side.get((q, p))
            if u is None:
                continue
            ju = tc[u].index(q)
            z = tc[u][(ju + 2) % 3]
            w = np.add(way[t], way[u])
            if z in (p, q, r) or not (faces((p, z, r), w) and faces((z, q, r), w)):
                continue
            vz = tri[u][(ju + 2) % 3]
            for m in range(3):
                side.pop((tc[u][m], tc[u][(m + 1) % 3]), None)
            tri[u], tc[u] = [tri[t][j], vz, tri[t][(j + 2) % 3]], [p, z, r]
            tri[t], tc[t] = [vz, tri[t][(j + 1) % 3], tri[t][(j + 2) % 3]], [z, q, r]
            ok[t] = True
            way[t] = way[u] = list(w / max(np.linalg.norm(w), 1e-12))
            for s in (t, u):
                for m in range(3):
                    side[(tc[s][m], tc[s][(m + 1) % 3])] = s
            break
    return np.array(tri, np.int64).reshape(-1, 3), np.array(tc, np.int64).reshape(-1, 3), np.array(ok, bool)


def read_cpe2(path):
    """A CPE2 mesh as [(name, P, N, idx)]."""
    d = open(path, "rb").read()
    assert d[:4] == b"CPE2", path
    o = 4
    n = struct.unpack_from("<I", d, o)[0]
    o += 4
    out = []
    for _ in range(n):
        ln = struct.unpack_from("<I", d, o)[0]
        name = d[o + 4:o + 4 + ln].decode()
        o += 4 + ln
        nv = struct.unpack_from("<I", d, o)[0]
        o += 4
        p = np.frombuffer(d, np.float32, nv * 3, o).reshape(-1, 3)
        o += nv * 12
        nr = np.frombuffer(d, np.float32, nv * 3, o).reshape(-1, 3)
        o += nv * 12
        ni = struct.unpack_from("<I", d, o)[0]
        o += 4
        out.append((name, p, nr, np.frombuffer(d, np.uint32, ni, o).astype(np.int64)))
        o += ni * 4
    return out


def write_cpe2(path, surfs):
    with open(path, "wb") as f:
        f.write(b"CPE2" + struct.pack("<I", len(surfs)))
        for k, vp, vn, idx in surfs:
            nb = k.encode()
            f.write(struct.pack("<I", len(nb)) + nb + struct.pack("<I", len(vp)) + vp.astype(np.float32).tobytes()
                    + vn.astype(np.float32).tobytes() + struct.pack("<I", len(idx)) + idx.astype(np.uint32).tobytes())


def _ears(poly):
    """A simple polygon's triangles (ear clipping): poly, its corners (n, 2) anticlockwise; gives (i, j, k) anticlockwise."""
    def turn(o, a, b):
        return (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0])
    idx = list(range(len(poly)))
    out = []
    while len(idx) > 3:
        n = len(idx)
        ear = None
        for m in range(n):
            a, b, c = poly[idx[m - 1]], poly[idx[m]], poly[idx[(m + 1) % n]]
            if turn(a, b, c) <= 1e-12:
                continue
            if not any(turn(a, b, poly[q]) > 1e-12 and turn(b, c, poly[q]) > 1e-12 and turn(c, a, poly[q]) > 1e-12
                       for q in idx if q not in (idx[m - 1], idx[m], idx[(m + 1) % n])):
                ear = m
                break
        if ear is None:   # (none convex and empty, a flat run: the most convex corner goes)
            ear = max(range(n), key=lambda m: turn(poly[idx[m - 1]], poly[idx[m]], poly[idx[(m + 1) % n]]))
        out.append((idx[ear - 1], idx[ear], idx[(ear + 1) % n]))
        idx.pop(ear)
    out.append(tuple(idx))
    return out


def close_seams(surfs, lo, hi, kinds=("paint", "glass", "gloss"), tol=0.003, max_area=0.03, flat=0.01, span=0.5, back=0.002):
    """The see-through gaps the merge leaves in a box (lo, hi) mended, on the surfaces `kinds`: surfs [(name, P, N, idx)] as
    weld() gives them; gives them so, with triangles added. The lorry's cab is made of strips that meet without sharing
    points, and merged its seams opened round the windows: a triangle 15 cm across above each side window's front, slits
    between the windscreen and the paint. So, in three steps:

    - a point of an open side that lies on another open side (within tol, a T where two strips meet) splits the triangle
      of that side in two there, so both sides of the seam have the same points;
    - a loop of open sides that is a hole (round it, the faces turn the right way) is filled, ear by ear, in the plane of
      the faces round it, each new triangle of the surface across its longest side on the hole;
    - what is still open (where two layers of the strips overlap, with gaps between them, open sides cross) gets a patch
      `back` metres behind it: each run of joined open sides, in parts no longer than `span` that lie within `flat` of a
      plane, the hull of its points, of the surface most of its sides are. Seen through a gap it is that surface; where
      the skin is whole it is hidden behind it.

    Every new corner faces the way its triangle does: one taken from a layer turned the other way lit the triangle
    inside out (a white speck by day at the foot of the windscreen).

    Lorry: 4418 -> 4578 triangles. Over 61 views, where the near model is solid the light one was see-through on
    16,200 cm2, 14,700 of them round the cab above 1 m; now on 2,500 and 1,200, the rest under and behind the cab, none
    left over 1 cm wide by the glass."""
    from collections import defaultdict
    from scipy.spatial import ConvexHull
    lo, hi = np.asarray(lo, np.float64), np.asarray(hi, np.float64)
    names = [k for k, _, _, _ in surfs]
    work = [k.split("~")[0] in kinds for k in names]
    P = [np.asarray(p, np.float64) for _, p, _, _ in surfs]
    N = [list(np.asarray(nr, np.float64)) for _, _, nr, _ in surfs]
    V = [list(p) for p in P]
    key = {}   # (the points: positions to 0.01 mm, whichever surface has them)
    pts = []
    pid = []
    for p in P:
        ids = []
        for q in p:
            k = tuple(np.round(q * 1e5).astype(np.int64))
            if k not in key:
                key[k] = len(pts)
                pts.append(q)
            ids.append(key[k])
        pid.append(ids)
    pts = np.array(pts)
    inbox = np.all((pts >= lo) & (pts <= hi), 1)
    at = [defaultdict(list) for _ in surfs]   # (each surface's vertices at a point)
    for si, ids in enumerate(pid):
        for v, q in enumerate(ids):
            at[si][q].append(v)
    tri = []   # [surface, points, vertices] of the surfaces worked on; the others' only count for which sides are open
    rest = []
    for si, (_, _, _, idx) in enumerate(surfs):
        for t in np.asarray(idx, np.int64).reshape(-1, 3):
            (tri if work[si] else rest).append([si, [pid[si][v] for v in t], [int(v) for v in t]])

    def vertex(si, q, nrm):
        """A vertex of surface si at point q: its own there that faces most like nrm, or, if none faces nrm's way (where a
        layer of the strips is turned the other way), a new one facing so."""
        best = max(at[si][q], key=lambda v: float(np.dot(N[si][v], nrm)), default=None)
        if best is not None and float(np.dot(N[si][best], nrm)) > 0:
            return best
        V[si].append(pts[q])
        N[si].append(nrm / max(np.linalg.norm(nrm), 1e-18))
        at[si][q].append(len(V[si]) - 1)
        return len(V[si]) - 1

    def open_sides():
        uses = defaultdict(int)
        side = {}
        for t in rest + tri:
            q = t[1]
            if len(set(q)) < 3:
                continue
            for j in range(3):
                uses[(min(q[j], q[j - 2]), max(q[j], q[j - 2]))] += 1
        for ti, (_, q, _) in enumerate(tri):
            if len(set(q)) == 3:
                for j in range(3):
                    side[(q[j], q[(j + 1) % 3])] = (ti, j)
        return [(a, b) for (a, b) in side if uses[(min(a, b), max(a, b))] == 1 and inbox[a] and inbox[b]], side

    # 1. the Ts
    was = {}   # (each piece of a split triangle: which way the triangle it came from faced)
    for _ in range(20):
        sides, side = open_sides()
        ends = np.array(sorted({q for e in sides for q in e}), np.int64)
        if len(ends) == 0:
            break
        E = pts[ends]
        done = set()
        for a, b in sides:
            ti, j = side[(a, b)]
            ab = pts[b] - pts[a]
            ln = float(np.linalg.norm(ab))
            if ti in done or ln < 1e-5:
                continue
            t = (E - pts[a]) @ ab / (ln * ln)
            off = np.linalg.norm(E - (pts[a] + t[:, None] * ab), axis=1)
            on = (t * ln > 0.004) & ((1 - t) * ln > 0.004) & (off < min(tol, 0.1 * ln))
            if not on.any():
                continue
            k = int(np.argmin(np.where(on, t, np.inf)))
            si, q, vv = tri[ti]
            c = q[(j + 2) % 3]
            was[ti] = was.get(ti, np.cross(pts[q[1]] - pts[q[0]], pts[q[2]] - pts[q[0]]))
            m = vertex(si, int(ends[k]), (1 - t[k]) * np.asarray(N[si][vv[j]]) + t[k] * np.asarray(N[si][vv[(j + 1) % 3]]))
            tri[ti] = [si, [q[j], int(ends[k]), c], [vv[j], m, vv[(j + 2) % 3]]]
            tri.append([si, [int(ends[k]), q[(j + 1) % 3], c], [m, vv[(j + 1) % 3], vv[(j + 2) % 3]]])
            was[len(tri) - 1] = was[ti]
            done.update((ti, len(tri) - 1))
        if not done:
            break

    def faces():
        fn = [np.cross(pts[q[1]] - pts[q[0]], pts[q[2]] - pts[q[0]]) for _, q, _ in tri]
        pn = np.zeros_like(pts)
        for f, (_, q, _) in zip(fn, tri):
            for p in q:
                pn[p] += f
        return fn, pn

    # 2. the holes: loops of open sides, followed with the hole on the right (the sharpest right turn where two meet)
    sides, side = open_sides()
    fn, pn = faces()
    nxt = defaultdict(list)
    for a, b in sides:
        nxt[a].append(b)
    used = set()
    for a0, b0 in sides:
        if (a0, b0) in used:
            continue
        loop, e = [a0], (a0, b0)
        while len(loop) <= 80:
            used.add(e)
            loop.append(e[1])
            if e[1] == a0:
                break
            v, din = e[1], pts[e[1]] - pts[e[0]]
            cand = [w for w in nxt[v] if (v, w) not in used]
            if not cand:
                break
            e = (v, min(cand, key=lambda w: np.arctan2(np.dot(np.cross(din, pts[w] - pts[v]), pn[v]), np.dot(din, pts[w] - pts[v]))))
        if loop[-1] != a0 or len(loop) < 4:
            continue
        loop = loop[-2::-1]   # (the hole's sides run round it as its faces' do: the filling runs the other way)
        n = sum(fn[side[(loop[(i + 1) % len(loop)], loop[i])][0]] / max(np.linalg.norm(fn[side[(loop[(i + 1) % len(loop)], loop[i])][0]]), 1e-18)
                for i in range(len(loop)))
        n /= max(np.linalg.norm(n), 1e-18)
        e1 = np.cross(n, (0.0, 1.0, 0.0) if abs(n[1]) < 0.9 else (1.0, 0.0, 0.0))
        e1 /= np.linalg.norm(e1)
        e2 = np.cross(n, e1)
        poly = [(float(pts[q] @ e1), float(pts[q] @ e2)) for q in loop]
        area = sum(poly[i - 1][0] * poly[i][1] - poly[i][0] * poly[i - 1][1] for i in range(len(poly))) / 2
        if not 1e-7 < area <= max_area:
            continue
        for i, j, k in _ears(poly):
            a, b, c = loop[i], loop[j], loop[k]
            f = np.cross(pts[b] - pts[a], pts[c] - pts[a])
            if np.linalg.norm(f) < 2e-6 or f @ n <= 0:
                continue
            ls = [(float(np.linalg.norm(pts[y] - pts[x])), side[(y, x)][0]) for x, y in ((a, b), (b, c), (c, a)) if (y, x) in side]
            si = tri[max(ls)[1]][0] if ls else tri[side[(loop[1], loop[0])][0]][0]
            tri.append([si, [a, b, c], [vertex(si, q, f) for q in (a, b, c)]])

    # 3. patches behind what is still open
    sides, side = open_sides()
    fn, pn = faces()
    root = {}

    def find(x):
        while root.get(x, x) != x:
            x = root[x]
        return x
    for a, b in sides:
        ra, rb = find(a), find(b)
        if ra != rb:
            root[ra] = rb
    runs = defaultdict(list)
    for a, b in sides:
        runs[find(a)].append((a, b))
    patches = []

    def patch(es, depth=0):
        qs = sorted({q for e in es for q in e})
        if len(qs) < 3:
            return
        X = pts[qs]
        c = X.mean(0)
        way = np.zeros(3)
        by = defaultdict(float)
        for a, b in es:
            ln = float(np.linalg.norm(pts[b] - pts[a]))
            ti = side[(a, b)][0]
            way += fn[ti] / max(np.linalg.norm(fn[ti]), 1e-18) * ln
            by[tri[ti][0]] += ln
        _, _, ax = np.linalg.svd(X - c)
        n = ax[2] if ax[2] @ way >= 0 else -ax[2]
        if np.abs((X - c) @ n).max() > flat or np.ptp((X - c) @ ax[0]) > span:
            if depth < 6 and len(es) > 1:   # (in two along its length, each a little over the middle)
                mid = np.array([(pts[a] + pts[b]) @ ax[0] / 2 for a, b in es])
                m = float(np.median(mid))
                patch([e for e, x in zip(es, mid) if x <= m + 0.03], depth + 1)
                patch([e for e, x in zip(es, mid) if x > m - 0.03], depth + 1)
            return
        try:
            h = ConvexHull(np.stack([(X - c) @ ax[0], (X - c) @ np.cross(n, ax[0])], 1)).vertices   # (anticlockwise)
        except Exception:
            return
        patches.append((max(by, key=by.get), [qs[k] for k in h], n))
    for es in runs.values():
        patch(es)
    for si, ring, n in patches:
        base = len(V[si])
        for q in ring:
            V[si].append(pts[q] - n * back)
            N[si].append(pn[q] / max(np.linalg.norm(pn[q]), 1e-18) if pn[q] @ n > 0 else n)
        for k in range(1, len(ring) - 1):
            tri.append([si, None, [base, base + k, base + k + 1]])
    # a piece of a split triangle folded over (its point off the side, on the far side of a sliver's third corner) faces
    # against its corners, which lit it inside out: it is turned round (once all is done, which it changes nothing of)
    for ti, f in was.items():
        si, q, vv = tri[ti]
        if np.cross(pts[q[1]] - pts[q[0]], pts[q[2]] - pts[q[0]]) @ f < 0:
            tri[ti] = [si, [q[1], q[0], q[2]], [vv[1], vv[0], vv[2]]]
    out = []
    for si, (k, _, _, idx) in enumerate(surfs):
        if work[si]:
            idx = np.array([v for s, _, vv in tri if s == si for v in vv], np.int64)
        out.append((k, np.array(V[si], np.float32), np.array(N[si], np.float32), np.asarray(idx).astype(np.uint32)))
    return out


if __name__ == "__main__":
    src, dst = sys.argv[1:3]
    g = next((float(a[5:]) for a in sys.argv[3:] if a.startswith("grid=")), 0.11)
    near = read_cpe2(src)
    res = {name: (p[i], nr[i]) for name, p, nr, i in near}
    surfs = close_seams(weld([s[0] for s in near], res, g), *CAB)   # (the lorry's: see close_seams)
    write_cpe2(dst, surfs)
    print("wrote", dst, {k: len(i) // 3 for k, _, _, i in surfs})
