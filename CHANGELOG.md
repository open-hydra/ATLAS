# Changelog

All notable changes to ATLAS are listed here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and ATLAS numbers its releases by [Semantic Versioning](docs/development/versioning.md). An entry that begins with **Breaking.** asks a user or a project that uses ATLAS to change with it.

## [Unreleased]

### Added

- `thermo = custom`: gas species, solids and liquids, and real fluids can be coded in Python, in `custom.py` of the
  case directory or of `database/thermo/`. See [Custom Substances](docs/databases/thermodynamics/custom.md).
- GRI-Mech 3.0 (`reactions = gri30`) is listed in the mechanism catalog. Cantera ships it; it is not a file of
  `database/chemistry/`.
- The figure of the mechanism catalog is drawn by `database/chemistry/resume.py`; the test `database-figure-current`
  fails when it is out of date.
- Git-ignored `external/` folders for data that ATLAS does not distribute: `database/thermo/external/`
  (`burcat.yaml`) and `database/chemistry/external/` (mechanisms). GPB, KAnT and the GUI search them.
- External ORION and FiNeR clones: `-DFETCHCONTENT_SOURCE_DIR_ORION=<path>`, `-DFETCHCONTENT_SOURCE_DIR_FINER=<path>`
  (the configure stops if a clone does not fit; `-DATLAS_PIN_CHECK=WARNING` relaxes it). `ATLAS_FINER_DEPS` picks
  FiNeR's dependency versions, and `install.sh build --update-deps` the newest ORION 2.x (2.1.0 or later).
- External PiNeR clone: `install.sh build --include-piner=<path>` (`-DPINER_PATH`). The conda environment installs
  the PiNeR and CEA given, so a superproject can pass every library it has already cloned.
