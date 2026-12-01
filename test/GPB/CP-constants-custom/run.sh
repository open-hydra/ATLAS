#!/bin/bash
# CP-constants-custom: the constants of a material of custom.py (usage: run.sh <ATLAS.sh>).
# 1. they go on its line; the section wins, with a warning, and adds its own
# 2. a constant of the case (d-stop) and a value that is not a number >= 0 are refused in custom.py
atlas=$1
fail() { echo "[FAIL] $*"; exit 1; }
run() { (cd "$1" && rm -rf fromATLAStoSolver && "$atlas" GPB > gpb.log 2>&1); }
run . || { cat gpb.log; fail "GPB stopped"; }
line=$(sed -n 2p fromATLAStoSolver/drop-phase.txt)
for token in latent-heat=300000 vapour-molar-mass=142.3 boiling-temperature=470 lewis-number=2.5 T-melt=0; do
  [[ " $line " == *" $token "* ]] || fail "no $token in: $line"
done
grep -q -F 'material Oil: boiling-temperature = 470 of the section replaces 480 of its database' gpb.log || { cat gpb.log; fail "no warning of the two values"; }
# refuses <entry of constants> <text>
refuses() {
  rm -rf _run && mkdir _run && cp input.ini _run/ && sed "s/\"latent-heat\": 3.0e5/$1/" custom.py > _run/custom.py
  if run _run; then cat _run/gpb.log; fail "$1: GPB did not stop"; fi
  grep -q -F "$2" _run/gpb.log || { cat _run/gpb.log; fail "$1: no '$2' in the log"; }
}
refuses '"d-stop": 1.0e-6' "constants: 'd-stop' is not one of emissivity"
refuses '"latent-heat": -1.0' 'constants: latent-heat = -1.0 is not a finite number >= 0'
rm -rf _run
echo "[ok] CP-constants-custom"
