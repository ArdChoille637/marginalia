#!/bin/bash
# research/26: score the second rhyme panel check. Shell and awk only (no Python).
# Reads expected.tsv (hand classes inline as word:class), queries.tsv, run-panel.tsv (the frozen batch-panel run),
# junk-judged-all.tsv / junk-judged.tsv (the junk judge's marks) and judge-ns-A.tsv / judge-ns-B.tsv (the two near and
# slant judges), research/24's expected list (development words, regression only) and research/21's lists in
# ../pronounce. Runs the frozen marginalia-pronounce CLI (never the app) to re-check the run, time the queries, explain
# misses and re-run the regressions. Writes everything under score/ and regression/ next to this script and prints the
# summary. Every bar is scored on all 40 queries and on the unseen 28 (the 40 minus the 12 leaked words).
set -eu
export LC_ALL=C

REPO=/Volumes/ExtSSD/Claude/marginalia-rhyme
P=$REPO/research/probes/rhyme-panel2
P24=$REPO/research/probes/rhyme-panel
R=$REPO/research/probes/pronounce
NOTE=$REPO/research/26-rhyme-panel-check-2.md
BIN=/Volumes/ExtSSD/Claude/marginalia-build/rhyme-build/out/Products/Release/marginalia-pronounce
ST=$(dirname "$BIN")/marginalia-selftest
FREQ=/Volumes/ExtSSD/Claude/marginalia-build/data/wordfreq/wordfreq.tsv
FROZEN=7295cf0a892ec8dd3bf0690a31cbea466e27fc27
FINGERPRINT=8104927fc64674e21dc6fdc645e4ad33a385e3d4
GOLD_EXPECTED=6fec0bad5e026f902f1c8d71121c4b3f65cfccb7f8730d9d7c94a76a0e253489
GOLD_QUERIES=159e1dbc663c26253166126d5d1c66b2432be50e866cd42407f716363c600b53
# The 12 query words the panel changer saw (research/26, "Blindness breach").
SEEN="pilgrim angel warmth beautiful entrance spirit minute wound desert lady mystery butterfly"
# The 3 variant-dependent near items (Gold fingerprint).
VARDEP="wound:moon desert:heard desert:earth"
OUT=$P/score
REG=$P/regression
TMP=$(mktemp -d "${TMPDIR:-/tmp}/score-panel2.XXXXXX")
trap 'rm -rf "$TMP"' EXIT
mkdir -p "$OUT" "$REG"
TAB=$(printf '\t')

# ---------------------------------------------------------------- 0. frozen code, gold list, binary, data
{
  echo "frozen commit   $FROZEN"
  echo "HEAD            $(git -C "$REPO" rev-parse HEAD)"
  if git -C "$REPO" merge-base --is-ancestor "$FINGERPRINT" "$FROZEN"; then
    echo "fingerprint     $FINGERPRINT is an ancestor of the frozen commit"
  else
    echo "fingerprint     $FINGERPRINT is NOT an ancestor of the frozen commit"
  fi
  for f in expected queries; do
    case $f in expected) gold=$GOLD_EXPECTED;; queries) gold=$GOLD_QUERIES;; esac
    now=$(shasum -a 256 "$P/$f.tsv" | awk '{print $1}')
    atfp=$(git -C "$REPO" show "$FINGERPRINT:research/probes/rhyme-panel2/$f.tsv" | shasum -a 256 | awk '{print $1}')
    infz=$(git -C "$REPO" show "$FROZEN:research/probes/rhyme-panel2/$f.tsv" | shasum -a 256 | awk '{print $1}')
    innote=$(grep -c "$gold" "$NOTE" || true)
    echo "$f.tsv    sha256 $now; at the fingerprint commit $atfp; at the frozen commit $infz; gold $gold (in the note: $innote line)  $([ "$now" = "$gold" ] && [ "$atfp" = "$gold" ] && [ "$infz" = "$gold" ] && echo MATCH || echo MISMATCH)"
  done
  if git -C "$REPO" diff --quiet "$FROZEN" -- app/ && [ -z "$(git -C "$REPO" status --porcelain -- app/)" ]; then
    echo "app/ vs frozen  no changes (git diff $FROZEN -- app/ is empty; no untracked files under app/)"
  else
    echo "app/ vs frozen  CHANGED"
  fi
  newer=$(find "$REPO/app/Sources/MarginaliaKit" "$REPO/app/Sources/marginalia-pronounce" "$REPO/app/Package.swift" -newer "$BIN" -type f | wc -l | tr -d ' ')
  echo "binary          $(stat -f '%Sm' -t '%Y-%m-%d %H:%M:%S' "$BIN") $BIN"
  echo "newest source   $(find "$REPO/app/Sources/MarginaliaKit" "$REPO/app/Sources/marginalia-pronounce" "$REPO/app/Package.swift" -type f -exec stat -f '%Sm %N' -t '%Y-%m-%d %H:%M:%S' {} + | sort | tail -1) (MarginaliaKit + marginalia-pronounce)"
  echo "sources of marginalia-pronounce newer than the binary: $newer"
  echo "index           cmudict sha256 $("$BIN" info 2>/dev/null | awk '/sha256/{h=$3} /matches|DOES NOT/{m=$1} END{print h " (" m " cmudict.dict)"}')"
  echo "wordfreq        sha256 $(shasum -a 256 "$FREQ" | awk '{print $1}')  $FREQ"
  echo "wordfreq README $(grep -o '[0-9a-f]\{64\}' "$(dirname "$FREQ")/README.md" | head -1) (first SHA-256 in README.md)"
  if [ -x "$ST" ] && [ -z "$(find "$REPO/app/Sources/MarginaliaKit" "$REPO/app/Sources/marginalia-selftest" -newer "$ST" -type f)" ]; then
    "$ST" > "$OUT/selftest.txt" 2>&1 && st=ok || st=failed
    echo "selftest        $(stat -f '%Sm' -t '%Y-%m-%d %H:%M:%S' "$ST"): $(grep -c '^  ok ' "$OUT/selftest.txt" || true) ok, $(grep -c '^  FAIL ' "$OUT/selftest.txt" || true) FAIL, last line: $(tail -1 "$OUT/selftest.txt") (exit $st)"
  else
    echo "selftest        binary missing or older than its sources: not run"
  fi
} > "$OUT/frozen.txt"

