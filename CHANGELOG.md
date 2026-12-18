# Changelog

All notable changes to ATLAS are listed here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and ATLAS numbers its releases by [Semantic Versioning](docs/development/versioning.md). An entry that begins with **Breaking.** asks a user or a project that uses ATLAS to change with it.

## [Unreleased]

### Added

- GUI: run GPB, BCB or ICB individually without changing the combined-run selection.

### Fixed

- `ATLAS CEA <file>` passes the input file to CEA and finds the built databases from any directory.
- GPB reads CEA `reac` datasets and mixed-case element symbols.
- GPB excludes zero-amount CEA reactants when choosing products automatically and rejects empty mixtures.
- GPB honours reactant enthalpies in CEA equilibrium calculations.

### Changed

- GPB keeps CEA products above `output trace`; set `trace=0` to keep nonzero products.
- BCB, pyrolysing fuel (`gsi`, BC 504): a fuel loaded with a condensed phase. `<phase>-krho` in its section injects
  the dispersed phase (a `401` record in `<phase>-bc.txt`, as on a solid-propellant grain), and
  `binder-volume-fraction` gives the binder's share of the fuel volume, which the solver applies to the pyrolysis
  law. See [Dispersed phase on a pyrolysing fuel](docs/user-guide/bcb/bc-types.md#dispersed-phase-on-a-pyrolysing-fuel).
- BCB: the `504` record ends with the binder volume fraction (1 for an unloaded fuel), after the mass fractions.
  A solver that does not know the field ignores it.

## [1.0.0] - 2026-12-09

The first stable release: from 1.0.0 a breaking change raises the major number.

### Added

- GUI, Display > Colour map: the fields can be shown on Viridis, Inferno, Turbo and other matplotlib maps.

### Changed

- **Breaking.** Custom database: the material `UC` is renamed `UC2`; write `material = UC2`.

### Fixed

- Custom database: the conductivities of tungsten, Zircaloy and graphite, and the temperatures of
  the `UC2` table, in kelvin (they were in °C).
- `ATLAS DOCS` runs from any directory: BCB wrote its page to a fixed path and stopped elsewhere.

## [0.3.0] - 2026-12-03

### Added

- Constants from the database (`T-melt`, `h-fus`, `cp-solid`, boiling point, `constants` of `custom.py`);
  the section wins, with a warning.
- Keys of a dispersed material: `emissivity`, `latent-heat`, vapour and boiling constants, `lewis-number`.
- BCB, `<phase>-delta`: the acceleration length of injected particles, records `411`/`413`.
  See [Output Files](docs/user-guide/bcb/output.md).

### Changed

- **Breaking.** GPB writes every constant of a dispersed material on its line of `<name>phase.txt`, and
  no `<name>models.txt`. See [the constants](docs/user-guide/gpb/condensed-solid.md#constants-of-the-materials).
- **Breaking.** The keys that chose a model (`evaporation`, `combustion`, `breakup`, ...) stop GPB:
  the solver's input chooses the models.
- **Breaking.** `modeling` is ignored, with a warning: generated mass is born in the phase of
  `[ICE-Parameters] phase`.
- **Breaking.** A generated mass that crosses its melting point needs `solidification = on` in `[ICE-Physics]`.
- `<name>products.txt` becomes `<name>coupling.txt`, with the oxidisers of the burning rate.
  See [Output Files](docs/user-guide/gpb/output.md#prefixcouplingtxt).
- The cell volume of BCB, ICB and STB is the trilinear one of MOSE and ICE; it changes on twisted cells only.

### Fixed

- GPB, constant-property materials: a single `cp`, `rho` or `k` holds for all; another wrong count stops GPB.
- GUI: an empty cell of the per-material constants gave its value to the other materials.
- BCB, `chimera`: donors of micrometre cells were dropped by an absolute volume threshold.
- BCB, `connection`: distinct facelets of sub-micrometre cells were joined.

### Removed

- **Breaking.** The constants `vapour-mass-fraction` and `X-eff`; GPB stops on them.

## [0.2.0] - 2026-11-24

### Added

- `thermo = custom`: gas species, solids, liquids and real fluids coded in Python (`custom.py`).
  See [Custom Substances](docs/databases/thermodynamics/custom.md).
- `thermo = constant` for a real fluid. See [Constant Properties](docs/user-guide/gpb/real-fluid.md#constant-properties).
- `mil-law = sutherland` for the fixed species of an ideal gas.
  See [Viscosity law](docs/user-guide/gpb/ideal-gas.md#viscosity-law-of-the-fixed-species).
- GPB, `[GPB-Pyrolysis<n>]`: pyrolysis-gas tables of a charring ablator.
  See [Pyrolysis-Gas Tables](docs/user-guide/gpb/pyrolysis.md).
- `<name>products.txt` for hydra-MI2: the gas each dispersed material becomes, per kg.
- Burning materials: generated mass born in an ICE family (`d-gen`), and the keys `d-stop`, `d-burnout`,
  `T-burn`, `carry`, `carried`, `carried-0`, `residue`, `d-residue`; breakup models for IGLOO.
- GRI-Mech 3.0 in the mechanism catalog; git-ignored `external/` folders for data ATLAS does not distribute.
- External ORION, FiNeR and PiNeR clones (`-DFETCHCONTENT_SOURCE_DIR_*`, `--include-piner`);
  `install.sh build --update-deps`.
- The GUI covers the whole case: Initial stage, Run stage, a drawing of the outputs, Review and Settings.
- 26 tutorials on cases of the test suite; tests for the GUI and the BCB refusals.
- Documentation built with Zensical, with a new home page; `CHANGELOG.md` and the release steps.

### Changed

- **Breaking.** The oxide cap is a carried material, as in IGLOO: `xi-cap` is `share`.
- **Breaking.** A `manifold` section lists its faces by role (`outlet`, `inlet`) and takes `K`, `rf`, ...
  See [manifold](docs/user-guide/bcb/bc-types.md#manifold).
- **Breaking.** `burcat.yaml` is no longer distributed (licence); put it in `database/thermo/external/`.
- **Breaking.** `sp_custom.py` is replaced by `custom.py`; `thermo = SP-database` reads as `custom`.
- The real-fluid key `model` is now `thermo`; `model` still works, with a warning.
- **Breaking.** ORION 2.1 or a later 2.x is required, checked out by the configure in `lib/ORION`.
- **Breaking.** `ORION_PATH` and `FINER_PATH` are replaced by `FETCHCONTENT_SOURCE_DIR_ORION`/`_FINER`.
- FiNeR v2.3.0 moves to `lib/FiNeR` (delete `lib/third_party`); CEA follows `nasa/cea` v3.3.4
  (`git submodule sync && git submodule update --init lib/cea`).
- **Breaking.** BCB stops on a multipatch face that leaves cells out, and on an unmatched `chimera` face
  with `BC-chimera = false`.
- BCB, ICB and MDB read `*phase.txt` from the case directory, else from `fromATLAStoSolver/`.
- **Breaking.** BCB, grain `502`: new record; `grain-wall = T` keeps the old wall; `a` is required.
- **Breaking.** BCB, `krho` of a dispersed phase is its share of the mixture flow; BCB checks its sum.
- **Breaking.** BCB, `506` is the pyrolysing ablator (`surface-reactions`, `pyrolysis-gas`, `phi`, ...).
- **Breaking.** GPB, the constants of a burning material move to `<name>models.txt`; `combustion` needs
  its reaction in `particle-mechanism`.

### Fixed

- External clones given by a relative path are taken from the ATLAS folder.
- GPB, a fixed gas with `mil` but no `kl` or `Pr` stops with a message.
- `JLR-nasuti-ct`, `JLR-frassoldati-ct`: the backward H2 step never acted (burnt gas up to 220 K too hot).
- KAnT: ignition-delay runs, the `-ct` names, and `KAnT-out.dat` in Tecplot readers.
- BCB: overlapping multipatch ranges, a theta face without `range`, the unit of `p0-time-file` (Pa).
- GPB, `transport = CEA` below the lowest bound of a record follows the record's slope.
- BCB, `periodic`: orientation steps of turned faces; BCB stops when the faces are not images.
- BCB, ICB and MDB guides: units, angles, zones, tables and file names match the code.

### Removed

- **Breaking.** `ATLAS BCB-GUI` and the GUI's `--stage` option: the GUI is one program.
- ORION's Python package from `ct-env` (`pip uninstall ORION` there).

## [0.1.0] - 2026-11-04

First release, a pre-release: `main` of 2 November 2026 (`e525d26`), the ATLAS hydra builds. GPB tabulates the
thermodynamic and transport properties of the phases; BCB, ICB, STB and MDB write the boundary conditions, initial
conditions, source terms and mesh decomposition the hydra solvers read; KAnT tests chemical mechanisms with
Cantera. Libraries as submodules: ORION at `a978930`, FiNeR v2.3.0 (`lib/third_party/FiNeR`), CEA from a fork of
v3.3.0, PiNeR v1.2.0.

[Unreleased]: https://github.com/open-hydra/ATLAS/compare/v1.0.0...HEAD
[1.0.0]: https://github.com/open-hydra/ATLAS/compare/v0.3.0...v1.0.0
[0.3.0]: https://github.com/open-hydra/ATLAS/compare/v0.2.0...v0.3.0
[0.2.0]: https://github.com/open-hydra/ATLAS/compare/v0.1.0...v0.2.0
[0.1.0]: https://github.com/open-hydra/ATLAS/releases/tag/v0.1.0
