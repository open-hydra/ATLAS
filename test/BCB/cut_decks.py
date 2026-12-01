"""Decks of the cut-overlap tests (IG-cut-known-answer, IG-cut-geometries, IG-cut-refusals): meshes written as ASCII
Tecplot files, input.ini and phase files, a BCB run in a folder of its own, and the readers of scripts/check-cut.py.
"""
import importlib.util
import os
import re
import shutil
import subprocess

SRC = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
_spec = importlib.util.spec_from_file_location('check_cut', os.path.join(SRC, 'scripts', 'check-cut.py'))
check_cut = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(check_cut)

PHASE_GAS = 'ideal-gas phase\nAir 28.959999\n'
WALL = {'type': 'wall', 'q': '0.0'}
LINE2 = '# ATLAS BCB cut-overlap, snap = max(1e-12 min(h_G, h_H), 64 eps max|X|) = ru 1e-12 min(h_G, h_H); '


def box_nodes(o, h, n):
    """nodes[k][j][i] of a box of n cells of sides h from the corner o (o + index * h: exact for dyadic data)"""
    return [[[(o[0] + i * h[0], o[1] + j * h[1], o[2] + k * h[2]) for i in range(n[0] + 1)]
             for j in range(n[1] + 1)] for k in range(n[2] + 1)]


def write_mesh(path, blocks):
    with open(path, 'w') as f:
        f.write(' VARIABLES ="x" "y" "z"\n')
        for b, nodes in enumerate(blocks, 1):
            nk, nj, ni = len(nodes), len(nodes[0]), len(nodes[0][0])
            f.write(' ZONE  T = Block%d, I=%d, J=%d, K=%d, DATAPACKING=BLOCK, VARLOCATION=([1-3]=NODAL)\n'
                    % (b, ni, nj, nk))
            for c in range(3):
                f.write(''.join('%.17e\n' % nodes[k][j][i][c] for k in range(nk) for j in range(nj) for i in range(ni)))


def write_deck(d, blocks, faces, sections=None, params=None, phases=None, block_phase=None):
    """a case folder: mesh.tec, input.ini (faces[b] = {face: type}, sections = {name: {key: value}}, params = extra
    [ATLAS-Parameters] lines, block_phase[b] = 'names'), the phase files ({prefix: text}; '' = phase.txt)"""
    if os.path.isdir(d):
        shutil.rmtree(d)
    os.makedirs(d)
    write_mesh(os.path.join(d, 'mesh.tec'), blocks)
    with open(os.path.join(d, 'input.ini'), 'w') as f:
        f.write('[ATLAS-Parameters]\n')
        params = dict({'BC-chimera': 'true'}, **(params or {}))
        for key, val in params.items():
            f.write('%s = %s\n' % (key, val))
        for b in range(1, len(blocks) + 1):
            f.write('\n[BCB-Block%d]\n' % b)
            if block_phase and b in block_phase:
                f.write('phase = %s\n' % block_phase[b])
            for face, kind in sorted(faces[b].items()):
                f.write('face%d = %s\n' % (face, kind))
        for name, keys in (sections or {}).items():
            f.write('\n[%s]\n' % name)
            for key, val in keys.items():
                f.write('%s = %s\n' % (key, val))
    for prefix, text in (phases or {'': PHASE_GAS}).items():
        with open(os.path.join(d, (prefix + '-' if prefix else '') + 'phase.txt'), 'w') as f:
            f.write(text)


def run_bcb(atlas, d, threads=1):
    """BCB in folder d: (exit status, the log)"""
    env = dict(os.environ)
    env['OMP_NUM_THREADS'] = str(threads)
    p = subprocess.run([atlas, 'BCB'], cwd=d, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                       universal_newlines=True, env=env)
    with open(os.path.join(d, 'bcb.log'), 'w') as f:
        f.write(p.stdout)
    return p.returncode, p.stdout


def run_check(d, prefix='', zones=None):
    """scripts/check-cut.py on the outputs of folder d: (exit status, its output)"""
    out = os.path.join(d, 'fromATLAStoSolver')
    pre = prefix + '-' if prefix else ''
    cmd = ['python3', '-B', os.path.join(SRC, 'scripts', 'check-cut.py')]
    if zones:
        cmd += ['--zones', ','.join(str(z) for z in zones)]
    cmd += [os.path.join(d, 'mesh.tec'), os.path.join(out, pre + 'bc.txt'), os.path.join(out, pre + 'cut.txt')]
    p = subprocess.run(cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, universal_newlines=True)
    return p.returncode, p.stdout


def read_cut(path):
    return check_cut.read_cut(path)


def read_records(path):
    return check_cut.read_records(path, False)


def snap_lines(log):
    """{(H, G): (snap, ru)} as printed by the [LOG] snap line of each pair (deck block numbers)"""
    out = {}
    for ln in log.split('\n'):
        m = re.match(r'\[LOG\] chimera-cut: blocks (\d+) and (\d+): snap (\S+) m, ru (\S+) \(', ln.strip())
        if m:
            out[(int(m.group(1)), int(m.group(2)))] = (m.group(3), m.group(4))
    return out


def line2_problem(path, log, deck_pairs):
    """'' when line 2 of the cut file at path is the rule of the snap with the largest ru of deck_pairs (H, G) and its
    snap (the larger snap of equal ru) as the [LOG] lines print them, in under 200 characters; else what is wrong"""
    sl = snap_lines(log)
    if any(p not in sl for p in deck_pairs):
        return 'no [LOG] snap line for a pair of %s' % (deck_pairs,)
    best = max((float(sl[p][1]), float(sl[p][0]), sl[p]) for p in deck_pairs)[2]
    want = LINE2 + 'largest ru %s (snap %s m)' % (best[1], best[0])
    got = open(path).read().split('\n')[1]
    if got != want or len(got) >= 200:
        return 'line 2 of %s is %r (%d characters), expected %r' % (os.path.basename(path), got, len(got), want)
    return ''


def order_problems(d, prefix=''):
    """the sections of a phase's cut.txt out of their line order ('' when none): CELLS and RETIRED by (block, k, j, i),
    FACES by (block, d, k, j, i), PIECES by owner block, then the order of its 105 records in bc.txt, then (cut block,
    k, j, i); each strictly increasing"""
    out = os.path.join(d, 'fromATLAStoSolver')
    pre = prefix + '-' if prefix else ''
    c = read_cut(os.path.join(out, pre + 'cut.txt'))
    recs = [key[:5] for key in read_records(os.path.join(out, pre + 'bc.txt')) if key[5] == 105]
    pos = {key: n for n, key in enumerate(recs)}

    def ints(t, n):
        return [int(x) for x in t[:n]]
    seqs = [('CELLS', [(b, k, j, i) for b, i, j, k in (ints(t, 4) for t in c['CELLS'])]),
            ('FACES', [(b, dd, k, j, i) for b, dd, i, j, k in (ints(t, 5) for t in c['FACES'])]),
            ('PIECES', [(t[0], pos.get(tuple(t[:5]), -1), t[5], t[8], t[7], t[6])
                        for t in (ints(r, 9) for r in c['PIECES'])]),
            ('RETIRED', [(b, k, j, i) for (b, i, j, k), dn in c['RETIRED']])]
    return ', '.join(name for name, q in seqs if any(q[n] >= q[n + 1] for n in range(len(q) - 1)))