# The overlap grep of app/Sources for the 40 query words, at the freeze (overlap-log.md's command).
printf 'id\tword\tapp_sources_lines\tfiles\n' > "$OUT/overlap-at-freeze.tsv"
awk -F'\t' 'NR>1{print $1 "\t" $2}' "$P/queries.tsv" | while IFS="$TAB" read -r id w; do
  s=$(cd "$REPO" && grep -rciw -- "$w" app/Sources | awk -F: '{s+=$NF} END{print s+0}')
  f=$(cd "$REPO" && grep -rliw -- "$w" app/Sources | tr '\n' ' ' || true)
  printf '%s\t%s\t%s\t%s\n' "$id" "$w" "$s" "${f:--}" >> "$OUT/overlap-at-freeze.tsv"
done

# ---------------------------------------------------------------- 1. inputs
awk -F'\t' 'NR>1{print $2}' "$P/queries.tsv" > "$TMP/queries.txt"
awk -F'\t' 'NR>1{print $1}' "$P/expected.tsv" | cmp -s - "$TMP/queries.txt" || { echo "expected.tsv and queries.tsv list different words" >&2; exit 1; }
# set: "seen" (one of the 12 leaked words) or "unseen"
printf '%s\n' $SEEN > "$TMP/seen.txt"
[ "$(grep -cxf "$TMP/seen.txt" "$TMP/queries.txt")" = 12 ] || { echo "the 12 seen words aren't all queries" >&2; exit 1; }
SETAWK='NR==FNR{ seen[$1]=1; next }'
# Hand classes for common_near_or_slant, inline in expected.tsv as word:class.
awk -F'\t' -v vd="$VARDEP" "$SETAWK"'
BEGIN{ n=split(vd,a," "); for(i=1;i<=n;i++){ split(a[i],b,":"); v[b[1] "\t" b[2]]=1 } }
FNR>1{ n=split($3,a,","); for(i=1;i<=n;i++){ split(a[i],b,":"); k=$1 "\t" b[1]
  print $1 "\t" b[1] "\t" b[2] "\t" ($1 in seen ? "seen" : "unseen") "\t" (k in v ? "variant-dependent" : "-") } }' \
  "$TMP/seen.txt" "$P/expected.tsv" | { printf 'query\tword\thand_class\tset\tvariant\n'; cat; } > "$OUT/hand-classes.tsv"
awk -F'\t' 'NR>1 && $3!="near" && $3!="slant"{bad++} END{exit bad>0}' "$OUT/hand-classes.tsv" || { echo "a hand class isn't near or slant" >&2; exit 1; }

# ---------------------------------------------------------------- 2. re-run the frozen panel; speed; load
: > "$OUT/speed-batch.txt"
for i in 1 2 3; do
  { TIMEFORMAT='%3R'; time "$BIN" batch-panel "$TMP/queries.txt" > "$TMP/rerun$i.tsv" 2> "$TMP/rerun$i.err"; } 2> "$TMP/wall$i.txt"
  if cmp -s "$TMP/rerun$i.tsv" "$P/run-panel.tsv"; then same="byte-identical to run-panel.tsv"; else same="DIFFERS from run-panel.tsv"; fi
  echo "batch run $i: $(grep -h 'index .*loaded in' "$TMP/rerun$i.err" | sed 's/.*loaded in/index loaded in/') | $(grep -h 'common-word table' "$TMP/rerun$i.err") | $(grep -h 'queries:' "$TMP/rerun$i.err") | whole process $(awk '{printf "%.0f ms", $1*1000}' "$TMP/wall$i.txt") | $same" >> "$OUT/speed-batch.txt"
