"""IG-cut-known-answer: BCB on two axis-aligned boxes joined by chimera-cut, against the closed form of every number.

Main deck: G = block 1, [0, 2]^3, 8^3 cells of 0.25, faces extrapolation; H = block 2, 5^3 cells of 0.1875, x in
[0.5625, 1.5] (its x-max face ON G's node plane x = 1.5), y in [0.59375, 1.53125], z in [0.53125, 1.46875], every face
chimera-cut. H is finer: it owns the overlap and cuts G. Expected: PAIRS "2 1 0.75 0"; 82 cut cells (20 of open
fraction 1, behind the face on G's plane: the pieces of a face on a node plane go to the cell outside H), 18 retired,
42 groups (the small cell (k, j, i) first, the partner of the largest score), 382 pieces, 171 faces (42 closed),
150 records 105 (300 ghost cells; donors per ghost 1:2 2:32 3:18 4:97 6:41 7:16 8:94), 18 retired cells (4 donors on
6 of them, 8 on 12); sum of V_open 0.738525390625, volume removed 0.823974609375 = V(G n H).
KAT-106 deck: G = block 1 [0, 1.5] x [0, 1]^2, 6 x 4 x 4 cells of 0.25, x-max face chimera-cut, the others walls;
H = block 2 [0.9, 1.9] x [0, 1]^2, 5^3 cells of 0.2, x-min face chimera-cut, the others walls (y, z = 0, 1: the
common boundary of the two blocks). Expected: PAIRS "2 1 0.8 0"; 16 cut cells of open fraction 0.6, no group, 32
retired; 56 faces (16 closed, the others of open area 0.0375, the wall facelets of the cut cells among them), 64
pieces, 25 records 105 (donors per ghost 2:8 4:24 8:18), 16 records 106 (8 donors each, the second layer reading H's
ghost layer across its x-max face), 32 retired cells (8 donors each); sum of V_open 0.15, volume removed 0.6.
Every number of cut.txt and of the 105/106 records is compared with the closed form of box intersections and of
trilinear weights on the cell centres (computed here): integers exactly, reals at the measured agreement x 100
(volumes 2.3e-13 V, open face vectors 2.2e-13 h_G^2, piece vectors 4e-13 h_H^2, positions 1.2e-11 h, weights 5.6e-13,
the PAIRS ratio of two cube roots 1e-13 relative). The orders of the file are checked line by line; line 2 is the
rule of the snap with the pair's ru and snap as the [LOG] line prints them (1 and 1e-12 h_H), under 200 characters.
Also: scripts/check-cut.py passes on both decks; a copy of the main deck's cut.txt with one open face vector scaled by
1.001 fails it; the main deck at 4 threads writes the same bc.txt and cut.txt as at 1 thread; the main deck with a gas
and a condensed-dispersed phase on both blocks writes gas-cut.txt and particles-cut.txt equal to each other and to
the one-phase cut.txt.

Usage: python3 -B check_cut_kat.py <ATLAS.sh>
"""
import itertools
import math
import os
import shutil
import subprocess
import sys

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
import cut_decks as cd   # noqa: E402

PHASE_PARTICLES = 'condensed-dispersed phase\ndummy 2\n'
PHASE_GAS2 = 'ideal-gas phase\ndummy 10.0\n'
AXES = ((-1, 0, 0), (1, 0, 0), (0, -1, 0), (0, 1, 0), (0, 0, -1), (0, 0, 1))

nfail = 0


def check(ok, what):
    global nfail
    if not ok:
        nfail += 1
        print('  FAIL: ' + what)


def cover1(lo, hi, a, b):
    return max(0.0, min(hi, b) - max(lo, a))


def kji(c):
    return (c[2], c[1], c[0])


