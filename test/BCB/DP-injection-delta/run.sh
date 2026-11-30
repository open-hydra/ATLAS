#!/bin/bash
# DP-injection-delta: the acceleration length <phase>-delta and the records 411/413 (input.ini, populations/input.ini).
# Usage, from this directory: bash run.sh <ATLAS source directory>. Every run directory _run-* is made afresh.
set -u
ATLAS=$1/ATLAS.sh
CHECK_BC="python3 -B $1/scripts/check-bc.py --dispersed"
here=$(pwd)
CHECK="python3 -B $here/check_delta.py"

fail() { echo "[FAIL] $*"; exit 1; }
# run <dir>: BCB in <dir>, its output in <dir>/bcb.log; returns the status of BCB
run() { (cd "$1" && rm -rf fromATLAStoSolver && "$ATLAS" BCB > bcb.log 2>&1 < /dev/null); }
# copy <dir> <files...>: a new run directory with copies of the files (a symbolic link copied as its file)
copy() { local d=$1; shift; rm -rf "$d" && mkdir "$d" && cp "$@" "$d"/ || fail "copy into $d"; }
# done_ok <dir>: BCB ended with status 0 and printed no [WARNING] or [ERROR] line
done_ok() {
  run "$1" || fail "$1: BCB status $?: $(tail -n 2 "$1/bcb.log")"
  if grep -q -e '^\[WARNING\]' -e '^\[ERROR\]' "$1/bcb.log"; then fail "$1: $(grep -m 1 -e '^\[WARNING\]' -e '^\[ERROR\]' "$1/bcb.log")"; fi
}
# refused <dir> <line> <bc file>: BCB stopped with status 1, printed <line> and wrote no <bc file>
refused() {
  run "$1"
  local rc=$?
  echo "$1: $(grep -m 1 '^\[ERROR\]' "$1/bcb.log")"
  test $rc -eq 1 || fail "$1: status $rc, expected 1"
  grep -q -F "$2" "$1/bcb.log" || fail "$1: no line '$2'"
  test ! -e "$1/fromATLAStoSolver/$3" || fail "$1: $3 was written"
}
# warned <dir> <line>: BCB ended with status 0 and printed <line> once, as the only diagnostic
warned() {
  run "$1" || fail "$1: BCB status $?: $(tail -n 2 "$1/bcb.log")"
  test "$(grep -c -F "$2" "$1/bcb.log")" -eq 1 || fail "$1: '$2' printed $(grep -c -F "$2" "$1/bcb.log") times"
  test "$(grep -c -e '^\[WARNING\]' -e '^\[ERROR\]' "$1/bcb.log")" -eq 1 || fail "$1: other diagnostics"
  echo "$1: $2 ... (once)"
}
# lenient <dir>: strict-keys = false in its input.ini
lenient() { sed -i '1i [ATLAS-Parameters]\nstrict-keys = false\n' "$1/input.ini"; }
same() { cmp "$1" "$2" || fail "$1 and $2 differ"; echo "$1 = $2 (byte-identical)"; }

DECK="input.ini mesh.tec drop-phase.txt"

# 411 (block 3 face 1, 30 cells) and 413 (block 2 face 1, 20 cells), delta in metres in field 2
done_ok .
$CHECK records fromATLAStoSolver/drop-bc.txt 3 1 411 10 cm:2.3 10=0.0 || fail main
$CHECK records fromATLAStoSolver/drop-bc.txt 2 1 413 9 cm:0.5 1=345.0 || fail main
# the file reader of scripts/ (one property line under 411/413) reads the whole file
$CHECK_BC fromATLAStoSolver/drop-bc.txt > check-bc.log 2>&1 || fail "check-bc.py: $(tail -n 1 check-bc.log)"