done
# Per query, each in its own process: the panel's own clock (query word in → all groups ranked), the index and table
# load from the log, and the whole process from start to exit (bash `time`), so load = whole process − panel is the
# whole load from process start to ready, plus printing and exit.
printf 'word\tpanel_ms\tindex_ms\ttable_ms\tprocess_ms\tprocess_minus_panel_ms\n' > "$OUT/speed-per-query.tsv"
while read -r q; do
  { TIMEFORMAT='%3R'; time "$BIN" panel "$q" 2> "$TMP/one.err" > /dev/null < /dev/null; } 2> "$TMP/onewall.txt"
  awk -v q="$q" -v wall="$(cat "$TMP/onewall.txt")" '
    /index .*loaded in/{i=$(NF-1)} /common-word table loaded in/{t=$(NF-1)} /panel built in/{p=$(NF-1)}
    END{ printf "%s\t%s\t%s\t%s\t%.0f\t%.0f\n", q, p, i, t, wall*1000, wall*1000-p }' "$TMP/one.err" >> "$OUT/speed-per-query.tsv"
done < "$TMP/queries.txt"

# ---------------------------------------------------------------- 3. where each word sits in the default panel
# key "query<TAB>word" -> "group#rank,group#rank" (all places in the default panel, case ignored)
pos_awk='NR==FNR{ if (FNR>1){ k=$1 "\t" tolower($4); pos[k]=(k in pos ? pos[k] "," : "") $2 "#" $3 }; next }'

# 3a. common perfect: top 15 of the perfect list
awk -F'\t' "$pos_awk"'
FNR==1{ f++ } f==1{ seen[$1]=1; next }
FNR>1 && $2!="-"{
  n=split($2,a,",")
  for(i=1;i<=n;i++){
    k=$1 "\t" a[i]; hit=0; ip=(k in pos); m=split(pos[k],c,",")
    for(j=1;j<=m;j++){ split(c[j],d,"#"); if(d[1]=="perfect" && d[2]<=15) hit=1 }
    print $1 "\t" a[i] "\t" ($1 in seen ? "seen" : "unseen") "\t" (hit?"hit":"miss") "\t" (ip ? pos[k] : "not in the default panel")
  }
}' "$P/run-panel.tsv" "$TMP/seen.txt" "$P/expected.tsv" | { printf 'query\tword\tset\tresult\twhere_in_default_panel\n'; cat; } > "$OUT/perfect.tsv"

# 3b. common near or slant: top 15 of the matching hand-class group; also top 15 of either group (no bar)
awk -F'\t' "$pos_awk"'
FNR>1{
  k=$1 "\t" $2; hit=0; either=0; ip=(k in pos); m=split(pos[k],c,",")
  for(j=1;j<=m;j++){ split(c[j],d,"#")
    if(d[1]==$3 && d[2]<=15) hit=1
    if((d[1]=="near"||d[1]=="slant") && d[2]<=15) either=1 }
  print $1 "\t" $2 "\t" $3 "\t" $4 "\t" $5 "\t" (hit?"hit":"miss") "\t" (either?"yes":"no") "\t" (ip ? pos[k] : "not in the default panel")
}' "$P/run-panel.tsv" "$OUT/hand-classes.tsv" | { printf 'query\tword\thand_class\tset\tvariant\tresult\tin_top15_near_or_slant\twhere_in_default_panel\n'; cat; } > "$OUT/near-slant.tsv"
# research/21's classifier (the definitions, all pronunciations) for every near or slant item: is the hand class right?
printf 'query\tword\thand_class\tdefinition_class\tagree\n' > "$OUT/near-slant-definitions.tsv"
awk -F'\t' 'NR>1{print $1 "\t" $2 "\t" $3}' "$OUT/hand-classes.tsv" | while IFS="$TAB" read -r q w c; do
  d=$("$BIN" rhyme "$q" "$w" 2>/dev/null < /dev/null | head -1 | awk -F': ' '{print $NF}')
  printf '%s\t%s\t%s\t%s\t%s\n' "$q" "$w" "$c" "$d" "$([ "$c" = "$d" ] && echo yes || echo NO)" >> "$OUT/near-slant-definitions.tsv"
done

# 3c. must_not_show: top 20 of any group
awk -F'\t' 'NR==FNR{ if (FNR>1 && $3<=20){ k=$1 "\t" tolower($4); pos[k]=(k in pos ? pos[k] "," : "") $2 "#" $3 }; next }
FNR==1{ f++ } f==1{ seen[$1]=1; next }
FNR>1{ n=split($4,a,","); for(i=1;i<=n;i++){ k=$1 "\t" a[i]; print $1 "\t" a[i] "\t" ($1 in seen ? "seen" : "unseen") "\t" (k in pos ? "SHOWN\t" pos[k] : "not shown\t-") } }' \
  "$P/run-panel.tsv" "$TMP/seen.txt" "$P/expected.tsv" | { printf 'query\titem\tset\tresult\twhere_in_top20\n'; cat; } > "$OUT/must-not-show.tsv"

