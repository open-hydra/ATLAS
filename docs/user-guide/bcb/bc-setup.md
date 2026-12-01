# BCB Boundary Condition Setup

This page covers the full BCB input setup:

- global parameters and solver settings (`[ATLAS-Parameters]`);
- block-level face assignment (`[BCB-BlockN]`);
- uniform, spatially-varying, and multipatch BC definitions;
- special multipatch cases;
- multigrid considerations

---

## Block Face Mapping

BCB assigns BCs to block faces based on the face mapping defined in the `[BCB-BlockN]` sections. Each face of a block is numbered according to the following convention:

<figure style="margin-top: -90px; margin-bottom: -90px; overflow: hidden;">
  --8<-- "docs/user-guide/bcb/images/block-faces.svg"
</figure>

!!! warning
    The face numbering convention is fixed and cannot be changed. It is the user's responsibility to ensure that the mesh and the BC sections follow the user's intended mapping.

---

## File Structure

A BCB input file is a standard INI file with three kinds of sections:

1. **`[ATLAS-Parameters]`** — optional global solver settings.
2. **`[BCB-BlockN]`** — one per mesh block; maps each face to a named BC section.
3. **Named BC sections** — define the actual boundary condition models.

```ini
[ATLAS-Parameters]
MG-levels = 2

[BCB-Block1]
face1 = inlet_main
face2 = out
face3 = symmetry
face4 = wall_hot

[inlet_main]
type = inlet
g = 2000.0
T = 300.0

[out]
type = outlet
p = 1.0e+5

[wall_hot]
type = wall
T = 1200.0
```

### `[ATLAS-Parameters]` keys

| Key | Default | Description |
|-----|---------|-------------|
| `BCB-file` | `input.ini` | Path to the BCB INI input file |
| `MG-levels` | `1` | Number of multigrid grid levels to generate |
| `BC-force-connect` | `true` | Automatically resolve block-to-block connections |
| `BC-chimera` | `false` | Run the overset search on the faces declared `chimera`, and the cut of the overlap on the faces declared `chimera-cut`; faces declared `connection` keep the standard face-center matching |
| `BC-force-chimera` | `false` | Extend the overset search to every unresolved facelet regardless of its declared type. Use it for partial interfaces (a block facing only a strip of a larger one): the facelets that find donors become chimera, the others keep their own BC |

### `[BCB-BlockN]` keys

| Key | Description |
|-----|-------------|
| `face1` … `face6` | Name of the BC section assigned to each face (up to 6 for 3-D blocks) |
| `phase` | Space-separated list of phase names active in this block (omit to use all phases) |

Faces 1 and 2 must be listed on 2-D and 3-D meshes: BCB stops with `[ERROR] Missing face entry for face <f> in block <b>` when one of them is not. A face 3 to 6 that is not listed is not refused. On 2-D plane or axisymmetric meshes (a single cell in k) BCB assigns it `null` (plane) or `axisymmetric` (axisymmetric, on a wedge whose k direction turns from y towards z; on a wedge that turns from z towards y its records are written with type `0`, as for `null`); on a 3-D mesh its records are written with type `0`, as for `null`, and no warning, so list every face of a 3-D block. MOSE stops at set-up on an `axisymmetric` (`200`) face 1 to 4: on a 2-D axisymmetric mesh run in MOSE, list faces 3 and 4 and give the face on the axis `symmetry`.

**Multi-phase example** — restricting a block to a single phase:

```ini
[BCB-Block1]
phase = gas
face1 = symmetry
face2 = out

[BCB-Block2]
phase = solid
face1 = wall_hot
face2 = symmetry
```

---

## Spatially-Varying BCs

### Uniform (single patch)

The simplest case: one BC section applied uniformly to the whole face.

```ini
[BCB-Block1]
face4 = wall_hot

[wall_hot]
type = wall
T = 500.0
```

### Varying via external file

A single-patch face can have spatially-varying scalar data read from external ASCII files.
Add a `direction` key to specify the coordinate direction and add one or more `*-file` keys
pointing to data files.

