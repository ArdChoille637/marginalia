#!/bin/sh
# Scores run-scan.tsv against scans.tsv for research/23. Shell and awk only, no Python.
# Adapted from research/probes/scansion/score-scan.sh (research/22).
# Usage: sh score-scan.sh   (from any folder; writes score-scan.tsv next to this script
#        and prints the summary)
# Ids q001-q100 are the metrical lines, q101-q120 the free-verse lines (meter_given "free").
d=$(cd "$(dirname "$0")" && pwd)

# Per-row table. Gold: id family work meter_given line window scan alternate notes.
# Run:  id scan family_line feet_line family_window feet_window unknown_words deviations ms
#       built_words cost_line cost_window
awk -F'\t' -v OFS='\t' '
FNR==1 { next }
NR==FNR { work[$1]=$3; meter[$1]=$4; gscan[$1]=$7; galt[$1]=$8; next }
{
  id=$1; split(meter[id], m, ":"); fam=m[1]; feet=(fam=="free") ? "" : m[2]
  # Beat: exact match on the scan or the declared alternate; an unknown word is a miss.
  beat = ($7=="" && ($2==gscan[id] || (galt[id]!="" && $2==galt[id]))) ? 1 : 0
  how = !beat ? "miss" : ($2==gscan[id] ? "scan" : "alternate")
  if (fam=="free") {
    lcall = ($3=="none" || $3=="unclear") ? "no-meter" : "METER"
    wcall = ($5=="none" || $5=="unclear") ? "no-meter" : "METER"
  } else {
    lcall = ($3=="unclear" || $3=="none") ? $3 : (($3==fam) ? "right" : "WRONG")
    wcall = ($5==fam) ? "right" : "WRONG"
  }
  # Feet: line compared with the given count; window with the test line count, except
  # that either 4 or 3 is right in John Gilpin and Snark windows (note 23, "Reported without a bar").
  lfeet = (lcall=="right") ? (($4==feet) ? "ok" : "off") : ""
  if (wcall=="right") {
    either = (work[id] ~ /Gilpin|Snark/) && ($6=="3" || $6=="4")
    wfeet = ($6==feet || either) ? "ok" : "off"
  } else wfeet = ""
  print id, fam, feet, work[id], beat, how, $3, $4, lcall, lfeet, $5, $6, wcall, wfeet, $7, $10, $9
}' "$d/scans.tsv" "$d/run-scan.tsv" |
awk 'BEGIN { print "id\tfamily\tfeet\twork\tbeat_ok\tmatched\tfamily_line\tfeet_line\tline_call\tfeet_line_ok\tfamily_window\tfeet_window\twindow_call\tfeet_window_ok\tunknown_words\tbuilt_words\tms" } { print }' > "$d/score-scan.tsv"

