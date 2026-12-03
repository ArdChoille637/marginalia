#!/bin/sh
# Scores run-scan.tsv against scans.tsv for research/22. Shell and awk only, no Python.
# Usage: sh score-scan.sh   (from any folder; writes score-scan.tsv next to this script)
d=$(cd "$(dirname "$0")" && pwd)
awk -F'\t' -v OFS='\t' '
FNR==1 { next }
NR==FNR { meter[$1]=$4; gscan[$1]=$7; galt[$1]=$8; next }
{
  id=$1; split(meter[id], m, ":")
  beat = ($7=="" && ($2==gscan[id] || (galt[id]!="" && $2==galt[id]))) ? 1 : 0
  how = !beat ? "miss" : ($2==gscan[id] ? "scan" : "alternate")
  lfam = ($3=="unclear") ? "unclear" : (($3==m[1]) ? "right" : "WRONG")
  wfam = ($5==m[1]) ? "right" : "WRONG"
  print id, m[1], m[2], beat, how, $3, $4, lfam, $5, $6, wfam, $7, $9
}' "$d/scans.tsv" "$d/run-scan.tsv" |
awk 'BEGIN { print "id\tfamily\tfeet\tbeat_ok\tmatched\tfamily_line\tfeet_line\tline_call\tfamily_window\tfeet_window\twindow_call\tunknown_words\tms" } { print }' > "$d/score-scan.tsv"

awk -F'\t' 'NR>1 {
  n++; b+=$4; f=$2; nf[f]++; bf[f]+=$4
  if ($8=="WRONG") wl++; if ($8!="unclear") def++; if ($11=="right") wr++
  if ($8=="right") { lr++; if ($7==$3) lfeet++ }
  if ($11=="right") { if ($10==$3) wfeet++ }
}
END {
  printf "beat agreement      %d/%d  (bar >=90)\n", b, n
  printf "wrong family, line  %d      (bar 0)\n", wl
  printf "definite, line      %d/%d  (bar >=80)\n", def, n
  printf "window family right %d/%d  (bar 100)\n", wr, n
  printf "feet, line          %d/%d of right definite calls\n", lfeet, lr
  printf "feet, window        %d/%d of right window calls\n", wfeet, wr
  for (f in nf) printf "beat %-10s %d/%d\n", f, bf[f], nf[f]
}' "$d/score-scan.tsv"
