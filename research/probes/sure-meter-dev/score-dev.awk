# Scores a detect-passage run on development passages. Usage: awk -f score-dev.awk passages.tsv run.tsv
# passages.tsv: id \t label \t line (label: family:beats, common, free, mixed; alternates joined with |).
# A call is correct when it equals the label or one of its alternates. Free: any call is false. Mixed: any call is
# wrong except common (counted apart: loose ballad lines can read as common metre).
BEGIN { FS = OFS = "\t" }
FNR == NR { if (FNR > 1 && !($1 in lab)) { lab[$1] = $2; order[++np] = $1 } next }
FNR == 1 { for (i = 1; i <= NF; i++) c[$i] = i; next }
{
  id = $c["id"]; call = $c["call"]; L = lab[id]; if (L == "") { print "no label: " id > "/dev/stderr"; next }
  kind = (L == "free" || L == "mixed") ? L : "metrical"
  n[kind]++
  if (call == "none") { if (kind == "metrical") miss[++nm] = id "\t" L "\t" $c["reason"]; next }
  if (kind == "free") { fv++; bad[++nb] = "FALSE " id "\t" call "\t(free)"; next }
  if (kind == "mixed") { if (call == "common") mixc++; else { mixw++; bad[++nb] = "MIXED " id "\t" call "\t(mixed)" } ; next }
  named++; ok = 0; k = split(L, A, "|"); for (i = 1; i <= k; i++) if (A[i] == call) ok = 1
  if (ok) right++; else { wrong++; bad[++nb] = "WRONG " id "\t" call "\t(" L ")" }
  split(L, F, ":"); fam = (L == "common") ? "common" : F[1]; nf[fam]++
}
END {
  for (id in lab) { L = lab[id]; if (L != "free" && L != "mixed") { split(L, F, ":"); fam = (L == "common") ? "common" : F[1]; tot[fam]++ } }
  printf "free verse: %d of %d named (false)\n", fv, n["free"]
  printf "metrical: %d of %d named, %d correct, %d wrong\n", named, n["metrical"], right, wrong
  printf "mixed (not scored): %d of %d named common, %d named something else\n", mixc, n["mixed"], mixw
  for (f in tot) printf "  %-10s %d of %d named\n", f, nf[f], tot[f]
  for (i = 1; i <= nb; i++) print "  " bad[i]
  if (verbose) for (i = 1; i <= nm; i++) print "  NOTSURE " miss[i]
}