awk -F'\t' '
NR==1 { next }
{
  id=$1; f=$2; w=$4; ms[++nms]=$17+0; wms[w]+=$17; wn[w]++
  if ($15!="") unk++; if ($16!="") { bl++; nb=split($16, z, "; "); bw+=nb }
  if (f=="free") {
    fn++; fb+=$5; if ($6=="alternate") fba++
    if ($9=="no-meter") fl++; if ($13=="no-meter") fw++; else fwl=fwl " " id "(" $11 " " $12 ")"
    if ($15!="") funk++; if ($16!="") fbl++
    wb[w]+=$5; wl_no[w]+=($9=="no-meter"); ww_no[w]+=($13=="no-meter"); wkind[w]="free"
    next
  }
  n++; b+=$5; if ($6=="alternate") ba++; if ($6=="scan") bs++
  nf[f]++; bf[f]+=$5; wb[w]+=$5
  if ($9=="WRONG") { wl++; wll=wll " " id "(" $7 " " $8 ")" }
  if ($9=="right" || $9=="WRONG") def++
  if ($9=="right") { lr++; lrf[f]++; lrw[w]++; if ($10=="ok") { lfeet++; lff[f]++ } else lfo=lfo " " id "(" $8 ", not " $3 ")" }
  if ($9=="WRONG") { lwf[f]++; lww[w]++ }
  if ($9=="unclear") { luf[f]++; luw[w]++ }
  if ($9=="none") { lnf[f]++; lnw[w]++ }
  if ($13=="right") { wr++; wrf[f]++; wrw[w]++; if ($14=="ok") { wfeet++; wff[f]++ } else wfo=wfo " " id "(" $12 ", not " $3 ")" }
  else wwl=wwl " " id "(" $11 " " $12 ")"
  if ($15!="") { munk++; mul=mul " " id }
  if ($16!="") { mbl++; if ($5) mblok++ }
  wkind[w]="metrical"
}
END {
  print "== Bars"
  printf "beat agreement, metrical      %d/%d (%d scan, %d alternate)  bar >=90  %s\n", b, n, bs, ba, (b>=90?"PASS":"FAIL")
  printf "wrong family, single line     %d  bar 0  %s %s\n", wl, (wl==0?"PASS":"FAIL"), wll
  printf "definite family, single line  %d/%d  bar >=80  %s\n", def, n, (def>=80?"PASS":"FAIL")
  printf "window family right           %d/%d  bar 100  %s  wrong:%s\n", wr, n, (wr==n?"PASS":"FAIL"), wwl
  printf "free-verse windows no meter   %d/%d  bar >=18  %s  named:%s\n", fw, fn, (fw>=18?"PASS":"FAIL"), fwl
  print "== No bar"
  printf "free-verse beat agreement     %d/%d (%d on the alternate)\n", fb, fn, fba
  printf "free-verse single line no meter %d/%d\n", fl, fn
  printf "feet, single line             %d/%d of right definite calls; off:%s\n", lfeet, lr, lfo
  printf "feet, window                  %d/%d of right windows; off:%s\n", wfeet, wr, wfo
  printf "lines with an unknown word    %d (metrical %d:%s; free %d)\n", unk, munk, mul, funk
  printf "lines with a built word       %d (metrical %d, of which %d beat-ok; free %d); built words %d\n", bl, mbl, mblok, fbl, bw
  print "== Per family (beat; line right/wrong/unclear/none; feet line; window right; feet window)"
  split("iambic trochaic anapestic dactylic", F, " ")
  for (i=1;i<=4;i++) { f=F[i]; printf "%-10s %d/%d  %d/%d/%d/%d  %d/%d  %d/%d  %d/%d\n", f, bf[f], nf[f], lrf[f], lwf[f], luf[f], lnf[f], lff[f], lrf[f], wrf[f], nf[f], wff[f], wrf[f] }
  print "== Per work (beat; line right/wrong/unclear/none or free: line no-meter; window right or free: window no-meter; mean ms)"
  for (w in wn) {
    if (wkind[w]=="free") printf "%-45s beat %d/%d  line no-meter %d/%d  window no-meter %d/%d  %.2f ms\n", w, wb[w], wn[w], wl_no[w], wn[w], ww_no[w], wn[w], wms[w]/wn[w]
    else printf "%-45s beat %d/%d  line %d/%d/%d/%d  window %d/%d  %.2f ms\n", w, wb[w], wn[w], lrw[w], lww[w], luw[w], lnw[w], wrw[w], wn[w], wms[w]/wn[w]
  }
  # timing: mean, median, range (simple insertion sort, 120 values)
  for (i=2;i<=nms;i++) { v=ms[i]; j=i-1; while (j>0 && ms[j]>v) { ms[j+1]=ms[j]; j-- } ms[j+1]=v }
  t=0; for (i=1;i<=nms;i++) t+=ms[i]
  med = (nms%2) ? ms[(nms+1)/2] : (ms[nms/2]+ms[nms/2+1])/2
  printf "== Timing per line (scan with meter, detect line, detect window): mean %.2f ms, median %.2f ms, range %.1f-%.1f ms, n=%d\n", t/nms, med, ms[1], ms[nms], nms
}' "$d/score-scan.tsv"
