"""MDB refuses a cut-overlap mesh, and check-bc.py reads its records 105/106.

Two decks of IG-cut-known-answer cut by BCB: kat (a box of 0.1875 inside a box of 0.25, its faces chimera-cut: 105
only) and kat106 (two boxes side by side, both cut: 105 on the owner, 106 on the cut block); [MDB-Parameters] asks
for 2 ranks. A third deck, two-phases, holds the pair of kat in the phase air, MDB's second phase, and a box without
cut overlap in the phase gas, its first.

  * check-bc.py passes on the files of kat and kat106: every 105 donor in the interior of its block, every 106 donor
    in the interior or the first ghost layer across one face; it fails, with the line naming the donor, on a copy
    with one 105 donor moved to i = 0 or to j = nj + 1, and on a copy with one 106 donor moved to i = ni + 2, to
    i = -1, or to the edge ghost (0, 0, 1)
  * MDB stops (exit 1) on kat with "[ERROR] fromATLAStoSolver/cut.txt: a cut-overlap mesh (BC 105/106) cannot be
    split for MPI in this version", and so does MDB --sweep 2,4; on two-phases both stop on air-cut.txt before the
    grid of the phase gas is read; nothing is written (no file or folder appears in the case)
  * without the cut file, MDB stops on the first record 105 (kat, two-phases) or 106 (kat106) of the BC file:
    "[ERROR] BC record at line <l> has the cut-overlap type <t> (105/106): MDB cannot split it"; on two-phases the
    phase gas, decomposed before, has written its map and its split grid, and nothing else is written

Usage: python3 -B check_mdb_cut.py <ATLAS.sh>
"""
import os
import re
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.dirname(os.path.dirname(os.path.dirname(HERE)))
sys.path.insert(0, os.path.join(SRC, 'test', 'BCB'))
import cut_decks as cd  # noqa: E402

MDB = {'ranks': '2', 'grid': 'mesh.tec', 'grid-out': 'fromATLAStoSolver/mesh-split.tec',
       'bc-path': 'fromATLAStoSolver', 'bc-out-path': 'fromATLAStoSolver/INPUT-split',
       'map-file': 'fromATLAStoSolver/decomposition.map'}
CUT_TEXT = '[ERROR] fromATLAStoSolver/%scut.txt: a cut-overlap mesh (BC 105/106) cannot be split for MPI in this version'
RECORD_TEXT = '[ERROR] BC record at line %d has the cut-overlap type %d (105/106): MDB cannot split it'
WHERE = {105: 'interior', 106: 'interior, or the first ghost layer across one face'}

nfail = 0


def check(cond, msg):
    global nfail
    if not cond:
        nfail += 1
        print('  FAIL: ' + msg)
    return cond


def run(cmd, cwd):
    """(exit status, standard output and error as text): MDB draws its phase headers with UTF-8 box characters, which
    the locale of the suite (LC_ALL=C) would not decode"""
    env = dict(os.environ)
    env['OMP_NUM_THREADS'] = '1'
    p = subprocess.run(cmd, cwd=cwd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, env=env)
    return p.returncode, p.stdout.decode('utf-8', 'replace')


def check_bc(path):
    rc, out = run(['python3', '-B', os.path.join(SRC, 'scripts', 'check-bc.py'), os.path.abspath(path)], HERE)
    return rc, out, [ln.strip() for ln in out.split('\n')]


def records(path):
    """[(line number from 1, block, type, line number of the first donor)] of the records 105/106 of a bc.txt"""
    lines = open(path).read().split('\n')
    out = []
    for n, ln in enumerate(lines):
        s = ln.split()
        if len(s) == 6 and all(t.lstrip('-').isdigit() for t in s) and int(s[5]) in (105, 106):
            out.append((n + 1, int(s[0]), int(s[5]), n + 3))
    return out, lines


def donors_checked(path, tag):
    """check-bc.py passes on bc.txt: the number of cut-overlap donors it read"""
    rc, out, lines = check_bc(path)
    check(rc == 0, '%s: check-bc.py exit %d:\n%s' % (tag, rc, out))
    ok = [ln for ln in lines if ln.startswith('[ok]   all ') and 'cut-overlap donors in range' in ln]
    print('  %s: check-bc.py exit %d; %s' % (tag, rc, ok[0] if ok else '(no cut-overlap line)'))
    return int(ok[0].split()[2]) if ok else -1


