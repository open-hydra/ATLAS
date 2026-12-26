#!/bin/bash
# Refusals of the FUSS ablating wall (BC 306, 307). Each case is a copy of the 306 deck
# (../SP-ablating-306) or of the coupled deck (../SP-ablating-307) with one edit of input.ini; BCB must
# stop with status 1, print the expected [ERROR] line and write no bc file.
# usage: bash refusals.sh <path of ATLAS.sh>
ATLAS=$1
fail=0

# check <case> <expected message fragment>: run BCB in _run-<case> and judge it
check () {
  local d=_run-$1 msg=$2 out rc
  out=$(cd $d && $ATLAS BCB 2>&1 < /dev/null)
  rc=$?
  if [ $rc -eq 1 ] && grep -q -F -- "$msg" <<< "$out" && ! ls $d/fromATLAStoSolver/*bc.txt > /dev/null 2>&1; then
    echo "PASS $1: $(grep -F -- '[ERROR]' <<< "$out" | head -n 1)"
  else
    echo "FAIL $1 (exit $rc), expected: $msg"
    echo "$out" | tail -n 4
    fail=1
  fi
}

# deck <case> <306|307>: a fresh _run-<case> with the mesh and phase files of that deck
deck () {
  rm -rf _run-$1 && mkdir _run-$1
  if [ $2 = 306 ]; then
    cp ../SP-ablating-306/mesh.tec ../SP-ablating-306/phase.txt _run-$1/
  else
    cp ../SP-ablating-307/mesh.tec ../SP-ablating-307/gas-phase.txt ../SP-ablating-307/plate-phase.txt _run-$1/
  fi
}

# 306: a required key missing
deck 306-missing-key 306
sed '/^env-file/d' ../SP-ablating-306/input.ini > _run-306-missing-key/input.ini
check 306-missing-key '[ERROR] section [ablating-wall] (ablating wall, BC 306): missing key(s) env-file: the record is lambda, Tinf, bprime-file, env-file'

# 306: the keys of the record without ablating = true
deck 306-no-ablating 306
sed '/^ablating/d' ../SP-ablating-306/input.ini > _run-306-no-ablating/input.ini
check 306-no-ablating '[ERROR] section [ablating-wall]: key(s) lambda, Tinf, bprime-file, env-file not honoured without ablating = T'

# 306: a file name that the solver's list-directed read would cut at the slash
deck 306-not-bare 306
sed 's|^env-file    = env_atc21.dat|env-file    = INPUT/env_atc21.dat|' ../SP-ablating-306/input.ini > _run-306-not-bare/input.ini
check 306-not-bare 'is not a bare file name (no blank, comma, slash, semicolon, quote or asterisk'

# 306: Tinf outside its range
deck 306-Tinf 306
sed 's/^Tinf        = 300.0/Tinf        = 0.0/' ../SP-ablating-306/input.ini > _run-306-Tinf/input.ini
check 306-Tinf '[ERROR] key Tinf of section [ablating-wall]: value 0.0 outside the allowed range >0'

# 307 asked for on a one-block mesh: the connection matches no face
deck 307-unmatched 306
sed -e 's/^type        = wall/type        = connection/' -e '/^lambda/d' -e '/^env-file/d' ../SP-ablating-306/input.ini \
  > _run-307-unmatched/input.ini
check 307-unmatched '[ERROR] section [ablating-wall] (coupled ablating wall, BC 307): [BCB-Block1] face 2 cell (100,1,1) is not the FUSS side of a FUSS-MOSE interface: no face of another block matches it'

# 307 asked for on the gas side of the interface
deck 307-gas-side 307
sed 's/^face3 = connection/face3 = abl-if/' ../SP-ablating-307/input.ini > _run-307-gas-side/input.ini
check 307-gas-side '[ERROR] section [abl-if] (type = connection): ablating = T on a face of phase gas (IG), which is not a solid phase'

# 307 on a connection between two blocks of the same solid phase (101)
deck 307-own-phase 307
sed 's/^phase = gas/phase = plate/' ../SP-ablating-307/input.ini > _run-307-own-phase/input.ini
check 307-own-phase '[ERROR] section [abl-if] (coupled ablating wall, BC 307): [BCB-Block2] face 4 cell (1,8,1) is not the FUSS side of a FUSS-MOSE interface: it is connected to a block of its own phase (101)'

# 307 on a 103 interface whose other side is a second solid phase, not a gas
deck 307-partner-solid 307
rm _run-307-partner-solid/gas-phase.txt
printf 'solid-bulk\nmat 1\n' > _run-307-partner-solid/liner-phase.txt
sed 's/^phase = gas/phase = liner/' ../SP-ablating-307/input.ini > _run-307-partner-solid/input.ini
check 307-partner-solid 'is not the FUSS side of a FUSS-MOSE interface: its 103 partner [BCB-Block1] carries no gas phase (phases: liner (SP))'

# 307 on a chimera interface
deck 307-chimera 307
sed 's/^type        = connection/type        = chimera/' ../SP-ablating-307/input.ini > _run-307-chimera/input.ini
check 307-chimera '[ERROR] section [abl-if] (type = chimera): ablating = T, but the coupled ablating wall 307 needs a conforming interface'

# 307: a required key missing, and lambda, which a coupled face does not take
deck 307-missing-key 307
sed '/^bprime-file/d' ../SP-ablating-307/input.ini > _run-307-missing-key/input.ini
check 307-missing-key '[ERROR] section [abl-if] (coupled ablating wall, BC 307): missing key(s) bprime-file'
deck 307-lambda 307
sed 's/^Tinf        = 300.0/&\nlambda      = 0.5/' ../SP-ablating-307/input.ini > _run-307-lambda/input.ini
check 307-lambda '[ERROR] section [abl-if] (coupled ablating wall, BC 307): key(s) lambda not honoured, a coupled face runs at lambda = 0'

exit $fail