# 3d. junk, judged. The judge's file must hold exactly the top 15 perfect lists, in the panel's order; every mark saved.
awk -F'\t' 'NR>1 && $2=="perfect" && $3<=15{ print $1 "\t" $3 "\t" $4 }' "$P/run-panel.tsv" > "$TMP/top15p.txt"
awk -F'\t' 'NR>1{ print $1 "\t" $2 "\t" $3 }' "$P/junk-judged-all.tsv" > "$TMP/judged-entries.txt"
if cmp -s "$TMP/top15p.txt" "$TMP/judged-entries.txt"; then jcov="the judge's file covers exactly the top 15 perfect lists, in the panel's order"
else jcov="the judge's file DOES NOT match the top 15 perfect lists"; fi
awk -F'\t' 'NR>1 && $4!="ok"{ print $1 "\t" $3 }' "$P/junk-judged-all.tsv" > "$TMP/judged-junk-all.txt"
awk -F'\t' 'NR>1{ print $1 "\t" $2 }' "$P/junk-judged.tsv" | cmp -s - "$TMP/judged-junk-all.txt" && jsub="junk-judged.tsv = the non-ok marks of junk-judged-all.tsv" || jsub="junk-judged.tsv DIFFERS from the non-ok marks of junk-judged-all.tsv"
awk -F'\t' 'NR==FNR{ seen[$1]=1; next } FNR>1 && $4!="ok"{ print $1 "\t" $3 "\t" ($1 in seen ? "seen" : "unseen") "\tperfect rank " $2 "\t" $4 "\t" $5 }' \
  "$TMP/seen.txt" "$P/junk-judged-all.tsv" | { printf 'query\tentry\tset\tplace\tmark\tjudge_reason\n'; cat; } > "$OUT/judged.tsv"
{
  echo "$jcov"
  echo "$jsub"
  awk -F'\t' 'NR==FNR{ seen[$1]=1; next } FNR>1{ n++; q[$1]=1; m[$4]++; if($1 in seen){} else { n28++; q28[$1]=1 }
      if (tolower($5) ~ /unsure|not sure|uncertain/) u++ }
    END{ k=0; for(x in q) k++; k28=0; for(x in q28) k28++
      printf "all 40: %d queries with a perfect list, %d entries in their top 15 lists\n", k, n
      printf "unseen 28: %d queries with a perfect list, %d entries\n", k28, n28
      printf "marks:"; for(x in m) printf " %s %d", x, m[x]; printf "; unsure marks: %d\n", u+0 }' "$TMP/seen.txt" "$P/junk-judged-all.tsv"
} > "$OUT/judged-lists.txt"

# 3e. near and slant quality. Both judges' files must hold exactly the top 10 near and top 10 slant lists, in order.
awk -F'\t' 'NR>1 && ($2=="near" || $2=="slant") && $3<=10{ print $1 "\t" $2 "\t" $3 "\t" $4 }' "$P/run-panel.tsv" > "$TMP/top10ns.txt"
for J in A B; do
  awk -F'\t' 'NR>1{ print $1 "\t" $2 "\t" $3 "\t" $4 }' "$P/judge-ns-$J.tsv" | cmp -s - "$TMP/top10ns.txt" \
    && echo "judge $J: covers exactly the top 10 near and top 10 slant lists, in the panel's order" \
    || echo "judge $J: DOES NOT match the top 10 near and slant lists"
  awk -F'\t' -v J=$J 'NR>1 && $5!="0" && $5!="1"{ x++ } NR>1 && tolower($6) ~ /unsure|not sure|uncertain/{ u++ }
    END{ printf "judge %s: %d marks not 0/1; %d marked unsure\n", J, x+0, u+0 }' "$P/judge-ns-$J.tsv"
done > "$OUT/ns-judges-coverage.txt"
paste "$P/judge-ns-A.tsv" "$P/judge-ns-B.tsv" | awk -F'\t' 'NR==FNR{ seen[$1]=1; next }
  FNR>1{ if ($1!=$7 || $2!=$8 || $3!=$9 || $4!=$10) { print "row mismatch " FNR > "/dev/stderr"; exit 1 }
    both=($5==1 && $11==1); either=($5==1 || $11==1)
    print $1 "\t" $2 "\t" $3 "\t" $4 "\t" ($1 in seen ? "seen" : "unseen") "\t" $5 "\t" $11 "\t" both "\t" either "\t" $6 "\t" $12 }' \
  "$TMP/seen.txt" - | { printf 'query\tgroup\trank\tentry\tset\tbad_A\tbad_B\tbad_both\tbad_either\treason_A\treason_B\n'; cat; } > "$OUT/ns-quality.tsv"
