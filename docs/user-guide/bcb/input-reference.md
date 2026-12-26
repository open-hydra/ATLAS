# BCB Input Parameters

Units: every value is SI (Pa, K, J/kg, kg m^-2 s^-1 for `g`, m/s, rad), with two exceptions: `ds` and `delta` are in cm (converted to m), and the angle `t` of `direction` is in degrees in `range`/`range<n>` and in the `*-file` profiles (converted to rad). `alphap` and `betap` are written into the record as given.


## ATLAS-Parameters

| Parameter | Default | Allowed | Required | Description |
|-----------|---------|---------|----------|-------------|
| BCB-file | input.ini |  |  no | INI file containing BCB block and boundary definitions. |
| MG-levels | 1 | >=1 |  no | Number of multigrid levels for which BC files are written. |
| BC-force-connect | T |  |  no | Force standard connection matching when chimera is off. |
| BC-chimera | F |  |  no | Enable the overset search on the faces declared chimera. Faces declared connection keep the standard matching. |
| BC-force-chimera | F |  |  no | Extend the overset search to every unresolved face, whatever its declared type. Facelets without donors keep their own BC. |
| strict-keys | T |  |  no | F turns the error on a key the tool does not read (or not honoured by the resolved BC type, or y of an undeclared species) into a WARNING; wrong values are always errors (keys with the prefix ignore- are never read). |

## BCB-Block*

| Parameter | Default | Allowed | Required | Description |
|-----------|---------|---------|----------|-------------|
| phase |  |  |  no | Space-separated phase names. Blank means all phases. |
| face1 |  |  |  no | Boundary section name assigned to face 1. |
| face2 |  |  |  no | Boundary section name assigned to face 2. |
| face3 |  |  |  no | Boundary section name assigned to face 3. |
| face4 |  |  |  no | Boundary section name assigned to face 4. |
| face5 |  |  |  no | Boundary section name assigned to face 5. |
| face6 |  |  |  no | Boundary section name assigned to face 6. |

## bc-section

