#!/bin/sh
# research/27 reconciliation: build passages.tsv, passages.txt and gold.tsv (plain shell + awk).
# Inputs: ../passages-v1.tsv (extractor's 120), ../label-A.tsv, ../label-B.tsv, decisions.tsv,
#         replacements.tsv, repl-extract.tsv. Outputs written to ../
set -e
cd "$(dirname "$0")"
G=..
# 1. passages.tsv: drop the 5 replaced rows, append the replacements (new ids p121-p125)
awk -F'\t' -v OFS='\t' '
  FILENAME=="replacements.tsv" { if (FNR>1) { rep[$2]=$1; slot[$1]=$3; st[$1]=$4; bk[$1]=$5; rg[$1]=$6; pos[$1]=$7; old[$1]=$2; order[++n]=$1 } next }
  FILENAME=="repl-extract.tsv" { split($1, s, "/"); key=s[1] "/" s[2]; nl[key]=$2; tx[key]=$3; next }
  FNR==1 { print; next }
  !($1 in rep) { print }
  END {
    w["C3"]="Macaulay, Horatius"; w["F5"]="Walt Whitman, Drum-Taps"; w["I3"]="Robert Frost, North of Boston"; w["F2"]="Lola Ridge, The Ghetto, and Other Poems"
    for (i=1;i<=n;i++) { id=order[i]; key=slot[id] "/" st[id]; split(pos[id], pp, " of ")
      print id, w[slot[id]] " (replacement for " old[id] ")", "books/" bk[id] ".txt lines " rg[id] " (stanza " st[id] "; position " pp[1] " of " pp[2] " eligible stanzas; reconciler replacement for " old[id] ")", nl[key], tx[key] }
  }' replacements.tsv repl-extract.tsv $G/passages-v1.tsv > $G/passages.tsv
# 2. passages.txt: id, lines, blank line (same layout as the extractor's)
awk -F'\t' 'NR>1 { print $1; n=split($5, L, " / "); for (i=1;i<=n;i++) print L[i]; print "" }' $G/passages.tsv > $G/passages.txt
# 3. gold.tsv
awk -F'\t' -v OFS='\t' '
  function nk(k) { return (k ~ /^common/) ? "common" : k }
  function nb(k,b) { return (k ~ /^common/ || k=="free" || k=="mixed") ? "-" : b }
  function na(a) { if (a=="-" || a=="") return "-"; if (a ~ /^common/) return "common"; gsub(/ /, ":", a); return a }
  FILENAME=="decisions.tsv"    { if (FNR>1) { D[$1]=$2 OFS $3 OFS $4 OFS $5 } next }
  FILENAME=="replacements.tsv" { if (FNR>1) { R[$1]=$8 OFS $9 OFS $10 OFS $11; gone[$2]=1 } next }
  FILENAME ~ /label-A/         { if (FNR>1) { A[$1]=nk($2) "|" nb($2,$3); AA[$1]=na($4) } next }
  FNR==1 { print "id", "kind", "beats", "alternate", "reason"; next }
  { id=$1; if (id in gone) next
    if (id in D) { print id, D[id]; next }
    k=nk($2); b=nb($2,$3); a=na($4)
    if (A[id] != k "|" b) { print "UNRESOLVED " id > "/dev/stderr"; exit 1 }
    if (AA[id] != a) { print "ALT-UNRESOLVED " id > "/dev/stderr"; exit 1 }
    print id, k, b, a, "A and B agree. B (blind): " $5 }
  END { for (r in R) print r, R[r] }' decisions.tsv replacements.tsv $G/label-A.tsv $G/label-B.tsv | { IFS= read -r h; echo "$h"; sort; } > $G/gold.tsv
