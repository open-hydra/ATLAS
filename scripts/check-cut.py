#!/usr/bin/env python3
"""Checker of a cut-overlap phase: <prefix>cut.txt against the mesh and the phase's bc.txt.

  ./check-cut.py [--dispersed] [--zones a,b,...] <mesh.tec> <bc.txt> <cut.txt>

The mesh is an ASCII Tecplot file (zones with I, J, K and DATAPACKING=BLOCK or POINT), the one BCB read. The blocks of
bc.txt and cut.txt are the phase's own numbers: by default zone b is block b; --zones lists the zones of the phase in
order when the phase is not solved in every block. --dispersed reads bc.txt as check-bc.py --dispersed does.

Checks (every volume, face vector and position recomputed from the mesh nodes):
  * the grammar: "CUT 1", one comment line (line 2), the five sections and their counts, indices inside the blocks
  * PAIRS: two different blocks, a positive ratio
  * CELLS: class 0 only as the partner of a group; class 2 with V = 0; a cut cell 0 < V_open <= V; a cut cell
    without a group has an open fraction of 0.5 - 1e-9 or more; every group is one cut cell of open fraction below
    0.5 and one face neighbour (class 0, or cut with a fraction of 0.5 - 1e-9 or more); a partner's V is the cell's
  * closure of every cut cell: | sum of its open face vectors (outward; a face not in FACES is whole) - sum of its
    pieces | <= 1e-11 h^2
  * the 24-tetrahedron centroid of every partner and retired cell equals its CELLS position to 1e-13 h
  The round-off tolerances above (positions, closure, a partner's V, the bound V_open <= V) are those of a pair whose
  coordinates are small against its cells; each is multiplied by the pair's ru, as BCB's own checks are: ru =
  max(1, 64 eps max|X| / (1e-12 min h)) over the nodes and cells of its two blocks (BCB adds the ghost nodes), the
  closure up to 5e-10 h^2. A cell of a block of two pairs takes the larger ru.
  * RETIRED: the donors are cells of the owner, interior or first ghost layer across one face, weights in [0, 1]
    summing to 1 (1e-12)
  * bc.txt: the 105 records are the facelets of PIECES' owner cells; their donors are cells of the cut block, interior,
    not retired, a group only at its holder, weights > 0 summing to 1 per layer (1e-12); the 106 records belong to cut
    blocks, their donors are owner cells as RETIRED's
Exit status 1 on any failure.
"""
import importlib.util
import math
import os
import re
import sys
from collections import defaultdict

HERE = os.path.dirname(os.path.abspath(__file__))
_spec = importlib.util.spec_from_file_location('check_bc', os.path.join(HERE, 'check-bc.py'))
check_bc = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(check_bc)

CHIMERA = (102, 104, 105, 106)
SMALL_READER = 0.5 - 1e-9


# ------------------------------------------------------------------------------------------------------------ mesh

def read_tecplot(path):
    """Zones of an ASCII Tecplot file: list of (ni, nj, nk, nodes) with nodes[k][j][i] = (x, y, z)."""
    with open(path) as fh:
        text = fh.read()
    zones = []
    heads = list(re.finditer(r'^\s*ZONE\b[^\n]*', text, flags=re.M | re.I))
    nvar = None
    m = re.search(r'VARIABLES\s*=\s*([^\n]*)', text, flags=re.I)
    if m:
        nvar = len(re.findall(r'"[^"]*"', m.group(1))) or len(m.group(1).replace(',', ' ').split())
    for z, h in enumerate(heads):
        line = h.group(0)
        start = h.end()
        # a zone header may continue on the next lines: read keys until the first number line
        rest = text[start:heads[z + 1].start()] if z + 1 < len(heads) else text[start:]
        tokens = []
        header = line
        for ln in rest.split('\n'):
            s = ln.strip()
            if not tokens and s and not re.match(r'^[-+0-9.]', s):
                header += ' ' + s
                continue
            tokens.extend(s.replace(',', ' ').split())

        def key(k, default=None):
            mm = re.search(r'\b%s\s*=\s*([A-Za-z0-9]+)' % k, header, flags=re.I)
            return mm.group(1) if mm else default
        ni, nj, nk = int(key('I', 1)), int(key('J', 1)), int(key('K', 1))
        pack = (key('DATAPACKING', None) or key('F', 'POINT')).upper()
        nv = nvar or 3
        n = ni * nj * nk
        vals = [float(t.replace('D', 'E').replace('d', 'e')) for t in tokens[:nv * n]]
        if len(vals) < nv * n:
            raise SystemExit('%s: zone %d holds %d values, %d expected' % (path, z + 1, len(vals), nv * n))
        if pack.startswith('BLOCK'):
            comp = [vals[c * n:(c + 1) * n] for c in range(nv)]
        else:
            comp = [vals[c::nv] for c in range(nv)]
        while len(comp) < 3:
            comp.append([0.0] * n)
        nodes = [[[(comp[0][(k * nj + j) * ni + i], comp[1][(k * nj + j) * ni + i], comp[2][(k * nj + j) * ni + i])
                   for i in range(ni)] for j in range(nj)] for k in range(nk)]
        if nk == 1:                                    # pure 2-D: the mesh is read as extruded, z = k
            nodes = [[[(p[0], p[1], 0.0) for p in row] for row in nodes[0]],
                     [[(p[0], p[1], 1.0) for p in row] for row in nodes[0]]]
            nk = 2
        zones.append((ni - 1, nj - 1, nk - 1, nodes))
    return zones


