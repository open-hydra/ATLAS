"""CP-constants-database: the melting constants of the liquids of the database, on their lines of the phase file.

usage: python3 -B check.py <phase file> <log of GPB>

The reference is evaluated here from the NASA 9-coefficient polynomials of database/thermo/nasa9.yaml, without Cantera
or GPB (it needs PyYAML, which GPB needs too): h(T) of the liquid less h(T) of the solid at the end of the solid's fit, and cp of the solid there. A liquid
whose fits give no heat of fusion (Mg(OH)2(L), -1928 J/kg) and a solid get 0. T-melt of the section wins, with a warning.
"""
import math
import os
import re
import sys

import yaml

RU = 8.31446261815324
WEIGHTS = {"H": 1.008, "O": 15.999, "AL": 26.9815385}
db = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "..", "database", "thermo", "nasa9.yaml"),
          encoding="utf-8").read()


def species(name):
    """(molar mass [kg/mol], [(Tlow, Thigh, the nine coefficients)]) of a record of nasa9.yaml."""
    record = re.search(r"(?ms)^- name: " + re.escape(name) + r"\n.*?(?=^- name:|\Z)", db).group(0)
    record = yaml.safe_load(record)[0]
    ranges = record["thermo"]["temperature-ranges"]
    weight = sum(WEIGHTS[e.upper()] * n for e, n in record["composition"].items())
    return weight / 1000.0, list(zip(ranges, ranges[1:], record["thermo"]["data"]))


def cp_h(name, T):
    """cp [J/(kg K)] and h [J/kg] at T."""
    W, fits = species(name)
    a = next(a for lo, hi, a in fits if lo <= T <= hi)
    cp = sum(a[i] * T ** (i - 2) for i in range(7))
    h = (-a[0] / T + a[1] * math.log(T) + sum(a[i] * T ** (i - 1) / (i - 1) for i in range(2, 7)) + a[7])
    return RU * cp / W, RU * h / W


def reference(liquid, solid):
    Tm = species(solid)[1][-1][1]
    cps, hs = cp_h(solid, Tm)
    return Tm, cp_h(liquid, Tm)[1] - hs, cps


lines = [l.split() for l in open(sys.argv[1]).read().splitlines()[1:]]
log = open(sys.argv[2]).read()
given = [dict(t.split("=", 1) for t in l[2:]) for l in lines]
assert [l[0] for l in lines] == ["AL2O3(L)", "H2O(L)", "Mg(OH)2(L)", "AL2O3(a)", "H2O(L)"], lines
KEYS = ("T-melt", "h-fus", "cp-solid")
for i, pair in ((0, ("AL2O3(L)", "AL2O3(a)")), (1, ("H2O(L)", "H2O(cr)"))):
    for key, ref in zip(KEYS, reference(*pair)):
        x = float(given[i][key])
        print("%s %s = %.8g, reference %.8g" % (lines[i][0], key, x, ref))
        assert abs(x - ref) <= 1.0e-4 * ref, (lines[i][0], key, x, ref)
for i in (2, 3):
    assert all(given[i][key] == "0" for key in KEYS), (lines[i][0], given[i])
assert given[4]["T-melt"] == "270" and given[4]["h-fus"] == given[1]["h-fus"], given[4]
assert "T-melt = 270 of the section replaces 273.15 of its database" in log, "no warning of the two values of T-melt"
print("[ok] CP-constants-database")
