# GPB — Condensed & Solid Phases

GPB supports the definition of condensed and solid phases, which can be used to model liquid droplets, solid particles, walls, and structural materials. These phases can be defined with fixed properties or with temperature-dependent properties from databases.

!!! warning
    It is important to note that the condensed phase used in this context to represent liquid droplets is not the same modeling of real-fluid presented in [Real Fluid](./real-fluid.md). For dispersed droplets, heat capacity, density, and thermal conductivity are typically enough to properly setup the simulation. On the other hand, for continuous liquid phases, used for other applications, the real-fluid model is the most appropriate approach.

---

## Condensed-Dispersed Phase (`type = condensed-dispersed`)

Used when liquid droplets or solid particles are carried in a gas suspension.

### Constant properties

```ini
[GPB-Phase1]
type     = condensed-dispersed
material = AL2O3(L)
k        = 0.25
cp       = 1000
rho      = 2500
```

#### Enthalpy datum of constant-property materials (`h0`)

With `cp` given, the `Enthalpy` column of `<name>properties.dat` is the relative `cp·T` (its value at 298.15 K is `cp·298.15`, not the enthalpy of formation). Add `h0` (J/kg, one value per material) to make the column absolute:

```text
h(T) = cp·T + (h0 − cp·298.15)      so that   h(298.15 K) = h0
```

The header then reads `Enthalpy_abs` instead of `Enthalpy`; without `h0` nothing changes. Use the same reference state as the gas-phase thermodynamics (NASA/Burcat: enthalpy of formation of the liquid at 298.15 K), e.g. `h0 = -15865000` for liquid water. Temperature-dependent materials from a database (`thermo = NASA7`, `NASA9` or `Burcat`) always write `Enthalpy_abs`, because the polynomials carry the formation enthalpy; a `custom` material writes it when its class sets `absolute_enthalpy`.

```ini
[GPB-Phase1]
type     = condensed-dispersed
material = H2O(L)
cp       = 4184
rho      = 997
h0       = -15865000
```

#### Saturation pressure from the thermo database (`psat-vapour`, `psat-liquid`)

