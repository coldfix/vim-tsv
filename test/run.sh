#!/bin/sh
cd "$(dirname "$0")" || exit 1
status=0
for t in header.vim tabstops.vim csv.vim internals.vim; do
    echo "== $t"
    export TSV_TEST_OUT=$(mktemp)
    vim --clean -N -es -S "$t" || status=1
    cat "$TSV_TEST_OUT"
    rm -f "$TSV_TEST_OUT"
done
exit $status