awk -F'\t' 'NR>1{ n[$1]++; g[$1 "\t" $2]++; b[$1]+=$8; e[$1]+=$9; a[$1]+=$6; bb[$1]+=$7; s[$1]=$5; if(!($1 in o)){ o[$1]=++k; ord[k]=$1 } }
  END{ for(i=1;i<=k;i++){ q=ord[i]; printf "%s\t%s\t%d\t%d\t%d\t%d\t%d\t%d\t%d\n", q, s[q], g[q "\tnear"]+0, g[q "\tslant"]+0, n[q], a[q], bb[q], b[q], e[q] } }' \
  "$OUT/ns-quality.tsv" | { printf 'query\tset\tnear_judged\tslant_judged\tjudged\tbad_A\tbad_B\tbad_both\tbad_either\n'; cat; } > "$OUT/ns-quality-by-query.tsv"
# Totals, agreement and Cohen's kappa, for all 40 and the unseen 28, overall and by group.
awk -F'\t' '
  function line(lbl, k,   n, both, eith, A, B, agr, po, pa, pb, pe, kap){
    n=N[k]; both=BOTH[k]; eith=EI[k]; A=JA[k]; B=JB[k]; agr=AG[k]
    if (n==0) { printf "%-22s no entries\n", lbl; return }
    po=agr/n; pa=A/n; pb=B/n; pe=pa*pb+(1-pa)*(1-pb); kap=(pe<1 ? (po-pe)/(1-pe) : 1)
    printf "%-22s judged %3d | bad (both) %3d = %5.1f%% | either %3d = %5.1f%% | A %3d, B %3d | agree %3d/%d = %5.1f%%, Cohen kappa %.2f\n", lbl, n, both, 100*both/n, eith, 100*eith/n, A, B, agr, n, 100*po, kap }
  function add(k){ N[k]++; BOTH[k]+=$8; EI[k]+=$9; JA[k]+=$6; JB[k]+=$7; if($6==$7) AG[k]++ }
  NR>1{ add("all"); add("all " $2); if($5=="unseen"){ add("u28"); add("u28 " $2) } }
  END{ line("all 40", "all"); line("all 40, near", "all near"); line("all 40, slant", "all slant")
       line("unseen 28", "u28"); line("unseen 28, near", "u28 near"); line("unseen 28, slant", "u28 slant") }' \
  "$OUT/ns-quality.tsv" > "$OUT/ns-quality-totals.txt"

# ---------------------------------------------------------------- 4. explain each miss from the full panel (--all)
{
  awk -F'\t' 'NR>1 && $4=="miss"{print "perfect\t" $1 "\t" $2}' "$OUT/perfect.tsv"
  awk -F'\t' 'NR>1 && $6=="miss"{print $3 "\t" $1 "\t" $2}' "$OUT/near-slant.tsv"
  awk -F'\t' 'NR>1 && $4=="SHOWN"{print "must_not_show\t" $1 "\t" $2}' "$OUT/must-not-show.tsv"
} > "$TMP/misses.txt"
# full-panel place of word w in panel(q): "group<TAB>line" or "none<TAB>"
full_place() {
  local q=$1 w=$2 f="$TMP/all-$1.txt"
  [ -s "$f" ] || "$BIN" panel --all "$q" > "$f" 2>/dev/null < /dev/null
  awk -v w="$w" '
    /^perfect:/{g="perfect"} /^near:/{g="near"} /^slant:/{g="slant"} /^same sound/{g="identical"}
    /^ +([0-9]+\.|-) /{ if (tolower($2)==w){ x=$0; sub(/^ +/,"",x); gsub(/  +/," ",x); print g "\t" x; found=1; exit } }
    END{ if(!found) print "none\t" }' "$f"
}
printf 'test\tquery\tword\tfull_panel_group\tfull_panel_line\n' > "$OUT/misses.tsv"
while IFS="$TAB" read -r test q w; do
  line=$(full_place "$q" "$w")
  case "$line" in
    none*) cls=$("$BIN" rhyme "$q" "$w" 2>/dev/null < /dev/null | tr '\n' ' ' | sed 's/  */ /g'); line="in no group${TAB}rhyme: $cls";;
  esac
  printf '%s\t%s\t%s\t%s\n' "$test" "$q" "$w" "$line" >> "$OUT/misses.tsv"
done < "$TMP/misses.txt"

# ---------------------------------------------------------------- 5. regression
# 5a. research/21 on the frozen code
"$BIN" batch-rhyme "$R/rhyme-pairs.tsv" > "$REG/run-rhyme.tsv" 2>/dev/null
"$BIN" batch-syllables "$R/syll-dict-blind-input.tsv" > "$REG/run-syll-dict.tsv" 2>/dev/null
"$BIN" batch-syllables "$R/syll-unknown-blind-input.tsv" > "$REG/run-syll-unknown.tsv" 2>/dev/null
for f in run-rhyme run-syll-dict run-syll-unknown; do
  diff "$R/$f.tsv" "$REG/$f.tsv" > "$REG/$f.diff" || true
  diff "$P24/regression/$f.tsv" "$REG/$f.tsv" > "$REG/$f.vs-r24.diff" || true