- `thermo = constant` for a real fluid: `cp`, `rho`, `mu`, `k` (and `a`) given in the section, the same at every
  pressure and enthalpy. See [Constant Properties](docs/user-guide/gpb/real-fluid.md#constant-properties).
- `mil-law = sutherland` for the fixed species of an ideal gas: a Sutherland viscosity, the conductivity from `Pr` or
  `kl`. See [Viscosity law](docs/user-guide/gpb/ideal-gas.md#viscosity-law-of-the-fixed-species).
- `CHANGELOG.md`, and the release steps in the versioning guide.
- The GUI covers the whole case: the Initial stage (ICB), the Run stage, a drawing of what every tool wrote,
  Review, and Settings.
- 26 tutorial pages, each on a case of the test suite (`ctest -L tutorial`), and tests for them, the GUI and the
  BCB refusals.
- The documentation is built with Zensical (strict in CI), with a new home page and an INI Files page.
- GPB, `[GPB-Pyrolysis<n>]`: the pyrolysis-gas tables of a charring ablator, `<phase>-pyrolysis.dat`, by
  `treatment = gas-only` (the default) or `strip`. See [Pyrolysis-Gas Tables](docs/user-guide/gpb/pyrolysis.md).
- `<name>coupling.txt`, for hydra-MI2: what each dispersed material becomes, per kg, and the oxidisers of its burning
  rate. Reactions: `particle-mechanism`. See [Output Files](docs/user-guide/gpb/output.md#prefixcouplingtxt).
- The generated mass of a burning material: a condensed product of its reaction that is a material of the phase of ICE
  is born in that ICE family; `d-gen` gives its diameter. A generated mass whose table crosses its melting point (from the
  database's other phases of the substance) needs `solidification = on`, or a table that ends below it.
- New keys: `d-stop`, `d-burnout`, `d-gen`, `T-burn`, `carry`, `carried`, `carried-0`, `residue`, `d-residue`.
- GPB, a dispersed material's breakup model (`breakup`) and its constants, as rows of `<name>models.txt` for IGLOO.
  See [the constants](docs/user-guide/gpb/condensed-solid.md#constants-of-the-materials).
- Constants from the database: `T-melt`, `h-fus`, `cp-solid` of a liquid, the boiling point of a `psat-vapour` pair,
  and the `constants` of a material of `custom.py`. The section wins, with a warning when they differ.
- New keys of a dispersed material: `emissivity`, `latent-heat`, the vapour and boiling constants, `lewis-number`.
- BCB, `<phase>-delta`: the acceleration length [cm] of injected particles, in place of `kV`; the records `411`/`413`
  (`401`/`403` with delta in field 2). See [Output Files](docs/user-guide/bcb/output.md).

### Changed

- **Breaking.** GPB writes every constant of a dispersed material on its line of `<name>phase.txt` (0: not given), and
  no `<name>models.txt`. See [Constants of the materials](docs/user-guide/gpb/condensed-solid.md#constants-of-the-materials).
- **Breaking.** The keys that chose a model (`evaporation`, `combustion`, `solidification`, `breakup`, ...) stop GPB:
  the models are chosen in the input of the solver (`[ICE-Physics]` for ICE).
- **Breaking.** `modeling` is ignored, with a warning, and not written: each solver names its phase. Generated mass is
  born in the phase of `[ICE-Parameters] phase`; a material in several phases needs it.
- **Breaking.** A generated mass that crosses its melting point needs `solidification = on` in `[ICE-Physics]` of the
  deck. A missing `d-gen`, or burning constants without a reaction, is now a warning.
- **Breaking.** GPB, the oxide cap is now a carried material, as IGLOO names it: `xi-cap` is `share`; rows of kind
  `carry` gain `yield` from the carry reaction. See [the constants](docs/user-guide/gpb/condensed-solid.md#constants-of-the-materials).
- **Breaking.** A `manifold` section lists its faces by role, `outlet` and `inlet`, instead of `block`/`face`, and
  takes `K`, `rf`, `mdot-ratio`, `p0-ratio`, `dh0`: rewrite it as in [manifold](docs/user-guide/bcb/bc-types.md#manifold).
- **Breaking.** `burcat.yaml` is no longer distributed: its licence does not allow it in GPL software. Put it in
  `database/thermo/external/` (see the README there); `thermo = Burcat` stops without it.
- **Breaking.** `sp_custom.py` is replaced by the substances of `custom.py`, with the same seven materials and
  values. `thermo = SP-database` is read as `thermo = custom`, with a warning.
- The real-fluid `model` key is now `thermo`, as in the other phase types. `model` still works, with a warning.
- **Breaking.** ORION 2.1 or a later 2.x is required, in place of the submodule `lib/ORION`. The configure checks it out in
  `lib/ORION`. Results are unchanged.
- **Breaking.** `ORION_PATH` and `FINER_PATH` are removed: use `FETCHCONTENT_SOURCE_DIR_ORION` and
  `FETCHCONTENT_SOURCE_DIR_FINER`.
- FiNeR (v2.3.0) moves to `lib/FiNeR`; delete an old `lib/third_party`. Its dependencies follow their default
  branches (`ATLAS_FINER_DEPS=BACKUP` for the old pins).
- CEA follows `nasa/cea` v3.3.4. An existing clone needs `git submodule sync && git submodule update --init lib/cea`.
- **Breaking.** BCB stops on a multipatch face whose ranges leave cells out, and on a `chimera` face with
  `BC-chimera = false` whose cells match no other block. Make the ranges cover the face, or set `BC-chimera = true`.
- BCB, ICB and MDB read `*phase.txt` from the case directory, else from `fromATLAStoSolver/`: no copy is needed.
  `ATLAS.sh` warns when a copy differs from GPB's file.
- **Breaking.** BCB, grain (`502`): the record is now `a rhoGrain SF, n, pRef, Taf, mode`. `grain-wall` sets the
  mode: `F` (default) an inlet, `T` a wall, as every grain was: add `grain-wall = T` to keep it. `a` is required;
  `Taf-file` and `SFgeo-file` are gone.
- **Breaking.** BCB, `krho` of a dispersed phase is its share of the flow of the mixture; the `401` record carries
  `krho/(1 - krho_tot)` and ends with `G`. BCB stops on `krho_tot` of 1 or more, a negative `krho` or a negative `gp`.
- **Breaking.** BCB, `506` is the pyrolysing ablator: `surface-reactions`, `pyrolysis-gas`, `phi`, `hv0` and `qrad`
  give the record `pyro_id, surf, phi, hv0, qrad, eps`. `pyrolysis-model` with `surface-reactions` (the former
  `506`, which no solver applied) stops BCB: keep one of the two.
- The chemistry pages mention FLINT once, and the upkeep of its contract test is in Testing.
- **Breaking.** GPB, a burning dispersed material: the constants of its model (`K-burn`, `q-comb`, `d-stop`, ...)
  leave the material line of `<name>phase.txt` for `<name>models.txt`, one row per material and kind; the line keeps
  the model's word. A material with `combustion` needs its reaction in `particle-mechanism`, whose products are gas
  species of the deck (and at most one generated mass). `combustion` also takes `direct` and `none`.

### Fixed

- GPB, constant-property materials: with fewer values of `cp` than materials, those beyond them were left out. A
  single `cp`, `rho` or `k` now holds for all; any other wrong number stops GPB.
- GUI: an empty cell in the table of the per-material constants gave its value to the other materials.
- BCB, `chimera`: donors below `1e-6` of the receiver volume were also dropped below 1e-18 m3, so cells of a few
  micrometres lost theirs. The threshold is relative only; a receiver without volume takes no donor.
- BCB, `connection`: face centres matched within `1e-7` in mesh units, which joined distinct facelets of
  sub-micrometre cells; they now match within `1e-3` of the facelet spacing.
- An external ORION, FiNeR or CEA clone given by a relative path is taken from the ATLAS folder, not the build one.
- GPB, a fixed gas given `mil` without `kl` or `Pr` stops with a message (it stopped with a Python error).
- `JLR-nasuti-ct.yaml`, `JLR-frassoldati-ct.yaml` (the forms KAnT runs): the backward H2 step never acted. It is
  refitted, so burnt gas reaches the equilibrium temperature (it was up to 220 K too hot). Their phases are named
  `JLR-Nasuti-ct` and `JLR-Frassoldati-ct`.
- KAnT: an ignition-delay run no longer aborts when the integrator stops after the ignition; `JLR-…-ct` is no longer
  read as `JLR-…-ct-ct`; `KAnT-out.dat` parses in Tecplot readers.
- BCB: overlapping multipatch ranges stopped BCB (the first patch now wins); a face with a theta direction and no
  `range` overflowed; the input reference gave the `p0-time-file` of BC 402 in bar, it is Pa (MOSE read it as Pa).
- BCB, ICB and MDB guides: units, inflow angles, zones, tables and file names now match the code.
- GPB, `transport = CEA` below the lowest bound of a record (200–1000 K): viscosity and conductivity were held at
  the bound, and now follow the record's slope there. Rows at or above the bounds are unchanged.
- BCB, `periodic`: faces turned by the sector angle got orientation steps other than 1 0 0 1, and the partner block
  of another phase its mesh number; BCB now stops when the two faces are not images by a rigid motion.
- The cell volume of BCB, ICB and STB is the trilinear one of MOSE and ICE (five tetrahedra before, exact on plane faces
  only): on twisted cells the volumes of `chimera.log` and STB's 3-D remap change, the chimera weights do not.

### Removed

- **Breaking.** The constants `vapour-mass-fraction` and `X-eff`: hydra gives the solvers the gas's; GPB stops on them.
- `sp_custom.py` and `burcat.yaml` (see above), and a duplicated list in the GPB input registry.
- **Breaking.** `ATLAS BCB-GUI`, `GUI/BCB_GUI.py` and the GUI's `--stage` option: the GUI is one program.
- ORION's Python package from `ct-env`: run `conda activate ct-env && pip uninstall ORION`.

## [0.1.0] - 2026-11-04

First release, a pre-release: `main` of 2 November 2026 (`e525d26`), the ATLAS hydra builds. GPB tabulates the
thermodynamic and transport properties of the phases; BCB, ICB, STB and MDB write the boundary conditions, initial
conditions, source terms and mesh decomposition the hydra solvers read; KAnT tests chemical mechanisms with
Cantera. Libraries as submodules: ORION at `a978930`, FiNeR v2.3.0 (`lib/third_party/FiNeR`), CEA from a fork of
v3.3.0, PiNeR v1.2.0.