class Boxes:
    """Closed form of the cut of box G (G0, nG cells of hG) by box H (H0, nH cells of hH); f105 / f106 = the faces of H
    and of G declared chimera-cut (ATLAS's numbers 1..6 = i-, i+, j-, j+, k-, k+)"""

    def __init__(self, G0, nG, hG, H0, nH, hH, f105, f106):
        self.G0, self.nG, self.hG = G0, nG, hG
        self.H0, self.nH, self.hH = H0, nH, hH
        self.H1 = tuple(H0[a] + nH[a] * hH for a in range(3))
        self.V = hG ** 3
        V = self.V
        self.frac, self.vopen, self.xopen, self.cls = {}, {}, {}, {}
        for c in itertools.product(*(range(1, n + 1) for n in nG)):
            lo, hi = self.cell(c)
            cov = [cover1(lo[a], hi[a], H0[a], self.H1[a]) for a in range(3)]
            vc = cov[0] * cov[1] * cov[2]
            vo = V - vc
            self.frac[c] = vo / V
            self.vopen[c] = vo
            cen = [0.5 * (lo[a] + hi[a]) for a in range(3)]
            if vc > 0:
                ccov = [0.5 * (max(lo[a], H0[a]) + min(hi[a], self.H1[a])) for a in range(3)]
                self.xopen[c] = tuple((V * cen[a] - vc * ccov[a]) / vo for a in range(3)) if vo > 0 else tuple(cen)
            else:
                self.xopen[c] = tuple(cen)
        # pieces: the facelets of H's chimera-cut faces clipped by G's cells
        self.pieces = []          # (H cell, H face, (m, n), G cell, S, x)
        for f in f105:
            ax = (f - 1) // 2
            o1, o2 = [a for a in range(3) if a != ax]
            p = H0[ax] if f % 2 == 1 else self.H1[ax]
            sgn = -1.0 if f % 2 == 1 else 1.0
            q = (p - G0[ax]) / hG
            if abs(q - round(q)) < 1e-12:
                gax = int(round(q)) + (1 if sgn > 0 else 0)
            else:
                gax = int(math.floor(q)) + 1
            for n in range(1, nH[o2] + 1):
                for m in range(1, nH[o1] + 1):
                    lo1, hi1 = H0[o1] + (m - 1) * hH, H0[o1] + m * hH
                    lo2, hi2 = H0[o2] + (n - 1) * hH, H0[o2] + n * hH
                    hc = [0, 0, 0]
                    hc[ax] = 1 if f % 2 == 1 else nH[ax]
                    hc[o1], hc[o2] = m, n
                    cells = []
                    for c2 in range(1, nG[o2] + 1):
                        for c1 in range(1, nG[o1] + 1):
                            a1 = cover1(lo1, hi1, G0[o1] + (c1 - 1) * hG, G0[o1] + c1 * hG)
                            a2 = cover1(lo2, hi2, G0[o2] + (c2 - 1) * hG, G0[o2] + c2 * hG)
                            if a1 * a2 <= 0:
                                continue
                            gc = [0, 0, 0]
                            gc[ax], gc[o1], gc[o2] = gax, c1, c2
                            S = [0.0, 0.0, 0.0]
                            S[ax] = sgn * a1 * a2
                            x = [0.0, 0.0, 0.0]
                            x[ax] = p
                            x[o1] = max(lo1, G0[o1] + (c1 - 1) * hG) + 0.5 * a1
                            x[o2] = max(lo2, G0[o2] + (c2 - 1) * hG) + 0.5 * a2
                            cells.append((tuple(gc), tuple(S), tuple(x)))
                    for gc, S, x in sorted(cells, key=lambda t: kji(t[0])):
                        self.pieces.append((tuple(hc), f, (m, n), gc, S, x))
        held = {pc[3] for pc in self.pieces}
        for c, o in self.frac.items():
            if o <= 1e-13 and c not in held:
                self.cls[c] = 2
            elif c in held or o < 1 - 1e-12:
                self.cls[c] = 1
            else:
                self.cls[c] = 0
        # merging: small = cut with open fraction below 0.5 - 1e-12, (k, j, i) order; partner = the free face
        # neighbour of open fraction 0.5 - 1e-12 or more of the largest score (centre - open centroid) . pieces
        psum = {}
        for pc in self.pieces:
            s = psum.get(pc[3], (0.0, 0.0, 0.0))
            psum[pc[3]] = tuple(s[a] + pc[4][a] for a in range(3))
        small = sorted([c for c, v in self.cls.items() if v == 1 and self.frac[c] < 0.5 - 1e-12], key=kji)
        taken, self.partner, self.margin = set(), {}, 1.0
        for c in small:
            best, bs, scores = None, -math.inf, []
            for d in AXES:
                nb = (c[0] + d[0], c[1] + d[1], c[2] + d[2])
                if nb not in self.cls or self.cls[nb] == 2 or self.frac[nb] < 0.5 - 1e-12 or nb in taken:
                    continue
                cen = self.centre(nb)
                s = sum((cen[a] - self.xopen[c][a]) * psum.get(c, (0, 0, 0))[a] for a in range(3))
                scores.append(s)
                if best is None or s > bs + 1e-9 * abs(bs):
                    best, bs = nb, s
            assert best is not None
            scores.sort(reverse=True)
            if len(scores) > 1:
                self.margin = min(self.margin, (scores[0] - scores[1]) / abs(scores[0]))
            taken.add(best)
            self.partner[c] = best
        self.holder = {}
        for c, p in self.partner.items():
            h = min(c, p, key=kji)
            self.holder[c] = self.holder[p] = h

    def cell(self, c):
        lo = tuple(self.G0[a] + (c[a] - 1) * self.hG for a in range(3))
        return lo, tuple(lo[a] + self.hG for a in range(3))

    def centre(self, c):
        return tuple(self.G0[a] + (c[a] - 0.5) * self.hG for a in range(3))

    def faces(self):
        """FACES: (d, i, j, k) -> (open vector, point), in (d, k, j, i) order"""
        out = {}
        nG, hG, G0, H0, H1 = self.nG, self.hG, self.G0, self.H0, self.H1
        for d in range(3):
            o1, o2 = [a for a in range(3) if a != d]
            for kk in range(1, nG[2] + 1 + (1 if d == 2 else 0)):
                for jj in range(1, nG[1] + 1 + (1 if d == 1 else 0)):
                    for ii in range(1, nG[0] + 1 + (1 if d == 0 else 0)):
                        idx = [ii, jj, kk]
                        idx[d] -= 1
                        lo_c = list(idx)
                        hi_c = list(idx)
                        hi_c[d] += 1
                        cells = [self.cls[tuple(c)] for c in (lo_c, hi_c) if 1 <= c[d] <= nG[d]]
                        p = G0[d] + idx[d] * hG
                        r1 = (G0[o1] + (idx[o1] - 1) * hG, G0[o1] + idx[o1] * hG)
                        r2 = (G0[o2] + (idx[o2] - 1) * hG, G0[o2] + idx[o2] * hG)
                        A = hG * hG
                        if H0[d] <= p <= H1[d]:
                            a1 = cover1(r1[0], r1[1], H0[o1], H1[o1])
                            a2 = cover1(r2[0], r2[1], H0[o2], H1[o2])
                        else:
                            a1 = a2 = 0.0
                        acov = a1 * a2
                        listed = (1 in cells and acov > 1e-12 * A) or (2 in cells and any(c in (0, 1) for c in cells))
                        if not listed:
                            continue
                        mid = [0.0, 0.0, 0.0]
                        mid[d], mid[o1], mid[o2] = p, 0.5 * (r1[0] + r1[1]), 0.5 * (r2[0] + r2[1])
                        S = [0.0, 0.0, 0.0]
                        if 2 in cells or A - acov < 1e-13 * A:
                            out[(d + 1, idx[0], idx[1], idx[2])] = (tuple(S), tuple(mid))
                            continue
                        S[d] = A - acov
                        cc = [0.0, 0.0, 0.0]
                        cc[o1] = 0.5 * (max(r1[0], H0[o1]) + min(r1[1], H1[o1]))
                        cc[o2] = 0.5 * (max(r2[0], H0[o2]) + min(r2[1], H1[o2]))
                        x = list(mid)
                        for a in (o1, o2):
                            x[a] = (A * mid[a] - acov * cc[a]) / (A - acov)
                        out[(d + 1, idx[0], idx[1], idx[2])] = (tuple(S), tuple(x))
        return out

    @staticmethod
    def tri(x, base, h):
        t = (x - (base + 0.5 * h)) / h
        i0 = int(math.floor(t))
        s = t - i0
        if abs(s) < 1e-12:
            s = 0.0
        if abs(s - 1) < 1e-12:
            s, i0 = 0.0, i0 + 1
        return i0 + 1, s

    def trilinear(self, x, base, h):
        parts = [self.tri(x[a], base[a], h) for a in range(3)]
        w = {}
        for a, b, c in itertools.product((0, 1), repeat=3):
            wt = ((1 - parts[0][1]) if a == 0 else parts[0][1]) * ((1 - parts[1][1]) if b == 0 else parts[1][1]) * \
                 ((1 - parts[2][1]) if c == 0 else parts[2][1])
            if wt > 0:
                key = (parts[0][0] + a, parts[1][0] + b, parts[2][0] + c)
                w[key] = w.get(key, 0.0) + wt
        return w

    def owner_fill(self, x):
        """trilinear on H's centres, edge and corner ghost cells dropped, renormalised"""
        w = {}
        for key, v in self.trilinear(x, self.H0, self.hH).items():
            out = sum(1 for a in range(3) if not 1 <= key[a] <= self.nH[a])
            if out >= 2 or any(key[a] < 0 or key[a] > self.nH[a] + 1 for a in range(3)):
                continue
            w[key] = v
        s = sum(w.values())
        return {k: v / s for k, v in w.items()}

    def cut_fill(self, x):
        """trilinear on G's centres, cells outside G's interior and retired cells dropped, a group at its holder"""
        w = {}
        for key, v in self.trilinear(x, self.G0, self.hG).items():
            if self.cls.get(key, 2) == 2:
                continue
            h = self.holder.get(key, key)
            w[h] = w.get(h, 0.0) + v
        s = sum(w.values())
        return {k: v / s for k, v in w.items()}

    def ghost_centre(self, base, n, h, f, m, nn, layer):
        ax = (f - 1) // 2
        o1, o2 = [a for a in range(3) if a != ax]
        x = [0.0, 0.0, 0.0]
        x[o1] = base[o1] + (m - 0.5) * h
        x[o2] = base[o2] + (nn - 0.5) * h
        x[ax] = base[ax] - (layer - 0.5) * h if f % 2 == 1 else base[ax] + (n[ax] + layer - 0.5) * h
        return tuple(x)