```ini
[isoth]
type = wall
direction = xt          ; variation along x and theta
T-file = Twall.dat      ; two-column or tabular data file
```

Supported `direction` values:

| String | Meaning |
|--------|---------|
| `x`, `y`, `z` | Cartesian coordinates |
| `r`, `t` | Cylindrical radius and theta (degrees in the file, converted internally) |
| `i`, `j`, `k` | Mesh indices (triggers index-based cell assignment) |

Two-direction combination strings (`xt`, `rt`, `xy`, …) activate 2-D bilinear interpolation.

Supported `*-file` keys: `ks-file`, `q-file`, `T-file`, `Tref-file`, `hconv-file`, `qrad-file`,
`eps-file`, `alpha-file`, `beta-file`, `g-file`, `krho-file`, `a-file`, `n-file`, `pRef-file`,
`rhoGrain-file`, `SF-file`, `mach-file`, `p-file`, `phi-file`, `hv0-file`. There is no `Taf-file`: the flame temperature of a grain
comes from its `eq-CEA-file` alone.

A one-direction file holds one `coordinate value` pair per row, coordinates in order (increasing or
decreasing; a decreasing file is read as the same rows in increasing order): a row that is not two numbers
is skipped with `[WARNING] table file ...`, a coordinate that turns back is refused (`[ERROR] table file ...:
the coordinate column is not monotone at row n`), and a file without any row of two numbers is refused
(`[ERROR] BC file ... has no data row`).

Mass-flux varying along `y` from a file:

```ini
[inflow]
type = inlet
direction = y
g-file = mfile.txt
T0 = 500.0
```

When `direction` is coordinate-based (`x`/`y`/`z`/`r`/`t`) and a `*-file` key is present,
BCB reads the file and interpolates linearly (1-D) or bilinearly (2-D) for each cell.

When `direction` is index-based (`i`/`j`/`k`) and a `*-file` key is present, the `file-direction`
key can select a different spatial coordinate for the file lookup:

```ini
[isoth]
type = wall
direction = j
file-direction = y
T-file = Twall.dat
```

---

## Multipatch BCs

A multipatch section divides one face into regions, each handled by a different BC section.
Regions are defined by `patchN` / `rangeN` pairs under a common parent section that carries
the `direction` key.

### 1-D multipatch (coordinate)

```ini
[left]
direction = y
patch1 = symmetry
range1 = 0.0 0.1
patch2 = inflow
range2 = 0.1 1.0

[inflow]
type = inlet
p0 = 3.0e+5
T0 = 500.0
```

Each `rangeN` is a pair of coordinate bounds along `direction`. Cells whose coordinate falls
inside `(range_lo, range_hi]` get the corresponding `patchN` BC.

### 1-D multipatch (index)

```ini
[left]
direction = j           ; mesh index along j
patch1 = symmetry
range1 = 1 24
patch2 = inflow
range2 = 25 60
```

When `direction` is `i`, `j`, or `k`, ranges are integer cell indices (1-based).

### 2-D multipatch (two coordinates)

Combine two direction characters to partition a face in two dimensions:

```ini
[plate]
direction = rt
patch1 = inj1
range1 = 0.0 1.5e-3 -30.0 30.0
patch2 = adiabatic
range2 = 1.5e-3 9.5e-3 -30.0 30.0
patch3 = adiabatic
range3 = 9.5e-3 12.5e-3 -30.0 -6.0
patch4 = inj2
range4 = 9.5e-3 12.5e-3 -6.0 6.0
patch5 = adiabatic
range5 = 9.5e-3 12.5e-3 6.0 30.0
patch6 = adiabatic
range6 = 12.5e-3 50.0e-3 -30.0 30.0
```

Each `rangeN` is four numbers: `r_lo r_hi theta_lo theta_hi`.

Cells are assigned to the **first** patch whose range they fall within. Ranges may overlap —
order matters.

