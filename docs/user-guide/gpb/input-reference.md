# ATLAS GPB Input Parameters


## GPB

| Parameter | Default | Allowed | Required | Description |
|-----------|---------|---------|----------|-------------|
| input-file | input.ini |  | no | Input INI file consumed by GPB. |

## GPB-Phase*

| Parameter | Default | Allowed | Required | Description |
|-----------|---------|---------|----------|-------------|
| type | ideal-gas | ideal-gas,heavy-gas,condensed-dispersed,liquid-dispersed,solid-dispersed,solid,solid-bulk,real-fluid | no | Phase model selector for the current section. |
| modeling |  | lagrangian,eulerian | no | Dispersed phase treatment the solver will use; written on line 1 of <name>phase.txt as modeling=<value>. |
| name |  |  | no | Prefix for generated output files. |
| Tmin | 1 | >0 | no | Minimum tabulation temperature [K] (integer; the tables have a 1 K step). |
| Tmax | 5000 | >0 | no | Maximum tabulation temperature [K] (integer; the tables have a 1 K step). |

## GPB-IdealGas

| Parameter | Default | Allowed | Required | Description |
|-----------|---------|---------|----------|-------------|
| phase |  |  | no | Existing Cantera phase file stem (without .yaml): the name of the database file, which may differ from the phase name inside it. |
| thermo |  | NASA7,NASA9,Burcat,custom | no | Source of the species thermodynamics: a database (NASA7, NASA9, Burcat) or custom (the IdealGasSpecies of custom.py). Burcat is not distributed with ATLAS: database/thermo/external/README.md. Without it, the species of a reactions file keep the thermo records of the file. |
| transport |  | CEA,cantera | no | Transport model source. |
| reactions |  |  | no | Reaction mechanism file stem (without .yaml). |
| strict-thermo | False | True,False | no | Refuse (instead of warning) when a database thermo record replaces a mechanism species record by more than 1 kJ/mol at 298.15 K. |
| inerts-mixing | False | True,False | no | Mix equilibrium species into a single mixture phase. |
| species |  |  | no | Manual inert species list. |
| add-species |  |  | no | Alternative key for manual inert species list. |
| mixture |  |  | no | Custom mixture composition string/dictionary. |
| mixture-name | mix |  | no | Output name for custom mixture. |
| cp |  |  | no | Constant-pressure specific heat array for fixed-gas species. |
| cv |  |  | no | Constant-volume specific heat array for fixed-gas species. |
| gamma |  |  | no | Specific-heat ratio array for fixed-gas species. |
| R |  |  | no | Specific gas constant array for fixed-gas species. |
| mw |  |  | no | Molecular weight array for fixed-gas species. |
| mil |  |  | no | Dynamic viscosity array for fixed-gas species. |
| kl |  |  | no | Thermal conductivity array for fixed-gas species. |
| Pr |  |  | no | Prandtl number array for fixed-gas species: gives the missing one of mil and kl, or with mil-law = sutherland the conductivity k = mu cp/Pr. |
| mil-law | constant | constant,sutherland | no | Viscosity law of the fixed-gas species: constant (mil) or sutherland, mu = mil-ref (T/T-ref)^1.5 (T-ref + S-mil)/(T + S-mil), with the conductivity from Pr (k = mu cp/Pr) or the constant kl. |
| mil-ref |  | >0 | no | mil-law = sutherland: viscosity at T-ref [Pa s], one per fixed-gas species. |
| T-ref |  | >0 | no | mil-law = sutherland: temperature of mil-ref [K], one per fixed-gas species. |
| S-mil |  | >0 | no | mil-law = sutherland: Sutherland temperature [K], one per fixed-gas species. |

## GPB-Equilibrium

| Parameter | Default | Allowed | Required | Description |
|-----------|---------|---------|----------|-------------|
| CEA-file |  |  | no | CEA input file stem (.inp extension optional). |
| CEA-section | 1 | >=1 | no | Section index inside CEA output. |
| eq-pressure |  |  | no | Cantera equilibrium pressure as [value, unit]. |
| eq-fuel |  |  | no | Cantera equilibrium fuel composition entry. |
| eq-oxidizer |  |  | no | Cantera equilibrium oxidizer composition entry. |
| eq-of |  | >0 | no | Cantera equilibrium oxidizer-to-fuel ratio. |
| eq-fuel-T | 100.0 |  | no | Fuel inlet temperature for equilibrium setup [K]. |
| eq-oxidizer-T | 90.170 |  | no | Oxidizer inlet temperature for equilibrium setup [K]. |

