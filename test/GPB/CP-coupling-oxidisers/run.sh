#!/bin/bash
# CP-coupling-oxidisers: the oxidisers of a burning material in the coupling file (usage: run.sh <ATLAS.sh>).
# Graphite burns with O2. Each run gives its reaction the lines given here.
atlas=$1
fail() { echo "[FAIL] $*"; exit 1; }
# gpb <lines of the reaction>
gpb() {
  rm -rf _run && mkdir _run && cp input.ini _run/ &&
    printf 'name: burn\ndescription: graphite and oxygen\nreference: none\nreactions:\n- equation: C(gr) + O2 => CO2\n%b' "$1" > _run/burn.yaml
  (cd _run && "$atlas" GPB > gpb.log 2>&1)
}
refuses() {
  if gpb "$1"; then cat _run/gpb.log; fail "$1: GPB did not stop"; fi
  grep -q -F -- "$2" _run/gpb.log || { cat _run/gpb.log; fail "$1: no '$2' in the log"; }
  [ -z "$(ls _run/fromATLAStoSolver 2>/dev/null)" ] || fail "$1: GPB wrote files"
}
# written <lines of the reaction> <the oxidiser lines of the file, one blank between words, ; between lines>
written() {
  gpb "$1" || { cat _run/gpb.log; fail "$1: GPB stopped"; }
  local got
  got=$(awk '$1 == "oxidiser" {printf "%s%s %s", s, $2, $3; s = ";"}' _run/fromATLAStoSolver/part-coupling.txt)
  [ "$got" = "$2" ] || { cat _run/fromATLAStoSolver/part-coupling.txt; fail "$1: oxidisers '$got', not '$2'"; }
}

written '' ''
written '  oxidisers: {O2: 1.0}\n' 'O2 1'
written '  oxidisers: {CO2: 0.25, O2: 1}\n' 'CO2 0.25;O2 1'
refuses '  oxidisers: {H2O: 0.6}\n' 'the oxidiser H2O is not in the gas phase'
refuses '  oxidisers: {O2: 0}\n' 'the oxidiser O2 has the weight 0: give a positive number'
refuses '  oxidisers: {O2: -1}\n' 'the oxidiser O2 has the weight -1: give a positive number'
refuses '  oxidisers: {O2: .nan}\n' 'the oxidiser O2 has the weight nan: give a positive number'
refuses '  oxidisers: {NO: 1}\n' 'YAML reads a species as False: write its name in quotes'
refuses '  oxidisers: O2\n' "oxidisers is a list of 'species: weight'"
refuses '  oxidisers: {}\n' "oxidisers is a list of 'species: weight'"
rm -rf _run
echo "[ok] CP-coupling-oxidisers"
