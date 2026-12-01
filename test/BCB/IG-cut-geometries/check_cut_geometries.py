"""IG-cut-geometries: three curvilinear pairs and one far from the origin through BCB, the cut file checked against
the mesh.

A20_15f: G = block 1, the unit cube of 12^3 cells, faces extrapolation; H = block 2, a box of 8 x 6 x 6 cells of
0.8/12 rotated by 20, 15 and 10 degrees about x, y and z around (0.5137, 0.4871, 0.5063), every face chimera-cut.
H is finer and owns the overlap: 228 cut and 57 retired cells, 1084 pieces, 83 groups, PAIRS ratio 0.8.
D: a 5-degree wedge, G = block 1 (x in [0, 1], r in [0.2, 0.7], 20 x 10 cells), H = block 2 (x in [0.3, 0.8], r in
[0.35, 0.6], 12 x 6 cells), the faces of H in x and r chimera-cut, its theta planes those of G: 30 cut and 50 retired
cells, 60 pieces, no group, ratio 0.833333; the faces of H lie on node planes of G.
B: block 1 = [0, 0.6] x [0, 1]^2 (7 x 12 x 12 cells), its x-max face chimera-cut; block 2 = x from 0.3 + 0.2 y + 0.1 z
to 1 (7 x 10 x 10 cells), its x-min face chimera-cut; every other face of both a wall, the walls y, z = 0, 1 common to
both blocks. Block 1 is finer (mean h 0.0841 against 0.0934) and owns the overlap: ratio 0.914309; the wall facelets
of block 2's cut cells are in FACES with their open vectors.
KAT far: the main deck of IG-cut-known-answer translated by 1e5 h_H along (1, 1, 1) (ru 1.4e3: the snap is
64 eps max|X|): its counts, 82 cut and 18 retired cells, 382 pieces, 42 groups, ratio 0.75.
For each: BCB ends normally with its [LOG] line, the counts are the ones above, and scripts/check-cut.py passes on the
written files (closure 1e-11 h^2, 0 < V_open <= V, the merging rules, the 24-tetrahedron centroid of every partner
and retired cell to 1e-13 h, those times ru; the donors and weights of RETIRED and of the 105/106 records); line 2 of
cut.txt gives the pair's ru and snap as its [LOG] line.
The meshes of the curvilinear pairs are written by the maps of cut-geometry; their counts are cut-geometry's.

Usage: python3 -B check_cut_geometries.py <ATLAS.sh>
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
import cut_decks as cd   # noqa: E402

PI = 4.0 * math.atan(1.0)
nfail = 0


def check(ok, what):
    global nfail
    if not ok:
        nfail += 1
        print('  FAIL: ' + what)


def rnd(x):
    """round half to even, as the maps of cut-geometry"""
    if abs(x - math.trunc(x)) == 0.5:
        return 2 * int(math.floor(x / 2.0 + 0.5))
    return int(math.floor(x + 0.5))


def rotation(ax, ay, az):
    Rx = [[1.0, 0.0, 0.0], [0.0, math.cos(ax), -math.sin(ax)], [0.0, math.sin(ax), math.cos(ax)]]
    Ry = [[math.cos(ay), 0.0, math.sin(ay)], [0.0, 1.0, 0.0], [-math.sin(ay), 0.0, math.cos(ay)]]
    Rz = [[math.cos(az), -math.sin(az), 0.0], [math.sin(az), math.cos(az), 0.0], [0.0, 0.0, 1.0]]

    def mul(A, B):
        return [[sum(A[i][k] * B[k][j] for k in range(3)) for j in range(3)] for i in range(3)]
    return mul(Rz, mul(Ry, Rx))


def box_block(n, o, L, angles=(0.0, 0.0, 0.0), centre=None):
    c = centre if centre is not None else [o[a] + L[a] / 2.0 for a in range(3)]
    R = rotation(*[a * (PI / 180.0) for a in angles])

    def f(s, t, u):
        b = [s * L[0], t * L[1], u * L[2]]
        b = [(b[a] + o[a]) - c[a] for a in range(3)]
        return tuple(R[a][0] * b[0] + R[a][1] * b[1] + R[a][2] * b[2] + c[a] for a in range(3))
    return nodes(n, f)


def wedge_block(n, x0, lx, r0, lr, dth):
    def f(s, t, u):
        r = r0 + t * lr + 0.0 * lr * math.sin(PI * s)
        th = (u - 0.5) * dth
        return (x0 + s * lx, r * math.cos(th), r * math.sin(th))
    return nodes(n, f)


def sheared_block(n, xl0, L, sh):
    def f(s, t, u):
        y = 0.0 + t * L[1]
        z = 0.0 + u * L[2]
        xl = xl0 + sh[0] * (y - 0.0) + sh[1] * (z - 0.0)
        return (xl + s * (xl0 + L[0] - xl), y, z)
    return nodes(n, f)


def nodes(n, f):
    return [[[f(i / float(n[0]), j / float(n[1]), k / float(n[2])) for i in range(n[0] + 1)]
             for j in range(n[1] + 1)] for k in range(n[2] + 1)]


def geometries():
    N = 12
    h = 1.0 / N
    c = [0.5137, 0.4871, 0.5063]
    hH = 0.8 * h
    L = [0.5, 0.4, 0.4]
    nH = [max(2, rnd(L[a] / hH)) for a in range(3)]
    L = [nH[a] * hH for a in range(3)]
    a20 = [box_block([N, N, N], [0.0, 0.0, 0.0], [1.0, 1.0, 1.0]),
           box_block(nH, [c[a] - L[a] / 2.0 for a in range(3)], L, (20.0, 15.0, 10.0), c)]
    dth = 5.0 * (PI / 180.0)
    d = [wedge_block([20, 10, 1], 0.0, 1.0, 0.2, 0.5, dth),
         wedge_block([rnd(12.5), rnd(6.25), 1], 0.3, 0.5, 0.35, 0.25, dth)]
    b = [box_block([rnd(0.6 * N), N, N], [0.0, 0.0, 0.0], [0.6, 1.0, 1.0]),
         sheared_block([rnd(0.7 * N * 0.8), rnd(N * 0.8), rnd(N * 0.8)], 0.3, [0.7, 1.0, 1.0], [0.2, 0.1])]
    ext = {f: 'extrapolation' for f in range(1, 7)}
    cut = {f: 'chimera-cut' for f in range(1, 7)}
    wall = {f: 'adiabatic' for f in range(1, 7)}
    s = 1.0e5 * 0.1875
    far = [cd.box_nodes((s, s, s), (0.25,) * 3, (8, 8, 8)),
           cd.box_nodes((s + 0.5625, s + 0.59375, s + 0.53125), (0.1875,) * 3, (5, 5, 5))]
    return [
        ('KAT far', far, {1: ext, 2: cut}, {'H': 2, 'G': 1, 'ratio': 0.75, 'counts': (82, 18, 382, 42)}),
        ('A20_15f', a20, {1: ext, 2: cut}, {'H': 2, 'G': 1, 'ratio': 0.8, 'counts': (228, 57, 1084, 83)}),
        ('D', d, {1: {f: 'extrapolation' for f in range(1, 5)}, 2: {f: 'chimera-cut' for f in range(1, 5)}},
         {'H': 2, 'G': 1, 'ratio': 5.0 / 6.0, 'counts': (30, 50, 60, 0)}),
        ('B', b, {1: {**wall, 2: 'chimera-cut'}, 2: {**wall, 1: 'chimera-cut'}},
         {'H': 1, 'G': 2, 'ratio': 0.914309, 'counts': None, 'wall_faces': True}),
    ]


def main(atlas):
    os.chdir(os.path.dirname(os.path.abspath(__file__)))
    for name, blocks, faces, exp in geometries():
        d = '_run-' + name.replace(' ', '-')
        cd.write_deck(d, blocks, faces, sections={'adiabatic': cd.WALL})
        rc, log = cd.run_bcb(atlas, d)
        check(rc == 0, '%s: BCB exit %d (%s/bcb.log)' % (name, rc, d))
        if rc != 0:
            continue
        cut = cd.read_cut(os.path.join(d, 'fromATLAStoSolver', 'cut.txt'))
        check(not cut['errors'], name + ': cut.txt grammar: ' + '; '.join(cut['errors']))
        if cut['errors']:
            continue
        t = cut['PAIRS'][0]
        check(len(cut['PAIRS']) == 1 and (int(t[0]), int(t[1]), int(t[3])) == (exp['H'], exp['G'], 0),
              '%s: PAIRS %s' % (name, ' '.join(t)))
        check(abs(float(t[2]) - exp['ratio']) <= 1e-6 * exp['ratio'], '%s: PAIRS ratio %s' % (name, t[2]))
        n1 = sum(1 for r in cut['CELLS'] if r[4] == '1')
        n2 = sum(1 for r in cut['CELLS'] if r[4] == '2')
        ng = len({r[5] for r in cut['CELLS'] if r[5] != '0'})
        npc = len(cut['PIECES'])
        got = (n1, n2, npc, ng)
        if exp['counts'] is not None:
            check(got == exp['counts'], '%s: cut, retired, pieces, groups %s, expected %s' % (name, got, exp['counts']))
        line = '[LOG] chimera-cut: block %d owns its overlap with block %d (h ratio ' % (exp['H'], exp['G'])
        check(any(ln.strip().startswith(line) and ln.strip().endswith(
            '): %d cut, %d retired cells, %d pieces, %d groups' % got) for ln in log.split('\n')),
            name + ': the [LOG] line of the pair')
        if exp.get('wall_faces'):
            nG = [len(blocks[exp['G'] - 1][0][0]) - 1, len(blocks[exp['G'] - 1][0]) - 1, len(blocks[exp['G'] - 1]) - 1]
            nw = 0
            for r in cut['FACES']:
                dd, idx = int(r[1]), [int(r[2]), int(r[3]), int(r[4])]
                if dd >= 2 and idx[dd - 1] in (0, nG[dd - 1]) and any(float(v) != 0.0 for v in r[5:8]):
                    nw += 1
            check(nw > 0, name + ': no wall facelet of a cut cell of block %d in FACES' % exp['G'])
            print('  %s: %d wall facelets of cut cells in FACES with an open vector' % (name, nw))
        bad2 = cd.line2_problem(os.path.join(d, 'fromATLAStoSolver', 'cut.txt'), log, [(exp['H'], exp['G'])])
        check(not bad2, name + ': ' + bad2)
        rc2, txt = cd.run_check(d)
        check(rc2 == 0, '%s: check-cut.py fails:\n%s' % (name, txt))
        print('  %s: PAIRS %s; cut %d, retired %d, pieces %d, groups %d' % (name, ' '.join(t), n1, n2, npc, ng))
        print('  ' + txt.strip().replace('\n', '\n  '))
    print('IG-cut-geometries: %s (%d failures)' % ('PASSED' if nfail == 0 else 'FAILED', nfail))
    return 1 if nfail else 0


if __name__ == '__main__':
    sys.exit(main(os.path.abspath(sys.argv[1])))
