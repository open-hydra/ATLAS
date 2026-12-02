#!/bin/bash
# CP-constants-refused: what GPB refuses, and warns of, in the constants of the materials (usage: run.sh <ATLAS.sh>).
# Each deck is input.ini (water, with its vapour columns, and alumina, which has 0 groups) and the lines given here.
atlas=$1
fail() { echo "[FAIL] $*"; exit 1; }
# gpb <lines>: GPB in _run on input.ini and these lines
gpb() {
  rm -rf _run && mkdir _run && { cat input.ini; printf '%b\n' "$1"; } > _run/input.ini
  (cd _run && "$atlas" GPB > gpb.log 2>&1)
}
said() { grep -q -F -- "$2" _run/gpb.log || { cat _run/gpb.log; fail "$1: no '$2' in the log"; }; }
refuses() {
  if gpb "$1"; then cat _run/gpb.log; fail "$1: GPB did not stop"; fi
  said "$1" "$2"
  [ -z "$(ls _run/fromATLAStoSolver 2>/dev/null)" ] || fail "$1: GPB wrote products"
}
accepts() { gpb "$1" || { cat _run/gpb.log; fail "$1: GPB stopped"; }; }
# the line of a material, between blanks
line() { awk -v m="$1" '$1 == m {print $0 " "}' _run/fromATLAStoSolver/part-phase.txt; }
# holds <material> <text> / lacks <material> <key>: on the line of the material
holds() { [[ "$(line "$1")" == *" $2"* ]] || fail "$1: no '$2' in: $(line "$1")"; }
lacks() { [[ "$(line "$1")" != *" $2="* ]] || fail "$1: $2 in: $(line "$1")"; }

# a key that chose a model
for key in evaporation liquid-conduction boiling combustion solidification; do
  refuses "$key = x" "$key: GPB writes constants only; the models are chosen in the input of the solver: for ICE, $key of [ICE-Physics]"
done
refuses 'interface = LK' 'for ICE, evaporation-interface of [ICE-Physics]'
refuses 'breakup = TAB'  'it is a model of IGLOO alone'
refuses 'carry = constant' 'it is a model of IGLOO alone'
# a constant that was removed: the gas around the drops gives it
refuses 'vapour-mass-fraction = 0' "vapour-mass-fraction was removed: the vapour in the gas around the drops is the gas's own"
refuses 'X-eff = 0.5'              'X-eff was removed: Beckstead takes the oxidiser of the gas around the drops'
# the values
refuses 'T-melt = warm 2327'   "T-melt = 'warm 2327': expected real number(s)"
refuses 'T-melt = -1 2327'     'T-melt = -1 2327: expected finite numbers >= 0'
refuses 'T-melt = nan 2327'    'expected finite numbers >= 0'
refuses 'T-melt = 1 2 3'       'T-melt: 3 value(s) for 2 material(s)'
refuses 'residue = maybe'      "residue = 'maybe maybe': expected on or off"
# a constant that a column of the table gives
refuses 'latent-heat = 2.4e6 0' 'latent-heat = 2400000 for material H2O(L): psat-vapour gives it the Lv column of the table; in a list, give 0'
accepts 'latent-heat = 2.4e6'
holds 'H2O(L)' 'latent-heat=0 '; holds 'AL2O3(L)' 'latent-heat=2400000 '
# the boiling point of the pair, unless the section gives its own
accepts ''
holds 'H2O(L)' 'boiling-temperature=373.56'; holds 'H2O(L)' 'boiling-pressure=101325 '
accepts 'boiling-pressure = 2.0e5 0'
holds 'H2O(L)' 'boiling-temperature=0 '; holds 'H2O(L)' 'boiling-pressure=200000 '
# what a drop carries
refuses 'share = 0.2'                          'it carries nothing (carried names no material)'
refuses 'carried = FOO none'                   'carried = FOO: not a material of this phase'
refuses 'carried = H2O(L) none'                'a carried material is never injected: give it 0 groups'
refuses 'carried = AL2O3(L)\nK-burn = 1e-6 1e-6' 'K-burn = 1e-06 for material AL2O3(L): it is a carried material'
refuses 'carried = AL2O3(L)\nB1 = 0 40'        'B1 = 40 for material AL2O3(L): it is a carried material'
accepts 'carried = AL2O3(L)\nshare = 0.2\nK-burn = 1e-6\nB1 = 40'
holds 'H2O(L)' 'K-burn=1e-06 '; holds 'H2O(L)' 'share=0.2 carried=AL2O3(L) B1=40'
holds 'AL2O3(L)' 'K-burn=0 '; holds 'AL2O3(L)' 'T-melt=2327 '; lacks 'AL2O3(L)' 'B1'; lacks 'AL2O3(L)' 'share'
# a constant of IGLOO in a phase of ICE, and any constant in a solid
sed 's/condensed-dispersed/solid/; /psat-vapour/d' input.ini > _solid.ini && mv input.ini _keep.ini && mv _solid.ini input.ini
if gpb 'T-melt = 2327'; then mv _keep.ini input.ini; fail "a solid phase: GPB did not stop"; fi
mv _keep.ini input.ini
said 'a solid phase' 'T-melt: a constant of a dispersed material; a solid phase has none'
# 0 where it could be a value
accepts 'q-comb = 0'
said 'q-comb = 0' "q-comb = 0: on the line of the phase file 0 is 'not given'"
rm -rf _run
echo "[ok] CP-constants-refused"