# no delta: 401 and 403 with kV (1.0, the default); delta = 0 writes the same file; the delta file differs from it in
# the code and field 2 of those 50 records only
copy _run-none $DECK && sed -i '/^drop-delta = /d' _run-none/input.ini && done_ok _run-none
$CHECK records _run-none/fromATLAStoSolver/drop-bc.txt 3 1 401 10 1.0 || fail none
$CHECK records _run-none/fromATLAStoSolver/drop-bc.txt 2 1 403 9 1.0 || fail none
copy _run-zero $DECK && sed -i 's/^drop-delta = .*/drop-delta = 0.0/' _run-zero/input.ini && done_ok _run-zero
same _run-none/fromATLAStoSolver/drop-bc.txt _run-zero/fromATLAStoSolver/drop-bc.txt
$CHECK same _run-none/fromATLAStoSolver/drop-bc.txt fromATLAStoSolver/drop-bc.txt 50 || fail none-vs-delta

# kV given as well: delta overrides kV, refused under strict-keys, one WARNING otherwise (the file of the main run)
copy _run-kv $DECK && sed -i 's/^drop-krho = 0.25$/drop-krho = 0.25\ndrop-kV = 0.80/' _run-kv/input.ini
refused _run-kv '[ERROR] key drop-kV of section [injCH4]: delta overrides kV (BC 411 carries drop-delta in field 2' drop-bc.txt
copy _run-kv-lenient _run-kv/input.ini mesh.tec drop-phase.txt && lenient _run-kv-lenient
warned _run-kv-lenient '[WARNING] key drop-kV of section [injCH4]: delta overrides kV (BC 411 carries drop-delta'
same fromATLAStoSolver/drop-bc.txt _run-kv-lenient/fromATLAStoSolver/drop-bc.txt

# a 402 (gp and a speed) does not use delta, in silence: the file of the same deck without delta on [injOX]
copy _run-402 $DECK && sed -i 's/^drop-gp = 345.0$/drop-gp = 345.0\ndrop-Vp = 100.0/' _run-402/input.ini && done_ok _run-402
$CHECK records _run-402/fromATLAStoSolver/drop-bc.txt 2 1 402 9 100.0 || fail 402
copy _run-402-none _run-402/input.ini mesh.tec drop-phase.txt && sed -i '/^drop-delta = 0.5$/d' _run-402-none/input.ini
done_ok _run-402-none
same _run-402-none/fromATLAStoSolver/drop-bc.txt _run-402/fromATLAStoSolver/drop-bc.txt

# a negative or non-finite delta stops BCB whatever strict-keys
copy _run-neg $DECK && sed -i 's/^drop-delta = 2.3$/drop-delta = -1.0/' _run-neg/input.ini && lenient _run-neg
refused _run-neg '[ERROR] key drop-delta of section [injCH4]: value -1.0 outside the allowed range >=0' drop-bc.txt
copy _run-nan $DECK && sed -i 's/^drop-delta = 2.3$/drop-delta = nan/' _run-nan/input.ini && lenient _run-nan
refused _run-nan '[ERROR] key drop-delta of section [injCH4]: value nan is not a number' drop-bc.txt

# one value per (material, population): 413 with each pair's delta in its copy of the table
(cd populations && done_ok .) || exit 1
$CHECK records populations/fromATLAStoSolver/drop-bc.txt 1 1 413 9 cm:2.3,cm:0.7,cm:1.0 || fail populations
$CHECK_BC populations/fromATLAStoSolver/drop-bc.txt > check-bc.log 2>&1 || fail "check-bc.py: $(tail -n 1 check-bc.log)"
# delta 0 for one pair: refused under strict-keys; one WARNING otherwise and 403 with kV, the file without delta
POP="populations/input.ini populations/mesh.tec populations/drop-phase.txt"
copy _run-partial $POP && sed -i 's/^drop-delta = .*/drop-delta = 2.3 0 1.0/' _run-partial/input.ini
refused _run-partial '[ERROR] key drop-delta of section [injector]: not used, it is 0 for some populations of the phase drop (BC 403 with kV)' drop-bc.txt
copy _run-partial-lenient _run-partial/input.ini populations/mesh.tec populations/drop-phase.txt && lenient _run-partial-lenient
warned _run-partial-lenient '[WARNING] key drop-delta of section [injector]: not used, it is 0 for some populations'
copy _run-pop-none $POP && sed -i '/^drop-delta = /d' _run-pop-none/input.ini && done_ok _run-pop-none
$CHECK records _run-pop-none/fromATLAStoSolver/drop-bc.txt 1 1 403 9 1.0 || fail pop-none
same _run-pop-none/fromATLAStoSolver/drop-bc.txt _run-partial-lenient/fromATLAStoSolver/drop-bc.txt

