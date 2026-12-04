# Development aid: re-decides "sure" from a detect-passage run's numbers with other thresholds (no rebuild), scored
# as score-dev.awk scores. Usage: awk -v ceil=0.12 -v fm=0.3 ... -f sim.awk passages.tsv run.tsv [-v show=1]
BEGIN { FS = OFS = "\t"
  if (minL == "") minL = 3; if (ceil == "") ceil = 0.15; if (fm == "") fm = 0.3; if (agr == "") agr = 0.5
  if (dis == "") dis = 0.2; if (bs == "") bs = 0.7; if (bm == "") bm = 0.3; if (spr == "") spr = 0.3
  if (two == "") two = 0; if (fm2 == "") fm2 = 0.6; if (ceil2 == "") ceil2 = 0.1; if (syl2 == "") syl2 = 12
  if (shortSyl == "") shortSyl = 0; if (agrShort == "") agrShort = agr; if (scale == "") scale = 1
}
FNR == NR { if (FNR > 1 && !($1 in lab)) lab[$1] = $2; next }
FNR == 1 { for (i = 1; i <= NF; i++) c[$i] = i; next }
{
  id = $c["id"]; L = lab[id]; n = $c["lines"]; best = $c["best"]; syl = $c["syllables"] / (n ? n : 1)
  F = $c["family_margin"]; if (F == "inf") F = 99; M = $c["beat_margin"]; if (M == "inf") M = 99
  ag = $c["agree"]; ds = $c["disagree"]; bmatch = $c["beats_match"]; cps = $c["cost_per_syl"]; sp = $c["spread"]
  # scale > 1 relaxes every threshold (closeness check: does anything free come close?)
  why = ""
  a = (shortSyl > 0 && syl < shortSyl) ? agrShort : agr
  if (n < minL) {
    if (!(two && n == 2 && ag == 2 && bmatch == 2 && F >= fm2 / scale && cps <= ceil2 * scale && syl >= syl2)) why = "few"
  }
  if (why == "") {
    if (cps > ceil * scale) why = "cost"
    else if (F < fm / scale) why = "fam"
    else if (ag < a / scale * n || ds > dis * scale * n) why = "agree"
    else if (bmatch < bs / scale * n) why = "beats"
    else if (M < bm / scale) why = "bm"
    else if (sp > spr * scale) why = "spread"
  }
  call = why == "" ? best : "none"
  kind = (L == "free" || L == "mixed") ? L : "metrical"; N[kind]++
  if (call == "none") { W[kind "\t" why]++; next }
  if (kind == "free") { fv++; if (show) print "FALSE", id, call; next }
  if (kind == "mixed") { if (call != "common") { mixw++; if (show) print "MIXED", id, call }; next }
  named++; ok = 0; k = split(L, A, "|"); for (i = 1; i <= k; i++) if (A[i] == call) ok = 1
  if (ok) right++; else { wrong++; if (show) print "WRONG", id, call, L }
}
END {
  printf "free %d/%d  metrical named %d/%d (%.1f%%) right %d wrong %d  mixed-other %d\n", fv, N["free"], named, N["metrical"], 100*named/N["metrical"], right, wrong, mixw
  if (why_show) for (k in W) print "  notsure", k, W[k]
}