def sub(a, b):
    return (a[0] - b[0], a[1] - b[1], a[2] - b[2])


def add(a, b):
    return (a[0] + b[0], a[1] + b[1], a[2] + b[2])


def scl(s, a):
    return (s * a[0], s * a[1], s * a[2])


def dot(a, b):
    return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]


def cross(a, b):
    return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


def norm(a):
    return math.sqrt(dot(a, a))


class Block:
    def __init__(self, zone, mesh_type):
        self.n = zone[:3]
        self.nodes = zone[3]
        self.mesh_type = mesh_type
        self._scales = None

    def scales(self):
        """(smallest cell size, largest |coordinate| of the nodes: the largest of |x|, |y|, |z|)"""
        if self._scales is None:
            hmin = min(self.size(i, j, k, self.x24(i, j, k)[0]) for k in range(1, self.n[2] + 1)
                       for j in range(1, self.n[1] + 1) for i in range(1, self.n[0] + 1))
            xmax = max(abs(c) for plane in self.nodes for row in plane for p in row for c in p)
            self._scales = (hmin, xmax)
        return self._scales

    def node(self, i, j, k):
        """node (i, j, k), 0-based node indices 0..N"""
        return self.nodes[k][j][i]

    def corner(self, i, j, k, a, b, c):
        """corner (a, b, c) of cell (i, j, k), 1-based cell indices"""
        return self.node(i - 1 + a, j - 1 + b, k - 1 + c)

    def x24(self, i, j, k):
        """24-tetrahedron volume and centroid of cell (i, j, k) (the face fans about the 4-node means)"""
        P = {(a, b, c): self.corner(i, j, k, a, b, c) for a in (0, 1) for b in (0, 1) for c in (0, 1)}
        cen = scl(1 / 8.0, (sum(p[0] for p in P.values()), sum(p[1] for p in P.values()),
                            sum(p[2] for p in P.values())))
        faces = [((0, 0, 0), (0, 0, 1), (0, 1, 1), (0, 1, 0)), ((1, 0, 0), (1, 1, 0), (1, 1, 1), (1, 0, 1)),
                 ((0, 0, 0), (1, 0, 0), (1, 0, 1), (0, 0, 1)), ((0, 1, 0), (0, 1, 1), (1, 1, 1), (1, 1, 0)),
                 ((0, 0, 0), (0, 1, 0), (1, 1, 0), (1, 0, 0)), ((0, 0, 1), (1, 0, 1), (1, 1, 1), (0, 1, 1))]
        V = 0.0
        M = (0.0, 0.0, 0.0)
        for f in faces:
            q = [P[c] for c in f]
            mf = scl(0.25, add(add(q[0], q[1]), add(q[2], q[3])))
            for e in range(4):
                a, b = q[e], q[(e + 1) % 4]
                v = dot(sub(mf, cen), cross(sub(a, cen), sub(b, cen))) / 6.0
                xt = scl(0.25, add(add(cen, mf), add(a, b)))
                V += v
                M = add(M, scl(v, xt))
        return V, scl(1.0 / V, M)

    def size(self, i, j, k, V):
        if self.mesh_type == 3:
            return V ** (1.0 / 3.0)
        t = sum(norm(sub(self.corner(i, j, k, a, b, 1), self.corner(i, j, k, a, b, 0))) for a in (0, 1) for b in (0, 1))
        return math.sqrt(V / (t / 4.0))

    def face_vector(self, d, idx):
        """area vector of the face at node index idx[d] along d (cells idx[o] for the others, 1-based), oriented
        along increasing d: 1/2 (diagonal 1 x diagonal 2)"""
        o1, o2 = [a for a in range(3) if a != d]

        def nd(s1, s2, s3):
            p = [0, 0, 0]
            p[d] = idx[d] + s3
            p[o1] = idx[o1] - 1 + s1
            p[o2] = idx[o2] - 1 + s2
            return self.node(*p)
        q00, q10, q11, q01 = nd(0, 0, 0), nd(1, 0, 0), nd(1, 1, 0), nd(0, 1, 0)
        S = scl(0.5, cross(sub(q11, q00), sub(q01, q10)))
        # orientation: along the mean edge of increasing d (the inner edges at the block's last node plane)
        if idx[d] < self.n[d]:
            along = sub(nd(0, 0, 1), q00)
        else:
            along = sub(q00, nd(0, 0, -1))
        if dot(S, along) < 0:
            S = scl(-1.0, S)
        return S


