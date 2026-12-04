#!/bin/sh
# Scanning without the writer's marks must be exactly as before (research/25's regression compare). Shell and awk only.
#   sh run.sh <baseline-binary> <new-binary> <work-folder>
# Runs research/25's sets and named checks with both binaries, compares them (right→wrong per set), checks every
# column of every batch-scan row but the timing (ms) is identical, and that scan-passage output on the two 40-line
# passages is identical in 7 meters (passes.sh; its timing line dropped).
set -e
here=$(cd "$(dirname "$0")" && pwd)
fixes=$(cd "$here/../../../scansion-fixes" && pwd)
old=$1; new=$2; work=$3
mkdir -p "$work/base" "$work/new"
PRONOUNCE=$old sh "$fixes/score-regression.sh" all "$work/base/run"
PRONOUNCE=$new sh "$fixes/score-regression.sh" all "$work/new/run"
sh "$fixes/score-regression.sh" compare "$work/base/run" "$work/new/run"
zsh "$here/passes.sh" "$old" "$work/base"
zsh "$here/passes.sh" "$new" "$work/new"
for f in "$work"/base/pass-*; do cmp -s "$f" "$work/new/$(basename "$f")" && echo "same $(basename "$f")" || echo "DIFF $(basename "$f")"; done
for s in a b c d e e2 named; do
  cut -f1-8,10- "$work/base/run/$s-run.tsv" > "$work/b.t"; cut -f1-8,10- "$work/new/run/$s-run.tsv" > "$work/n.t"
  cmp -s "$work/b.t" "$work/n.t" && echo "$s-run.tsv identical (ms column aside)" || echo "$s-run.tsv DIFFERS"
done
