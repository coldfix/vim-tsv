#!/bin/sh
# Timing harness: test/bench.sh [lines] [rounds]. Prints time per event and a
# :profile function summary for each filetype.
# TSV_BENCH_FILE=path loads that file and only runs a winrestview scroll.
cd "$(dirname "$0")" || exit 1
export TSV_BENCH_LINES=${1:-20000} TSV_BENCH_ROUNDS=${2:-100}
for ft in tsv csv; do
    export TSV_BENCH_FT=$ft TSV_BENCH_OUT=$(mktemp) TSV_BENCH_PROFILE=$(mktemp)
    vim --clean -N -es -S bench.vim
    cat "$TSV_BENCH_OUT"
    grep -A12 '^FUNCTIONS SORTED ON SELF' "$TSV_BENCH_PROFILE"
    rm -f "$TSV_BENCH_OUT" "$TSV_BENCH_PROFILE"
done
