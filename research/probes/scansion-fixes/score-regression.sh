#!/bin/sh
# research/25: regression check for the scansion word fixes. Shell and awk only, no Python.
#
# Runs marginalia-pronounce batch-scan on one seen set and marks each row right or wrong on beat against its
# gold. The matching is research/23's (probes/scansion2/score-scan.sh): a row is right when the scanner reports
# no unknown word and its scan equals the gold scan or the declared alternate, group for group. Anything else,
# a syllable-count difference included, is wrong.
#
# Usage (from any folder):
#   sh score-regression.sh run <set> <outdir>     one set → <outdir>/<set>.tsv and <outdir>/<set>-run.tsv
#   sh score-regression.sh all <outdir>           every set, then the named checks
#   sh score-regression.sh named <outdir>         the named checks only (named-checks.tsv, see run_named)
#   sh score-regression.sh compare <base> <new>   per set: count, right→wrong ids, wrong→right ids; then the
#                                                 named checks that fail in <new>
#
# Sets (each scanned with the meter it was scored with; the meter column is read by batch-scan itself):
#   a   research/23 metrical, ../scansion2/scans.tsv q001–q100, meter given     gold: scan, alternate
#   b   research/23 free verse, ../scansion2/scans.tsv q101–q120, `free`       gold: scan, alternate
#   c   research/22's 100 lines, ../scansion/scans.tsv, meter given             gold: scan, alternate (conventions v1)
#   d   ../scansion-dev/dev-v2.tsv (v2 dev labels), meter given                 gold: scan, alternate
#   e   ../scansion-dev/verifier-hard-r23.tsv, meter given                      gold: myscan (no alternate)
#   e2  ../scansion-dev/verifier-hard-r23-extra.tsv (the verifier's 4 extra rows), meter given   gold: myscan
#
# Per-row file <set>.tsv: id \t right (1/0) \t got \t gold \t alternate   (header row first; rows in gold order;
# a gold row batch-scan didn't return is wrong, got "(not scanned)").
# Raw batch-scan output is kept as <set>-run.tsv (its ms column changes from run to run; nothing else should).
#
# The binary is $PRONOUNCE if set, else the c2-build release binary below.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
probes=$(cd "$here/.." && pwd)
bin=${PRONOUNCE:-/Volumes/ExtSSD/Claude/marginalia-build/c2-build/release/marginalia-pronounce}
sets="a b c d e e2"

die() { echo "score-regression: $*" >&2; exit 1; }

# set → source file and id filter (lo hi on the number after the id's first letter; empty = every row)
source_of() {
  case "$1" in
    a|b) echo "$probes/scansion2/scans.tsv" ;;
    c)   echo "$probes/scansion/scans.tsv" ;;
    d)   echo "$probes/scansion-dev/dev-v2.tsv" ;;
    e)   echo "$probes/scansion-dev/verifier-hard-r23.tsv" ;;
    e2)  echo "$probes/scansion-dev/verifier-hard-r23-extra.tsv" ;;
    *)   die "unknown set '$1' (sets: $sets)" ;;
  esac
}
range_of() {
  case "$1" in
    a) echo "1 100" ;;
    b) echo "101 120" ;;
    *) echo "" ;;
  esac
}

run_set() {
  set_name=$1; out=$2
  src=$(source_of "$set_name"); [ -f "$src" ] || die "missing $src"
  [ -x "$bin" ] || die "no binary at $bin"
  mkdir -p "$out"
  tmp=$(mktemp -d "${TMPDIR:-/tmp}/score-regression.XXXXXX")
  # The set's input: the header and the rows in range (by id number), unchanged.
  rng=$(range_of "$set_name")
  if [ -n "$rng" ]; then
    set -- $rng
    awk -F'\t' -v lo="$1" -v hi="$2" 'FNR==1 { print; next } { n=substr($1,2)+0; if (n>=lo && n<=hi) print }' "$src" > "$tmp/in.tsv"
  else
    cp "$src" "$tmp/in.tsv"
  fi
  "$bin" batch-scan "$tmp/in.tsv" > "$out/$set_name-run.tsv" 2> "$tmp/err.txt" || { cat "$tmp/err.txt" >&2; rm -rf "$tmp"; die "batch-scan failed on set $set_name"; }
  # Score: run first (got, unknown words), then the gold in its own order. Gold columns found by header name.
  awk -F'\t' -v OFS='\t' '
  NR==FNR { if (FNR>1) { got[$1]=$2; unk[$1]=$7; seen[$1]=1 } next }
  FNR==1 {
    for (i=1; i<=NF; i++) { h=tolower($i); if (h=="scan" || h=="myscan") sc=i; if (h=="alternate") al=i; if (h=="id") ic=i }
    if (!sc || !ic) { print "score-regression: no id or scan/myscan column in the gold header" > "/dev/stderr"; exit 2 }
    print "id", "right", "got", "gold", "alternate"; next
  }
  {
    id=$ic; g=$sc; a=(al ? $al : "")
    if (!(id in seen)) { print id, 0, "(not scanned)", g, a; next }
    right = (unk[id]=="" && (got[id]==g || (a!="" && got[id]==a))) ? 1 : 0
    print id, right, got[id], g, a
  }' "$out/$set_name-run.tsv" "$tmp/in.tsv" > "$out/$set_name.tsv"
  rm -rf "$tmp"
  awk -F'\t' -v s="$set_name" 'NR>1 { n++; r+=$2 } END { printf "set %-3s %d/%d right\n", s, r, n }' "$out/$set_name.tsv"
}

