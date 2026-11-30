#!/usr/bin/env python3
"""DP-injection-delta: the 401/403/411/413 records of a dispersed-phase BC file (headers: block, i, j, k, face, code;
one payload line under a 401-403, 411 or 413 record).

    check_delta.py records <bc.txt> <block> <face> <code> <nfields> <field2>[,<field2>...] [<n>=<v> | <n>~<v> ...]
        every record of (block, face) has the code, nfields blank-separated fields and field 2 equal to <field2>
        exactly; one value per copy of the table (material, population, in file order) or one for all of them.
        cm:<x> stands for the deck value x in cm, written in metres: float(x) * 1.0e-2, the product BCB makes.
        <n>=<v>: field n (from 1) equal to v; <n>~<v>: within 1e-15 relative (the order of a sum).
    check_delta.py same <a.txt> <b.txt> <min_changed>
        a and b hold the same lines except records that are 401/403 in a and 411/413 in b (or the reverse) and
        differ in field 2 only; at least <min_changed> such records.
"""
import sys


def is_header(t):
    return 4 <= len(t) <= 6 and all(x.lstrip('-').isdigit() for x in t)


def records(path):
    """[(block, face, code, payload fields or None, copy)] in file order; copy = occurrence of the cell so far."""
    lines = [ln for ln in open(path).read().splitlines() if ln.strip()]
    out, seen = [], {}
    for i, ln in enumerate(lines):
        t = ln.split()
        if not is_header(t):
            continue
        code = int(t[-1])
        key = tuple(t[:-1])
        copy = seen.get(key, 0)
        seen[key] = copy + 1
        pay = lines[i + 1].split() if code in (401, 402, 403, 411, 413) else None
        out.append((int(t[0]), int(t[-2]), code, pay, copy))
    return out


def value(word):
    if word.startswith('cm:'):
        return float(word[3:]) * 1.0e-2
    return float(word)


def check_records(path, block, face, code, nfields, field2, extra):
    want = [value(w) for w in field2.split(',')]
    more = []
    for e in extra:
        op = '~' if '~' in e else '='
        k, v = e.split(op)
        more.append((int(k) - 1, op, value(v)))
    bad, n = [], 0
    for b, f, c, pay, copy in records(path):
        if b != block or f != face:
            continue
        n += 1
        w = want[0] if len(want) == 1 else want[copy]
        ok = c == code and pay is not None and len(pay) == nfields and float(pay[1]) == w
        for k, op, v in more:
            if not ok:
                break
            x = float(pay[k])
            ok = x == v if op == '=' else abs(x - v) <= 1e-15 * abs(v)
        if not ok:
            bad.append('block %d face %d copy %d: code %d, %s; expected %d, %d fields, field 2 %r, %s'
                       % (b, f, copy, c, pay, code, nfields, w, ' '.join(extra)))
    for x in bad[:6]:
        print('[FAIL]', x)
    if bad or n == 0:
        print('[FAIL] %s: %d bad record(s) of %d at block %d face %d' % (path, len(bad), n, block, face))
        return 1
    print('%s: block %d face %d, %d records %d, %d fields, field 2 %s %s [PASS]'
          % (path, block, face, n, code, nfields, ' '.join(repr(x) for x in want), ' '.join(extra)))
    return 0


def check_same(a_path, b_path, min_changed):
    a = [ln for ln in open(a_path).read().splitlines()]
    b = [ln for ln in open(b_path).read().splitlines()]
    pair = {401: 411, 403: 413, 411: 401, 413: 403}
    if len(a) != len(b):
        print('[FAIL] %s has %d lines, %s %d' % (a_path, len(a), b_path, len(b)))
        return 1
    changed, bad, i = 0, [], 0
    while i < len(a):
        if a[i] == b[i]:
            i += 1
            continue
        ta, tb = a[i].split(), b[i].split()
        ok = is_header(ta) and is_header(tb) and ta[:-1] == tb[:-1] and pair.get(int(ta[-1])) == int(tb[-1])
        if ok and i + 1 < len(a):
            pa, pb = a[i + 1].split(), b[i + 1].split()
            ok = len(pa) == len(pb) and pa[0] == pb[0] and pa[2:] == pb[2:]
        if not ok:
            bad.append('line %d: %r / %r' % (i + 1, a[i], b[i]))
            i += 1
            continue
        changed += 1
        i += 2
    for x in bad[:6]:
        print('[FAIL]', x)
    if bad or changed < min_changed:
        print('[FAIL] %s vs %s: %d other difference(s), %d record(s) 401/403 <-> 411/413 (at least %d)'
              % (a_path, b_path, len(bad), changed, min_changed))
        return 1
    print('%s vs %s: identical but %d record(s) 401/403 <-> 411/413, field 2 only [PASS]' % (a_path, b_path, changed))
    return 0


if __name__ == '__main__':
    args = sys.argv[1:]
    if args[0] == 'records':
        sys.exit(check_records(args[1], int(args[2]), int(args[3]), int(args[4]), int(args[5]), args[6], args[7:]))
    sys.exit(check_same(args[1], args[2], int(args[3])))
