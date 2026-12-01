#!/usr/bin/env python3
"""Self-consistency checker for a MOSE bc.txt.

  ./check-bc.py [--dispersed] <bc.txt> [...]

  * every boundary cell of every block appears the same number of times
  * connection/periodic records are reciprocal
  * chimera donors point inside a real block (ghost layers allowed)
  * cut-overlap donors (types 105 and 106, read like a 102) point into their
    block: a 105 donor (the owner's ghost, given by the cut block) into its
    interior, a 106 donor (the cut block's ghost, given by the owner) into its
    interior or its first ghost layer across one face (one index 0 or N+1, the
    other two inside; never an edge or corner ghost)

--dispersed reads the file the way ATLAS_BCB::write_dp_bc wrote it: no property
line under the 300-series, and the whole boundary table repeated once per
(material, population) pair. Without it the 300-series is read with the gas and
solid convention, one property line each.

Type 103 is the fluid-solid interface of a coupled case. Its donor lives in the
*other* phase, which ATLAS writes to a separate bc.txt with its own block
numbering, so a 103 donor cannot be resolved from one file alone and is counted
here rather than checked. The same holds for the donors of a type-104 record,
the inter-phase chimera: it is parsed like a 102, but its donors are counted,
not range-checked. Use check-coupling.py on the two files together.
"""
import sys
from collections import defaultdict

ONE_PROP = set([101, 103, 201, 420]) | set(range(301, 310)) | set(range(401, 409)) | {410}
ONE_PROP |= {421, 501, 502, 503, 504, 505, 506}   # 421 Borda (Q2D), 5xx gsi records: one property line each
FLAT = set()   # blocks of a 2D (x,y) bc.txt: faces 1-4 only

# A dispersed-phase file carries a property line only under a connection, a
# chimera and a 401-403, 411 or 413 inlet (411, 413: 401, 403 with delta in field 2).
ONE_PROP_DP = {101, 103, 201, 401, 402, 403, 411, 413}


def parse(path, dispersed=False):
    one_prop = ONE_PROP_DP if dispersed else ONE_PROP
    FLAT.clear()   # per file: a later 3-D file of the same call must not inherit the 2-D blocks of an earlier one
    recs = defaultdict(list)   # (b,i,j,k,f) -> [(type, propline), ...] one per copy
    chim = []          # (b,i,j,k,f, [(db,di,dj,dk)])
    xchim = []         # the same for type 104, whose donors live in the other phase
    cut = []           # (type, b,i,j,k,f, [(db,di,dj,dk)]) of the types 105, 106
    dims = defaultdict(lambda: [0, 0, 0])
    with open(path) as fh:
        lines = fh.read().split('\n')
    n = len(lines)
    il = 0
    nrec = 0
    while il < n:
        s = lines[il].split()
        if not s:
            il += 1
            continue
        if len(s) == 5:   # 2D mesh (x,y deck, Q2D): no k index in the record header
            b, i, j, f, t = (int(x) for x in s)
            k = 1
            FLAT.add(b)
        else:
            b, i, j, k, f, t = (int(x) for x in s[:6])
        nrec += 1
        d = dims[b]
        d[0] = max(d[0], i); d[1] = max(d[1], j); d[2] = max(d[2], k)
        prop = None
        np_ = 0
        if t in (102, 104, 105, 106):
            n1, n2 = (int(x) for x in lines[il + 1].split()[:2])   # a 104 may end with ks
            np_ = 1 + n1 + n2
            donors = []
            for c in range(n1 + n2):
                p = lines[il + 2 + c].split()
                donors.append(tuple(int(x) for x in p[:4]))
            if t in (105, 106):
                cut.append((t, b, i, j, k, f, donors))
            else:
                (chim if t == 102 else xchim).append((b, i, j, k, f, donors))
        elif t in one_prop:
            np_ = 1
            prop = lines[il + 1]
        recs[(b, i, j, k, f)].append((t, prop))
        il += 1 + np_
    return recs, chim, xchim, cut, dims, nrec


