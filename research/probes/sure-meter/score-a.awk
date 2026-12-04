# research/27 scorer A. Usage: awk -f score-a.awk gold.tsv run.tsv
# Reads the gold (columns by name if the first row is a header starting "id", else id, kind, beats, alternate) and a
# detect-passage run (columns by header name). Prints the bars, the counts (COUNT lines, compared with scorer B), every
# wrong or false name, every not-sure metrical passage, per kind and per beats, and the timing.
function trim(s) { gsub(/^[ \t]+|[ \t]+$/, "", s); return s }
# A label cell (kind, beats) in any of the gold's forms → "family:beats", "common", "free", "mixed", "" (none), or "?"
# (unreadable: the scorer stops). Strict: a cell with more than one number, or a word it doesn't know, is "?", except
# the explicit iambic "4 and 3" / "4/3" forms, which are common metre (lines taking turns between 4 and 3 beats).
function norm(kind, beats,   k, b, fam, rest, t, nn, num, m, W, i, word, n, named) {
  k = tolower(trim(kind)); b = tolower(trim(beats))
  if (k == "" || k == "-" || k == "—" || k == "none" || k == "n/a") return (b == "" || b == "-" || b == "—") ? "" : "?"
  if (k ~ /^common/ || k ~ /^ballad( metre| meter)?$/) return "common"
  if (k ~ /^free( verse)?$/) return "free"
  if (k ~ /^mixed/) return "mixed"
  fam = ""
  if (k ~ /^iamb/) fam = "iambic"; else if (k ~ /^troch/) fam = "trochaic"; else if (k ~ /^anap/) fam = "anapestic"; else if (k ~ /^dact/) fam = "dactylic"
  if (fam == "") return "?"
  rest = k; sub(/^[a-z]+/, "", rest)
  if (b != "" && b != "-" && b != "—") rest = rest " " b
  t = rest; gsub(/[ \t:,;()]+/, " ", t); t = trim(t)
  if (t ~ /^4 ?(and|\/|-|&) ?3( beats?)?$/ || t ~ /^4 ?(and|\/|-|&) ?3 beats? (a|per) line$/) return fam == "iambic" ? "common" : "?"
  nn = 0; t = rest
  while (match(t, /[0-9]+/)) { nn++; num = substr(t, RSTART, RLENGTH); t = substr(t, RSTART + RLENGTH) }
  if (nn > 1) return "?"
  named = ""
  m = split(rest, W, /[ \t:,;()]+/)
  for (i = 1; i <= m; i++) {
    word = W[i]; if (word == "") continue
    if (word ~ /^[0-9]+$/) continue
    if (word == "beat" || word == "beats" || word == "a" || word == "per" || word == "line" || word == "feet" || word == "foot") continue
    if (word == "monometer") n = 1; else if (word == "dimeter") n = 2; else if (word == "trimeter") n = 3
    else if (word == "tetrameter") n = 4; else if (word == "pentameter") n = 5; else if (word == "hexameter") n = 6
    else if (word == "heptameter") n = 7; else if (word == "octameter") n = 8; else return "?"
    if (named != "" && named != n) return "?"
    named = n
  }
  if (nn == 1 && named != "" && named + 0 != num + 0) return "?"
  n = (nn == 1) ? num + 0 : named
  if (n == "" || n < 1 || n > 8) return "?"
  return fam ":" n
}
BEGIN { FS = "\t" }
FNR == NR {
  if (FNR == 1 && tolower(trim($1)) == "id") {
    for (i = 1; i <= NF; i++) G[tolower(trim($i))] = i
    if (!("alternate" in G) && ("alt" in G)) G["alternate"] = G["alt"]
    if (!("kind" in G)) { print "ERROR: the gold's header has no kind column"; bad = 1; exit 1 }
    next
  }
  if (!("id" in G)) { G["id"] = 1; G["kind"] = 2; G["beats"] = 3; G["alternate"] = 4 }
  id = trim($G["id"]); if (id == "") next
  if (id in label) { print "ERROR: gold id " id " twice"; bad = 1; exit 1 }
  label[id] = norm($G["kind"], ("beats" in G) ? $G["beats"] : "")
  alt[id] = ("alternate" in G) ? norm($G["alternate"], "") : ""
  if (label[id] == "?" || label[id] == "" || alt[id] == "?") { print "ERROR: can't read the label of " id ": " $0; bad = 1; exit 1 }
  if (label[id] == "free" && alt[id] != "") { print "ERROR: free-verse label with an alternate: " id; bad = 1; exit 1 }
  order[++ng] = id
  next
}
FNR == 1 { for (i = 1; i <= NF; i++) R[$i] = i; if (!("id" in R) || !("call" in R) || !("ms" in R)) { print "ERROR: run has no id/call/ms header"; bad = 1; exit 1 } ; next }
{
  id = $R["id"]
  if (!(id in label)) { print "ERROR: run has id " id " that the gold doesn't"; bad = 1; exit 1 }
  if (id in call) { print "ERROR: run has id " id " twice"; bad = 1; exit 1 }
  call[id] = $R["call"]; ms[id] = $R["ms"] + 0; nl[id] = ("lines" in R) ? $R["lines"] : "?"; why[id] = ("reason" in R) ? $R["reason"] : ""
}
END {
  if (bad) exit 1
  for (i = 1; i <= ng; i++) if (!(order[i] in call)) { print "ERROR: no call for " order[i]; exit 1 }
  for (i = 1; i <= ng; i++) {
    id = order[i]; L = label[id]; c = call[id]
    if (ms[id] > slow) { slow = ms[id]; slowid = id }
    if (nl[id] != "?" && nl[id] < 2) short = short " " id
    if (L == "mixed") { mixed++; if (c != "none") mixednamed++; continue }
    if (L == "free") { free++; if (c != "none") { falsefree++; list = list "\n  FALSE  " id "  named " c "  (free verse)" } ; continue }
    met++
    split(L, P, ":"); kind = (L == "common") ? "common" : P[1]; bt = (L == "common") ? "common" : P[2]
    kn[kind]++; bn[bt]++
    if (c == "none") { notsure = notsure "\n  not sure  " id "  " L (alt[id] != "" ? " (alt " alt[id] ")" : "") "  " why[id]; continue }
    named++; kd[kind]++; bd[bt]++
    if (c == L || (alt[id] != "" && c == alt[id])) { right++; kr[kind]++; br[bt]++ }
    else { wrong++; kw[kind]++; bw[bt]++; list = list "\n  WRONG  " id "  named " c "  label " L (alt[id] != "" ? " (alt " alt[id] ")" : "") }
  }
  b1 = (falsefree + 0 <= 1); b2 = (named + 0 >= 70 && wrong + 0 == 0); sp = (slow < 250)
  printf "research/27 scored run: %d passages (%d metrical, %d free verse, %d mixed)\n", ng, met, free, mixed
  if (met != 100 || free != 20) printf "NOTE: research/27 expects 100 metrical and 20 free-verse passages\n"
  if (short != "") printf "NOTE: passages read with fewer than 2 lines (input format?):%s\n", short
  printf "bar 1 (free verse: at most 1 named):            %d of %d named  -> %s\n", falsefree, free, b1 ? "PASS" : "FAIL"
  printf "bar 2 (metrical: at least 70 named, 0 wrong):   %d of %d named, %d correct, %d wrong  -> %s\n", named, met, right, wrong, b2 ? "PASS" : "FAIL"
  printf "speed (each passage under 250 ms):              slowest %.1f ms (%s)  -> %s\n", slow, slowid, sp ? "PASS" : "FAIL"
  printf "VERDICT: %s\n", (b1 && b2 && sp) ? "PASS (both bars and speed)" : ((b1 && b2) ? "BARS PASS, SPEED FAILS" : "FAIL")
  printf "COUNT free %d %d\nCOUNT metrical %d named %d right %d wrong %d\nCOUNT mixed %d %d\n", free, falsefree, met, named, right, wrong, mixed, mixednamed
  print "\nper kind (named / correct / wrong of total):"
  for (k in kn) printf "  %-10s %3d / %3d / %3d of %3d\n", k, kd[k], kr[k], kw[k], kn[k]
  print "per beats per line:"
  for (k in bn) printf "  %-10s %3d / %3d / %3d of %3d\n", k, bd[k], br[k], bw[k], bn[k]
  if (mixed) printf "mixed (no bar): %d of %d named\n", mixednamed, mixed
  print "\nwrong or false names:" (list == "" ? " none" : list)
  print "\nnot-sure metrical passages:" (notsure == "" ? " none" : notsure)
}