# --------------------------------------------------------------------------------------------------------- readers

def read_cut(path):
    with open(path) as fh:
        lines = fh.read().split('\n')
    if lines and lines[-1] == '':
        lines.pop()
    out = {'errors': []}
    err = out['errors']
    if not lines or lines[0].split() != ['CUT', '1']:
        err.append('line 1 is not "CUT 1"')
        return out
    if len(lines) < 2 or not lines[1].startswith('#'):
        err.append('line 2 is not a comment')
    if any(ln.startswith('#') for ln in lines[2:]):
        err.append('a comment line after line 2')
    il = 2
    for sec, ncol in (('PAIRS', 4), ('CELLS', 10), ('FACES', 11), ('PIECES', 15), ('RETIRED', None)):
        s = lines[il].split() if il < len(lines) else []
        if len(s) != 2 or s[0] != sec:
            err.append('section %s expected at line %d' % (sec, il + 1))
            return out
        n = int(s[1])
        il += 1
        rows = []
        for _ in range(n):
            if sec == 'RETIRED':
                h = [int(x) for x in lines[il].split()]
                il += 1
                dn = []
                for _ in range(h[4]):
                    t = lines[il].split()
                    dn.append((tuple(int(x) for x in t[:4]), float(t[4])))
                    il += 1
                rows.append((tuple(h[:4]), dn))
            else:
                t = lines[il].split()
                if len(t) != ncol:
                    err.append('%s line %d: %d columns, %d expected' % (sec, il + 1, len(t), ncol))
                rows.append(t)
                il += 1
        out[sec] = rows
    if il != len(lines):
        err.append('%d lines after RETIRED' % (len(lines) - il))
    return out


def read_records(path, dispersed):
    """the 105/106 records of a bc.txt: (b, i, j, k, f, id) -> [[(donor), w] layer 1, layer 2]"""
    one_prop = check_bc.ONE_PROP_DP if dispersed else check_bc.ONE_PROP
    recs = {}
    with open(path) as fh:
        lines = fh.read().split('\n')
    il = 0
    while il < len(lines):
        s = lines[il].split()
        if not s:
            il += 1
            continue
        if len(s) == 5:
            b, i, j, f, t = (int(x) for x in s)
            k = 1
        else:
            b, i, j, k, f, t = (int(x) for x in s[:6])
        np_ = 0
        if t in CHIMERA:
            n1, n2 = (int(x) for x in lines[il + 1].split()[:2])
            np_ = 1 + n1 + n2
            if t in (105, 106):
                dn = []
                for c in range(n1 + n2):
                    p = lines[il + 2 + c].split()
                    dn.append((tuple(int(x) for x in p[:4]), float(p[4])))
                recs[(b, i, j, k, f, t)] = [dn[:n1], dn[n1:]]
        elif t in one_prop:
            np_ = 1
        il += 1 + np_
    return recs


