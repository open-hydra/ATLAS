"""What the mass a condensed material loses becomes: <name>coupling.txt of every dispersed phase, which hydra-MI2 alone
reads, for the phase of ICE and for the phase of IGLOO. Run after every [GPB-Phase*] is built: it reads back the phase
files of this run. The format is in docs/user-guide/gpb/output.md.

One reaction per process GPB can resolve for a material; the coupler keeps those of the processes the solver runs:
  evaporation  the material becomes its vapour (psat-vapour)
  combustion   the reaction of particle-mechanism that consumes it and gives gas species, and at most one generated
               mass: a material, with a population, of the phase that ICE solves, born in that ICE family. [ICE-
               Parameters] phase names that phase; when it is not given, it is the one dispersed phase, other than that
               of [IGLOO-Parameters] phase, where the material has a population. It also holds the oxidisers of the
               burning rate and their weights
  carry        the reaction that consumes it and gives one condensed product, the material that carried= names on
               its line (the material the drop carries): the gas species it draws and frees, per kg of the
               material; its mass of product per kg of material is the yield= GPB adds to that line
  release      the reaction that consumes a carried material and gives gas species only (the carried mass handed to
               the gas); a carried material that is also a generated material needs none: it is born as generated
               mass whole
The heat of the last three is in the formation enthalpies of the species, so every gas species of a reaction is a
species of the gas phase. The models are chosen in the input of the solver, so a reaction that a model may miss is
reported here, and hydra-MI2 stops without the ones it needs."""
import os
import re
import yaml
import cantera as ct
from PiNeR import get
import config
from config import PARTICLE_MECH_DIR, require_burcat
from ini.condensed import (CP_read_models, CP_read_material, CP_read_psat_pairs, CP_read_enthalpy_datum,
                           CP_read_particle_mechanism, CP_ice_solidification, CP_solver_phase, CP_is_list)
from .builder import THERMO_FILES
from .constants import CONDENSED_SUFFIX, composition, h_table, melting_point

T_REF = 298.15
TERM = re.compile(r'^\s*(?:(\d*\.?\d+(?:[eE][-+]?\d+)?)\s+)?(\S+)\s*$')   # '[coefficient ]species'
FORMAT = 1                # the format of the file, its first line
PER_LINE = 10             # the gas species of a `species` line
# The oxidisers of burning aluminium, each weight times its mole fraction: Beckstead, Combust. Explos. Shock Waves
# 41(5):533 (2005)
AL_OXIDISERS = {'O2': 1.0, 'H2O': 0.6, 'CO2': 0.22}
ORDER = {'combustion': 0, 'carry': 1, 'release': 2}   # a molar mass a reaction fixes is known to the kinds after it


def _phase_prefix(ini, section):
    name = get(ini, section, 'name', str)
    return name + '-' if name else ''


def _phase_word(prefix):
    """The name of a phase in the file, '-' when it has none (prefix: its output prefix, '-' for none)."""
    return prefix[:-1] or '-'


def _read_phase_file(path):
    with open(path) as f:
        lines = [l.split() for l in f if l.strip()]
    return lines[0], lines[1:]


def _given(token, null='0'):
    """The value of a token of a material line, None when it is absent or the "not given" one."""
    return None if token in (None, null) else token


def _add_yields(path, yields):
    """The line of each carrying material gains yield=, the kg of the carried material formed per kg of the material
    burnt, from its carry reaction: chemistry, which the deck does not repeat (written before carried=)."""
    if not yields:
        return
    with open(path) as f:
        lines = f.readlines()
    for n, l in enumerate(lines[1:], start=1):
        r = l.split()
        if r and r[0] in yields:
            k = next(i for i, t in enumerate(r) if t.startswith('carried='))
            lines[n] = ' '.join(r[:k] + [f"yield={yields[r[0]]:.17g}"] + r[k:]) + '\n'
    with open(path, 'w') as f:
        f.writelines(lines)