## GPB-Condensed

| Parameter | Default | Allowed | Required | Description |
|-----------|---------|---------|----------|-------------|
| thermo | NASA9 | NASA7,NASA9,Burcat,custom | no | Source of the material thermodynamics: a database (NASA7, NASA9, Burcat; NASA9 when both thermo and cp are absent) supplies every material it holds; a material it lacks takes the constant cp and rho of the section, and h0 when other materials come from the database. custom takes every material from the CondensedMaterial substances of custom.py (cp, rho, k and optionally the enthalpy and p_sat as functions of T). With cp and no thermo every material is constant. SP-database is the former name of custom. |
| material | ATLAS |  | no | Condensed-phase material names. |
| groups | 1 |  | no | Group index per condensed material. |
| h0 |  |  | no | Optional enthalpy at 298.15 K [J/kg], one per fixed-cp material; makes the Enthalpy column absolute (`h = cp*T + h0 - cp*298.15`, header Enthalpy_abs). |
| psat-vapour |  |  | no | Vapour species of the thermo database (thermo = NASA9 or Burcat), one per material, none to skip one: adds the columns Psat [Pa], Lv [J/kg], Mv [kg/kmol] and Cpv [J/(kg K)] to <name>properties.dat, from the liquid/vapour pair: `p_sat = 1e5*exp(-(g_vap - g_liq)/(R*T))`, `Lv = (h_vap - h_liq)/Mv`, `Cpv = cp_vap/Mv` (dispersed phases only). |
| psat-liquid |  |  | no | Liquid species paired with psat-vapour, one per material; default = the material name. |
| particle-mechanism |  |  | no | Reaction file of the burning materials of a dispersed phase: <stem>.yaml of the case directory, else of database/particle-combustion/. A reaction consumes one material: into gas species only (the combustion record of <name>products.txt), or into gas species and the one condensed product that carried names (the carry record); a reaction that consumes a carried material gives its release record. Every gas species of a reaction is a species of the gas phase. hydra-MI2 reads the file; the burning rate stays the solver model named by combustion. A material with combustion and no reaction stops GPB. |
| cp |  |  | no | Fixed specific heat values for condensed materials. |
| k |  |  | no | Fixed thermal conductivity values for condensed materials. |
| rho |  |  | no | Density values for condensed materials. |
| emissivity |  |  | no | Emissivity of the drops, for the grey-body exchange with the gas. Absent or 0: no radiation. |
| latent-heat |  |  | no | Latent heat of vaporisation [J/kg] (evaporation, and combustion = direct). Not with psat-vapour, which gives the Lv column. |
| k-liq |  |  | no | Thermal conductivity of the liquid [W/m/K] (liquid-conduction = P2T). |
| mu-liq |  |  | no | Viscosity of the liquid [Pa s] (liquid-conduction = P2T). |
| vapour-molar-mass |  |  | no | Molar mass of the vapour [kg/kmol] (evaporation). Not with psat-vapour, which gives the Mv column. |
| vapour-specific-heat |  |  | no | Specific heat of the vapour [J/kg/K] (evaporation). Not with psat-vapour, which gives the Cpv column. |
| boiling-temperature |  |  | no | Boiling temperature [K] at boiling-pressure (evaporation). Absent: the normal boiling point of the psat-vapour pair, where the table holds it. |
| boiling-pressure |  |  | no | Pressure of boiling-temperature [Pa]. Absent: that of the pair (one atmosphere) where the pair gives boiling-temperature, else 0, the default of the solver. |
| lewis-number |  |  | no | Lewis number of the vapour in the gas (evaporation). |
| vapour-mass-fraction |  |  | no | Mass fraction of the vapour in the gas far from the drop (evaporation). |
| alpha-e |  |  | no | Accommodation coefficient of the Langmuir-Knudsen interface (evaporation). |
| q-comb |  |  | no | Heat of combustion per unit mass of the material [J/kg], as the burning model uses it: Beckstead heats the particle by beta-part*q-comb*abs(mdot), direct takes it in its transfer number. The heat the gas receives is the reaction heat of particle-mechanism, not this key. |
| T-burn |  |  | no | Burning temperature [K] of the direct model: the drop burns at it and is held at it. |
| K-burn |  |  | no | Burn-rate coefficient of the Beckstead model at X-eff = 1 [m^n-burn/s]. |
| n-burn |  |  | no | Diameter exponent of the Beckstead model (nominal 1.8, range 1.5-1.8). |
| X-eff |  |  | no | Effective oxidiser mole fraction of the Beckstead model, C_O2 + 0.6 C_H2O + 0.22 C_CO2; weights K-burn linearly [Beck05]. |
| beta-part |  |  | no | Fraction of q-comb the particle keeps (Beckstead; weakly constrained). |
| T-ign |  |  | no | Ignition temperature [K] of the Beckstead model: the particle is inert below it. |
| d-stop |  |  | no | Diameter [m] of the residue a burning drop leaves: below it the drop no longer burns and stays, inert (both models, ICE and IGLOO). Absent or 0: the drop burns out. |
| d-burnout |  |  | no | Diameter [m] at which a burning drop without residue is removed and handed whole to the gas (ICE and IGLOO). Absent or 0: the bound built into the solvers, a drop mass of 1e-20 kg. |
| d-gen |  |  | no | Diameter [m] of the generated drops a burning material makes, when its reaction makes a condensed product that is a material of an eulerian phase (the generated mass, born in that ICE family). Absent there: a warning, and the input of the solver must give it. GPB stops when it is given and nothing is generated. |
| T-melt |  |  | no | Melting temperature [K] (solidification). Absent: that of a liquid (L) of the database. |
| h-fus |  |  | no | Heat of fusion [J/kg] (solidification). Absent: that of a liquid (L) of the database, at its melting point. |
| cp-solid |  |  | no | Specific heat of the solid [J/kg/K] (solidification). Absent: that of a liquid (L) of the database, at its melting point. |
| T-nuc |  |  | no | Nucleation temperature of the supercooled liquid [K] (solidification). Absent or 0: the default of the solver, 0.8*T-melt. |
| share |  |  | no | Part of the product formed that a burning drop keeps, [0, 1] (IGLOO). |
| carried |  |  | no | The material a burning drop carries: the name of a material of this phase with 0 groups, none for a material that carries nothing. The carry reaction of particle-mechanism makes it; GPB adds yield, the kg of it formed per kg burnt, to the line (IGLOO). |
| carried-0 |  |  | no | Carried mass fraction of the injected particle, [0, 1); needs a carried material (IGLOO). |
| residue |  | on,off | no | on: at burnout the carried mass becomes a parcel of the carried material; off: it is handed to the gas, which needs the release reaction of the carried material in particle-mechanism (IGLOO). |
| d-residue |  |  | no | Diameter [m] of the residue parcels of a carried material, the mass flow kept; 0: one residue per droplet (IGLOO). |
| Cd |  |  | no | Pilch-Erdman drag constant (default 1.0). |
| B |  |  | no | Pilch-Erdman breakup constant (default 0.116). |
| WeBag |  |  | no | Reitz-Diawakar bag-breakup Weber threshold (default 6). |
| Cb |  |  | no | Reitz-Diawakar bag time constant (default pi). |
| Cstrip |  |  | no | Reitz-Diawakar stripping Weber threshold constant (default 0.5). |
| Cs |  |  | no | Reitz-Diawakar stripping time constant (default 20; 8 Ranger-Nicholls, sqrt(3) O'Rourke-Amsden). |
| B0 |  |  | no | Reitz-KHRT KH child-size constant (default 0.61). |
| B1 |  |  | no | Reitz-KHRT KH breakup-time constant (default 20). |
| Ctau |  |  | no | Reitz-KHRT RT time constant (default 1). |
| CRT |  |  | no | Reitz-KHRT RT wavelength constant (default 0.1). |
| mShedLim |  |  | no | Reitz-KHRT shed-mass fraction limit (default 0.03). |
| WeLimit |  |  | no | Reitz-KHRT Weber limit (default 6). |
| Comega |  |  | no | TAB and ETAB oscillation frequency constant (default 8). |
| Cmu |  |  | no | TAB and ETAB oscillation damping constant (default 5). |
| WeCrit |  |  | no | TAB and ETAB critical Weber number (default 6; IGLOO doubles it). |
| method |  | 1,2 | no | TAB product-size law: 1 chi-square, 2 Rosin-Rammler (default 2). |
| n |  |  | no | TAB Rosin-Rammler spread parameter of method 2 (default 3.5). |
| k1 |  |  | no | ETAB bag-regime rate constant (default 0.2222). |
| k2 |  |  | no | ETAB stripping-regime rate constant (default 0.2222). |
| WeTrans |  |  | no | ETAB bag-to-stripping transition Weber number (default 80). |

## GPB-RealFluid

| Parameter | Default | Allowed | Required | Description |
|-----------|---------|---------|----------|-------------|
| fluid |  |  | yes | Fluid name accepted by selected real-fluid model. |
| pmin |  | >0 | yes | Minimum pressure bound [Pa]. |
| pmax |  | >0 | yes | Maximum pressure bound [Pa]. |
| Tmin |  | >0 | yes | Minimum temperature bound [K]. |
| Tmax |  | >0 | yes | Maximum temperature bound [K]. |
| NP | 200 | >=2 | no | Number of pressure grid points. |
| NH | 200 | >=2 | no | Number of enthalpy grid points. |
| thermo | coolprop | coolprop,redlich-kwong,peng-robinson,custom,constant | no | Source of the fluid thermodynamics: CoolProp, a Cantera cubic equation of state (redlich-kwong, peng-robinson), custom (the RealFluid of custom.py named by fluid) or constant (the properties cp, rho, mu, k given in the section; fluid is then only a label). model is the former name of thermo. |
| cp |  | >0 | no | thermo = constant: specific heat [J/kg/K]. |
| rho |  | >0 | no | thermo = constant: density [kg/m3]. |
| mu |  | >0 | no | thermo = constant: dynamic viscosity [Pa s]. |
| k |  | >0 | no | thermo = constant: thermal conductivity [W/m/K]. |
| a | 500 | >0 | no | thermo = constant: speed of sound [m/s]; without it 500 m/s and a WARNING. |

## GPB-Pyrolysis*

| Parameter | Default | Allowed | Required | Description |
|-----------|---------|---------|----------|-------------|
| name |  |  | yes | Name of the pyrolysis-gas table (one word, at most 64 characters): the key pyrolysis-gas of a BCB gsi section (BC 506) names it. |
| phase |  |  | no | Name of the [GPB-Phase*] ideal-gas phase whose species the table follows (optional when the deck builds one ideal-gas phase); the product is <phase>-pyrolysis.dat, one table per section. |
| elements |  |  | yes | Elements of the pyrolysis-gas makeup (symbols, case-sensitive: C H O). |
| massf |  |  | yes | Mass fraction of each element, in the order of elements, each in (0, 1]; the sum must be 1 (within 1e-3 renormalised with a WARNING). |
| p |  | >0 | no | Pressure levels [Pa], strictly ascending; or p-min, p-max and p-n. |
| p-min |  | >0 | no | Lowest pressure level [Pa] (with p-max and p-n). |
| p-max |  | >0 | no | Highest pressure level [Pa] (with p-min and p-n). |
| p-n |  | >=1 | no | Number of pressure levels from p-min to p-max (1: one level, p-max = p-min). |
| p-spacing | linear | linear,log | no | Spacing of the p-n levels. |
| T |  |  | yes | Temperature grid [K]: T-min T-max T-step, (T-max - T-min)/T-step an integer (at least two levels). |
| treatment | gas-only | gas-only,strip | no | gas-only: equilibrium of the gas species alone, graphite excluded (the elements of every row equal the makeup); strip: graphite allowed, removed, the gas renormalised (the thesis and RFRAR tables). |