done
{
  awk -F'\t' 'NR==FNR{ if(FNR>1) h[$1]=$4; next } FNR>1{ n++; t[h[$1]]++; if($4==h[$1]){ ok++; c[h[$1]]++ } else print "rhyme miss: " $1 " " $2 "/" $3 " hand " h[$1] " got " $4 }
    END{ printf "rhyme: %d/%d exact class (bar >=59/60)", ok, n; for(k in t) printf "; %s %d/%d", k, c[k], t[k]; print "" }' \
    "$R/rhyme-pairs.tsv" "$REG/run-rhyme.tsv"
  awk -F'\t' 'NR==FNR{ if(FNR>1){ h[$1]=$2; alt[$1]="," $3 "," }; next }
    FNR>1{ n++; if($3==h[$1]) main++
      if($3==h[$1] || index(alt[$1], "," $3 ",")) ok++; else print "syllable miss: " $1 " hand " h[$1] " (alt " alt[$1] ") got " $3 " [" $2 "]" }
    END{ printf "syllables: %d/%d with declared alternates (bar >=199/200); %d/%d on the main count alone\n", ok, n, main, n }' \
    "$R/syllables-dict.tsv" "$REG/run-syll-dict.tsv"
  awk -F'\t' 'NR==FNR{ if(FNR>1) h[$1]=$2; next }
    FNR>1{ n++; d=$3-h[$1]; if(d<0) d=-d; if($3!="" && d<=1) w++; if($3==h[$1]) ex++; if($2!="estimate") ne++
      if($3!=h[$1]) print "fallback not exact: " $1 " hand " h[$1] " got " $3 " [" $2 "]" }
    END{ printf "fallback: %d/%d within +-1 (bar >=48/50); %d/%d exact; %d not from the estimator\n", w, n, ex, n, ne }' \
    "$R/syllables-unknown.tsv" "$REG/run-syll-unknown.tsv"
  for f in run-rhyme run-syll-dict run-syll-unknown; do
    echo "$f: $(grep -c '^[<>]' "$REG/$f.diff" || true) changed lines vs research/21's raw run; $(grep -c '^[<>]' "$REG/$f.vs-r24.diff" || true) vs research/24's re-run (039540f)"
  done
} > "$REG/score.txt"

# 5b. research/24's 40 (development) words through the frozen panel: perfect bar >=87/96; near/slant of 80 (no bar)
awk -F'\t' 'NR>1{print $1}' "$P24/expected.tsv" > "$TMP/q24.txt"
"$BIN" batch-panel "$TMP/q24.txt" > "$REG/r24-run-panel.tsv" 2> "$REG/r24-run-panel.err"
awk -F'|' '/^\| [a-z]+ \| [a-z]+: (near|slant)/{
  q=$2; gsub(/ /,"",q)
  for (i=3;i<=4;i++){ x=$i; gsub(/^ +| +$/,"",x); split(x,a,": "); print q "\t" a[1] "\t" a[2] }
}' "$P24/expected-log.md" > "$TMP/r24-hand.tsv"
awk -F'\t' "$pos_awk"'
FNR>1 && $2!="-"{ n=split($2,a,","); for(i=1;i<=n;i++){ k=$1 "\t" a[i]; hit=0; ip=(k in pos); m=split(pos[k],c,",")
  for(j=1;j<=m;j++){ split(c[j],d,"#"); if(d[1]=="perfect" && d[2]<=15) hit=1 }
  print $1 "\t" a[i] "\t" (hit?"hit":"miss") "\t" (ip ? pos[k] : "not in the default panel") } }' \
  "$REG/r24-run-panel.tsv" "$P24/expected.tsv" | { printf 'query\tword\tresult\twhere_in_default_panel\n'; cat; } > "$REG/r24-perfect.tsv"
awk -F'\t' "$pos_awk"'
{ k=$1 "\t" $2; hit=0; either=0; ip=(k in pos); m=split(pos[k],c,",")
  for(j=1;j<=m;j++){ split(c[j],d,"#"); if(d[1]==$3 && d[2]<=15) hit=1; if((d[1]=="near"||d[1]=="slant") && d[2]<=15) either=1 }
  print $1 "\t" $2 "\t" $3 "\t" (hit?"hit":"miss") "\t" (either?"yes":"no") "\t" (ip ? pos[k] : "not in the default panel") }' \
  "$REG/r24-run-panel.tsv" "$TMP/r24-hand.tsv" | { printf 'query\tword\thand_class\tresult\tin_top15_near_or_slant\twhere_in_default_panel\n'; cat; } > "$REG/r24-near-slant.tsv"
# research/24's must_not_show and its old frozen result, for comparison (no bar)
awk -F'\t' 'NR==FNR{ if (FNR>1 && $3<=20){ k=$1 "\t" tolower($4); pos[k]=(k in pos ? pos[k] "," : "") $2 "#" $3 }; next }
FNR>1{ n=split($4,a,","); for(i=1;i<=n;i++){ k=$1 "\t" a[i]; if (k in pos) print $1 "\t" a[i] "\t" pos[k] } }' \
  "$REG/r24-run-panel.tsv" "$P24/expected.tsv" > "$REG/r24-must-not-show-shown.tsv"