def compare_deck(tag, out, cf, expect):
    """cut.txt and the 105/106 records of a run against the closed form cf"""
    cut = cd.read_cut(os.path.join(out, 'cut.txt'))
    check(not cut['errors'], tag + ': cut.txt grammar: ' + '; '.join(cut['errors']))
    if cut['errors']:
        return
    hG, hH, V = cf.hG, cf.hH, cf.V
    # PAIRS
    check(len(cut['PAIRS']) == 1, tag + ': PAIRS %d' % len(cut['PAIRS']))
    t = cut['PAIRS'][0]
    check([int(t[0]), int(t[1]), int(t[3])] == [2, 1, 0], tag + ': PAIRS %s' % ' '.join(t))
    check(abs(float(t[2]) - expect['ratio']) <= 1e-13 * expect['ratio'], tag + ': PAIRS ratio %s' % t[2])
    # CELLS, in (block, k, j, i) order
    exp_cells = []
    gid = {}
    for n_, h in enumerate(sorted(set(cf.holder.values()), key=kji), 1):
        gid[h] = n_
    for c in sorted(cf.cls, key=kji):
        k = cf.cls[c]
        g = gid.get(cf.holder.get(c), 0)
        if k == 0 and g == 0:
            continue
        v = cf.vopen[c] if k == 1 else (0.0 if k == 2 else V)
        x = cf.xopen[c] if k == 1 else cf.centre(c)
        exp_cells.append((c, k, g, v, x))
    got = [((int(r[1]), int(r[2]), int(r[3])), int(r[4]), int(r[5]), float(r[6]), tuple(float(q) for q in r[7:10]))
           for r in cut['CELLS'] if int(r[0]) == 1]
    check(len(got) == len(cut['CELLS']), tag + ': CELLS of a block other than 1')
    check([e[:3] for e in got] == [e[:3] for e in exp_cells],
          tag + ': CELLS cells, classes or groups differ from the closed form (%d lines, %d expected)'
          % (len(got), len(exp_cells)))
    dv = max((abs(a[3] - b[3]) / V for a, b in zip(got, exp_cells)), default=0.0)
    dx = max((max(abs(a[4][q] - b[4][q]) for q in range(3)) / hG for a, b in zip(got, exp_cells)), default=0.0)
    meas = {'V_open': dv, 'cell positions': dx}
    check(dv <= 2.3e-13, tag + ': CELLS volumes %.2e V from the closed form' % dv)
    check(dx <= 1.2e-11, tag + ': CELLS positions %.2e h from the closed form' % dx)
    ncls = [sum(1 for e in got if e[1] == q) for q in (1, 2, 0)]
    check(ncls == expect['cells'], tag + ': CELLS classes 1, 2, 0: %s, expected %s' % (ncls, expect['cells']))
    s1 = sum(e[3] for e in got if e[1] == 1)
    s12 = sum(V - e[3] for e in got if e[1] >= 1)
    check(abs(s1 - expect['vopen']) <= len(got) * 2.3e-13 * V, tag + ': sum of V_open %.16e' % s1)
    check(abs(s12 - expect['vcut']) <= len(got) * 2.3e-13 * V, tag + ': volume removed %.16e' % s12)
    # FACES, in (block, d, k, j, i) order
    ef = cf.faces()
    keys = sorted(ef, key=lambda q: (q[0], q[3], q[2], q[1]))
    gotf = [((int(r[1]), int(r[2]), int(r[3]), int(r[4])), tuple(float(q) for q in r[5:8]),
             tuple(float(q) for q in r[8:11])) for r in cut['FACES']]
    check([g[0] for g in gotf] == keys, tag + ': FACES listed differ from the closed form (%d, %d expected)'
          % (len(gotf), len(keys)))
    if [g[0] for g in gotf] == keys:
        ds = max((max(abs(g[1][q] - ef[g[0]][0][q]) for q in range(3)) for g in gotf), default=0.0) / hG ** 2
        dx = max((max(abs(g[2][q] - ef[g[0]][1][q]) for q in range(3)) for g in gotf), default=0.0) / hG
        meas.update({'face vectors': ds, 'face points': dx})
        check(ds <= 2.2e-13, tag + ': FACES vectors %.2e h_G^2 from the closed form' % ds)
        check(dx <= 1.2e-11, tag + ': FACES points %.2e h from the closed form' % dx)
        nclosed = sum(1 for g in gotf if g[1] == (0.0, 0.0, 0.0))
        check([len(gotf), nclosed] == expect['faces'], tag + ': FACES %d (%d closed)' % (len(gotf), nclosed))
        if 'open_area' in expect:
            areas = {round(sum(abs(v) for v in g[1]), 12) for g in gotf if g[1] != (0.0, 0.0, 0.0)}
            check(areas == {expect['open_area']}, tag + ': open areas %s' % sorted(areas))
            bnd = sum(1 for g in gotf if g[1] != (0.0, 0.0, 0.0) and
                      (g[0][g[0][0]] == 0 or g[0][g[0][0]] == cf.nG[g[0][0] - 1]))
            check(bnd == expect['boundary_open'], tag + ': %d open faces on G\'s boundary (wall facelets of cut '
                  'cells), %d expected' % (bnd, expect['boundary_open']))
    # PIECES, in the order of H's 105 records, then (G block, k, j, i)
    gotp = [((int(r[1]), int(r[2]), int(r[3])), int(r[4]), (int(r[6]), int(r[7]), int(r[8])),
             tuple(float(q) for q in r[9:12]), tuple(float(q) for q in r[12:15])) for r in cut['PIECES']]
    expp = [(p[0], p[1], p[3], p[4], p[5]) for p in cf.pieces]
    check([g[:3] for g in gotp] == [e[:3] for e in expp],
          tag + ': PIECES differ from the closed form (%d, %d expected)' % (len(gotp), len(expp)))
    check(all(int(r[0]) == 2 and int(r[5]) == 1 for r in cut['PIECES']), tag + ': PIECES blocks')
    if [g[:3] for g in gotp] == [e[:3] for e in expp]:
        ds = max((max(abs(g[3][q] - e[3][q]) for q in range(3)) for g, e in zip(gotp, expp)), default=0.0) / hH ** 2
        dx = max((max(abs(g[4][q] - e[4][q]) for q in range(3)) for g, e in zip(gotp, expp)), default=0.0) / hH
        meas.update({'piece vectors': ds, 'piece centroids': dx})
        check(ds <= 4e-13, tag + ': piece vectors %.2e h_H^2 from the closed form' % ds)
        check(dx <= 1.2e-11, tag + ': piece centroids %.2e h from the closed form' % dx)
    check(len(gotp) == expect['pieces'], tag + ': PIECES %d' % len(gotp))
    # RETIRED, in (block, k, j, i) order, donors in (k, j, i) order
    expr = [(c, cf.owner_fill(cf.centre(c))) for c in sorted(cf.cls, key=kji) if cf.cls[c] == 2]
    gotr = [(h[1:4], dn) for h, dn in cut['RETIRED']]
    check([g[0] for g in gotr] == [e[0] for e in expr], tag + ': RETIRED cells differ from the closed form')
    dw = 0.0
    hist = {}
    for (c, dn), (c2, w) in zip(gotr, expr):
        check([d[0][1:] for d in dn] == sorted(w, key=kji) and all(d[0][0] == 2 for d in dn),
              tag + ': RETIRED cell %s: donors %s, expected %s' % (c, [d[0] for d in dn], sorted(w, key=kji)))
        dw = max([dw] + [abs(d[1] - w.get(d[0][1:], 0.0)) for d in dn])
        hist[len(dn)] = hist.get(len(dn), 0) + 1
    check(dw <= 5.6e-13, tag + ': RETIRED weights %.2e from the closed form' % dw)
    meas['RETIRED weights'] = dw
    check(hist == expect['retired'], tag + ': RETIRED donors per cell %s' % hist)
    # the 105 and 106 records
    recs = cd.read_records(os.path.join(out, 'bc.txt'))
    n105 = sorted(k for k in recs if k[5] == 105)
    n106 = sorted(k for k in recs if k[5] == 106)
    dw, hist, nlay = 0.0, {}, 0
    for (b, i, j, k, f, t) in n105:
        m, n = mn_of(f, (i, j, k))
        for layer in (1, 2):
            x = cf.ghost_centre(cf.H0, cf.nH, cf.hH, f, m, n, layer)
            w = cf.cut_fill(x)
            dn = recs[(b, i, j, k, f, t)][layer - 1]
            check([d[0] for d in dn] == [(1,) + q for q in sorted(w, key=kji)],
                  tag + ': 105 (%d, %d, %d) face %d layer %d: donors %s, expected %s'
                  % (i, j, k, f, layer, [d[0] for d in dn], sorted(w, key=kji)))
            dw = max([dw] + [abs(d[1] - w.get(d[0][1:], 0.0)) for d in dn])
            hist[len(dn)] = hist.get(len(dn), 0) + 1
            nlay += 1
    check(len(n105) == expect['n105'] and all(k[0] == 2 for k in n105), tag + ': %d records 105' % len(n105))
    check(dw <= 5.6e-13, tag + ': 105 weights %.2e from the closed form' % dw)
    meas['105 weights'] = dw
    check(hist == expect['donors105'], tag + ': 105 donors per ghost cell %s' % dict(sorted(hist.items())))
    dw, hist, ghost_layer = 0.0, {}, 0
    for (b, i, j, k, f, t) in n106:
        m, n = mn_of(f, (i, j, k))
        for layer in (1, 2):
            x = cf.ghost_centre(cf.G0, cf.nG, cf.hG, f, m, n, layer)
            w = cf.owner_fill(x)
            dn = recs[(b, i, j, k, f, t)][layer - 1]
            check([d[0] for d in dn] == [(2,) + q for q in sorted(w, key=kji)],
                  tag + ': 106 (%d, %d, %d) face %d layer %d: donors %s, expected %s'
                  % (i, j, k, f, layer, [d[0] for d in dn], sorted(w, key=kji)))
            dw = max([dw] + [abs(d[1] - w.get(d[0][1:], 0.0)) for d in dn])
            hist[len(dn)] = hist.get(len(dn), 0) + 1
            ghost_layer += any(not all(1 <= d[0][1 + a] <= cf.nH[a] for a in range(3)) for d in dn)
    check(len(n106) == expect['n106'] and all(k[0] == 1 for k in n106), tag + ': %d records 106' % len(n106))
    check(dw <= 5.6e-13, tag + ': 106 weights %.2e from the closed form' % dw)
    meas['106 weights'] = dw
    check(hist == expect['donors106'], tag + ': 106 donors per ghost cell %s' % dict(sorted(hist.items())))
    check(ghost_layer == expect['ghost106'], tag + ': %d 106 ghost cells read H\'s ghost layer' % ghost_layer)
    print('  %s: largest differences from the closed form: %s'
          % (tag, ', '.join('%s %.2e' % kv for kv in meas.items())))
    print('  %s: %d cells, %d faces, %d pieces, %d retired, %d records 105, %d 106; closed-form score margin %.3f'
          % (tag, len(got), len(gotf), len(gotp), len(gotr), len(n105), len(n106), cf.margin))


