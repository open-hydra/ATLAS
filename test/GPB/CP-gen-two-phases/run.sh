#!/bin/bash
# CP-gen-two-phases: the phase a generated mass is born in (usage: run.sh <ATLAS.sh>).
# AL(L) of partL burns into AL2O3(L), which has a population in partE and in partF. Each run is input.ini and the lines
# given here.
atlas=$1
fail() { echo "[FAIL] $*"; exit 1; }
# gpb <lines> [sed program on input.ini]
gpb() {
  rm -rf _run && mkdir _run && cp al-h2o-gen.yaml _run/ && { sed "${2:-}" input.ini; printf '%b\n' "$1"; } > _run/input.ini
  (cd _run && "$atlas" GPB > gpb.log 2>&1)
}
said() { grep -q -F -- "$2" _run/gpb.log || { cat _run/gpb.log; fail "$1: no '$2' in the log"; }; }
refuses() {
  if gpb "$1"; then cat _run/gpb.log; fail "$1: GPB did not stop"; fi
  said "$1" "$2"
  [ -z "$(ls _run/fromATLAStoSolver 2>/dev/null)" ] || fail "$1: GPB wrote products"
}
# born <phase> <lines> [sed program]: the oxide that the combustion of AL(L) generates is born in the phase
born() {
  gpb "$2" "${3:-}" || { cat _run/gpb.log; fail "$2: GPB stopped"; }
  awk -v p="phase=$1" '$1 == "reaction" {r = $2 " " $3} r == "AL(L) combustion" && $1 == "generated" && $NF == p {n++}
    END {exit n != 1}' _run/fromATLAStoSolver/partL-coupling.txt ||
    { cat _run/fromATLAStoSolver/partL-coupling.txt; fail "$2: not born in $1"; }
}

# 1. the phase of ICE, whichever comes first
born partE '[ICE-Parameters]\nphase = partE'
born partF '[ICE-Parameters]\nphase = partF ; the phase of ICE'
# 2. without it, the phase of IGLOO is not the one; two are left here, one there
refuses '' 'AL2O3(L) has a population in several phases (partE- partF-)'
refuses '[IGLOO-Parameters]\nphase = partL' 'name it with phase in [ICE-Parameters]'
born partE '[IGLOO-Parameters]\nphase = partF'
said 'one phase left' 'born in the phase partE, which ICE must solve'
# 3. the phase of ICE does not hold it
refuses '[ICE-Parameters]\nphase = partL' 'a material with a population of the phase of ICE ([ICE-Parameters] phase = partL)'
# 4. no reaction makes it: the two phases may share the material
gpb '' '/^particle-mechanism/d; /^d-gen/d' || { cat _run/gpb.log; fail "no reaction: GPB stopped"; }
# 5. modeling, of an earlier GPB, is ignored with a warning: it neither chooses the phase nor goes on line 1
born partF 'modeling = lagrangian\n[ICE-Parameters]\nphase = partF'
said modeling '[WARNING] [GPB-Phase4] modeling is ignored'
[ "$(head -1 _run/fromATLAStoSolver/partF-phase.txt)" = condensed-dispersed ] || fail "line 1: $(head -1 _run/fromATLAStoSolver/partF-phase.txt)"
rm -rf _run
echo "[ok] CP-gen-two-phases"