def _phase_materials(ini, phase):
    """The materials of a dispersed phase, from its phase file of this run: name -> (populations, molar mass or None,
    h298 [J/kg] or None, composition or None), and the phase's prefix."""
    sec = phase.section
    name, _, _, thermo = CP_read_models(ini, sec)
    database = (thermo or 'NASA9') in THERMO_FILES and (CP_read_material(ini, sec)[2] is None or thermo is not None)
    thermo = thermo or 'NASA9'
    db = {}
    if thermo in THERMO_FILES:
        db = {s.name: s for s in ct.Species.list_from_file(require_burcat() if thermo == 'Burcat' else THERMO_FILES[thermo])}
    _, rows = _read_phase_file(config.OUTPATH + name + 'phase.txt')
    h0 = CP_read_enthalpy_datum(ini, sec, len(rows))
    out = {}
    for i, r in enumerate(rows):
        m = r[0]
        if database and m in db:
            out[m] = (int(r[1]), db[m].molecular_weight, h_table(db[m], T_REF), composition(db[m]))
        else:
            out[m] = (int(r[1]), None, None if h0 is None else float(h0[i]), None)
    return name, out


def _gen_fusion(ini, phase):
    """The materials of a dispersed phase, taken from the database, whose table crosses a melting point
    (melting_point): material -> its section, table range, melting point, the other phase, and whether [ICE-Physics]
    of the deck runs its solidification."""
    sec = phase.section
    name, T1, T2, thermo = CP_read_models(ini, sec)
    database = (thermo or 'NASA9') in THERMO_FILES and (CP_read_material(ini, sec)[2] is None or thermo is not None)
    thermo = thermo or 'NASA9'
    if not (database and thermo in THERMO_FILES):
        return {}
    thermo_file = require_burcat() if thermo == 'Burcat' else THERMO_FILES[thermo]
    db = {s.name: s for s in ct.Species.list_from_file(thermo_file)}
    _, rows = _read_phase_file(config.OUTPATH + name + 'phase.txt')
    out = {}
    for i, r in enumerate(rows):
        if r[0] not in db:
            continue
        mp = melting_point(r[0], db)
        if mp is None or not T1 < mp['Tm'] < T2:
            continue
        mp.update(section=sec, T1=T1, T2=T2, file=thermo_file,
                  word=CP_ice_solidification(ini, name.rstrip('-'), i, len(rows)))
        out[r[0]] = mp
    return out


def _require_fusion(gen, fuel, fusion):
    """A generated mass whose table crosses its substance's melting point gives the gas the heat of fusion only through
    ICE's solidification model (the liquid's table and h-fus): the liquid, with solidification = on. GPB stops when
    [ICE-Physics] of the deck leaves it off, and warns when the deck does not configure ICE."""
    f = fusion.get(gen)
    if f is None:
        return
    sec, Tm = f['section'], f['Tm']
    where = (f"[ERROR] [{sec}] material {gen}, the generated mass of {fuel}: its table, {f['T1']}-{f['T2']} K, "
             f"crosses {Tm:g} K")
    if not f['liquid']:
        raise SystemExit(f"{where}, where {gen} of {f['file']} ends and {f['other']} begins; above it the table is "
                         f"{gen}'s extended, without the heat of fusion. Name the generated mass by {f['other']} with "
                         f"solidification = on in [ICE-Physics], or set Tmax = {Tm:g} or lower in [{sec}]")
    if f['word'] != 'on':
        text = (f"{where}, the end of {f['other']} of {f['file']}; below it the table is the liquid's, without "
                f"the heat of fusion. Set solidification = on for {gen} in [ICE-Physics]")
        if f['word'] is not None:
            raise SystemExit(text)
        print(' [WARNING]' + text[7:] + ": this file does not configure ICE for the phase, so GPB cannot check it")
        return
    print(f" -- {gen}: the generated mass of {fuel} freezes below {Tm:g} K (solidification = on)")