def planted(path, kind, move, tag, dims, ndonor):
    """a copy of bc.txt whose first donor of the first record of type kind is moved to move(i, j, k, (ni, nj, nk)):
    check-bc.py must fail on that donor, with the lines naming it and counting it"""
    recs, lines = records(path)
    first = [r for r in recs if r[2] == kind][0]
    t = lines[first[3] - 1].split()
    db = int(t[0])
    i, j, k = move(int(t[1]), int(t[2]), int(t[3]), dims[db])
    lines[first[3] - 1] = '%8d%8d%8d%8d%s' % (db, i, j, k, '%24.16E' % float(t[4]))
    bad = os.path.join(os.path.dirname(path), 'planted-%s-bc.txt' % tag)
    with open(bad, 'w') as f:
        f.write('\n'.join(lines))
    rc, out, got = check_bc(bad)
    want = ['[FAIL] cut-overlap donor %s of a %d record outside block %d %s (%s)'
            % ((db, i, j, k), kind, db, tuple(dims[db]), WHERE[kind]),
            '[FAIL] 1 of %d cut-overlap donors out of range' % ndonor]
    missing = [w for w in want if w not in got]
    check(rc == 1 and not missing, '%s: check-bc.py on a %d donor moved to %s: exit %d, missing %s'
          % (tag, kind, (i, j, k), rc, missing))
    print('  %-22s check-bc.py on a %d donor moved to %s: exit %d' % (tag + ':', kind, (i, j, k), rc))


def files(d):
    """every file under folder d, relative to it, with its modification time and size, and every folder"""
    out = {}
    for root, dirs, names in os.walk(d):
        for n in dirs:
            out[os.path.relpath(os.path.join(root, n), d)] = 'folder'
        for n in names:
            st = os.stat(os.path.join(root, n))
            out[os.path.relpath(os.path.join(root, n), d)] = (st.st_mtime_ns, st.st_size)
    return out


def mdb(atlas, d, tag, expect, args=(), written=(), read=False):
    """MDB in folder d: exit 1, the line expect, exactly the files written appear or change; read = False: no grid
    was read"""
    before = files(d)
    rc, log = run([atlas, 'MDB'] + (['--'] + list(args) if args else []), d)
    new = sorted(f for f, st in files(d).items() if before.get(f) != st)
    with open(os.path.join(d, 'mdb-%s.log' % tag), 'w', encoding='utf-8') as f:
        f.write(log)
    lines = [ln.strip() for ln in log.split('\n')]
    line = next((ln for ln in lines if '[ERROR]' in ln), '(no [ERROR] line)')
    reads = [ln for ln in lines if ln.startswith('Reading ')]
    check(rc == 1 and expect in lines and new == sorted(written) and (read or not reads),
          '%s: exit %d, expected "%s", written %s (expected %s), grid reads %s'
          % (tag, rc, expect, new, sorted(written), reads))
    print('  %-16s exit %d: %s' % (tag, rc, line))


def aside(d, name):
    os.rename(os.path.join(d, 'fromATLAStoSolver', name), os.path.join(d, name + '.aside'))