def main(path, dispersed=False):
    recs, chim, xchim, cut, dims, nrec = parse(path, dispersed)
    ncopy = max((len(v) for v in recs.values()), default=1)
    copies = f', {ncopy} copies of the boundary table' if ncopy > 1 else ''
    print(f'{path}: {nrec} records, {len(dims)} blocks{copies}')

    err = 0

    # completeness
    expected = 0
    for b, (ni, nj, nk) in dims.items():
        expected += 2 * (ni + nj) if b in FLAT else 2 * (nj * nk + ni * nk + ni * nj)
    uneven = sum(1 for v in recs.values() if len(v) != ncopy)
    if uneven:
        print(f'  [FAIL] {uneven} boundary cells do not appear {ncopy} times')
        err += 1
    elif expected * ncopy != nrec:
        print(f'  [FAIL] expected {expected * ncopy} boundary cells, found {nrec}')
        err += 1
    else:
        print(f'  [ok]   record count matches block dimensions ({expected} x {ncopy})')

    # reciprocity (intra-file only: see the note on type 103 in the docstring)
    bad = 0
    nconn = 0
    ninter = 0
    for (b, i, j, k, f), (t, prop) in ((key, v[0]) for key, v in recs.items()):
        if t == 103:
            ninter += 1
            continue
        if t not in (101, 201):
            continue
        nconn += 1
        v = [int(x) for x in prop.split()[:5]]
        if b in FLAT:   # 2D property line: donor block, i, j, face (no k index, like the header)
            v = v[:3] + [1, v[3]]
        key = tuple(v)
        other = recs.get(key)
        if other is not None:
            other = other[0]
        if other is None:
            bad += 1
            if bad < 4:
                print(f'  [FAIL] {(b,i,j,k,f)} type {t} -> {key}: no such boundary cell')
            continue
        ot, oprop = other
        if ot not in (101, 201):
            bad += 1
            if bad < 4:
                print(f'  [FAIL] {(b,i,j,k,f)} -> {key} is type {ot}, not a connection')
            continue
        back = tuple(int(x) for x in oprop.split()[:5])
        if key[0] in FLAT:   # 2D property line (no k index)
            back = back[:3] + (1, back[3])
        if back != (b, i, j, k, f):
            bad += 1
            if bad < 4:
                print(f'  [FAIL] {(b,i,j,k,f)} -> {key} -> {back} (not reciprocal)')
    if bad:
        print(f'  [FAIL] {bad} of {nconn} connection records are not reciprocal')
        err += 1
    else:
        print(f'  [ok]   all {nconn} connection records reciprocal')
    if ninter:
        print(f'  [--]   {ninter} type-103 interface records skipped '
              f'(cross-phase; check with check-coupling.py)')

    # chimera donors
    badc = 0
    ndon = 0
    for (b, i, j, k, f, donors) in chim:
        for (db, di, dj, dk) in donors:
            ndon += 1
            if db not in dims:
                badc += 1
                continue
            ni, nj, nk = dims[db]
            if not (-1 <= di <= ni + 2 and -1 <= dj <= nj + 2 and -1 <= dk <= nk + 2):
                badc += 1
                if badc < 4:
                    print(f'  [FAIL] chimera donor {(db,di,dj,dk)} outside block {db} {(ni,nj,nk)}')
    if chim:
        if badc:
            print(f'  [FAIL] {badc} of {ndon} chimera donors out of range')
            err += 1
        else:
            print(f'  [ok]   all {ndon} chimera donors inside their block')
    # cut-overlap donors: 105 in the interior of their block, 106 in its interior or its first ghost layer across one
    # face: at most one index outside 1..N, and that one 0 or N+1
    badx = 0
    nxd = 0
    for (t, b, i, j, k, f, donors) in cut:
        nout = 0 if t == 105 else 1
        for (db, di, dj, dk) in donors:
            nxd += 1
            if db not in dims:
                badx += 1
                continue
            ni, nj, nk = dims[db]
            idx = ((di, ni), (dj, nj), (dk, nk))
            out = sum(1 for (x, m) in idx if not 1 <= x <= m)
            if out > nout or any(not 0 <= x <= m + 1 for (x, m) in idx):
                badx += 1
                if badx < 4:
                    where = 'interior' if t == 105 else 'interior, or the first ghost layer across one face'
                    print(f'  [FAIL] cut-overlap donor {(db,di,dj,dk)} of a {t} record outside block {db} '
                          f'{(ni,nj,nk)} ({where})')
    if cut:
        n105 = sum(1 for c in cut if c[0] == 105)
        if badx:
            print(f'  [FAIL] {badx} of {nxd} cut-overlap donors out of range')
            err += 1
        else:
            print(f'  [ok]   all {nxd} cut-overlap donors in range ({n105} records 105, {len(cut) - n105} 106)')
    if xchim:
        nxdon = sum(len(donors) for (*_, donors) in xchim)
        print(f'  [--]   {len(xchim)} type-104 chimera records ({nxdon} donors) skipped '
              f'(cross-phase; check with check-coupling.py)')

    return err


if __name__ == '__main__':
    args = sys.argv[1:]
    dispersed = '--dispersed' in args
    rc = 0
    for p in (a for a in args if not a.startswith('--')):
        rc += main(p, dispersed)
    sys.exit(1 if rc else 0)