def mn_of(f, c):
    ax = (f - 1) // 2
    o1, o2 = [a for a in range(3) if a != ax]
    return c[o1], c[o2]


def main(atlas):
    here = os.path.dirname(os.path.abspath(__file__))
    os.chdir(here)
    # ---- main deck
    G0, nG, hG = (0.0, 0.0, 0.0), (8, 8, 8), 0.25
    H0, nH, hH = (0.5625, 0.59375, 0.53125), (5, 5, 5), 0.1875
    blocks = [cd.box_nodes(G0, (hG,) * 3, nG), cd.box_nodes(H0, (hH,) * 3, nH)]
    faces = {1: {f: 'extrapolation' for f in range(1, 7)}, 2: {f: 'chimera-cut' for f in range(1, 7)}}
    cf = Boxes(G0, nG, hG, H0, nH, hH, range(1, 7), [])
    expect = {'ratio': 0.75, 'cells': [82, 18, 42], 'vopen': 0.738525390625, 'vcut': 0.823974609375,
              'faces': [171, 42], 'pieces': 382, 'retired': {4: 6, 8: 12}, 'n105': 150, 'n106': 0,
              'donors105': {1: 2, 2: 32, 3: 18, 4: 97, 6: 41, 7: 16, 8: 94}, 'donors106': {}, 'ghost106': 0}
    runs = {}
    for tag, threads in (('kat', 1), ('kat-omp4', 4)):
        d = '_run-' + tag
        cd.write_deck(d, blocks, faces)
        rc, log = cd.run_bcb(atlas, d, threads)
        check(rc == 0, '%s: BCB exit %d (bcb.log)' % (tag, rc))
        runs[tag] = (d, rc, log)
    d, rc, log = runs['kat']
    if rc == 0:
        out = os.path.join(d, 'fromATLAStoSolver')
        compare_deck('kat', out, cf, expect)
        check('[LOG] chimera-cut: block 2 owns its overlap with block 1 (h ratio 0.7500): 82 cut, 18 retired cells, '
              '382 pieces, 42 groups' in log, 'kat: the [LOG] line of the pair')
        check('[WARNING] chimera-cut' not in log, 'kat: a cut-overlap WARNING')
        check('[LOG] chimera-cut: blocks 2 and 1: snap 1.88E-13 m, ru 1.00E+00 (the factor of the round-off '
              'tolerances of the cut)' in log, 'kat: the [LOG] snap line of the pair')
        bad2 = cd.line2_problem(os.path.join(out, 'cut.txt'), log, [(2, 1)])
        check(not bad2, 'kat: ' + bad2)
        rc2, txt = cd.run_check(d)
        check(rc2 == 0, 'kat: check-cut.py fails:\n' + txt)
        print('  ' + txt.strip().replace('\n', '\n  '))
        # planted defect: one open face vector of a cut cell scaled by 1.001
        bad = os.path.join(d, 'planted')
        os.makedirs(bad)
        lines = open(os.path.join(out, 'cut.txt')).read().split('\n')
        i0 = lines.index([ln for ln in lines if ln.startswith('FACES')][0])
        for q in range(i0 + 1, len(lines)):
            t = lines[q].split()
            if len(t) == 11 and any(float(v) != 0.0 for v in t[5:8]):
                lines[q] = '%s%s' % (''.join('%8s' % v for v in t[:5]),
                                     ''.join('%24.16E' % (float(v) * (1.001 if 5 <= c < 8 else 1.0))
                                             for c, v in enumerate(t[5:], 5)))
                break
        open(os.path.join(bad, 'cut.txt'), 'w').write('\n'.join(lines))
        p = subprocess.run(['python3', '-B', os.path.join(cd.SRC, 'scripts', 'check-cut.py'),
                            os.path.join(d, 'mesh.tec'), os.path.join(out, 'bc.txt'), os.path.join(bad, 'cut.txt')],
                           stdout=subprocess.PIPE, stderr=subprocess.STDOUT, universal_newlines=True)
        check(p.returncode == 1 and 'closure' in p.stdout, 'kat: check-cut.py passes a cut.txt with one open face '
              'vector scaled by 1.001:\n' + p.stdout)
        print('  planted defect: check-cut.py exit %d' % p.returncode)
    d4, rc4, _ = runs['kat-omp4']
    if rc == 0 and rc4 == 0:
        for fn in ('bc.txt', 'cut.txt'):
            same = open(os.path.join(d, 'fromATLAStoSolver', fn), 'rb').read() == \
                open(os.path.join(d4, 'fromATLAStoSolver', fn), 'rb').read()
            check(same, 'kat: %s at 4 threads differs from 1 thread' % fn)
    # ---- the main deck with two phases on both blocks
    d2 = '_run-kat-2phase'
    cd.write_deck(d2, blocks, faces, phases={'gas': PHASE_GAS2, 'particles': PHASE_PARTICLES})
    rc2, _ = cd.run_bcb(atlas, d2)
    check(rc2 == 0, 'kat-2phase: BCB exit %d' % rc2)
    if rc2 == 0:
        o2 = os.path.join(d2, 'fromATLAStoSolver')
        a = open(os.path.join(o2, 'gas-cut.txt'), 'rb').read()
        b = open(os.path.join(o2, 'particles-cut.txt'), 'rb').read()
        check(a == b, 'kat-2phase: gas-cut.txt and particles-cut.txt differ')
        check(a.split(b'\n')[2].split() == [b'PAIRS', b'1'], 'kat-2phase: gas-cut.txt holds no pair')
        if rc == 0:
            check(a == open(os.path.join(d, 'fromATLAStoSolver', 'cut.txt'), 'rb').read(),
                  'kat-2phase: gas-cut.txt differs from the one-phase cut.txt')
        print('  kat-2phase: gas-cut.txt and particles-cut.txt equal: %s' % (a == b))
    # ---- KAT-106
    G0, nG, hG = (0.0, 0.0, 0.0), (6, 4, 4), 0.25
    H0, nH, hH = (0.9, 0.0, 0.0), (5, 5, 5), 0.2
    blocks = [cd.box_nodes(G0, (hG,) * 3, nG), cd.box_nodes(H0, (hH,) * 3, nH)]
    faces = {1: {f: ('chimera-cut' if f == 2 else 'adiabatic') for f in range(1, 7)},
             2: {f: ('chimera-cut' if f == 1 else 'adiabatic') for f in range(1, 7)}}
    cf = Boxes(G0, nG, hG, H0, nH, hH, [1], [2])
    expect = {'ratio': 0.8, 'cells': [16, 32, 0], 'vopen': 0.15, 'vcut': 0.6, 'faces': [56, 16],
              'open_area': 0.0375, 'boundary_open': 16, 'pieces': 64, 'retired': {8: 32}, 'n105': 25, 'n106': 16,
              'donors105': {2: 8, 4: 24, 8: 18}, 'donors106': {8: 32}, 'ghost106': 16}
    d = '_run-kat106'
    cd.write_deck(d, blocks, faces, sections={'adiabatic': cd.WALL})
    rc, log = cd.run_bcb(atlas, d)
    check(rc == 0, 'kat106: BCB exit %d (bcb.log)' % rc)
    if rc == 0:
        compare_deck('kat106', os.path.join(d, 'fromATLAStoSolver'), cf, expect)
        check('[LOG] chimera-cut: block 2 owns its overlap with block 1 (h ratio 0.8000): 16 cut, 32 retired cells, '
              '64 pieces, 0 groups' in log, 'kat106: the [LOG] line of the pair')
        bad2 = cd.line2_problem(os.path.join(d, 'fromATLAStoSolver', 'cut.txt'), log, [(2, 1)])
        check(not bad2, 'kat106: ' + bad2)
        rc2, txt = cd.run_check(d)
        check(rc2 == 0, 'kat106: check-cut.py fails:\n' + txt)
        print('  ' + txt.strip().replace('\n', '\n  '))
    print('IG-cut-known-answer: %s (%d failures)' % ('PASSED' if nfail == 0 else 'FAILED', nfail))
    return 1 if nfail else 0


if __name__ == '__main__':
    sys.exit(main(os.path.abspath(sys.argv[1])))
