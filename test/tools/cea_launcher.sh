#!/bin/bash
set -eu

atlas=$1
fixture=$2
work=$(mktemp -d "${TMPDIR:-/tmp}/atlas-cea.XXXXXX")
trap 'rm -f "$work/example file.inp" "$work/example file.out" "$work/cea.log"; rmdir "$work"' EXIT

cp "$fixture" "$work/example file.inp"
cd "$work"
unset CEA_DATA_DIR

"$atlas" CEA "example file.inp" > cea.log 2>&1
grep -q 'case=launcher' "example file.out"
grep -q 'T, K' "example file.out"

rm "example file.out"
"$atlas" CEA "example file" > cea.log 2>&1
test -s "example file.out"

rm "example file.out"
"$atlas" CEA --input "example file.inp" CEA > cea.log 2>&1
test -s "example file.out"

if "$atlas" CEA "example file.inp" --input "example file.inp" > cea.log 2>&1; then
  echo "CEA accepted two input files" >&2
  exit 1
fi
grep -q 'given both positionally and with --input' cea.log

if "$atlas" CEA missing.inp > cea.log 2>&1; then
  echo "CEA accepted a missing input file" >&2
  exit 1
fi
grep -q 'Could not locate input file' cea.log

"$atlas" CEA -- -h > cea.log 2>&1
grep -q 'usage: cea' cea.log