def main(atlas):
    os.chdir(HERE)
    # ---- kat: the main deck of IG-cut-known-answer
    G0, nG, hG = (0.0, 0.0, 0.0), (8, 8, 8), 0.25
    H0, nH, hH = (0.5625, 0.59375, 0.53125), (5, 5, 5), 0.1875
    G, H = cd.box_nodes(G0, (hG,) * 3, nG), cd.box_nodes(H0, (hH,) * 3, nH)
    ext = {f: 'extrapolation' for f in range(1, 7)}
    d = '_run-kat'
    cd.write_deck(d, [G, H], {1: ext, 2: {f: 'chimera-cut' for f in range(1, 7)}},
                  sections={'MDB-Parameters': MDB})
    rc, _ = cd.run_bcb(atlas, d)
    if check(rc == 0, 'kat: BCB exit %d' % rc):
        bc = os.path.join(d, 'fromATLAStoSolver', 'bc.txt')
        dims = {1: nG, 2: nH}
        n = donors_checked(bc, 'kat')
        planted(bc, 105, lambda i, j, k, m: (0, j, k), 'kat-105-i0', dims, n)
        planted(bc, 105, lambda i, j, k, m: (i, m[1] + 1, k), 'kat-105-jN+1', dims, n)
        mdb(atlas, d, 'decompose', CUT_TEXT % '')
        mdb(atlas, d, 'sweep', CUT_TEXT % '', ('--sweep', '2,4'))
        aside(d, 'cut.txt')
        first = records(bc)[0][0]
        check(first[2] == 105, 'kat: the first cut-overlap record is %d, not 105' % first[2])
        mdb(atlas, d, 'no-cut-file', RECORD_TEXT % (first[0], 105), read=True)
    # ---- kat106: KAT-106 of IG-cut-known-answer
    G0, nG, hG = (0.0, 0.0, 0.0), (6, 4, 4), 0.25
    H0, nH, hH = (0.9, 0.0, 0.0), (5, 5, 5), 0.2
    d = '_run-kat106'
    cd.write_deck(d, [cd.box_nodes(G0, (hG,) * 3, nG), cd.box_nodes(H0, (hH,) * 3, nH)],
                  {1: {f: ('chimera-cut' if f == 2 else 'adiabatic') for f in range(1, 7)},
                   2: {f: ('chimera-cut' if f == 1 else 'adiabatic') for f in range(1, 7)}},
                  sections={'adiabatic': cd.WALL, 'MDB-Parameters': MDB})
    rc, _ = cd.run_bcb(atlas, d)
    if check(rc == 0, 'kat106: BCB exit %d' % rc):
        bc = os.path.join(d, 'fromATLAStoSolver', 'bc.txt')
        dims = {1: nG, 2: nH}
        n = donors_checked(bc, 'kat106')
        planted(bc, 106, lambda i, j, k, m: (m[0] + 2, j, k), 'kat106-106-iN+2', dims, n)
        planted(bc, 106, lambda i, j, k, m: (-1, j, k), 'kat106-106-i-1', dims, n)
        planted(bc, 106, lambda i, j, k, m: (0, 0, 1), 'kat106-106-edge', dims, n)
        planted(bc, 105, lambda i, j, k, m: (0, j, k), 'kat106-105-i0', dims, n)
        aside(d, 'cut.txt')
        first = records(bc)[0][0]
        check(first[2] == 106, 'kat106: the first cut-overlap record is %d, not 106' % first[2])
        mdb(atlas, d, 'no-cut-file-106', RECORD_TEXT % (first[0], 106), read=True)
    # ---- two-phases: MDB's phase 1 (gas) a box without cut overlap, phase 2 (air) the pair of kat
    G0, nG, hG = (0.0, 0.0, 0.0), (8, 8, 8), 0.25
    H0, nH, hH = (0.5625, 0.59375, 0.53125), (5, 5, 5), 0.1875
    G, H = cd.box_nodes(G0, (hG,) * 3, nG), cd.box_nodes(H0, (hH,) * 3, nH)
    B = cd.box_nodes((5.0, 0.0, 0.0), (hG,) * 3, nG)
    phase = {}
    for p in ('gas', 'air'):
        phase[p] = {'grid': '%s-mesh.tec' % p, 'grid-out': 'fromATLAStoSolver/%s-mesh-split.tec' % p,
                    'prefix': '%s-' % p, 'ranks': '2', 'map-file': 'fromATLAStoSolver/%s-decomposition.map' % p}
    d = '_run-two-phases'
    cd.write_deck(d, [B, G, H], {1: ext, 2: ext, 3: {f: 'chimera-cut' for f in range(1, 7)}},
                  sections={'MDB-Parameters': {'ranks': '2', 'bc-path': 'fromATLAStoSolver',
                                               'bc-out-path': 'fromATLAStoSolver/INPUT-split'},
                            'MDB-Phase1': phase['gas'], 'MDB-Phase2': phase['air']},
                  phases={'gas': 'ideal-gas phase\ndummy 10.0\n', 'air': cd.PHASE_GAS},
                  block_phase={1: 'gas', 2: 'air', 3: 'air'})
    cd.write_mesh(os.path.join(d, 'gas-mesh.tec'), [B])
    cd.write_mesh(os.path.join(d, 'air-mesh.tec'), [G, H])
    rc, _ = cd.run_bcb(atlas, d)
    out = os.path.join(d, 'fromATLAStoSolver')
    have = sorted(f for f in os.listdir(out) if re.match(r'(gas|air)-(bc|cut)\.txt$', f)) if rc == 0 else []
    if check(rc == 0 and have == ['air-bc.txt', 'air-cut.txt', 'gas-bc.txt'],
             'two-phases: BCB exit %d, files %s (expected air-bc.txt, air-cut.txt, gas-bc.txt)' % (rc, have)):
        mdb(atlas, d, 'two-phases', CUT_TEXT % 'air-')
        mdb(atlas, d, 'two-phases-sweep', CUT_TEXT % 'air-', ('--sweep', '2,4'))
        aside(d, 'air-cut.txt')
        first = records(os.path.join(out, 'air-bc.txt'))[0][0]
        check(first[2] == 105, 'two-phases: the first cut-overlap record of air is %d, not 105' % first[2])
        mdb(atlas, d, 'two-phases-no-cut', RECORD_TEXT % (first[0], 105), read=True,
            written=('fromATLAStoSolver/gas-decomposition.map', 'fromATLAStoSolver/gas-mesh-split.tec'))
    print('MDB-cut-refused: %s (%d failures)' % ('PASSED' if nfail == 0 else 'FAILED', nfail))
    return 1 if nfail else 0


if __name__ == '__main__':
    sys.exit(main(os.path.abspath(sys.argv[1])))