A dispersed material can carry its saturation pressure `p_sat(T)` in `<name>properties.dat`. `psat-vapour` names the vapour species of the thermo database GPB loads (`nasa9.yaml` for `thermo = NASA9` or no `thermo`, `burcat.yaml` for `thermo = Burcat`, a file that the user supplies: [Thermodynamics Databases](../../databases/thermodynamics/index.md#burcat-distribution)) and `psat-liquid` the liquid species, by default the material name. Both keys take one value per entry of `material` (a single value is broadcast); `psat-vapour = none` skips a material. GPB computes, on every row of the table,

```text
p_sat(T) = p_ref · exp(−(g_vap(T) − g_liq(T)) / (R·T)),     g = h − T·s (molar),   p_ref = 1 bar
```

inside the temperature range the two fits share, and continues it outside that range along the Clausius–Clapeyron line through its nearer end (with `h_vap − h_liq` taken there). `p_ref` is the standard-state pressure of the NASA and Burcat polynomials. The same pair gives the latent heat, the molar mass and the specific heat of the vapour:

```text
Lv(T)  = (h_vap(T_e) − h_liq(T_e)) / Mv,   T_e = T within the range the two fits share     [J/kg]
Mv     = molar mass of the vapour species                                                 [kg/kmol]
Cpv(T) = cp_vap(T_v) / Mv,                 T_v = T within the range of the vapour's fit    [J/(kg·K)]
```

`Lv` takes on every row the `h_vap − h_liq` that `Psat` takes there, so `d ln p_sat/dT = Lv·Mv/(R·T²)` holds on every row: Gibbs–Helmholtz inside the common range, the Clausius–Clapeyron line outside it. The four columns `Psat` [Pa], `Lv`, `Mv` and `Cpv` follow the enthalpy column (see [Output Files](./output.md)); an unpaired material gets zeros in all four, and without `psat-vapour` the table keeps its four columns. The solvers read the columns by name; a column of zeros leaves a material on the solver's own data (its Clausius–Clapeyron model, its latent heat and vapour constants). The phase file `<name>phase.txt` is unchanged: the two keys are not material-line tokens.

```ini
[GPB-Phase1]
type        = condensed-dispersed
material    = H2O(L)
cp          = 4184
rho         = 997
h0          = -15865000
psat-vapour = H2O
```

For each paired material GPB prints the common range of the two fits, the implied normal boiling point (where `p_sat` = 1 atm), `h_vap − h_liq` there (`Lv` at that point) and `Mv`:

```text
 -- Psat of H2O(L): H2O(L)/H2O, common range 273.15-600 K, normal boiling point 373.57 K, h_vap - h_liq there 2268.1 kJ/kg, Mv 18.015 kg/kmol
```

Read that boiling point: it is the only symptom of a wrong isomer, which passes every check below. In Burcat, `C7H16` is iso-heptane and `C6H14` is 2-methylpentane: paired with the n-heptane liquid `C7H16(L)`, `C7H16` gives a boiling point of 324.7 K instead of 371.6 K (`C7H16,n-heptane` gives 373.0 K), and `C6H14` with `C6H14(L)` gives 271 K (use `C6H14,n-hexane`).

GPB stops with `[ERROR] ...` when a species is not in the loaded file, when either species is not a NASA7/NASA9 polynomial fit (the NASA9 entries `CH4(L)`, `O2(L)` and `H2(L)` are constant-cp), when the two elemental compositions differ, when `h_vap − h_liq ≤ 0` on a row, when a value count is neither 1 nor the number of materials, when `psat-liquid` is given without `psat-vapour`, for `thermo = NASA7` (`nasa_condensed.yaml` holds no vapour species), for `thermo = custom` (no species file: a custom material gives its own `psat`) and for a solid phase.

Accuracy of the database pairs:

| pair (file) | `p_sat` at the normal boiling point, in atm |
|---|---|
| `H2O(L)` / `H2O` (NASA9) | 0.984 |
| `C7H16(L)` / `C7H16,n-heptane` (Burcat) | 0.962 |
| `C8H18(L)` / `C8H18,n-octane` (Burcat) | 0.960 |
| `C6H14(L)` / `C6H14,n-hexane` (Burcat) | 0.973 (the liquid fit ends at 300 K) |
| `C10H22(L)` / `N-C10H22` (Burcat) | 1.09 (the liquid fit ends at 446.8 K) |
| `N2H4(L)` / `N2H4` (Burcat) | 0.929 |
| `AL(L)` / `AL` (NASA9) | 0.962 |
| `C2H5OH(L)` / `C2H5OH` (Burcat) | 0.847 |
| `CH3OH(L)` / `CH3OH` (Burcat) | 1.32 |
| `C6H6(L)` / `C6H6` (Burcat) | 72: inconsistent entries, do not use |

The rows marked Burcat were obtained with the 2016 edition of `burcat.yaml`, which the user supplies.

Against the IAPWS saturation line the water pair is within 0.1 % at 280–300 K, −0.85 % at 350 K, −2.8 % at 400 K, −6.6 % at 450 K and −31 % at 600 K: the route treats the vapour as an ideal gas and ignores the pressure dependence of the liquid, so the error grows toward the critical point. It also needs a liquid entry with full polynomials (there is none for n-hexadecane) and a material that evaporates as the named molecule (alumina does not: its vapour is Al, AlO and O, and `AL2O3(L)` / `AL2O3` gives 1e-6 atm at 3250 K).

### Temperature-dependent properties

```ini
[GPB-Phase1]
type     = condensed-dispersed
material = AL2O3(L)
thermo   = NASA9
rho      = 2500
```

#### Materials the database does not hold

With `thermo = NASA7`, `NASA9` or `Burcat` (and with neither `thermo` nor `cp`, which means `NASA9`), GPB takes every
material of `material` from that database, in the order of `material`. A material the database does not hold takes
constant properties from the section instead, exactly as a constant-property material: its `cp` and `rho`, its `k` if
given, and its `h0`. GPB prints a line naming the material and the database file. `rho`, `cp`, `k` and `h0` hold one value
per material in the order of `material` (a single value applies to every material); the `cp` of a material the database
holds is not used, and GPB says so.

```ini
[GPB-Phase1]
type     = condensed-dispersed
material = FOO(L) AL2O3(L)
thermo   = NASA9
rho      = 1000 2500
cp       = 1800
h0       = -10000000
groups   = 2 1
```

```text
 -- FOO(L) is not in nasa9.yaml: constant properties from the INI (cp = 1800, rho = 1000, h0 = -1e+07)
 -- AL2O3(L) from nasa9.yaml: its cp in the INI is not used
```

The database tables carry the formation enthalpy (`Enthalpy_abs`), so a material that falls back next to database
materials needs its `h0` on the same scale: without it GPB stops (`give h0`). When no material of the phase is in the
database, `h0` is optional as for any constant-property phase. A material the database lacks with no `cp` stops GPB with
the material and the database named: correct the name or give `cp`. `cp` without `thermo` keeps its meaning: every
material takes the constants, whatever the database holds.

### Custom materials (`thermo = custom`)

With `thermo = custom`, every material of `material` is a `CondensedMaterial` made in `custom.py` (that of
`database/thermo`, or of the case directory), which is given `cp(T)`, `rho(T)` and, optionally, `k(T)`, the enthalpy
`h(T)` and `psat(T)`. This is the way to give a solid or a liquid temperature-dependent properties that no database holds.

```ini
[GPB-Phase1]
type     = liquid-dispersed
name     = drop
material = Foam Graphite
thermo   = custom
Tmin     = 300
Tmax     = 600
```

`Graphite` ships with ATLAS; `Foam` is a class that you write, as in [Custom Substances](../../databases/thermodynamics/custom.md#condensed-materials).
`cp`, `rho`, `k` and `h0` of the section are ignored (a `[WARNING]` names them): the material gives its own. A material
that `custom.py` does not define stops GPB, with the names that it does. The classes, their methods and the checks are
in [Custom Substances](../../databases/thermodynamics/custom.md#condensed-materials).

### Multi-material mixtures

```ini
[GPB-Phase1]
type     = condensed-dispersed
material = AL2O3(L) H2O(L)
thermo   = NASA9
rho      = 2500 1000
```

### Groups specification

For dispersed phases, the user can specify the number of groups to be used for the particle size distribution. This is relevant for sprays and particle-laden flows.

```ini
[GPB-Phase1]
type     = condensed-dispersed
material = AL2O3(L)
thermo   = NASA9
rho      = 2500
groups   = 3
```

### Constants of the materials

The solvers (ICE, IGLOO) need constants that no temperature table holds: a burning rate, a melting point, a latent
heat. Each material line of a dispersed phase's `<name>phase.txt` gives them as `key=value` after
`<material> <groups>`. Every line holds **the same list, with 0 for a constant that is not given**.

The models that use them are **not chosen here** but in the input of the solver (`[ICE-Physics]` for ICE). The solver's
input also overrides the constants.

```mermaid
flowchart LR
    S["[GPB-Phase*]"]
    D["the database<br/>or custom.py"]
    L["line of &lt;name&gt;phase.txt"]
    V["the solver:<br/>its input overrides,<br/>and chooses the models"]
    S -- "wins" --> L
    D --> L
    L --> V
```

```ini
[GPB-Phase2]
type     = condensed-dispersed
name     = part
material = AL(L) AL2O3(L)
thermo   = NASA9
rho      = 1540 2606
groups   = 1 1
K-burn   = 1.39e-6 0
q-comb   = 1.49e7 0
T-ign    = 2300 0
```

writes the lines (the `...` stands for constants that are 0)

```text
AL(L) 1 emissivity=0 ... q-comb=14900000 ... K-burn=1.39e-06 ... T-ign=2300 ... T-melt=933.61 h-fus=396565.1888 cp-solid=1263.974505 T-nuc=0
AL2O3(L) 1 emissivity=0 ... T-melt=2327 h-fus=1092578.276 cp-solid=1433.17105 T-nuc=0
```

The melting constants come from the database.

| Group | Constants, in the order of the line |
|---|---|
| Phase | `emissivity`, `latent-heat` [J/kg], `k-liq` [W/m/K], `mu-liq` [Pa s] |
| Evaporation | `vapour-molar-mass` [kg/kmol], `vapour-specific-heat` [J/kg/K], `boiling-temperature` [K], `boiling-pressure` [Pa], `lewis-number`, `vapour-mass-fraction`, `alpha-e` |
| Combustion | `q-comb` [J/kg], `T-burn` [K], `K-burn` [m^n-burn/s], `n-burn`, `X-eff`, `beta-part`, `T-ign` [K], `d-stop` [m], `d-burnout` [m], `d-gen` [m] |
| Solidification | `T-melt` [K], `h-fus` [J/kg], `cp-solid` [J/kg/K], `T-nuc` [K] |

Density, specific heat and enthalpy are columns of `<name>properties.dat`, never constants. What each constant means
is in the [GPB key reference](input-reference.md).

**One value per material**, in the order of `material`; a single value stands for all of them. In a list, give `0` to
a material that has no value. GPB stops on a value that is not a finite number of 0 or more, and on a wrong number of
values.

!!! warning "0 is not a value"
    On the line, 0 means "not given". To give a solver the value 0 (`vapour-mass-fraction` in dry air, `q-comb`
    without heat of reaction), write it in the solver's input. GPB warns when `vapour-mass-fraction`,
    `vapour-specific-heat`, `q-comb` or `beta-part` is 0 for every material.

#### What the database gives

| Material | Constants |
|---|---|
| a liquid (`(L)`) of NASA7, NASA9 or Burcat whose solid is there too | `T-melt`, where the solid's fit ends; `h-fus` and `cp-solid` there |
| any, with `psat-vapour` | `boiling-temperature`, the normal boiling point of the pair, and `boiling-pressure`, 101325 Pa |
| a `CondensedMaterial` of `custom.py` | its [`constants`](../../databases/thermodynamics/custom.md#constants) |

- A value of the section wins. GPB warns when the two differ by more than 0.1 %.
- The melting constants are given only where the two fits agree: melting absorbs heat, and the two phases have the
  same Gibbs energy there. `Mg(OH)2(L)` of NASA9, for example, gets none.
- The boiling point is given only inside the table. A `boiling-pressure` in the section drops it, as it belongs to one
  atmosphere.
- The database gives no vapour without `psat-vapour`: the name alone cannot tell (alumina does not evaporate as
  `AL2O3`).

#### Constants that are also columns

With `psat-vapour`, the latent heat and the vapour's molar mass and specific heat are the columns `Lv`, `Mv` and `Cpv`,
and the line holds 0 for them. A value for such a material stops GPB; a single value for all the materials goes only to
those without the columns. Direct combustion takes its latent heat from `Lv` or from `latent-heat`.

#### Constants only IGLOO reads

They follow the others, on the lines that have them. Give them only in the phase of IGLOO: ICE has neither model, and
stops on a line that holds one.

| For | Constants |
|---|---|
| What a burning drop carries | `carried`, `share`, `carried-0`, `residue` (`on`, `off`), `d-residue` [m] |
| Breakup | Pilch-Erdman: `Cd`, `B`. Reitz-Diawakar: `WeBag`, `Cb`, `Cstrip`, `Cs`. Reitz-KHRT: `B0`, `B1`, `Ctau`, `CRT`, `mShedLim`, `WeLimit`. TAB: `Comega`, `Cmu`, `WeCrit`, `method` (1, 2), `n`. ETAB: `k1`, `k2`, `WeCrit`, `WeTrans`, `Comega`, `Cmu` |

- **`carried`** names the material that a burning drop carries: a material of the same phase with 0 groups, which is
  never injected. In a list, give `none` to a material that carries nothing (and `off` for `residue`). The other
  carry constants need it.
- A carried material takes no burning, carry or breakup constant.
- GPB adds **`yield`**, the kg of the carried material formed per kg burnt, from the carry reaction of
  `particle-mechanism`:

    ```text
    A 1 ... K-burn=2e-06 ... share=0.2 yield=1.88944156736325 carried=OX residue=on
    OX 0 ...
    ```

- A breakup constant that is not given takes IGLOO's default. `WeCrit` is the critical Weber number as written, which
  IGLOO doubles.

#### Keys that stop GPB

`evaporation`, `liquid-conduction`, `interface`, `boiling`, `combustion`, `solidification`, `breakup` and `carry` chose
the models here. They now stop GPB, with the key of `[ICE-Physics]` that replaces them (`evaporation-interface` for
`interface`; `breakup` and `carry` are models of IGLOO alone).

GPB writes no `<name>models.txt`, and removes the one an earlier version left in `fromATLAStoSolver/`. Delete any copy in
the `INPUT/` of the solver: ICE stops on it.

!!! tip "Comparing ICE and IGLOO"
    `d-burnout` is the one removal size the two share; without it each keeps its own floor (a drop mass of 1e-20 kg).
    To compare a material in the two solvers, give it at about 0.1 of the injected diameter.

### The mass a burning material generates

`particle-mechanism`'s reaction for a burning material may give, besides gas species, one condensed product.
GPB resolves that product as one of two things (any other condensed product stops GPB): the material the drop
carries (`carried`, above), or a **generated mass** — a material of the phase that ICE solves, with a population
(`groups >= 1` there), born in that ICE family. A carrying material whose `carried` material is itself a generated mass
(it also has a population in the phase of ICE) gets both a `carry` record and a combustion record: what the drop does
not carry is handed to the gas as that generated mass, in the same reaction.

GPB finds the phase of ICE as ICE does, in the same `input.ini`:

| `input.ini` has | The generated mass is born in |
|---|---|
| `[ICE-Parameters] phase` | that phase |
| only `[IGLOO-Parameters] phase` | another dispersed phase that holds the material |
| neither | the dispersed phase that holds the material; ICE must solve it |

When more than one phase is left, GPB stops and asks for `[ICE-Parameters] phase`. It does so only if a reaction makes
the material: otherwise the phase of ICE and that of IGLOO may hold the same one.

A burning material that generates mass needs `d-gen`, the diameter of the generated drops [m]. Without it GPB warns, as
the solver's input may give it. GPB stops on a `d-gen` where nothing is generated. The reaction itself, written out,
appears as a comment above the material's record of `<name>products.txt`, whose combustion record (or `release`, for the carried mass that, born as
generated mass whole, goes to the gas) then ends in the output prefix of the phase of ICE: see
[Output Files](./output.md#prefixproductstxt), which hydra-MI2 reads to route the generated mass into that ICE family.

```ini
[GPB-Phase1]
type    = ideal-gas
name    = gas
species = N2 H2O H2
thermo  = NASA9
Tmax    = 4000

[GPB-Phase2]
type       = condensed-dispersed
name       = part
thermo     = NASA9
material   = AL(L) AL2O3(L)
groups     = 1 1
rho        = 1540 2606
Tmax       = 4000
particle-mechanism = al-h2o-gen    ; 2 AL(L) + 3 H2O => AL2O3(L) + 3 H2
K-burn     = 1.39e-6
n-burn     = 1.8
X-eff      = 0.5
T-ign      = 2300
beta-part  = 0.02
q-comb     = 1.49e7
d-gen      = 1.0e-6 0

[ICE-Parameters]
phase = part

; AL2O3(L)'s table crosses its melting point, 2327 K (below)
[ICE-Physics]
combustion     = Beckstead none
solidification = off on
```

AL2O3(L), the second material of the same phase, is AL(L)'s generated mass (it has a population, `groups = 1`,
in the same `[GPB-Phase2]`); this writes `d-gen=1e-06` on AL(L)'s line and ends the
combustion record of `part-products.txt` with the output prefix of `[GPB-Phase2]` (`part-`).

A generated mass whose database table crosses its melting point inside `[Tmin, Tmax]` holds no heat of fusion there:
only ICE's solidification model adds it.

| The generated mass is named by | `[ICE-Physics]` in the same file | GPB |
|---|---|---|
| the liquid (`AL2O3(L)`) | `solidification` is `on` for it | goes on; the line holds the database's melting constants |
| the liquid | `solidification` is `off` for it, or missing | stops |
| the liquid | no such section, or `[ICE-Parameters] phase` names another phase | warns: it cannot check |
| a solid whose fit is extended past its end (`AL2O3(a)`) | any | stops: name the liquid, or set `Tmax` at the melting point or lower |

## Solid Phase (`type = solid`)

`solid-bulk` is accepted as a synonym of `solid`, and `solid-bulk` is the word the generated `<prefix>phase.txt` carries on its first line.

Used to model walls and structural materials. Same syntax as the condensed-dispersed phase, but with `type = solid`.
A wall whose properties vary with temperature is a `thermo = custom` material; its `k(T)` is written in the `Conductivity`
column (the materials that ship with ATLAS are listed in [Custom Substances](../../databases/thermodynamics/custom.md#shipped-materials)):

```ini
[GPB-Phase1]
type     = solid
name     = solido
material = UC
thermo   = custom
```

Groups specification is not relevant for solid phases, as they are not dispersed.

---