The ranges must cover the whole face. A cell in none of them would be written `0`, the code of a face with no BC:
BCB stops instead, naming the face, the number of cells left out and the first of them —
`[ERROR] block 1 face 1 ([plate]): 300 of its 960 cells lie in none of the ranges of its patches and would be written
0 (no BC)`. Cells that [`BC-force-connect`](connectivity.md) turns into connections count as covered.

### Multipatch via file (`range-file`)

For injector-plate style setups, you can drive multipatch assignment from an external file
instead of `patchN` / `rangeN` pairs.

Use a parent section with:

- `direction` (typically `y` for plate-like layouts)
- `range-file` (path to the injector map file)
- `inner-patch` (BC section used for cells mapped to an injector)
- `outer-patch` (BC section used for cells not mapped to any injector)

In this mode, the parent section does not need a `type` key.

```ini
[BCB-Block1]
face1 = plate
face2 = extrapolation
face3 = extrapolation
face4 = extrapolation

[plate]
direction = y
range-file = plate.txt
inner-patch = inflow
outer-patch = isoth

[inflow]
type = inlet
p0 = 1.0e+6
T0 = 300
yN2 = 0.7435
yO2 = 0.228
yH2 = 0.0285

[isoth]
type = wall
T = 300
```

The file pointed to by `range-file` is used to identify injector regions on the target face.
Cells inside injector regions receive `inner-patch`; all remaining cells receive `outer-patch`.

---

## Multigrid

When `MG-levels > 1` in `[ATLAS-Parameters]`, BCB runs the full BC assignment loop for each
grid level. Each coarser grid is obtained by halving the cell count in every **active**
direction (`Ni/2`, `Nj/2`, `Nk/2`); a direction that equals `1` is a singleton and is held
fixed (kept at `1`), not halved.

The same INI file produces BC files for all levels; there is no per-level configuration.
Output files are distinguished by the level suffix (see [Output Files](./output.md)).

```ini
[ATLAS-Parameters]
MG-levels = 3
```

!!! warning "Dimensionality and axis convention (1-D / 2-D meshes)"
    Multigrid is supported for **3-D, 2-D and 1-D** meshes, but the reduced-dimension
    cases must use a fixed axis layout, because only the trailing index directions are
    collapsible:

    | Case | Active directions | Must be singleton (`= 1`) |
    |------|-------------------|---------------------------|
    | 3-D  | `i, j, k`         | —                         |
    | 2-D  | `i, j` (the `i–j` plane) | `k`                 |
    | 1-D  | `i`               | `j` **and** `k`           |

    So a **1-D** mesh must run **along `i`** (`Nj = Nk = 1`) and a **2-D** mesh must lie in
    the **`i–j` plane** (`Nk = 1`). A mesh whose only non-trivial extent is on `j` or `k`
    is not supported and produces inconsistent coarse-grid BC files. A pure-2D mesh (`X`, `Y`
    only, or three coordinates on one node plane) stays pure 2D on every level: `bc2.txt`,
    `bc3.txt`, ... have the five-integer records of `bc.txt`, as the 2D solver reads them.

!!! warning "Starting-mesh divisibility requirement"
    The supplied (finest) mesh must already satisfy the coarsening requirement: **every
    active direction must be divisible by `2^(MG-levels − 1)`**, while singleton directions
    (`= 1`) are exempt. BCB checks this at startup and stops with an
    error otherwise. Size the mesh accordingly **before** generating it — e.g. with
    `MG-levels = 5` (`2^4 = 16`) a 1-D mesh needs `Ni` a multiple of `16` (such as
    `Ni = 4000`, `Nj = Nk = 1`).

## Notes

- For BCs that require input (`periodic`, `wall`, `inlet`, `manifold`, `gsi`), that section must include `type = ...`.
- For BCs without required input (`null`, `axisymmetric`, `extrapolation`, `connection`, `chimera`, `chimera-cut`, `symmetry`, `outlet`), a further section is not needed.
- `connection` and `chimera` are geometry/connectivity-driven. They generally do not need scalar parameters in the section, but they do constrain the mesh — see [Block Connectivity](./connectivity.md).

## Next

- [BC Types](./bc-types.md)
- [Block Connectivity](./connectivity.md)