def _resolve_vapour(material, pair, db, from_db):
    """The vapour of a material: the one of its psat pair, else, for a material taken from the database, its species
    without the condensed suffix when the two have the same elements, else None."""
    if pair is not None:
        return pair[1]
    m = CONDENSED_SUFFIX.search(material)
    if m is None or not from_db:
        return None
    vap = material[:m.start()]
    if vap in db and composition(db[vap]) == composition(db[material]):
        return vap
    return None


def _gas_h_ref(path):
    """Enthalpy [J/kg] at 298.15 K of every species of the gas phase's thermo table (rows at integer kelvin)."""
    out, name, rows = {}, None, {}
    with open(path) as f:
        for line in f:
            if line.startswith('ZONE'):
                name, rows = line.split('"')[1], {}
            elif name and line[:1].isdigit():
                t = line.split()
                if float(t[0]) in (298.0, 299.0):
                    rows[float(t[0])] = float(t[2])
                if len(rows) == 2:
                    out[name] = rows[298.0] + (rows[299.0] - rows[298.0]) * (T_REF - 298.0)
                    name = None
    return out


def _parse_side(side, eq, where):
    terms = {}
    for t in side.split(' + '):
        m = TERM.match(t)
        if not m:
            raise SystemExit(f"{where}: reaction '{eq}': cannot parse the term '{t.strip()}'")
        terms[m.group(2)] = terms.get(m.group(2), 0.0) + (float(m.group(1)) if m.group(1) else 1.0)
    return terms


def _parse_oxidisers(given, eq, where):
    """The oxidisers of a reaction, gas species -> weight, None when the file gives none."""
    if given is None:
        return None
    if not isinstance(given, dict) or not given:
        raise SystemExit(f"{where}: '{eq}': oxidisers is a list of 'species: weight', as oxidisers: {{O2: 1.0}}")
    out = {}
    for s, w in given.items():
        if not isinstance(s, str):
            raise SystemExit(f"{where}: '{eq}': oxidisers: YAML reads a species as {s!r}: write its name in quotes")
        if isinstance(w, bool) or not isinstance(w, (int, float)) or not 0.0 < w < float('inf'):
            raise SystemExit(f"{where}: '{eq}': the oxidiser {s} has the weight {w}: give a positive number")
        out[s] = float(w)
    return out


def _oxidisers(given, fuel_comp, gas_W, where, gas_list, gas_section):
    """The oxidisers of the burning rate, [(gas species, weight)]: the reaction file's, else for aluminium those of
    AL_OXIDISERS that the gas has."""
    if given is None:
        return [(s, w) for s, w in AL_OXIDISERS.items() if s in gas_W] if fuel_comp == {'Al': 1.0} else []
    for s in given:
        if s not in gas_W:
            raise SystemExit(f"{where}: the oxidiser {s} is not in the gas phase ({gas_list}): "
                             f"add it to [{gas_section}] species")
    return list(given.items())


def load_particle_mechanism(stem, section):
    where = f"[ERROR] [{section}] particle-mechanism = {stem}"
    places = ((os.getcwd(), './'), (PARTICLE_MECH_DIR, 'database/particle-combustion/'))
    found = [(os.path.join(d, stem + '.yaml'), label + stem + '.yaml') for d, label in places
             if os.path.isfile(os.path.join(d, stem + '.yaml'))]
    if not found:
        avail = sorted(f[:-5] for f in os.listdir(PARTICLE_MECH_DIR) if f.endswith('.yaml')) \
            if os.path.isdir(PARTICLE_MECH_DIR) else []
        raise SystemExit(f"{where}: no {stem}.yaml in the case directory or in {PARTICLE_MECH_DIR}. "
                         f"Available: {' '.join(avail) or '(none)'}")
    if len(found) > 1:
        raise SystemExit(f"{where}: two files of that name, {found[0][1]} and {found[1][1]}: rename one")
    path, label = found[0]
    with open(path) as f:
        data = yaml.safe_load(f) or {}
    reactions = []
    for r in data.get('reactions', []):
        eq = r['equation']
        if '<=>' in eq or '=>' not in eq:
            raise SystemExit(f"{where}: '{eq}': a particle reaction is irreversible, write '=>'")
        lhs, rhs = eq.split('=>')
        reactions.append((eq, _parse_side(lhs, eq, where), _parse_side(rhs, eq, where),
                          _parse_oxidisers(r.get('oxidisers'), eq, where)))
    if not reactions:
        raise SystemExit(f"{where}: {label} holds no reaction")
    return data.get('name', stem), label, reactions