# 5c. research/21's 60 pairs through the panel, both directions (no bar): where the other word lands.
awk -F'\t' 'NR>1{print $2; print $3}' "$R/rhyme-pairs.tsv" | sort -u > "$TMP/pairwords.txt"
"$BIN" batch-panel "$TMP/pairwords.txt" > "$TMP/pairs-panel.tsv" 2>/dev/null
printf 'id\tquery\tother\thand_class\tdefault_panel\tfull_panel_group\tfull_panel_rank_or_hidden\tlands_in_hand_class\n' > "$REG/pairs-through-panel.tsv"
awk -F'\t' 'NR>1{print $1 "\t" $2 "\t" $3 "\t" $4; print $1 "\t" $3 "\t" $2 "\t" $4}' "$R/rhyme-pairs.tsv" | \
while IFS="$TAB" read -r id q o hc; do
  dp=$(awk -F'\t' -v q="$q" -v o="$o" '$1==q && tolower($4)==o{ s=s (s?",":"") $2 "#" $3 } END{ print (s?s:"-") }' "$TMP/pairs-panel.tsv")
  fp=$(full_place "$q" "$o")
  g=${fp%%"$TAB"*}; ln=${fp#*"$TAB"}
  rk=$(printf '%s\n' "$ln" | awk '{ r=$1; if (r=="-") { h=$0; sub(/.*\[hidden: /,"",h); sub(/\].*/,"",h); print "hidden: " h } else if (r=="") print "-"; else { sub(/\.$/,"",r); print r } }')
  if [ "$hc" = none ]; then land=$([ "$g" = none ] && echo yes || echo "NO ($g)"); else land=$([ "$g" = "$hc" ] && echo yes || echo "NO ($g)"); fi
  printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "$id" "$q" "$o" "$hc" "$dp" "$g" "$rk" "$land" >> "$REG/pairs-through-panel.tsv"
done

# ---------------------------------------------------------------- 6. summary
bar90() { echo $(( (9 * $1 + 9) / 10 )); }
bar80() { echo $(( (8 * $1 + 9) / 10 )); }
{
  echo "# research/26 score ($(date '+%Y-%m-%d %H:%M'))"
  cat "$OUT/frozen.txt"
  echo "overlap grep    app/Sources at the freeze: $(awk -F'\t' 'NR>1 && $3>0{n++; s=s " " $2 "(" $3 ")"} END{print n+0 " of 40 query words hit" (n?":" s:"")}' "$OUT/overlap-at-freeze.tsv")"
  echo
  for S in all unseen; do
    lbl=$([ $S = all ] && echo "all 40   " || echo "unseen 28")
    np=$(awk -F'\t' -v S=$S 'NR>1 && (S=="all" || $3=="unseen"){n++} END{print n+0}' "$OUT/perfect.tsv")
    hp=$(awk -F'\t' -v S=$S 'NR>1 && (S=="all" || $3=="unseen") && $4=="hit"{n++} END{print n+0}' "$OUT/perfect.tsv")
    b=$(bar90 "$np")
    echo "$lbl common perfect      $hp/$np in top 15 perfect (bar >=$b)  $([ "$hp" -ge "$b" ] && echo MET || echo 'NOT MET')"
    nn=$(awk -F'\t' -v S=$S 'NR>1 && (S=="all" || $4=="unseen"){n++} END{print n+0}' "$OUT/near-slant.tsv")
    hn=$(awk -F'\t' -v S=$S 'NR>1 && (S=="all" || $4=="unseen") && $6=="hit"{n++} END{print n+0}' "$OUT/near-slant.tsv")
    b=$(bar80 "$nn")
    awk -F'\t' -v S=$S -v lbl="$lbl" -v b=$b 'NR>1 && (S=="all" || $4=="unseen"){n++; if($6=="hit") h++; if($7=="yes") e++; t[$3]++; if($6=="hit") c[$3]++
        if($5=="variant-dependent"){ vn++; if($6=="hit") vh++ } }
      END{printf "%s common near/slant   %d/%d in top 15 of the hand-class group (bar >=%d)  %s;  near %d/%d, slant %d/%d;  top 15 of near or slant: %d/%d;  variant-dependent %d/%d\n",
        lbl, h, n, b, (h>=b?"MET":"NOT MET"), c["near"], t["near"], c["slant"], t["slant"], e, n, vh, vn}' "$OUT/near-slant.tsv"
    awk -F'\t' -v S=$S -v lbl="$lbl" 'NR>1 && (S=="all" || $3=="unseen"){n++; if($4=="SHOWN") s++} END{printf "%s must_not_show       %d/%d shown in a top 20 (bar 0)  %s\n", lbl, s, n, (s==0?"MET":"NOT MET")}' "$OUT/must-not-show.tsv"
    awk -F'\t' -v S=$S -v lbl="$lbl" 'NR>1 && (S=="all" || $3=="unseen"){n++} END{printf "%s judged junk         %d marked by the judge (bar <=2)  %s\n", lbl, n, (n<=2?"MET":"NOT MET")}' "$OUT/judged.tsv"
    awk -F'\t' -v S=$S -v lbl="$lbl" 'NR>1 && (S=="all" || $5=="unseen"){n++; b+=$8; e+=$9}
      END{printf "%s near/slant quality  %d bad (both judges) of %d judged = %.1f%% (bar <=10%%)  %s;  either judge: %d = %.1f%%\n", lbl, b, n, 100*b/n, (b*10<=n?"MET":"NOT MET"), e, 100*e/n}' "$OUT/ns-quality.tsv"
  done
  # No bar: the unseen 28 without the unseen words the overlap grep found in app/Sources at the freeze.
  awk -F'\t' 'NR>1 && $3>0{print $2}' "$OUT/overlap-at-freeze.tsv" > "$TMP/grephit.txt"
  awk -F'\t' 'FNR==1{f++} f==1{h[$1]=1; next} f==2 && FNR>1 && $3=="unseen" && !($1 in h){n++; if($4=="hit") p++}
    f==3 && FNR>1 && $4=="unseen" && !($1 in h){m++; if($6=="hit") s++; q[$1]=1}
    f==4 && FNR>1 && $5=="unseen" && !($1 in h){j++; b+=$8}
    END{ k=0; for(x in q) k++; printf "no bar: unseen without overlap-grep hits (%d queries): common perfect %d/%d; near/slant %d/%d; quality bad %d/%d\n", k, p, n, s, m, b, j }' \
    "$TMP/grephit.txt" "$OUT/perfect.tsv" "$OUT/near-slant.tsv" "$OUT/ns-quality.tsv"
  echo "                    junk judge: $(tr '\n' ';' < "$OUT/judged-lists.txt")"
  sed 's/^/                    /' "$OUT/ns-judges-coverage.txt"
  sed 's/^/quality           /' "$OUT/ns-quality-totals.txt"
  awk -F'\t' 'NR>1{n++; v[n]=$2+0; if($2+0>m){m=$2+0; w=$1}; L[n]=$6+0; T[n]=$4+0; I[n]=$3+0} END{
    for(i=1;i<=n;i++) for(j=i+1;j<=n;j++){ if(v[j]<v[i]){t=v[i]; v[i]=v[j]; v[j]=t}; if(L[j]<L[i]){t=L[i]; L[i]=L[j]; L[j]=t}; if(T[j]<T[i]){t=T[i]; T[i]=T[j]; T[j]=t}; if(I[j]<I[i]){t=I[i]; I[i]=I[j]; I[j]=t} }
    printf "speed (own process) slowest %.1f ms (%s), median %.1f ms, %d queries (bar: every query <50 ms)  %s\n", m, w, (v[int(n/2)]+v[int(n/2)+1])/2, n, (m<50?"MET":"NOT MET")
    printf "load (own process)  index %.1f-%.1f ms (median %.1f); table %.1f-%.1f ms (median %.1f); whole process minus panel %d-%d ms (median %d)\n", I[1], I[n], (I[int(n/2)]+I[int(n/2)+1])/2, T[1], T[n], (T[int(n/2)]+T[int(n/2)+1])/2, L[1], L[n], (L[int(n/2)]+L[int(n/2)+1])/2 }' "$OUT/speed-per-query.tsv"
  sed 's/^/speed (batch)       /' "$OUT/speed-batch.txt"
  sed 's/^/regression          /' "$REG/score.txt"
  awk -F'\t' 'NR>1{n++; if($3=="hit") h++} END{printf "regression          research/24 dev 40: common perfect %d/%d in top 15 perfect (bar >=87)  %s\n", h, n, (h>=87?"MET":"NOT MET")}' "$REG/r24-perfect.tsv"
  awk -F'\t' 'NR>1{n++; if($4=="hit") h++; if($5=="yes") e++} END{printf "regression          research/24 dev 40: near/slant %d/%d in top 15 of the hand-class group (no bar; research/24 frozen: 47/80); top 15 of either %d/%d\n", h, n, e, n}' "$REG/r24-near-slant.tsv"
  echo "regression          research/24 dev 40: must_not_show items in a top 20 (no bar): $(wc -l < "$REG/r24-must-not-show-shown.tsv" | tr -d ' ')"
  awk -F'\t' 'NR>1{n++; if($8=="yes") y++; if($5!="-") d++} END{printf "regression          research/21 60 pairs through the panel, both directions (no bar): %d/%d land in their hand class (none = in no group); %d/%d of the other words are in the default panel\n", y, n, d, n}' "$REG/pairs-through-panel.tsv"
} > "$OUT/summary.txt"
cat "$OUT/summary.txt"