# ---------------------------------------------------------------------------------------------------------- checks

def main(argv):
    dispersed = '--dispersed' in argv
    argv = [a for a in argv if a != '--dispersed']
    zones_sel = None
    if '--zones' in argv:
        q = argv.index('--zones')
        zones_sel = [int(x) for x in argv[q + 1].split(',')]
        del argv[q:q + 2]
    if len(argv) != 3:
        print(__doc__)
        return 2
    mesh, bcpath, cutpath = argv
    zones = read_tecplot(mesh)
    nk_nodes = max(z[2] for z in zones) + 1
    mesh_type = 3 if nk_nodes > 2 else 2
    if zones_sel is None:
        zones_sel = list(range(1, len(zones) + 1))
    blk = {b + 1: Block(zones[z - 1], mesh_type) for b, z in enumerate(zones_sel)}
    cut = read_cut(cutpath)
    fails = []

    def fail(msg):
        fails.append(msg)

    for e in cut['errors']:
        fail('grammar: ' + e)
    if cut['errors']:
        return report(cutpath, fails, {})

    def inside(b, i, j, k):
        return b in blk and 1 <= i <= blk[b].n[0] and 1 <= j <= blk[b].n[1] and 1 <= k <= blk[b].n[2]

    # PAIRS
    owner_of = {}          # cut block -> owners
    pairs = set()
    for t in cut['PAIRS']:
        H, G, ratio, nco = int(t[0]), int(t[1]), float(t[2]), int(t[3])
        if H == G or H not in blk or G not in blk or not ratio > 0 or nco < 0:
            fail('PAIRS line %s' % ' '.join(t))
        pairs.add((H, G))
        owner_of.setdefault(G, set()).add(H)

    # ru of every pair (BCB's factor of its round-off tolerances), and of every block: the largest of its pairs
    ru = defaultdict(lambda: 1.0)
    for H, G in pairs:
        if H in blk and G in blk:
            (hH, xH), (hG, xG) = blk[H].scales(), blk[G].scales()
            r = max(1.0, 64.0 * 2.0 ** -52 * max(xH, xG) / (1e-12 * min(hH, hG)))
            ru[H] = max(ru[H], r)
            ru[G] = max(ru[G], r)

    # CELLS
    cells = {}
    groups = defaultdict(list)
    vol = {}
    worst_x24 = 0.0
    for t in cut['CELLS']:
        b, i, j, k, c, g = (int(x) for x in t[:6])
        V_open = float(t[6])
        x = tuple(float(v) for v in t[7:10])
        if not inside(b, i, j, k) or b not in owner_of:
            fail('CELLS: cell (%d, %d, %d) of block %d is outside the block or the block is cut in no pair'
                 % (i, j, k, b))
            continue
        if (b, i, j, k) in cells:
            fail('CELLS: cell (%d, %d, %d) of block %d listed twice' % (i, j, k, b))
        cells[(b, i, j, k)] = (c, g, V_open, x)
        V, x24 = blk[b].x24(i, j, k)
        h = blk[b].size(i, j, k, V)
        vol[(b, i, j, k)] = (V, h)
        if g > 0:
            groups[g].append((b, i, j, k))
        if c == 0:
            if g == 0:
                fail('CELLS: class 0 cell (%d, %d, %d) of block %d without a group' % (i, j, k, b))
            if abs(V_open - V) > 1e-12 * ru[b] * V:
                fail('CELLS: partner (%d, %d, %d) of block %d: V %.16e, the mesh gives %.16e' % (i, j, k, b, V_open, V))
        elif c == 1:
            if not (0 < V_open <= V * (1 + 1e-12 * ru[b])):
                fail('CELLS: cut cell (%d, %d, %d) of block %d: V_open %.16e outside (0, V = %.16e]'
                     % (i, j, k, b, V_open, V))
            if g == 0 and V_open / V < SMALL_READER:
                fail('CELLS: cut cell (%d, %d, %d) of block %d: open fraction %.12f below 0.5 - 1e-9 and no group'
                     % (i, j, k, b, V_open / V))
        elif c == 2:
            if V_open != 0.0 or g != 0:
                fail('CELLS: retired cell (%d, %d, %d) of block %d: V %g, group %d' % (i, j, k, b, V_open, g))
        else:
            fail('CELLS: class %d' % c)
        if c in (0, 2):
            d = max(abs(x[a] - x24[a]) for a in range(3)) / h
            worst_x24 = max(worst_x24, d)
            if d > 1e-13 * ru[b]:
                fail('CELLS: cell (%d, %d, %d) of block %d: position %.3e h from its 24-tetrahedron centroid'
                     % (i, j, k, b, d))
    holder = {}
    for g, mem in groups.items():
        if len(mem) != 2:
            fail('group %d has %d cells' % (g, len(mem)))
            continue
        a, c = mem
        fa = cells[a][2] / vol[a][0]
        fc = cells[c][2] / vol[c][0]
        small, part = (a, c) if (cells[a][0] == 1 and fa < 0.5) else (c, a)
        fs = cells[small][2] / vol[small][0]
        fp = cells[part][2] / vol[part][0]
        if not (cells[small][0] == 1 and fs < 0.5):
            fail('group %d: no cut cell of open fraction below 0.5 (%.12f, %.12f)' % (g, fa, fc))
        if not (cells[part][0] == 0 or (cells[part][0] == 1 and fp >= SMALL_READER)):
            fail('group %d: partner of open fraction %.12f' % (g, fp))
        if small[0] != part[0] or sum(abs(small[q] - part[q]) for q in (1, 2, 3)) != 1:
            fail('group %d: its cells are not face neighbours' % g)
        hold = min(mem, key=lambda c4: (c4[0], c4[3], c4[2], c4[1]))
        holder[mem[0]] = holder[mem[1]] = hold

    # FACES
    faces = {}
    for t in cut['FACES']:
        b, d, i, j, k = (int(x) for x in t[:5])
        S = tuple(float(v) for v in t[5:8])
        if b not in blk or not 1 <= d <= 3:
            fail('FACES: block %d direction %d' % (b, d))
            continue
        idx = [i, j, k]
        lim = [blk[b].n[0], blk[b].n[1], blk[b].n[2]]
        if not (0 <= idx[d - 1] <= lim[d - 1] and all(1 <= idx[a] <= lim[a] for a in range(3) if a != d - 1)):
            fail('FACES: face %d (%d, %d, %d) of block %d outside the block' % (d, i, j, k, b))
            continue
        faces[(b, d, i, j, k)] = S

    # PIECES
    psum = defaultdict(lambda: (0.0, 0.0, 0.0))
    piece_facelets = set()
    for t in cut['PIECES']:
        Hb, Hi, Hj, Hk, Hf, Gb, Gi, Gj, Gk = (int(x) for x in t[:9])
        S = tuple(float(v) for v in t[9:12])
        if (Hb, Gb) not in pairs or not inside(Hb, Hi, Hj, Hk) or not inside(Gb, Gi, Gj, Gk):
            fail('PIECES line %s' % ' '.join(t[:9]))
            continue
        if cells.get((Gb, Gi, Gj, Gk), (None,))[0] != 1:
            fail('PIECES: cell (%d, %d, %d) of block %d holds a piece but is not cut' % (Gi, Gj, Gk, Gb))
        psum[(Gb, Gi, Gj, Gk)] = add(psum[(Gb, Gi, Gj, Gk)], S)
        piece_facelets.add((Hb, Hi, Hj, Hk, Hf))

    # closure of every cut cell
    worst_cl = 0.0
    for key, (c, g, V_open, x) in cells.items():
        if c != 1:
            continue
        b, i, j, k = key
        tot = (0.0, 0.0, 0.0)
        for d in range(3):
            for side in (0, 1):
                idx = [i, j, k]
                idx[d] -= 1 - side
                S = faces.get((b, d + 1, idx[0], idx[1], idx[2]))
                if S is None:
                    S = blk[b].face_vector(d, idx)
                tot = add(tot, S if side == 1 else scl(-1.0, S))
        h = vol[key][1]
        cl = norm(sub(tot, psum[key])) / h ** 2
        worst_cl = max(worst_cl, cl)
        if cl > min(1e-11 * ru[b], 5e-10):
            fail('closure of cell (%d, %d, %d) of block %d: %.3e h^2' % (i, j, k, b, cl))

    def owner_donor_ok(Hb, d):
        """an owner cell: interior, or first ghost layer across one face"""
        n = blk[Hb].n
        out = [0 if 1 <= d[a] <= n[a] else (1 if d[a] in (0, n[a] + 1) else 2) for a in range(3)]
        if mesh_type != 3 and n[2] == 1 and d[2] == 1:
            out[2] = 0
        return max(out) <= 1 and sum(out) <= 1

    # RETIRED
    nret = 0
    for (b, i, j, k), dn in cut['RETIRED']:
        nret += 1
        if cells.get((b, i, j, k), (None,))[0] != 2:
            fail('RETIRED: cell (%d, %d, %d) of block %d is not class 2 in CELLS' % (i, j, k, b))
        ws = 0.0
        for (db, di, dj, dk), w in dn:
            ws += w
            if db not in owner_of.get(b, ()) or not owner_donor_ok(db, (di, dj, dk)) or not 0 <= w <= 1:
                fail('RETIRED: cell (%d, %d, %d) of block %d: donor %d (%d, %d, %d) weight %g'
                     % (i, j, k, b, db, di, dj, dk, w))
        if not dn or abs(ws - 1) > 1e-12:
            fail('RETIRED: cell (%d, %d, %d) of block %d: weights sum to %.16e' % (i, j, k, b, ws))
    if nret != sum(1 for v in cells.values() if v[0] == 2):
        fail('RETIRED holds %d cells, CELLS %d of class 2' % (nret, sum(1 for v in cells.values() if v[0] == 2)))

    # bc.txt
    recs = read_records(bcpath, dispersed)
    n105 = n106 = 0
    for (b, i, j, k, f, t), layers in recs.items():
        if t == 105:
            n105 += 1
            if (b, i, j, k, f) not in piece_facelets:
                fail('105 record (%d, %d, %d) face %d of block %d holds no piece' % (i, j, k, f, b))
        else:
            n106 += 1
            if b not in owner_of:
                fail('106 record of block %d, which is cut in no pair' % b)
        for layer in layers:
            ws = 0.0
            for (db, di, dj, dk), w in layer:
                ws += w
                if t == 105:
                    ok = (b, db) in pairs and inside(db, di, dj, dk) and w > 0 \
                        and cells.get((db, di, dj, dk), (0,))[0] != 2 \
                        and holder.get((db, di, dj, dk), (db, di, dj, dk)) == (db, di, dj, dk)
                else:
                    ok = (db, b) in pairs and owner_donor_ok(db, (di, dj, dk)) and 0 <= w <= 1
                if not ok:
                    fail('%d record (%d, %d, %d) face %d of block %d: donor %d (%d, %d, %d) weight %g'
                         % (t, i, j, k, f, b, db, di, dj, dk, w))
            if not layer or abs(ws - 1) > 1e-12:
                fail('%d record (%d, %d, %d) face %d of block %d: a layer of weights summing to %.16e'
                     % (t, i, j, k, f, b, ws))
    missing = piece_facelets - {key[:5] for key in recs if key[5] == 105}
    if missing:
        fail('%d facelets of PIECES have no 105 record' % len(missing))
    info = {'pairs': len(cut['PAIRS']), 'cells': len(cells), 'faces': len(faces), 'pieces': len(cut['PIECES']),
            'retired': nret, 'groups': len(groups), '105': n105, '106': n106, 'closure': worst_cl, 'x24': worst_x24,
            'ru': max(ru.values(), default=1.0)}
    return report(cutpath, fails, info)


def report(path, fails, info):
    if info:
        print('%s: %d pairs, %d cells, %d faces, %d pieces, %d retired, %d groups; bc.txt: %d records 105, %d 106'
              % (path, info['pairs'], info['cells'], info['faces'], info['pieces'], info['retired'], info['groups'],
                 info['105'], info['106']))
        print('  largest closure defect %.2e h^2, largest position defect %.2e h, largest ru %.2e'
              % (info['closure'], info['x24'], info['ru']))
    for f in fails[:20]:
        print('  [FAIL] ' + f)
    if len(fails) > 20:
        print('  [FAIL] ... %d failures in all' % len(fails))
    if not fails:
        print('  [ok]   every check')
    return 1 if fails else 0


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
