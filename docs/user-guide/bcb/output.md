# BCB Output Files

BCB writes plain-text BC files into `fromATLAStoSolver/` (created automatically if absent).

The files are consumed directly by all Hydra solvers.

The format is designed to be simple and flexible, with a fixed coordinate line followed by a variable payload depending on the BC type. See [File Format](#file-format) for details. Every numeric field of a record is written with the edit descriptor `ES24.16` (17 significant digits: the exact round trip of an IEEE double); the solvers read the records list-directed, so the field width carries no meaning.

---

## Output Files

One file is produced per phase, and each Hydra solver reads the file of its phase. The naming depends on the phase name and the multigrid level:

- For a single unnamed phase: `bc.txt`, `bc2.txt`, etc.
- For named phases: `<phase_name>-bc.txt`, `<phase_name>-bc2.txt`, etc.

The phase name prefix is added only when the phase has a non-empty name. For a single unnamed phase the file is simply `bc.txt`.
A phase with a cut overlap (faces declared `chimera-cut`) also gets `<phase_name>-cut.txt` (`cut.txt` for an unnamed
phase), level 1 only: see [The cut file](#the-cut-file).
MOSE on its own reads `INPUT/bc.txt` (`INPUT/bc<n>.txt` on the coarse levels of a multigrid run) and puts no phase prefix
before the name: the files of a named phase go into its `INPUT/` as `bc.txt`, `bc2.txt`, ... The programs that couple MOSE
to other solvers give it the prefix of its phase: `INPUT/gas-bc.txt`.

Example with two phases `gas` and `solid` and `MG-levels = 2`:

```
fromATLAStoSolver/
  gas-bc.txt       ← gas, level 1
  gas-bc2.txt      ← gas, level 2
  solid-bc.txt     ← solid, level 1
  solid-bc2.txt    ← solid, level 2
```

---

## File Format

The file contains one record per boundary face cell. Each record is composed of a coordinate line followed by zero or more payload lines, depending on the BC type.

### Coordinate line

Every record starts with a coordinate line identifying the cell:

| Mesh type | Format | Fields |
|-----------|--------|--------|
| 1-D  | `4I8` | `block  i  face  id` |
| 2-D  | `5I8` | `block  i  j  face  id` |
| 3-D  | `6I8` | `block  i  j  k  face  id` |

- `block` — 1-based block ID (assigned per phase; blocks not associated with the current phase are skipped).
- `i`, `j`, `k` — 1-based cell indices on the face.
- `face` — face number within the block (1–6 for 3-D, 1–4 for 2-D, 1–2 for 1-D).
- `id` — BC type ID (see table below).

### Payload line

Depending on `id`, zero, one, or more additional lines follow the coordinate line.

---

## ID Reference

### IDs with no payload

| ID | BC type | Solver |
|----|---------|--------|
| `0` | Null | all |
| `200` | Axisymmetric | all |
| `300` | Symmetry | all |
| `400` | Extrapolation | all |

These records consist of the coordinate line only.

---

### `101` — Standard connection

Written for block-to-block connections after the automatic connection-finding pass.

**Payload line** (one line, all integers, `I8` format):

| Mesh | Fields |
|------|--------|
| 1-D | `b2  i2  f2  c1  c2  c3  c4` |
| 2-D | `b2  i2  j2  f2  c1  c2  c3  c4` |
| 3-D | `b2  i2  j2  k2  f2  c1  c2  c3  c4` |

- `b2`, `i2`, `j2`, `k2` — neighbor block ID and cell indices.
- `f2` — neighbor face number.
- `c1..c4` — orientation map integers.

Example (3-D, `id = 101`):

```
       1       1       1       1       1     101
       2      25       1       1       2       1       0       0       1
```

---

### `102` — Chimera (overset)

Written after the chimera interpolation pass. Covers two ghost-cell layers inward from the face.

**Record structure** (multiple lines):

1. Counts line: `nchi_g1  nchi_g2` — number of donor cells for ghost layers 1 and 2 (`I8` format).
2. For ghost layer 1: `nchi_g1` donor lines, each `b  i  j  k  weight` (`4I8, ES24.16`).
3. For ghost layer 2: `nchi_g2` donor lines, same format.

`weight` is the donor's share of the receiver ghost cell, so the weights of one
ghost layer sum to 1. They are normalised over the donors that were found: a
ghost cell only partly inside the donor block produces the same payload as a
fully covered one, and how much of the facelet is actually covered is **not**
recorded. See [Block Connectivity](./connectivity.md#limitations) before relying
on it. A count of `0` for a layer means no donor was found and the BC file is
not usable.

Example (3-D, `id = 102`, 1 donor for layer 1, 2 donors for layer 2):

```
       1       1      30       1       4     102
       1       2
       2       1       1       1  1.0000000000000000E+00
       2       1       1       1  4.5143331002613452E-01
       2       1       2       1  5.4856668997386537E-01
```

---

### `103` — Multi-solver connection

Written for block-to-block connections in multi-solver setups. Similar to `101` but with a different ID to allow separate handling in the solver.
In the file of a fluid phase (ideal gas or real fluid) of a 3-D mesh the line ends with the wall roughness `ks`
of the `connection` section (`ES24.16`, `0` when the section gives none); a solid phase writes no roughness.

---

### `104` — Multi-solver chimera

Written instead of `102` when the receiver and its donors belong to different phases (a fluid–solid interface
found by the overset search). Same payload as `102`, but the donors are cells of the other phase, their block
numbered in that phase as in its own file (ATLAS block ids restart at 1 for each phase). In the
file of a fluid phase of a 3-D mesh the counts line ends with the wall roughness `ks` of the `chimera` section,
as on a `103` record. Example (3-D, gas side, `ks = 1.0e-5`, 2 donors for layer 1, 3 for layer 2):

```
       1       1       1       1       3     104
       2       3  1.0000000000000001E-05
       1       1       7       1  5.4466914445427561E-01
       1       1       8       1  4.5533085554572433E-01
       ...
```

### `105`, `106` — Cut overlap

Written on the faces declared `chimera-cut` ([Block Connectivity](./connectivity.md#chimera-cut)): `105` on the
facelets of the block that owns the overlap, `106` on the facelets of the block it cuts. Same record as `102`: a
counts line `n1 n2` (`I8`), then `n1` donor lines for ghost layer 1 and `n2` for ghost layer 2, each `b i j k weight`
(`4I8, ES24.16`), the weights of a layer summing to 1. The donors of a `105` ghost cell are cells of the cut block
that are not retired, a merged pair of cells at its first cell in `(k, j, i)` order; those of a `106` ghost cell are
cells of the owner, interior or in its first ghost layer across one face. A solver applies no boundary flux on a
`105` or `106` facelet: the pieces of `cut.txt` carry it.

---

### `201` — Periodic

Identical payload structure to `101`/`103`.

Example (3-D, `id = 201`):

```
       1       1       1       1       1     201
       1      50       1       1       2       1       0       0       1
```

---

### `301`–`302` — Wall (MOSE/ARES solver)

| ID | Payload fields (in order) |
|----|--------------------------|
| `301` | `q, ks, eps` |
| `302` | `T, ks, eps` |

`ks` = roughness height; `eps` = wall emissivity; `q` = heat flux; `T` = wall temperature.

!!! note "No radiative fluid-wall IDs"
    A fluid-phase wall resolves to `301` (heat flux) or `302` (temperature) only.
    Any other key combination is written as `300` (Eulerian symmetry). Radiative
    gas-side boundaries are handled by the [`gsi`](#gsi-ids) IDs instead.

Example (`id = 301`, prescribed heat flux):

```
       1       1      21       1       1     301
  0.0000000000000000E+00,  0.0000000000000000E+00,  0.0000000000000000E+00,
```

---

### `301`–`305` — Wall (FUSS solver)

| ID | Payload fields (in order) |
|----|--------------------------|
| `301` | `q` (or time-file name) |
| `302` | `T` (or time-file name) |
| `303` | `hconv, qrad, Tref` |
| `304` | `eps, Tref` |
| `305` | `hconv, eps, Tref` |

`hconv` = convective heat transfer coefficient; `q` = heat flux; `T` = wall temperature; `qrad` = radiative heat flux; `eps` = wall emissivity; `Tref` = reference temperature for convective coupling.

!!! tip "Time-file option"
    For time-varying wall conditions, the payload line contains the time-file name string instead of numeric values.

Example (`id = 302`, prescribed wall temperature, solid phase):

```
       1       1       2       1       4     302
  3.9300000000000000E+02,
```

---

### `401`–`421` — Inlet / Outlet (MOSE/ARES/Q2D solvers)

| ID | Payload fields (in order) |
|----|--------------------------|
| `401` | `T0, p0, alpha, beta, rf, massf(1:ns) [, turb…]` |
| `402` | `T0, <p0_time_file>, alpha, beta, rf, massf(1:ns) [, turb…]` |
| `403` | `T0, g, alpha, beta, rf, massf(1:ns) [, turb…]` |
| `404` | `T, g, alpha, beta, rf, massf(1:ns) [, turb…]` |
| `405` | `mach, T, p, alpha, beta, rf, massf(1:ns) [, turb…]` |
| `406` | `p, rf` |
| `407` | `T0, p0, p, alpha, beta, rf, massf(1:ns) [, turb…]` |
| `408` | `T, un, alpha, beta, rf, massf(1:ns) [, turb…]` |
| `410` | `<time_file>, 'periodic'` |
| `420` | `T0, p0, psub, psup, g, rf, massf(1:ns) [, turb…]` — no angle fields: the MOSE/Q2D nozzle kernels inject along the face normal (`alpha`/`beta` are refused on a 420 section) |
| `421` | `T0, p0, A1_A3, rf, massf(1:ns) [, turb…]` — Borda choked injector (Q2D only); no angle fields, injection is face-normal |

`p0`, `T0` = total pressure/temperature; `p`, `T` = static pressure/temperature; `g` = mass flux [kg m⁻² s⁻¹]; `un` = normal velocity [m s⁻¹] (for MOSE both into the domain, positive on every face: see [the sign of `g` and `un`](./bc-types.md#sign-of-g-and-un)); `mach` = Mach number; `alpha`, `beta` = inflow direction angles [rad] (`normal,` sentinel when free-stream normal); `rf` = relaxation factor (what MOSE does with the angles and with `rf`: see [the direction and `rf` in MOSE](./bc-types.md#direction-and-rf-in-mose)); `massf(1:ns)` = injected species mass fractions; `psub`/`psup` = exit pressures of the injector nozzle (`psup <= psub < p0`): of the just-choked subsonic solution / of the design supersonic exit (MOSE switches regime on `psub` and on the pressure behind a normal shock at the exit, which it computes from the record: see [the inlet](./bc-types.md#inlet)). The `420` record carries 17 significant digits (`ES24.16`, like every record): on the `Ae_At` path its `psub`, `psup`, `g` are computed on the solvers' own `thermo.dat` tables and compared by their kernels with states recomputed from `T0`, `p0`, `massf` to 1e-9, and a 6-digit `g` rounded up would leave the supersonic kernel without a root at `Ae_At = 1`. `A1_A3` = Borda injector throat-to-face area ratio, in (0, 1] (`a1-a3 = 0`, the default, means not given, as `Ae_At = 0`).

!!! tip "Time-file option"
    For time-varying inlet conditions, the payload line contains the time-file name string instead of numeric values.

!!! note "Direction angles"
    For normal injection, write `normal,` in place of numeric `alpha` and `beta`.

For turbulence-specified inlets, the payload line is extended with additional fields depending on the turbulence model and (see [input reference](./input-reference.md) for details). Every value is written as given and is **specific**: the solver multiplies it by the density of the boundary state.

Turbulence suffix:

| Model | Appended fields |
|-------|-----------------|
| `nrans = 1` | `nuTilde` |
| `nrans = 2` | `k, omega` |
| `nrans = 7` | `Rij, Rij, Rij, 1e-8, 1e-8, 1e-8, omega` |

---

### `401`–`403`, `411`, `413` — Inlet / Outlet (ICE/IGLOO solvers)  

!!! warning "A dispersed-phase file repeats its boundary table"
    A dispersed phase carries one or more **materials**, each with a number of
    **populations**, declared in `<prefix>phase.txt` as `<material> <npCP>` after
    the phase-type line. BCB writes the whole boundary table once per (material,
    population) pair, block by block: the copies are identical in geometry and
    differ only in the payload of their `401`–`403`, `411`, `413` records. A phase with two
    materials, one of them in two populations, therefore produces three copies of
    every boundary cell, and the solver reads them back in that order.

| ID | Payload fields (7 numeric values + 1 string + 1 numeric, in order; `401` and `411` one numeric more, `G`) |
|----|-------------------------------------|
| `401` | `krho/(1 - krho_tot), kV, alphap, betap, kT, rp, sigmap, distribution, ds, G` |
| `402` | `gp, velocity_magnitude, alphap, betap, Tp, rp, sigmap, distribution, ds` |
| `403` | `gp, kV, alphap, betap, Tp, rp, sigmap, distribution, ds` |
| `411` | `krho/(1 - krho_tot), delta, alphap, betap, kT, rp, sigmap, distribution, ds, G` |
| `413` | `gp, delta, alphap, betap, Tp, rp, sigmap, distribution, ds` |

Field key: `krho`/`kV`/`kT` = scaling coefficients for mass/velocity/temperature wrt the gaseous phase; `delta` = acceleration length [m] of `411`/`413`, in place of `kV` (see the note below); `krho_tot` = the sum of `krho` over every (material, population) of every `401`/`411` record of the cell, in the files of all the dispersed phases; `G` = the sum of `gp` over every (material, population) of every `402`/`403`/`413` record of the cell, in all those files [kg m⁻² s⁻¹], the gas not included: the solvers inject `krho/(1 - krho_tot) (mdot_gas + G A)` per (material, population), `A` the area of the face cell (the mixture rule; a solver refuses a `401` record without `G`, written by an earlier BCB); `gp` = mass flux; `alphap`/`betap` = direction angles; `Tp` = particle temperature; `rp` = particle radius; `sigmap` = width of the size law (standard deviation of the diameter [m] for `Normal` and `LogNormal`, spread exponent for `RosinRammler`); `distribution` = size-distribution law (a string); `ds` = injection-point spacing (last token, meters).

!!! note "Direction angles"
    For normal injection, write `normal,` in place of numeric `alphap` and `betap`.

!!! note "Distribution (8th field)"
    A string the solver maps to its size-distribution model: one of `Dirac`, `Normal`, `LogNormal`, `RosinRammler`, or the path of a size-distribution file (any extension). Resolved by BCB from the inlet's `distribution` option: with `sigmap = 0` a law name, or no `distribution`, yields `Dirac` (a zero-width delta); a non-zero `sigmap` with no `distribution` set defaults to `LogNormal`; any other value is a file path, written as given (at most 255 characters) whatever `sigmap` is. BCB opens the path from its working directory, the solver from its own.

    The file holds one size class per line: two numbers, the particle **radius** [m] and the **mass fraction** of the class. The radii are positive and strictly increasing; the mass fractions are non-negative, of any scale (the solver normalises them to sum 1) and not all zero. Numbers are separated by blanks, tabs or a comma; blank lines and lines starting with `#`, `!` or `;` are comments. The solver reads the table as a histogram: a class carries its mass spread uniformly in radius between the mid-points to its neighbours, the first and last classes extended by half the adjacent spacing (the first class starts at half its radius if that extension would reach zero); a single data line is one size. With a file the solver ignores `rp` and `sigmap`. BCB refuses a file that breaks these rules and names the rule and the line.

    ```
    # particle radius [m]   mass fraction
    1.0e-6    0.05
    5.0e-6    0.20
    1.0e-5    0.30
    2.0e-5    0.25
    5.0e-5    0.15
    1.0e-4    0.05
    ```

!!! note "Injection spacing `ds` (9th field)"
    Per-population injection-point spacing in **meters** (the BCB `ds` input option is in cm and converted on write). `0.00000E+00` (option unset) tells the solver to fall back to its global `[IGLOO-BC] ds`; a positive value activates per-cell spacing for this population.

!!! note "Acceleration length `delta` (2nd field of `411` and `413`)"
    `411` and `413` are `401` and `403` whose field 2 is the acceleration length `delta` in **meters** (the BCB `delta` input option is in cm and converted on write) in place of `kV`; every other field, and the mixture rule (`411` counts as `401`, `413` as `403`), is theirs. The solver takes for the particles the speed ratio that a particle released at rest reaches over the distance `delta` with its own drag law, in place of the fixed `kV`. BCB writes them when the section gives `delta > 0` for every (material, population) of the phase; with `delta` absent or 0 the records stay `401`/`403`, byte for byte as without the key. A `402` (speed given) does not use `delta`.

Example (DP inlet, `id = 402`, `Dirac`, `ds` unset):

```
       2       1       1       1       1     402
  3.4500000000000000E+02  1.0000000000000000E+02  2.6000000000000000E+01         normal,  4.5000000000000000E+02  5.0000000000000001E-03  0.0000000000000000E+00 Dirac  0.0000000000000000E+00
```

---

### `501` –  Manifold 

| ID | Payload fields (in order) |
|----|---------------------------|
| `501` | `block, face` (two integers, `I8`) |

`block`, `face` = source block/face index from which the manifold draws its conditions.

In a dispersed phase's file the face is a `300` record (no payload).

### `502`–`506` — Gas-surface interaction (GSI) { #gsi-ids }

All five IDs are produced by the single `gsi` marker; BCB selects the variant
from the keys present in the section (see [BC Types](./bc-types.md#gsi)).

They are written in the fluid's file. In a dispersed phase's file a gsi face is a `300` record (no payload), or,
on a solid-propellant grain (`502`) whose section gives inlet keys of that phase, a `401` record (`411` with `delta`)
with the inlet payload; the grain's `502` record then carries its propellant mass flux times `1 − krho_tot`, the gas flow left by
the dispersed phases entering through the cell (see [Dispersed phase on a gsi face](./bc-types.md#dispersed-phase-on-a-gsi-face)).
A grain applied as an inlet (`grain-wall = F`, the default) is also a `401` record, with `krho` 0, for a phase it does not inject.

| ID | Variant | Payload fields (in order) | Payload length |
|----|---------|---------------------------|----------------|
| `502` | Solid propellant | `a·rhoGrain·SF, n, pRef, Taf, mode, massf(1:ns) [, turb…]` | `5 + ns [+ nrans]` |
| `503` | Melting | `cp, Tm, Ti, dh, qrad, eps, massf(1:ns)` | `6 + ns` |
| `504` | Pyrolysis | `pyro, qrad, eps, massf(1:ns)` | `3 + ns` |
| `505` | Surface reactions | `surf, qrad, eps` | `3` |
| `506` | Pyrolysing ablator | `pyro_id, surf, phi, hv0, qrad, eps` | `6` |

Field key: `a·rhoGrain·SF` = the propellant mass flux at `pRef` [kg m⁻² s⁻¹], `a` the linear burn rate coefficient [m s⁻¹], `rhoGrain` the propellant grain density [kg m⁻³], `SF` the geometric scale factor (default 1) (times `1 − krho_tot` with dispersed phases); `n` = burn-rate pressure exponent; `pRef` = reference pressure [Pa]; `Taf` = adiabatic flame temperature [K], of the `eq-CEA-file` (0 without it, which MOSE refuses), the total temperature of the products for the solver; `mode` = `1` (`grain-wall = T`), a wall that blows the products in, or `2` (`grain-wall = F`, the default), an inlet; `cp` = surface specific heat [J kg⁻¹ K⁻¹]; `Tm` = melting temperature [K]; `Ti` = ignition (initial) temperature [K]; `dh` = heat of reaction [J kg⁻¹], negative when exothermic; `qrad` = radiative heat flux [W m⁻²]; `eps` = surface emissivity; `massf(1:ns)` = injected species mass fractions; `pyro`/`surf` = numeric model codes (see below); `pyro_id` = the table of `<phase>-pyrolysis.dat` (see below); `phi` = `mdot_pg/mdot_ch = rho_v/rho_ch − 1`, at least 0; `hv0` = enthalpy of the virgin material [J kg⁻¹].

Only `502` in mode 2 (`grain-wall = F`, the default) carries a turbulence suffix, using the same layout as the inlet IDs
(depends on `nrans`; 5 bands of a Reynolds-stress model on a 2D mesh, x,y file, as the inlets); in mode 1 the solver
sets the wall values itself. `505` and `506` are the GSI variants that write **no** mass
fractions.

!!! note "Model codes"
    `pyro` and `surf` are written as integers (`I8`, like the `501` payload: MOSE reads those of
    `504` and `505` list-directed into `integer` variables, and gfortran rejects a real such as
    `0.100000E+01` there) encoding the model chosen in the INI file:

    | Field | INI key | Value → code |
    |---|---|---|
    | `pyro` | `pyrolysis-model` | `HTPB` → `1`, `HDPB` → `2`, `PP` → `3` |
    | `surf` | `surface-reactions` | `bradley` → `1` |
    | `pyro_id` (`506`) | `pyrolysis-gas` | the position of the named table among the `table` lines of `<phase>-pyrolysis.dat`, from `1` |

Example (`id = 502`, single-species, no turbulence; `Taf` as the CEA file gives it, here 3420.53 K):

```
       1       1      20       1       4     502
  9.0999999999999996E+00,  3.4999999999999998E-01,  4.8290000000000000E+06,  3.4205300000000002E+03,  2.0000000000000000E+00,  1.0000000000000000E+00,
```

Example (`id = 503`, melting, 3 species — `cp = 1000`, `Tm = 500`, `Ti = 300`, `dh = -500`, `qrad = 1e4`, `eps` unset):

```
       1       1      20       1       4     503
  1.0000000000000000E+03,  5.0000000000000000E+02,  3.0000000000000000E+02, -5.0000000000000000E+02,  1.0000000000000000E+04,  0.0000000000000000E+00,  6.9999999999999996E-01,  2.9999999999999999E-01,  9.9999999999999995E-21,
```

Example (`id = 504`, pyrolysis, `HTPB` → `1`, 3 species):

```
       1       1      20       1       4     504
       1,  1.0000000000000000E+04,  0.0000000000000000E+00,  6.9999999999999996E-01,  2.9999999999999999E-01,  9.9999999999999995E-21,
```

Example (`id = 505`, surface reactions, `bradley` → `1`, no mass fractions):

```
       1       1      20       1       4     505
       1,  1.0000000000000000E+06,  0.0000000000000000E+00,
```

Example (`id = 506`, pyrolysing ablator, the second table of `pyrolysis.dat`, `bradley`, `phi = 0.247342`,
`hv0 = -8.44e5`, `qrad = 1e6`, `eps = 0.85`; `test/BCB/IG-carbon-phenolic`):

```
       1       1      20       1       4     506
       2,       1,  2.4734200000000001E-01, -8.4400000000000000E+05,  1.0000000000000000E+06,  8.4999999999999998E-01,
```

!!! note "Unset species"
    Species not named by a `y<species>` key are written as `9.9999999999999995E-21`
    (the `1e-20` floor), not as exact zero.

---

## The cut file

`<prefix>cut.txt`, beside `<prefix>bc.txt` with the same prefix, is written for a phase that holds a cut overlap
(level 1 only); a phase without one gets none, and BCB removes a stale one. Text, one record per line, integers `I8`,
reals `ES24.16`; `block` is the block number of the phase's `bc.txt`; `i j k` are interior cell indices (`k = 1` on
2-D and wedge meshes); lengths in metres. Line 2 is one comment line, skipped by readers: the rule of the snap, and
the largest factor `ru` of the round-off tolerances among the phase's pairs with its snap (BCB's `[LOG]` lines give
those of every pair; see [Block Connectivity](./connectivity.md#chimera-cut)).

```
CUT       1                                       format version
# ATLAS BCB cut-overlap, snap = max(1e-12 min(h_G, h_H), 64 eps max|X|) = ru 1e-12 min(h_G, h_H); largest ru 1.00E+00 (snap 1.88E-13 m)
PAIRS   np        then np lines '(2I8,ES24.16,I8)': H G ratio n_owner_coarser
CELLS   nc        then nc lines '(6I8,4ES24.16)':   block i j k class group V_open xc yc zc
FACES   nf        then nf lines '(5I8,6ES24.16)':   block d i j k Sx Sy Sz xf yf zf
PIECES  npc       then npc lines '(9I8,6ES24.16)':  Hb Hi Hj Hk Hf Gb Gi Gj Gk Sx Sy Sz xp yp zp
RETIRED nr        then per retired cell '(5I8)':    block i j k nd
                  and nd lines '(4I8,ES24.16)':      Hb Hi Hj Hk weight
```

- `PAIRS`, by `(H, G)`: the owner `H`, the cut block `G`, the mean ratio of cell sizes `h_H / h_G` over the owner's
  `105` facelets, and how many of them have a ratio above 1.01.
- `CELLS`, by `(block, k, j, i)`: class `1` (cut; `V_open` its open volume, `(xc, yc, zc)` its open centroid, or its
  24-tetrahedron centroid when less than `1e-10` of it is open), class `2` (retired; `V_open = 0`, its 24-tetrahedron
  centroid), and class `0` only for the partner of a group (its whole volume and its 24-tetrahedron centroid).
  `group` is 0 for a cell not merged, else the id of its pair of cells, unique over the mesh and the same in every
  phase file. A group is one cut cell with less than half of its volume open and one face neighbour with at least
  half of it open (a fraction within `1e-12` of one half counts as one half).
- `FACES`, by `(block, d, k, j, i)`: the faces of the cut cells whose open part is not the whole face, and every face
  between a cut or untouched cell and a retired one. `d` = 1, 2, 3 is the direction; the face lies between cells
  `n` and `n+1` along `d`, `n` the index written (0 and `N_d` are the block's boundary faces). `(Sx, Sy, Sz)` is the
  open area vector, along increasing `d` (zero: closed); `(xf, yf, zf)` the centroid of the open part, the face's node
  mean when closed.
- `PIECES`, in the order of the owner's `105` records, then `(G block, k, j, i)`: one line per (owner facelet, cut
  cell): the owner's cell behind the facelet and its face number, the cut cell, the area vector of the piece (out of
  the owner, into the cut cell's open part) and its centroid. For every cut cell the open face vectors (outward)
  minus its pieces close to `1e-11 h^2` (`min(ru 1e-11, 5e-10) h^2` for a pair whose `ru` is above 1).
- `RETIRED`, by `(block, k, j, i)`: the donors of each retired cell in the owner, trilinear weights in `[0, 1]`
  summing to 1.

`scripts/check-cut.py <mesh.tec> <bc.txt> <cut.txt>` re-checks a phase's files against the mesh, its round-off
tolerances multiplied by each pair's `ru` as BCB's are.

---

## Record Order

Within each file, records are written in the following nested loop order:

1. Blocks (in block index order, skipping blocks not associated with the current phase).
2. Faces within each block (face 1 to `nfaces`).
3. Cell indices `n` then `m` across the face.

For face `f`, the `m` and `n` dimensions map to:

| Face | `m` direction | `n` direction |
|------|--------------|--------------|
| 1, 2 (i-faces) | j | k |
| 3, 4 (j-faces) | i | k |
| 5, 6 (k-faces) | i | j |

