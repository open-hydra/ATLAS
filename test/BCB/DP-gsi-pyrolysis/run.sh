#!/bin/bash
# DP-gsi-pyrolysis: a dispersed phase injected by a pyrolysing fuel (gsi, BC 504) and the fuel's binder volume fraction.
# Usage, from this directory: bash run.sh <ATLAS source directory>. Every run directory _run-* is made afresh.
set -u
ATLAS=$1/ATLAS.sh
here=$(pwd)

fail() { echo "[FAIL] $*"; exit 1; }
# run <dir>: BCB in <dir>, its output in <dir>/bcb.log; returns the status of BCB
run() { (cd "$1" && rm -rf fromATLAStoSolver && "$ATLAS" BCB > bcb.log 2>&1 < /dev/null); }
# copy <dir>: a new run directory with copies of the deck (a symbolic link copied as its file)
copy() { rm -rf "$1" && mkdir "$1" && cp input.ini mesh.tec gas-phase.txt drop-phase.txt "$1"/ || fail "copy into $1"; }
# refused <dir> <line>: BCB stopped with status 1, printed <line> and wrote neither BC file
refused() {
  run "$1"
  local rc=$?
  echo "$1: $(grep -m 1 '^\[ERROR\]' "$1/bcb.log")"
  test $rc -eq 1 || fail "$1: status $rc, expected 1"
  grep -q -F "$2" "$1/bcb.log" || fail "$1: no line '$2'"
  test ! -e "$1/fromATLAStoSolver/gas-bc.txt" || fail "$1: gas-bc.txt was written"
  test ! -e "$1/fromATLAStoSolver/drop-bc.txt" || fail "$1: drop-bc.txt was written"
}

# The deck: the 504 records with the binder volume fraction, drop a 401 on the loaded fuel, no diagnostic
copy _run-deck
run _run-deck || fail "_run-deck: BCB status $?: $(tail -n 2 _run-deck/bcb.log)"
if grep -q -e '^\[WARNING\]' -e '^\[ERROR\]' _run-deck/bcb.log; then fail "_run-deck: $(grep -m 1 -e '^\[WARNING\]' -e '^\[ERROR\]' _run-deck/bcb.log)"; fi
python3 -B "$here/check_pyrolysis.py" _run-deck/fromATLAStoSolver/gas-bc.txt _run-deck/fromATLAStoSolver/drop-bc.txt \
  || fail "_run-deck: check_pyrolysis.py"

# A mass flux of drop (gp, BC 403) on the fuel: refused, as on a grain
copy _run-gp
sed -i 's/^drop-krho = 0.15$/drop-gp   = 10.0/' _run-gp/input.ini
refused _run-gp '[ERROR] key drop-gp of section [fuel-drop]: not honoured by BC 504 (gsi): a pyrolysing fuel injects the dispersed phase drop with drop-krho'

# krho of 1 or more: no gas would be left
copy _run-full
sed -i 's/^drop-krho = 0.15$/drop-krho = 1.0/' _run-full/input.ini
refused _run-full ', 1 or more (an infinite or negative flow)'

# A binder volume fraction outside (0, 1]
copy _run-binder-high
sed -i 's/^binder-volume-fraction = 0.94$/binder-volume-fraction = 1.2/' _run-binder-high/input.ini
refused _run-binder-high '[ERROR] key binder-volume-fraction of section [fuel-drop] (gsi, BC 504): 1.20000E+00 is not in (0, 1]'
copy _run-binder-zero
sed -i 's/^binder-volume-fraction = 0.94$/binder-volume-fraction = 0.0/' _run-binder-zero/input.ini
refused _run-binder-zero '[ERROR] key binder-volume-fraction of section [fuel-drop] (gsi, BC 504): 0.00000E+00 is not in (0, 1]'

# The binder volume fraction on another gsi variant ([fuel-gas] turned into surface reactions, 505)
copy _run-binder-505
sed -i '/^\[fuel-gas\]$/,$ s/^pyrolysis-model = HTPB$/surface-reactions = bradley/' _run-binder-505/input.ini
refused _run-binder-505 '[ERROR] key binder-volume-fraction of section [fuel-gas]: not honoured by BC 505 (gsi)'

echo "[PASS] DP-gsi-pyrolysis"
