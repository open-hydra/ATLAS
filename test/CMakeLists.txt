# ---------------------------------------------------------------------------
#  CTest definitions for MOSE validation cases
# ---------------------------------------------------------------------------

# Common environment for all solver tests
set(_TEST_ENV
    "OMP_NUM_THREADS=1"
    "KMP_STACKSIZE=100M"
    "ATLASDIR=${CMAKE_SOURCE_DIR}"
    # test/numdiff.awk reads numbers with the awk's own conversion: a POSIX-mode awk (POSIXLY_CORRECT,
    # gawk --posix) takes the decimal point from the locale, and under it_IT "0.611E+000" reads as 0.
    "LC_ALL=C"
)

# ---- GPB : ceafile-reactive-OG -------------
add_test(
    NAME    ceafile-reactive-OG
    COMMAND bash -c "rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh GPB && diff fromATLAStoSolver/phase.txt reference/phase.txt && diff fromATLAStoSolver/composition.txt reference/composition.txt && diff fromATLAStoSolver/chemistry-info.txt reference/chemistry-info.txt"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/GPB/IG-ceafile-reactive-OG"
)
set_tests_properties(ceafile-reactive-OG PROPERTIES
    LABELS      "GPB;regression;tutorial"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- GPB : CP-fixmat-dispersed (phase-file header + modeling token) -------------
add_test(
    NAME    CP-fixmat-dispersed
    COMMAND bash -c "rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh GPB && diff fromATLAStoSolver/part-phase.txt reference/part-phase.txt && diff fromATLAStoSolver/part-properties.dat reference/part-properties.dat"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/GPB/CP-fixmat-dispersed"
)
set_tests_properties(CP-fixmat-dispersed PROPERTIES
    LABELS      "GPB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- GPB : SP-fixmat (solid-bulk header) -------------
add_test(
    NAME    SP-fixmat
    COMMAND bash -c "rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh GPB && diff fromATLAStoSolver/metals-phase.txt reference/metals-phase.txt && diff fromATLAStoSolver/metals-properties.dat reference/metals-properties.dat"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/GPB/SP-fixmat"
)
set_tests_properties(SP-fixmat PROPERTIES
    LABELS      "GPB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- ICB : SP-basic -------------
# solid-ic.tec carries 17 significant digits since ORION b020c4c, and the last one differs between compilers
# (gfortran and ifx round a few values ~1e-18 one ulp apart): compared with numdiff at 1e-12, not byte by byte.
add_test(
    NAME    SP-basic
    COMMAND bash -c "rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh ICB && awk -v tol=1e-12 -f ${CMAKE_SOURCE_DIR}/test/numdiff.awk reference/solid-ic.tec fromATLAStoSolver/solid-ic.tec"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/ICB/SP-basic"
)
set_tests_properties(SP-basic PROPERTIES
    LABELS      "ICB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- ICB : IG+DP (gas + dispersed phase; DP IC file carries the population fields) -------------
# _run-zones: the dispersed-phase keys of a zone apply to the cells of that zone: krho 0.20 and 0.40 in two zones
# (zones-krho.ini); an interpolated zone next to a vacuum zone in a block that builds only the dispersed phase
# (zones-interp.ini); check_zones.py compares the cells of each zone with the reference of IG+DP.
add_test(
    NAME    IG+DP
    COMMAND bash -c "rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh ICB && diff fromATLAStoSolver/particles-ic.tec reference/particles-ic.tec && rm -rf _run-zones && mkdir _run-zones && cp *.ini *.tec *.txt *.dat _run-zones/ && cd _run-zones && ${CMAKE_SOURCE_DIR}/ATLAS.sh ICB --input zones-krho.ini && python3 ../check_zones.py fromATLAStoSolver/particles-ic.tec ../reference/particles-ic.tec krho && rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh ICB --input zones-interp.ini && python3 ../check_zones.py fromATLAStoSolver/particles-ic.tec ../reference/particles-ic.tec interp"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/ICB/IG+DP"
)
set_tests_properties(IG+DP PROPERTIES
    LABELS      "ICB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- ICB : IG+DP-populations (a scalar DP key reaches every population) --------------------------
# IG+DP with AL2O3(L) on two populations: the scalar krho and dp of the zone must give population 2
# the fields of population 1, and population 1 must equal IG+DP's reference.
add_test(
    NAME    IG+DP-populations
    COMMAND bash -c "rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh ICB && python3 check_populations.py fromATLAStoSolver/particles-ic.tec ../IG+DP/reference/particles-ic.tec"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/ICB/IG+DP-populations"
)
set_tests_properties(IG+DP-populations PROPERTIES
    LABELS      "ICB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- ICB : IG-nozzle3D -------------
add_test(
    NAME    IG-nozzle3D
    COMMAND bash -c "rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh ICB && diff fromATLAStoSolver/gas-ic.vtm reference/gas-ic.vtm"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/ICB/IG-nozzle3D"
)
set_tests_properties(IG-nozzle3D PROPERTIES
    LABELS      "ICB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- ICB : ICB-type-refused (a zone type that no writer knows, here one of an older ATLAS generation,
# ----       stops ICB naming the value; nothing is written) -------------
add_test(
    NAME    ICB-type-refused
    COMMAND bash -c "rm -rf fromATLAStoSolver; out=$(${CMAKE_SOURCE_DIR}/ATLAS.sh ICB 2>&1 < /dev/null); rc=$?; echo \"$out\" | tail -n 3; test $rc -eq 1 && grep -q -F 'value 1D-centcomp not allowed' <<< \"$out\" && test ! -e fromATLAStoSolver/ic.tec"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/ICB/ICB-type-refused"
)
set_tests_properties(ICB-type-refused PROPERTIES
    LABELS      "ICB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- ICB : IG+DP-phase-order (phase = particles gas builds as gas particles: the dispersed state derives from the gas state) -------------
add_test(
    NAME    IG+DP-phase-order
    COMMAND bash -c "rm -rf _run-order && mkdir _run-order && cp *.ini *.tec *.txt *.dat _run-order/ 2>/dev/null; cd _run-order && ${CMAKE_SOURCE_DIR}/ATLAS.sh ICB --input particles-gas.ini && diff fromATLAStoSolver/particles-ic.tec ../reference/particles-ic.tec"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/ICB/IG+DP"
)
set_tests_properties(IG+DP-phase-order PROPERTIES
    LABELS      "ICB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- ICB : ICB-phase-key-refused (a phase name that no phase file declares, and a dispersed phase without the gas it derives from, stop ICB naming the cause) -------------
add_test(
    NAME    ICB-phase-key-refused
    COMMAND bash -c "rm -rf _run-keys && mkdir _run-keys && cp *.ini *.tec *.txt *.dat _run-keys/ 2>/dev/null; cd _run-keys && out=$(${CMAKE_SOURCE_DIR}/ATLAS.sh ICB --input phase-undeclared.ini 2>&1 < /dev/null); rc=$?; echo \"$out\" | tail -n 2; test $rc -eq 1 && grep -q -F 'phase part is declared by no <name>-phase.txt (declared: gas, particles)' <<< \"$out\" && test ! -e fromATLAStoSolver/gas-ic.tec && out=$(${CMAKE_SOURCE_DIR}/ATLAS.sh ICB --input particles-only.ini 2>&1 < /dev/null); rc=$?; echo \"$out\" | tail -n 2; test $rc -eq 1 && grep -q -F 'the block builds no ideal-gas phase' <<< \"$out\""
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/ICB/IG+DP"
)
set_tests_properties(ICB-phase-key-refused PROPERTIES
    LABELS      "ICB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ===========================================================================
#  Fixtures for behaviours that no registered test reached (every reference
#  comes from an independent oracle: analytic values, the deck's own numbers
#  or a 30-digit replica, never from a snapshot of ATLAS output)
# ===========================================================================

# The p-file fixture IG-pfile-oneplane-2block (registered with the ICB cases above): a source
# array allocated too short (zero k extent for a one-plane file) is written AND read back through the same
# addresses, so the field stays right and the overrun is undefined behaviour that no
# output oracle can see. glibc's MALLOC_CHECK_=3 (inert on glibc >= 2.34) and ifx
# -check bounds turn it into a crash only for some heap layouts; the deterministic
# guard is the shape assertion of load_source (field array extents vs data extents:
# [ERROR] and a non-zero status). What such a source
# STORES (one plane, Nj planes) is compared against the reference and is output-killed.

# ===========================================================================
#  ICB: interpolation laws, zone writers and the initialised-cell rule
# ===========================================================================

# ---- ICB : IG-interp-2D (pure-2D source onto a pure-2D target, index law) -------------
add_test(
    NAME    IG-interp-2D
    COMMAND bash -c "rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh ICB && diff fromATLAStoSolver/gas-ic.tec reference/gas-ic.tec"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/ICB/IG-interp-2D"
)
set_tests_properties(IG-interp-2D PROPERTIES
    LABELS      "ICB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- ICB : IG-interp-2Dto3D (pure-2D source onto a revolved 3D target: the source mesh is classified
# ----       in its own configuration, the product keeps the 3D layout of the target) -------------
add_test(
    NAME    IG-interp-2Dto3D
    COMMAND bash -c "rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh ICB && awk -v tol=1e-12 -f ${CMAKE_SOURCE_DIR}/test/numdiff.awk reference/gas-ic.tec fromATLAStoSolver/gas-ic.tec"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/ICB/IG-interp-2Dto3D"
)
set_tests_properties(IG-interp-2Dto3D PROPERTIES
    LABELS      "ICB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- ICB : IG-interp-rans-src (source with a trailing turbulence band: the SA model of the source
# ----       is adopted and mi_t interpolated, the species count skips the surplus band) -------------
add_test(
    NAME    IG-interp-rans-src
    COMMAND bash -c "rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh ICB && diff fromATLAStoSolver/gas-ic.tec reference/gas-ic.tec"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/ICB/IG-interp-rans-src"
)
set_tests_properties(IG-interp-rans-src PROPERTIES
    LABELS      "ICB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- ICB : IG-interp-3D (3D source onto a 3D target, index law) -------------
add_test(
    NAME    IG-interp-3D
    COMMAND bash -c "rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh ICB && diff fromATLAStoSolver/gas-ic.tec reference/gas-ic.tec"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/ICB/IG-interp-3D"
)
set_tests_properties(IG-interp-3D PROPERTIES
    LABELS      "ICB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- ICB : IG-interp-extrude (interpolation-law = extrude, theta = 60, nz = 4: the 2D source revolved
# ----       onto a target revolved with the same cells gives the field of the index law) -------------
add_test(
    NAME    IG-interp-extrude
    COMMAND bash -c "rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh ICB --input index.ini && mkdir fromATLAStoSolver/index && mv fromATLAStoSolver/gas-ic.tec fromATLAStoSolver/index/ && ${CMAKE_SOURCE_DIR}/ATLAS.sh ICB --input extrude.ini && awk -v tol=1e-12 -f ${CMAKE_SOURCE_DIR}/test/numdiff.awk fromATLAStoSolver/index/gas-ic.tec fromATLAStoSolver/gas-ic.tec"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/ICB/IG-interp-extrude"
)
set_tests_properties(IG-interp-extrude PROPERTIES
    LABELS      "ICB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- ICB : IG-zones-index-direction (zones ranged by cell index, direction = i, give the field of the
# ----       same zones ranged by coordinate) -------------
add_test(
    NAME    IG-zones-index-direction
    COMMAND bash -c "rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh ICB --input coordinate.ini && mkdir fromATLAStoSolver/coordinate && mv fromATLAStoSolver/ic.tec fromATLAStoSolver/coordinate/ && ${CMAKE_SOURCE_DIR}/ATLAS.sh ICB --input index.ini && diff fromATLAStoSolver/coordinate/ic.tec fromATLAStoSolver/ic.tec"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/ICB/IG-zones-index-direction"
)
set_tests_properties(IG-zones-index-direction PROPERTIES
    LABELS      "ICB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- ICB : IG-zone-interp-range (an interpolation zone writes the cells of its range only: after a
# ----       homogeneous zone it gives the field of the same zones in the other order) -------------
add_test(
    NAME    IG-zone-interp-range
    COMMAND bash -c "rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh ICB --input interp-first.ini && mkdir fromATLAStoSolver/first && mv fromATLAStoSolver/ic.tec fromATLAStoSolver/first/ && ${CMAKE_SOURCE_DIR}/ATLAS.sh ICB --input interp-last.ini && diff fromATLAStoSolver/first/ic.tec fromATLAStoSolver/ic.tec"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/ICB/IG-zone-interp-range"
)
set_tests_properties(IG-zone-interp-range PROPERTIES
    LABELS      "ICB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- ICB : SP-interp (a solid field interpolated onto its own mesh is the source field) -------------
add_test(
    NAME    SP-interp
    COMMAND bash -c "rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh ICB && diff fromATLAStoSolver/solid-ic.tec source.tec"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/ICB/SP-interp"
)
set_tests_properties(SP-interp PROPERTIES
    LABELS      "ICB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- ICB : IG-pfile-oneplane-2block (one-plane K=1 p-file sources: ORION returns Nk = 0, the source
# ----       array still needs one plane) -------------
add_test(
    NAME    IG-pfile-oneplane-2block
    COMMAND bash -c "rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh ICB && awk -v tol=1e-12 -f ${CMAKE_SOURCE_DIR}/test/numdiff.awk reference/ic.tec fromATLAStoSolver/ic.tec"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/ICB/IG-pfile-oneplane-2block"
)
set_tests_properties(IG-pfile-oneplane-2block PROPERTIES
    LABELS      "ICB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV};MALLOC_PERTURB_=165;MALLOC_CHECK_=3"
)

# ---- ICB : IG-pfile-oneplane-noK (the same two-block pure 2-D p-file written without K in its ZONE lines reads like K=1: the product equals the K=1 reference) -------------
add_test(
    NAME    IG-pfile-oneplane-noK
    COMMAND bash -c "rm -rf _run-noK && mkdir _run-noK && cp *.ini *.tec *.txt *.dat _run-noK/ 2>/dev/null; cd _run-noK && ${CMAKE_SOURCE_DIR}/ATLAS.sh ICB --input noK.ini && awk -v tol=1e-12 -f ${CMAKE_SOURCE_DIR}/test/numdiff.awk ../reference/ic.tec fromATLAStoSolver/ic.tec"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/ICB/IG-pfile-oneplane-2block"
)
set_tests_properties(IG-pfile-oneplane-noK PROPERTIES
    LABELS      "ICB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV};MALLOC_PERTURB_=165;MALLOC_CHECK_=3"
)

# ---- ICB : IG-zone-unwritten-refused (cells that no zone writes stop ICB naming the block, the phase and
# ----       the count; nothing is written) -------------
add_test(
    NAME    IG-zone-unwritten-refused
    COMMAND bash -c "rm -rf fromATLAStoSolver; out=$(${CMAKE_SOURCE_DIR}/ATLAS.sh ICB 2>&1 < /dev/null); rc=$?; echo \"$out\" | tail -n 3; test $rc -eq 1 && grep -q -F '8 of 32 cells are initialised by no zone' <<< \"$out\" && test ! -e fromATLAStoSolver/ic.tec"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/ICB/IG-zone-unwritten-refused"
)
set_tests_properties(IG-zone-unwritten-refused PROPERTIES
    LABELS      "ICB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- ICB : IG-zone-interp-range-turb (a partial interpolation zone that adopts the source turbulence model writes mi_t in its range only; the cells of the other zone keep 0) -------------
add_test(
    NAME    IG-zone-interp-range-turb
    COMMAND bash -c "rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh ICB && awk -v tol=1e-12 -f ${CMAKE_SOURCE_DIR}/test/numdiff.awk reference/ic.tec fromATLAStoSolver/ic.tec"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/ICB/IG-zone-interp-range-turb"
)
set_tests_properties(IG-zone-interp-range-turb PROPERTIES
    LABELS      "ICB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV};MALLOC_PERTURB_=165"
)

# ---- ICB : IG-range-separator-refused (a TAB between the two values of range<n> stops ICB naming the separator (the values are read on blanks)) -------------
add_test(
    NAME    IG-range-separator-refused
    COMMAND bash -c "rm -rf _run-tab && mkdir _run-tab && cp *.ini *.tec *.txt *.dat _run-tab/ 2>/dev/null; cd _run-tab && out=$(${CMAKE_SOURCE_DIR}/ATLAS.sh ICB --input range-tab.ini 2>&1 < /dev/null); rc=$?; echo \"$out\" | tail -n 2; test $rc -eq 1 && grep -q -F 'separate the values with blanks (a TAB is not read as a separator)' <<< \"$out\" && test ! -e fromATLAStoSolver/ic.tec"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/ICB/IG-multizone"
)
set_tests_properties(IG-range-separator-refused PROPERTIES
    LABELS      "ICB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- ICB : IG-turbulence-zero-refused (a k-omega zone (nrans = 2) with k and no omega stops ICB: omega = 0 would divide in the solver kernels; nothing is written) -------------
add_test(
    NAME    IG-turbulence-zero-refused
    COMMAND bash -c "rm -rf fromATLAStoSolver; out=$(${CMAKE_SOURCE_DIR}/ATLAS.sh ICB 2>&1 < /dev/null); rc=$?; echo \"$out\" | tail -n 3; test $rc -eq 1 && grep -q -F '[ERROR] build_IG_field: turbulence band rhoOmega (key omega or rhoOmega) would be written as 0 under the k-omega (nrans = 2) model' <<< \"$out\" && test ! -e fromATLAStoSolver/ic.tec"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/ICB/IG-turbulence-zero-refused"
)
set_tests_properties(IG-turbulence-zero-refused PROPERTIES
    LABELS      "ICB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- ICB : IG-turbulence-specific (turbulence keys: a specific key (k, omega, nuTilde) is written times the cell density, a density-weighted key (rhoK, rhoOmega, rhoNuTilde) as given; the bands carry the density-weighted names rhoK, rhoOmega, rhoNuTilde) -------------
add_test(
    NAME    IG-turbulence-specific
    COMMAND bash -c "rm -rf _run-input _run-weighted _run-sa _run-sa-weighted && for d in input weighted sa sa-weighted; do mkdir _run-$d && cp *.ini *.tec *.txt *.dat _run-$d/ && (cd _run-$d && ${CMAKE_SOURCE_DIR}/ATLAS.sh ICB --input $d.ini) || exit 1; done && python3 check_density_weighted.py _run-input/fromATLAStoSolver/ic.tec 'rhoK=1.0*rho' 'rhoOmega=100.0*rho' && python3 check_density_weighted.py _run-weighted/fromATLAStoSolver/ic.tec 'rhoK=2.0' 'rhoOmega=50.0' && python3 check_density_weighted.py _run-sa/fromATLAStoSolver/ic.tec 'rhoNuTilde=3.0e-5*rho' && python3 check_density_weighted.py _run-sa-weighted/fromATLAStoSolver/ic.tec 'rhoNuTilde=4.0e-5'"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/ICB/IG-turbulence-specific"
)
set_tests_properties(IG-turbulence-specific PROPERTIES
    LABELS      "ICB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- ICB : IG-turbulence-keys-refused (one quantity given twice, k and rhoK, stops ICB; the retired key kappa is an unknown key whose hint names k and rhoK; nut, the eddy viscosity, is an unknown key whose hint names nuTilde) -------------
add_test(
    NAME    IG-turbulence-keys-refused
    COMMAND bash -c "rm -rf _run-both _run-retired _run-eddy && for d in both retired eddy; do mkdir _run-$d && cp *.ini *.tec *.txt *.dat _run-$d/; done && out=$(cd _run-both && ${CMAKE_SOURCE_DIR}/ATLAS.sh ICB --input both.ini 2>&1 < /dev/null); rc=$?; echo \"$out\" | tail -n 2; test $rc -eq 1 && grep -q -F '[ERROR] keys k and rhoK of section [ICB-Block1]: one quantity given twice' <<< \"$out\" && test ! -e _run-both/fromATLAStoSolver/ic.tec && out=$(cd _run-retired && ${CMAKE_SOURCE_DIR}/ATLAS.sh ICB --input retired.ini 2>&1 < /dev/null); rc=$?; echo \"$out\" | tail -n 2; test $rc -eq 1 && grep -q -F \"unknown key (key 'kappa' was renamed: k (specific, m2/s2) or, in ICB, rhoK (density-weighted, kg/(m s2)))\" <<< \"$out\" && out=$(cd _run-eddy && ${CMAKE_SOURCE_DIR}/ATLAS.sh ICB --input eddy.ini 2>&1 < /dev/null); rc=$?; echo \"$out\" | tail -n 2; test $rc -eq 1 && grep -q -F 'unknown key (nut names the eddy viscosity, not an input: give the Spalart-Allmaras variable nuTilde (m2/s))' <<< \"$out\""
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/ICB/IG-turbulence-specific"
)
set_tests_properties(IG-turbulence-keys-refused PROPERTIES
    LABELS      "ICB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- ICB : IG-turbulence-source-names (the turbulence bands of an interpolation source are read by name: the specific k, omega are multiplied by the density of the source; the density-weighted rhoK, rhoOmega and the earlier kappa, omega are carried as they are) -------------
add_test(
    NAME    IG-turbulence-source-names
    COMMAND bash -c "rm -rf _run-source _run-src-specific _run-src-earlier _run-src-weighted && for d in source src-specific src-earlier src-weighted; do mkdir _run-$d && cp *.ini *.tec *.txt *.dat _run-$d/; done && (cd _run-source && ${CMAKE_SOURCE_DIR}/ATLAS.sh ICB --input weighted.ini) && for d in specific earlier weighted; do cp _run-source/fromATLAStoSolver/ic.tec _run-src-$d/field.tec; done && sed -i '1s/rhoK rhoOmega/k omega/' _run-src-specific/field.tec && sed -i '1s/rhoK rhoOmega/kappa omega/' _run-src-earlier/field.tec && for d in specific earlier weighted; do (cd _run-src-$d && ${CMAKE_SOURCE_DIR}/ATLAS.sh ICB --input source.ini) || exit 1; done && python3 check_density_weighted.py _run-src-specific/fromATLAStoSolver/ic.tec 'rhoK=2.0*rho' 'rhoOmega=50.0*rho' && python3 check_density_weighted.py _run-src-earlier/fromATLAStoSolver/ic.tec 'rhoK=2.0' 'rhoOmega=50.0' && python3 check_density_weighted.py _run-src-weighted/fromATLAStoSolver/ic.tec 'rhoK=2.0' 'rhoOmega=50.0'"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/ICB/IG-turbulence-specific"
)
set_tests_properties(IG-turbulence-source-names PROPERTIES
    LABELS      "ICB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- ICB : IG-turbulence-source-names-sa (the Spalart-Allmaras band of an interpolation source is read by name: rhoNuTilde is carried as it is, nuTilde is multiplied by the density of the source, and mut, the eddy viscosity, is not the Spalart-Allmaras variable: ignored with a notice) -------------
add_test(
    NAME    IG-turbulence-source-names-sa
    COMMAND bash -c "rm -rf _run-sa-source _run-sa-src-weighted _run-sa-src-specific _run-sa-src-eddy && for d in sa-source sa-src-weighted sa-src-specific sa-src-eddy; do mkdir _run-$d && cp *.ini *.tec *.txt *.dat _run-$d/; done && (cd _run-sa-source && ${CMAKE_SOURCE_DIR}/ATLAS.sh ICB --input sa-weighted.ini) && for d in weighted specific eddy; do cp _run-sa-source/fromATLAStoSolver/ic.tec _run-sa-src-$d/field.tec; done && sed -i '1s/rhoNuTilde/nuTilde/' _run-sa-src-specific/field.tec && sed -i '1s/rhoNuTilde/mut/' _run-sa-src-eddy/field.tec && for d in weighted specific; do (cd _run-sa-src-$d && ${CMAKE_SOURCE_DIR}/ATLAS.sh ICB --input source.ini) || exit 1; done && python3 check_density_weighted.py _run-sa-src-weighted/fromATLAStoSolver/ic.tec 'rhoNuTilde=4.0e-5' && python3 check_density_weighted.py _run-sa-src-specific/fromATLAStoSolver/ic.tec 'rhoNuTilde=4.0e-5*rho' && out=$(cd _run-sa-src-eddy && ${CMAKE_SOURCE_DIR}/ATLAS.sh ICB --input source.ini 2>&1 < /dev/null); rc=$?; echo \"$out\" | grep -F 'eddy viscosity'; test $rc -eq 0 && grep -q -F \"band 'mut' of 'field.tec' is an eddy viscosity, not the Spalart-Allmaras variable (nuTilde, rhoNuTilde): ignored\" <<< \"$out\" && ! head -n 1 _run-sa-src-eddy/fromATLAStoSolver/ic.tec | grep -q -i tilde"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/ICB/IG-turbulence-specific"
)
set_tests_properties(IG-turbulence-source-names-sa PROPERTIES
    LABELS      "ICB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- ICB : velocity-angles (alpha, beta turn the speed of the zone into V (cos alpha cos beta, sin alpha cos beta, sin beta), the direction of the solvers' inflow BC: the speed is kept, in an ideal-gas zone given by mach and in a real-fluid zone given by vel) -------------
add_test(
    NAME    velocity-angles
    COMMAND bash -c "for p in IG RF; do rm -rf _run-$p-angles _run-$p-zero && for d in angles zero; do mkdir _run-$p-$d && cp $p/* _run-$p-$d/ && (cd _run-$p-$d && ${CMAKE_SOURCE_DIR}/ATLAS.sh ICB --input $d.ini) || exit 1; done && python3 check_angles.py _run-$p-angles/fromATLAStoSolver/ic.tec _run-$p-zero/fromATLAStoSolver/ic.tec 0.6 0.25 || exit 1; done"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/ICB/velocity-angles"
)
set_tests_properties(velocity-angles PROPERTIES
    LABELS      "ICB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- ICB : IG-total-conditions (a zone given by p0 and T0 with mach carries the static T and p of the supersonic inlet
# ----       (BC 405) given by the same keys, on a variable-cp N2 table; the zones that reach the same flow from T0 or T,
# ----       by mach or by u, v, w, carry the same state to 1e-12; mach next to u, v, w stops ICB) -------------
add_test(
    NAME    IG-total-conditions
    COMMAND bash -c "rm -rf _run-* && for d in mach components static static-components both; do mkdir _run-$d && cp mesh.tec phase.txt thermo.dat $d.ini _run-$d/ || exit 1; done && (cd _run-mach && ${CMAKE_SOURCE_DIR}/ATLAS.sh BCB --input mach.ini) || exit 1; for d in mach components static static-components; do (cd _run-$d && ${CMAKE_SOURCE_DIR}/ATLAS.sh ICB --input $d.ini) || exit 1; done && python3 check_totals.py _run-mach/fromATLAStoSolver/bc.txt _run-mach/fromATLAStoSolver/ic.tec _run-components/fromATLAStoSolver/ic.tec _run-static/fromATLAStoSolver/ic.tec _run-static-components/fromATLAStoSolver/ic.tec || exit 1; cd _run-both && out=$(${CMAKE_SOURCE_DIR}/ATLAS.sh ICB --input both.ini 2>&1 < /dev/null); rc=$?; echo \"$out\" | tail -n 2; test $rc -eq 1 && grep -q -F '[ERROR] build_IG_field block 1 (section [ICB-Block1]): mach and the velocity components u, v, w are both given' <<< \"$out\" && test ! -e fromATLAStoSolver/ic.tec"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/ICB/IG-total-conditions"
)
set_tests_properties(IG-total-conditions PROPERTIES
    LABELS      "ICB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- ICB : IG-nozzle-threshold-last (nozzle-threshold between the centres of the last two cells: with dx the two rows
# ----       upstream of it are the plenum and the last row takes the nozzle law, with sx the last row is the plenum and
# ----       the first two take the law; ICB used to write the row after the first cell past the threshold, here
# ----       past the arrays, a Bus error on macOS) -------------
add_test(
    NAME    IG-nozzle-threshold-last
    COMMAND bash -c "for d in dx sx; do rm -rf _run-$d && mkdir _run-$d && cp mesh.tec gas-phase.txt gas-thermo.dat $d.ini _run-$d/ && (cd _run-$d && ${CMAKE_SOURCE_DIR}/ATLAS.sh ICB --input $d.ini) || exit 1; done && python3 check_rows.py _run-dx/fromATLAStoSolver/gas-ic.tec dx 1-2 && python3 check_rows.py _run-sx/fromATLAStoSolver/gas-ic.tec sx 3-3"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/ICB/IG-nozzle-threshold-last"
)
set_tests_properties(IG-nozzle-threshold-last PROPERTIES
    LABELS      "ICB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- ICB : IG-profile-zones (1-D profiles in zones: a zone's table covers its own range only, a cell centre on the first
# ----       point of a table takes its value, a constant next to its profile and a direction without a profile stop
# ----       ICB; a solid block split along x and i honours both letters; a field profile without cell-centred
# ----       variables stops ICB naming the file) -------------
add_test(
    NAME    IG-profile-zones
    COMMAND bash -c "rm -rf _run-* && for d in zones first both dironly nodal; do mkdir _run-$d && cp mesh.tec phase.txt thermo.dat lo.dat first.dat nodal.tec $d.ini _run-$d/ || exit 1; done && mkdir _run-solid && cp ../IG+SP/mesh.tec ../IG+SP/gas-phase.txt ../IG+SP/gas-thermo.dat ../IG+SP/solid-phase.txt solid.ini _run-solid/ || exit 1; for d in zones first solid; do (cd _run-$d && ${CMAKE_SOURCE_DIR}/ATLAS.sh ICB --input $d.ini) || exit 1; done && python3 check_profile.py zones _run-zones/fromATLAStoSolver/ic.tec && python3 check_profile.py first _run-first/fromATLAStoSolver/ic.tec && python3 check_profile.py solid _run-solid/fromATLAStoSolver/solid-ic.tec || exit 1; out=$(cd _run-both && ${CMAKE_SOURCE_DIR}/ATLAS.sh ICB --input both.ini 2>&1 < /dev/null); rc=$?; echo \"$out\" | tail -n 1; test $rc -eq 1 && grep -q -F '[ERROR] key T-file of section [ICB-Block1]: the constant T is given too; give one of the two' <<< \"$out\" && test ! -e _run-both/fromATLAStoSolver/ic.tec || exit 1; out=$(cd _run-dironly && ${CMAKE_SOURCE_DIR}/ATLAS.sh ICB --input dironly.ini 2>&1 < /dev/null); rc=$?; echo \"$out\" | tail -n 1; test $rc -eq 1 && grep -q -F '[ERROR] key p-direction of section [ICB-Block1]: a direction without the profile file p-file' <<< \"$out\" && test ! -e _run-dironly/fromATLAStoSolver/ic.tec || exit 1; out=$(cd _run-nodal && ${CMAKE_SOURCE_DIR}/ATLAS.sh ICB --input nodal.ini 2>&1 < /dev/null); rc=$?; echo \"$out\" | tail -n 1; test $rc -eq 1 && grep -q -F '[ERROR] field file nodal.tec: its variables are nodal, and ICB reads the value of each cell' <<< \"$out\" && test ! -e _run-nodal/fromATLAStoSolver/ic.tec"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/ICB/IG-profile-zones"
)
set_tests_properties(IG-profile-zones PROPERTIES
    LABELS      "ICB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- ICB : IG-state-not-physical (a zone with a negative pressure stops ICB naming the first cell and the state; nothing is written) -------------
add_test(
    NAME    IG-state-not-physical
    COMMAND bash -c "rm -rf fromATLAStoSolver; out=$(${CMAKE_SOURCE_DIR}/ATLAS.sh ICB 2>&1 < /dev/null); rc=$?; echo \"$out\" | tail -n 3; test $rc -eq 1 && grep -q -F '[ERROR] build_IG_field block 1: the initial field is not physical at cell (1,1,1)' <<< \"$out\" && test ! -e fromATLAStoSolver/ic.tec"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/ICB/IG-state-not-physical"
)
set_tests_properties(IG-state-not-physical PROPERTIES
    LABELS      "ICB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- ICB : IG-interp-band-refused (an interpolation source whose band after the velocities is T, not p, stops ICB naming the band: the bands would be shifted; nothing is written) -------------
add_test(
    NAME    IG-interp-band-refused
    COMMAND bash -c "rm -rf fromATLAStoSolver; out=$(${CMAKE_SOURCE_DIR}/ATLAS.sh ICB 2>&1 < /dev/null); rc=$?; echo \"$out\" | tail -n 3; test $rc -eq 1 && grep -q -F \"[ERROR] read_vtk_tec: band 5 of 'field.tec' is named 'T' but the declared layout expects 'p' there\" <<< \"$out\" && test ! -e fromATLAStoSolver/gas-ic.tec"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/ICB/IG-interp-band-refused"
)
set_tests_properties(IG-interp-band-refused PROPERTIES
    LABELS      "ICB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- ICB : IG-species-profile-linear (yH2-file and yN2-file: two-row tables along x, in a zone ranged along y,
# ----       next to the constant yO2: every cell holds the mass fractions of the linear law at its centre, summing
# ----       to 1, and a density that follows its own composition; check-fractions.py computes them) -------------
add_test(
    NAME    IG-species-profile-linear
    COMMAND bash -c "rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh ICB && python3 check-fractions.py"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/ICB/IG-species-profile-linear"
)
set_tests_properties(IG-species-profile-linear PROPERTIES
    LABELS      "ICB;regression;tutorial"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- ICB : IG-interp-2D-wband (the source of IG-interp-2D with a third velocity band w = 0 after v: a pure-2D
# ----       source that carries the w band is read, the product is that of IG-interp-2D) -------------
add_test(
    NAME    IG-interp-2D-wband
    COMMAND bash -c "rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh ICB && diff fromATLAStoSolver/gas-ic.tec reference/gas-ic.tec"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/ICB/IG-interp-2D-wband"
)
set_tests_properties(IG-interp-2D-wband PROPERTIES
    LABELS      "ICB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- ICB : IG-block-no-section (a block that no [ICB-Block<n>] or [ICB-Block*] section describes stops ICB
# ----       naming the block; nothing is written) -------------
add_test(
    NAME    IG-block-no-section
    COMMAND bash -c "rm -rf fromATLAStoSolver; out=$(${CMAKE_SOURCE_DIR}/ATLAS.sh ICB 2>&1 < /dev/null); rc=$?; echo \"$out\" | tail -n 3; test $rc -eq 1 && grep -q -F 'block 1 has no initial state: give a section [ICB-Block1]' <<< \"$out\" && test ! -e fromATLAStoSolver/ic.tec"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/ICB/IG-block-no-section"
)
set_tests_properties(IG-block-no-section PROPERTIES
    LABELS      "ICB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- ICB : IG-phase-unbuilt (a phase that no block names is not written: one WARNING, the gas field
# ----       is written, no part-ic.tec) -------------
add_test(
    NAME    IG-phase-unbuilt
    COMMAND bash -c "rm -rf fromATLAStoSolver; out=$(${CMAKE_SOURCE_DIR}/ATLAS.sh ICB --input unbuilt.ini 2>&1 < /dev/null); rc=$?; echo \"$out\" | tail -n 3; test $rc -eq 0 && test $(grep -c -F -- '[WARNING] key phase of section [ICB-Block*]: the phase of part-phase.txt is built by no block' <<< \"$out\") -eq 1 && test -s fromATLAStoSolver/gas-ic.tec && test ! -e fromATLAStoSolver/part-ic.tec"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/ICB/IG-phase-unbuilt"
)
set_tests_properties(IG-phase-unbuilt PROPERTIES
    LABELS      "ICB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV};MALLOC_PERTURB_=165"
)

# ---- ICB : IG-interp-spherical-3D (interpolation-law = spherical_minimum_distance on a 3-D target: from a one-cell source it equals minimum_distance) -------------
add_test(
    NAME    IG-interp-spherical-3D
    COMMAND bash -c "rm -rf fromATLAStoSolver md && ${CMAKE_SOURCE_DIR}/ATLAS.sh ICB --input md.ini && mv fromATLAStoSolver md && ${CMAKE_SOURCE_DIR}/ATLAS.sh ICB && diff md/ic.tec fromATLAStoSolver/ic.tec"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/ICB/IG-interp-spherical-3D"
)
set_tests_properties(IG-interp-spherical-3D PROPERTIES
    LABELS      "ICB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- ICB : IG-interp-src-3coord-plane (an interpolation source written as a slice, x y z on one node plane
# ----       K = 1 with z nodal and the bands cell-centred, gives the product of the same source written
# ----       with x y only) -------------
add_test(
    NAME    IG-interp-src-3coord-plane
    COMMAND bash -c "rm -rf fromATLAStoSolver xy && ${CMAKE_SOURCE_DIR}/ATLAS.sh ICB --input xy.ini < /dev/null && mv fromATLAStoSolver xy && ${CMAKE_SOURCE_DIR}/ATLAS.sh ICB < /dev/null && diff xy/ic.tec fromATLAStoSolver/ic.tec"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/ICB/IG-interp-src-3coord-plane"
)
set_tests_properties(IG-interp-src-3coord-plane PROPERTIES
    LABELS      "ICB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- ICB : IG-nozzle-plenum-order (the plenum rows of a nozzle zone cover the whole cross-section upstream of
# ----       nozzle-threshold, here row 1, also outside the range of the zone: a homogeneous zone listed before the nozzle zone
# ----       loses 4 cells to the plenum, listed after it takes them back; a WARNING names each case and the
# ----       products of both orders are unchanged; the two references are ATLAS output, IG-nozzle-area-law checks
# ----       the nozzle law itself against an independent solve) -------------
add_test(
    NAME    IG-nozzle-plenum-order
    COMMAND bash -c "rm -rf fromATLAStoSolver first; out=$(${CMAKE_SOURCE_DIR}/ATLAS.sh ICB 2>&1 < /dev/null) && mv fromATLAStoSolver first && out2=$(${CMAKE_SOURCE_DIR}/ATLAS.sh ICB --input reverse.ini 2>&1 < /dev/null) && grep -q -F 'block 1 (section [noz]): the plenum rows of this nozzle zone' <<< \"$out\" && grep -q -F 'overwrite 4 cells that an earlier zone wrote: the zone order decides' <<< \"$out\" && grep -q -F 'block 1 (section [hom]): this zone overwrites 4 cells that the plenum rows of an earlier nozzle zone' <<< \"$out2\" && awk -v tol=1e-6 -f ${CMAKE_SOURCE_DIR}/test/numdiff.awk reference/ic.tec first/ic.tec && awk -v tol=1e-6 -f ${CMAKE_SOURCE_DIR}/test/numdiff.awk reference/reverse-ic.tec fromATLAStoSolver/ic.tec"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/ICB/IG-nozzle-plenum-order"
)
set_tests_properties(IG-nozzle-plenum-order PROPERTIES
    LABELS      "ICB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- ICB : IG-nozzle-area-law (the nozzle law on a converging-diverging quarter annulus, checked row by row against the
# ----       quasi-1-D isentropic law solved independently: the throat row exactly sonic (legge_aree left it 1e-9 off),
# ----       the plenum with and without nozzle-threshold in both directions. The plenum is the rows whose centre lies
# ----       upstream of the threshold: x below 0.12 with dx (row 1; the first row past it was plenum too), above 0.9
# ----       with sx (rows 10-12; rows 10 and 11 took the law); a threshold past the block or before it makes every row
# ----       plenum or none, as the block lies downstream or upstream of it; without it there is no plenum) -------------
add_test(
    NAME    IG-nozzle-area-law
    COMMAND bash -c "for c in 'dx dx 1-1' 'sx sx 10-12' 'dx-none dx none' 'sx-none sx none' 'dx-past dx 1-12' 'sx-past sx none' 'dx-before dx none' 'sx-before sx 1-12'; do set -- $c; rm -rf _run-$1 && mkdir _run-$1 && cp mesh.tec phase.txt thermo.dat $1.ini _run-$1/ && (cd _run-$1 && ${CMAKE_SOURCE_DIR}/ATLAS.sh ICB --input $1.ini < /dev/null > /dev/null) && python3 check_law.py _run-$1/fromATLAStoSolver/ic.tec mesh.tec $2 $3 || exit 1; done"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/ICB/IG-nozzle-area-law"
)
set_tests_properties(IG-nozzle-area-law PROPERTIES
    LABELS      "ICB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- ICB : IG-nozzle-geometry-refused (the nozzle law on a block that is no nozzle stops ICB before anything is
# ----       written: a constant section, on which legge_aree stopped with a Fortran backtrace; walls at the same
# ----       distance from the x axis, no cross-section; i running towards -x) -------------
add_test(
    NAME    IG-nozzle-geometry-refused
    COMMAND bash -c "run() { rm -rf _run-$1 && mkdir _run-$1 && cp $1.tec _run-$1/mesh.tec && cp input.ini phase.txt thermo.dat _run-$1/ && out=$(cd _run-$1 && ${CMAKE_SOURCE_DIR}/ATLAS.sh ICB 2>&1 < /dev/null); rc=$?; echo \"$out\" | tail -n 1; test $rc -eq 1 && grep -q -F \"$2\" <<< \"$out\" && test ! -e _run-$1/fromATLAStoSolver/ic.tec; }; run box 'its cross-section is constant along i (A max/min = 1.0000000' && run flat 'the row of cells i = 1 has no cross-section' && run reversed 'its cell centres do not advance along +x with i: at j = 1, k = 1 cell i = 2 lies at x'"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/ICB/IG-nozzle-geometry-refused"
)
set_tests_properties(IG-nozzle-geometry-refused PROPERTIES
    LABELS      "ICB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- ICB : IG-interp-multiple-x3-3D (a uniform 2x2x2 source refined by 3 in 3-D with interpolation-law =
# ----       multiple must stay uniform: the product equals the one of minimum_distance) -------------
add_test(
    NAME    IG-interp-multiple-x3-3D
    COMMAND bash -c "rm -rf fromATLAStoSolver md && ${CMAKE_SOURCE_DIR}/ATLAS.sh ICB --input md.ini && mv fromATLAStoSolver md && ${CMAKE_SOURCE_DIR}/ATLAS.sh ICB && awk -v tol=1e-12 -f ${CMAKE_SOURCE_DIR}/test/numdiff.awk md/gas-ic.tec fromATLAStoSolver/gas-ic.tec"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/ICB/IG-interp-multiple-x3-3D"
)
set_tests_properties(IG-interp-multiple-x3-3D PROPERTIES
    LABELS      "ICB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- ICB : IG-interp-multiple-x3-linear (a field linear in the cell indices, refined by 3 with interpolation-law =
# ----       multiple, is reproduced exactly inside the block in 2-D and in 3-D: the edge, corner and vertex sub-cells
# ----       use products of 2/3 and 1/3; the references hold the linear values there) -------------
add_test(
    NAME    IG-interp-multiple-x3-linear
    COMMAND bash -c "for d in 2D 3D; do (cd $d && rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh ICB < /dev/null && awk -v tol=1e-12 -f ${CMAKE_SOURCE_DIR}/test/numdiff.awk reference/gas-ic.tec fromATLAStoSolver/gas-ic.tec) || exit 1; done"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/ICB/IG-interp-multiple-x3-linear"
)
set_tests_properties(IG-interp-multiple-x3-linear PROPERTIES
    LABELS      "ICB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- ICB : IG-ic-write-failure (TecIO builds: the binary initial condition cannot be written, because a folder
# ----       stands where the file goes; ORION returns an error and ICB stops with exit status 1 naming the file,
# ----       instead of ending as a success without an initial condition) -------------
if(USE_TECIO)
add_test(
    NAME    IG-ic-write-failure
    COMMAND bash -c "rm -rf fromATLAStoSolver && mkdir -p fromATLAStoSolver/ic.szplt && if ${CMAKE_SOURCE_DIR}/ATLAS.sh ICB > icb.log 2>&1 < /dev/null; then cat icb.log; false; else cat icb.log; grep -q -F 'ic.szplt (ORION error' icb.log && grep -q -F 'no initial condition was written for this phase' icb.log; fi"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/ICB/IG-ic-write-failure"
)
set_tests_properties(IG-ic-write-failure PROPERTIES
    LABELS      "ICB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)
endif()

# ---- ICB : IG-interp-mindist -------------
# Minimum-distance interpolation of an ideal-gas solution onto an identical
# grid (identity map). The source field.tec carries solver-style extra 
# variables (T,g,R) beyond ATLAS's rho,u,v,w,p layout.
add_test(
    NAME    IG-interp-mindist
    COMMAND bash -c "rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh ICB && diff fromATLAStoSolver/ic.tec reference/ic.tec"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/ICB/IG-interp-mindist"
)
set_tests_properties(IG-interp-mindist PROPERTIES
    LABELS      "ICB;regression;tutorial"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- BCB : IG-inflow-nozzle -------------
add_test(
    NAME    IG-inflow-nozzle
    COMMAND bash -c "rm -rf fromATLAStoSolver; out=$(${CMAKE_SOURCE_DIR}/ATLAS.sh BCB 2>&1); rc=$?; echo \"$out\" | grep -F '[WARNING]'; test $rc -eq 0 && grep -q -F -- \"$(cat expected.txt)\" <<< \"$out\" && awk -v tol=1e-12 -f ${CMAKE_SOURCE_DIR}/test/numdiff.awk reference/bc.txt fromATLAStoSolver/bc.txt"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/BCB/IG-inflow-nozzle"
)
set_tests_properties(IG-inflow-nozzle PROPERTIES
    LABELS      "BCB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- BCB : IG-multipatch-file -------------
add_test(
    NAME    IG-multipatch-file
    COMMAND bash -c "rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh BCB && diff fromATLAStoSolver/bc.txt reference/bc.txt"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/BCB/IG-multipatch-file"
)
set_tests_properties(IG-multipatch-file PROPERTIES
    LABELS      "BCB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- BCB : IG-multipatch-1D (face1 multipatch IDs) -------------
add_test(
    NAME    IG-multipatch-1D
    COMMAND bash -c "rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh BCB && diff fromATLAStoSolver/bc.txt reference/bc.txt"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/BCB/IG-multipatch-1D"
)
set_tests_properties(IG-multipatch-1D PROPERTIES
    LABELS      "BCB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- BCB : IG-inflow-ceafile-inertmix -------------
# The records carry 17 digits (ES24.16): the CEA-equilibrium T0 of ifx and gfortran builds differs in the
# 16th digit (3399.5978434892600 vs ...659, 1.7e-15), so the record is compared numerically (tolerance 1e-12).
add_test(
    NAME    IG-inflow-ceafile-inertmix
    COMMAND bash -c "rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh BCB && awk -v tol=1e-12 -f ${CMAKE_SOURCE_DIR}/test/numdiff.awk reference/bc.txt fromATLAStoSolver/bc.txt"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/BCB/IG-inflow-ceafile-inertmix"
)
set_tests_properties(IG-inflow-ceafile-inertmix PROPERTIES
    LABELS      "BCB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- BCB : IG-comment-lines (comment lines starting with #, ; or ! that hold an equals sign are ignored: bc.txt equals the one of the deck without them) -------------
add_test(
    NAME    IG-comment-lines
    COMMAND bash -c "rm -rf _run-comments && mkdir _run-comments && cp *.ini *.tec *.txt *.dat _run-comments/ 2>/dev/null; cd _run-comments && ${CMAKE_SOURCE_DIR}/ATLAS.sh BCB && mv fromATLAStoSolver plain && ${CMAKE_SOURCE_DIR}/ATLAS.sh BCB --input comments.ini && diff plain/bc.txt fromATLAStoSolver/bc.txt"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/BCB/IG-basic"
)
set_tests_properties(IG-comment-lines PROPERTIES
    LABELS      "BCB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- BCB : mesh-p3d-fallback -------------
# Without a path the mesh is searched as mesh.tec, mesh.p3d, mesh.szplt. A mesh.p3d that cannot be read (40
# bytes here) is followed by mesh.szplt, as upstream, with a WARNING naming both files; mesh.szplt is a
# placeholder, so every build then stops on it (TecIO message or unreadable file): the WARNING and the stop are pinned.
add_test(
    NAME    mesh-p3d-fallback
    COMMAND bash -c "set -o pipefail && rm -rf fromATLAStoSolver && ! ${CMAKE_SOURCE_DIR}/ATLAS.sh BCB 2>&1 | tee bcb.log && grep -q -F '[WARNING] mesh.p3d found, but failed to read it (read error): mesh.szplt is read instead' bcb.log"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/BCB/mesh-p3d-fallback"
)
set_tests_properties(mesh-p3d-fallback PROPERTIES
    LABELS      "BCB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- BCB : IG-table-header-skipped -------------
# A table row that is not two numbers (the header row "x T" without #) is skipped with a WARNING, as upstream
# skips it (in silence): the wall temperature profile and bc.txt are those of the same file without the row.
# Twall-extra.dat: a row with a third number (0.5 400.0 999) is read as its first two, as upstream reads it, with a
# WARNING naming it; a comment after the two numbers of a row gives no WARNING; bc.txt is the same.
add_test(
    NAME    IG-table-header-skipped
    COMMAND bash -c "rm -rf fromATLAStoSolver _run-extra; out=$(${CMAKE_SOURCE_DIR}/ATLAS.sh BCB 2>&1) && grep -q -F '[WARNING] table file Twall.dat: line 1 is not two numbers (coordinate value), skipped: x T' <<< \"$out\" && diff fromATLAStoSolver/bc.txt reference/bc.txt && mkdir _run-extra && cp input.ini mesh.tec phase.txt _run-extra/ && cp Twall-extra.dat _run-extra/Twall.dat && cd _run-extra && out=$(${CMAKE_SOURCE_DIR}/ATLAS.sh BCB 2>&1) && grep -q -F '[WARNING] table file Twall.dat: line 3 holds more than two numbers: the first two are read (coordinate value), the rest is ignored: 0.5 400.0 999' <<< \"$out\" && ! grep -q -F 'line 2 ' <<< \"$out\" && diff fromATLAStoSolver/bc.txt ../reference/bc.txt"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/BCB/IG-table-header-skipped"
)
set_tests_properties(IG-table-header-skipped PROPERTIES
    LABELS      "BCB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- BCB : IG-table-not-monotone -------------
# A T-file whose coordinate column turns back (0, 1, 0.5) is refused: the table reader names the row and BCB says the
# file is refused for its content (it exists); no bc.txt.
add_test(
    NAME    IG-table-not-monotone
    COMMAND bash -c "rm -rf fromATLAStoSolver; if ${CMAKE_SOURCE_DIR}/ATLAS.sh BCB > bcb.log 2>&1; then cat bcb.log; false; else grep -q -F '[ERROR] table file Twall.dat: the coordinate column is not monotone at row 3' bcb.log && grep -q -F '[ERROR] BC file Twall.dat refused: its coordinate column is not monotone' bcb.log && ! grep -q -F 'BC file Twall.dat not found' bcb.log && test ! -e fromATLAStoSolver/bc.txt; fi"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/BCB/IG-table-not-monotone"
)
set_tests_properties(IG-table-not-monotone PROPERTIES
    LABELS      "BCB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- BCB : IG-table-decreasing -------------
# A T-file whose coordinates decrease (1, 0.5, 0) is read in increasing order: bc.txt equals the one of the same rows
# written in increasing order (isothermal wall 302 with T = 310, 330, 350, 370 on face 3).
add_test(
    NAME    IG-table-decreasing
    COMMAND bash -c "rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh BCB && diff fromATLAStoSolver/bc.txt reference/bc.txt"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/BCB/IG-table-decreasing"
)
set_tests_properties(IG-table-decreasing PROPERTIES
    LABELS      "BCB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- BCB : IG-duplicate-section-lenient -------------
# strict-keys = false and the deck in a BCB-file that writes the section [noz] twice: one WARNING, the second copy is
# ignored and bc.txt is that of the deck without it (the key check reads every option of every section).
add_test(
    NAME    IG-duplicate-section-lenient
    COMMAND bash -c "rm -rf fromATLAStoSolver; out=$(${CMAKE_SOURCE_DIR}/ATLAS.sh BCB 2>&1) && grep -q -F '[WARNING] section [noz] of deck.ini: declared twice (lines 11 and 16), the second is ignored: merge them' <<< \"$out\" && diff fromATLAStoSolver/bc.txt reference/bc.txt"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/BCB/IG-duplicate-section-lenient"
)
set_tests_properties(IG-duplicate-section-lenient PROPERTIES
    LABELS      "BCB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- BCB : IG-duplicate-section-identical -------------
# Default settings (strict-keys = true) and a BCB-file that writes the section [noz] twice with the same keys and
# values (another key order, a comment line and a blank line in the second copy): one WARNING that says so, and
# bc.txt is that of the deck with one [noz] (the reference of IG-duplicate-section-lenient).
add_test(
    NAME    IG-duplicate-section-identical
    COMMAND bash -c "rm -rf fromATLAStoSolver; out=$(${CMAKE_SOURCE_DIR}/ATLAS.sh BCB 2>&1) && grep -q -F '[WARNING] section [noz] of deck.ini: declared twice (lines 11 and 16), the second is ignored: merge them (the two copies hold the same keys and values)' <<< \"$out\" && diff fromATLAStoSolver/bc.txt reference/bc.txt"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/BCB/IG-duplicate-section-identical"
)
set_tests_properties(IG-duplicate-section-identical PROPERTIES
    LABELS      "BCB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- BCB : IG-duplicate-section-conflict -------------
# The two copies of [noz] differ (p0): with the default settings BCB stops with the ERROR and writes no bc.txt; with
# strict-keys = false (lenient.ini) one WARNING, the second copy is ignored and bc.txt is that of the first copy.
add_test(
    NAME    IG-duplicate-section-conflict
    COMMAND bash -c "rm -rf fromATLAStoSolver; out=$(${CMAKE_SOURCE_DIR}/ATLAS.sh BCB 2>&1 < /dev/null); rc=$?; echo \"$out\" | tail -n 2; test $rc -eq 1 && grep -q -F '[ERROR] section [noz] of deck.ini: declared twice (lines 11 and 16), the second is ignored: merge them' <<< \"$out\" && test ! -e fromATLAStoSolver/bc.txt && out=$(${CMAKE_SOURCE_DIR}/ATLAS.sh BCB --input lenient.ini 2>&1) && grep -q -F '[WARNING] section [noz] of deck.ini: declared twice (lines 11 and 16), the second is ignored: merge them' <<< \"$out\" && ! grep -q -F 'same keys and values' <<< \"$out\" && diff fromATLAStoSolver/bc.txt reference/bc.txt"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/BCB/IG-duplicate-section-conflict"
)
set_tests_properties(IG-duplicate-section-conflict PROPERTIES
    LABELS      "BCB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- BCB : mesh-p3d-single-plane -------------
# A PLOT3D mesh written with three coordinates and one node plane (5 4 1, z = 0) is the pure-2D mesh of its x-y plane.
# reference/bc.txt was written by BCB from this mesh; mesh-tec-single-plane reads the same grid as a Tecplot zone with
# K = 1 (on the plane z = 0 and on a tilted plane) and compares its bc.txt with this same file.
add_test(
    NAME    mesh-p3d-single-plane
    COMMAND bash -c "rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh BCB && diff fromATLAStoSolver/bc.txt reference/bc.txt"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/BCB/mesh-p3d-single-plane"
)
set_tests_properties(mesh-p3d-single-plane PROPERTIES
    LABELS      "BCB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- BCB : mesh-p3d-plane-perpendicular -------------
# A PLOT3D mesh with three coordinates on one node plane that lies in x-z (y = 0) has no area on x-y, where the 2D
# mesh is read: refused with the block named; no bc.txt.
add_test(
    NAME    mesh-p3d-plane-perpendicular
    COMMAND bash -c "rm -rf fromATLAStoSolver; if ${CMAKE_SOURCE_DIR}/ATLAS.sh BCB > bcb.log 2>&1; then cat bcb.log; false; else grep -q -F '[ERROR] mesh block 1: three coordinates on a single node plane that is perpendicular to x-y' bcb.log && test ! -e fromATLAStoSolver/bc.txt; fi"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/BCB/mesh-p3d-plane-perpendicular"
)
set_tests_properties(mesh-p3d-plane-perpendicular PROPERTIES
    LABELS      "BCB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- BCB : IG-chimera (overset overlap connections) -------------
# Volume fractions come from an ill-conditioned hull volume of sliver contacts;
# they are correct to ~1e-9 but not bit-identical across CPU architectures
# (FMA contraction perturbs the last digit), so compare with a numeric tolerance
# rather than an exact diff.
add_test(
    NAME    IG-chimera
    COMMAND bash -c "rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh BCB && awk -v tol=1e-6 -f ${CMAKE_SOURCE_DIR}/test/numdiff.awk reference/bc.txt fromATLAStoSolver/bc.txt"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/BCB/IG-chimera"
)
set_tests_properties(IG-chimera PROPERTIES
    LABELS      "BCB;regression;tutorial"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- BCB : IG-chimera+connection (chimera and connection on the same run) ----
# Three blocks in series on a distorted grid: block1 (coarse) overlaps block2
# (fine) -> chimera; block2 meets block3 on a shared, curved, non-matching-in-i
# surface -> standard connection. Checks that a face declared 'connection' keeps
# the exact 1:1 matching while chimera is enabled. Same numeric tolerance as
# IG-chimera, for the same reason.
add_test(
    NAME    IG-chimera+connection
    COMMAND bash -c "rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh BCB && awk -v tol=1e-6 -f ${CMAKE_SOURCE_DIR}/test/numdiff.awk reference/bc.txt fromATLAStoSolver/bc.txt"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/BCB/IG-chimera+connection"
)
set_tests_properties(IG-chimera+connection PROPERTIES
    LABELS      "BCB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- BCB : IG+SP-force-chimera (inter-phase chimera, id 104) ----------------
# IG-force-chimera's mesh and faces, with the large block in a gas phase and the
# small one in a solid phase. With BC-force-chimera the facelets that see the
# other block become chimera; receiver and donor belong to different phases, so
# both gas-bc.txt and solid-bc.txt write them as 104 instead of 102. The donor
# blocks are numbered in the phase that owns them (check-coupling.py). Same
# numeric tolerance as IG-chimera.
add_test(
    NAME    IG+SP-force-chimera
    COMMAND bash -c "rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh BCB && python3 ${CMAKE_SOURCE_DIR}/scripts/check-coupling.py fromATLAStoSolver/gas-bc.txt fromATLAStoSolver/solid-bc.txt && awk -v tol=1e-6 -f ${CMAKE_SOURCE_DIR}/test/numdiff.awk reference/gas-bc.txt fromATLAStoSolver/gas-bc.txt && awk -v tol=1e-6 -f ${CMAKE_SOURCE_DIR}/test/numdiff.awk reference/solid-bc.txt fromATLAStoSolver/solid-bc.txt"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/BCB/IG+SP-force-chimera"
)
set_tests_properties(IG+SP-force-chimera PROPERTIES
    LABELS      "BCB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- BCB : IG+SP-chimera-ks (inter-phase chimera with wall roughness, id 104) --
# coupled-phases-ks with both sides of the gas/plate interface declared chimera:
# the overset search finds the donors in the other phase, so both files write 104.
# The gas section gives ks = 1.0e-5: a fluid phase writes it at the end of the
# donor-count line of each 104 record, as at the end of a 103 record, and the
# solid writes none. check-bc.py reads both files, check-coupling.py checks the
# per-phase donor blocks; same numeric tolerance as IG+SP-force-chimera.
add_test(
    NAME    IG+SP-chimera-ks
    COMMAND bash -c "rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh BCB && python3 ${CMAKE_SOURCE_DIR}/scripts/check-bc.py fromATLAStoSolver/gas-bc.txt && python3 ${CMAKE_SOURCE_DIR}/scripts/check-bc.py fromATLAStoSolver/plate-bc.txt && python3 ${CMAKE_SOURCE_DIR}/scripts/check-coupling.py fromATLAStoSolver/gas-bc.txt fromATLAStoSolver/plate-bc.txt && awk -v tol=1e-6 -f ${CMAKE_SOURCE_DIR}/test/numdiff.awk reference/gas-bc.txt fromATLAStoSolver/gas-bc.txt && awk -v tol=1e-6 -f ${CMAKE_SOURCE_DIR}/test/numdiff.awk reference/plate-bc.txt fromATLAStoSolver/plate-bc.txt"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/BCB/IG+SP-chimera-ks"
)
set_tests_properties(IG+SP-chimera-ks PROPERTIES
    LABELS      "BCB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- BCB : IG+SP-chimera-corner (104 interface along an L-shaped wall) ------
# A gas block in the corner of an L-shaped plate (S1, corner block S2, S3), the
# hydra-AF cooling-channel layout. The ghost cells of the S1 and S3 rows along
# the corner touch S2 with zero volume; with no S2 donor they must stay 104. A
# phase test that counted the zero-volume intersections wrote them as 102, and
# the gas faces in front of them had no partner in hydra-AF. check-bc.py reads
# both files, check-coupling.py checks the donors; same numeric tolerance as
# IG+SP-force-chimera.
add_test(
    NAME    IG+SP-chimera-corner
    COMMAND bash -c "rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh BCB && python3 ${CMAKE_SOURCE_DIR}/scripts/check-bc.py fromATLAStoSolver/gas-bc.txt && python3 ${CMAKE_SOURCE_DIR}/scripts/check-bc.py fromATLAStoSolver/plate-bc.txt && python3 ${CMAKE_SOURCE_DIR}/scripts/check-coupling.py fromATLAStoSolver/gas-bc.txt fromATLAStoSolver/plate-bc.txt && awk -v tol=1e-6 -f ${CMAKE_SOURCE_DIR}/test/numdiff.awk reference/gas-bc.txt fromATLAStoSolver/gas-bc.txt && awk -v tol=1e-6 -f ${CMAKE_SOURCE_DIR}/test/numdiff.awk reference/plate-bc.txt fromATLAStoSolver/plate-bc.txt"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/BCB/IG+SP-chimera-corner"
)
set_tests_properties(IG+SP-chimera-corner PROPERTIES
    LABELS      "BCB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- BCB : IG-chimera-warped (overlap volumes on warped cells) ---------------
# Two overlapping blocks of a twisted sector (make_mesh.py): every cell is warped,
# and the volumes of the former exact face-face intersection failed the closure of
# every fully covered receiver. The tetrahedral clipping must close every receiver
# whose nodes are all covered (no "division failed" in chimera.log) and keep the thin
# donors that some ghost cells reach by 0.6% of their thickness. Same numeric tolerance as IG-chimera.
add_test(
    NAME    IG-chimera-warped
    COMMAND bash -c "rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh BCB && ! grep -q 'division failed' chimera.log && python3 ${CMAKE_SOURCE_DIR}/scripts/check-bc.py fromATLAStoSolver/bc.txt && awk -v tol=1e-6 -f ${CMAKE_SOURCE_DIR}/test/numdiff.awk reference/bc.txt fromATLAStoSolver/bc.txt"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/BCB/IG-chimera-warped"
)
set_tests_properties(IG-chimera-warped PROPERTIES
    LABELS      "BCB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- BCB : IG-chimera-scale (the boundary conditions do not depend on the size of the mesh) ---------------
# check_scale.py writes three blocks (two overlapping through chimera faces, donor fractions 0.3 and 0.7, a third
# connected to the first) as a plane 2-D, a 3-D, a 3-D of 1 m thickness and a 1-degree wedge mesh at cells of 1 m,
# 1 mm, 10 um, 1 um and 0.1 um, runs BCB on each in _run-<mesh>-<size>, and requires the records, donors, fractions
# (1e-12), chimera.log verdicts and scaled volumes (1e-10) and WARNING/LOG lines of 1 m at every size; on a fifth
# mesh the ghost cells behind a chimera face have no volume: they take no donor, at 1 m and at 0.1 um alike. The
# oracle is the 1 m run.
add_test(
    NAME    IG-chimera-scale
    COMMAND python3 -B check_scale.py ${CMAKE_SOURCE_DIR}/ATLAS.sh
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/BCB/IG-chimera-scale"
)
set_tests_properties(IG-chimera-scale PROPERTIES
    LABELS      "BCB;regression"
    TIMEOUT     600
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- BCB : IG-cut-known-answer (two boxes joined by chimera-cut against the closed form of every number) -----------
# check_cut_kat.py writes the decks: G = [0, 2]^3 of 8^3 cells cut by H, 5^3 cells of 0.1875 with every face
# chimera-cut and its x-max face on a node plane of G; and G = [0, 1.5] x [0, 1]^2 with its x-max face cut, H =
# [0.9, 1.9] x [0, 1]^2 with its x-min face cut, walls on the common boundary. Every line of cut.txt and every 105/106
# record against box intersections and trilinear weights computed by the script (integers exactly, reals at the
# measured agreement x 100), the orders of the file, scripts/check-cut.py on both (and failing on a copy with one
# open face vector scaled by 1.001), the same bc.txt and cut.txt at 4 threads as at 1, and the same cut file for a
# gas and a condensed-dispersed phase on both blocks.
add_test(
    NAME    IG-cut-known-answer
    COMMAND python3 -B check_cut_kat.py ${CMAKE_SOURCE_DIR}/ATLAS.sh
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/BCB/IG-cut-known-answer"
)
set_tests_properties(IG-cut-known-answer PROPERTIES
    LABELS      "BCB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- BCB : IG-cut-geometries (a rotated box, a wedge and a sheared block cut through BCB) -------------------------
# check_cut_geometries.py writes three pairs with the maps of cut-geometry: the counts of cut and retired cells,
# pieces and groups are cut-geometry's, the PAIRS ratio its closed form (1e-6), the finer block owns, and
# scripts/check-cut.py passes on the written files (closure, open volumes, merging, 24-tetrahedron centroids, donors).
add_test(
    NAME    IG-cut-geometries
    COMMAND python3 -B check_cut_geometries.py ${CMAKE_SOURCE_DIR}/ATLAS.sh
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/BCB/IG-cut-geometries"
)
set_tests_properties(IG-cut-geometries PROPERTIES
    LABELS      "BCB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- BCB : IG-cut-refusals (the overlaps BCB refuses to cut, and two it cuts) ------------------------------------
# check_cut_refusals.py writes one deck per refusal (grid levels, BC-chimera off, one block, chimera beside the cut,
# phases, a coarse block inside a fine one, a narrow overlap, three blocks, faces inside the overlap, a facelet in no
# block, a face partly outside the owner, chained pairs sharing cells): exit status 1, the message, no bc.txt or
# cut.txt; and two decks cut to the end (a chimera face toward another phase, chained pairs three cells apart).
add_test(
    NAME    IG-cut-refusals
    COMMAND python3 -B check_cut_refusals.py ${CMAKE_SOURCE_DIR}/ATLAS.sh
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/BCB/IG-cut-refusals"
)
set_tests_properties(IG-cut-refusals PROPERTIES
    LABELS      "BCB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- BCB : IG-force-chimera (partial interface, BC-force-chimera) ------------
# A small fine block overlaps only a strip of a large coarse block. The large
# block's face and the small block's lateral faces are declared symmetry; with
# BC-force-chimera the facelets that actually see the other block become chimera
# and the remaining ones keep symmetry. Same numeric tolerance as IG-chimera.
add_test(
    NAME    IG-force-chimera
    COMMAND bash -c "rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh BCB && awk -v tol=1e-6 -f ${CMAKE_SOURCE_DIR}/test/numdiff.awk reference/bc.txt fromATLAStoSolver/bc.txt"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/BCB/IG-force-chimera"
)
set_tests_properties(IG-force-chimera PROPERTIES
    LABELS      "BCB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- BCB : mesh-p3d-3D -------------
# Without a path the mesh is searched as mesh.tec, mesh.p3d, mesh.szplt: a PLOT3D mesh alone, with three coordinates and
# three node planes (4 3 3), is read as a 3D mesh: bc.txt equals the one BCB writes for the same grid given as a Tecplot
# zone (same-grid.tec, run again in fromATLAStoSolver/tecplot).
add_test(
    NAME    mesh-p3d-3D
    COMMAND bash -c "rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh BCB && mkdir fromATLAStoSolver/tecplot && cp input.ini phase.txt fromATLAStoSolver/tecplot/ && cp same-grid.tec fromATLAStoSolver/tecplot/mesh.tec && cd fromATLAStoSolver/tecplot && ${CMAKE_SOURCE_DIR}/ATLAS.sh BCB && diff ../bc.txt fromATLAStoSolver/bc.txt"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/BCB/mesh-p3d-3D"
)
set_tests_properties(mesh-p3d-3D PROPERTIES
    LABELS      "BCB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- BCB : DP-basic (dispersed-phase inlets, distribution field) -------------
add_test(
    NAME    DP-basic
    COMMAND bash -c "rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh BCB && diff fromATLAStoSolver/drop-bc.txt reference/drop-bc.txt"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/BCB/DP-basic"
)
set_tests_properties(DP-basic PROPERTIES
    LABELS      "BCB;regression;tutorial"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- BCB : DP-multigrid (one dispersed BC file per grid level) -------------
# write_dp_bc used to ignore the level it was called with and always open
# <prefix>bc.txt, so a run with MG-levels > 1 rewrote that one file once per
# level: the fine table ended up replaced by the coarse one and padded with NULs
# to the old length. One file per level now, each with its own table, and every
# level carries the three (material, population) copies this phase has.
add_test(
    NAME    DP-multigrid
    COMMAND bash -c "${CMAKE_SOURCE_DIR}/ATLAS.sh BCB && python3 ${CMAKE_SOURCE_DIR}/scripts/check-bc.py --dispersed fromATLAStoSolver/drop-bc.txt fromATLAStoSolver/drop-bc2.txt fromATLAStoSolver/drop-bc3.txt && diff fromATLAStoSolver/drop-bc.txt reference/drop-bc.txt && diff fromATLAStoSolver/drop-bc2.txt reference/drop-bc2.txt && diff fromATLAStoSolver/drop-bc3.txt reference/drop-bc3.txt"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/BCB/DP-multigrid"
)
set_tests_properties(DP-multigrid PROPERTIES
    LABELS      "BCB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- BCB : DP-population-list (a per-population key: one value per (material, population)) --------
# DP-multigrid's phase (alumina 2 populations, water 1) on one level: drop-Tp and drop-dp list the three
# pairs in phase-file order, the other keys are scalars and reach every copy of the table.
add_test(
    NAME    DP-population-list
    COMMAND bash -c "rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh BCB && python3 ${CMAKE_SOURCE_DIR}/scripts/check-bc.py --dispersed fromATLAStoSolver/drop-bc.txt && diff fromATLAStoSolver/drop-bc.txt reference/drop-bc.txt"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/BCB/DP-population-list"
)
set_tests_properties(DP-population-list PROPERTIES
    LABELS      "BCB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- BCB : DP-population-count (any count other than 1 or one per pair is refused) ----------------
# drop-Tp gives two values for three (material, population) pairs: BCB must stop with exit 1.
add_test(
    NAME    DP-population-count
    COMMAND bash -c "set -o pipefail && rm -rf fromATLAStoSolver && ! ${CMAKE_SOURCE_DIR}/ATLAS.sh BCB 2>&1 | tee bcb.log && grep -q 'drop-Tp: 2 value(s) for 3 (material, population) pairs' bcb.log"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/BCB/DP-population-count"
)
set_tests_properties(DP-population-count PROPERTIES
    LABELS      "BCB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- BCB : DP-population-forms (the per-population reader's value forms) --------------------------
# DP-population-list with drop-Tp = 450, 460, 470, drop-dp = 0.01/ 0.02, 0.03, and drop-gp = 3*345.0
# (one value for every pair): the per-population reader reads each token with list-directed input,
# so the BC file must be DP-population-list's.
add_test(
    NAME    DP-population-forms
    COMMAND bash -c "rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh BCB && diff fromATLAStoSolver/drop-bc.txt ../DP-population-list/reference/drop-bc.txt"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/BCB/DP-population-forms"
)
set_tests_properties(DP-population-forms PROPERTIES
    LABELS      "BCB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- ICB : IG+DP-population-forms (the same forms in an ICB block section) ------------------------
# krho = 0.20, 0.30, and dp = 2*20e-6: the particle fields must be those of krho = 0.20 0.30 and
# dp = 20e-6.
add_test(
    NAME    IG+DP-population-forms
    COMMAND bash -c "rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh ICB && mkdir fromATLAStoSolver/plain && mv fromATLAStoSolver/particles-ic.tec fromATLAStoSolver/plain/block.tec && ${CMAKE_SOURCE_DIR}/ATLAS.sh ICB --input forms.ini && cmp fromATLAStoSolver/particles-ic.tec fromATLAStoSolver/plain/block.tec"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/ICB/IG+DP-population-forms"
)
set_tests_properties(IG+DP-population-forms PROPERTIES
    LABELS      "ICB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- BCB : DP-logical-forms (logical values as FiNeR's get reads them) ----------------------------
# DP-population-list with the logical keys of [ATLAS-Parameters] written .true # ..., T ! ..., F and
# a TAB, false, (their defaults): FiNeR reads the first item of the value, so the BC file must be
# DP-population-list's. chimera/ is IG-chimera's deck with BC-chimera = T#note, a comment attached to
# a value that is not the default: its BC file must be IG-chimera's (same tolerance as IG-chimera).
# _run-strict: strict-keys is read before any key table, with the rule of every logical key: Tomato stops the tool
# with the message of that rule and no BC file; true and .false. give DP-population-list's BC file.
add_test(
    NAME    DP-logical-forms
    COMMAND bash -c "rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh BCB && diff fromATLAStoSolver/drop-bc.txt ../DP-population-list/reference/drop-bc.txt && cd chimera && rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh BCB && awk -v tol=1e-6 -f ${CMAKE_SOURCE_DIR}/test/numdiff.awk ../../IG-chimera/reference/bc.txt fromATLAStoSolver/bc.txt && cd .. && rm -rf _run-strict && mkdir _run-strict && cp input.ini mesh.tec drop-phase.txt _run-strict/ && cd _run-strict && sed -i 's/^strict-keys = .*/strict-keys = Tomato/' input.ini && out=$(${CMAKE_SOURCE_DIR}/ATLAS.sh BCB 2>&1 < /dev/null); rc=$?; echo \"$out\" | tail -n 1; test $rc -eq 1 && grep -q -F '[ERROR] key strict-keys of section [ATLAS-Parameters]: value Tomato is not a logical (T or F)' <<< \"$out\" && test ! -e fromATLAStoSolver/drop-bc.txt && sed -i 's/^strict-keys = .*/strict-keys = true/' input.ini && ${CMAKE_SOURCE_DIR}/ATLAS.sh BCB > /dev/null && diff fromATLAStoSolver/drop-bc.txt ../../DP-population-list/reference/drop-bc.txt && rm -rf fromATLAStoSolver && sed -i 's/^strict-keys = .*/strict-keys = .false./' input.ini && ${CMAKE_SOURCE_DIR}/ATLAS.sh BCB > /dev/null && diff fromATLAStoSolver/drop-bc.txt ../../DP-population-list/reference/drop-bc.txt"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/BCB/DP-logical-forms"
)
set_tests_properties(DP-logical-forms PROPERTIES
    LABELS      "BCB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- BCB : DP-z-variable-krho (z-profile krho file, phase-prefixed keys) -------------
add_test(
    NAME    DP-z-variable-krho
    COMMAND bash -c "rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh BCB && diff fromATLAStoSolver/drop-bc.txt reference/drop-bc.txt"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/BCB/DP-z-variable-krho"
)
set_tests_properties(DP-z-variable-krho PROPERTIES
    LABELS      "BCB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- BCB : IG+CD (gas + dispersed phase on one inlet) -------------
add_test(
    NAME    IG+CD
    COMMAND bash -c "rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh BCB && diff fromATLAStoSolver/gas-bc.txt reference/gas-bc.txt && diff fromATLAStoSolver/particles-bc.txt reference/particles-bc.txt"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/BCB/IG+CD"
)
set_tests_properties(IG+CD PROPERTIES
    LABELS      "BCB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- BCB : DP-tokens-tolerated (P3: key=value tokens on the material line) ----
# DP-basic with `modeling=lagrangian` on line 1 and `evaporation=CEM alpha-e=0.5`
# after `dummy 1` in drop-phase.txt (mesh.tec is a symlink to DP-basic's). The
# tokens are for the solvers: BCB must ignore them and write DP-basic's BC file.
add_test(
    NAME    DP-tokens-tolerated
    COMMAND bash -c "rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh BCB && diff fromATLAStoSolver/drop-bc.txt ../DP-basic/reference/drop-bc.txt"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/BCB/DP-tokens-tolerated"
)
set_tests_properties(DP-tokens-tolerated PROPERTIES
    LABELS      "BCB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- BCB : DP-bad-name (P3: a phase file name with two dashes is refused) ----
# `part-E-phase.txt` used to overrun ORION's parse(). `!` inverts BCB's status
# (pipefail carries it through tee) and the grep pins the reason, so a crash or
# an unrelated abort still fails the test; WILL_FAIL would accept any failure.
add_test(
    NAME    DP-bad-name
    COMMAND bash -c "set -o pipefail && rm -rf fromATLAStoSolver && ! ${CMAKE_SOURCE_DIR}/ATLAS.sh BCB 2>&1 | tee bcb.log && grep -q 'must contain at most one' bcb.log"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/BCB/DP-bad-name"
)
set_tests_properties(DP-bad-name PROPERTIES
    LABELS      "BCB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- BCB : DP-substring-names (P5: nested phase names are refused) ----------
# `part` and `partL`: with substring matching a block associated to `part` was
# also written into partL-bc.txt. read_phase must now stop before any BC file
# is built; same expect-failure form as DP-bad-name.
add_test(
    NAME    DP-substring-names
    COMMAND bash -c "set -o pipefail && rm -rf fromATLAStoSolver && ! ${CMAKE_SOURCE_DIR}/ATLAS.sh BCB 2>&1 | tee bcb.log && grep -q 'is a substring of' bcb.log"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/BCB/DP-substring-names"
)
set_tests_properties(DP-substring-names PROPERTIES
    LABELS      "BCB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- BCB : DP-two-phases (two dispersed phases on the same faces, one slot each) ----
# partE and partL share every inlet; each <name>-bc.txt must carry ITS phase's ids
# and payloads. partE's 402 inlet has Tp = 2300 K: written as a number, not as the
# 'normal,' direction sentinel. At db4b213 both files were identical (last phase won).
add_test(
    NAME    DP-two-phases
    COMMAND bash -c "rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh BCB && diff fromATLAStoSolver/partE-bc.txt reference/partE-bc.txt && diff fromATLAStoSolver/partL-bc.txt reference/partL-bc.txt"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/BCB/DP-two-phases"
)
set_tests_properties(DP-two-phases PROPERTIES
    LABELS      "BCB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- BCB : DP-mixture-401 (the mixture rule of the 401 inlet across the dispersed phases of a cell) -------------
# DP-two-phases' mesh, partE and partL and a third phase partG on [injCH4]: partE krho 0.2 and partL krho 0.3 (401),
# partG gp 7.0 (402): the 401 records carry krho/(1 - krho_tot), 0.4 and 0.6, and G = 7.0 after ds; partG's 402
# carries gp and no G; [injOX], no key of any phase: 401 with 0 and G 0 (check_mix.py). _run-sum: partE 0.6 and
# partL 0.5 (a sum of 1.1) stop BCB; _run-neg: partE -0.1 stops BCB.
add_test(
    NAME    DP-mixture-401
    COMMAND bash -c "rm -rf fromATLAStoSolver _run-sum _run-neg && ${CMAKE_SOURCE_DIR}/ATLAS.sh BCB && python3 -B check_mix.py fromATLAStoSolver/partE-bc.txt fromATLAStoSolver/partL-bc.txt fromATLAStoSolver/partG-bc.txt && mkdir _run-sum && cp input.ini mesh.tec partE-phase.txt partL-phase.txt partG-phase.txt _run-sum/ && cd _run-sum && sed -i 's/^partE-krho = 0.20$/partE-krho = 0.60/; s/^partL-krho = 0.30$/partL-krho = 0.50/' input.ini && { out=$(${CMAKE_SOURCE_DIR}/ATLAS.sh BCB 2>&1 < /dev/null); test $? -eq 1; } && grep -q -F '[ERROR] section [injCH4] (inlet of the dispersed phases, BC 401): the krho of the dispersed phases of the cell sum to 1.10000E+00' <<< \"$out\" && test ! -e fromATLAStoSolver/partE-bc.txt && cd .. && mkdir _run-neg && cp input.ini mesh.tec partE-phase.txt partL-phase.txt partG-phase.txt _run-neg/ && cd _run-neg && sed -i 's/^partE-krho = 0.20$/partE-krho = -0.10/' input.ini && { out=$(${CMAKE_SOURCE_DIR}/ATLAS.sh BCB 2>&1 < /dev/null); test $? -eq 1; } && grep -q -F '[ERROR] section [injCH4] (inlet of the dispersed phases, BC 401): a negative krho of the dispersed phase partE' <<< \"$out\""
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/BCB/DP-mixture-401"
)
set_tests_properties(DP-mixture-401 PROPERTIES
    LABELS      "BCB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- BCB : DP-injection-delta (the acceleration length delta: records 411 and 413) ----------------------------
# DP-basic's mesh and phase: krho and delta 2.3 cm, no kV -> 411 with 2.3e-2 m in field 2 (10 fields); gp, Tp and
# delta 0.5 cm, no speed -> 413 with 0.5e-2 m in field 2 (9 fields). run.sh: delta absent and delta 0 give the same
# 401/403 file, identical to the 411/413 one but code and field 2; kV given as well (delta overrides kV) refused,
# one WARNING with strict-keys = false; a 402 ignores delta in silence; a negative or non-finite delta refused;
# populations/: one delta per (material, population) pair, 0 for one pair refused / one WARNING (403 with kV);
# DP-mixture-401's deck: 411 counts in krho_tot, 413 in G; DP-gsi-grain-flow's deck: the grain writes 411 and its
# gas-bc.txt is unchanged (411 counts in the grain's gas flow). check_delta.py reads the records, check-bc.py the files.
add_test(
    NAME    DP-injection-delta
    COMMAND bash run.sh ${CMAKE_SOURCE_DIR}
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/BCB/DP-injection-delta"
)
set_tests_properties(DP-injection-delta PROPERTIES
    LABELS      "BCB;regression"
    TIMEOUT     600
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- BCB : DP-distribution-missing (a size-distribution file that does not exist) ----
# DP-basic with drop-sigmap = 0.0 and drop-distribution = ./missing-dist.txt on injCH4 (mesh.tec
# and drop-phase.txt are symlinks to DP-basic's). sigmap = 0 turns only a law name into Dirac, so
# the file is checked and BCB stops naming it and the reason; nothing is written. Same
# expect-failure form as DP-bad-name.
add_test(
    NAME    DP-distribution-missing
    COMMAND bash -c "set -o pipefail && rm -rf fromATLAStoSolver && ! ${CMAKE_SOURCE_DIR}/ATLAS.sh BCB 2>&1 | tee bcb.log && grep -q -F '[ERROR] invalid \"distribution\"' bcb.log && grep -q -F '\"./missing-dist.txt\"' bcb.log && grep -q -F 'no such file' bcb.log && test ! -e fromATLAStoSolver/drop-bc.txt"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/BCB/DP-distribution-missing"
)
set_tests_properties(DP-distribution-missing PROPERTIES
    LABELS      "BCB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- BCB : DP-distribution-long-path (a 40-character path, kept with sigmap = 0) ----
# DP-basic with drop-sigmap = 0.0 and drop-distribution = INPUT/size-dist-radius-mass-fraction.txt
# (40 characters) on injCH4: the BC file is DP-basic's with 0 in column 7 and that path in column 8
# of the 401 records. A path longer than 32 characters used to be cut, and sigmap = 0 replaced a
# file by Dirac.
add_test(
    NAME    DP-distribution-long-path
    COMMAND bash -c "rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh BCB && sed 's#5[.]0000000000000000E-01 [.]/size-dist[.]txt#0.0000000000000000E+00 INPUT/size-dist-radius-mass-fraction.txt#' ../DP-basic/reference/drop-bc.txt | diff - fromATLAStoSolver/drop-bc.txt"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/BCB/DP-distribution-long-path"
)
set_tests_properties(DP-distribution-long-path PROPERTIES
    LABELS      "BCB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- BCB : DP-chimera (the chimera payload in a dispersed-phase file) -------------
# Two blocks of a planar half-annulus overlap through block 1's face 4 and block 2's face 3; the other faces of
# the input are symmetries (the k faces are written 200: the slab's first node column lies on y = 0, and BCB
# reads it as an axisymmetric wedge). The reference is BCB's own product, a regression witness; volume
# fractions of sliver contacts: the numeric tolerance of IG-chimera.
add_test(
    NAME    DP-chimera
    COMMAND bash -c "rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh BCB && awk -v tol=1e-6 -f ${CMAKE_SOURCE_DIR}/test/numdiff.awk reference/bc.txt fromATLAStoSolver/bc.txt"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/BCB/DP-chimera"
)
set_tests_properties(DP-chimera PROPERTIES
    LABELS      "BCB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- BCB : DP-chimera-pure2D (the chimera search on a pure-2D mesh) ---------------
# DP-chimera's mesh as one node plane (make_mesh.py; pure 2D, a layer of unit depth inside ATLAS): five-integer
# headers, four faces, and on every 102 facelet the donors and volume fractions of the single-layer deck, an
# independent oracle (a volume fraction is a ratio of volumes of one receiver: the depth cancels). The search
# reads the receiver's cell volume, which a pure-2D block must therefore have.
add_test(
    NAME    DP-chimera-pure2D
    COMMAND bash -c "rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh BCB && python3 -B check_pure2d.py fromATLAStoSolver/bc.txt ../DP-chimera/reference/bc.txt"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/BCB/DP-chimera-pure2D"
)
set_tests_properties(DP-chimera-pure2D PROPERTIES
    LABELS      "BCB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- BCB : DP-axis-override (dispersed phase let out through the axis) -------------
# 2Daxi nozzle (IG+CD's mesh). [ax] type = axisymmetric + partL-type = outlet:
# gas-bc.txt keeps 200 on the axis face 3, partL-bc.txt carries 400 there; the
# auto-tagged wedge faces 5/6 stay 200 in both. Without the override both files carry 200.
add_test(
    NAME    DP-axis-override
    COMMAND bash -c "rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh BCB && diff fromATLAStoSolver/gas-bc.txt reference/gas-bc.txt && diff fromATLAStoSolver/partL-bc.txt reference/partL-bc.txt"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/BCB/DP-axis-override"
)
set_tests_properties(DP-axis-override PROPERTIES
    LABELS      "BCB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- BCB : DP-axis-symmetry (dispersed phase mirrored at the axis) -------------
# Same mesh as DP-axis-override. [ax] type = axisymmetric + partL-type = symmetry:
# gas-bc.txt keeps 200 on the axis face 3, partL-bc.txt carries 300 there (no payload);
# the auto-tagged wedge faces 5/6 stay 200 in both.
add_test(
    NAME    DP-axis-symmetry
    COMMAND bash -c "rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh BCB && diff fromATLAStoSolver/gas-bc.txt reference/gas-bc.txt && diff fromATLAStoSolver/partL-bc.txt reference/partL-bc.txt"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/BCB/DP-axis-symmetry"
)
set_tests_properties(DP-axis-symmetry PROPERTIES
    LABELS      "BCB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- BCB : DP-axis-refused (any other axis override word is refused) ----------
# [ax] partL-type = wall must stop BCB with exit 1; the grep pins the message naming
# both accepted words. Same expect-failure form as DP-bad-name.
add_test(
    NAME    DP-axis-refused
    COMMAND bash -c "set -o pipefail && rm -rf fromATLAStoSolver && ! ${CMAKE_SOURCE_DIR}/ATLAS.sh BCB 2>&1 | tee bcb.log && grep -q 'or .symmetry. is allowed' bcb.log"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/BCB/DP-axis-refused"
)
set_tests_properties(DP-axis-refused PROPERTIES
    LABELS      "BCB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- BCB : DP-gsi-manifold (a dispersed phase on the faces of the 500 family) ----------
# IG-ablation's mesh with a gas phase and a dispersed phase (drop): faces 1 and 2 the two sides of a manifold, faces 3
# and 4 one patch per gsi variant (502 with and without drop's inlet keys, 503, 504, 505, 506 the pyrolysing
# ablator on the table MX4926 of gas-pyrolysis.dat). drop-bc.txt
# carries 300 on the manifold and on every gsi patch but the grain that gives drop's keys, which injects drop as an
# inlet does (401). gas-bc.txt is the fluid's file without drop -- what the BCB of 3fc73f4 writes for the deck
# without drop and its keys (with drop that BCB stopped on the manifold, allocating its record twice) but for the
# 502 records, mdot_ref n pRef Taf mode and the mass fractions (that BCB wrote Taf a n pRef rhoGrain SF and the mass
# fractions): mdot_ref the propellant mass flux a*rhoGrain*SF (that BCB wrote a), times 1 - 0.2 on the grain with
# drop's keys, mode 1: computed, compared at 1e-12. check_codes.py pins the codes per face and patch, that field,
# the mode and the length of the 502 line, and the 401 payload, independently of the references.
add_test(
    NAME    DP-gsi-manifold
    COMMAND bash -c "rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh BCB && awk -v tol=1e-12 -f ${CMAKE_SOURCE_DIR}/test/numdiff.awk reference/gas-bc.txt fromATLAStoSolver/gas-bc.txt && diff fromATLAStoSolver/drop-bc.txt reference/drop-bc.txt && python3 -B check_codes.py fromATLAStoSolver/gas-bc.txt fromATLAStoSolver/drop-bc.txt"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/BCB/DP-gsi-manifold"
)
set_tests_properties(DP-gsi-manifold PROPERTIES
    LABELS      "BCB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- BCB : DP-gsi-keys-refused (an inlet key of drop on a 500 face that does not inject it) ----------
# DP-gsi-manifold's deck with drop-krho in its surface-reactions patch [abl] (505): exit 1, the message naming the
# key, the section, the BC and the face's role for drop, no drop-bc.txt. _run-lenient: strict-keys = false, one
# WARNING for the twelve cells of the patch, the files of DP-gsi-manifold. _run-manifold: the key in [man] (501)
# instead, refused alike.
add_test(
    NAME    DP-gsi-keys-refused
    COMMAND bash -c "rm -rf fromATLAStoSolver _run-lenient _run-manifold && out=$(${CMAKE_SOURCE_DIR}/ATLAS.sh BCB 2>&1 < /dev/null); rc=$?; echo \"$out\" | tail -n 1; test $rc -eq 1 && grep -q -F '[ERROR] key drop-krho of section [abl]: not honoured by BC 505 (gsi)' <<< \"$out\" && test ! -e fromATLAStoSolver/drop-bc.txt && mkdir _run-lenient && cp input.ini mesh.tec gas-phase.txt drop-phase.txt gas-pyrolysis.dat _run-lenient/ && cd _run-lenient && sed -i 's/^strict-keys = .*/strict-keys = false/' input.ini && out=$(${CMAKE_SOURCE_DIR}/ATLAS.sh BCB 2>&1 < /dev/null) && test $(grep -c -F '[WARNING] key drop-krho of section [abl]: not honoured by BC 505 (gsi)' <<< \"$out\") -eq 1 && diff fromATLAStoSolver/drop-bc.txt ../../DP-gsi-manifold/reference/drop-bc.txt && awk -v tol=1e-12 -f ${CMAKE_SOURCE_DIR}/test/numdiff.awk ../../DP-gsi-manifold/reference/gas-bc.txt fromATLAStoSolver/gas-bc.txt && cd .. && mkdir _run-manifold && cp input.ini mesh.tec gas-phase.txt drop-phase.txt gas-pyrolysis.dat _run-manifold/ && cd _run-manifold && sed -i -e '/^drop-krho         = 0.2$/d' -e 's/^inlet  = 1:1$/inlet  = 1:1\\ndrop-krho = 0.2/' input.ini && out=$(${CMAKE_SOURCE_DIR}/ATLAS.sh BCB 2>&1 < /dev/null); rc=$?; echo \"$out\" | tail -n 1; test $rc -eq 1 && grep -q -F '[ERROR] key drop-krho of section [man]: not honoured by BC 501 (manifold)' <<< \"$out\" && test ! -e fromATLAStoSolver/drop-bc.txt"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/BCB/DP-gsi-keys-refused"
)
set_tests_properties(DP-gsi-keys-refused PROPERTIES
    LABELS      "BCB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- BCB : manifold-groups (two manifolds, five faces: the 501 group records) ----------
# The three-block mesh of MDB/manifold-split. [turn] joins face 2 of block 1 (outlet) to face 1 of block 3 (inlet)
# with K, rf, mdot-ratio, p0-ratio and dh0 given; [merge] joins two outlets (face 2 of blocks 2 and 3) to one inlet
# (face 1 of block 1) at the defaults. Every record of a group carries the group id, the role of its face (1 outlet,
# 2 inlet) and the five parameters: check_manifold.py pins them per face independently of the reference;
# reference/bc.txt is the whole file (numdiff 1e-12).
add_test(
    NAME    manifold-groups
    COMMAND bash -c "rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh BCB && python3 ${CMAKE_SOURCE_DIR}/scripts/check-bc.py fromATLAStoSolver/bc.txt && python3 -B check_manifold.py fromATLAStoSolver/bc.txt && awk -v tol=1e-12 -f ${CMAKE_SOURCE_DIR}/test/numdiff.awk reference/bc.txt fromATLAStoSolver/bc.txt"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/BCB/manifold-groups"
)
set_tests_properties(manifold-groups PROPERTIES
    LABELS      "BCB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- BCB : manifold-refused (the bad forms of a manifold section) ----------
# manifold-groups' deck edited into one bad form at a time (variants.txt): a face naming a section that lists it in
# neither role, a listed face that does not name the section, a face in both lists, a missing list, a pair that is
# not block:face, a face outside 1-6, K < 0, rf outside (0, 1]. Each stops BCB with exit 1 and the message of
# variants.txt, and writes nothing.
add_test(
    NAME    manifold-refused
    COMMAND bash run.sh ${CMAKE_SOURCE_DIR}
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/BCB/manifold-refused"
)
set_tests_properties(manifold-refused PROPERTIES
    LABELS      "BCB;regression"
    TIMEOUT     600
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- BCB : DP-gsi-grain-flow (the gas flow of a grain shared with the dispersed phases) ----------
# IG-ablation's mesh with its gas phase and two dispersed phases, drop (one pair) and ash (DP-population-list's
# phase file: three (material, population) pairs). The gas of a solid-propellant grain (502) takes the flow left by
# every pair of every phase entering through it: the record's propellant mass flux a*rhoGrain*SF (0.0052 x 1750 x SF)
# times 1 - krho_tot, 0.8 with drop alone (face 3), 0.63 with drop and ash's 0.05 0.1 0.02 on a grain of SF 1.25
# (face 4). Both grains are walls (grain-wall = T). check_flows.py checks that field, the rest of the 502 line (n pRef
# Taf, mode 1, the mass fractions, no turbulence variable) and the 401 records of both phases, one krho per copy of
# ash's table.
# _run-full: ash's krho raised to a krho_tot of 1.1, refused, no file; _run-gp: drop-gp (a mass flux, BC 403) on
# the grain, refused, no file; _run-inflow: grain-wall = T dropped (an inlet, the default) and nuTilde in both grains:
# mode 2 and nuTilde after the mass fractions, the same mass fluxes; _run-inflow-a0: an inflow grain with a = 0,
# refused, no file; _run-grain-bc: grain-bc = wall, the string key grain-wall replaced, in [grain-drop]: refused as
# an unknown key (strict-keys = T, the default) whose hint names grain-wall, no file.
add_test(
    NAME    DP-gsi-grain-flow
    COMMAND bash -c "rm -rf fromATLAStoSolver _run-full _run-gp _run-inflow _run-inflow-a0 _run-grain-bc && ${CMAKE_SOURCE_DIR}/ATLAS.sh BCB && python3 -B check_flows.py fromATLAStoSolver/gas-bc.txt fromATLAStoSolver/drop-bc.txt fromATLAStoSolver/ash-bc.txt && mkdir _run-full && cp input.ini mesh.tec gas-phase.txt drop-phase.txt ash-phase.txt _run-full/ && cd _run-full && sed -i 's/^ash-krho  = 0.05 0.1 0.02$/ash-krho  = 0.4 0.3 0.2/' input.ini && out=$(${CMAKE_SOURCE_DIR}/ATLAS.sh BCB 2>&1 < /dev/null); rc=$?; echo \"$out\" | tail -n 1; test $rc -eq 1 && grep -q -F '[ERROR] section [grain-both] (gsi, BC 502): the dispersed phases entering the grain take krho = 1.10000E+00' <<< \"$out\" && test ! -e fromATLAStoSolver/gas-bc.txt && cd .. && mkdir _run-gp && cp input.ini mesh.tec gas-phase.txt drop-phase.txt ash-phase.txt _run-gp/ && cd _run-gp && sed -i '0,/^drop-krho = 0.2$/s//drop-gp   = 10.0/' input.ini && out=$(${CMAKE_SOURCE_DIR}/ATLAS.sh BCB 2>&1 < /dev/null); rc=$?; echo \"$out\" | tail -n 1; test $rc -eq 1 && grep -q -F '[ERROR] key drop-gp of section [grain-drop]: not honoured by BC 502 (gsi)' <<< \"$out\" && test ! -e fromATLAStoSolver/gas-bc.txt && cd .. && mkdir _run-inflow && cp input.ini mesh.tec gas-phase.txt drop-phase.txt ash-phase.txt _run-inflow/ && cd _run-inflow && sed -i -e '/^grain-wall = T$/d' -e 's/^rhoGrain  = 1750.0$/rhoGrain  = 1750.0\\nnuTilde   = 1.5e-5/' input.ini && ${CMAKE_SOURCE_DIR}/ATLAS.sh BCB && python3 -B ../check_flows.py fromATLAStoSolver/gas-bc.txt fromATLAStoSolver/drop-bc.txt fromATLAStoSolver/ash-bc.txt --inflow 1.5e-5 && cd .. && mkdir _run-inflow-a0 && cp _run-inflow/input.ini mesh.tec gas-phase.txt drop-phase.txt ash-phase.txt _run-inflow-a0/ && cd _run-inflow-a0 && sed -i '0,/^a         = 0.0052$/s//a         = 0.0/' input.ini && out=$(${CMAKE_SOURCE_DIR}/ATLAS.sh BCB 2>&1 < /dev/null); rc=$?; echo \"$out\" | tail -n 1; test $rc -eq 1 && grep -q -F '[ERROR] section [grain-drop] (gsi, BC 502): an inlet grain (grain-wall = F, the default) needs a burn rate a > 0' <<< \"$out\" && test ! -e fromATLAStoSolver/gas-bc.txt && cd .. && mkdir _run-grain-bc && cp input.ini mesh.tec gas-phase.txt drop-phase.txt ash-phase.txt _run-grain-bc/ && cd _run-grain-bc && sed -i '0,/^grain-wall = T$/s//grain-bc  = wall/' input.ini && out=$(${CMAKE_SOURCE_DIR}/ATLAS.sh BCB 2>&1 < /dev/null); rc=$?; echo \"$out\" | tail -n 1; test $rc -eq 1 && grep -q -F '[ERROR] key grain-bc of section [grain-drop]: unknown key' <<< \"$out\" && grep -q -F 'was replaced by the logical grain-wall: T a wall (mode 1), F (default) an inlet (mode 2)' <<< \"$out\" && test ! -e fromATLAStoSolver/gas-bc.txt"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/BCB/DP-gsi-grain-flow"
)
set_tests_properties(DP-gsi-grain-flow PROPERTIES
    LABELS      "BCB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- BCB : IG-plate-keys -------------
# IG-multipatch-file's injector plate with its two plate keys written out (full-plate = F, z-hydra = 1.0, the
# defaults): the plate mapping reads them, so the deck passes the key check and writes the same bc.txt.
add_test(
    NAME    IG-plate-keys
    COMMAND bash -c "rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh BCB && diff fromATLAStoSolver/bc.txt ../IG-multipatch-file/reference/bc.txt"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/BCB/IG-plate-keys"
)
set_tests_properties(IG-plate-keys PROPERTIES
    LABELS      "BCB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- BCB : IG-renamed-keys-lenient -------------
# Keys of older decks (rt, renamed g; force-connect, now BC-force-connect in [ATLAS-Parameters]) are unknown
# keys like any other: with strict-keys = false one WARNING each, whose hint names the current key, and the
# deck is written as without them.
add_test(
    NAME    IG-renamed-keys-lenient
    COMMAND bash -c "rm -rf fromATLAStoSolver; out=$(${CMAKE_SOURCE_DIR}/ATLAS.sh BCB 2>&1) && grep -q -F \"[WARNING] key rt of section [noz]: unknown key (key 'rt' was renamed 'g'\" <<< \"$out\" && grep -q -F '[WARNING] key force-connect of section [ATLAS-Parameters]: unknown key (the option is BC-force-connect' <<< \"$out\" && diff fromATLAStoSolver/bc.txt reference/bc.txt"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/BCB/IG-renamed-keys-lenient"
)
set_tests_properties(IG-renamed-keys-lenient PROPERTIES
    LABELS      "BCB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- BCB : IG-value-not-a-number (a value with a trailing comment (T0 = 3400.0 ! K) stops BCB naming the key: it is not a number; nothing is written) -------------
add_test(
    NAME    IG-value-not-a-number
    COMMAND bash -c "rm -rf fromATLAStoSolver; out=$(${CMAKE_SOURCE_DIR}/ATLAS.sh BCB 2>&1 < /dev/null); rc=$?; echo \"$out\" | tail -n 3; test $rc -eq 1 && grep -q -F '[ERROR] key T0 of section [noz]: value 3400.0 ! K is not a number' <<< \"$out\" && test ! -e fromATLAStoSolver/bc.txt"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/BCB/IG-value-not-a-number"
)
set_tests_properties(IG-value-not-a-number PROPERTIES
    LABELS      "BCB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- BCB : DP-phase-type-refused (<phase>-type outside an axisymmetric face) -------------
# DP-axis-override's deck with partL-type = outlet also on the wall [noz]. Only a dispersed
# phase on a face of type axisymmetric reads the key, so BCB stops (strict-keys) instead of
# ignoring it. `!` inverts BCB's status and the grep pins the reason, as in DP-bad-name.
add_test(
    NAME    DP-phase-type-refused
    COMMAND bash -c "set -o pipefail && rm -rf fromATLAStoSolver && ! ${CMAKE_SOURCE_DIR}/ATLAS.sh BCB 2>&1 | tee bcb.log && grep -q -F '[ERROR] key partL-type of section [noz]: not honoured (type = wall)' bcb.log"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/BCB/DP-phase-type-refused"
)
set_tests_properties(DP-phase-type-refused PROPERTIES
    LABELS      "BCB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- BCB : IG-turbulence-boundary-weighted (a boundary takes the specific k, omega, nuTilde, which the solver weights with the density of the boundary state: the density-weighted rhoK on the Borda inlet of IG-borda-2D is an unknown key whose hint names k; nothing is written) -------------
add_test(
    NAME    IG-turbulence-boundary-weighted
    COMMAND bash -c "rm -rf _run-weighted && mkdir _run-weighted && cp input.ini mesh.tec phase.txt _run-weighted/ && cd _run-weighted && sed -i 's/^k = 1.5/rhoK = 1.5/' input.ini && out=$(${CMAKE_SOURCE_DIR}/ATLAS.sh BCB 2>&1 < /dev/null); rc=$?; echo \"$out\" | tail -n 2; test $rc -eq 1 && grep -q -F '[ERROR] key rhoK of section [injBorda]: unknown key (a boundary takes the specific k: the solver multiplies it by the density of the boundary state)' <<< \"$out\" && test ! -e fromATLAStoSolver/bc.txt"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/BCB/IG-borda-2D"
)
set_tests_properties(IG-turbulence-boundary-weighted PROPERTIES
    LABELS      "BCB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- BCB : IG-keys-documented -------------
# Documented keys that do not stop BCB under strict-keys: Ae_At = 0.0 and a1-a3 = 0.0 (their defaults, "not
# given") are silent; u on the inlet and p-time-file on the outlet are carried by no record: one WARNING each.
# bc.txt is the one of the same deck without these keys.
add_test(
    NAME    IG-keys-documented
    COMMAND bash -c "rm -rf fromATLAStoSolver; out=$(${CMAKE_SOURCE_DIR}/ATLAS.sh BCB 2>&1) && test $(grep -c -e '[[]WARNING[]] key' -e '[[]ERROR[]] key' <<< \"$out\") -eq 2 && grep -q -F '[WARNING] key u of section [noz]: no BC record carries' <<< \"$out\" && grep -q -F '[WARNING] key p-time-file of section [outflow]: no BC record carries' <<< \"$out\" && diff fromATLAStoSolver/bc.txt reference/bc.txt"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/BCB/IG-keys-documented"
)
set_tests_properties(IG-keys-documented PROPERTIES
    LABELS      "BCB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- BCB : IG-nozzle-arearatio -------------
# BC 420 from Ae_At = 2.5 on a calorically perfect gas (thermo.dat with a constant cp): psub, psup and g of the
# record (reference checked against the closed-form isentrope) in the solvers' order T0, p0, psub, psup, g, rf, massf.
add_test(
    NAME    IG-nozzle-arearatio
    COMMAND bash -c "rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh BCB && awk -v tol=1e-12 -f ${CMAKE_SOURCE_DIR}/test/numdiff.awk reference/bc.txt fromATLAStoSolver/bc.txt"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/BCB/IG-nozzle-arearatio"
)
set_tests_properties(IG-nozzle-arearatio PROPERTIES
    LABELS      "BCB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- BCB : IG-borda-2D -------------
# BC 421, the Borda choked injector read by Q2D only (2-D mesh), selected by a1-a3 = A1/A3 in (0, 1]: record
# T0, p0, A1/A3, rf, massf, no angle fields; the 2-D product passes the consistency check of scripts/check-bc.py.
add_test(
    NAME    IG-borda-2D
    COMMAND bash -c "rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh BCB && diff fromATLAStoSolver/bc.txt reference/bc.txt && python3 ${CMAKE_SOURCE_DIR}/scripts/check-bc.py fromATLAStoSolver/bc.txt | grep -q -F 'all 32 connection records reciprocal'"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/BCB/IG-borda-2D"
)
set_tests_properties(IG-borda-2D PROPERTIES
    LABELS      "BCB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- BCB : IG-inflow-405a -------------
# An inlet given mach, p0 and T0 is the supersonic 405 (it was written as 401): static T and p of the isentropic
# expansion on thermo.dat (constant cp; M = 2, T0 = 300 K, p0 = 1.013e5 Pa give T = 166.667 K, p = 12946.6 Pa).
# h0-first-node: a single-species inlet on its own N2 table, which starts at 100 K: h0 equal to the enthalpy of the
# first row gives T0 = 100 K, the bc.txt of T0 = 100, and neither warns, since the solvers' lookup reads the first
# row; an h0 below the first row stops BCB with its message.
add_test(
    NAME    IG-inflow-405a
    COMMAND bash -c "rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh BCB && awk -v tol=1e-12 -f ${CMAKE_SOURCE_DIR}/test/numdiff.awk reference/bc.txt fromATLAStoSolver/bc.txt && cd h0-first-node && { rm -rf fromATLAStoSolver t0 && out=$(${CMAKE_SOURCE_DIR}/ATLAS.sh BCB --input t0.ini 2>&1 < /dev/null) && mv fromATLAStoSolver t0 && out2=$(${CMAKE_SOURCE_DIR}/ATLAS.sh BCB --input h0.ini 2>&1 < /dev/null) && diff t0/bc.txt fromATLAStoSolver/bc.txt && rm -rf fromATLAStoSolver t0 || { echo \"$out\" | tail -n 2; echo \"$out2\" | tail -n 2; exit 1; }; ! grep -F 'lies outside the temperature range' <<< \"$out $out2\" || exit 1; out3=$(${CMAKE_SOURCE_DIR}/ATLAS.sh BCB --input below.ini 2>&1 < /dev/null); rc3=$?; echo \"$out3\" | tail -n 2; test $rc3 -eq 1 && grep -q -F '[ERROR] h0 = -2.06000E+05 J/kg lies outside the enthalpy range of thermo.dat: no T0 for it' <<< \"$out3\" && test ! -e fromATLAStoSolver/bc.txt; }"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/BCB/IG-inflow-405a"
)
set_tests_properties(IG-inflow-405a PROPERTIES
    LABELS      "BCB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- BCB : IG-composition-sum-refused (mass fractions of an inlet that sum to 0.99 stop BCB naming the section and the sum; nothing is written) -------------
add_test(
    NAME    IG-composition-sum-refused
    COMMAND bash -c "rm -rf fromATLAStoSolver; out=$(${CMAKE_SOURCE_DIR}/ATLAS.sh BCB 2>&1 < /dev/null); rc=$?; echo \"$out\" | tail -n 3; test $rc -eq 1 && grep -q -F '[ERROR] composition of section [injOX] (keys yO2 yCH4): the mass fractions sum to  9.90000E-01, they must sum to 1 within 1e-3' <<< \"$out\" && test ! -e fromATLAStoSolver/bc.txt"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/BCB/IG-composition-sum-refused"
)
set_tests_properties(IG-composition-sum-refused PROPERTIES
    LABELS      "BCB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- BCB : IG-nozzle-inlet-envelope-refused (a nozzle inlet (BC 420) with psup above psub stops BCB: the solvers need 0 < psup <= psub < p0; nothing is written) -------------
add_test(
    NAME    IG-nozzle-inlet-envelope-refused
    COMMAND bash -c "rm -rf fromATLAStoSolver; out=$(${CMAKE_SOURCE_DIR}/ATLAS.sh BCB 2>&1 < /dev/null); rc=$?; echo \"$out\" | tail -n 3; test $rc -eq 1 && grep -q -F '[ERROR] nozzle inlet (BC 420) requires 0 < psup <= psub < p0' <<< \"$out\" && test ! -e fromATLAStoSolver/bc.txt"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/BCB/IG-nozzle-inlet-envelope-refused"
)
set_tests_properties(IG-nozzle-inlet-envelope-refused PROPERTIES
    LABELS      "BCB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- BCB : IG-2D-inlet-408-refused (a normal-velocity inlet (BC 408) on a pure 2-D mesh stops BCB: Q2D, which reads 2-D meshes, does not implement BC 408; nothing is written) -------------
add_test(
    NAME    IG-2D-inlet-408-refused
    COMMAND bash -c "rm -rf fromATLAStoSolver; out=$(${CMAKE_SOURCE_DIR}/ATLAS.sh BCB 2>&1 < /dev/null); rc=$?; echo \"$out\" | tail -n 3; test $rc -eq 1 && grep -q -F '[ERROR] inflow (normal-velocity inlet, BC 408): a 2D mesh (x,y file) is read by Q2D, which does not implement BC 408' <<< \"$out\" && test ! -e fromATLAStoSolver/bc.txt"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/BCB/IG-2D-inlet-408-refused"
)
set_tests_properties(IG-2D-inlet-408-refused PROPERTIES
    LABELS      "BCB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- BCB : IG-2D-grain-inflow (a grain on a pure 2-D mesh, which Q2D reads, in both modes) -------------
# IG-2D-inlet-408-refused's mesh and phase, face 1 a solid-propellant grain (gsi) with nuTilde, an inlet by default:
# 502 on the three cells of face 1, mode 2 (mdot_ref = 0.0052 x 1750, n, pRef, Taf, 2, the mass fraction of O2,
# nuTilde), no WARNING of a zero turbulence band; _run-rsm: Rij and omega instead, the 5 bands of an inflow of Q2D
# (R11 R22 R33 R12 omega); _run-wall: grain-wall=.true. (a wall), mode 1, 6 fields, no turbulence variable although
# the deck gives nuTilde (check_2d.py); _run-wallF: grain-wall = .false. given, the default's record; _run-noturb:
# nrans = 1 in place of nuTilde, the band written as 0 with the WARNING of the inlets 401-404; _run-badlogic:
# grain-wall = si, refused (not a logical), no file.
add_test(
    NAME    IG-2D-grain-inflow
    COMMAND bash -c "rm -rf fromATLAStoSolver _run-rsm _run-wall _run-wallF _run-noturb _run-badlogic && out=$(${CMAKE_SOURCE_DIR}/ATLAS.sh BCB 2>&1) && ! grep -q -F 'written into the inlet record' <<< \"$out\" && python3 -B check_2d.py fromATLAStoSolver/bc.txt 2 1.5e-5 && mkdir _run-rsm && cp input.ini mesh.tec phase.txt _run-rsm/ && cd _run-rsm && sed -i 's/^nuTilde  = 1.5e-5$/Rij      = 1.0e-3\\nomega    = 1.0e3/' input.ini && ${CMAKE_SOURCE_DIR}/ATLAS.sh BCB && python3 -B ../check_2d.py fromATLAStoSolver/bc.txt 2 1e-3 1e-3 1e-3 1e-8 1e3 && cd .. && mkdir _run-wall && cp input.ini mesh.tec phase.txt _run-wall/ && cd _run-wall && sed -i 's/^rhoGrain = 1750.0$/rhoGrain = 1750.0\\ngrain-wall=.true./' input.ini && ${CMAKE_SOURCE_DIR}/ATLAS.sh BCB && python3 -B ../check_2d.py fromATLAStoSolver/bc.txt 1 && cd .. && mkdir _run-wallF && cp input.ini mesh.tec phase.txt _run-wallF/ && cd _run-wallF && sed -i 's/^rhoGrain = 1750.0$/rhoGrain = 1750.0\\ngrain-wall = .false./' input.ini && ${CMAKE_SOURCE_DIR}/ATLAS.sh BCB && python3 -B ../check_2d.py fromATLAStoSolver/bc.txt 2 1.5e-5 && cd .. && mkdir _run-noturb && cp input.ini mesh.tec phase.txt _run-noturb/ && cd _run-noturb && sed -i 's/^nuTilde  = 1.5e-5$/nrans    = 1/' input.ini && out=$(${CMAKE_SOURCE_DIR}/ATLAS.sh BCB 2>&1) && grep -q -F '[WARNING] grain (gsi, BC 502, inlet): nuTilde = 0 written into the inlet record under Spalart-Allmaras (nrans = 1)' <<< \"$out\" && python3 -B ../check_2d.py fromATLAStoSolver/bc.txt 2 0 && cd .. && mkdir _run-badlogic && cp input.ini mesh.tec phase.txt _run-badlogic/ && cd _run-badlogic && sed -i 's/^rhoGrain = 1750.0$/rhoGrain = 1750.0\\ngrain-wall = si/' input.ini && out=$(${CMAKE_SOURCE_DIR}/ATLAS.sh BCB 2>&1 < /dev/null); rc=$?; echo \"$out\" | tail -n 1; test $rc -eq 1 && grep -q -F '[ERROR] key grain-wall of section [grain]: value si is not a logical (T or F)' <<< \"$out\" && test ! -e fromATLAStoSolver/bc.txt"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/BCB/IG-2D-grain-inflow"
)
set_tests_properties(IG-2D-grain-inflow PROPERTIES
    LABELS      "BCB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- BCB : IG-grain-a-missing-refused (a solid-propellant grain without its burn rate coefficient a) -------------
# IG-2D-grain-inflow's mesh and phase, face 1 a grain (gsi) as a wall (grain-wall = T) without a: BCB stops naming
# the key and writes no bc.txt (the grain was written with a = 0, a surface that does not burn, in silence); _run-a0:
# the same deck with a = 0 given, that surface: 502 on the three cells of face 1, mdot_ref 0, mode 1 (check_mdot.py);
# _run-afile: no key a, an a-file along y (a.dat, a = 0.004 + 0.02 y) over the face: mdot_ref = 1750 a at the
# three cell centres, y = 0.025, 0.075, 0.125.
add_test(
    NAME    IG-grain-a-missing-refused
    COMMAND bash -c "rm -rf fromATLAStoSolver _run-a0 _run-afile; out=$(${CMAKE_SOURCE_DIR}/ATLAS.sh BCB 2>&1 < /dev/null); rc=$?; echo \"$out\" | tail -n 3; test $rc -eq 1 && grep -q -F '[ERROR] section [grain] (gsi, BC 502): no burn rate coefficient a (the key a or an a-file)' <<< \"$out\" && test ! -e fromATLAStoSolver/bc.txt && mkdir _run-a0 && cp input.ini mesh.tec phase.txt _run-a0/ && cd _run-a0 && sed -i 's/^n        = 0.35$/a        = 0.0\\nn        = 0.35/' input.ini && ${CMAKE_SOURCE_DIR}/ATLAS.sh BCB && python3 -B ../check_mdot.py fromATLAStoSolver/bc.txt 1 0 && cd .. && mkdir _run-afile && cp input.ini mesh.tec phase.txt a.dat _run-afile/ && cd _run-afile && echo 'direction = y' >> input.ini && echo 'a-file    = a.dat' >> input.ini && ${CMAKE_SOURCE_DIR}/ATLAS.sh BCB && python3 -B ../check_mdot.py fromATLAStoSolver/bc.txt 1 7.875 9.625 11.375"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/BCB/IG-grain-a-missing-refused"
)
set_tests_properties(IG-grain-a-missing-refused PROPERTIES
    LABELS      "BCB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- BCB : IG-force-connect-plate -------------
# Injection plate with holes, the designed use of BC-force-connect (default true): block 1 face 1 is declared
# inlet [plate]; the cells that coincide with the hole blocks 2 and 3 are written as connections (101, with the
# hole's cell and orientation, the facelet ids and connection lines upstream writes), the other cells keep the
# inlet. One LOG line for the face, no WARNING, no refusal.
add_test(
    NAME    IG-force-connect-plate
    COMMAND bash -c "rm -rf fromATLAStoSolver; out=$(${CMAKE_SOURCE_DIR}/ATLAS.sh BCB 2>&1) && grep -q -x -F -- ' [LOG] BC-force-connect: block 1 face 1: 5 cells connected to block(s) 2 3, 3 cells keep the declared BC [plate]' <<< \"$out\" && ! grep -q -F '[WARNING] BC-force-connect' <<< \"$out\" && diff fromATLAStoSolver/bc.txt reference/bc.txt"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/BCB/IG-force-connect-plate"
)
set_tests_properties(IG-force-connect-plate PROPERTIES
    LABELS      "BCB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- BCB : IG-time-file-long-name -------------
# A time-file name longer than 32 characters. With line-file BCB writes the series itself: file and record take
# the first 32 characters of the name (one LOG line), the mapping is unchanged. Without line-file (user-file.ini)
# the file is the user's and the solver would look for the truncated name: BCB stops, no bc.txt. The series
# carries 17 significant digits since ORION b020c4c, the last one compiler-dependent: compared with numdiff at 1e-12.
add_test(
    NAME    IG-time-file-long-name
    COMMAND bash -c "rm -rf fromATLAStoSolver mapped_with_a_very_long_name_ove; out=$(${CMAKE_SOURCE_DIR}/ATLAS.sh BCB 2>&1) && grep -q -F ' [LOG] time-file mapped_with_a_very_long_name_over_32_chars.tec (written from line-file strip.tec) is named mapped_with_a_very_long_name_ove' <<< \"$out\" && diff fromATLAStoSolver/bc.txt reference/bc.txt && awk -v tol=1e-12 -f ${CMAKE_SOURCE_DIR}/test/numdiff.awk reference/mapped_with_a_very_long_name_ove mapped_with_a_very_long_name_ove && rm -rf fromATLAStoSolver && ! ${CMAKE_SOURCE_DIR}/ATLAS.sh BCB --input user-file.ini > user-file.log 2>&1 && grep -q -F '[ERROR] key time-file: file name longer than 32 characters' user-file.log && test ! -e fromATLAStoSolver/bc.txt"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/BCB/IG-time-file-long-name"
)
set_tests_properties(IG-time-file-long-name PROPERTIES
    LABELS      "BCB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- BCB : IG-linefile-sector-axis -------------
# A line-file strip that covers a quarter of the lap, n-repeat = 4, mapped about the key axis x onto face 6 of an
# annulus about x, whose inward normal is -x: each face cell holds the closed-form law of the strip at 4 theta,
# the axial velocity of the record enters the domain (check-mapping.py computes both from mesh.tec and the law),
# and one INFO line names the axis and the normal. With axis = y (axis-y.ini), parallel to the face, BCB stops.
add_test(
    NAME    IG-linefile-sector-axis
    COMMAND bash -c "rm -rf fromATLAStoSolver mapped.tec; out=$(${CMAKE_SOURCE_DIR}/ATLAS.sh BCB 2>&1) && grep -q -x -F -- '[INFO] Block 1 face 6: line-file mapped about axis x, inward normal along -x: a positive axial velocity of the record enters the domain' <<< \"$out\" && python3 check-mapping.py && rm -rf fromATLAStoSolver mapped.tec && ! ${CMAKE_SOURCE_DIR}/ATLAS.sh BCB --input axis-y.ini > axis-y.log 2>&1 && grep -q -F 'the face is parallel to the y axis' axis-y.log && grep -q -F '[ERROR] face 6: not aligned with a Cartesian axis on any block' axis-y.log && test ! -e mapped.tec"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/BCB/IG-linefile-sector-axis"
)
set_tests_properties(IG-linefile-sector-axis PROPERTIES
    LABELS      "BCB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- BCB : IG-multipatch-410-linefile (a 410 inlet written from a line-file as the one patch of a multipatch face equals the same face declared directly; two patches run) -------------
add_test(
    NAME    IG-multipatch-410-linefile
    COMMAND bash -c "rm -rf fromATLAStoSolver single mapped.tec && ${CMAKE_SOURCE_DIR}/ATLAS.sh BCB --input single.ini && mkdir single && mv fromATLAStoSolver/bc.txt mapped.tec single/ && rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh BCB && diff single/bc.txt fromATLAStoSolver/bc.txt && diff single/mapped.tec mapped.tec && rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh BCB --input two-patches.ini"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/BCB/IG-multipatch-410-linefile"
)
set_tests_properties(IG-multipatch-410-linefile PROPERTIES
    LABELS      "BCB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- BCB : IG-ablation -------------
# BC 505 (ablation, surface reactions): the model id is written as an integer (MOSE reads it into an INTEGER);
# the exact diff is the only registered check of the 505 record.
add_test(
    NAME    IG-ablation
    COMMAND bash -c "rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh BCB && diff fromATLAStoSolver/bc.txt reference/bc.txt"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/BCB/IG-ablation"
)
set_tests_properties(IG-ablation PROPERTIES
    LABELS      "BCB;regression;tutorial"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- BCB : IG-carbon-phenolic -------------
# BC 506, the pyrolysing ablator (surface-reactions, pyrolysis-gas, phi, hv0, qrad, eps) on the mesh and phase of
# IG-ablation: the record pyro_id surf phi hv0 qrad eps, pyro_id 2 = the position of MX4926 in pyrolysis.dat. The
# reference is IG-ablation's bc.txt with 506 and that payload on the 50 cells of face 4 (exact diff).
add_test(
    NAME    IG-carbon-phenolic
    COMMAND bash -c "rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh BCB && diff fromATLAStoSolver/bc.txt reference/bc.txt"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/BCB/IG-carbon-phenolic"
)
set_tests_properties(IG-carbon-phenolic PROPERTIES
    LABELS      "BCB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- BCB : IG-carbon-phenolic-profile -------------
# The 506 wall with phi and hv0 from phi-file and hv0-file (linear in x): every record of face 4 holds the law at its
# cell centre (check_profile.py, 1e-9 relative).
add_test(
    NAME    IG-carbon-phenolic-profile
    COMMAND bash -c "rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh BCB && python3 -B check_profile.py fromATLAStoSolver/bc.txt"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/BCB/IG-carbon-phenolic-profile"
)
set_tests_properties(IG-carbon-phenolic-profile PROPERTIES
    LABELS      "BCB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- BCB : IG-carbon-phenolic-refused -------------
# The refusals of BC 506: the old pyrolysis-model + surface-reactions set, an unknown table, no table file, phi < 0,
# a phi-file below 0 at a cell, no hv0, a phi-file that does not reach the first cells: rc 1, the message, no bc.txt.
add_test(
    NAME    IG-carbon-phenolic-refused
    COMMAND bash run.sh ${CMAKE_SOURCE_DIR}/ATLAS.sh
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/BCB/IG-carbon-phenolic-refused"
)
set_tests_properties(IG-carbon-phenolic-refused PROPERTIES
    LABELS      "BCB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- BCB : IG-table-no-data -------------
# A T-file that exists but holds no row of two numbers (a header and a comment) is refused as a file without data
# rows, not reported as missing; no bc.txt.
add_test(
    NAME    IG-table-no-data
    COMMAND bash -c "rm -rf fromATLAStoSolver; if ${CMAKE_SOURCE_DIR}/ATLAS.sh BCB > bcb.log 2>&1; then cat bcb.log; false; else grep -q -F '[ERROR] BC file Twall.dat has no data row' bcb.log && ! grep -q -F 'BC file Twall.dat not found' bcb.log && test ! -e fromATLAStoSolver/bc.txt; fi"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/BCB/IG-table-no-data"
)
set_tests_properties(IG-table-no-data PROPERTIES
    LABELS      "BCB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- BCB : IG-multigrid-2D -------------
# MG-levels = 3 on a pure-2D mesh (9 x 5 nodes, X and Y): every coarse level stays pure 2D; bc2.txt and bc3.txt equal
# the bc.txt of the level meshes (every second and every fourth node) given directly.
add_test(
    NAME    IG-multigrid-2D
    COMMAND bash -c "rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh BCB && diff fromATLAStoSolver/bc.txt reference/bc.txt && diff fromATLAStoSolver/bc2.txt reference/bc2.txt && diff fromATLAStoSolver/bc3.txt reference/bc3.txt"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/BCB/IG-multigrid-2D"
)
set_tests_properties(IG-multigrid-2D PROPERTIES
    LABELS      "BCB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- BCB : BCB-direction-refused (a direction letter outside x, y, z, r, t, i, j, k (here X) stops BCB naming the key) -------------
add_test(
    NAME    BCB-direction-refused
    COMMAND bash -c "rm -rf _run-dir && mkdir _run-dir && cp *.ini *.tec *.txt *.dat _run-dir/ 2>/dev/null; cd _run-dir && out=$(${CMAKE_SOURCE_DIR}/ATLAS.sh BCB --input direction-X.ini 2>&1 < /dev/null); rc=$?; echo \"$out\" | tail -n 2; test $rc -eq 1 && grep -q -F 'key direction of section [isoth]: value X is not a direction' <<< \"$out\""
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/BCB/IG-xtheta-variable-T"
)
set_tests_properties(BCB-direction-refused PROPERTIES
    LABELS      "BCB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- BCB : SP-wall-305 (a solid wall with hconv, eps and Tref is written as BC 305) ----
# One solid block (IG-ablation's mesh, solid-bulk phase): face 4 gives hconv, eps and Tref and must be written as
# 305 with hconv, eps, Tref, the order in which FUSS reads that record; face 2 gives eps and Tref only and stays
# 304. check-walls.awk takes the values from input.ini and the counts from the mesh, not from a saved bc.txt.
# _run-none: [adiabatic] (the last section of input.ini) given q and T selects no solid-wall record: a WARNING names the section and the keys, and its
# faces (1, 3, 5, 6: 2070 records) are written with BC id 0, as upstream writes them; faces 4 and 2 keep 305 and 304.
add_test(
    NAME    SP-wall-305
    COMMAND bash -c "rm -rf fromATLAStoSolver _run-none && ${CMAKE_SOURCE_DIR}/ATLAS.sh BCB && awk -f check-walls.awk fromATLAStoSolver/bc.txt && mkdir _run-none && cp input.ini mesh.tec phase.txt check-walls.awk _run-none/ && cd _run-none && echo 'T    = 300.0' >> input.ini && out=$(${CMAKE_SOURCE_DIR}/ATLAS.sh BCB 2>&1) && grep -q -F '[WARNING] section [adiabatic] (solid wall): the keys given (q, T) select none of the records' <<< \"$out\" && awk -f check-walls.awk fromATLAStoSolver/bc.txt && test $(awk 'NF == 6 && $6 == 0' fromATLAStoSolver/bc.txt | wc -l) -eq 2070"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/BCB/SP-wall-305"
)
set_tests_properties(SP-wall-305 PROPERTIES
    LABELS      "BCB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- STB : x-variable -------------
add_test(
    NAME    x-variable
    COMMAND bash -c "rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh STB && diff fromATLAStoSolver/st.tec reference/st.tec"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/STB/x-variable"
)
set_tests_properties(x-variable PROPERTIES
    LABELS      "STB;regression;tutorial"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- STB : area-any-order -------------
# An x-areavariation profile whose rows are not in coordinate order: STB sorts the rows, the area law is that of the
# sorted profile.
add_test(
    NAME    area-any-order
    COMMAND bash -c "rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh STB && awk -v tol=1e-12 -f ${CMAKE_SOURCE_DIR}/test/numdiff.awk reference/block1_area.dat fromATLAStoSolver/block1_area.dat"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/STB/area-any-order"
)
set_tests_properties(area-any-order PROPERTIES
    LABELS      "STB;regression;tutorial"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- STB : qvol-direction-combined -------------
# A qvol profile with direction = xy: the profile is 1D and is read along x (the first letter by priority
# x > y > z > r > t) with a WARNING naming it; st.tec equals the one of the same deck with direction = x (run again in
# fromATLAStoSolver/x).
add_test(
    NAME    qvol-direction-combined
    COMMAND bash -c "rm -rf fromATLAStoSolver; out=$(${CMAKE_SOURCE_DIR}/ATLAS.sh STB 2>&1 < /dev/null); rc=$?; echo \"$out\" | tail -n 3; test $rc -eq 0 && grep -q -F \"direction = 'xy' combines letters: the qvol profile is 1D and is read along x\" <<< \"$out\" && mkdir fromATLAStoSolver/x && cp mesh.tec qvol.txt fromATLAStoSolver/x/ && sed 's/direction = xy/direction = x/' input.ini > fromATLAStoSolver/x/input.ini && cd fromATLAStoSolver/x && ${CMAKE_SOURCE_DIR}/ATLAS.sh STB && diff ../st.tec fromATLAStoSolver/st.tec"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/STB/qvol-direction-combined"
)
set_tests_properties(qvol-direction-combined PROPERTIES
    LABELS      "STB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- STB : qvol-3D-conservative -------------
# A qvol-file without direction is a 3D Tecplot field on another mesh, remapped conservatively: here two donor
# cells of 1 m3 along x (power 10 W and 30 W) over a receiver block of 3 x 2 x 2 cells of 0.125 m3 that covers
# half of the second donor cell. Every receiver cell takes the donor power in proportion to its overlap over the
# donor volume the receivers cover, so the second donor cell gives all its 30 W to the third receiver column:
# qvol 10, 10, 60 W/m3 and 40 W in all. The same field as a density (variable qvol, 10 and 30 W/m3 on 1 m3 cells)
# gives the same st.tec. Under qvol-remap = fraction the second donor cell gives the third column only the half of
# its power that the block covers (10, 10, 30 W/m3; 25 W). A two-column table without direction, a Tecplot field
# with direction, and a qvol-remap outside covered/fraction are refused naming the cause, and nothing is written.
add_test(
    NAME    qvol-3D-conservative
    COMMAND bash -c "rm -rf fromATLAStoSolver _run-density _run-fraction; out=$(${CMAKE_SOURCE_DIR}/ATLAS.sh STB --input table-refused.ini 2>&1 < /dev/null); rc=$?; echo \"$out\" | tail -n 2; test $rc -eq 1 && grep -q -F 'is not a Tecplot field' <<< \"$out\" && out=$(${CMAKE_SOURCE_DIR}/ATLAS.sh STB --input direction-refused.ini 2>&1 < /dev/null); rc=$?; echo \"$out\" | tail -n 2; test $rc -eq 1 && grep -q -F 'drop the direction key' <<< \"$out\" && out=$(${CMAKE_SOURCE_DIR}/ATLAS.sh STB --input remap-refused.ini 2>&1 < /dev/null); rc=$?; echo \"$out\" | tail -n 2; test $rc -eq 1 && grep -q -F 'qvol-remap' <<< \"$out\" && test ! -e fromATLAStoSolver/st.tec && ${CMAKE_SOURCE_DIR}/ATLAS.sh STB && awk -v tol=1e-12 -f ${CMAKE_SOURCE_DIR}/test/numdiff.awk reference/st.tec fromATLAStoSolver/st.tec && awk -v total=40 -v vcell=0.125 -f check_power.awk fromATLAStoSolver/st.tec && mkdir _run-density && cp mesh.tec qvol.tec density.ini _run-density/ && cd _run-density && ${CMAKE_SOURCE_DIR}/ATLAS.sh STB --input density.ini && awk -v tol=1e-12 -f ${CMAKE_SOURCE_DIR}/test/numdiff.awk ../reference/st.tec fromATLAStoSolver/st.tec && cd .. && rm -rf _run-fraction && mkdir _run-fraction && cp mesh.tec power.tec fraction.ini _run-fraction/ && cd _run-fraction && ${CMAKE_SOURCE_DIR}/ATLAS.sh STB --input fraction.ini && awk -v tol=1e-12 -f ${CMAKE_SOURCE_DIR}/test/numdiff.awk ../reference/st_fraction.tec fromATLAStoSolver/st.tec && awk -v total=25 -v vcell=0.125 -f ../check_power.awk fromATLAStoSolver/st.tec"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/STB/qvol-3D-conservative"
)
set_tests_properties(qvol-3D-conservative PROPERTIES
    LABELS      "STB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- common : cell-volume -------------
# compute_volume of src/common/grid.f90, which BCB (the chimera weights), ICB and STB (the 3D remap) share, against
# volumes the program computes itself: the trilinear volume of the solvers by a Gauss quadrature of the Jacobian on
# twisted cells and on a block of jittered nodes that must tile its box, closed forms on plane-faced cells, the same
# volumes on the mirrored (left-handed) block and none on a flat cell.
add_executable(cell_volume_check common/cell_volume_check.f90 ${CMAKE_SOURCE_DIR}/src/common/grid.f90)
target_link_libraries(cell_volume_check PRIVATE ORION)
if(USE_OPENMP)
  find_package(OpenMP REQUIRED COMPONENTS Fortran)
  target_link_libraries(cell_volume_check PRIVATE OpenMP::OpenMP_Fortran)
endif()
if(USE_TECIO)
  target_link_libraries(cell_volume_check PRIVATE -pthread)
endif()
# Linked by the Fortran driver, as the tools (src/CMakeLists.txt): ORION's TecIO is C++, and the C++ driver gives an
# Intel Fortran main program no entry point.
set_target_properties(cell_volume_check PROPERTIES
    LINKER_LANGUAGE Fortran
    Fortran_MODULE_DIRECTORY "${CMAKE_Fortran_MODULE_DIRECTORY}/cell_volume_check"
    RUNTIME_OUTPUT_DIRECTORY "${CMAKE_CURRENT_BINARY_DIR}")
target_include_directories(cell_volume_check BEFORE PRIVATE
    $<BUILD_INTERFACE:${CMAKE_Fortran_MODULE_DIRECTORY}/cell_volume_check>
    $<BUILD_INTERFACE:${CMAKE_Fortran_MODULE_DIRECTORY}>)
add_test(NAME cell-volume COMMAND cell_volume_check)
set_tests_properties(cell-volume PROPERTIES
    LABELS      "BCB;ICB;STB;regression"
    TIMEOUT     60
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- common : ghost-nodes -------------
# The ghost nodes of src/common/grid.f90 (extrapolate_nodes) on blocks whose coordinates are sums of one function of
# each index, where every ghost node of every face, edge and corner has a closed form: a uniform block, and a
# stretched and sheared one.
add_executable(ghost_node_check common/ghost_node_check.f90 ${CMAKE_SOURCE_DIR}/src/common/grid.f90)
target_link_libraries(ghost_node_check PRIVATE ORION)
if(USE_OPENMP)
  find_package(OpenMP REQUIRED COMPONENTS Fortran)
  target_link_libraries(ghost_node_check PRIVATE OpenMP::OpenMP_Fortran)
endif()
if(USE_TECIO)
  target_link_libraries(ghost_node_check PRIVATE -pthread)
endif()
set_target_properties(ghost_node_check PROPERTIES
    LINKER_LANGUAGE Fortran
    Fortran_MODULE_DIRECTORY "${CMAKE_Fortran_MODULE_DIRECTORY}/ghost_node_check"
    RUNTIME_OUTPUT_DIRECTORY "${CMAKE_CURRENT_BINARY_DIR}")
target_include_directories(ghost_node_check BEFORE PRIVATE
    $<BUILD_INTERFACE:${CMAKE_Fortran_MODULE_DIRECTORY}/ghost_node_check>
    $<BUILD_INTERFACE:${CMAKE_Fortran_MODULE_DIRECTORY}>)
add_test(NAME ghost-nodes COMMAND ghost_node_check)
set_tests_properties(ghost-nodes PROPERTIES
    LABELS      "BCB;ICB;STB;regression"
    TIMEOUT     60
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- common : cut-clip -------------
# The triangle clipping of src/common/geometry_intersection.f90 (triangles clipped by the 24 tetrahedra of a cell,
# with the rules of a point on a plane) and the 24-tetrahedron centroid of a cell, against closed forms: triangles
# in a cube, a face shared by two cells covered once, a cell cut 1e-6 of its size from a face, a one-cell wedge cut
# by another, the tie rule of a shared plane, a triangle on a face between two cells, flat tetrahedra, left-handed
# cells, a re-entrant cell, the first moment of a covered volume, the centroid and volume of four cells and of a
# flat one, a triangle that touches tetrahedra of a cell only along an edge. Each rule left out is shown to change a
# result.
add_executable(cut_clip_check common/cut_clip_check.f90 ${CMAKE_SOURCE_DIR}/src/common/geometry_intersection.f90)
target_link_libraries(cut_clip_check PRIVATE ORION)
if(USE_OPENMP)
  find_package(OpenMP REQUIRED COMPONENTS Fortran)
  target_link_libraries(cut_clip_check PRIVATE OpenMP::OpenMP_Fortran)
endif()
if(USE_TECIO)
  target_link_libraries(cut_clip_check PRIVATE -pthread)
endif()
set_target_properties(cut_clip_check PROPERTIES
    LINKER_LANGUAGE Fortran
    Fortran_MODULE_DIRECTORY "${CMAKE_Fortran_MODULE_DIRECTORY}/cut_clip_check"
    RUNTIME_OUTPUT_DIRECTORY "${CMAKE_CURRENT_BINARY_DIR}")
target_include_directories(cut_clip_check BEFORE PRIVATE
    $<BUILD_INTERFACE:${CMAKE_Fortran_MODULE_DIRECTORY}/cut_clip_check>
    $<BUILD_INTERFACE:${CMAKE_Fortran_MODULE_DIRECTORY}>)
add_test(NAME cut-clip COMMAND cut_clip_check)
set_tests_properties(cut-clip PROPERTIES
    LABELS      "BCB;regression"
    TIMEOUT     60
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- common : cut-geometry ---------
# One block cut by another (src/common/cut_overlap.f90): thirteen pairs (rotated, coarser and finer owner, warped,
# sheared against walls, axisymmetric wedges, faces on grid planes) with the exact numbers of cut and retired cells,
# pieces and merged groups, the closure of every cut cell, the volume balance and the donor weights; the donor rule
# of an owner near an edge of its ghost layer; a box pair against its closed form; the owner of an overlap
# thinner than half a cell of one block.
# A flat and an inverted cell of the cut block are refused (signed volume not above 1e-12 of the node-box diagonal
# cubed), naming the first such cell.
# The owner measure of G and of H on the thirteen pairs against the reference implementation (1e-6; 1e-4 for G on
# C0.03, whose reference decides membership on trilinear cells), and a tapered one-cell block measured by its node
# mean, not its centroid.
# A right-handed block whose node plane i = 0 is shrunk (its ghost nodes turned over) is cut as right-handed: the
# frame sign is that of its cells' signed volumes.
# The partner of every small cell the reference implementation merges with a score margin above 1e-6 (735 groups,
# test/common/cut_geometry_partners.txt, the program's argument), and two pairs where the partner's position decides:
# centroid against node mean, and the untouched centroid of two cut neighbours.
# The box pair also with G, and with H, numbered from z = 2 down (left-handed): the same closed form.
# On the three box pairs, every cell position, face and piece vector and centroid, piece sum and open volume against
# the box pair's closed forms.
# Aeq0 translated by 1e5 h (the snap and the round-off thresholds times ru = 1.4e3): the same numbers; a pair whose
# cells are too small for their coordinates (ru above 1e6) refused.
# One input per stop of the cut an input can reach (closure, covered volume, no partner, no donor for the owner's or
# the cut block's ghosts, a 106 face beyond the owner), each message compared whole.
add_executable(cut_geometry_check common/cut_geometry_check.f90 ${CMAKE_SOURCE_DIR}/src/common/grid.f90
    ${CMAKE_SOURCE_DIR}/src/common/geometry_intersection.f90 ${CMAKE_SOURCE_DIR}/src/common/cut_overlap.f90)
target_link_libraries(cut_geometry_check PRIVATE ORION)
if(USE_OPENMP)
  find_package(OpenMP REQUIRED COMPONENTS Fortran)
  target_link_libraries(cut_geometry_check PRIVATE OpenMP::OpenMP_Fortran)
endif()
if(USE_TECIO)
  target_link_libraries(cut_geometry_check PRIVATE -pthread)
endif()
set_target_properties(cut_geometry_check PROPERTIES
    LINKER_LANGUAGE Fortran
    Fortran_MODULE_DIRECTORY "${CMAKE_Fortran_MODULE_DIRECTORY}/cut_geometry_check"
    RUNTIME_OUTPUT_DIRECTORY "${CMAKE_CURRENT_BINARY_DIR}")
target_include_directories(cut_geometry_check BEFORE PRIVATE
    $<BUILD_INTERFACE:${CMAKE_Fortran_MODULE_DIRECTORY}/cut_geometry_check>
    $<BUILD_INTERFACE:${CMAKE_Fortran_MODULE_DIRECTORY}>)
add_test(NAME cut-geometry COMMAND cut_geometry_check ${CMAKE_SOURCE_DIR}/test/common/cut_geometry_partners.txt)
set_tests_properties(cut-geometry PROPERTIES
    LABELS      "BCB;regression"
    TIMEOUT     120
    ENVIRONMENT "${_TEST_ENV}"
)

# ---------------------------------------------------------------------------
#  MDB : mesh decomposition
# ---------------------------------------------------------------------------
# Each case runs the pre-processing chain that produces MDB's own input (BCB,
# and ICB where a solution field is wanted), then splits it.  Three things are
# checked, in order of how well they explain a failure:
#
#   check-split.py  the split grid against the grid it came from: dimensions,
#                   cell conservation, and every value equal to the parent's
#   check-bc.py     the split BC file on its own terms: every boundary cell
#                   present exactly once, every connection reciprocal
#   diff            the decomposition map and the BC file against the reference,
#                   which pins the cut placement, the block numbering and the
#                   canonical record order MOSE's ghost exchange relies on
#
# The BC files are integer records copied verbatim -- the one real value, the
# roughness trailing a fluid-phase 103 record, is carried over as text -- so an
# exact diff is right here: no numeric tolerance is needed as it is for the
# chimera cases.

# ---- MDB : coupled-phases (two-phase interface remapping) -------------
# A fluid block over a solid block, split with different rank counts so the two
# phases are cut at different indices.  Type-103 donors are numbered in the
# other phase, so they have to be remapped against that phase's decomposition;
# resolving them against the phase being split corrupts the interface silently,
# which is what this pins.  check-coupling.py checks the pair of files against
# each other, which is the only place a 103 record can be validated.
add_test(
    NAME    coupled-phases
    COMMAND bash -c "set -o pipefail && rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh BCB MDB 2>&1 | tee mdb.log && python3 ${CMAKE_SOURCE_DIR}/scripts/check-bc.py fromATLAStoSolver/INPUT-split/gas-bc.txt && python3 ${CMAKE_SOURCE_DIR}/scripts/check-bc.py fromATLAStoSolver/INPUT-split/plate-bc.txt && python3 ${CMAKE_SOURCE_DIR}/scripts/check-coupling.py fromATLAStoSolver/INPUT-split/gas-bc.txt fromATLAStoSolver/INPUT-split/plate-bc.txt && diff fromATLAStoSolver/gas-decomposition.map reference/gas-decomposition.map && diff fromATLAStoSolver/plate-decomposition.map reference/plate-decomposition.map && diff fromATLAStoSolver/INPUT-split/gas-bc.txt reference/gas-bc.txt && diff fromATLAStoSolver/INPUT-split/plate-bc.txt reference/plate-bc.txt && grep -q 'Interface over MPI (phase 1 -> 2): 12 of 24' mdb.log"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/MDB/coupled-phases"
)
set_tests_properties(coupled-phases PROPERTIES
    LABELS      "MDB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- MDB : dispersed-populations (dispersed-phase BC file, two MG levels) ----
# A dispersed phase with two materials, one of them in two populations, on two
# multigrid levels.  Such a file is shaped differently from a gas one in two
# ways, and both are pinned here: BCB repeats the whole boundary table once per
# (material, population) pair, block by block, and it writes no property line
# under a dispersed wall or symmetry where the gas and solid writers write one.
# Read with the gas convention every wall record swallows the next header, and
# the copies look like duplicate boundary cells -- MDB refused the file outright
# before.  Both levels carry the same three copies, so the coarse table is split
# as well, which also pins that BCB now writes one dispersed file per level.
add_test(
    NAME    dispersed-populations
    COMMAND bash -c "${CMAKE_SOURCE_DIR}/ATLAS.sh BCB MDB && python3 ${CMAKE_SOURCE_DIR}/scripts/check-split.py mesh.tec fromATLAStoSolver/mesh-split.tec fromATLAStoSolver/decomposition.map && python3 ${CMAKE_SOURCE_DIR}/scripts/check-bc.py --dispersed fromATLAStoSolver/INPUT-split/drop-bc.txt fromATLAStoSolver/INPUT-split/drop-bc2.txt && diff fromATLAStoSolver/decomposition.map reference/decomposition.map && diff fromATLAStoSolver/INPUT-split/drop-bc.txt reference/drop-bc.txt && diff fromATLAStoSolver/INPUT-split/drop-bc2.txt reference/drop-bc2.txt"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/MDB/dispersed-populations"
)
set_tests_properties(dispersed-populations PROPERTIES
    LABELS      "MDB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- MDB : coupled-phases-ks (uniform roughness on the interface) -------------
# coupled-phases with ks on the gas connection.  A fluid phase writes the
# roughness after the integers of each 103 record, and MDB has to carry it
# through the split.  The solid phase writes none, so its file and both
# decompositions are diffed against coupled-phases itself: adding the
# roughness must leave them untouched.
add_test(
    NAME    coupled-phases-ks
    COMMAND bash -c "${CMAKE_SOURCE_DIR}/ATLAS.sh BCB MDB && python3 ${CMAKE_SOURCE_DIR}/scripts/check-bc.py fromATLAStoSolver/INPUT-split/gas-bc.txt && python3 ${CMAKE_SOURCE_DIR}/scripts/check-bc.py fromATLAStoSolver/INPUT-split/plate-bc.txt && python3 ${CMAKE_SOURCE_DIR}/scripts/check-coupling.py fromATLAStoSolver/INPUT-split/gas-bc.txt fromATLAStoSolver/INPUT-split/plate-bc.txt && diff fromATLAStoSolver/gas-decomposition.map ../coupled-phases/reference/gas-decomposition.map && diff fromATLAStoSolver/plate-decomposition.map ../coupled-phases/reference/plate-decomposition.map && diff fromATLAStoSolver/INPUT-split/gas-bc.txt reference/gas-bc.txt && diff fromATLAStoSolver/INPUT-split/plate-bc.txt ../coupled-phases/reference/plate-bc.txt"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/MDB/coupled-phases-ks"
)
set_tests_properties(coupled-phases-ks PROPERTIES
    LABELS      "MDB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- MDB : coupled-phases-ksfile (roughness varying along x, real fluid) -----
# Same interface, real-fluid gas, ks read from a file along x: the connection
# is then built facelet by facelet, each 103 record getting the value at its
# own centre.  Same checks as coupled-phases-ks.
add_test(
    NAME    coupled-phases-ksfile
    COMMAND bash -c "${CMAKE_SOURCE_DIR}/ATLAS.sh BCB MDB && python3 ${CMAKE_SOURCE_DIR}/scripts/check-bc.py fromATLAStoSolver/INPUT-split/gas-bc.txt && python3 ${CMAKE_SOURCE_DIR}/scripts/check-bc.py fromATLAStoSolver/INPUT-split/plate-bc.txt && python3 ${CMAKE_SOURCE_DIR}/scripts/check-coupling.py fromATLAStoSolver/INPUT-split/gas-bc.txt fromATLAStoSolver/INPUT-split/plate-bc.txt && diff fromATLAStoSolver/gas-decomposition.map ../coupled-phases/reference/gas-decomposition.map && diff fromATLAStoSolver/plate-decomposition.map ../coupled-phases/reference/plate-decomposition.map && awk -v tol=1e-12 -f ${CMAKE_SOURCE_DIR}/test/numdiff.awk reference/gas-bc.txt fromATLAStoSolver/INPUT-split/gas-bc.txt && diff fromATLAStoSolver/INPUT-split/plate-bc.txt ../coupled-phases/reference/plate-bc.txt"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/MDB/coupled-phases-ksfile"
)
set_tests_properties(coupled-phases-ksfile PROPERTIES
    LABELS      "MDB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- MDB : coupled-phases-chimera-ks (104 interface with roughness) ----------
# coupled-phases-ks with both sides of the interface declared chimera: BCB writes
# 104 records whose donors are numbered in the other phase, the gas ones with the
# roughness at the end of the donor-count line. MDB remaps the donors against the
# other phase's decomposition and carries the roughness through the split. Same
# checks as coupled-phases-ks; the decompositions are those of coupled-phases.
# The bc files carry the donor volume fractions, which are not bit-identical across
# builds (gfortran -O3 -march=native contracts them into FMAs, ifx with -fp-model
# precise does not): they are compared with numdiff.awk at the tolerance of
# IG+SP-chimera-ks, the indices and donor counts still exactly.
add_test(
    NAME    coupled-phases-chimera-ks
    COMMAND bash -c "rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh BCB MDB && python3 ${CMAKE_SOURCE_DIR}/scripts/check-bc.py fromATLAStoSolver/INPUT-split/gas-bc.txt && python3 ${CMAKE_SOURCE_DIR}/scripts/check-bc.py fromATLAStoSolver/INPUT-split/plate-bc.txt && python3 ${CMAKE_SOURCE_DIR}/scripts/check-coupling.py fromATLAStoSolver/INPUT-split/gas-bc.txt fromATLAStoSolver/INPUT-split/plate-bc.txt && diff fromATLAStoSolver/gas-decomposition.map ../coupled-phases/reference/gas-decomposition.map && diff fromATLAStoSolver/plate-decomposition.map ../coupled-phases/reference/plate-decomposition.map && awk -v tol=1e-6 -f ${CMAKE_SOURCE_DIR}/test/numdiff.awk reference/gas-bc.txt fromATLAStoSolver/INPUT-split/gas-bc.txt && awk -v tol=1e-6 -f ${CMAKE_SOURCE_DIR}/test/numdiff.awk reference/plate-bc.txt fromATLAStoSolver/INPUT-split/plate-bc.txt"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/MDB/coupled-phases-chimera-ks"
)
set_tests_properties(coupled-phases-chimera-ks PROPERTIES
    LABELS      "MDB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- MDB : split-longest (cut axis) -------------
add_test(
    NAME    split-longest
    COMMAND bash -c "rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh BCB MDB && python3 ${CMAKE_SOURCE_DIR}/scripts/check-split.py mesh.tec fromATLAStoSolver/mesh-split.tec fromATLAStoSolver/decomposition.map && python3 ${CMAKE_SOURCE_DIR}/scripts/check-bc.py fromATLAStoSolver/INPUT-split/bc.txt && diff fromATLAStoSolver/decomposition.map reference/decomposition.map && diff fromATLAStoSolver/INPUT-split/bc.txt reference/bc.txt"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/MDB/split-longest"
)
set_tests_properties(split-longest PROPERTIES
    LABELS      "MDB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- MDB : grid-p3d-3D (a 3D grid given as PLOT3D) -------------
# MDB reads the grid of [MDB-Parameters] grid by its path: a PLOT3D file with five node planes (grid.p3d) must be split
# as the same grid given as mesh.tec, i.e. the products equal those of the same deck with grid = mesh.tec (run again in
# fromATLAStoSolver/tecplot): decomposition.map, INPUT-split/bc.txt and the nodes of mesh-split.tec (its ZONE lines
# carry the solution time of the grid file, which neither grid holds: the zones of both carry SOLUTIONTIME=0).
add_test(
    NAME    grid-p3d-3D
    COMMAND bash -c "rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh BCB MDB && mkdir fromATLAStoSolver/tecplot && cp phase.txt mesh.tec fromATLAStoSolver/tecplot/ && sed 's/grid = grid.p3d/grid = mesh.tec/' input.ini > fromATLAStoSolver/tecplot/input.ini && cd fromATLAStoSolver/tecplot && ${CMAKE_SOURCE_DIR}/ATLAS.sh BCB MDB && diff ../decomposition.map fromATLAStoSolver/decomposition.map && diff ../INPUT-split/bc.txt fromATLAStoSolver/INPUT-split/bc.txt && diff <(grep -v ZONE ../mesh-split.tec) <(grep -v ZONE fromATLAStoSolver/mesh-split.tec) && ! grep ZONE ../mesh-split.tec fromATLAStoSolver/mesh-split.tec | grep -q -v -F 'SOLUTIONTIME=0.00000000000000000E+000'"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/MDB/grid-p3d-3D"
)
set_tests_properties(grid-p3d-3D PROPERTIES
    LABELS      "MDB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- MDB : cut-refused (a cut-overlap mesh is not split) ----------------------------------------------------------
# Two decks of IG-cut-known-answer cut by BCB, and a deck of two phases whose second holds the pair: MDB stops on
# <prefix>cut.txt before any grid is read and writes nothing, --sweep included, and on the first record 105 or 106 once
# that file is gone; check-bc.py checks the donors of 105 (interior) and 106 (interior or first ghost layer across one
# face) and fails on a donor moved out of that range, an edge ghost included.
add_test(
    NAME    MDB-cut-refused
    COMMAND python3 -B ${CMAKE_SOURCE_DIR}/test/MDB/cut-refused/check_mdb_cut.py ${CMAKE_SOURCE_DIR}/ATLAS.sh
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/MDB/cut-refused"
)
set_tests_properties(MDB-cut-refused PROPERTIES
    LABELS      "MDB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- MDB : manifold-split (a BC 501 record through the split) ----------------
# Block 1 restricted to j cuts (halo-weight 0 so that the cut is kept), so that
# its face 2 -- the outlet of the manifold -- is shared by two new blocks, which
# the LPT puts on two ranks. The 501 payload names no block or cell (the group
# id, the role of the face and the group's parameters; the solvers sum over the
# faces of a group wherever they lie), so MDB copies it as it is:
# check-manifold.py holds the split file against the original one and the map,
# every record verbatim from its parent cell and the same count.
add_test(
    NAME    manifold-split
    COMMAND bash -c "rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh BCB MDB && python3 ${CMAKE_SOURCE_DIR}/scripts/check-split.py mesh.tec fromATLAStoSolver/mesh-split.tec fromATLAStoSolver/decomposition.map && python3 ${CMAKE_SOURCE_DIR}/scripts/check-bc.py fromATLAStoSolver/INPUT-split/bc.txt && python3 ${CMAKE_SOURCE_DIR}/scripts/check-manifold.py fromATLAStoSolver/bc.txt fromATLAStoSolver/INPUT-split/bc.txt fromATLAStoSolver/decomposition.map && diff fromATLAStoSolver/decomposition.map reference/decomposition.map && diff fromATLAStoSolver/INPUT-split/bc.txt reference/bc.txt"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/MDB/manifold-split"
)
set_tests_properties(manifold-split PROPERTIES
    LABELS      "MDB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- MDB : gsi-melting (a BC 503 record and its property line) --------------
# The 503-506 gas-surface records carry one property line, which MDB read as a
# bare header until f433f27: the property line was then taken for the next
# header and the file rejected. The reference pins one property line per 503
# record after the cut, and check-bc.py counts the file complete with them.
add_test(
    NAME    gsi-melting
    COMMAND bash -c "rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh BCB MDB && python3 ${CMAKE_SOURCE_DIR}/scripts/check-split.py mesh.tec fromATLAStoSolver/mesh-split.tec fromATLAStoSolver/decomposition.map && python3 ${CMAKE_SOURCE_DIR}/scripts/check-bc.py fromATLAStoSolver/INPUT-split/bc.txt && diff fromATLAStoSolver/decomposition.map reference/decomposition.map && diff fromATLAStoSolver/INPUT-split/bc.txt reference/bc.txt"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/MDB/gsi-melting"
)
set_tests_properties(gsi-melting PROPERTIES
    LABELS      "MDB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- MDB : objective = halo (the search against the greedy walk) ------------
# Each case is run twice: input.ini under objective = halo, then greedy.ini,
# the same deck under objective = balance, into fromATLAStoSolver/greedy/.
# analyse_decomp.py --assert-better scores both maps with MDB's own objective
# and fails unless the searched cut is strictly better: that is the gate, and
# it is red when the search is stubbed back to the greedy path, where the byte
# diff of the map is red on any change. The 48^3 cases pin the map only; their
# boundary file is checked by check-bc.py, not stored.
foreach(_case cube48-r12 cube48-r20)
  add_test(
      NAME    ${_case}
      COMMAND bash -c "rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh BCB MDB && python3 ${CMAKE_SOURCE_DIR}/scripts/check-split.py mesh.tec fromATLAStoSolver/mesh-split.tec fromATLAStoSolver/decomposition.map && python3 ${CMAKE_SOURCE_DIR}/scripts/check-bc.py fromATLAStoSolver/INPUT-split/bc.txt && diff fromATLAStoSolver/decomposition.map reference/decomposition.map && mkdir -p fromATLAStoSolver/greedy && ${CMAKE_SOURCE_DIR}/ATLAS.sh -i greedy.ini MDB && python3 ${CMAKE_SOURCE_DIR}/scripts/analyse_decomp.py --assert-better fromATLAStoSolver/greedy/decomposition.map fromATLAStoSolver/decomposition.map"
      WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/MDB/${_case}"
  )
  set_tests_properties(${_case} PROPERTIES
      LABELS      "MDB;regression"
      TIMEOUT     300
      ENVIRONMENT "${_TEST_ENV}"
  )
endforeach()

add_test(
    NAME    three-parents
    COMMAND bash -c "rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh BCB MDB && python3 ${CMAKE_SOURCE_DIR}/scripts/check-split.py mesh.tec fromATLAStoSolver/mesh-split.tec fromATLAStoSolver/decomposition.map && python3 ${CMAKE_SOURCE_DIR}/scripts/check-bc.py fromATLAStoSolver/INPUT-split/bc.txt && diff fromATLAStoSolver/decomposition.map reference/decomposition.map && diff fromATLAStoSolver/INPUT-split/bc.txt reference/bc.txt && mkdir -p fromATLAStoSolver/greedy && ${CMAKE_SOURCE_DIR}/ATLAS.sh -i greedy.ini MDB && python3 ${CMAKE_SOURCE_DIR}/scripts/analyse_decomp.py --assert-better fromATLAStoSolver/greedy/decomposition.map fromATLAStoSolver/decomposition.map"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/MDB/three-parents"
)
set_tests_properties(three-parents PROPERTIES
    LABELS      "MDB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- MDB : objective = cost (the predicted rank time against the greedy walk)
# The same deck as three-parents under objective = cost with the coefficients
# of cost.dat, then greedy.ini priced with the same file. Both logs carry the
# `Predicted rank time (max)` of MDB's own model and check-predicted-time.py
# fails unless the searched cut predicts strictly less: the gate, red when the
# search is stubbed back to the greedy path.
add_test(
    NAME    three-parents-cost
    COMMAND bash -c "set -o pipefail && rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh BCB MDB 2>&1 | tee mdb.log && python3 ${CMAKE_SOURCE_DIR}/scripts/check-split.py mesh.tec fromATLAStoSolver/mesh-split.tec fromATLAStoSolver/decomposition.map && python3 ${CMAKE_SOURCE_DIR}/scripts/check-bc.py fromATLAStoSolver/INPUT-split/bc.txt && diff fromATLAStoSolver/decomposition.map reference/decomposition.map && mkdir -p fromATLAStoSolver/greedy && ${CMAKE_SOURCE_DIR}/ATLAS.sh -i greedy.ini MDB 2>&1 | tee greedy.log && python3 ${CMAKE_SOURCE_DIR}/scripts/check-predicted-time.py mdb.log greedy.log"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/MDB/three-parents-cost"
)
set_tests_properties(three-parents-cost PROPERTIES
    LABELS      "MDB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- MDB : coupled-same-cut (one decomposition for two phases on one mesh) --
# A gas and a dispersed phase on the same two blocks, the MOSE + ICE layout,
# with same-cut = true: phase 2 takes the decomposition of phase 1, so the two
# maps are identical byte for byte and every cell of one phase sits on the rank
# of its twin. The dispersed file carries three copies of the boundary table,
# all split the same way. (Two identical meshes are cut identically by either
# walk today; the fixture pins the guarantee and the same-cut line, which a
# binary ignoring the key does not print.)
add_test(
    NAME    coupled-same-cut
    COMMAND bash -c "set -o pipefail && rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh BCB MDB 2>&1 | tee mdb.log && grep -q 'same-cut: decomposition of phase 1 applied' mdb.log && python3 ${CMAKE_SOURCE_DIR}/scripts/check-bc.py fromATLAStoSolver/INPUT-split/gas-bc.txt && python3 ${CMAKE_SOURCE_DIR}/scripts/check-bc.py --dispersed fromATLAStoSolver/INPUT-split/drop-bc.txt && diff fromATLAStoSolver/gas-decomposition.map fromATLAStoSolver/drop-decomposition.map && diff fromATLAStoSolver/gas-decomposition.map reference/gas-decomposition.map && diff fromATLAStoSolver/drop-decomposition.map reference/drop-decomposition.map && diff fromATLAStoSolver/INPUT-split/gas-bc.txt reference/gas-bc.txt && diff fromATLAStoSolver/INPUT-split/drop-bc.txt reference/drop-bc.txt"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/MDB/coupled-same-cut"
)
set_tests_properties(coupled-same-cut PROPERTIES
    LABELS      "MDB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- MDB : same-cut-mismatch (same-cut on phases that do not share the mesh)
# The fluid-over-solid pair of coupled-phases with same-cut = true: one
# decomposition cannot serve two meshes, and MDB refuses naming the block and
# the two extents instead of cutting the solid at the fluid's indices.
add_test(
    NAME    same-cut-mismatch
    COMMAND bash -c "set -o pipefail && rm -rf fromATLAStoSolver && ! ${CMAKE_SOURCE_DIR}/ATLAS.sh BCB MDB 2>&1 | tee mdb.log && grep -q 'same-cut needs the phases to share the mesh: block 1 of phase 2' mdb.log && test ! -e fromATLAStoSolver/INPUT-split/gas-bc.txt"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/MDB/same-cut-mismatch"
)
set_tests_properties(same-cut-mismatch PROPERTIES
    LABELS      "MDB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- MDB : sweep (--sweep R1,R2,...: the best cut per rank count, tabulated)
# The three-parents deck under `MDB --sweep 4,7,12`: the greedy walk and
# objective = halo at every rank count of the list in one table, nothing
# written. The table rows are pinned; the tool's own argument goes after
# ATLAS.sh's `--`.
add_test(
    NAME    sweep
    COMMAND bash -c "set -o pipefail && rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh BCB && ${CMAKE_SOURCE_DIR}/ATLAS.sh MDB -- --sweep 4,7,12 2>&1 | tee sweep.log && sed -n '/ranks  objective/,/^ *$/p' sweep.log | sed '/^ *$/d' > fromATLAStoSolver/sweep.txt && diff fromATLAStoSolver/sweep.txt reference/sweep.txt && test ! -e fromATLAStoSolver/decomposition.map"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/MDB/sweep"
)
set_tests_properties(sweep PROPERTIES
    LABELS      "MDB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- MDB : block-directions (per-block split-directions) -------------
add_test(
    NAME    block-directions
    COMMAND bash -c "rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh BCB MDB && python3 ${CMAKE_SOURCE_DIR}/scripts/check-split.py mesh.tec fromATLAStoSolver/mesh-split.tec fromATLAStoSolver/decomposition.map && python3 ${CMAKE_SOURCE_DIR}/scripts/check-bc.py fromATLAStoSolver/INPUT-split/bc.txt && diff fromATLAStoSolver/decomposition.map reference/decomposition.map && diff fromATLAStoSolver/INPUT-split/bc.txt reference/bc.txt"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/MDB/block-directions"
)
set_tests_properties(block-directions PROPERTIES
    LABELS      "MDB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- MDB : mg3-granularity (multigrid cut alignment, 3 BC levels) -------------
add_test(
    NAME    mg3-granularity
    COMMAND bash -c "rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh BCB MDB && python3 ${CMAKE_SOURCE_DIR}/scripts/check-split.py mesh.tec fromATLAStoSolver/mesh-split.tec fromATLAStoSolver/decomposition.map && python3 ${CMAKE_SOURCE_DIR}/scripts/check-bc.py fromATLAStoSolver/INPUT-split/bc.txt fromATLAStoSolver/INPUT-split/bc2.txt fromATLAStoSolver/INPUT-split/bc3.txt && diff fromATLAStoSolver/decomposition.map reference/decomposition.map && diff fromATLAStoSolver/INPUT-split/bc.txt reference/bc.txt && diff fromATLAStoSolver/INPUT-split/bc2.txt reference/bc2.txt && diff fromATLAStoSolver/INPUT-split/bc3.txt reference/bc3.txt"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/MDB/mg3-granularity"
)
set_tests_properties(mg3-granularity PROPERTIES
    LABELS      "MDB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- MDB : halo-trade (balance/ghost-cell objective) -------------
add_test(
    NAME    halo-trade
    COMMAND bash -c "rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh BCB MDB && python3 ${CMAKE_SOURCE_DIR}/scripts/check-split.py mesh.tec fromATLAStoSolver/mesh-split.tec fromATLAStoSolver/decomposition.map && python3 ${CMAKE_SOURCE_DIR}/scripts/check-bc.py fromATLAStoSolver/INPUT-split/bc.txt && diff fromATLAStoSolver/decomposition.map reference/decomposition.map && diff fromATLAStoSolver/INPUT-split/bc.txt reference/bc.txt"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/MDB/halo-trade"
)
set_tests_properties(halo-trade PROPERTIES
    LABELS      "MDB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- MDB : balance-only (halo-weight = 0, the historical objective) ----------
add_test(
    NAME    balance-only
    COMMAND bash -c "rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh BCB MDB && python3 ${CMAKE_SOURCE_DIR}/scripts/check-split.py mesh.tec fromATLAStoSolver/mesh-split.tec fromATLAStoSolver/decomposition.map && python3 ${CMAKE_SOURCE_DIR}/scripts/check-bc.py fromATLAStoSolver/INPUT-split/bc.txt && diff fromATLAStoSolver/decomposition.map reference/decomposition.map && diff fromATLAStoSolver/INPUT-split/bc.txt reference/bc.txt"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/MDB/balance-only"
)
set_tests_properties(balance-only PROPERTIES
    LABELS      "MDB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- MDB : split-solution (grid + solution field, prefixed BC files) ---------
add_test(
    NAME    split-solution
    COMMAND bash -c "rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh BCB ICB MDB && python3 ${CMAKE_SOURCE_DIR}/scripts/check-split.py fromATLAStoSolver/gas-ic.tec fromATLAStoSolver/gas-ic-split.tec fromATLAStoSolver/decomposition.map && python3 ${CMAKE_SOURCE_DIR}/scripts/check-bc.py fromATLAStoSolver/INPUT-split/gas-bc.txt && diff fromATLAStoSolver/decomposition.map reference/decomposition.map && diff fromATLAStoSolver/INPUT-split/gas-bc.txt reference/gas-bc.txt"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/MDB/split-solution"
)
set_tests_properties(split-solution PROPERTIES
    LABELS      "MDB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- GPB : CP-Tvar-dispersed (NASA9 table -> absolute enthalpy, header Enthalpy_abs) ----
# Numeric tolerance instead of a byte diff: rows are closed-form NASA-7 evaluations printed with
# 6 decimals; libm/FMA/cantera-minor drift is <= 1e-12 relative, a datum error is >= 1e-3 relative,
# a wrong column is O(1). tol = 1e-6 as in IG-chimera.
add_test(
    NAME    CP-Tvar-dispersed
    COMMAND bash -c "rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh GPB && diff fromATLAStoSolver/phase.txt reference/phase.txt && grep -q Enthalpy_abs fromATLAStoSolver/properties.dat && awk -v tol=1e-6 -f ${CMAKE_SOURCE_DIR}/test/numdiff.awk reference/properties.dat fromATLAStoSolver/properties.dat"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/GPB/CP-Tvar-dispersed"
)
set_tests_properties(CP-Tvar-dispersed PROPERTIES
    LABELS      "GPB;regression;tutorial"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- GPB : CP-Tvar-fallback (a material the database lacks takes its INI constants) --------------
# thermo = NASA9 with FOO(L) AL2O3(L): FOO(L) is not in nasa9.yaml and falls back to cp/rho/h0 of
# the INI (one value broadcast for cp and h0), AL2O3(L) keeps its NASA9 table and its own rho.
# groups = 2 1 must reach the phase file in the same order.
add_test(
    NAME    CP-Tvar-fallback
    COMMAND bash -c "set -o pipefail && rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh GPB 2>&1 | tee gpb.log && grep -q 'FOO(L) is not in nasa9.yaml' gpb.log && diff fromATLAStoSolver/part-phase.txt reference/part-phase.txt && bash check_fallback.sh fromATLAStoSolver/part-properties.dat && awk -v tol=1e-6 -f ${CMAKE_SOURCE_DIR}/test/numdiff.awk reference/part-properties.dat fromATLAStoSolver/part-properties.dat"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/GPB/CP-Tvar-fallback"
)
set_tests_properties(CP-Tvar-fallback PROPERTIES
    LABELS      "GPB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- GPB : CP-Tvar-missing (a material the database lacks, with no constants, is refused) ---------
# The reported defect: FOO(L) H2O(L) with rho = 1000 997 and no cp used to write one zone, H2O(L)
# with FOO(L)'s density. Now GPB stops and names the material and the database.
add_test(
    NAME    CP-Tvar-missing
    COMMAND bash -c "set -o pipefail && rm -rf fromATLAStoSolver && ! ${CMAKE_SOURCE_DIR}/ATLAS.sh GPB 2>&1 | tee gpb.log && grep -q 'FOO(L): not in nasa9.yaml, and no cp is given' gpb.log"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/GPB/CP-Tvar-missing"
)
set_tests_properties(CP-Tvar-missing PROPERTIES
    LABELS      "GPB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- GPB : CP-Tvar-fallback-h0 (a fallback next to a database material needs h0) -----------------
# CP-Tvar-fallback without h0: the phase would mix the absolute (NASA9) and the relative (cp*T)
# enthalpy datum, so GPB stops and asks for h0.
add_test(
    NAME    CP-Tvar-fallback-h0
    COMMAND bash -c "set -o pipefail && rm -rf fromATLAStoSolver && ! ${CMAKE_SOURCE_DIR}/ATLAS.sh GPB 2>&1 | tee gpb.log && grep -q 'give h0' gpb.log"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/GPB/CP-Tvar-fallback-h0"
)
set_tests_properties(CP-Tvar-fallback-h0 PROPERTIES
    LABELS      "GPB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- GPB : CP-fixmat-h0 (fixed cp + h0 -> Enthalpy_abs with h(298.15 K) = h0) --------------------
add_test(
    NAME    CP-fixmat-h0
    COMMAND bash -c "rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh GPB && diff fromATLAStoSolver/part-phase.txt reference/part-phase.txt && bash check_h0.sh fromATLAStoSolver/part-properties.dat && awk -v tol=1e-6 -f ${CMAKE_SOURCE_DIR}/test/numdiff.awk reference/part-properties.dat fromATLAStoSolver/part-properties.dat"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/GPB/CP-fixmat-h0"
)
set_tests_properties(CP-fixmat-h0 PROPERTIES
    LABELS      "GPB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- GPB : CP-fixmat-tokens (per-material key=value tokens on the material line) ------------------
# Same case as CP-fixmat-dispersed plus `evaporation = CEM` and `alpha-e = 0.5`: the material line must
# read `AL2O3(L) 1 evaporation=CEM alpha-e=0.5` (IGLOO reads the tokens there). The properties table is
# unaffected by the keys and stays byte-identical to CP-fixmat-dispersed's.
add_test(
    NAME    CP-fixmat-tokens
    COMMAND bash -c "rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh GPB && diff fromATLAStoSolver/part-phase.txt reference/part-phase.txt && diff fromATLAStoSolver/part-properties.dat reference/part-properties.dat"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/GPB/CP-fixmat-tokens"
)
set_tests_properties(CP-fixmat-tokens PROPERTIES
    LABELS      "GPB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- BCB : IG-massfraction-range (a y<species> value outside [0, 1] stops BCB with one message, the same
# ----       below 0 and above 1, naming the key and the value; nothing is written. A value outside [0, 1]
# ----       by rounding only (1.0000000000000002, -1.0e-20) is read as 1 and 0: bc.txt equals the one of
# ----       yO2 = 1, yCH4 = 0. A TAB is white space like a blank: around the number it is ignored (bc.txt
# ----       of yO2 = 1, yCH4 = 0), inside the value (yO2 = 1.0<TAB>0.5) it stops BCB as two numbers) -----
add_test(
    NAME    IG-massfraction-range
    COMMAND bash -c "rm -rf fromATLAStoSolver exact && ${CMAKE_SOURCE_DIR}/ATLAS.sh BCB --input exact.ini < /dev/null && mv fromATLAStoSolver exact && ${CMAKE_SOURCE_DIR}/ATLAS.sh BCB --input rounding.ini < /dev/null && diff exact/bc.txt fromATLAStoSolver/bc.txt && rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh BCB --input tab-around.ini < /dev/null && diff exact/bc.txt fromATLAStoSolver/bc.txt && rm -rf fromATLAStoSolver exact || exit 1; out=$(${CMAKE_SOURCE_DIR}/ATLAS.sh BCB --input negative.ini 2>&1 < /dev/null); rc=$?; out2=$(${CMAKE_SOURCE_DIR}/ATLAS.sh BCB --input above.ini 2>&1 < /dev/null); rc2=$?; out3=$(${CMAKE_SOURCE_DIR}/ATLAS.sh BCB --input tab-inside.ini 2>&1 < /dev/null); rc3=$?; echo \"$out\" | tail -n 2; echo \"$out2\" | tail -n 2; echo \"$out3\" | tail -n 2; test $rc -eq 1 && test $rc2 -eq 1 && test $rc3 -eq 1 && grep -q -F '[ERROR] key yCH4 = -0.1: the mass fraction must lie in [0, 1]' <<< \"$out\" && grep -q -F '[ERROR] key yO2 = 1.5: the mass fraction must lie in [0, 1]' <<< \"$out2\" && grep -q -F ': the mass fraction must be one number' <<< \"$out3\" && grep -q -F '[ERROR] key yO2 = 1.0' <<< \"$out3\" && test $(grep -c -F '[ERROR]' <<< \"$out\") -eq 1 && test ! -e fromATLAStoSolver/bc.txt"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/BCB/IG-massfraction-range"
)
set_tests_properties(IG-massfraction-range PROPERTIES
    LABELS      "BCB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- BCB : mesh-tec-single-plane (a Tecplot mesh with x y z on one node plane, K = 1, follows the rule of a PLOT3D
# ----       mesh written Ni Nj 1: on the plane z = 0 and on a tilted plane it gives the bc.txt of mesh-p3d-single-plane,
# ----       with a WARNING for the tilted plane; on the plane x-z it is refused) -------------
add_test(
    NAME    mesh-tec-single-plane
    COMMAND bash -c "for d in xy tilted; do (cd $d && rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh BCB > bcb.log 2>&1 && diff fromATLAStoSolver/bc.txt ../reference/bc.txt) || { cat $d/bcb.log; exit 1; }; done && ! grep -q -F '[WARNING] mesh block' xy/bcb.log && grep -q -F '[WARNING] mesh block 1: three coordinates on a single node plane are read as a 2D (x, y) mesh, but z is not constant' tilted/bcb.log && cd perpendicular && rm -rf fromATLAStoSolver && if ${CMAKE_SOURCE_DIR}/ATLAS.sh BCB > bcb.log 2>&1; then cat bcb.log; false; else grep -q -F '[ERROR] mesh block 1: three coordinates on a single node plane that is perpendicular to x-y' bcb.log && test ! -e fromATLAStoSolver/bc.txt; fi"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/BCB/mesh-tec-single-plane"
)
set_tests_properties(mesh-tec-single-plane PROPERTIES
    LABELS      "BCB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- GPB : IG-mixture-cantera (frozen air mixture, Cantera transport: the mix zone must hold air) ----
add_test(
    NAME    IG-mixture-cantera
    COMMAND bash -c "rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh GPB && bash check_transport.sh fromATLAStoSolver/gas-transport.dat && awk -v tol=1e-6 -f ${CMAKE_SOURCE_DIR}/test/numdiff.awk reference/gas-transport.dat fromATLAStoSolver/gas-transport.dat"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/GPB/IG-mixture-cantera"
)
set_tests_properties(IG-mixture-cantera PROPERTIES
    LABELS      "GPB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- GPB : CP-psat-water (psat-vapour -> Psat column from the database's liquid/vapour pair) -------
# CP-fixmat-h0's water on 280..380 K plus `psat-vapour = H2O`: the table gains "Psat" [Pa] after
# "Enthalpy_abs", p_sat = 1e5*exp(-(g_H2O - g_H2O(L))/(R T)) from nasa9.yaml. check_psat.sh holds it to
# IAPWS at 300 and 350 K; the phase file stays CP-fixmat-h0's (the keys are not material-line tokens). The same pair
# gives "Lv" [J/kg], "Mv" [kg/kmol] and "Cpv" [J/(kg K)] after "Psat": check_vapour.py holds Lv to the slope of the
# Psat column (Clausius-Clapeyron on every 1-K interval), Mv to the atomic weights, Cpv and Lv to NIST-JANAF.
add_test(
    NAME    CP-psat-water
    COMMAND bash -c "rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh GPB && diff fromATLAStoSolver/part-phase.txt ../CP-fixmat-h0/reference/part-phase.txt && bash check_psat.sh fromATLAStoSolver/part-properties.dat && python3 -B check_vapour.py fromATLAStoSolver/part-properties.dat && awk -v tol=1e-6 -f ${CMAKE_SOURCE_DIR}/test/numdiff.awk reference/part-properties.dat fromATLAStoSolver/part-properties.dat"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/GPB/CP-psat-water"
)
set_tests_properties(CP-psat-water PROPERTIES
    LABELS      "GPB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- GPB : CP-psat-water-eulerian (the Psat column does not depend on the solver treatment) --------
# CP-psat-water with `modeling = eulerian`: line 1 of the phase file carries modeling=eulerian and the
# table is CP-psat-water's (ICE reads the same column as IGLOO).
add_test(
    NAME    CP-psat-water-eulerian
    COMMAND bash -c "rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh GPB && diff fromATLAStoSolver/part-phase.txt reference/part-phase.txt && awk -v tol=1e-6 -f ${CMAKE_SOURCE_DIR}/test/numdiff.awk ../CP-psat-water/reference/part-properties.dat fromATLAStoSolver/part-properties.dat"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/GPB/CP-psat-water-eulerian"
)
set_tests_properties(CP-psat-water-eulerian PROPERTIES
    LABELS      "GPB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- GPB : CP-psat-refuse (a pair of different compositions is refused) ----------------------------
# CP-psat-water with `psat-vapour = O2`: GPB must stop with exit 1 and the composition message
# (same expect-failure form as DP-bad-name).
add_test(
    NAME    CP-psat-refuse
    COMMAND bash -c "set -o pipefail && rm -rf fromATLAStoSolver && ! ${CMAKE_SOURCE_DIR}/ATLAS.sh GPB 2>&1 | tee gpb.log && grep -q 'different elemental compositions' gpb.log"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/GPB/CP-psat-refuse"
)
set_tests_properties(CP-psat-refuse PROPERTIES
    LABELS      "GPB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- GPB : CP-products-evap (the products file) ----------------------------------------------
add_test(
    NAME    CP-products-evap
    COMMAND bash -c "rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh GPB && diff fromATLAStoSolver/part-products.txt reference/part-products.txt"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/GPB/CP-products-evap"
)
set_tests_properties(CP-products-evap PROPERTIES
    LABELS      "GPB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- GPB : CP-products-comb (the products file) ----------------------------------------------
add_test(
    NAME    CP-products-comb
    COMMAND bash -c "rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh GPB && diff fromATLAStoSolver/part-products.txt reference/part-products.txt"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/GPB/CP-products-comb"
)
set_tests_properties(CP-products-comb PROPERTIES
    LABELS      "GPB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- GPB : CP-products-one-species (the products file) ---------------------------------------
add_test(
    NAME    CP-products-one-species
    COMMAND bash -c "rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh GPB && diff fromATLAStoSolver/part-products.txt reference/part-products.txt"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/GPB/CP-products-one-species"
)
set_tests_properties(CP-products-one-species PROPERTIES
    LABELS      "GPB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- GPB : CP-products-carry (the products file) -----------------------------------------------
add_test(
    NAME    CP-products-carry
    COMMAND bash -c "rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh GPB && diff fromATLAStoSolver/part-products.txt reference/part-products.txt"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/GPB/CP-products-carry"
)
set_tests_properties(CP-products-carry PROPERTIES
    LABELS      "GPB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- GPB : CP-products-mat-missing (refused) --------------------------------------------------
add_test(
    NAME    CP-products-mat-missing
    COMMAND bash -c "set -o pipefail && rm -rf fromATLAStoSolver && ! ${CMAKE_SOURCE_DIR}/ATLAS.sh GPB 2>&1 | tee gpb.log && grep -q 'is not a material of this phase' gpb.log"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/GPB/CP-products-mat-missing"
)
set_tests_properties(CP-products-mat-missing PROPERTIES
    LABELS      "GPB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- GPB : CP-products-gas-missing (refused) --------------------------------------------------
add_test(
    NAME    CP-products-gas-missing
    COMMAND bash -c "set -o pipefail && rm -rf fromATLAStoSolver && ! ${CMAKE_SOURCE_DIR}/ATLAS.sh GPB 2>&1 | tee gpb.log && grep -q 'is not in the gas phase' gpb.log"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/GPB/CP-products-gas-missing"
)
set_tests_properties(CP-products-gas-missing PROPERTIES
    LABELS      "GPB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- GPB : CP-products-cond-product (refused) -------------------------------------------------
add_test(
    NAME    CP-products-cond-product
    COMMAND bash -c "set -o pipefail && rm -rf fromATLAStoSolver && ! ${CMAKE_SOURCE_DIR}/ATLAS.sh GPB 2>&1 | tee gpb.log && grep -q 'condensed product' gpb.log"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/GPB/CP-products-cond-product"
)
set_tests_properties(CP-products-cond-product PROPERTIES
    LABELS      "GPB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- GPB : CP-products-unbalanced (refused) ---------------------------------------------------
add_test(
    NAME    CP-products-unbalanced
    COMMAND bash -c "set -o pipefail && rm -rf fromATLAStoSolver && ! ${CMAKE_SOURCE_DIR}/ATLAS.sh GPB 2>&1 | tee gpb.log && grep -q 'not element-balanced' gpb.log"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/GPB/CP-products-unbalanced"
)
set_tests_properties(CP-products-unbalanced PROPERTIES
    LABELS      "GPB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- GPB : CP-products-unknown-mech (refused) -------------------------------------------------
add_test(
    NAME    CP-products-unknown-mech
    COMMAND bash -c "set -o pipefail && rm -rf fromATLAStoSolver && ! ${CMAKE_SOURCE_DIR}/ATLAS.sh GPB 2>&1 | tee gpb.log && grep -q 'Available:' gpb.log"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/GPB/CP-products-unknown-mech"
)
set_tests_properties(CP-products-unknown-mech PROPERTIES
    LABELS      "GPB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- GPB : CP-products-evap-no-vapour (refused) -----------------------------------------------
add_test(
    NAME    CP-products-evap-no-vapour
    COMMAND bash -c "set -o pipefail && rm -rf fromATLAStoSolver && ! ${CMAKE_SOURCE_DIR}/ATLAS.sh GPB 2>&1 | tee gpb.log && grep -q 'no vapour species' gpb.log"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/GPB/CP-products-evap-no-vapour"
)
set_tests_properties(CP-products-evap-no-vapour PROPERTIES
    LABELS      "GPB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- GPB : CP-products-no-reaction (refused) --------------------------------------------------
add_test(
    NAME    CP-products-no-reaction
    COMMAND bash -c "set -o pipefail && rm -rf fromATLAStoSolver && ! ${CMAKE_SOURCE_DIR}/ATLAS.sh GPB 2>&1 | tee gpb.log && grep -q 'and no reaction consumes it' gpb.log"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/GPB/CP-products-no-reaction"
)
set_tests_properties(CP-products-no-reaction PROPERTIES
    LABELS      "GPB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- GPB : CP-products-two-reactions (refused) ------------------------------------------------
add_test(
    NAME    CP-products-two-reactions
    COMMAND bash -c "set -o pipefail && rm -rf fromATLAStoSolver && ! ${CMAKE_SOURCE_DIR}/ATLAS.sh GPB 2>&1 | tee gpb.log && grep -q 'a second reaction consumes' gpb.log"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/GPB/CP-products-two-reactions"
)
set_tests_properties(CP-products-two-reactions PROPERTIES
    LABELS      "GPB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- GPB : CP-products-fuel-no-h0 (refused) ---------------------------------------------------
add_test(
    NAME    CP-products-fuel-no-h0
    COMMAND bash -c "set -o pipefail && rm -rf fromATLAStoSolver && ! ${CMAKE_SOURCE_DIR}/ATLAS.sh GPB 2>&1 | tee gpb.log && grep -q 'is a constant-property material without h0' gpb.log"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/GPB/CP-products-fuel-no-h0"
)
set_tests_properties(CP-products-fuel-no-h0 PROPERTIES
    LABELS      "GPB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- GPB : CP-products-carried-groups (refused) -----------------------------------------------
add_test(
    NAME    CP-products-carried-groups
    COMMAND bash -c "set -o pipefail && rm -rf fromATLAStoSolver && ! ${CMAKE_SOURCE_DIR}/ATLAS.sh GPB 2>&1 | tee gpb.log && grep -q 'give it 0 groups' gpb.log"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/GPB/CP-products-carried-groups"
)
set_tests_properties(CP-products-carried-groups PROPERTIES
    LABELS      "GPB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- GPB : CP-products-carry-missing (refused) --------------------------------------------------
add_test(
    NAME    CP-products-carry-missing
    COMMAND bash -c "set -o pipefail && rm -rf fromATLAStoSolver && ! ${CMAKE_SOURCE_DIR}/ATLAS.sh GPB 2>&1 | tee gpb.log && grep -q 'and no reaction of particle-mechanism makes' gpb.log"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/GPB/CP-products-carry-missing"
)
set_tests_properties(CP-products-carry-missing PROPERTIES
    LABELS      "GPB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- GPB : CP-models-two-models (the models file) -------------------------------------------
add_test(
    NAME    CP-models-two-models
    COMMAND bash -c "rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh GPB && diff fromATLAStoSolver/part-phase.txt reference/part-phase.txt && diff fromATLAStoSolver/part-models.txt reference/part-models.txt"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/GPB/CP-models-two-models"
)
set_tests_properties(CP-models-two-models PROPERTIES
    LABELS      "GPB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- GPB : CP-models-carry (the models file) --------------------------------------------------
add_test(
    NAME    CP-models-carry
    COMMAND bash -c "rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh GPB && diff fromATLAStoSolver/part-phase.txt reference/part-phase.txt && diff fromATLAStoSolver/part-models.txt reference/part-models.txt"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/GPB/CP-models-carry"
)
set_tests_properties(CP-models-carry PROPERTIES
    LABELS      "GPB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- GPB : CP-models-carry-law (the models file) ----------------------------------------------
add_test(
    NAME    CP-models-carry-law
    COMMAND bash -c "rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh GPB && diff fromATLAStoSolver/part-phase.txt reference/part-phase.txt && diff fromATLAStoSolver/part-models.txt reference/part-models.txt"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/GPB/CP-models-carry-law"
)
set_tests_properties(CP-models-carry-law PROPERTIES
    LABELS      "GPB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- GPB : CP-models-no-word (the models file) ----------------------------------------------
add_test(
    NAME    CP-models-no-word
    COMMAND bash -c "rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh GPB && diff fromATLAStoSolver/part-phase.txt reference/part-phase.txt && diff fromATLAStoSolver/part-models.txt reference/part-models.txt"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/GPB/CP-models-no-word"
)
set_tests_properties(CP-models-no-word PROPERTIES
    LABELS      "GPB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- GPB : CP-models-direct-lv (the models file) --------------------------------------------
add_test(
    NAME    CP-models-direct-lv
    COMMAND bash -c "rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh GPB && diff fromATLAStoSolver/part-phase.txt reference/part-phase.txt && diff fromATLAStoSolver/part-models.txt reference/part-models.txt && grep -q Lv fromATLAStoSolver/part-properties.dat"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/GPB/CP-models-direct-lv"
)
set_tests_properties(CP-models-direct-lv PROPERTIES
    LABELS      "GPB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- GPB : CP-models-absent (the models file) -----------------------------------------------
add_test(
    NAME    CP-models-absent
    COMMAND bash -c "rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh GPB && diff fromATLAStoSolver/part-phase.txt reference/part-phase.txt && test ! -e fromATLAStoSolver/part-models.txt"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/GPB/CP-models-absent"
)
set_tests_properties(CP-models-absent PROPERTIES
    LABELS      "GPB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- GPB : CP-models-key-not-read (refused) -------------------------------------------------
add_test(
    NAME    CP-models-key-not-read
    COMMAND bash -c "set -o pipefail && rm -rf fromATLAStoSolver && ! ${CMAKE_SOURCE_DIR}/ATLAS.sh GPB 2>&1 | tee gpb.log && grep -q 'for material Mg: combustion = direct reads' gpb.log"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/GPB/CP-models-key-not-read"
)
set_tests_properties(CP-models-key-not-read PROPERTIES
    LABELS      "GPB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- GPB : CP-models-key-inert (refused) ----------------------------------------------------
add_test(
    NAME    CP-models-key-inert
    COMMAND bash -c "set -o pipefail && rm -rf fromATLAStoSolver && ! ${CMAKE_SOURCE_DIR}/ATLAS.sh GPB 2>&1 | tee gpb.log && grep -q 'for material B: combustion = none reads no constant' gpb.log"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/GPB/CP-models-key-inert"
)
set_tests_properties(CP-models-key-inert PROPERTIES
    LABELS      "GPB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- GPB : CP-models-no-reader (refused) ----------------------------------------------------
add_test(
    NAME    CP-models-no-reader
    COMMAND bash -c "set -o pipefail && rm -rf fromATLAStoSolver && ! ${CMAKE_SOURCE_DIR}/ATLAS.sh GPB 2>&1 | tee gpb.log && grep -q 'no material of this phase names a model that reads it' gpb.log"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/GPB/CP-models-no-reader"
)
set_tests_properties(CP-models-no-reader PROPERTIES
    LABELS      "GPB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- GPB : CP-models-stale (a models file GPB no longer writes is removed) ------------------
add_test(
    NAME    CP-models-stale
    COMMAND bash -c "rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh GPB --input burning.ini && test -f fromATLAStoSolver/part-models.txt && ${CMAKE_SOURCE_DIR}/ATLAS.sh GPB --input inert.ini && test ! -e fromATLAStoSolver/part-models.txt"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/GPB/CP-models-stale"
)
set_tests_properties(CP-models-stale PROPERTIES
    LABELS      "GPB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- GPB : CP-models-breakup (the breakup rows: two models, a shared key, NoBreakup) ------------
add_test(
    NAME    CP-models-breakup
    COMMAND bash -c "rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh GPB && diff fromATLAStoSolver/part-phase.txt reference/part-phase.txt && diff fromATLAStoSolver/part-models.txt reference/part-models.txt"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/GPB/CP-models-breakup"
)
set_tests_properties(CP-models-breakup PROPERTIES
    LABELS      "GPB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- GPB : CP-models-breakup-no-word (breakup constants under the model -) -----------------------
add_test(
    NAME    CP-models-breakup-no-word
    COMMAND bash -c "rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh GPB && diff fromATLAStoSolver/part-phase.txt reference/part-phase.txt && diff fromATLAStoSolver/part-models.txt reference/part-models.txt"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/GPB/CP-models-breakup-no-word"
)
set_tests_properties(CP-models-breakup-no-word PROPERTIES
    LABELS      "GPB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- GPB : CP-models-breakup-noburn (combustion = none keeps the breakup row) ---------------------
add_test(
    NAME    CP-models-breakup-noburn
    COMMAND bash -c "rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh GPB && diff fromATLAStoSolver/part-phase.txt reference/part-phase.txt && diff fromATLAStoSolver/part-models.txt reference/part-models.txt"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/GPB/CP-models-breakup-noburn"
)
set_tests_properties(CP-models-breakup-noburn PROPERTIES
    LABELS      "GPB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- GPB : CP-models-breakup-carried (a carried material loses the breakup word) --------------
add_test(
    NAME    CP-models-breakup-carried
    COMMAND bash -c "rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh GPB && diff fromATLAStoSolver/part-phase.txt reference/part-phase.txt && diff fromATLAStoSolver/part-models.txt reference/part-models.txt"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/GPB/CP-models-breakup-carried"
)
set_tests_properties(CP-models-breakup-carried PROPERTIES
    LABELS      "GPB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- GPB : CP-models-breakup-key-not-read (refused) ------------------------------------------------
add_test(
    NAME    CP-models-breakup-key-not-read
    COMMAND bash -c "set -o pipefail && rm -rf fromATLAStoSolver && ! ${CMAKE_SOURCE_DIR}/ATLAS.sh GPB 2>&1 | tee gpb.log && grep -q 'for material A: breakup = TAB reads' gpb.log"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/GPB/CP-models-breakup-key-not-read"
)
set_tests_properties(CP-models-breakup-key-not-read PROPERTIES
    LABELS      "GPB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- GPB : CP-models-breakup-off (refused) ---------------------------------------------------------
add_test(
    NAME    CP-models-breakup-off
    COMMAND bash -c "set -o pipefail && rm -rf fromATLAStoSolver && ! ${CMAKE_SOURCE_DIR}/ATLAS.sh GPB 2>&1 | tee gpb.log && grep -q 'for material B: breakup = NoBreakup reads no constant' gpb.log"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/GPB/CP-models-breakup-off"
)
set_tests_properties(CP-models-breakup-off PROPERTIES
    LABELS      "GPB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- GPB : CP-models-breakup-no-reader (refused) -------------------------------------------------
add_test(
    NAME    CP-models-breakup-no-reader
    COMMAND bash -c "set -o pipefail && rm -rf fromATLAStoSolver && ! ${CMAKE_SOURCE_DIR}/ATLAS.sh GPB 2>&1 | tee gpb.log && grep -q 'B1 = 40: no material of this phase names a model that reads it' gpb.log"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/GPB/CP-models-breakup-no-reader"
)
set_tests_properties(CP-models-breakup-no-reader PROPERTIES
    LABELS      "GPB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- GPB : CP-models-breakup-word (refused) --------------------------------------------------------
add_test(
    NAME    CP-models-breakup-word
    COMMAND bash -c "set -o pipefail && rm -rf fromATLAStoSolver && ! ${CMAKE_SOURCE_DIR}/ATLAS.sh GPB 2>&1 | tee gpb.log && grep -q \"breakup = 'Foo': expected one of\" gpb.log"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/GPB/CP-models-breakup-word"
)
set_tests_properties(CP-models-breakup-word PROPERTIES
    LABELS      "GPB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- GPB : CP-gen-ice (the generated mass record) -------------------------------------------------------
add_test(
    NAME    CP-gen-ice
    COMMAND bash -c "rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh GPB && diff fromATLAStoSolver/part-products.txt reference/part-products.txt && diff fromATLAStoSolver/part-models.txt reference/part-models.txt"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/GPB/CP-gen-ice"
)
set_tests_properties(CP-gen-ice PROPERTIES
    LABELS      "GPB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- GPB : CP-gen-igloo (the generated mass record) -----------------------------------------------------
add_test(
    NAME    CP-gen-igloo
    COMMAND bash -c "rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh GPB && diff fromATLAStoSolver/partL-products.txt reference/partL-products.txt && diff fromATLAStoSolver/partE-products.txt reference/partE-products.txt && diff fromATLAStoSolver/partL-models.txt reference/partL-models.txt"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/GPB/CP-gen-igloo"
)
set_tests_properties(CP-gen-igloo PROPERTIES
    LABELS      "GPB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- GPB : CP-gen-carry (the generated mass record) -------------------------------------------------------
add_test(
    NAME    CP-gen-carry
    COMMAND bash -c "rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh GPB && diff fromATLAStoSolver/partL-products.txt reference/partL-products.txt && diff fromATLAStoSolver/partL-models.txt reference/partL-models.txt"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/GPB/CP-gen-carry"
)
set_tests_properties(CP-gen-carry PROPERTIES
    LABELS      "GPB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- GPB : CP-gen-solid-below (the generated mass record) -----------------------------------------------
add_test(
    NAME    CP-gen-solid-below
    COMMAND bash -c "rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh GPB && diff fromATLAStoSolver/partL-products.txt reference/partL-products.txt && diff fromATLAStoSolver/partE-products.txt reference/partE-products.txt && diff fromATLAStoSolver/partE-properties.dat reference/partE-properties.dat"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/GPB/CP-gen-solid-below"
)
set_tests_properties(CP-gen-solid-below PROPERTIES
    LABELS      "GPB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- GPB : CP-gen-no-family (refused) ----------------------------------------------------------
add_test(
    NAME    CP-gen-no-family
    COMMAND bash -c "set -o pipefail && rm -rf fromATLAStoSolver && ! ${CMAKE_SOURCE_DIR}/ATLAS.sh GPB 2>&1 | tee gpb.log && grep -q -F 'no ICE family to receive the generated mass' gpb.log"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/GPB/CP-gen-no-family"
)
set_tests_properties(CP-gen-no-family PROPERTIES
    LABELS      "GPB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- GPB : CP-gen-no-dgen (refused) ----------------------------------------------------------
add_test(
    NAME    CP-gen-no-dgen
    COMMAND bash -c "set -o pipefail && rm -rf fromATLAStoSolver && ! ${CMAKE_SOURCE_DIR}/ATLAS.sh GPB 2>&1 | tee gpb.log && grep -q -F 'give d-gen, the diameter of the generated drops' gpb.log"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/GPB/CP-gen-no-dgen"
)
set_tests_properties(CP-gen-no-dgen PROPERTIES
    LABELS      "GPB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- GPB : CP-gen-dgen-unused (refused) ------------------------------------------------------
add_test(
    NAME    CP-gen-dgen-unused
    COMMAND bash -c "set -o pipefail && rm -rf fromATLAStoSolver && ! ${CMAKE_SOURCE_DIR}/ATLAS.sh GPB 2>&1 | tee gpb.log && grep -q -F 'its reaction generates no mass' gpb.log"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/GPB/CP-gen-dgen-unused"
)
set_tests_properties(CP-gen-dgen-unused PROPERTIES
    LABELS      "GPB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- GPB : CP-gen-two-phases (refused) ---------------------------------------------------------
add_test(
    NAME    CP-gen-two-phases
    COMMAND bash -c "set -o pipefail && rm -rf fromATLAStoSolver && ! ${CMAKE_SOURCE_DIR}/ATLAS.sh GPB 2>&1 | tee gpb.log && grep -q -F 'a generated mass must name one ICE family' gpb.log"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/GPB/CP-gen-two-phases"
)
set_tests_properties(CP-gen-two-phases PROPERTIES
    LABELS      "GPB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- GPB : CP-gen-melt-ice (refused) -----------------------------------------------------------
add_test(
    NAME    CP-gen-melt-ice
    COMMAND bash -c "set -o pipefail && rm -rf fromATLAStoSolver && ! ${CMAKE_SOURCE_DIR}/ATLAS.sh GPB 2>&1 | tee gpb.log && grep -q -F 'Set solidification = on for AL2O3(L) in [GPB-Phase2]' gpb.log"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/GPB/CP-gen-melt-ice"
)
set_tests_properties(CP-gen-melt-ice PROPERTIES
    LABELS      "GPB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- GPB : CP-gen-melt-igloo (refused) ---------------------------------------------------------
add_test(
    NAME    CP-gen-melt-igloo
    COMMAND bash -c "set -o pipefail && rm -rf fromATLAStoSolver && ! ${CMAKE_SOURCE_DIR}/ATLAS.sh GPB 2>&1 | tee gpb.log && grep -q -F 'Set solidification = on for AL2O3(L) in [GPB-Phase3]' gpb.log"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/GPB/CP-gen-melt-igloo"
)
set_tests_properties(CP-gen-melt-igloo PROPERTIES
    LABELS      "GPB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- GPB : CP-gen-melt-solid (refused) ---------------------------------------------------------
add_test(
    NAME    CP-gen-melt-solid
    COMMAND bash -c "set -o pipefail && rm -rf fromATLAStoSolver && ! ${CMAKE_SOURCE_DIR}/ATLAS.sh GPB 2>&1 | tee gpb.log && grep -q -F 'Name the generated mass by AL2O3(L) with solidification = on, or set Tmax = 2327 or lower' gpb.log"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/GPB/CP-gen-melt-solid"
)
set_tests_properties(CP-gen-melt-solid PROPERTIES
    LABELS      "GPB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- GPB : database-figure-current (the figure of the mechanism catalog, docs/databases/chemistry/mechs.svg, is what database/chemistry/resume.py gives for the
# ----       mechanisms of the database now: a mechanism added or changed without regenerating the figure fails; Cantera only) -------------
add_test(
    NAME    database-figure-current
    COMMAND bash -c "if [ -z \"\${ATLAS_PYTHON:-}\" ] && command -v conda >/dev/null 2>&1; then eval \"\$(conda shell.bash hook)\" && conda activate \"\${ATLAS_CONDA_ENV:-ct-env}\" || exit 1; fi; \"\${ATLAS_PYTHON:-python3}\" -B ${CMAKE_SOURCE_DIR}/database/chemistry/resume.py --check"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/tools"
)
set_tests_properties(database-figure-current PROPERTIES
    LABELS      "GPB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- GPB : database-flint-contract (every database/chemistry yaml whose phase name selects a compiled FLINT routine matches the routine in the copy of FLINT's contract file, test/tools/flint_mechanism_contract.json; the hooks below are pinned) -------------
add_test(
    NAME    database-flint-contract
    COMMAND bash -c "if [ -z \"\${ATLAS_PYTHON:-}\" ] && command -v conda >/dev/null 2>&1; then eval \"\$(conda shell.bash hook)\" && conda activate \"\${ATLAS_CONDA_ENV:-ct-env}\" || exit 1; fi; \"\${ATLAS_PYTHON:-python3}\" -B ${CMAKE_SOURCE_DIR}/test/tools/flint_contract_check.py ${CMAKE_SOURCE_DIR}/database --expect UCSD.yaml=sandiego20161214 Frolov.yaml=Frolov Frolov_nopressure.yaml=Frolov_nopressure Nassini_Original.yaml=Nassini_4 Nassini_Montanari_Grossi.yaml=Nassini_4 FFCMy_12.yaml=FFCMy_12 ONERA-7.yaml=ONERA_7 ONERA-7_rev.yaml=general"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/tools"
)
set_tests_properties(database-flint-contract PROPERTIES
    LABELS      "GPB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- GPB : IG-reactions-without-thermo (reactions = without thermo: the thermo records of the file are used, said with an INFO line; thermo.dat, chemistry-info.txt and chemistry-Arrhenius.dat equal to those of phase = on the same file) -------------
add_test(
    NAME    IG-reactions-without-thermo
    COMMAND bash -c "rm -rf fromATLAStoSolver _run-reactions && ${CMAKE_SOURCE_DIR}/ATLAS.sh GPB > gpb.log 2>&1 && grep -q -F '[INFO] GPB: reactions = tiny-h2 without thermo: the thermo records of the file are used' gpb.log && ! grep -q -F 'not present in the employed database' gpb.log && mv fromATLAStoSolver _run-reactions && ${CMAKE_SOURCE_DIR}/ATLAS.sh GPB --input phase.ini > gpb-phase.log 2>&1 && diff _run-reactions/thermo.dat fromATLAStoSolver/thermo.dat && diff _run-reactions/chemistry-info.txt fromATLAStoSolver/chemistry-info.txt && diff _run-reactions/chemistry-Arrhenius.dat fromATLAStoSolver/chemistry-Arrhenius.dat"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/GPB/IG-reactions-without-thermo"
)
set_tests_properties(IG-reactions-without-thermo PROPERTIES
    LABELS      "GPB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- GPB : IG-strict-thermo (strict-thermo = true refuses a database thermo record that differs from the file record by more than 1 kJ/mol at 298.15 K) -------------
add_test(
    NAME    IG-strict-thermo
    COMMAND bash -c "rm -rf fromATLAStoSolver; if ${CMAKE_SOURCE_DIR}/ATLAS.sh GPB > gpb.log 2>&1; then cat gpb.log; false; else grep -q -F '[ERROR] GPB: strict-thermo = true: the database thermo differs by more than 1 kJ/mol at 298.15 K (or at the lower bound of a record that starts above it) for: H2O' gpb.log; fi"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/GPB/IG-strict-thermo"
)
set_tests_properties(IG-strict-thermo PROPERTIES
    LABELS      "GPB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- GPB : IG-fixgas-gas-constant (a species given by gamma and mw: cp = gamma/(gamma-1) R_u/mw with the exact R_u = 8314.46261815324 J/(kmol K)) -------------
add_test(
    NAME    IG-fixgas-gas-constant
    COMMAND bash -c "rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh GPB && awk 'BEGIN{cp=3.5*8314.46261815324/28.97; n=0; bad=0} /^ *[0-9]/{ n++; d=$2-cp; if(d<0) d=-d; if(d>2e-6) bad++ } END{ exit (n==5000 && bad==0) ? 0 : 1 }' fromATLAStoSolver/air-thermo.dat"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/GPB/IG-fixgas-gas-constant"
)
set_tests_properties(IG-fixgas-gas-constant PROPERTIES
    LABELS      "GPB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- GPB : IG-transport-CEA-species-without-data (transport = CEA with a mechanism species that has no transport data and exists in the thermo database: accepted, transport.dat equal to the one of the same mechanism with transport records) -------------
add_test(
    NAME    IG-transport-CEA-species-without-data
    COMMAND bash -c "rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh GPB && diff fromATLAStoSolver/transport.dat reference/transport.dat"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/GPB/IG-transport-CEA-species-without-data"
)
set_tests_properties(IG-transport-CEA-species-without-data PROPERTIES
    LABELS      "GPB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- GPB : IG-transport-CEA-nasa-names (transport = CEA with the names of nasa9.yaml, the default thermo database: Ar and He take their CEApolynomials records like N2, with no simplified law and no WARNING; transport.dat holds from 200 K the NASA CEA fits of lib/cea/data/trans.inp, within the print precision, and below 200 K the intervals that ATLAS adds to the three records and, below those, the viscosity rule and the Prandtl number of their lowest bound (src/GPB/cea_transport_rule.py). Reference: the product of GPB) -------------
add_test(
    NAME    IG-transport-CEA-nasa-names
    COMMAND bash -c "rm -rf fromATLAStoSolver && { ${CMAKE_SOURCE_DIR}/ATLAS.sh GPB > gpb.log 2>&1 || { cat gpb.log; false; }; } && { ! grep -F '[WARNING] GPB: transport = CEA' gpb.log; } && diff fromATLAStoSolver/transport.dat reference/transport.dat"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/GPB/IG-transport-CEA-nasa-names"
)
set_tests_properties(IG-transport-CEA-nasa-names PROPERTIES
    LABELS      "GPB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- GPB : IG-transport-CEA-aliases (transport = CEA with the capital names AR and HE of a Chemkin-style mechanism file, with the thermo records of the file and with thermo = Burcat: AR and HE take the records Ar and He through their aliases, with no WARNING; their columns equal those of Ar and He in IG-transport-CEA-nasa-names. References: the products of GPB, regression witnesses for the other columns, one per thermo: below the lowest conductivity bound of a record the conductivity keeps the Prandtl number of that bound with the specific heat of the run, so the H2O column, whose bound is 373.2 K and whose specific heat changes from 200 K, differs between the two thermo databases; the H2, O2, N2, AR and HE columns of the two runs are equal) -------------
add_test(
    NAME    IG-transport-CEA-aliases
    COMMAND bash -c "rm -rf fromATLAStoSolver _run-file-thermo && { ${CMAKE_SOURCE_DIR}/ATLAS.sh GPB > gpb.log 2>&1 || { cat gpb.log; false; }; } && { ! grep -F '[WARNING] GPB: transport = CEA' gpb.log; } && diff fromATLAStoSolver/transport.dat reference/transport.dat && bash check_columns.sh fromATLAStoSolver/transport.dat AR ../IG-transport-CEA-nasa-names/reference/transport.dat Ar && bash check_columns.sh fromATLAStoSolver/transport.dat HE ../IG-transport-CEA-nasa-names/reference/transport.dat He && mv fromATLAStoSolver _run-file-thermo && { ${CMAKE_SOURCE_DIR}/ATLAS.sh GPB --input burcat.ini > gpb-burcat.log 2>&1 || { cat gpb-burcat.log; false; }; } && { ! grep -F '[WARNING] GPB: transport = CEA' gpb-burcat.log; } && diff fromATLAStoSolver/transport.dat reference/transport-burcat.dat && for z in H2 O2 N2 AR HE; do bash check_columns.sh fromATLAStoSolver/transport.dat $z _run-file-thermo/transport.dat $z || exit 1; done"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/GPB/IG-transport-CEA-aliases"
)
set_tests_properties(IG-transport-CEA-aliases PROPERTIES
    LABELS      "GPB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- GPB : IG-transport-CEA-exact-names (transport = CEA with carbon monoxide CO and cobalt Co, NASA names that differ only in case, from a mechanism file: CO takes its CEApolynomials record and Co, which has none, the simplified law with its WARNING; the one WARNING of the run is that of Co) -------------
add_test(
    NAME    IG-transport-CEA-exact-names
    COMMAND bash -c "rm -rf fromATLAStoSolver && { ${CMAKE_SOURCE_DIR}/ATLAS.sh GPB > gpb.log 2>&1 || { cat gpb.log; false; }; } && { grep -q -F \"[WARNING] GPB: transport = CEA: no CEApolynomials record for species 'Co': simplified law applied\" gpb.log && test $(grep -c -F '[WARNING] GPB: transport = CEA' gpb.log) -eq 1 || { cat gpb.log; false; }; }"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/GPB/IG-transport-CEA-exact-names"
)
set_tests_properties(IG-transport-CEA-exact-names PROPERTIES
    LABELS      "GPB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- GPB : GPB-cea-transport-records (the index of the CEApolynomials records, without Cantera: on the database of the tree a name finds its record by name or alias, character by character (AR finds Ar, Co finds no record and not CO); a malformed record and a name or alias given twice are refused with their messages) -------------
add_test(
    NAME    GPB-cea-transport-records
    COMMAND bash -c "if [ -z \"\${ATLAS_PYTHON:-}\" ] && command -v conda >/dev/null 2>&1; then eval \"\$(conda shell.bash hook)\" && conda activate \"\${ATLAS_CONDA_ENV:-ct-env}\" || exit 1; fi; \"\${ATLAS_PYTHON:-python3}\" -B ${CMAKE_SOURCE_DIR}/test/tools/cea_transport_records_check.py ${CMAKE_SOURCE_DIR}"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/tools"
)
set_tests_properties(GPB-cea-transport-records PROPERTIES
    LABELS      "GPB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- GPB : database-cea-transport (database/transport/CEApolynomials.yaml equal to the transport file of NASA CEA, lib/cea/data/trans.inp: the same names, the same NASA intervals, counted also by the code V<n>C<n> of the source of the record, and the same coefficients, except the fits ATLAS defines itself: the records of ATLAS_RECORDS of test/tools/cea_trans_inp_check.py, where a new record absent from trans.inp is added, and the intervals with a source of their own, which come before the NASA intervals of their property, each ending where the next begins, the last at the lowest NASA bound; no name or alias twice; not run (exit 77) without the CEA submodule) -------------
add_test(
    NAME    database-cea-transport
    COMMAND bash -c "if [ -z \"\${ATLAS_PYTHON:-}\" ] && command -v conda >/dev/null 2>&1; then eval \"\$(conda shell.bash hook)\" && conda activate \"\${ATLAS_CONDA_ENV:-ct-env}\" || exit 1; fi; \"\${ATLAS_PYTHON:-python3}\" -B ${CMAKE_SOURCE_DIR}/test/tools/cea_trans_inp_check.py ${CMAKE_SOURCE_DIR}"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/tools"
)
set_tests_properties(database-cea-transport PROPERTIES
    LABELS      "GPB;regression"
    TIMEOUT     300
    SKIP_RETURN_CODE 77
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- GPB : GPB-cea-transport-low-temperature (the CEA transport tables below and above the intervals of a record, without Cantera, test/tools/cea_transport_low_temperature_check.py: the intervals with their own source in CEApolynomials.yaml increase strictly (exact minimum of the slope), join their neighbours in value and slope within the rounding error, and reproduce Lemmon and Jacobsen (2004) and Bich, Millat and Vogel (1990) within the bounds of the tool; every record gives positive rows from 1 K, increasing except a record whose viscosity falls at its lowest bound, with the Prandtl number constant below the lowest conductivity bound; the rule on records built in the tool: the three forms below the lowest viscosity bound, different bounds for viscosity and conductivity, the records that stop GPB with their messages, the malformed records handled without a stop) -------------
add_test(
    NAME    GPB-cea-transport-low-temperature
    COMMAND bash -c "if [ -z \"\${ATLAS_PYTHON:-}\" ] && command -v conda >/dev/null 2>&1; then eval \"\$(conda shell.bash hook)\" && conda activate \"\${ATLAS_CONDA_ENV:-ct-env}\" || exit 1; fi; \"\${ATLAS_PYTHON:-python3}\" -B ${CMAKE_SOURCE_DIR}/test/tools/cea_transport_low_temperature_check.py ${CMAKE_SOURCE_DIR}"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/tools"
)
set_tests_properties(GPB-cea-transport-low-temperature PROPERTIES
    LABELS      "GPB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- GPB : IG-transport-CEA-air-low-temperature (the air of the guide, N2 75.4, O2 23.3 and Ar 1.3 by mass, with transport = CEA: below the 200 K bound of the NASA fits, the viscosity at 100 K and 37 K and the conductivity at 100 K of the air zone within the bounds of check_air.py from the dilute-gas air of Lemmon and Jacobsen (2004); no WARNING or INFO line of transport = CEA) -------------
add_test(
    NAME    IG-transport-CEA-air-low-temperature
    COMMAND bash -c "rm -rf fromATLAStoSolver && { ${CMAKE_SOURCE_DIR}/ATLAS.sh GPB > gpb.log 2>&1 || { cat gpb.log; false; }; } && { ! grep -F 'GPB: transport = CEA' gpb.log; } && \"\${ATLAS_PYTHON:-python3}\" -B check_air.py fromATLAStoSolver/transport.dat air"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/GPB/IG-transport-CEA-air-low-temperature"
)
set_tests_properties(IG-transport-CEA-air-low-temperature PROPERTIES
    LABELS      "GPB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- GPB : IG-transport-CEA-falling-viscosity (transport = CEA with the mechanism CKJLR-10sp, whose species RP-1 has a CEApolynomials record with a viscosity that falls with temperature at its lowest bound, 270 K: with the default Tmin the table has rows below 270 K and one INFO line says that the viscosity keeps its 270 K value there; with Tmin = 300 there is no such row and no line) -------------
add_test(
    NAME    IG-transport-CEA-falling-viscosity
    COMMAND bash -c "rm -rf fromATLAStoSolver && { ${CMAKE_SOURCE_DIR}/ATLAS.sh GPB > gpb.log 2>&1 || { cat gpb.log; false; }; } && { test $(grep -c -F '[INFO] GPB: transport = CEA' gpb.log) -eq 1 && grep -q -F \"[INFO] GPB: transport = CEA: record 'RP-1': the viscosity of the record does not increase with temperature at its lowest bound 270 K\" gpb.log || { cat gpb.log; false; }; } && rm -rf fromATLAStoSolver && { ${CMAKE_SOURCE_DIR}/ATLAS.sh GPB --input tmin.ini > gpb-tmin.log 2>&1 || { cat gpb-tmin.log; false; }; } && { ! grep -F '[INFO] GPB: transport = CEA' gpb-tmin.log; }"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/GPB/IG-transport-CEA-falling-viscosity"
)
set_tests_properties(IG-transport-CEA-falling-viscosity PROPERTIES
    LABELS      "GPB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- GPB : PY-carbon-phenolic ([GPB-Pyrolysis<n>], the pyrolysis-gas tables of BC 506: the gas-only and strip tables of a
# carbon-phenolic makeup against the row sums, the elemental identity of gas-only, the other engine (cea for gas-only,
# Cantera for strip) at 1e-6 and the numbers of the brief at 5e-4 (check_pyrolysis.py), and the reference at 1e-8;
# side decks: strip without a hydrocarbon, T-min below and T-max above the polynomial range, an unnamed phase,
# log-spaced p; every refusal of the section with rc 1, its message, no product and no staging directory) -------------
add_test(
    NAME    PY-carbon-phenolic
    COMMAND bash run.sh ${CMAKE_SOURCE_DIR}/ATLAS.sh
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/GPB/PY-carbon-phenolic"
)
set_tests_properties(PY-carbon-phenolic PROPERTIES
    LABELS      "GPB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- GPB : CP-tmin-noninteger (a non-integer Tmin of a condensed phase is refused naming the key; the products of the ideal-gas phase before it, with an integer Tmin = 300, are not left behind) -------------
add_test(
    NAME    CP-tmin-noninteger
    COMMAND bash -c "rm -rf fromATLAStoSolver; if ${CMAKE_SOURCE_DIR}/ATLAS.sh GPB > gpb.log 2>&1; then cat gpb.log; false; else grep -q -F '[ERROR] key Tmin of section [GPB-Phase2]: Tmin = 300.5 is not an integer number of kelvin' gpb.log && ! grep -q 'section \\[GPB-Phase1\\]' gpb.log && test ! -e fromATLAStoSolver && ! ls -d .gpb-tmp-* 2>/dev/null; fi"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/GPB/CP-tmin-noninteger"
)
set_tests_properties(CP-tmin-noninteger PROPERTIES
    LABELS      "GPB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- GPB : GPB-tmin-range (Tmin at or below 0 K, or above Tmax, stops GPB naming the key (ideal gas and condensed phase)) -------------
add_test(
    NAME    GPB-tmin-range
    COMMAND bash -c "rm -rf fromATLAStoSolver; out=$(${CMAKE_SOURCE_DIR}/ATLAS.sh GPB --input tmin-zero.ini 2>&1); test $? -eq 1 && grep -q -F '[ERROR] key Tmin of section [GPB-Phase1]: Tmin = 0 is not a temperature above 0 K' <<< \"$out\" && out=$(${CMAKE_SOURCE_DIR}/ATLAS.sh GPB --input tmin-above-tmax.ini 2>&1); test $? -eq 1 && grep -q -F 'Tmin = 450 is above Tmax = 400' <<< \"$out\" && out=$(${CMAKE_SOURCE_DIR}/ATLAS.sh GPB --input cp-tmin-zero.ini 2>&1); test $? -eq 1 && grep -q -F 'Tmin = 0 is not a temperature above 0 K' <<< \"$out\""
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/GPB/GPB-tmin-range"
)
set_tests_properties(GPB-tmin-range PROPERTIES
    LABELS      "GPB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- GPB : IG-falloff-irreversible-orders (k_c = 0 on every row of an irreversible falloff reaction, > 0 on a reversible one, in the Lindemann and Troe tables; explicit orders of a phase FLINT runs with general end chemistry-info.txt as the orders block) -------------
add_test(
    NAME    IG-falloff-irreversible-orders
    COMMAND bash -c "rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh GPB > gpb.log 2>&1 && for f in Lindemann Troe; do awk 'BEGIN{z=0;bad=0} /^ZONE/{z++} /^ *[0-9]/{ if(z==1 && $4+0<=0) bad++; if(z==2 && $4+0!=0) bad++ } END{ if(z!=2) bad++; exit bad?1:0 }' fromATLAStoSolver/chemistry-$f.dat || exit 1; done && tail -n 4 fromATLAStoSolver/chemistry-info.txt | diff - expected-orders.txt"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/GPB/IG-falloff-irreversible-orders"
)
set_tests_properties(IG-falloff-irreversible-orders PROPERTIES
    LABELS      "GPB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- GPB : IG-orders-block-always (the orders block ends chemistry-info.txt whatever the phase name: a phase named like a compiled FLINT routine (WD) keeps its explicit orders) -------------
add_test(
    NAME    IG-orders-block-always
    COMMAND bash -c "rm -rf _run-hooked && mkdir _run-hooked && cp *.ini *.yaml *.txt _run-hooked/ 2>/dev/null; cd _run-hooked && ${CMAKE_SOURCE_DIR}/ATLAS.sh GPB --input hooked.ini > gpb.log 2>&1 && tail -n 4 fromATLAStoSolver/chemistry-info.txt | diff - expected-orders.txt"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/GPB/IG-falloff-irreversible-orders"
)
set_tests_properties(IG-orders-block-always PROPERTIES
    LABELS      "GPB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- GPB : GPB-falloff-form-refused (a falloff form other than Troe and Lindemann (here Tsang) stops GPB naming the reaction: the tables could not hold it) -------------
add_test(
    NAME    GPB-falloff-form-refused
    COMMAND bash -c "rm -rf _run-tsang && mkdir _run-tsang && cp *.ini *.yaml *.txt _run-tsang/ 2>/dev/null; cd _run-tsang && out=$(${CMAKE_SOURCE_DIR}/ATLAS.sh GPB --input tsang.ini 2>&1); test $? -eq 1 && grep -q -F '1 (H + O2 (+M) <=> HO2 (+M); falloff-Tsang)' <<< \"$out\" && test ! -e fromATLAStoSolver/chemistry-info.txt"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/GPB/IG-falloff-irreversible-orders"
)
set_tests_properties(GPB-falloff-form-refused PROPERTIES
    LABELS      "GPB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- GPB : IG-phase-file-name-hint (phase = takes the yaml file name: phase = WD-Andersen, the phase name inside WD-andersen.yaml, stops with an error that suggests WD-andersen) -------------
add_test(
    NAME    IG-phase-file-name-hint
    COMMAND bash -c "rm -rf fromATLAStoSolver; if ${CMAKE_SOURCE_DIR}/ATLAS.sh GPB > gpb.log 2>&1; then cat gpb.log; false; else grep -q -F 'did you mean phase = WD-andersen?' gpb.log; fi"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/GPB/IG-phase-file-name-hint"
)
set_tests_properties(IG-phase-file-name-hint PROPERTIES
    LABELS      "GPB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- GPB : IG-ct-equilibrium -------------
# The Cantera equilibrium of the tutorial (eq-of, eq-pressure, eq-fuel, eq-oxidizer): the phase holds the species of
# the H2/O2 flame above the mole-fraction threshold; phase and composition files as in the reference, thermo table written.
add_test(
    NAME    IG-ct-equilibrium
    COMMAND bash -c "rm -rf fromATLAStoSolver && { ${CMAKE_SOURCE_DIR}/ATLAS.sh GPB > gpb.log 2>&1 || { cat gpb.log; false; }; } && diff fromATLAStoSolver/gasmix-phase.txt reference/gasmix-phase.txt && diff fromATLAStoSolver/gasmix-composition.txt reference/gasmix-composition.txt && test -s fromATLAStoSolver/gasmix-thermo.dat"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/GPB/IG-ct-equilibrium"
)
set_tests_properties(IG-ct-equilibrium PROPERTIES
    LABELS      "GPB;regression;tutorial"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- GPB : IG-ct-equilibrium-inerts -------------
# Cantera equilibrium at a rich mixture (eq-of = 2) with inerts-mixing = true and add-species = N2: the cte-mixture
# pseudo-species has the mean molecular weight of the kept equilibrium species (H, H2, H2O), each with its own mass
# fraction, and the added N2 stays a separate species of the phase.
add_test(
    NAME    IG-ct-equilibrium-inerts
    COMMAND bash -c "rm -rf fromATLAStoSolver && { ${CMAKE_SOURCE_DIR}/ATLAS.sh GPB > gpb.log 2>&1 || { cat gpb.log; false; }; } && awk -v tol=1e-5 -f ${CMAKE_SOURCE_DIR}/test/numdiff.awk reference/gasmix-phase.txt fromATLAStoSolver/gasmix-phase.txt && diff fromATLAStoSolver/gasmix-composition.txt reference/gasmix-composition.txt && test -s fromATLAStoSolver/gasmix-thermo.dat"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/GPB/IG-ct-equilibrium-inerts"
)
set_tests_properties(IG-ct-equilibrium-inerts PROPERTIES
    LABELS      "GPB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- GPB : GPB-launcher-atlasdir (ATLAS.sh derives ATLASDIR from its own location and passes it to GPB when the environment does not set it) -------------
add_test(
    NAME    GPB-launcher-atlasdir
    COMMAND bash -c "rm -rf _run-env && mkdir _run-env && cp *.ini *.yaml *.txt _run-env/ 2>/dev/null; cd _run-env && env -u ATLASDIR ${CMAKE_SOURCE_DIR}/ATLAS.sh GPB > gpb.log 2>&1 && tail -n 4 fromATLAStoSolver/chemistry-info.txt | diff - expected-orders.txt"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/GPB/IG-falloff-irreversible-orders"
)
set_tests_properties(GPB-launcher-atlasdir PROPERTIES
    LABELS      "GPB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- GUI : GUI-icmodel (the ICB model of the GUI: every deck of the suite goes through the case document and back with
# ----       its ICB sections unchanged, the zone sections of an ICB block are never read as BCs, the keys the GUI
# ----       names are those of ICB's input reference, and the checks of the Initial stage flag no ICB deck the tool
# ----       accepts while catching the refusals the deck alone shows; standard library only, no Qt) -------------
add_test(
    NAME    GUI-icmodel
    COMMAND bash -c "\"\${ATLAS_PYTHON:-python3}\" -B ${CMAKE_SOURCE_DIR}/GUI/tests/test_icmodel.py"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}"
)
set_tests_properties(GUI-icmodel PROPERTIES
    LABELS      "GUI;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- GUI : GUI-icgeom (where the GUI puts the zones of an ICB block on the mesh: on random zone decks over a pure 2-D,
# ----       an extruded 2-D and a 3-D mesh, along every letter, the cells written after each zone, the count of cells
# ----       no zone writes and the first of them are those ICB reports; so are the plenum rows of the nozzle decks of
# ----       the suite and the cells of a zone a random profile table misses; numpy, no Qt; skipped (77) without numpy) ----
add_test(
    NAME    GUI-icgeom
    COMMAND bash -c "\"\${ATLAS_PYTHON:-python3}\" -B ${CMAKE_SOURCE_DIR}/GUI/tests/test_icgeom.py"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}"
)
set_tests_properties(GUI-icgeom PROPERTIES
    LABELS           "GUI;regression"
    TIMEOUT          300
    SKIP_RETURN_CODE 77
    ENVIRONMENT      "${_TEST_ENV}"
)

# ---- GUI : GUI-gpbthermo (the thermo key in the GPB model: the former spellings (model of a real fluid, SP-database) are renamed, each
# ----       section says what it means by thermo, a change of type drops a value the new family cannot take, and the pickers list the
# ----       substances of custom.py, of the case directory too; numpy, no Qt; skipped (77) without numpy) -------------
add_test(
    NAME    GUI-gpbthermo
    COMMAND bash -c "\"\${ATLAS_PYTHON:-python3}\" -B ${CMAKE_SOURCE_DIR}/GUI/tests/test_gpbthermo.py"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}"
)
set_tests_properties(GUI-gpbthermo PROPERTIES
    LABELS           "GUI;regression"
    TIMEOUT          300
    SKIP_RETURN_CODE 77
    ENVIRONMENT      "${_TEST_ENV}"
)

# ---- GUI : GUI-runner (how the GUI runs the tools: the checks before a run -- the mesh BCB and ICB read and the link to
# ----       the mesh on the screen, the phase files they read (those of the case directory, else those GPB writes into
# ----       fromATLAStoSolver/, there only those of the GPB phases of the deck), filelist.txt, a tool not built, the
# ----       GUI's errors by stage -- with the standard library only; ATLAS ICB typed in a shell leaves out the phase file
# ----       an earlier deck left in fromATLAStoSolver/, and reads it when the INI has no GPB phase; with PyQt6, a chain stops at the tool that fails, Stop ends the tool the launcher started and removes the
# ----       filelist.txt it made, BCB finds in fromATLAStoSolver/ the tables GPB wrote, nothing copied, ICB run by the GUI
# ----       writes what ATLAS ICB writes, and GPB then ICB run as a chain when
# ----       this Python has Cantera; the errors and warnings of a run land on the section, file, GPB phase or ICB block
# ----       they name, also as BCB and ICB print them on two refused decks of the suite) -------------
# ---- GUI : GUI-icfield (the initial field the GUI reads back from ICB: the colour scales, one hue running one way for a
# ----       magnitude and two arms of equal lightness about a grey for a signed quantity; on fields ICB writes from decks of
# ----       the suite, ASCII Tecplot and VTK alike, every zone on its block and the deck given back -- p, T from total
# ----       conditions, the Mach number under a variable cp, the mass fractions; numpy; skipped (77) without numpy) ------
add_test(
    NAME    GUI-icfield
    COMMAND bash -c "\"\${ATLAS_PYTHON:-python3}\" -B ${CMAKE_SOURCE_DIR}/GUI/tests/test_icfield.py"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}"
)
set_tests_properties(GUI-icfield PROPERTIES
    LABELS           "GUI;regression"
    TIMEOUT          300
    SKIP_RETURN_CODE 77
    ENVIRONMENT      "${_TEST_ENV}"
)

add_test(
    NAME    GUI-runner
    COMMAND bash -c "\"\${ATLAS_PYTHON:-python3}\" -B ${CMAKE_SOURCE_DIR}/GUI/tests/test_runner.py"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}"
)
set_tests_properties(GUI-runner PROPERTIES
    LABELS      "GUI;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- GUI : GUI-outputs (what the GUI reads back of GPB and BCB: the tables of a gas, a condensed, a solid phase and the
# ----       (p, h) grid of a real fluid, the thermodynamics and the transport of a gas as one sheet, the reactions named
# ----       from chemistry-info.txt; the BC id of every cell of every face of a boundary file whatever the payload lines
# ----       in between (of a chimera or cut-overlap record: its donor counts), the tables a dispersed phase repeats,
# ----       the blocks of a phase placed on the mesh, a multigrid level
# ----       drawn on its cells; the scales of the plots and the cases remembered (with PyQt6); GPB writes Cantera's cp
# ----       of O2 (with Cantera) and BCB the id each face of a suite deck implies; numpy; skipped (77) without it) ------
add_test(
    NAME    GUI-outputs
    COMMAND bash -c "\"\${ATLAS_PYTHON:-python3}\" -B ${CMAKE_SOURCE_DIR}/GUI/tests/test_outputs.py"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}"
)
set_tests_properties(GUI-outputs PROPERTIES
    LABELS           "GUI;regression"
    TIMEOUT          300
    SKIP_RETURN_CODE 77
    ENVIRONMENT      "${_TEST_ENV}"
)

# ---- GUI : GUI-layout (the window on simulated laptop screens, at three text sizes, as fitted and at its smallest: the
# ----       stages, the header and the status bar are searched for a widget squeezed below the least it asks for, a label
# ----       or button narrower than its text, and text printed over text -- on a case with a mechanism of sixty reactions,
# ----       a real fluid, a mesh, a boundary file and a state; the blocks the Initial counter of the status bar counts;
# ----       the elided label; offscreen, with PyQt6 and pyvistaqt; skipped (77) without them) -------------------------
add_test(
    NAME    GUI-layout
    COMMAND bash -c "\"\${ATLAS_PYTHON:-python3}\" -B ${CMAKE_SOURCE_DIR}/GUI/tests/test_layout.py"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}"
)
set_tests_properties(GUI-layout PROPERTIES
    LABELS           "GUI;regression"
    TIMEOUT          600
    SKIP_RETURN_CODE 77
    ENVIRONMENT      "${_TEST_ENV}"
)

# ===========================================================================
#  The cases the tutorials run (docs/tutorials): label "tutorial"
#
#  Every page of the tutorials copies the files of a case of the suite and runs one tool on them. The pages that run a
#  case as it is are held by its test (labelled "tutorial" too); the pages that write an INI of their own find it in
#  test/tutorials/<page>/, shown on the page from that file, and run it here on the files of the case they name. The
#  large tables and fields are compared on a sample (test/sample_rows.awk: the header lines and one value in 250, or
#  in 97 for a field, whose step must not follow the mesh), against the same sample of the reference run.
#
#    ctest -L tutorial
# ===========================================================================

# ---- GPB : IG-fixgas (tutorial Fixed-Gas Mixture: two species from gamma, mw, mil, kl) -------------
add_test(
    NAME    IG-fixgas
    COMMAND bash -c "rm -rf fromATLAStoSolver && { ${CMAKE_SOURCE_DIR}/ATLAS.sh GPB > gpb.log 2>&1 || { cat gpb.log; false; }; } && diff fromATLAStoSolver/gasmix-phase.txt reference/gasmix-phase.txt && diff fromATLAStoSolver/gasmix-composition.txt reference/gasmix-composition.txt && for t in thermo transport; do awk -v tol=1e-9 -f ${CMAKE_SOURCE_DIR}/test/numdiff.awk reference/sampled-gasmix-$t.dat <(awk -f ${CMAKE_SOURCE_DIR}/test/sample_rows.awk fromATLAStoSolver/gasmix-$t.dat) || exit 1; done"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/GPB/IG-fixgas"
)
set_tests_properties(IG-fixgas PROPERTIES
    LABELS      "GPB;regression;tutorial"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- GPB : IG-reactive (tutorial Cantera Ideal-Gas: a mechanism read by Cantera, NASA9 thermo, Cantera transport) ---
# The tables (12 MB) are compared on a sample: the rows of every 250 K of each species, reaction and species pair.
add_test(
    NAME    IG-reactive
    COMMAND bash -c "rm -rf fromATLAStoSolver && { ${CMAKE_SOURCE_DIR}/ATLAS.sh GPB > gpb.log 2>&1 || { cat gpb.log; false; }; } && diff fromATLAStoSolver/phase.txt reference/phase.txt && diff fromATLAStoSolver/composition.txt reference/composition.txt && awk -v tol=1e-5 -f ${CMAKE_SOURCE_DIR}/test/numdiff.awk reference/chemistry-info.txt fromATLAStoSolver/chemistry-info.txt && for t in thermo transport diffusion chemistry-Arrhenius; do awk -v tol=1e-5 -f ${CMAKE_SOURCE_DIR}/test/numdiff.awk reference/sampled-$t.dat <(awk -f ${CMAKE_SOURCE_DIR}/test/sample_rows.awk fromATLAStoSolver/$t.dat) || exit 1; done"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/GPB/IG-reactive"
)
set_tests_properties(IG-reactive PROPERTIES
    LABELS      "GPB;regression;tutorial"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- GPB : IG-gri30 (GRI-Mech 3.0 is a mechanism of the database that the Cantera of ATLAS ships, not a file of database/chemistry: `reactions = gri30`
# ----       resolves by name; the chemistry-info file names the phase and counts 53 species and 325 reactions) -------------
add_test(
    NAME    IG-gri30
    COMMAND bash -c "rm -rf _run-test && mkdir _run-test && cp input.ini _run-test/ && cd _run-test && { ${CMAKE_SOURCE_DIR}/ATLAS.sh GPB > gpb.log 2>&1 || { cat gpb.log; false; }; } && [ \"$(sed -n 1p fromATLAStoSolver/gas-chemistry-info.txt)\" = gri30 ] && grep -q -x 'N.ro species = 53' fromATLAStoSolver/gas-chemistry-info.txt && grep -q -x 'N.ro reactions = 325' fromATLAStoSolver/gas-chemistry-info.txt"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/GPB/IG-gri30"
)
set_tests_properties(IG-gri30 PROPERTIES
    LABELS      "GPB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- GPB : IG-mixture-HG (tutorial Heavy-Gas Mixture: air and liquid alumina as one gas of mean properties) ---------
add_test(
    NAME    IG-mixture-HG
    COMMAND bash -c "rm -rf fromATLAStoSolver && { ${CMAKE_SOURCE_DIR}/ATLAS.sh GPB > gpb.log 2>&1 || { cat gpb.log; false; }; } && diff fromATLAStoSolver/phase.txt reference/phase.txt && diff fromATLAStoSolver/composition.txt reference/composition.txt && for t in thermo transport; do awk -v tol=1e-5 -f ${CMAKE_SOURCE_DIR}/test/numdiff.awk reference/sampled-$t.dat <(awk -f ${CMAKE_SOURCE_DIR}/test/sample_rows.awk fromATLAStoSolver/$t.dat) || exit 1; done"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/GPB/IG-mixture-HG"
)
set_tests_properties(IG-mixture-HG PROPERTIES
    LABELS      "GPB;regression;tutorial"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- GPB : SP-Tvar (tutorial Solid Phase: uranium carbide from custom.py) -------------
add_test(
    NAME    SP-Tvar
    COMMAND bash -c "rm -rf fromATLAStoSolver && { ${CMAKE_SOURCE_DIR}/ATLAS.sh GPB > gpb.log 2>&1 || { cat gpb.log; false; }; } && diff fromATLAStoSolver/solido-phase.txt reference/solido-phase.txt && awk -v tol=1e-9 -f ${CMAKE_SOURCE_DIR}/test/numdiff.awk reference/sampled-solido-properties.dat <(awk -f ${CMAKE_SOURCE_DIR}/test/sample_rows.awk fromATLAStoSolver/solido-properties.dat)"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/GPB/SP-Tvar"
)
set_tests_properties(SP-Tvar PROPERTIES
    LABELS      "GPB;regression;tutorial"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- GPB : SP-database-alias (thermo = SP-database, the former name of thermo = custom: same tables as SP-Tvar, and a WARNING) -------------
add_test(
    NAME    SP-database-alias
    COMMAND bash -c "rm -rf _run-alias && mkdir _run-alias && sed 's/^thermo = custom/thermo = SP-database/' input.ini > _run-alias/input.ini && cd _run-alias && { ${CMAKE_SOURCE_DIR}/ATLAS.sh GPB > gpb.log 2>&1 || { cat gpb.log; false; }; } && grep -q -F 'thermo = SP-database is deprecated: write thermo = custom' gpb.log && diff fromATLAStoSolver/solido-phase.txt ../reference/solido-phase.txt && awk -v tol=1e-9 -f ${CMAKE_SOURCE_DIR}/test/numdiff.awk ../reference/sampled-solido-properties.dat <(awk -f ${CMAKE_SOURCE_DIR}/test/sample_rows.awk fromATLAStoSolver/solido-properties.dat)"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/GPB/SP-Tvar"
)
set_tests_properties(SP-database-alias PROPERTIES
    LABELS      "GPB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- GPB : CP-custom (thermo = custom with a custom.py in the case directory: a liquid with p_sat and a Graphite that replaces the shipped one,
# ----       checked against their formulas; an absolute enthalpy; the refusals of mixed enthalpy data, an unknown material, a negative cp
# ----       and a custom.py that fails) -------------
add_test(
    NAME    CP-custom
    COMMAND bash run.sh ${CMAKE_SOURCE_DIR}/ATLAS.sh
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/GPB/CP-custom"
)
set_tests_properties(CP-custom PROPERTIES
    LABELS      "GPB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- GPB : custom-contract (the contract that custom_classes.py declares (inputs, outputs, units, valid values) is stated in the docs, is
# ----       implemented by every shipped material, and is enforced: a negative cp and a missing rho are refused, naming function and temperature;
# ----       numpy (of the conda environment, as ATLAS.sh), and Cantera for the transport units; skipped (77) without numpy) -------------
add_test(
    NAME    custom-contract
    COMMAND bash -c "if [ -z \"\${ATLAS_PYTHON:-}\" ] && command -v conda >/dev/null 2>&1; then eval \"\$(conda shell.bash hook)\" && conda activate \"\${ATLAS_CONDA_ENV:-ct-env}\" || exit 1; fi; \"\${ATLAS_PYTHON:-python3}\" -B ${CMAKE_SOURCE_DIR}/test/GPB/custom-contract/check.py ${CMAKE_SOURCE_DIR}"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/GPB/custom-contract"
)
set_tests_properties(custom-contract PROPERTIES
    LABELS           "GPB;regression"
    TIMEOUT          300
    SKIP_RETURN_CODE 77
    ENVIRONMENT      "${_TEST_ENV}"
)

# ---- GPB : IG-custom (the species N2 and O2 of a custom.py, with the NASA 7-coefficient polynomials of Cantera's nasa_gas.yaml, write the
# ----       same thermo.dat, transport.dat, phase.txt and composition.txt as thermo = NASA7; with CEA-file, thermo = custom is ignored
# ----       without being loaded: a WARNING and the reference files of ceafile-reactive-OG) -------------
add_test(
    NAME    IG-custom
    COMMAND bash run.sh ${CMAKE_SOURCE_DIR}/ATLAS.sh
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/GPB/IG-custom"
)
set_tests_properties(IG-custom PROPERTIES
    LABELS      "GPB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- GPB : RF-custom (a RealFluid of a custom.py, a calorically perfect gas, against its closed form; without a speed of sound: 500 m/s and a WARNING) -------------
add_test(
    NAME    RF-custom
    COMMAND bash run.sh ${CMAKE_SOURCE_DIR}/ATLAS.sh
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/GPB/RF-custom"
)
set_tests_properties(RF-custom PROPERTIES
    LABELS      "GPB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- GPB : RF-constant (thermo = constant: cp, rho, mu, k and a given in the section, against the constants; without a: 500 m/s and a WARNING; missing or negative: refused) -------------
add_test(
    NAME    RF-constant
    COMMAND bash run.sh ${CMAKE_SOURCE_DIR}/ATLAS.sh
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/GPB/RF-constant"
)
set_tests_properties(RF-constant PROPERTIES
    LABELS      "GPB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- GPB : IG-fixgas-mil-alone (a fixed species given mil without kl or Pr stops GPB naming the key; no product) -------------
add_test(
    NAME    IG-fixgas-mil-alone
    COMMAND bash -c "rm -rf fromATLAStoSolver && ! ${CMAKE_SOURCE_DIR}/ATLAS.sh GPB > gpb.log 2>&1 && grep -q -F '[ERROR] key mil of section [GPB-Phase1]: mil gives the viscosity of the fixed species' gpb.log && test ! -e fromATLAStoSolver"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/GPB/IG-fixgas-mil-alone"
)
set_tests_properties(IG-fixgas-mil-alone PROPERTIES
    LABELS      "GPB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- GPB : IG-fixgas-sutherland (mil-law = sutherland on two fixed species: the transport table against the law, with the conductivity from Pr and from kl; the check fails on the table of another S-mil; the refusals of the law's keys) -------------
add_test(
    NAME    IG-fixgas-sutherland
    COMMAND bash run.sh ${CMAKE_SOURCE_DIR}/ATLAS.sh
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/GPB/IG-fixgas-sutherland"
)
set_tests_properties(IG-fixgas-sutherland PROPERTIES
    LABELS      "GPB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- GPB : RF-thermo-key (a real-fluid section selects its source with thermo; model, its former name, gives the same tables and a WARNING;
# ----       thermo and model that differ are refused; Redlich-Kwong of Cantera on a 4 x 4 grid) -------------
add_test(
    NAME    RF-thermo-key
    COMMAND bash check_key.sh ${CMAKE_SOURCE_DIR}/ATLAS.sh
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/GPB/RF-co2-cantera"
)
set_tests_properties(RF-thermo-key PROPERTIES
    LABELS      "GPB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- GPB : RF-co2 (tutorial Real-Fluid Phase: CO2 tables on a 40 x 40 grid of pressure and enthalpy, from CoolProp) -------
# The tables are written one value per line (DATAPACKING=BLOCK): one value in 100 is compared.
add_test(
    NAME    RF-co2
    COMMAND bash -c "rm -rf fromATLAStoSolver && { ${CMAKE_SOURCE_DIR}/ATLAS.sh GPB > gpb.log 2>&1 || { cat gpb.log; false; }; } && diff fromATLAStoSolver/co2-phase.txt reference/co2-phase.txt && for t in thermo transport; do awk -v tol=1e-5 -f ${CMAKE_SOURCE_DIR}/test/numdiff.awk reference/sampled-co2-$t.dat <(awk -v every=100 -f ${CMAKE_SOURCE_DIR}/test/sample_rows.awk fromATLAStoSolver/co2-$t.dat) || exit 1; done"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/GPB/RF-co2"
)
set_tests_properties(RF-co2 PROPERTIES
    LABELS      "GPB;regression;tutorial"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- BCB : IG-2D (tutorial Inlets, Outlets and Walls: four blocks, mass-flux inlets, a wall, an outlet) -------------
add_test(
    NAME    IG-2D
    COMMAND bash -c "rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh BCB > bcb.log 2>&1 && diff fromATLAStoSolver/bc.txt reference/bc.txt"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/BCB/IG-2D"
)
set_tests_properties(IG-2D PROPERTIES
    LABELS      "BCB;regression;tutorial"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- BCB : IG-multipatch-2D (tutorial Several Conditions on One Face: six patches of an injector plate along r and theta) ---------
add_test(
    NAME    IG-multipatch-2D
    COMMAND bash -c "rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh BCB > bcb.log 2>&1 && diff fromATLAStoSolver/bc.txt reference/bc.txt"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/BCB/IG-multipatch-2D"
)
set_tests_properties(IG-multipatch-2D PROPERTIES
    LABELS      "BCB;regression;tutorial"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- BCB : IG-multipatch-gap (the deck of IG-multipatch-2D with the last range moved from 12.5 to 20 mm: the cells
# ----       between lie in no range of the face; BCB stops naming the face, their count and the first of them, and
# ----       writes nothing, where it wrote them 0, a face with no BC) -------------
add_test(
    NAME    IG-multipatch-gap
    COMMAND bash -c "rm -rf _run-gap && mkdir _run-gap && cp mesh.tec phase.txt _run-gap/ && sed 's/^range6 = 12.5d-3 50.0d-3/range6 = 20.0d-3 50.0d-3/' input.ini > _run-gap/input.ini && cd _run-gap && if ${CMAKE_SOURCE_DIR}/ATLAS.sh BCB > bcb.log 2>&1; then cat bcb.log; false; else grep -q -F '[ERROR] block 1 face 1 ([plate]): 300 of its 960 cells lie in none of the ranges of its patches and would be written 0 (no BC)' bcb.log && test ! -e fromATLAStoSolver/bc.txt; fi"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/BCB/IG-multipatch-2D"
)
set_tests_properties(IG-multipatch-gap PROPERTIES
    LABELS      "BCB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- BCB : IG-multipatch-overlap (the deck of IG-multipatch-2D with range1 over the whole face: every cell of the plate
# ----       is in the range of inj1 and of a later patch, and takes the first, inj1 (404), as bc-setup.md says; a later
# ----       patch built such a cell again and BCB stopped on a record allocated twice) -------------
add_test(
    NAME    IG-multipatch-overlap
    COMMAND bash -c "rm -rf _run-overlap && mkdir _run-overlap && cp mesh.tec phase.txt _run-overlap/ && sed 's/^range1 = 0.0 1.5d-3 -30.0 30.0/range1 = 0.0 50.0d-3 -30.0 30.0/' input.ini > _run-overlap/input.ini && cd _run-overlap && { ${CMAKE_SOURCE_DIR}/ATLAS.sh BCB > bcb.log 2>&1 || { cat bcb.log; false; }; } && test \"$(awk '$1 == 1 && $5 == 1 && NF == 6 {print $6}' fromATLAStoSolver/bc.txt | sort | uniq -c | tr -s ' ')\" = ' 960 404'"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/BCB/IG-multipatch-2D"
)
set_tests_properties(IG-multipatch-overlap PROPERTIES
    LABELS      "BCB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- BCB : IG-chimera-off (the deck of IG-chimera with BC-chimera = false: the chimera faces of both blocks would keep
# ----       100, the placeholder of a face before its search; BCB stops naming each, and writes nothing) -------------
add_test(
    NAME    IG-chimera-off
    COMMAND bash -c "rm -rf _run-off && mkdir _run-off && cp mesh.tec phase.txt _run-off/ && sed 's/^BC-chimera *=.*/BC-chimera = false/' input.ini > _run-off/input.ini && cd _run-off && if ${CMAKE_SOURCE_DIR}/ATLAS.sh BCB > bcb.log 2>&1; then cat bcb.log; false; else grep -q -F '[ERROR] block 1 face 4 ([chimera]) is declared chimera, but BC-chimera = false: 50 of its cells match no cell of another block' bcb.log && grep -q -F '[ERROR] block 2 face 3 ([chimera]) is declared chimera' bcb.log && test ! -e fromATLAStoSolver/bc.txt; fi"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/BCB/IG-chimera"
)
set_tests_properties(IG-chimera-off PROPERTIES
    LABELS      "BCB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- BCB : IG-xtheta-variable-T (tutorial Boundary Data From Tables: a wall temperature read from a table over x and
# ----       theta, 302 on the cells of the face; the interpolated temperatures differ in the last digit where the compiler
# ----       fuses other multiply-adds -- 1e-16 between aarch64 and a build without FMA -- hence numdiff.awk) -------------
add_test(
    NAME    IG-xtheta-variable-T
    COMMAND bash -c "rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh BCB > bcb.log 2>&1 && awk -v tol=1e-12 -f ${CMAKE_SOURCE_DIR}/test/numdiff.awk reference/bc.txt fromATLAStoSolver/bc.txt"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/BCB/IG-xtheta-variable-T"
)
set_tests_properties(IG-xtheta-variable-T PROPERTIES
    LABELS      "BCB;regression;tutorial"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- BCB : IG-inflow-p0time (tutorial Boundary Data From Tables: a total pressure read from a time table, 402) ------
add_test(
    NAME    IG-inflow-p0time
    COMMAND bash -c "rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh BCB > bcb.log 2>&1 && diff fromATLAStoSolver/bc.txt reference/bc.txt"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/BCB/IG-inflow-p0time"
)
set_tests_properties(IG-inflow-p0time PROPERTIES
    LABELS      "BCB;regression;tutorial"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- BCB : IG-periodic (tutorial Connections and Periodic Faces: connections between blocks and a periodic pair) ----
add_test(
    NAME    IG-periodic
    COMMAND bash -c "rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh BCB > bcb.log 2>&1 && diff fromATLAStoSolver/bc.txt reference/bc.txt"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/BCB/IG-periodic"
)
set_tests_properties(IG-periodic PROPERTIES
    LABELS      "BCB;regression;tutorial"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- BCB : IG-periodic-rotated -------------
# One 60-degree sector of a helical annulus about x (make-mesh.py): the two periodic faces are helicoids turned by the
# sector angle, with cells 3 times longer along the axis than along the radius. Each cell takes the cell of the other
# face with the same face indices and the identity orientation 1 0 0 1; the products of the bases of the two turned
# faces would round to steps of -3 to 3 along the face. In not-images/ (make-mesh.py --not-images) the radial nodes of
# face 2 are graded differently: the faces are not images by a rigid motion, and BCB stops without writing bc.txt.
add_test(
    NAME    IG-periodic-rotated
    COMMAND bash -c "rm -rf fromATLAStoSolver not-images/fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh BCB > bcb.log 2>&1 && diff fromATLAStoSolver/bc.txt reference/bc.txt && grep -q -F 'Periodic faces: block 1 face 1 <- block 1 face 2: rotation   60.000000 deg' bcb.log && cd not-images && ! ${CMAKE_SOURCE_DIR}/ATLAS.sh BCB > bcb.log 2>&1 && grep -q -F '[ERROR] periodic faces: block 1 face 1 and block 1 face 2 are not images by a rigid motion' bcb.log && test ! -e fromATLAStoSolver/bc.txt"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/BCB/IG-periodic-rotated"
)
set_tests_properties(IG-periodic-rotated PROPERTIES
    LABELS      "BCB;regression"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- BCB : tutorial-reservoir-inlets (tutorial Inlets From Reservoir Conditions: the three inlets of one reservoir,
# ----       401, 405 and 420, on the mesh and table of IG-nozzle-arearatio) -------------
add_test(
    NAME    tutorial-reservoir-inlets
    COMMAND bash -c "rm -rf _run-tutorial && mkdir _run-tutorial && cp ../../BCB/IG-nozzle-arearatio/{mesh.tec,phase.txt,thermo.dat} *.ini _run-tutorial/ && cd _run-tutorial && for c in subsonic supersonic nozzle; do ${CMAKE_SOURCE_DIR}/ATLAS.sh BCB -i $c.ini > bcb-$c.log 2>&1 || { cat bcb-$c.log; exit 1; }; awk -v tol=1e-12 -f ${CMAKE_SOURCE_DIR}/test/numdiff.awk ../reference/bc-$c.txt fromATLAStoSolver/bc.txt || exit 1; done"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/tutorials/bcb-reservoir-inlets"
)
set_tests_properties(tutorial-reservoir-inlets PROPERTIES
    LABELS      "BCB;regression;tutorial"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- ICB : IG-2D (a uniform state per block on the four blocks of BCB's IG-2D) -------------
add_test(
    NAME    ICB-IG-2D
    COMMAND bash -c "rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh ICB > icb.log 2>&1 && awk -v tol=1e-12 -f ${CMAKE_SOURCE_DIR}/test/numdiff.awk reference/sampled-ic.tec <(awk -v every=97 -f ${CMAKE_SOURCE_DIR}/test/sample_rows.awk fromATLAStoSolver/ic.tec)"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/ICB/IG-2D"
)
set_tests_properties(ICB-IG-2D PROPERTIES
    LABELS      "ICB;regression;tutorial"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- ICB : IG-nozzle2D (the nozzle law of a 2-D nozzle from its reservoir, with k-omega turbulence) -------------
add_test(
    NAME    IG-nozzle2D
    COMMAND bash -c "rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh ICB > icb.log 2>&1 && awk -v tol=1e-12 -f ${CMAKE_SOURCE_DIR}/test/numdiff.awk reference/sampled-ic.tec <(awk -v every=97 -f ${CMAKE_SOURCE_DIR}/test/sample_rows.awk fromATLAStoSolver/ic.tec)"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/ICB/IG-nozzle2D"
)
set_tests_properties(IG-nozzle2D PROPERTIES
    LABELS      "ICB;regression;tutorial"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- ICB : tutorial-uniform, tutorial-nozzle, tutorial-zones, tutorial-particles (tutorials A Uniform State, Block by
# ----       Block; Nozzle Flow; Zones in a Block; A Gas With Particles: the INI of each page on the mesh and phase files
# ----       of IG-2D, IG-nozzle2D, IG-multizone and IG+DP) -------------
foreach(_t uniform nozzle zones particles)
    if(_t STREQUAL "uniform")
        set(_files "../../ICB/IG-2D/{mesh.p3d,phase.txt,thermo.dat}")
        set(_fields "ic")
    elseif(_t STREQUAL "nozzle")
        set(_files "../../ICB/IG-nozzle2D/{mesh.tec,phase.txt,thermo.dat}")
        set(_fields "ic")
    elseif(_t STREQUAL "zones")
        set(_files "../../ICB/IG-multizone/{mesh.tec,gas-phase.txt,gas-thermo.dat}")
        set(_fields "gas-ic")
    else()
        set(_files "../../ICB/IG+DP/{mesh.tec,gas-phase.txt,gas-thermo.dat,particles-phase.txt,particles-properties.dat}")
        set(_fields "gas-ic particles-ic")
    endif()
    add_test(
        NAME    tutorial-${_t}
        COMMAND bash -c "rm -rf _run-tutorial && mkdir _run-tutorial && cp ${_files} input.ini _run-tutorial/ && cd _run-tutorial && { ${CMAKE_SOURCE_DIR}/ATLAS.sh ICB > icb.log 2>&1 || { cat icb.log; false; }; } && for f in ${_fields}; do awk -v tol=1e-12 -f ${CMAKE_SOURCE_DIR}/test/numdiff.awk ../reference/sampled-$f.tec <(awk -v every=97 -f ${CMAKE_SOURCE_DIR}/test/sample_rows.awk fromATLAStoSolver/$f.tec) || exit 1; done"
        WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/tutorials/icb-${_t}"
    )
    set_tests_properties(tutorial-${_t} PROPERTIES
        LABELS      "ICB;regression;tutorial"
        TIMEOUT     300
        ENVIRONMENT "${_TEST_ENV}"
    )
endforeach()

# ---- STB : uniform (tutorial A Volumetric Heat Source: one volumetric source over the whole block) -------------
add_test(
    NAME    STB-uniform
    COMMAND bash -c "rm -rf fromATLAStoSolver && ${CMAKE_SOURCE_DIR}/ATLAS.sh STB > stb.log 2>&1 && awk -v tol=1e-12 -f ${CMAKE_SOURCE_DIR}/test/numdiff.awk reference/sampled-st.tec <(awk -v every=97 -f ${CMAKE_SOURCE_DIR}/test/sample_rows.awk fromATLAStoSolver/st.tec)"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/STB/uniform"
)
set_tests_properties(STB-uniform PROPERTIES
    LABELS      "STB;regression;tutorial"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- MDB : tutorial-mdb-split (tutorial A Case for MPI: GPB, BCB, ICB and MDB from one INI on the mesh of split-solution;
# ----       the split field carries the field ICB wrote, cell by cell, and the map and the split BC file are the
# ----       reference ones; label GPB too: GPB runs, and needs the conda environment) -------------
add_test(
    NAME    tutorial-mdb-split
    COMMAND bash -c "rm -rf _run-tutorial && mkdir _run-tutorial && cp ../../MDB/split-solution/mesh.tec input.ini _run-tutorial/ && cd _run-tutorial && { ${CMAKE_SOURCE_DIR}/ATLAS.sh GPB BCB ICB MDB > run.log 2>&1 || { cat run.log; false; }; } && python3 ${CMAKE_SOURCE_DIR}/scripts/check-split.py fromATLAStoSolver/gas-ic.tec fromATLAStoSolver/gas-ic-split.tec fromATLAStoSolver/decomposition.map && python3 ${CMAKE_SOURCE_DIR}/scripts/check-bc.py fromATLAStoSolver/INPUT-split/gas-bc.txt && diff fromATLAStoSolver/decomposition.map ../reference/decomposition.map && diff fromATLAStoSolver/INPUT-split/gas-bc.txt ../reference/gas-bc-split.txt"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/tutorials/mdb-split"
)
set_tests_properties(tutorial-mdb-split PROPERTIES
    LABELS      "MDB;GPB;regression;tutorial"
    TIMEOUT     300
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- KAnT : KAnT-equilibrium (tutorial Checking a Mechanism: the HP equilibrium of three mechanisms at 20 chamber
# ----       pressures) and tutorial-kant-ignition (the ignition delay of two mechanisms at 10 initial temperatures).
# ----       Cantera integrates them: the delays, far below 1 s, are compared with a relative tolerance only, of 5 %: KAnT
# ----       takes the first state past T0 + 300 K of those it stores, one every ten steps of the integrator, and another
# ----       Cantera build takes other steps -- storing every step moves the delays by up to 1.2 %, an rtol 30 % larger by
# ----       1.1 %. Both need the conda environment (Cantera), as the GPB-labelled tests do ----------
add_test(
    NAME    KAnT-equilibrium
    COMMAND bash -c "rm -rf _run-test && mkdir _run-test && cp input.ini _run-test/ && cd _run-test && { ${CMAKE_SOURCE_DIR}/ATLAS.sh KAnT > kant.log 2>&1 || { cat kant.log; false; }; } && awk -v tol=1e-5 -f ${CMAKE_SOURCE_DIR}/test/numdiff.awk ../reference/KAnT-out.dat KAnT-out.dat"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/KAnT/equilibrium"
)
add_test(
    NAME    tutorial-kant-ignition
    COMMAND bash -c "rm -rf _run-tutorial && mkdir _run-tutorial && cp input.ini _run-tutorial/ && cd _run-tutorial && { ${CMAKE_SOURCE_DIR}/ATLAS.sh KAnT > kant.log 2>&1 || { cat kant.log; false; }; } && awk -v tol=5e-2 -v rel=1 -f ${CMAKE_SOURCE_DIR}/test/numdiff.awk ../reference/KAnT-out.dat KAnT-out.dat"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/tutorials/kant-ignition"
)
set_tests_properties(KAnT-equilibrium tutorial-kant-ignition PROPERTIES
    LABELS      "KAnT;regression;tutorial"
    TIMEOUT     600
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- KAnT : KAnT-ignition-JLR (the ignition delay of the JLR mechanisms, which KAnT runs in their Cantera form JLR-*-ct.yaml, at
# ----       10 initial temperatures: every case ignites, the run ends, and the integrator stopping after the ignition (CH4^0.5) is one
# ----       WARNING per mechanism; delays compared with a relative tolerance of 5 %, as tutorial-kant-ignition) ----------
add_test(
    NAME    KAnT-ignition-JLR
    COMMAND bash -c "rm -rf _run-test && mkdir _run-test && cp input.ini _run-test/ && cd _run-test && { ${CMAKE_SOURCE_DIR}/ATLAS.sh KAnT > kant.log 2>&1 || { cat kant.log; false; }; } && ! grep -q 'before the ignition' kant.log && [ $(grep -c 'stopped after the ignition' kant.log) -le 2 ] && awk -v tol=5e-2 -v rel=1 -f ${CMAKE_SOURCE_DIR}/test/numdiff.awk ../reference/KAnT-out.dat KAnT-out.dat"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/KAnT/ignition_delay_jlr"
)
set_tests_properties(KAnT-ignition-JLR PROPERTIES
    LABELS      "KAnT;regression"
    TIMEOUT     600
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- KAnT : KAnT-ignition-gri30 (the ignition delay of GRI-Mech 3.0, read by name from the Cantera of ATLAS, at 3 initial temperatures; relative tolerance of 5 %) ----------
add_test(
    NAME    KAnT-ignition-gri30
    COMMAND bash -c "rm -rf _run-test && mkdir _run-test && cp input.ini _run-test/ && cd _run-test && { ${CMAKE_SOURCE_DIR}/ATLAS.sh KAnT > kant.log 2>&1 || { cat kant.log; false; }; } && awk -v tol=5e-2 -v rel=1 -f ${CMAKE_SOURCE_DIR}/test/numdiff.awk ../reference/KAnT-out.dat KAnT-out.dat"
    WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/test/KAnT/ignition_delay_gri30"
)
set_tests_properties(KAnT-ignition-gri30 PROPERTIES
    LABELS      "KAnT;regression"
    TIMEOUT     600
    ENVIRONMENT "${_TEST_ENV}"
)

# ---- burcat.yaml is not distributed with ATLAS (database/thermo/external/README.md): the test that reads it runs when the file is there -------------
if(NOT EXISTS "${CMAKE_SOURCE_DIR}/database/thermo/external/burcat.yaml")
    set_tests_properties(IG-transport-CEA-aliases PROPERTIES DISABLED TRUE)
endif()
