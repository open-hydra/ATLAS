# Block Connectivity — `connection`, `chimera` and `chimera-cut`

BCB couples blocks in three different ways. They are not interchangeable: they have
different mesh requirements, different accuracy, and different failure modes.
This page describes how each is resolved, what the mesh must provide, and where
the limits are.

| | `connection` | `chimera` | `chimera-cut` |
|---|---|---|---|
| Mesh requirement | interfaces conform: matching face centers | blocks overlap in space | blocks overlap in space |
| Coupling | one receiver facelet ↔ one donor cell | receiver ghost cell ↔ weighted set of donor cells | the finer block's boundary cuts the other block's cells |
| Conservative | yes | no (interpolation) | yes |
| Cost | cheap (distance search) | overlap search over donor cells | clipping of the cells along the cut |
| Output ID | `101` (`103` across phases) | `102` | `105`, `106` and `<prefix>cut.txt` |

!!! tip "Prefer `connection` whenever the mesh allows it"
    If the two grids share the interface facelets, `connection` is exact,
    conservative and much cheaper. Reach for `chimera` only when the grids
    genuinely do not conform.

---

## `connection`

Two facelets are connected when their **face centers coincide within `1e-3` of
the facelet spacing** (Euclidean distance; the spacing of a facelet is the
distance from its center to the nearest center of its own face, and the smaller
of the two is taken), so the rule is the same at every mesh scale. The
orientation map `c1..c4` in the
output is then derived from the covariant/contravariant bases of the two faces,
so the blocks may be rotated or index-reversed with respect to each other.

Requirements:

- The interface must be discretised identically on both sides: same facelet
  count and same node positions on the shared surface. The distribution *normal*
  to the interface is free — the two blocks may be refined differently in the
  direction crossing the interface.
- Matching is searched **between different blocks only**. A face cannot connect
  to another face of the same block; use `periodic` for that.
- `BC-force-connect` (default `true`) extends the search to facelets whose BC is
  not `connection`, so a large face declared `symmetry` will pick up the
  facelets that happen to match a neighbouring block and keep symmetry
  elsewhere. Set it to `false` to search only the declared `connection` faces,
  which is faster on large meshes.
  A face declared with another BC (wall, inlet, periodic, ...) whose cells coincide with another
  block is overwritten by the connection there; BCB prints one LOG line per such face, and a WARNING
  only when a declared section is left with no cell on the face.

---

## `chimera`

Enabled with `BC-chimera = true`. For every receiver facelet BCB takes the
**two ghost cells** behind it and finds all donor cells that overlap them:

- Donors are the **interior** cells of the **other** blocks. A block never
  donates to itself, and the ghost cells of a donor block are not donors.
- Each donor's weight is its intersection volume divided by the total
  intersection volume of that ghost cell, so the weights of one ghost layer
  **sum to 1**. Donors contributing less than `1e-6` of the receiver cell volume
  are dropped, at every mesh scale; a receiver cell without volume takes no donor.
- The intersection volumes come from clipping the two cells split into 24
  tetrahedra each, through their centroid and face centres: exact for planar
  faces and for thin overlaps, and a consistent planar model of warped (bilinear)
  faces, whose 24 tetrahedra have exactly the trilinear volume of the cell: the
  volume BCB and the solvers give the cell (the integral of the Jacobian of the
  trilinear map of its nodes, exact on twisted faces too). The weights are ratios
  of these volumes.
- The `i` and `j` faces are always searched; the `k` faces only on a full 3-D
  mesh.