def _check_balance(eq, lhs, rhs, comp, where):
    bal = {}
    for side, sign in ((lhs, -1.0), (rhs, 1.0)):
        for s, nu in side.items():
            for el, n in comp[s].items():
                bal[el] = bal.get(el, 0.0) + sign * nu * n
    bad = {e: v for e, v in bal.items() if abs(v) > 1e-9}
    if bad:
        raise SystemExit(f"{where}: '{eq}' is not element-balanced (products - reactants: {bad})")


def _check_same_species(s, W_db, W_gas, thermo_file, where):
    if abs(W_db - W_gas) > 1e-3 * W_gas:
        raise SystemExit(f"{where}: species {s} weighs {W_db:.6g} in {thermo_file} but {W_gas:.6g} in the gas "
                         "phase file: the two names are not the same species")


def write_coupling_files(ini, phase_definitions):
    gas = [p for p in phase_definitions if any(w in p.phase_type.lower() for w in ('ideal', 'heavy'))]
    dispersed = [p for p in phase_definitions if 'dispersed' in p.phase_type.lower()]
    if not dispersed:
        return
    if len(gas) != 1:
        for p in dispersed:
            if CP_read_particle_mechanism(ini, p.section):
                raise SystemExit(f"[ERROR] [{p.section}] particle-mechanism needs exactly one ideal-gas [GPB-Phase*] "
                                 f"in the deck ({len(gas)} found)")
        return                                    # no gas, or several: no map can be written, none is asked for
    gprefix = _phase_prefix(ini, gas[0].section)
    _, grows = _read_phase_file(config.OUTPATH + gprefix + 'phase.txt')
    gas_W = {r[0]: float(r[1]) for r in grows}
    # the generated masses: the materials with a population of the phase of ICE, or of those that may be it. One that
    # several of these hold stops GPB only when a reaction makes it.
    ice, igloo = CP_solver_phase(ini, 'ICE-Parameters'), CP_solver_phase(ini, 'IGLOO-Parameters')
    gens, fusion, homes = {}, {}, {}
    if any(CP_read_particle_mechanism(ini, p.section) for p in dispersed):
        for p in dispersed:
            prefix = _phase_prefix(ini, p.section)
            if (prefix != ice + '-') if ice else (igloo and prefix == igloo + '-'):
                continue
            melts = _gen_fusion(ini, p)
            sprefix, mats = _phase_materials(ini, p)
            for m, (groups, Wm, hm, cm) in mats.items():
                if groups < 1:
                    continue
                homes.setdefault(m, []).append(sprefix or '-')
                gens[m] = (sprefix or '-', Wm, hm, cm)
                fusion[m] = melts.get(m)
    for p in dispersed:
        _write_one(ini, p, gas[0].section, gprefix, gas_W, gens, fusion, homes, ice)


