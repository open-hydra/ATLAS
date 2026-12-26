#!/bin/bash
# A 307 record names a block of the other phase, as a 103 does: MDB must refuse to split the solid phase
# alone (flat [MDB-Parameters], no [MDB-Phase*]) instead of writing the donors unremapped. Run in this
# directory with the ATLAS root as argument; prints PASS/FAIL, exits != 0 on a failure.
A=$1
rm -rf _run-nodonor && mkdir _run-nodonor || exit 1
cp -L gas-phase.txt plate-phase.txt mesh.tec plate-mesh.tec _run-nodonor/ || exit 1
cd _run-nodonor || exit 1
sed -n '1,/^\[MDB-Parameters\]/p' ../input.ini | sed '$d' > input.ini
cat >> input.ini <<'INI'
[MDB-Parameters]
ranks       = 2
grid        = plate-mesh.tec
grid-out    = fromATLAStoSolver/plate-mesh-split.tec
prefix      = plate-
map-file    = fromATLAStoSolver/plate-decomposition.map
bc-path     = fromATLAStoSolver
bc-out-path = fromATLAStoSolver/INPUT-split
INI
"$A/ATLAS.sh" BCB > bcb.log 2>&1 || { echo "FAIL  BCB on the deck"; exit 1; }
"$A/ATLAS.sh" MDB > mdb.log 2>&1
rc=$?
if [ $rc -ne 0 ] && grep -q 'type-307 (inter-phase) record found but no donor-phase' mdb.log; then
  echo "PASS  MDB refuses a 307 record without the donor phase (exit $rc)"
else
  echo "FAIL  MDB did not refuse the 307 records of a single-phase split (exit $rc)"; exit 1
fi