- `chimera.log` (`chimera<m>.log` on multigrid level `m > 1`, named like
  `bc<m>.txt`) lists every receiver of that level with its total intersected
  volume against its real volume and, when more than one block donates to it,
  the volume per donor block. A receiver closes ("Volume division succesful")
  when the total, or the largest per-block sum where donor blocks overlap each
  other, is within `1e-3` of its volume; "not checkable" means some of its nodes
  lie outside every donor (a rim cell), "failed" that all nodes are covered but
  the volumes do not close. A ratio below 1 means the ghost cell is only partly
  covered — see [Limitations](#limitations).

`BC-force-chimera` (default `false`) extends the search to every unresolved
facelet whatever its declared type, for partial interfaces — a block facing only
a strip of a larger one. Facelets whose two ghost layers both find donors become
`102`; the others keep their own BC, among them a facelet that reaches the other
block by a sliver with one ghost layer only. Leave it off when the overlap
regions are declared explicitly: BCB then only searches the `chimera` faces,
which is considerably faster.

Ordering: `connection` is always resolved first, so with `BC-chimera = true` a
face declared `connection` keeps its exact matching. Only the facelets matching
failed on are handed to the overset search.

---

## `chimera-cut`

A conservative overset coupling: where two blocks overlap, the finer one **owns** the overlap and the other is
**cut** along the owner's boundary. The cells of the cut block inside the owner are retired (solved nowhere), the
cells its boundary crosses keep their open part, and every boundary facelet of the owner exchanges its flux with the
cut cells it crosses, through **pieces**: the parts of the facelet inside each cut cell. Mass, momentum and energy
leaving one block enter the other, to round-off.

Enabled with `BC-chimera = true`. Declare `chimera-cut` on every face of a block that lies inside the other block of
the pair, on whichever block it belongs to: a refined block inside a background declares its own faces, while the
background's faces, outside the refined block, keep their physical types:

```ini
[ATLAS-Parameters]
BC-chimera = true

[BCB-Block1]          ; the background block: no face inside block 2
face1 = wall_cold
face2 = outlet
...

[BCB-Block2]          ; the refined block, inside block 1
face1 = chimera-cut
face2 = chimera-cut
...
```

When the two blocks reach into each other (a refined block reaching beyond the background's boundary), the faces of
both blocks that lie inside the other block are declared `chimera-cut`, the background's as well.

A `chimera-cut` facelet is paired with the block its first ghost cell lies in. Of a pair, the **owner** is the block
with the smaller mean cell size over its cells whose node mean lies inside the other block; the size of a cell is
`V^(1/3)` on a 3-D mesh and `sqrt(V / t)` on a 2-D or wedge mesh, `t` the mean length of its four k-edges. Sizes
within 1 % of each other give the overlap to the lower block number. BCB warns when the owner is coarser than the cut
block on some of its facelets, and when it is finer by a ratio below 0.625:

```
[WARNING] chimera-cut: block H owns its overlap with block G but is coarser than block G on N of M cut facelets (h ratio up to X): second order is not guaranteed there
[WARNING] chimera-cut: block H is finer than block G by a ratio R at the cut: ratios below 0.625 were not verified
```

and prints two lines per pair: `[LOG] chimera-cut: block H owns its overlap with block G (h ratio R): n cut, n
retired cells, n pieces, n groups` and `[LOG] chimera-cut: blocks H and G: snap S m, ru U (the factor of the
round-off tolerances of the cut)`.

What BCB writes, besides the records of the other faces:

- `105` on the owner's facelets: the donors of its two ghost layers are cells of the cut block that are not retired
  (a merged pair of cells counts once, at its first cell in `(k, j, i)` order), with positive weights summing to 1;
- `106` on the cut block's facelets: the donors are cells of the owner, interior or in its first ghost layer across
  one face (never an edge or corner ghost cell), with trilinear weights summing to 1. The cell behind a `106`
  facelet is cut or retired, never untouched (merged or not): the owner covers the facelet whole, which puts the part
  of the cell next to it in its covered volume unless a piece of the owner lies on the facelet, and a piece makes the
  cell cut (argued from the cut and four probe decks, not tested by a unit test; ICE stops on a `106` record on an
  uncut cell when it reads the files);
- `<prefix>cut.txt` beside `<prefix>bc.txt`: the cut cells and their open volume and centroid, the faces of the cut
  cells whose open part is not the whole face, the pieces, and the retired cells with their donors in the owner
  (format in [Output Files](./output.md#the-cut-file)). A phase without a pair gets no `cut.txt`, and a stale one is
  removed.

How the overlap is cut:

- Every cell is split into 24 tetrahedra (centroid, face centre, edge), and the owner's boundary triangles are
  clipped by them. A point within the **snap** of a plane lies on it: `1e-12` of the smallest cell size of the pair,
  or `64 eps` (`eps` the double-precision round-off, `2.2e-16`) of the largest coordinate of its nodes when that is
  larger, as on cells smaller than `1.4e-2` of their distance from the origin. The round-off tolerances of the checks
  of the cut grow by the same factor `ru` (the snap over `1e-12` of the smallest cell size), the closure up to
  `5e-10 h^2`; the second `[LOG]` line of each pair gives its snap and `ru`, line 2 of `cut.txt` the largest `ru`
  of the phase's pairs. A face of the owner lying
  on a node plane of the cut block gives its pieces to the cell outside the owner.
- A cell of the cut block is **retired** when its open fraction (open volume over volume) is `1e-13` or less and it
  holds no piece, **cut** when it holds a piece or its open fraction is below `1 - 1e-12`, untouched otherwise.
- A cut cell with less than half of its volume open is **merged** with one face neighbour that is not retired, has
  at least half of its own volume open and is not merged yet: the one of the largest score (from the cell's open
  centroid to the neighbour, along the sum of the cell's pieces), the first of `i-, i+, j-, j+, k-, k+` among scores
  within `1e-9` of each other. A fraction within `1e-12` of one half counts as one half: a face of the owner on a
  mid-plane of the cut block's cells gives the same groups whatever the round-off. A solver reading `cut.txt`
  recomputes the fractions from the written volumes and accepts an unmerged cut cell down to `0.5 - 1e-9`.
- The position an uncut cell stands for, in every weight and in `cut.txt`, is its **24-tetrahedron centroid**: with
  `c` the mean of its 8 nodes, `m_f` the mean of the 4 nodes of face `f` and `(q_e, q_e+1)` the edges of that face,
  `v = (m_f - c) . ((q_e - c) x (q_e+1 - c)) / 6` and `x = (c + m_f + q_e + q_e+1) / 4` for each of the 24
  tetrahedra; the centroid is `sum(v x) / sum(v)` and `sum(v)` the cell volume. It is the node mean on a
  parallelepiped, not on a sheared, wedge or twisted cell. Four cells pin it (to `2e-13 h`):

  | Cell (corner `abc` = node `(i-1+a, j-1+b, k-1+c)`) | Centroid | Volume |
  |---|---|---|
  | cube, corner at `(a, b, c)` | `(0.5, 0.5, 0.5)` | `1` |
  | sheared, corner at `(1 if a = 1 else b/2 + c/4, b, c)` | `(2/3, 13/30, 7/15)` | `5/8` |
  | wedge, corner at `(a, (1+b) C, (2c-1)(1+b) S)`, `C`, `S` = cos, sin 2.5 deg | `(0.5, 14/9 C, 0)` | `3 C S` |
  | cube with corner `111` at `(1, 1, 1.5)` | `(14/27, 14/27, 491/864)` | `9/8` |

Faces inside the overlap: a physical boundary may lie in the overlap only where **both** blocks end on it (the same
wall, symmetry or axis; an inlet or outlet only in a pair of dispersed phases, below): there the cut block's facelets
of cut cells keep their open part and their BC.
A physical face of one block strictly inside the other (a body inside the overlap), or a connection or periodic face
of one block inside the other (an owner made of connected blocks), stops BCB.

The **cut region** of a pair is the set of cells of the cut block that the owner cuts or retires, and the whole cells
merged with a small cut cell (the partners of the groups). It may not reach a `connection` or `periodic` face of the
cut block: BCB stops on a record `101` or `201` on a cut or retired cell (a partner may carry one), as MOSE does at
set-up; in a pair that solves dispersed phases only, on a retired cell or on a cut cell whose face the owner covers in
part, as ICE does. On a 3-D mesh it may not reach a k face declared `axisymmetric` either (`200`, the two k faces
that MOSE joins as a sector): BCB stops on a record `200` on a cut, retired or merged cell. In a pair that solves a
gas phase, an inlet or outlet (records `401`-`408`, `410`, `420`) may not lie on the cut region either. The rule is
wider than a boundary that both blocks end on: BCB stops on an inflow or outflow record on any cut, retired or merged
cell, whether or not the owner reaches that boundary, as MOSE does at set-up. In a pair that solves dispersed phases
only, BCB adds no inlet or outlet stop, since ICE accepts one there (IGLOO stops on a covered dispersed inlet at its
own set-up). These stops act on `chimera-cut` pairs only: a `chimera` face is not concerned.

BCB stops, naming the block, face or cell, when (a block by its number in the deck, `n` of `[BCB-Block<n>]`; the
files of a phase number the blocks of that phase in their deck order):

- `MG-levels` is above 1 (a cut-overlap mesh has one grid level), or the mesh is 1-D;
- a `chimera-cut` face is declared with `BC-chimera = false`, or on a mesh of one block;
- a `chimera-cut` facelet lies in no other block, or in two (three blocks joined by `chimera-cut` must not overlap at
  one point), or the two blocks of a pair do not solve the same phases;
- a record `102` would be written in a phase holding a pair (one overset coupling per phase; a `104` toward another
  phase is legal beside a cut);
- the cut block lies wholly inside a finer owner (every cell would be retired);
- a facelet of the cut block declared `chimera-cut` lies partly outside the owner, or one of the owner partly outside
  the cut block (the part outside would carry no flux), the owner's ghost cells find no cut cell or active cell beyond
  the cut (an overlap narrower than two owner cells), or the cut block's ghost cells or retired cells find no donor in
  the owner;
- a cut cell has less than half of its volume open and no neighbour free to merge with;
- a block cut by two owners has a face between cells of both cuts, or a cell cut, retired or merged in both cuts,
  or in one cut and a donor of the other owner's ghost cells (a donor of both is legal); or a block cut by one block
  and owner of its overlap with another uses the same cells in both (two cut overlaps of one block must not share
  cells);
- the cut region reaches a `connection`, `periodic` or (3-D) `axisymmetric` face of the cut block, or, with a gas
  phase, an inlet or outlet (above);
- a cell of a pair is flat or inverted: its signed volume (the sum over its 24 tetrahedra) is not above `1e-12` of
  the cube of its node-box diagonal;
- the cells of a pair are too small for their coordinates in double precision (`ru` above `1e6`);
- a check on the cut itself fails (closure of a cut cell, its covered volume, the volume of the overlap).

Limits of this version: one grid level (`MG-levels = 1`), and one process: MDB refuses to split a cut-overlap mesh
(it stops on `<prefix>cut.txt`, see [MDB](../mdb/index.md)). `scripts/check-bc.py` reads the records `105`/`106` like
a `102` and checks that every donor lies in its block: a `105` donor in the interior, a `106` donor in the interior or
the first ghost layer across one face (one index `0` or `N+1`, the other two inside).

---

## Limitations

!!! warning "Partially covered facelets are reported as if fully covered"
    This is the limit to keep in mind when generating a mesh for chimera.

    At the rim of an overlap a receiver ghost cell is only partly inside the
    donor block — say a fraction φ of its volume. BCB still normalises the donor
    weights to sum to 1, so the payload looks exactly like a fully covered cell:
    **the coverage fraction φ is not written to `bc.txt` and cannot be recovered
    from it**. The solver has no way to know the facelet is a hybrid, and applies
    the interpolated flux over its *whole* area.

    Consequences on such a facelet:

    - the ghost state is reconstructed from whatever sliver is covered, which for
      small φ is an extrapolation rather than an interpolation;
    - mass, momentum and energy crossing it are over-counted by roughly `1/φ`,
      because the uncovered part is physically a wall or a symmetry plane that
      should carry no mass or energy flux at all;
    - the momentum balance additionally loses the pressure force acting on the
      uncovered part.

    For an internal flow this is a steady, one-signed error that accumulates —
    do not size a duct or a pipe interface so that its rim lands in the middle
    of a coarse cell.

    **What to do**: make overlaps end on a cell boundary rather than mid-cell,
    or make the interface conform and use `connection`, which has no partial
    facelets — a facelet there is either fully matched or not matched at all.
    `chimera.log` tells you which receivers are affected: compare the reported
    total volume with the real volume.

!!! danger "Both ghost layers must find donors"
    The overlap has to be deep enough to contain **two** ghost cells of the
    receiver, measured against the donor block's *interior* cells. If one layer
    of a facelet declared `chimera` or `connection` finds nothing, BCB writes a
    donor count of `0` for it and prints a `[WARNING] chimera: ...` line for the
    face, and MOSE aborts at read time (`... donor volume fractions summing to
    ~0 ...`).

    Ghost cells are built by linear extrapolation of the boundary nodes, not
    from the donor mesh, so on a strongly curved or stretched boundary they
    drift away from the true geometry. Leave margin beyond the bare two cells.

!!! danger "A `chimera` face that finds no donor at all is inert in MOSE"
    Such a facelet keeps ID `100` (the unresolved connectivity marker). MOSE has
    no case for `100`: the line is read without error and no boundary flux is
    ever applied to that facelet, and nothing warns you at run time. BCB prints
    a `[WARNING] chimera: ...` line with the count of such facelets per face;
    check for it, or for `100` entries in the ID histogram of `bc.txt`, before
    running.

!!! note "Overset coupling is not conservative"
    Even with full coverage, the two sides of a chimera interface solve
    independent Riemann problems on interpolated states, so the mass leaving one
    block does not exactly equal the mass entering the other. This is inherent
    to the method, not a BCB limitation. Where conservation matters, use
    `connection`, or correct the interface mass flux globally in the solver.

---

## Checklist for mesh generation

- Conforming interface? Use `connection`, and write the shared nodes so the face
  centers agree to better than `1e-3` of the facelet spacing.
- Overlapping grids? Give at least two receiver cells of overlap, plus margin
  where the boundary is curved or stretched.
- Ending an overlap part-way across a face? Align the rim with a cell boundary
  of the coarser block.
- After running BCB: no `[WARNING] chimera` line in its output (no `100` in
  `bc.txt`, no donor count of `0`), and the `chimera.log` closure at 1 for every
  receiver you care about, on every multigrid level.
- Cut overlap? Make the overlapping block the finer one, give its boundary two of its own cells of the other block
  beyond the cut, and let physical boundaries in the overlap be common to both blocks.
  `scripts/check-cut.py <mesh.tec> <bc.txt> <cut.txt>` checks the written files against the mesh.

## Next

- [BC Types](./bc-types.md)
- [Output Files](./output.md)
