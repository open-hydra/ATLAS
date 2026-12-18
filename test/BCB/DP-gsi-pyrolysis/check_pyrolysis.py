#!/usr/bin/env python3
"""DP-gsi-pyrolysis: the 504 records of the gas and the records of drop on the pyrolysing fuel.

    check_pyrolysis.py <gas-bc.txt> <drop-bc.txt>

One block of 50 x 20 cells and one layer (IG-ablation's mesh). Face 3 (j = 1): [fuel-drop] for i 1-25, the fuel
loaded with drop (binder-volume-fraction 0.94, drop-krho 0.15), [fuel-gas] for i 26-50, the unloaded fuel
(binder-volume-fraction 1.0). Expected:
  gas-bc.txt   504 on all of face 3: pyrolysis model 1 (HTPB), qrad 1e4, eps 0, the three mass fractions 0.7, 0.3,
               1e-20, then the binder volume fraction, 0.94 for i 1-25 and 1 for i 26-50: seven fields. No field
               carries krho (the law of the fuel is the binder's: the gas flow is not shared as a grain's is).
  drop-bc.txt  401 on [fuel-drop]: krho 0.15 as 0.15/(1 - 0.15), the mixture rule with drop the only phase of the
               cell, kV 0.9, normal direction, kT 1.0, rp 1e-5 from drop-dp 2e-5, sigmap 0, Dirac, ds 0, G 0;
               300 on [fuel-gas] and on the faces 1, 2 and 4; 0 on the faces 5 and 6.
Field 1 of the 401 within 1e-15 relative (the division), every other value exactly.
"""
import sys

PAYLOAD_GAS = {504: 1}
PAYLOAD_DP = {401: 1, 402: 1, 403: 1}


def records(path, payload):
    """(i, j, k, f, code, payload lines) of every record of a one-block file."""
    out = []
    with open(path) as fh:
        lines = [ln for ln in fh.read().splitlines() if ln.strip()]
    n = 0
    while n < len(lines):
        b, i, j, k, f, code = (int(v) for v in lines[n].split())
        np = payload.get(code, 0)
        out.append((i, j, k, f, code, lines[n + 1:n + 1 + np]))
        n += 1 + np
    return out


def main(gas_path, dp_path):
    bad = 0
    gas, dp = records(gas_path, PAYLOAD_GAS), records(dp_path, PAYLOAD_DP)
    if [r[:4] for r in gas] != [r[:4] for r in dp]:
        print("[FAIL] the two files do not list the same cells in the same order")
        return 1
    count = {}
    for (i, j, k, f, cg, pg), (_, _, _, _, cd, pd) in zip(gas, dp):
        want_g = 504 if f == 3 else 0 if f in (5, 6) else 300
        want_d = (401 if i <= 25 else 300) if f == 3 else 0 if f in (5, 6) else 300
        if cg != want_g or cd != want_d:
            print(f"[FAIL] cell i={i} j={j} k={k} face {f}: gas {cg}, drop {cd}, expected {want_g}, {want_d}")
            bad += 1
            continue
        if cg == 504:
            t = [v.strip() for v in pg[0].split(",") if v.strip()]
            want = [1.0e4, 0.0, 0.7, 0.3, 1.0e-20, 0.94 if i <= 25 else 1.0]
            if t[0] != "1" or [float(v) for v in t[1:]] != want:
                print(f"[FAIL] 504 payload at i={i}: {t}, expected 1, {want}")
                bad += 1
        if cd == 401:
            t = pd[0].replace(",", " ").split()
            want = [0.15 / (1.0 - 0.15), 0.9, "normal", "normal", 1.0, 1.0e-5, 0.0, "Dirac", 0.0, 0.0]
            got = [v if v in ("normal", "Dirac") else float(v) for v in t]
            if len(got) != len(want) or abs(got[0] - want[0]) > 1e-15 * want[0] or got[1:] != want[1:]:
                print(f"[FAIL] 401 payload at i={i}: {t}")
                bad += 1
        count[(f, cg, cd)] = count.get((f, cg, cd), 0) + 1
    for key in sorted(count):
        print("face %d  gas %3d  drop %3d  : %4d cells" % (key + (count[key],)))
    if count.get((3, 504, 401), 0) != 25 or count.get((3, 504, 300), 0) != 25:
        print("[FAIL] face 3: not 25 cells of the loaded fuel and 25 of the unloaded one")
        bad += 1
    print("[PASS]" if bad == 0 else f"[FAIL] {bad} problem(s)")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1], sys.argv[2]))
