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
weld() for the designer cars'.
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


if __name__ == "__main__":
    src, dst = sys.argv[1:3]
    g = next((float(a[5:]) for a in sys.argv[3:] if a.startswith("grid=")), 0.11)
    near = read_cpe2(src)
    res = {name: (p[i], nr[i]) for name, p, nr, i in near}
    surfs = weld([s[0] for s in near], res, g)
    write_cpe2(dst, surfs)
    print("wrote", dst, {k: len(i) // 3 for k, _, _, i in surfs})