# Named checks (research/25, bar e and correction 1): named-checks.tsv rows, each with an awk regex the whole scan
# must match, an optional deviation text that must NOT appear, and no unknown word.
# Writes <outdir>/named-run.tsv and <outdir>/named.tsv (id \t ok \t got \t expect \t from).
run_named() {
  out=$1; src="$here/named-checks.tsv"
  [ -f "$src" ] || die "missing $src"
  [ -x "$bin" ] || die "no binary at $bin"
  mkdir -p "$out"
  "$bin" batch-scan "$src" > "$out/named-run.tsv" 2> "$out/.named-err.txt" || { cat "$out/.named-err.txt" >&2; die "batch-scan failed on named checks"; }
  rm -f "$out/.named-err.txt"
  awk -F'\t' -v OFS='\t' '
  NR==FNR { if (FNR>1) { got[$1]=$2; unk[$1]=$7; dev[$1]=$8; seen[$1]=1 } next }
  FNR==1 { print "id", "ok", "got", "expect", "from"; next }
  {
    id=$1; re=$4; notdev=$5
    if (!(id in seen)) { print id, 0, "(not scanned)", re, $6; next }
    ok = (unk[id]=="" && got[id] ~ re && (notdev=="" || index(dev[id], notdev)==0)) ? 1 : 0
    print id, ok, got[id], re, $6
  }' "$out/named-run.tsv" "$src" > "$out/named.tsv"
  awk -F'\t' 'NR>1 { n++; k+=$2; if (!$2) bad=bad " " $1 } END { printf "named checks %d/%d ok%s\n", k, n, (bad!="" ? "; failing:" bad : "") }' "$out/named.tsv"
}

compare_set() {
  set_name=$1; base=$2; new=$3
  [ -f "$base/$set_name.tsv" ] && [ -f "$new/$set_name.tsv" ] || return 0
  awk -F'\t' -v s="$set_name" '
  FNR==1 { f++; next }
  f==1 { b[$1]=$2; nb++; rb+=$2; next }
  { nn++; rn+=$2
    if (!($1 in b)) { extra=extra " " $1; next }
    if (b[$1]==1 && $2==0) { rw=rw " " $1; nrw++ }
    if (b[$1]==0 && $2==1) { wr=wr " " $1; nwr++ }
    seen[$1]=1 }
  END {
    for (k in b) if (!(k in seen)) { gone=gone " " k; ngone++ }
    printf "set %-3s baseline %d/%d  now %d/%d  right->wrong %d%s  wrong->right %d%s", s, rb, nb, rn, nn, nrw, (nrw ? ":" rw : ""), nwr, (nwr ? ":" wr : "")
    if (ngone || extra!="") printf "  ROWS DIFFER (missing:%s; new:%s)", gone, extra
    printf "  %s\n", (nrw==0 && rn>=rb && !ngone && extra=="") ? "ok" : "REGRESSION"
  }' "$base/$set_name.tsv" "$new/$set_name.tsv"
}

[ $# -ge 1 ] || die "usage: run <set> <outdir> | all <outdir> | compare <base> <new>"
cmd=$1; shift
case "$cmd" in
  run)     [ $# -eq 2 ] || die "usage: run <set> <outdir>"; run_set "$1" "$2" ;;
  all)     [ $# -eq 1 ] || die "usage: all <outdir>"; for s in $sets; do run_set "$s" "$1"; done; run_named "$1" ;;
  named)   [ $# -eq 1 ] || die "usage: named <outdir>"; run_named "$1" ;;
  compare) [ $# -eq 2 ] || die "usage: compare <base> <new>"; for s in $sets; do compare_set "$s" "$1" "$2"; done
           [ -f "$2/named.tsv" ] && awk -F'\t' 'NR>1 { n++; k+=$2; if (!$2) bad=bad " " $1 } END { printf "named checks %d/%d ok%s\n", k, n, (bad!="" ? "; failing:" bad : "") }' "$2/named.tsv" ;;
  *)       die "unknown command '$cmd'" ;;
esac
