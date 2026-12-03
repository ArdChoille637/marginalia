#!/bin/sh
# Re-run the awk checks on the extracted test lines (research/23). Prints counts only, never line text.
# usage: sh check.sh [test-lines.tsv]
set -e
HERE=$(cd "$(dirname "$0")" && pwd)
TSV=${1:-/Volumes/ExtSSD/Claude/marginalia-build/scansion2-test/test-lines.tsv}
SRC=/Volumes/ExtSSD/Claude/marginalia-build/pdtext/zim-verse2
TEXTS="ulysses.txt gilpin.txt locksley-hall.txt psalm-of-life.txt snark.txt selkirk.txt miles-standish.txt bridge-of-sighs.txt brooklyn-ferry.txt black-riders.txt"
shasum -a 256 "$TSV"
awk -f "$HERE/check-tsv.awk" "$TSV"
cd "$SRC"
awk -f "$HERE/check-provenance.awk" $TEXTS "$TSV"
awk -f "$HERE/check-recount.awk" $TEXTS "$TSV" | sort