def _write_one(ini, phase, gas_section, gprefix, gas_W, gens, fusion, homes, ice):
    sec = phase.section
    name, _, _, thermo = CP_read_models(ini, sec)
    # as the builder: the materials are the database's when no cp is given, or when thermo is given beside cp
    database = (thermo or 'NASA9') in THERMO_FILES and (CP_read_material(ini, sec)[2] is None or thermo is not None)
    thermo = thermo or 'NASA9'
    db, thermo_file = {}, 'no species database'
    if thermo in THERMO_FILES:
        thermo_file = require_burcat() if thermo == 'Burcat' else THERMO_FILES[thermo]
        db = {s.name: s for s in ct.Species.list_from_file(thermo_file)}
    header, rows = _read_phase_file(config.OUTPATH + name + 'phase.txt')
    materials = [r[0] for r in rows]
    tokens = [dict(t.split('=', 1) for t in r[2:]) for r in rows]
    pairs = CP_read_psat_pairs(ini, sec, materials) or [None] * len(materials)
    h0 = CP_read_enthalpy_datum(ini, sec, len(materials))
    gas_list = ' '.join(gas_W)
    # m -> [(process, h298 or None, [(gas species, kg/kg)], [(oxidiser, weight)], condensed product or None, comment)]
    # the product: (material, kg/kg, its h298, the phase it is born in or None when the drop carries it)
    records = {m: [] for m in materials}

    def from_db(m):
        return database and m in db

    def h298(i):
        """The material's formation-inclusive enthalpy at 298.15 K [J/kg], None when the deck does not give one."""
        m = materials[i]
        if from_db(m):
            return h_table(db[m], T_REF)
        return None if h0 is None else float(h0[i])

    # --- evaporation: the material's own vapour ---------------------------------------------------------------
    for i, m in enumerate(materials):
        where = f"[ERROR] [{sec}] material {m}"
        vap = _resolve_vapour(m, pairs[i], db, from_db(m))
        if vap is None:
            continue
        if vap not in gas_W:
            msg = (f"{where}: its vapour {vap} is not a species of the gas phase ({gas_list}): "
                   f"add it to [{gas_section}] species")
            if pairs[i] is not None:               # a vapour the deck names: say why no record is written
                print(' [WARNING]' + msg[7:] + ' (no evaporation reaction written)')
            continue
        _check_same_species(vap, db[vap].molecular_weight, gas_W[vap], thermo_file, where)
        records[m].append(('evaporation', None, [(vap, 1.0)], [], None, f'{m} -> {vap}'))

    # --- the reactions of the particle mechanism ----------------------------------------------------------------
    stem = CP_read_particle_mechanism(ini, sec)
    mech_label = 'none'
    done = set()                                     # (material, kind) a reaction already gave
    carried_of = {m: t['carried'] for m, t in zip(materials, tokens) if 'carried' in t}
    yields = {}                                      # material -> kg of the material it carries formed per kg burnt
    gen_of = {}                                    # material -> the generated mass its combustion makes
    if stem:
        mname, mpath, reactions = load_particle_mechanism(stem, sec)
        mech_label = f"{mname} ({mpath})"
        # what is known of each species: molar mass [kg/kmol], elements, enthalpy at 298.15 K [J/kg]
        W = {s: (db[s].molecular_weight if s in db else w) for s, w in gas_W.items()}
        comp = {s: composition(db[s]) for s in gas_W if s in db}
        gas_h = None
        for m in materials:
            if from_db(m):
                W[m], comp[m] = db[m].molecular_weight, composition(db[m])
        for s, (_, Ws, _, cs) in gens.items():
            if s not in W and Ws is not None:
                W[s] = Ws
            if s not in comp and cs is not None:
                comp[s] = cs
        work = []
        for eq, lhs, rhs, oxid in reactions:
            where = f"[ERROR] [{sec}] particle-mechanism {mname}, '{eq}'"
            cond = [s for s in lhs if s in materials or CONDENSED_SUFFIX.search(s)]
            if len(cond) != 1:
                raise SystemExit(f"{where}: needs exactly one condensed reactant, found {' '.join(cond) or 'none'}")
            fuel = cond[0]
            if fuel not in materials:
                raise SystemExit(f"{where}: the condensed reactant {fuel} is not a material of this phase "
                                 f"({' '.join(materials)})")
            made = [s for s in rhs if s in materials or s in gens or CONDENSED_SUFFIX.search(s)]
            if len(made) > 1:
                raise SystemExit(f"{where}: {len(made)} condensed products ({' '.join(made)}): a reaction gives gas "
                                 "species, and at most one condensed product: the material the drop carries, or a generated "
                                 "mass")
            if made and len(homes.get(made[0], [])) > 1:
                raise SystemExit(f"{where}: {made[0]} has a population in several phases ({' '.join(homes[made[0]])}) "
                                 "and the generated mass is born in one, the phase of ICE: name it with phase in "
                                 "[ICE-Parameters]")
            kinds = []
            if made:
                if carried_of.get(fuel) == made[0]:
                    kinds.append('carry')
                    if made[0] in gens:            # what the drop does not carry leaves it as generated mass
                        kinds.append('combustion')
                elif made[0] in gens:
                    kinds.append('release' if fuel in carried_of.values() else 'combustion')
                else:
                    raise SystemExit(f"{where}: condensed product {made[0]}: neither the material {fuel} "
                                     f"carries (carried by {fuel}: {carried_of.get(fuel, 'none')}) nor a generated "
                                     "mass, a material with a population of the phase of ICE "
                                     f"({f'[ICE-Parameters] phase = {ice}' if ice else 'no [ICE-Parameters] phase'}): "
                                     f"no ICE family to receive the generated mass. Declare {made[0]} in the phase "
                                     "of ICE")
            else:
                kinds.append('release' if fuel in carried_of.values() else 'combustion')
            for kind in kinds:
                if (fuel, kind) in done:
                    raise SystemExit(f"{where}: a second reaction consumes {fuel}" +
                                     ("" if kind == 'combustion' else f" ({kind})"))
                done.add((fuel, kind))
                work.append((ORDER[kind], kind, fuel, made[0] if made else None, eq, lhs, rhs, oxid, where))
            if oxid and 'combustion' not in kinds and 'carry' not in kinds:
                raise SystemExit(f"{where}: oxidisers set the rate at which a material burns, and this is the "
                                 f"{' and '.join(kinds)} reaction of {fuel}: give them with its combustion reaction")
        for _, kind, fuel, prod, eq, lhs, rhs, oxid, where in sorted(work, key=lambda t: t[0]):
            net = {s: -nu for s, nu in lhs.items() if s != fuel}
            for s, nu in rhs.items():
                if s != prod:
                    net[s] = net.get(s, 0.0) + nu
            for s in net:
                if s not in gas_W:
                    raise SystemExit(f"{where}: gas species {s} is not in the gas phase ({gas_list}): "
                                     f"add it to [{gas_section}] species")
                if s in db:
                    _check_same_species(s, db[s].molecular_weight, gas_W[s], thermo_file, where)
            # the molar mass of a constant-property material is the one the reaction's mass balance gives it
            everyone = list(lhs) + list(rhs)
            unknown = [s for s in everyone if s not in W]
            if len(unknown) > 1:
                raise SystemExit(f"{where}: {' and '.join(unknown)} are constant-property materials: the reaction "
                                 "cannot give two molar masses. Name one by its species of the thermo database, or "
                                 f"give the reaction that consumes {fuel} into gas species first")
            if unknown:
                u = unknown[0]
                known = sum(nu * W[s] for s, nu in rhs.items() if s != u) - sum(nu * W[s] for s, nu in lhs.items() if s != u)
                W[u] = known / lhs[u] if u in lhs else -known / rhs[u]
                if not W[u] > 0.0:
                    raise SystemExit(f"{where}: the mass balance gives {u} the molar mass {W[u]:.6g}: the reaction "
                                     "cannot conserve mass")
                print(f" -- {u} has no composition: '{eq}' is balanced in mass only, with {W[u]:.6f} kg/kmol for {u}")
            elif all(s in comp for s in everyone):
                _check_balance(eq, lhs, rhs, comp, where)
            else:
                bare = ' '.join(s for s in everyone if s not in comp)
                print(f" -- {bare}: no composition, the element balance of '{eq}' is not checked (its mass is)")
            nf, Wf = lhs[fuel], W[fuel]
            terms = [(s, nu * W[s] / (nf * Wf)) for s, nu in net.items() if nu != 0.0]
            nu_prod = rhs[prod] * W[prod] / (nf * Wf) if prod else 0.0
            total = sum(t[1] for t in terms) + nu_prod
            if abs(total - 1.0) > 1e-8:
                raise SystemExit(f"{where}: mass coefficients sum to {total:.12g}, not 1")
            gen = prod is not None and kind != 'carry'    # the product is born in an ICE family
            hf = h298(materials.index(fuel))
            if gen and (prod not in materials or gens[prod][2] is not None):
                hp = gens[prod][2]
            else:
                hp = h298(materials.index(prod)) if prod else 0.0
            for s, h in ((fuel, hf), (prod, hp)):
                if h is None:
                    raise SystemExit(f"{where}: {s} is a constant-property material without h0: a reaction needs its "
                                     "enthalpy at 298.15 K on the formation scale of the gas (h0, one value per "
                                     "material); the heat of reaction is the difference of these enthalpies")
            if any(s not in db for s, _ in terms) and gas_h is None:
                gas_h = _gas_h_ref(config.OUTPATH + gprefix + 'thermo.dat')
            Qr = hf - nu_prod * hp - sum(nm * (h_table(db[s], T_REF) if s in db else gas_h[s]) for s, nm in terms)
            print(f" -- {fuel}: '{eq}', heat of reaction {Qr/1e6:.4f} MJ/kg at {T_REF} K")
            product = (prod, nu_prod, hp, gens[prod][0] if gen else None) if prod else None
            if gen:
                _require_fusion(prod, fuel, fusion)
                gen_of[fuel] = prod
                print(f" -- {prod}: the generated mass of {fuel}, born in the phase {gens[prod][0].rstrip('-') or '-'}"
                      + ("" if ice else ", which ICE must solve (no [ICE-Parameters] phase here)"))
            # the oxidisers go with the combustion reaction; a drop that keeps all it forms has only its carry reaction
            burns_here = kind == 'combustion' or (kind == 'carry' and carried_of.get(fuel) not in gens)
            ox = _oxidisers(oxid, comp.get(fuel), gas_W, where, gas_list, gas_section) if burns_here else []
            records[fuel].append((kind, hf, terms, ox, product, eq))
            if kind == 'carry':
                yields[fuel] = nu_prod
        # a carried material that is also a generated mass and that no reaction consumes: the carried mass, handed to
        # the gas, is born as generated mass whole
        for fuel, prod in carried_of.items():
            if prod in gens and (prod, 'release') not in done and prod in materials:
                hp = h298(materials.index(prod))
                hs = gens[prod][2] if gens[prod][2] is not None else hp
                if hp is None:
                    raise SystemExit(f"[ERROR] [{sec}] material {prod}: a constant-property carried material without h0")
                records[prod].append(('release', hp, [], [], (prod, 1.0, hs, gens[prod][0]),
                                      f'{prod} -> generated mass {prod} (the carried mass born as generated mass)'))
                done.add((prod, 'release'))

    # --- what the models of the solver may need: they are chosen in its input, so GPB can only warn --------------
    for i, m in enumerate(materials):
        tok = tokens[i]
        # a single value stands for every material: it says that a material burns only where none has a reaction
        burning = [k for k in ('T-burn', 'K-burn') if _given(tok.get(k))
                   and (CP_is_list(ini, sec, k) or not any(kind == 'combustion' for _, kind in done))]
        if burning and (m, 'combustion') not in done and (m, 'carry') not in done:
            print(f" [WARNING] [{sec}] material {m}: {burning[0]} = {tok[burning[0]]} and no reaction consumes it: "
                  "no combustion reaction is written, and hydra-MI2 stops if the material burns. Give "
                  f"particle-mechanism = <stem>, the file of the reaction '{m} [+ gas species] => gas species'. Every "
                  f"gas species of it must be a species of the gas phase ({gas_list})")
        burns_by = [r for r in records.get(m, []) if r[0] in ('combustion', 'carry')]
        if _given(tok.get('K-burn')) and len(gas_W) > 1 and burns_by and not any(r[3] for r in burns_by):
            print(f" [WARNING] [{sec}] material {m}: K-burn = {tok['K-burn']} and its reaction names no oxidiser: "
                  "Beckstead burns at K-burn X, X the oxidiser of the gas around the drops, and hydra stops when the "
                  "gas has several species and the reaction no oxidiser. Give the reaction "
                  "oxidisers: {<species>: <weight>}")
        if m in gen_of and not _given(tok.get('d-gen')):
            print(f" [WARNING] [{sec}] material {m}: its reaction makes the generated mass {gen_of[m]}, born in an "
                  f"ICE family, and [{sec}] gives no d-gen, the diameter of the generated drops: the input of the "
                  "solver must give it")
        if m in carried_of and (m, 'carry') not in done:
            raise SystemExit(f"[ERROR] [{sec}] material {m}: carried={carried_of[m]} and no reaction of "
                             f"particle-mechanism makes {carried_of[m]} from it: add '{m} [+ gas species] => "
                             f"{carried_of[m]} [+ gas species]'")
    unused = [m for m, t in zip(materials, tokens) if _given(t.get('d-gen')) and m not in gen_of]
    if unused and (not gen_of or CP_is_list(ini, sec, 'd-gen')):
        raise SystemExit(f"[ERROR] [{sec}] material {unused[0]}: d-gen is given and its reaction generates no mass "
                         "(no condensed product that is a material of the phase of ICE with a population)")

    _add_yields(config.OUTPATH + name + 'phase.txt', yields)
    path = config.OUTPATH + name + 'coupling.txt'
    species = list(gas_W)
    with open(path, 'w') as f:
        f.write("# ATLAS GPB: what the mass of a condensed material becomes, per kg of it, for hydra-MI2.\n")
        f.write("# Generated: edit the INI and run ATLAS GPB again.\n")
        f.write(f"# particle-mechanism: {mech_label}\n")
        f.write(f"format {FORMAT}\n")
        f.write(f"gas phase={_phase_word(gprefix)}\n")
        for k in range(0, len(species), PER_LINE):
            f.write(f"species {' '.join(species[k:k + PER_LINE])}\n")
        for m in materials:
            for proc, h, terms, ox, product, comment in records[m]:
                f.write(f"\n# {comment}\n")
                f.write(f"reaction {m} {proc}{'' if h is None else f' h298={h:.10e}'}\n")
                for s, nm in terms:
                    f.write(f"  gas {s} {nm:.10e}\n")
                for s, w in ox:
                    f.write(f"  oxidiser {s} {w:.10g}\n")
                if product:
                    prod, nm, hp, home = product
                    if home is None:
                        f.write(f"  carried {prod} {nm:.10e} h298={hp:.10e}\n")
                    else:
                        f.write(f"  generated {prod} {nm:.10e} h298={hp:.10e} phase={_phase_word(home)}\n")
    print(f" -- What each material becomes written to {name}coupling.txt")
    for m in materials:
        if not records[m]:
            print(f"    {m}: no reaction (inert)")
        for proc, _, terms, ox, product, _ in records[m]:
            text = [f"{s} {nm:+.5f}" for s, nm in terms]
            if product:
                prod, nm, _, home = product
                text.append(f"{prod} {nm:+.5f}, " + ('carried by the drop' if home is None
                                                     else f"born in the phase {_phase_word(home)}"))
            print(f"    {m} [{proc}]: " + '; '.join(text)
                  + (f" (oxidisers {', '.join(f'{w:g} {s}' for s, w in ox)})" if ox else ''))
