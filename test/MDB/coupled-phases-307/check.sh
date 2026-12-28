#!/bin/bash
# The checks of ctest coupled-phases-307 on fromATLAStoSolver/ (run after ATLAS.sh BCB MDB); one line per check, exit != 0 on a failure.
S=$1; F=fromATLAStoSolver; rc=0
run() { local name=$1; shift; if "$@" > /dev/null 2>&1; then echo "PASS  $name"; else echo "FAIL  $name"; rc=1; fi; }
run "check-bc gas"            python3 $S/check-bc.py $F/INPUT-split/gas-bc.txt
run "check-bc plate"          python3 $S/check-bc.py $F/INPUT-split/plate-bc.txt
run "reciprocal pairs"        python3 $S/check-coupling.py $F/INPUT-split/gas-bc.txt $F/INPUT-split/plate-bc.txt
run "gas decomposition"       diff $F/gas-decomposition.map ../coupled-phases/reference/gas-decomposition.map
run "plate decomposition"     diff $F/plate-decomposition.map ../coupled-phases/reference/plate-decomposition.map
run "gas file = coupled-phases-ks" diff $F/INPUT-split/gas-bc.txt ../coupled-phases-ks/reference/gas-bc.txt
run "11 values on each 307"   awk -v n307=24 -f ../../BCB/SP-ablating-307/tokens-307.awk $F/INPUT-split/plate-bc.txt
awk -f ../../BCB/SP-ablating-307/to-307.awk ../coupled-phases/reference/plate-bc.txt > $F/plate-bc-expected.txt
run "plate file = 103 split + tail" cmp $F/plate-bc-expected.txt $F/INPUT-split/plate-bc.txt
exit $rc