# the mixture rule (DP-mixture-401's deck): partE 411 counts in krho_tot as a 401, partG 413 in G as a 403; a radius
# for every phase on both inlets and partG's temperature, so that the solvers read the records (that deck gives neither)
M=../DP-mixture-401
copy _run-mix $M/input.ini $M/mesh.tec $M/partE-phase.txt $M/partL-phase.txt $M/partG-phase.txt
sed -i -e 's/^partE-kV = 0.80$/partE-delta = 1.0\npartE-rp = 1.0e-5/' -e 's/^partL-kV = 0.80$/&\npartL-rp = 2.0e-5/' \
       -e 's/^partG-Vp = 50.0$/partG-delta = 0.5\npartG-Tp = 2300.0\npartG-rp = 3.0e-5/' \
       -e '/^\[injOX\]$/,/^type = inlet$/s/^type = inlet$/&\npartE-rp = 1.0e-5\npartL-rp = 2.0e-5\npartG-rp = 3.0e-5/' \
       _run-mix/input.ini
test "$(grep -c -e '^part[ELG]-rp = ' -e '^partG-Tp = ' _run-mix/input.ini)" -eq 7 || fail "_run-mix: deck edit"
done_ok _run-mix
$CHECK records _run-mix/fromATLAStoSolver/partE-bc.txt 3 1 411 10 cm:1.0 1~0.4 10=7.0 6=1.0e-5 || fail mix
$CHECK records _run-mix/fromATLAStoSolver/partL-bc.txt 3 1 401 10 0.80 1~0.6 10=7.0 6=2.0e-5 || fail mix
$CHECK records _run-mix/fromATLAStoSolver/partG-bc.txt 3 1 413 9 cm:0.5 1=7.0 5=2300.0 6=3.0e-5 || fail mix

# the grain (DP-gsi-grain-flow's deck): 411 is the grain's inlet record and counts in its gas flow as a 401: gas-bc.txt
# is the file without delta, drop-bc.txt and ash-bc.txt differ from theirs in the code and field 2 of the grain records
G=../DP-gsi-grain-flow
GDECK="$G/input.ini $G/mesh.tec $G/gas-phase.txt $G/drop-phase.txt $G/ash-phase.txt"
# (the deck's own WARNING, no eq-CEA-file, in both runs: the same diagnostics, status 0)
copy _run-grain-none $GDECK && { run _run-grain-none || fail "_run-grain-none: BCB status $?"; }
copy _run-grain $GDECK
sed -i -e 's/^drop-krho = 0.2$/drop-krho = 0.2\ndrop-delta = 2.3/' -e 's/^ash-krho  = 0.05 0.1 0.02$/&\nash-delta = 1.0/' _run-grain/input.ini
run _run-grain || fail "_run-grain: BCB status $?"
diff <(grep '^\[' _run-grain-none/bcb.log) <(grep '^\[' _run-grain/bcb.log) || fail "_run-grain: other diagnostics"
$CHECK records _run-grain/fromATLAStoSolver/drop-bc.txt 1 3 411 10 cm:2.3 || fail grain
$CHECK records _run-grain/fromATLAStoSolver/drop-bc.txt 1 4 411 10 cm:2.3 || fail grain
$CHECK records _run-grain/fromATLAStoSolver/ash-bc.txt 1 4 411 10 cm:1.0 || fail grain
same _run-grain-none/fromATLAStoSolver/gas-bc.txt _run-grain/fromATLAStoSolver/gas-bc.txt
$CHECK same _run-grain-none/fromATLAStoSolver/drop-bc.txt _run-grain/fromATLAStoSolver/drop-bc.txt 1 || fail grain
$CHECK same _run-grain-none/fromATLAStoSolver/ash-bc.txt _run-grain/fromATLAStoSolver/ash-bc.txt 1 || fail grain

echo "DP-injection-delta [PASS]"
