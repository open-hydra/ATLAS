"""IG-cut-refusals: the meshes BCB refuses to cut, one deck each, and some it cuts though they look alike.

Every refused deck must end BCB with exit status 1, print its message (whole lines; a line naming a point is
compared up to the point and from it), and write no bc.txt and no cut.txt. The boxes: G = [0, 2]^3 of 8^3 cells,
faces extrapolation; H = 5^3 cells of 0.1875 from (0.5625, 0.59375, 0.53125), every face chimera-cut (the main deck of
IG-cut-known-answer), changed as each deck says.
  mg-levels       MG-levels = 2 (H of 4^3 cells: the grid levels divide)
  chimera-off     BC-chimera = false: the chimera-cut faces would keep 100
  one-block       H alone
  a2-chimera      a third block inside G, away from H, its faces declared chimera: records 102 in the phase
  a2-connection   the same block, its faces declared connection, which match nothing and are taken as 102
  two-phases      H solves another phase than G
  phase-sets      G solves two phases, H one of them
  coarse-inside   a coarse block (4^3 cells of 0.25) wholly inside a fine one (16^3 cells of 0.125)
  narrow          G = [0.75, 1.5] x [0, 1]^2 (3 x 4 x 4 cells), H = [0.9, 1.9] x [0, 1]^2 (5^3 cells): the second ghost
                  layer of H's x-min face lies beyond G
  three-blocks    a third block (4^3 cells of 0.15 from 1.2) over a corner of H, inside G
  wall-inside     H's z-max face a wall: a body inside the overlap
  connection      H made of two blocks joined by a connection face that crosses G
  lone-facelet    G's x-min face (the outer boundary) declared chimera-cut
  partly-outside  G = [0, 1.5] x [0, 1.25] x [0, 1] (6 x 5 x 4), its x-max face in two patches: chimera-cut where its
                  ghost cells lie in H = [0.9, 1.9] x [0, 0.9] x [0, 1], a wall above y = 1; the last row of the
                  chimera-cut patch straddles H's y-max face (chimera-cut where it lies in G, x below 1.5, a wall
                  beyond)
  chain           blocks A [-0.45, 0.85], B [0, 2], C [1.05, 3.05] along x ([0, 1]^2 across; cells 0.1, 0.2,
                  0.25): A owns its overlap with B, B owns its overlap with C, and C's donors in B are retired by A
  partners-shared X = [0, 2] x [0, 1]^2 (8 x 4 x 4 cells) cut by two owners along x, H1 = [0, 0.7] (cells 0.1) and
                  H2 = [1.05, 2] (cells 0.095 x 0.1 x 0.1), [0, 1]^2 across: the small cut cells 3 and 5 of X both
                  take cell 4 as partner
  donor-partnered the same with H1 = [0, 0.6]: cell 4 is a donor of H1's ghost cells and the partner of cell 5 in the
                  cut by H2
  owner-across    G = [0, 2] x [0, 1]^2 (8 x 4 x 4 cells), H = [0.5, 1.5] x [0.3, 1.65] x [0, 1] (cells 0.2, 0.15,
                  0.2): H's x faces chimera-cut up to y = 1.05, their last row across G's boundary y = 1; G's y-max
                  face chimera-cut inside H
  one-d           G = [0, 2] and H = [0.55, 1.05] of one cell across: a 1-D mesh
  no-partner      G one cell [0, 1] x [0, 0.5]^2 cut to 0.3 by H = [0.3, 1] x [0, 1]^2: no neighbour to merge with
  short-owner     G = [0, 1]^3 (4^3 cells), its x-max face chimera-cut inside H = [0.6, 1.2] x [0, 1]^2 (cells 0.1):
                  H ends less than two cells of G beyond that face
  cut-in-two      X cut by H1 = [0, 0.6] and H2 = [0.7, 2]: cell 3 of X cut by both
  wall-cut-side   G = [0, 1.5] x [0, 1]^2 with its x-max face a wall inside H = [0.9, 1.9] x [0, 1]^2
  periodic-inside H's y faces a periodic pair, inside G
  connection-103  H's z-max face connected to a block of another phase on top of it, inside G (records 103)
  phase-sets-off  BC-chimera = false, two phase sets: G, H solve gas, a pair at x = 5 solves air (G2 = [5, 6] x
                  [0, 1]^2, 4^3 cells; H2 = [5.55, 6] x [0, 1]^2, 6 x 10 x 10 cells, its x-min face chimera-cut): every
                  block is named by its deck number (H2 is block 4, the second block of air)
  connection-cut  G1 = [0, 1]^3 and G2 = [1, 2] x [0, 1]^2 (4^3 cells each) joined by a connection at x = 1, H =
                  [0.3, 0.8] x [0.3, 0.7]^2 (cells 0.1) inside G1: 4 cells of G1 behind the connection are cut
  periodic-cut    G = [0, 1]^3 (4^3 cells), its y faces a periodic pair, H = [0.3, 0.7] x [0.2, 0.6] x [0.3, 0.7]:
                  4 cells behind the y-min face are cut
  periodic-drop   one dispersed phase; H = [0.3, 0.7] x [0, 0.6] x [0.3, 0.7], its y-min face a symmetry on G's
                  periodic face, which it covers in part on 4 cut cells
  sector-cut      G = [0, 1]^3, its k faces axisymmetric (200, a 3-D mesh: a sector), H from z = 0.2: 4 cut cells
                  behind the k-min face
  inlet-shared    G = [0, 2] x [0, 1]^2 (8 x 4 x 4 cells), H = [0, 0.6] x [0.25, 0.75]^2 (cells 0.1): both x-min faces
                  one inlet (404), on 8 cut and 4 retired cells of G
  inlet-cut       the same with H from x = 0.2, which does not reach the inlet: 12 cut cells behind it
  inlet-partner   H = [0.3, 0.8] x [0, 1]^2 (cells 0.1 x 0.25 x 0.25): the 16 cells behind the inlet are the partners of
                  groups (whole cells, merged with the small cut cells next to them)
  outlet-shared   the outlet (406) at x = 2 that G and H = [1.4, 2] x [0.25, 0.75]^2 end on
Cut to the end:
  chimera-104     a block of another phase inside G, its faces declared chimera (records 104): legal beside the cut
  chain-apart     the chain with C from 1.9: the two overlaps in B lie three cells apart
  two-owners      X cut by H1 = [0, 0.6] and H2 = [1.4, 2] (cells 0.1), three cells apart: CELLS, FACES and RETIRED of
                  X merge the two pairs
  one-owner-two   H = [0.6, 1.6] x [0, 1]^2 (cells 0.1) owns its overlaps with G1 = [0, 1]^3 and G2 = [1.2, 2.2] x
                  [0, 1]^2 (4^3 cells): PIECES merge the two pairs
  phase-set-pairs G, H solve gas, G2 and H2 (phase-sets-off) air: two pairs in two phase files, air-cut.txt holding
                  group ids above its CELLS count (ids are unique over the mesh)
  coarse-facelets G = [0, 2] x [0, 1]^2 graded to cells of 0.004 around (1.026, 0.475, 0.475), H = [0.5, 1] x
                  [0.25, 0.75]^2 (cells 0.05) owns the overlap and is 12.5 times coarser than G on 20 facelets of its
                  x-max face: the WARNING prints the ratio in full (ru 8.9: the snap is 64 eps max|X|)
  connection-partner G1, G2 as connection-cut, H = [0.3, 0.72] x [0, 1]^2: the 16 cells of G1 behind the connection are
                  the partners of groups (whole cells, which may carry one)
  connection-drop connection-cut with one dispersed phase: the cut cells behind the connection keep that face whole
  inlet-apart     inlet-cut with H from x = 0.55: the cells behind the inlet are neither cut nor merged
  inlet-drop      inlet-shared with one dispersed phase, whose inlet may lie on the cut region
Every deck cut to the end passes scripts/check-cut.py, its cut file is in the line orders of the format, and line 2
gives the largest ru of the phase's pairs with its snap as the [LOG] lines print them.

Usage: python3 -B check_cut_refusals.py <ATLAS.sh>
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
import cut_decks as cd   # noqa: E402

nfail = 0
H0 = (0.5625, 0.59375, 0.53125)
EXT = {f: 'extrapolation' for f in range(1, 7)}
CUT = {f: 'chimera-cut' for f in range(1, 7)}
WALLS = {f: 'adiabatic' for f in range(1, 7)}
AIR = 'ideal-gas phase\nAir 28.959999\n'
GAS2 = 'ideal-gas phase\ndummy 10.0\n'
DROP = 'condensed-dispersed\ndummy 1\n'
E = '[ERROR] chimera-cut: '


def check(ok, what):
    global nfail
    if not ok:
        nfail += 1
        print('  FAIL: ' + what)


def box(o, h, n):
    return cd.box_nodes(o, h if isinstance(h, tuple) else (h,) * 3, n)


def G():
    return box((0.0, 0.0, 0.0), 0.25, (8, 8, 8))


def H(n=(5, 5, 5)):
    return box(H0, 0.1875, n)


def grid(xs, ys, zs):
    """nodes[k][j][i] of a box with these node planes"""
    return [[[(x, y, z) for x in xs] for y in ys] for z in zs]


def but(d, **kw):
    """faces d with some changed: but(EXT, f2='chimera-cut')"""
    out = dict(d)
    for k, v in kw.items():
        out[int(k[1:])] = v
    return out


def decks():
    C = box((0.1, 0.1, 0.1), 0.1, (3, 3, 3))
    one_coupling = E + 'block 3 face 1 would be written chimera (BC 102) in a phase whose blocks 2 and 1 are ' \
        'written cut-overlap (BC 105/106): a phase uses one overset coupling'
    two = {'gas': GAS2, 'air': AIR}
    chain_faces = {1: but(EXT, f2='chimera-cut'), 2: but(EXT, f1='chimera-cut', f2='chimera-cut'),
                   3: but(EXT, f1='chimera-cut')}
    chain = [box((-0.45, 0.0, 0.0), 0.1, (13, 10, 10)), box((0.0, 0.0, 0.0), 0.2, (10, 5, 5))]
    X = box((0.0, 0.0, 0.0), 0.25, (8, 4, 4))
    two_faces = {1: EXT, 2: but(EXT, f2='chimera-cut'), 3: but(EXT, f1='chimera-cut')}

    def two_owners(x1, x2):
        n2 = round((2.0 - x2) / 0.1)
        return [X, box((0.0, 0.0, 0.0), 0.1, (round(x1 / 0.1), 10, 10)),
                box((x2, 0.0, 0.0), ((2.0 - x2) / n2, 0.1, 0.1), (n2, 10, 10))]
    shared = E + 'block 1 is cut by blocks 2 and 3: cell (4, 1, 1) of block 1 is '
    sets = [G(), H(), box((5.0, 0.0, 0.0), 0.25, (4, 4, 4)), box((5.55, 0.0, 0.0), (0.075, 0.1, 0.1), (6, 10, 10))]
    sets_faces = {1: EXT, 2: CUT, 3: EXT, 4: but(EXT, f1='chimera-cut')}
    sets_phases = dict(phases={'gas': GAS2, 'air': AIR}, block_phase={1: 'gas', 2: 'gas', 3: 'air', 4: 'air'})
    off = ']) is declared chimera-cut, but BC-chimera = false: '
    conn = 'neither block of a cut-overlap pair may have a connection or periodic face inside the other (an owner ' \
        'made of connected blocks is not supported in this version)'
    xs = [0.0, 0.25, 0.5, 0.75, 1.0] + [1.0 + 0.004 * i for i in range(1, 26)] + [1.25, 1.5, 1.75, 2.0]
    ys = [0.0, 0.25, 0.465, 0.469, 0.473, 0.477, 0.481, 0.75, 1.0]
    G4 = box((0.0, 0.0, 0.0), 0.25, (4, 4, 4))
    G1G2 = [G4, box((1.0, 0.0, 0.0), 0.25, (4, 4, 4))]
    joined = {1: but(EXT, f2='connection'), 2: but(EXT, f1='connection')}
    gper = {'gper': {'type': 'periodic', 'faces': '3 4'}}
    drop = dict(phases={'drop': DROP}, block_phase={1: 'drop', 2: 'drop', 3: 'drop'})
    region = ': the cut region may not reach a connection or periodic face of the cut block'
    flow = ' cuts, retires or merges: an inlet or outlet may not lie on the cut region (a boundary that both blocks ' \
        'end on included)'
    inl = {'inl': {'type': 'inlet', 'g': '10.0', 'T': '300.0', 'yAir': '1.0'}}
    dinl = {'dinl': {'type': 'inlet', 'drop-gp': '10.0', 'drop-Tp': '300.0', 'drop-Vp': '10.0', 'drop-alphap': '0.0',
                     'drop-dp': '1e-5', 'drop-sigmap': '0.0', 'drop-distribution': 'Normal'}}
    outl = {'outl': {'type': 'outlet', 'p': '1.0e5'}}
    refused = [
        ('mg-levels', [G(), H((4, 4, 4))], {1: EXT, 2: CUT}, dict(params={'MG-levels': 2}),
         [E + 'MG-levels = 2 in [ATLAS-Parameters]: a mesh with chimera-cut faces is written for one grid level '
          '(set MG-levels = 1)']),
        ('chimera-off', [G(), H()], {1: EXT, 2: CUT}, dict(params={'BC-chimera': 'false'}),
         ['[ERROR] block 2 face 1 ([chimera-cut]) is declared chimera-cut, but BC-chimera = false: 25 of its cells '
          'would be written 100, a code no solver reads',
          '        set BC-chimera = true in [ATLAS-Parameters], or give the face another type']),
        ('one-block', [H()], {1: CUT}, {},
         ['[ERROR] block 1 face 1 ([chimera-cut]) is declared chimera-cut, but the mesh has no other block: 25 of its '
          'cells would be written 100, a code no solver reads']),
        ('a2-chimera', [G(), H(), C], {1: EXT, 2: CUT, 3: {f: 'chimera' for f in range(1, 7)}}, {}, [one_coupling]),
        ('a2-connection', [G(), H(), C], {1: EXT, 2: CUT, 3: {f: 'connection' for f in range(1, 7)}}, {},
         [one_coupling]),
        ('two-phases', [G(), H()], {1: EXT, 2: CUT}, dict(phases=two, block_phase={1: 'gas', 2: 'air'}),
         [E + 'block 2 face 1 overlaps block 1, which solves none of its phases: between two phases declare the '
          'face chimera (BC 104)']),
        ('phase-sets', [G(), H()], {1: EXT, 2: CUT}, dict(phases=two, block_phase={1: 'gas air', 2: 'gas'}),
         [E + 'blocks 1 and 2 overlap through chimera-cut but solve different phases (gas air / gas): both blocks '
          'of a cut-overlap solve the same phases']),
        ('coarse-inside', [box((0.0, 0.0, 0.0), 0.125, (16, 16, 16)), box((0.5, 0.5, 0.5), 0.25, (4, 4, 4))],
         {1: EXT, 2: CUT}, {},
         [E + 'block 2 (mean h 2.50E-01) lies wholly inside block 1 (mean h 1.25E-01) and is coarser than the '
          'block around it: the finer block owns the overlap, so every cell of block 2 would be retired and solved '
          'nowhere', '        refine block 2 below the cell size of block 1, or couple the two blocks with chimera']),
        ('narrow', [box((0.75, 0.0, 0.0), 0.25, (3, 4, 4)), box((0.9, 0.0, 0.0), 0.2, (5, 5, 5))],
         {1: but(EXT, f2='chimera-cut'), 2: but(EXT, f1='chimera-cut')}, {},
         [E + 'block 2 face 1: 25 ghost cells have no non-retired donor in block 1 (the overlap is narrower than '
          'two cells of block 2 beyond the cut)']),
        ('three-blocks', [G(), H(), box((1.2, 1.2, 1.2), 0.15, (4, 4, 4))], {1: EXT, 2: CUT, 3: CUT}, {},
         [(E + 'blocks 1, 2, 3 overlap at one point (', '): three-block cut overlaps are not supported')]),
        ('wall-inside', [G(), H()], {1: EXT, 2: but(CUT, f6='adiabatic')}, {},
         [E + 'block 2 face 6: 25 facelets of type 301 lie strictly inside block 1: in a cut-overlap pair a '
          'physical boundary may lie in the overlap only where both blocks end on it (the same wall, inlet, outlet, '
          'symmetry or axis)']),
        ('connection', [G(), box(H0, 0.1875, (3, 5, 5)), box((1.125, H0[1], H0[2]), 0.1875, (2, 5, 5))],
         {1: EXT, 2: but(CUT, f2='connection'), 3: but(CUT, f1='connection')}, {},
         [E + 'block 2 face 2: 25 facelets of the connection type 101 lie strictly inside block 1: neither block '
          'of a cut-overlap pair may have a connection or periodic face inside the other (an owner made of '
          'connected blocks is not supported in this version)']),
        ('lone-facelet', [G(), H()], {1: but(EXT, f1='chimera-cut'), 2: CUT}, {},
         [E + 'block 1 face 1: 64 facelets lie in no other block (a chimera-cut face must lie inside the block it '
          'overlaps; on the outer boundary of the mesh give it its physical type)']),
        ('partly-outside', [box((0.0, 0.0, 0.0), 0.25, (6, 5, 4)), box((0.9, 0.0, 0.0), (0.2, 0.18, 0.2), (5, 5, 5))],
         {1: but(WALLS, f2='g2'), 2: but(WALLS, f1='chimera-cut', f4='h4')},
         dict(sections={'g2': {'direction': 'yz', 'range1': '0.0 1.0 0.0 1.0', 'patch1': 'chimera-cut',
                               'range2': '1.0 1.25 0.0 1.0', 'patch2': 'adiabatic'},
                        'h4': {'direction': 'xz', 'range1': '0.9 1.5 0.0 1.0', 'patch1': 'chimera-cut',
                               'range2': '1.5 1.9 0.0 1.0', 'patch2': 'adiabatic'}}),
         [E + 'block 1 face 2: 4 facelets declared chimera-cut lie partly outside block 2: only a face inside the '
          'owner can be cut']),
        ('chain', chain + [box((1.05, 0.0, 0.0), 0.25, (8, 4, 4))], chain_faces, {},
         [(E + 'block 2 is cut by block 1 and owns its overlap with block 3: cell (',
           ' in the second: two cut overlaps of one block must not share cells')]),
        ('partners-shared', two_owners(0.7, 1.05), two_faces, {},
         [shared + 'a partner in the first pair and a partner in the second: two cut overlaps of one block must not '
          'share cells']),
        ('donor-partnered', two_owners(0.6, 1.05), two_faces, {},
         [shared + 'a donor in the first pair and a partner in the second: two cut overlaps of one block must not '
          'share cells']),
        ('owner-across', [box((0.0, 0.0, 0.0), 0.25, (8, 4, 4)), box((0.5, 0.3, 0.0), (0.2, 0.15, 0.2), (5, 9, 5))],
         {1: but(EXT, f4='g4'), 2: but(EXT, f1='h1', f2='h1', f3='chimera-cut')},
         dict(sections={'g4': {'direction': 'xz', 'range1': '0.0 0.5 0.0 1.0', 'patch1': 'extrapolation',
                               'range2': '0.5 1.5 0.0 1.0', 'patch2': 'chimera-cut', 'range3': '1.5 2.0 0.0 1.0',
                               'patch3': 'extrapolation'},
                        'h1': {'direction': 'yz', 'range1': '0.3 1.05 0.0 1.0', 'patch1': 'chimera-cut',
                               'range2': '1.05 1.65 0.0 1.0', 'patch2': 'extrapolation'}}),
         [E + 'block 2 face 1: 5 facelets declared chimera-cut lie partly outside block 1: a face of the owner must '
          'lie inside the block it cuts']),
        ('one-d', [box((0.0, 0.0, 0.0), (0.25, 1.0, 1.0), (8, 1, 1)),
                   box((0.55, 0.0, 0.0), (0.1, 1.0, 1.0), (5, 1, 1))],
         {1: EXT, 2: but(EXT, f1='chimera-cut', f2='chimera-cut')}, {},
         [E + 'block 2 face 1: a 1-D mesh has no cut-overlap']),
        ('no-partner', [box((0.0, 0.0, 0.0), (1.0, 0.5, 0.5), (1, 2, 2)), box((0.3, 0.0, 0.0), 0.1, (7, 10, 10))],
         {1: EXT, 2: but(EXT, f1='chimera-cut')}, {},
         [E + 'block 1 cell (1, 1, 1): open fraction 0.3000, below 0.5 - 1e-12, and no face neighbour of open '
          'fraction 0.5 - 1e-12 or more is free to merge with']),
        ('short-owner', [box((0.0, 0.0, 0.0), 0.25, (4, 4, 4)), box((0.6, 0.0, 0.0), 0.1, (6, 10, 10))],
         {1: but(EXT, f2='chimera-cut'), 2: but(EXT, f1='chimera-cut')}, {},
         [E + 'block 1 face 2: 16 ghost cells have no donor in block 2 (block 2 extends less than two cells of block '
          '1 beyond the face)']),
        ('cut-in-two', two_owners(0.6, 0.7), two_faces, {},
         [E + 'blocks 1, 2, 3 overlap at one point ( 6.2500000E-01,  1.2500000E-01,  1.2500000E-01): three-block '
          'cut overlaps are not supported']),
        ('wall-cut-side', [box((0.0, 0.0, 0.0), 0.25, (6, 4, 4)), box((0.9, 0.0, 0.0), 0.2, (5, 5, 5))],
         {1: but(EXT, f2='adiabatic'), 2: but(EXT, f1='chimera-cut')}, {},
         [E + 'block 1 face 2: 16 facelets of type 301 lie strictly inside block 2: in a cut-overlap pair a physical '
          'boundary may lie in the overlap only where both blocks end on it (the same wall, inlet, outlet, symmetry '
          'or axis)']),
        ('periodic-inside', [G(), H()], {1: EXT, 2: but(CUT, f3='hper', f4='hper')},
         dict(sections={'hper': {'type': 'periodic', 'faces': '3 4'}}),
         [E + 'block 2 face 3: 25 facelets of the connection type 201 lie strictly inside block 1: ' + conn]),
        ('connection-103', [G(), H(), box((H0[0], H0[1], H0[2] + 0.9375), 0.1875, (5, 5, 2))],
         {1: EXT, 2: but(CUT, f6='connection'), 3: but(EXT, f5='connection')},
         dict(phases=two, block_phase={1: 'gas', 2: 'gas', 3: 'air'}),
         [E + 'block 2 face 6: 25 facelets of the connection type 103 lie strictly inside block 1: ' + conn]),
        ('phase-sets-off', sets, sets_faces, dict(params={'BC-chimera': 'false'}, **sets_phases),
         ['[ERROR] block 2 face 1 ([chimera-cut' + off + '25 of its cells would be written 100, a code no solver reads',
          '[ERROR] block 4 face 1 ([chimera-cut' + off + '100 of its cells would be written 100, a code no solver '
          'reads']),
        ('connection-cut', G1G2 + [box((0.3, 0.3, 0.3), 0.1, (5, 4, 4))], {**joined, 3: CUT}, {},
         [E + 'block 1 face 2: 4 facelets of the connection type 101 lie on cells of block 1 that block 3 cuts or '
          'retires' + region]),
        ('periodic-cut', [G4, box((0.3, 0.2, 0.3), 0.1, (4, 4, 4))], {1: but(EXT, f3='gper', f4='gper'), 2: CUT},
         dict(sections=gper),
         [E + 'block 1 face 3: 4 facelets of the connection type 201 lie on cells of block 1 that block 2 cuts or '
          'retires' + region]),
        ('periodic-drop', [G4, box((0.3, 0.0, 0.3), 0.1, (4, 6, 4))],
         {1: but(EXT, f3='gper', f4='gper'), 2: but(CUT, f3='symmetry')}, dict(sections=gper, **drop),
         [E + 'block 1 face 3: 4 facelets of the connection type 201 lie on cells of block 1 that block 2 retires, or '
          'cuts across this face' + region]),
        ('sector-cut', [G4, box((0.3, 0.3, 0.2), 0.1, (4, 4, 4))],
         {1: but(EXT, f5='axisymmetric', f6='axisymmetric'), 2: CUT}, {},
         [E + 'block 1 face 5: 4 facelets of type 200 lie on cells of block 1 that block 2 cuts, retires or merges: on '
          'a 3-D mesh the cut region may not reach the k faces joined as a sector (axisymmetric, 200)']),
        ('inlet-shared', [X, box((0.0, 0.25, 0.25), 0.1, (6, 5, 5))], {1: but(EXT, f1='inl'), 2: but(CUT, f1='inl')},
         dict(sections=inl),
         [E + 'block 1 face 1: 12 facelets of the inflow or outflow type 404 lie on cells of block 1 that block 2' +
          flow]),
        ('inlet-cut', [X, box((0.2, 0.25, 0.25), 0.1, (5, 5, 5))], {1: but(EXT, f1='inl'), 2: CUT},
         dict(sections=inl),
         [E + 'block 1 face 1: 12 facelets of the inflow or outflow type 404 lie on cells of block 1 that block 2' +
          flow]),
        ('inlet-partner', [X, box((0.3, 0.0, 0.0), (0.1, 0.25, 0.25), (5, 4, 4))],
         {1: but(EXT, f1='inl'), 2: but(EXT, f1='chimera-cut', f2='chimera-cut')}, dict(sections=inl),
         [E + 'block 1 face 1: 16 facelets of the inflow or outflow type 404 lie on cells of block 1 that block 2' +
          flow]),
        ('outlet-shared', [X, box((1.4, 0.25, 0.25), 0.1, (6, 5, 5))], {1: but(EXT, f2='outl'), 2: but(CUT, f2='outl')},
         dict(sections=outl),
         [E + 'block 1 face 2: 12 facelets of the inflow or outflow type 406 lie on cells of block 1 that block 2' +
          flow]),
    ]
    cut = [
        ('chimera-104', [G(), H(), C], {1: EXT, 2: CUT, 3: {f: 'chimera' for f in range(1, 7)}},
         dict(phases=two, block_phase={1: 'gas', 2: 'gas', 3: 'air'}), [(2, 1)]),
        ('chain-apart', chain + [box((1.9, 0.0, 0.0), 0.25, (5, 4, 4))], chain_faces, {}, [(1, 2), (2, 3)]),
        ('two-owners', two_owners(0.6, 1.4), two_faces, {}, [(2, 1), (3, 1)]),
        ('one-owner-two', [box((0.0, 0.0, 0.0), 0.25, (4, 4, 4)), box((1.2, 0.0, 0.0), 0.25, (4, 4, 4)),
                           box((0.6, 0.0, 0.0), 0.1, (10, 10, 10))],
         {1: but(EXT, f2='chimera-cut'), 2: but(EXT, f1='chimera-cut'),
          3: but(EXT, f1='chimera-cut', f2='chimera-cut')}, {}, [(3, 1), (3, 2)]),
        ('phase-set-pairs', sets, sets_faces, sets_phases, [(2, 1), (4, 3)]),
        ('coarse-facelets', [grid(xs, ys, ys), box((0.5, 0.25, 0.25), 0.05, (10, 10, 10))], {1: EXT, 2: CUT},
         dict(log=['[WARNING] chimera-cut: block 2 owns its overlap with block 1 but is coarser than block 1 on 20 '
                   'of 600 cut facelets (h ratio up to 12.5000): second order is not guaranteed there']), [(2, 1)]),
        ('connection-partner', G1G2 + [box((0.3, 0.0, 0.0), (0.105, 0.25, 0.25), (4, 4, 4))],
         {**joined, 3: but(EXT, f1='chimera-cut', f2='chimera-cut')}, {}, [(3, 1)]),
        ('connection-drop', G1G2 + [box((0.3, 0.3, 0.3), 0.1, (5, 4, 4))], {**joined, 3: CUT},
         dict(prefix='drop', **drop), [(3, 1)]),
        ('inlet-apart', [X, box((0.55, 0.25, 0.25), 0.1, (6, 5, 5))], {1: but(EXT, f1='inl'), 2: CUT},
         dict(sections=inl), [(2, 1)]),
        ('inlet-drop', [X, box((0.0, 0.25, 0.25), 0.1, (6, 5, 5))], {1: but(EXT, f1='dinl'), 2: but(CUT, f1='dinl')},
         dict(prefix='drop', sections=dinl, **drop), [(2, 1)]),
    ]
    return refused, cut


def found(expect, lines):
    """a whole line, or (head, tail) of a line naming a point"""
    if isinstance(expect, tuple):
        return any(ln.startswith(expect[0]) and ln.endswith(expect[1]) for ln in lines)
    return expect in lines


def main(atlas):
    os.chdir(os.path.dirname(os.path.abspath(__file__)))
    refused, cut = decks()
    for name, blocks, faces, opts, expect in refused:
        d = '_run-' + name
        cd.write_deck(d, blocks, faces, sections=dict({'adiabatic': cd.WALL}, **opts.get('sections', {})),
                      params=opts.get('params'), phases=opts.get('phases'), block_phase=opts.get('block_phase'))
        rc, log = cd.run_bcb(atlas, d)
        out = os.path.join(d, 'fromATLAStoSolver')
        written = [f for f in (os.listdir(out) if os.path.isdir(out) else []) if f.endswith(('bc.txt', 'cut.txt'))]
        lines = [ln.rstrip() for ln in log.split('\n')]
        missing = [m for m in expect if not found(m, lines)]
        check(rc == 1 and not missing and not written,
              '%s: exit %d, missing %s, written %s' % (name, rc, missing, written))
        stop = [ln for ln in lines if ln.startswith('[ERROR]')]
        print('  %-15s exit %d: %s' % (name, rc, stop[0] if stop else '(no [ERROR] line)'))
    for name, blocks, faces, opts, deck_pairs in cut:
        d = '_run-' + name
        cd.write_deck(d, blocks, faces, sections=dict({'adiabatic': cd.WALL}, **opts.get('sections', {})),
                      phases=opts.get('phases'), block_phase=opts.get('block_phase'))
        rc, log = cd.run_bcb(atlas, d)
        check(rc == 0, '%s: BCB exit %d' % (name, rc))
        if rc != 0:
            continue
        lines = [ln.rstrip() for ln in log.split('\n')]
        for want in opts.get('log', []):
            check(want in lines, '%s: no line %r' % (name, want))
        out = os.path.join(d, 'fromATLAStoSolver')
        if name == 'phase-set-pairs':
            gids = {}
            for ph, zones, dp in (('gas', [1, 2], (2, 1)), ('air', [3, 4], (4, 3))):
                c = cd.read_cut(os.path.join(out, ph + '-cut.txt'))
                check([p[:2] for p in c.get('PAIRS', [])] == [['2', '1']], name + ': %s PAIRS %s' % (ph, c['PAIRS']))
                gids[ph] = (max(int(t[5]) for t in c['CELLS']), len(c['CELLS']))
                rc2, txt = cd.run_check(d, ph, zones=zones)
                check(rc2 == 0, '%s: check-cut.py fails on %s:\n%s' % (name, ph, txt))
                bad2 = cd.line2_problem(os.path.join(out, ph + '-cut.txt'), log, [dp])
                check(not bad2, name + ': ' + bad2)
                bad3 = cd.order_problems(d, ph)
                check(not bad3, '%s: %s-cut.txt out of order in %s' % (name, ph, bad3))
            check(gids['air'][0] > gids['air'][1], name + ': no group id of air-cut.txt above its CELLS count %s'
                  % (gids['air'],))
            print('  %-15s exit 0: gas and air one pair each; air-cut.txt group ids up to %d, %d CELLS lines'
                  % (name, gids['air'][0], gids['air'][1]))
        elif name == 'chimera-104':
            recs = open(os.path.join(out, 'air-bc.txt')).read().split('\n')
            n104 = sum(1 for ln in recs if len(ln.split()) == 6 and ln.split()[5] == '104')
            check(n104 > 0, name + ': no record 104 in air-bc.txt')
            check(not os.path.exists(os.path.join(out, 'air-cut.txt')), name + ': air-cut.txt written')
            rc2, txt = cd.run_check(d, 'gas', zones=[1, 2])
            check(rc2 == 0, name + ': check-cut.py fails on the gas phase:\n' + txt)
            bad2 = cd.line2_problem(os.path.join(out, 'gas-cut.txt'), log, deck_pairs)
            check(not bad2, name + ': ' + bad2)
            bad3 = cd.order_problems(d, 'gas')
            check(not bad3, name + ': gas-cut.txt out of order in ' + bad3)
            print('  %-15s exit 0: %d records 104 in air-bc.txt; gas-cut.txt passes check-cut.py' % (name, n104))
        else:
            ph = opts.get('prefix', '')
            fcut = os.path.join(out, (ph + '-' if ph else '') + 'cut.txt')
            c = cd.read_cut(fcut)
            pairs = c.get('PAIRS', [])
            check([tuple(int(x) for x in p[:2]) for p in pairs] == deck_pairs, name + ': PAIRS %s' % pairs)
            rc2, txt = cd.run_check(d, ph)
            check(rc2 == 0, name + ': check-cut.py fails:\n' + txt)
            bad2 = cd.line2_problem(fcut, log, deck_pairs)
            check(not bad2, name + ': ' + bad2)
            bad3 = cd.order_problems(d, ph)
            check(not bad3, name + ': cut.txt out of order in ' + bad3)
            print('  %-15s exit 0: PAIRS %s' % (name, '; '.join(' '.join(p[:2]) for p in pairs)))
    print('IG-cut-refusals: %s (%d failures)' % ('PASSED' if nfail == 0 else 'FAILED', nfail))
    return 1 if nfail else 0


if __name__ == '__main__':
    sys.exit(main(os.path.abspath(sys.argv[1])))