| Parameter | Default | Allowed | Required | Description |
|-----------|---------|---------|----------|-------------|
| type | null | null<br>axisymmetric<br>extrapolation<br>connection<br>chimera<br>symmetry<br>periodic<br>wall<br>inlet<br>outlet<br>manifold<br>gsi |  no | Boundary-condition type for the named section. |
| <phase>-type |  |  |  no | Dispersed phase on a face of type axisymmetric: outlet lets that phase leave through the axis (BC 400 in its file), symmetry mirrors it at the axis (BC 300); the other phases keep 200. Read nowhere else. |
| direction |  |  |  no | Patch directions using x,y,z,r,t,i,j,k. |
| patch<n> |  |  |  no | Named sub-patch section used by multipatch boundaries. |
| range<n> | 0.0 |  |  no | Sub-patch limits associated with patch<n>. |
| blocks | 0 |  |  no | Periodic source and destination block indices. |
| faces | 0 |  |  no | Periodic source and destination face indices. |
| outlet |  |  |  no | Manifold: the faces where the gas leaves the domain into it, as block:face pairs (deck block numbers; e.g. 1:2, 3:2). Required. |
| inlet |  |  |  no | Manifold: the faces where the gas comes back in, as block:face pairs. Required. |
| K | 0.0 | >=0 |  no | Manifold: loss coefficient on the dynamic head of the outlet faces (p0_in = p0-ratio (p0_out - K q_out)). |
| mdot-ratio | 1.0 |  |  no | Manifold: mass flow of the inlet faces over that of the outlet faces (one element out of N, a bleed). |
| p0-ratio | 1.0 |  |  no | Manifold: total pressure of the inlet faces over that of the outlet faces (a turbine between them). |
| dh0 | 0.0 |  |  no | Manifold: total enthalpy taken out between the outlet and the inlet faces [J/kg] (the specific work of a turbine). |
| file-direction |  |  |  no | Coordinate or index directions used by varying BC files. |
| range-file |  |  |  no | File of the injector plate patches (with inner-patch and outer-patch). |
| inner-patch |  |  |  no | Section applied inside the range-file patches. |
| outer-patch |  |  |  no | Section applied outside the range-file patches. |
| full-plate | F |  |  no | With range-file: T maps the face as a full injector plate of square sectors, F maps the injectors of the range-file one by one. |
| z-hydra | 1.0 |  |  no | With range-file and full-plate = F: depth of the pure 2-D (x,y) mesh in the equivalent radius A/(2 z-hydra) of each injector (injector_data_block<b>_face<f>.dat). |
| eq-OG | F |  |  no | Keep only the gaseous products of the CEA equilibrium of `eq-CEA-file`: the condensed products are dropped and the mass fractions of the gaseous ones are renormalised to 1. |
| eq-CEA-file |  |  |  no | CEA input file used to derive equilibrium composition. |
| eq-CEA-section | 1 | >=1 |  no | CEA section index used when eq-CEA-file is provided. |
| yspecies | 0.0 |  |  no | Mass fraction assigned to a species name suffix: one number in [0, 1]. |
| alpha | 0.0 |  |  no | Flow angle [rad] from x towards y. ICB takes the direction (cos alpha cos beta, sin alpha cos beta, sin beta); BCB writes the angle into the record as given, or normal when the key is left out, and the solver gives it its meaning (MOSE: see the BC types page of BCB). |
| beta | 0.0 |  |  no | Flow angle [rad] towards z (see alpha). |
| u | 0.0 |  |  no | Prescribed x-velocity component. |
| v | 0.0 |  |  no | Prescribed y-velocity component. |
| w | 0.0 |  |  no | Prescribed z-velocity component. |
| un | 0.0 |  |  no | Prescribed normal velocity component. |
| nuTilde | 0.0 |  |  no | Spalart-Allmaras working variable nu_tilde [m2/s] (not the eddy viscosity), specific. BCB writes it as given; the solver multiplies it by the density of the boundary state. |
| k | 0.0 |  |  no | Turbulent kinetic energy k [m2/s2], specific. BCB writes it as given; the solver multiplies it by the density of the boundary state. |
| omega | 0.0 |  |  no | Specific dissipation rate omega [1/s], specific. BCB writes it as given; the solver multiplies it by the density of the boundary state. |
| Rij | 0.0 |  |  no | Normal Reynolds stresses R11 = R22 = R33 [m2/s2], specific, one value for the three (the shear stresses are set to 1e-8). BCB writes it as given; the solver multiplies it by the density of the boundary state. |
| nrans | 0 | >=0 |  no | Explicit turbulence model size override. |
| surface-reactions | none |  |  no | Surface-reactions model for GSI boundaries. |
| pyrolysis-model | none |  |  no | Pyrolysis model for GSI boundaries. |
| pyrolysis-gas |  |  |  no | Pyrolysing ablator (BC 506, with surface-reactions and qrad): name of a [GPB-Pyrolysis<n>] table; the record carries its position in <phase>-pyrolysis.dat (case directory, else fromATLAStoSolver/). |
| phi | 0.0 | >=0 |  no | Pyrolysing ablator (BC 506): mdot_pg/mdot_ch = rho_v/rho_ch - 1, the pyrolysis-gas mass flux per unit char mass flux; required (or phi-file). |
| hv0 | 0.0 |  |  no | Pyrolysing ablator (BC 506): enthalpy of the virgin material at the undisturbed temperature [J/kg], on the datum of the gas tables (elements 0 at 298.15 K); required (or hv0-file). |
| binder-volume-fraction | 1.0 |  |  no | Pyrolysing fuel (BC 504): binder volume fraction of a fuel loaded with a condensed phase, in (0, 1]; the solver takes the pyrolysis law times it (last field of the record). 1, the default: an unloaded fuel. The condensed phase is injected with <phase>-krho. |
| cp | 0.0 |  |  no | GSI boundary specific heat. |
| Ti | 0.0 |  |  no | GSI boundary ignition temperature. |
| dh | 0.0 |  |  no | GSI boundary heat of reaction. |
| nuTilde | 0.0 |  |  no | Spalart-Allmaras working variable nu_tilde [m2/s] (not the eddy viscosity), specific. BCB writes it as given; the solver multiplies it by the density of the boundary state. |
| k | 0.0 |  |  no | Turbulent kinetic energy k [m2/s2], specific. BCB writes it as given; the solver multiplies it by the density of the boundary state. |
| omega | 0.0 |  |  no | Specific dissipation rate omega [1/s], specific. BCB writes it as given; the solver multiplies it by the density of the boundary state. |
| Rij | 0.0 |  |  no | Normal Reynolds stresses R11 = R22 = R33 [m2/s2], specific, one value for the three (the shear stresses are set to 1e-8). BCB writes it as given; the solver multiplies it by the density of the boundary state. |
| nrans | 0 | >=0 |  no | Explicit turbulence model size override. |
| a | 0.0 |  |  no | Burn-rate coefficient a of r = a (p/pRef)^n [m/s] of a solid-propellant grain (BC 502), required: the key or an a-file; a = 0 is a surface that does not burn (grain-wall = T). |
| n | 0.0 |  |  no | Burn-rate pressure exponent. |
| pRef | 1.0 |  |  no | Reference pressure for the burn law. |
| rhoGrain | 0.0 |  |  no | Solid propellant density. |
| SF | 1.0 |  |  no | Scale factor for the grain propellant. |
| grain-wall | F |  |  no | How the solver applies a grain (BC 502, the mode of its record): T, a wall that blows the products in (mode 1); F, the default, the mass-flux inlet (mode 2) with the mass flux of the burn law and the turbulence keys of the section (nuTilde; k, omega; Rij, omega), as the inlets 401-404. Taf is the total temperature of the products in both. |
| mach | 0.0 |  |  no | Ideal-gas Mach number. |
| p0 | 0.0 |  |  no | Ideal-gas stagnation pressure. |
| T0 | 0.0 |  |  no | Ideal-gas stagnation temperature. |
| h0 | 0.0 |  |  no | Ideal-gas stagnation enthalpy. |
| T | 0.0 |  |  no | Ideal-gas static temperature. |
| g | 0.0 |  |  no | Mass flux for inlet boundaries. |
| p | 0.0 |  |  no | Static pressure for outlet or far-field boundaries. |
| p0-time-file | none |  |  no | Time-series file for total pressure (two columns: time [s], p0 [Pa]). |
| p-time-file | none |  |  no | Time-series file for static pressure, which no BC record carries: BCB writes nothing for it. |
| time-file | none |  |  no | Time-series file of full boundary state. |
| periodic | F |  |  no | Treat a time-file series as periodic. |
| rf | 1.0 |  |  no | Boundary relaxation factor (MOSE uses it on BC 404, 405, 406 and 408 only). |
| Ae_At | 0.0 | 0 or >=1 |  no | Nozzle exit-to-throat area ratio (0 = not given). |
| psub | 0.0 |  |  no | Nozzle (BC 420) exit pressure of the just-choked subsonic solution; given with g and psup, or computed from Ae_At. |
| psup | 0.0 |  |  no | Nozzle (BC 420) design exit pressure of the supersonic expansion; given with g and psub, or computed from Ae_At. |
| a1-a3 | 0.0 | [0,1] |  no | Borda injector throat-to-face area ratio A1/A3: nonzero selects the Borda choked injector (BC 421, Q2D solver, 2D meshes only); 0 = not given. |
| line-file | none |  |  no | Unwrapped (2D) time record mapped onto the 3D face; BCB then writes time-file (angular mapping, see bc-types). |
| center | 0.0 |  |  no | Cylinder axis point x y z of the line-file mapping (required with line-file). |
| strip-j-face | 1 | >=1 |  no | Node row of the line-file zone used as the strip. |
| axis | auto | auto<br>x<br>y<br>z |  no | Cylinder axis of the line-file mapping; auto = dominant component of the mean inward normal of the face. |
| n-repeat | 1 | >=1 |  no | Sector strips: the line-file covers 2 pi / n-repeat of the face and is repeated n-repeat times around it. |
| q | 0.0 |  |  no | Prescribed wall heat flux. |
| T | 0.0 |  |  no | Prescribed wall temperature. |
| ks | 0.0 |  |  no | Wall roughness height. |
| eps | 0.0 |  |  no | Wall emissivity. |
| q | 0.0 |  |  no | Prescribed wall heat flux. |
| T | 0.0 |  |  no | Prescribed wall temperature. |
| q-time-file | none |  |  no | Time-series file for wall heat flux. |
| T-time-file | none |  |  no | Time-series file for wall temperature. |
| qrad | 0.0 |  |  no | Radiative heat flux. |
| hconv | 0.0 |  |  no | Convective heat-transfer coefficient. |
| Tref | 0.0 |  |  no | Reference temperature for convection. |
| eps | 0.0 |  |  no | Wall emissivity. |
| ablating | F |  |  no | Solid phase (FUSS): T on a wall writes the ablating wall BC 306 (lambda, Tinf, bprime-file, env-file); T on a connection writes BC 307, the FUSS side of a FUSS-MOSE interface (Tinf, bprime-file), whose gas side stays 103. |
| lambda | 0.0 | >=0 |  no | Blowing-correction exponent of the ablating wall (BC 306); 0 = no correction. |
| Tinf | 0.0 | >0 |  no | Background temperature of the re-radiation of the ablating wall (BC 306, 307). |
| bprime-file | none |  |  no | B' table of the ablating wall (BC 306, 307): bare file name, opened by the solver under INPUT/; none = no table (306 only, every env row with chem = 0). |
| env-file | none |  |  no | Environment time table of the ablating wall (BC 306): bare file name, opened by the solver under INPUT/. |
| krho | 0.0 |  |  no | Density ratios for dispersed populations. |
| kV | 1.0 |  |  no | Velocity scaling factors for dispersed populations. |
| delta | 0.0 | >=0 |  no | Acceleration length of the injected particles (cm; converted to m): > 0 replaces kV by the speed ratio a particle released at rest reaches over this distance (solver's drag law). Given > 0 for every population of the phase, the record 401 becomes 411 and 403 becomes 413, with delta in field 2; not used by 402. |
| kT | 1.0 |  |  no | Temperature scaling factors for dispersed populations. |
| gp | 0.0 |  |  no | Mass flux per dispersed population. |
| up | 0.0 |  |  no | x-velocity component per dispersed population. |
| vp | 0.0 |  |  no | y-velocity component per dispersed population. |
| wp | 0.0 |  |  no | z-velocity component per dispersed population. |
| Vp | 0.0 |  |  no | Velocity magnitude per dispersed population. |
| Tp | 0.0 |  |  no | Temperature per dispersed population. |
| rp | 0.0 |  |  no | Particle radii per dispersed population. |
| dp | 0.0 |  |  no | Particle diameters per dispersed population. |
| sigmap | 0.0 |  |  no | Particle dispersion widths. |
| distribution |  |  |  no | Size-distribution law of a dispersed population (prefixed by the phase name: <phase>-distribution): Dirac, Normal, LogNormal, RosinRammler, or the path of a file of size classes, one per line: particle radius [m] and mass fraction (the solver normalises the fractions and reads the table as a histogram). With sigmap = 0 a law name gives Dirac; a file is kept whatever sigmap is. |
| ds | 0.0 |  |  no | Injection-point spacing per dispersed population (cm; converted to m). |
| alphap | 0.0 |  |  no | Primary injection angle per dispersed population. |
| betap | 0.0 |  |  no | Secondary injection angle per dispersed population. |
| rRes | 0.0 |  |  no | Residual radius per dispersed population. |
| Tsat | 0.0 |  |  no | Saturation temperature per dispersed population. |
| ks-file |  |  |  no | ASCII file providing varying values for ks. |
| q-file |  |  |  no | ASCII file providing varying values for q. |
| T-file |  |  |  no | ASCII file providing varying values for T. |
| Tref-file |  |  |  no | ASCII file providing varying values for Tref. |
| hconv-file |  |  |  no | ASCII file providing varying values for hconv. |
| qrad-file |  |  |  no | ASCII file providing varying values for qrad. |
| eps-file |  |  |  no | ASCII file providing varying values for eps. |
| alpha-file |  |  |  no | ASCII file providing varying values for alpha. |
| beta-file |  |  |  no | ASCII file providing varying values for beta. |
| g-file |  |  |  no | ASCII file providing varying values for g. |
| krho-file |  |  |  no | ASCII file providing varying values for krho. |
| a-file |  |  |  no | ASCII file providing varying values for a. |
| n-file |  |  |  no | ASCII file providing varying values for n. |
| pRef-file |  |  |  no | ASCII file providing varying values for pRef. |
| rhoGrain-file |  |  |  no | ASCII file providing varying values for rhoGrain. |
| SF-file |  |  |  no | ASCII file providing varying values for SF. |
| mach-file |  |  |  no | ASCII file providing varying values for mach. |
| p-file |  |  |  no | ASCII file providing varying values for p. |
| phi-file |  |  |  no | ASCII file providing varying values for phi. |
| hv0-file |  |  |  no | ASCII file providing varying values for hv0. |
