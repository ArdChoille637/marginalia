#!/bin/sh
# research/27: the scored run of sure meter detection. Shell and awk only, no Python.
#
# Runs `marginalia-pronounce detect-passage` (MeterScanner.detectAndScanPassage, the call the beat view makes) on the
# test passages, twice, and scores the calls against the gold labels with two awk programs written apart
# (score-a.awk joins in awk; score-b.sh re-scores from the raw output after sort/join). Both must give the same counts.
#
# Usage:  sh score-r27.sh <passages.tsv> <gold.tsv> <outdir>
#   passages: what detect-passage reads (see its usage): TSV rows of id + line (header optional; a passage may also be
#             one row with its lines joined by " | " or a literal \n), or blank-line blocks starting with the id.
#   gold:     id, kind, beats, alternate, reason (header row optional; columns found by name when there is one).
#             kind: iambic, trochaic, anapestic, dactylic, common metre, free, mixed. alternate: empty, "-", "none",
#             or one reading in the same form ("trochaic 4", "trochaic:4", "iambic tetrameter", "common metre").
#             Both scorers read labels strictly: a cell with more than one number or a word they don't know stops
#             the run. The one exception: iambic "4 and 3" (or "4/3", "4-3", "4 & 3") is common metre, since
#             common metre is its own label (so iambic 4 named on it is wrong).
# Environment: PRONOUNCE = the binary (default: the c2-build release binary); CHECK_FINGERPRINTS=0 skips the SHA-256
# check (development runs on other files only; the scored run never sets it).
#
# Bars (research/27, approved by Michael 2026-12-04):
#   1  free verse: at most 1 passage gets a meter named (any meter named on free verse is false);
#   2  metrical: at least 70 passages named, and 0 named wrong (correct = family AND beats per line match the label or
#      its one declared alternate; common metre is its own label).
#   speed (an app requirement): every passage's detection plus scan under 250 ms (the ms column).
# Out: <outdir>/run1.tsv, run2.tsv (raw), score-a.txt, score-b.txt, verdict.txt. Exit 0 only for a valid result (both
# scorers give the same counts, and the repeat run gives the same calls); otherwise the VERDICT line says NOT VALID and
# the exit is 1. A label either scorer cannot read exactly stops the run (exit 1, no verdict).
set -eu
[ $# -eq 3 ] || { echo "usage: sh score-r27.sh <passages.tsv> <gold.tsv> <outdir>" >&2; exit 2; }
passages=$1; gold=$2; out=$3
here=$(cd "$(dirname "$0")" && pwd)
bin=${PRONOUNCE:-/Volumes/ExtSSD/Claude/marginalia-build/c2-build/release/marginalia-pronounce}
die() { echo "score-r27: $*" >&2; exit 1; }
[ -x "$bin" ] || die "no binary at $bin"
[ -f "$passages" ] || die "no passages file $passages"
[ -f "$gold" ] || die "no gold file $gold"
mkdir -p "$out"

# Fingerprints committed in research/27 (Gold fingerprint section, 290a0fa) before the code freeze.
if [ "${CHECK_FINGERPRINTS:-1}" != 0 ]; then
  want_p=df394f136b241b1e4f6df5c60b1dce9fb5fe62cc2e0eca5eeed950c714799283
  want_g=a103dff4d06562a4aa86edf637b7cc9c2a802fb3cd93b095b86d6901fec44dbb
  got_p=$(shasum -a 256 "$passages" | cut -d' ' -f1)
  got_g=$(shasum -a 256 "$gold" | cut -d' ' -f1)
  [ "$got_p" = "$want_p" ] || die "passages SHA-256 $got_p is not the committed $want_p"
  [ "$got_g" = "$want_g" ] || die "gold SHA-256 $got_g is not the committed $want_g"
  echo "fingerprints: passages and gold match research/27"
fi

"$bin" detect-passage "$passages" > "$out/run1.tsv" 2> "$out/run1.err" || die "detect-passage failed (see $out/run1.err)"
"$bin" detect-passage "$passages" > "$out/run2.tsv" 2> "$out/run2.err" || die "second run failed (see $out/run2.err)"
# Repeatable: the same calls (and everything but the ms column) on both runs.
valid=1
cut -f1,2,4- "$out/run1.tsv" > "$out/.r1"; cut -f1,2,4- "$out/run2.tsv" > "$out/.r2"
if cmp -s "$out/.r1" "$out/.r2"; then repeat="identical (timing apart)"; else repeat="DIFFERENT: the result isn't repeatable"; valid=0; fi
rm -f "$out/.r1" "$out/.r2"

# Either scorer stopping (a label it can't read exactly, ids that don't match) stops the run: no verdict.
awk -f "$here/score-a.awk" "$gold" "$out/run1.tsv" > "$out/score-a.txt" || die "score-a.awk failed, no verdict: $(tail -1 "$out/score-a.txt")"
sh "$here/score-b.sh" "$gold" "$out/run1.tsv" > "$out/score-b.txt" || die "score-b.sh failed, no verdict"
# The counts both scorers print (lines starting "COUNT "), compared.
grep '^COUNT ' "$out/score-a.txt" | sort > "$out/.ca"; grep '^COUNT ' "$out/score-b.txt" | sort > "$out/.cb"
[ -s "$out/.ca" ] || { valid=0; }
if cmp -s "$out/.ca" "$out/.cb"; then agree="the two scorers give the same counts"; else agree="SCORERS DISAGREE (see score-a.txt, score-b.txt)"; valid=0; fi
rm -f "$out/.ca" "$out/.cb"
{
  if [ "$valid" = 1 ]; then cat "$out/score-a.txt"
  else sed 's/^VERDICT: .*/VERDICT: NOT VALID (scorers disagree or the run is not repeatable; see below). No pass can be claimed./' "$out/score-a.txt"; fi
  echo
  echo "repeat run: $repeat"
  echo "cross-check: $agree"
  [ "$valid" = 1 ] || echo "RESULT NOT VALID: exit 1"
} > "$out/verdict.txt"
cat "$out/verdict.txt"
[ "$valid" = 1 ] || exit 1
