"""The constants a database gives for a condensed material: its melting data, and the boiling point of its vapour pair.
They go on the material's line of <name>phase.txt unless the section gives its own (ini/condensed.py)."""
import re
import numpy as np
import cantera as ct

CONDENSED_SUFFIX = re.compile(r'\([^()]+\)$')    # (L), (cr), (gr), (a), (II), ...: how the databases mark a condensed species


def composition(sp):
    return {e: n for e, n in sp.composition.items() if n != 0}


def h_table(sp, T):
    """Formation-inclusive enthalpy [J/kg] as the condensed table of GPB gives it (properties.py): the fit inside its
    range, constant cp beyond its ends."""
    Te = min(max(T, sp.thermo.min_temp), sp.thermo.max_temp)
    return (sp.thermo.h(Te) + sp.thermo.cp(Te) * (T - Te)) / sp.molecular_weight


def _g_over_RT(sp, T):
    Te = min(max(T, sp.thermo.min_temp), sp.thermo.max_temp)
    s = sp.thermo.s(Te) + sp.thermo.cp(Te) * np.log(T / Te)
    return (h_table(sp, T) * sp.molecular_weight - T * s) / (ct.gas_constant * T)


def melting_point(m, db):
    """Where the substance of the database material m changes phase, or None. A database holds the phases of a
    substance as condensed species of one composition, each fitted over its own range; GPB's table of m is m's fit,
    extended at constant cp beyond its ends (properties.py): it holds no latent heat. A liquid (L) melts where the
    highest of its solids ends (its own fit may reach lower: NASA9's AL2O3(L) is fitted from 100 K, its AL2O3(a) ends
    at 2327 K); another condensed species changes phase where its own fit ends, when a phase of its composition runs
    beyond that (the liquid, when there is one)."""
    sp = db[m]
    if not CONDENSED_SUFFIX.search(m):
        return None
    comp = composition(sp)
    others = [s for s in db.values() if s.name != m and CONDENSED_SUFFIX.search(s.name) and composition(s) == comp]
    if m.endswith('(L)'):
        solids = [s for s in others if not s.name.endswith('(L)')]
        if not solids:
            return None
        sol = max(solids, key=lambda s: s.thermo.max_temp)
        liq, Tm, other = sp, sol.thermo.max_temp, sol.name
    else:
        above = [s for s in others if s.thermo.max_temp > sp.thermo.max_temp]
        if not above:
            return None
        liqs = [s for s in above if s.name.endswith('(L)')]
        liq = liqs[0] if liqs else min(above, key=lambda s: s.thermo.min_temp)
        sol, Tm, other = sp, sp.thermo.max_temp, liq.name
    return {'Tm': Tm, 'liquid': m.endswith('(L)'), 'other': other,
            'hfus': h_table(liq, Tm) - h_table(sol, Tm), 'cps': sol.thermo.cp(Tm) / sol.molecular_weight,
            'equilibrium': abs(_g_over_RT(liq, Tm) - _g_over_RT(sol, Tm)) < 1.0e-2}


def database_constants(m, db):
    """T-melt, h-fus (h of the liquid - h of the solid, at T-melt) and cp-solid (at T-melt) of a liquid (L) of the
    database; {} for another species, and where the two fits do not meet: no heat absorbed on melting, or Gibbs
    energies that differ there."""
    mp = melting_point(m, db)
    if mp is None or not mp['liquid'] or not mp['equilibrium'] or not (mp['hfus'] > 0.0 and mp['cps'] > 0.0):
        return {}
    return {'T-melt': mp['Tm'], 'h-fus': mp['hfus'], 'cp-solid': mp['cps']}


def saturation(liq, vap, material):
    """ln p_sat(T) of a liquid/vapour pair (vapour_from_pair gives the formula), as (f, T_lo, T_hi) with
    f(T) = (ln p_sat, h_vap - h_liq [J/kmol], the temperature the fits are evaluated at), and the range they share."""
    from .properties import P_REF_DB
    R = ct.gas_constant   # [J/kmol/K]: sp.thermo.h is in J/kmol, sp.thermo.s and sp.thermo.cp in J/kmol/K
    T_lo = max(liq.thermo.min_temp, vap.thermo.min_temp)
    T_hi = min(liq.thermo.max_temp, vap.thermo.max_temp)
    if not T_lo < T_hi:
        raise SystemExit(f"[ERROR] material {material}, psat pair {liq.name}/{vap.name}: the two fits share no "
                         "temperature range")

    def ln_psat(T):
        Te = min(max(T, T_lo), T_hi)   # the fits are evaluated inside their common range only
        dh = vap.thermo.h(Te) - liq.thermo.h(Te)
        dg = dh - Te * (vap.thermo.s(Te) - liq.thermo.s(Te))
        return np.log(P_REF_DB) - dg / (R * Te) - dh / R * (1.0 / T - 1.0 / Te), dh, Te

    return ln_psat, T_lo, T_hi


def normal_boiling_point(ln_psat, lo, hi):
    """The temperature in [lo, hi] where p_sat is one atmosphere, or None."""
    ln_atm = np.log(ct.one_atm)
    if ln_psat(lo)[0] > ln_atm or ln_psat(hi)[0] < ln_atm:
        return None
    for _ in range(60):
        mid = 0.5 * (lo + hi)
        lo, hi = (mid, hi) if ln_psat(mid)[0] < ln_atm else (lo, mid)
    return 0.5 * (lo + hi)


def pair_constants(liq, vap, material, T1, T2):
    """boiling-temperature and boiling-pressure (one atmosphere) of the material's vapour pair, where the table
    [T1, T2] holds the boiling point: a solver compares it with the Psat column there. Else {}."""
    ln_psat, T_lo, T_hi = saturation(liq, vap, material)
    T = normal_boiling_point(ln_psat, min(T1, T_lo), max(T2, T_hi))
    if T is None or not T1 <= T <= T2 - 1:
        return {}
    return {'boiling-temperature': T, 'boiling-pressure': ct.one_atm}
