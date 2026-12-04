#!/bin/bash
# research/24: score the rhyme panel acceptance check. Shell and awk only (no Python).
# Reads expected.tsv, expected-log.md (hand classes), run-panel.tsv (the frozen batch-panel run), junk-judged.tsv
# (the independent judge's marks), and research/21's lists in ../pronounce. Runs the frozen marginalia-pronounce CLI
# (never the app) to re-check the run, time the queries, explain misses and re-run research/21.
# Writes everything under score/ and regression/ next to this script, and prints the summary.
set -eu
export LC_ALL=C

REPO=/Volumes/ExtSSD/Claude/marginalia-rhyme
P=$REPO/research/probes/rhyme-panel
R=$REPO/research/probes/pronounce
BIN=/Volumes/ExtSSD/Claude/marginalia-build/rhyme-build/out/Products/Release/marginalia-pronounce
FREQ=/Volumes/ExtSSD/Claude/marginalia-build/data/wordfreq/wordfreq.tsv
FROZEN=039540f2313b8194b73522ea637874d9af9329b9
OUT=$P/score
REG=$P/regression
TMP=$(mktemp -d "${TMPDIR:-/tmp}/score-panel.XXXXXX")
trap 'rm -rf "$TMP"' EXIT
mkdir -p "$OUT" "$REG"

# ---------------------------------------------------------------- 0. frozen code, binary, data
{
  echo "frozen commit   $FROZEN"
  echo "HEAD            $(git -C "$REPO" rev-parse HEAD)"
  if git -C "$REPO" diff --quiet "$FROZEN" -- app/ && [ -z "$(git -C "$REPO" status --porcelain -- app/)" ]; then
    echo "app/ vs frozen  no changes (git diff $FROZEN -- app/ is empty; no untracked files under app/)"
  else
    echo "app/ vs frozen  CHANGED"
  fi
  newer=$(find "$REPO/app/Sources" "$REPO/app/Package.swift" -newer "$BIN" -type f | wc -l | tr -d ' ')
  echo "binary          $(stat -f '%Sm' -t '%Y-%m-%d %H:%M:%S' "$BIN") $BIN"
  echo "newest source   $(find "$REPO/app/Sources" "$REPO/app/Package.swift" -type f -exec stat -f '%Sm %N' -t '%Y-%m-%d %H:%M:%S' {} + | sort | tail -1)"
  echo "sources newer than the binary: $newer"
  echo "index           cmudict sha256 $("$BIN" info 2>/dev/null | awk '/sha256/{h=$3} /matches|DOES NOT/{m=$1} END{print h " (" m " cmudict.dict)"}')"
  echo "wordfreq        sha256 $(shasum -a 256 "$FREQ" | awk '{print $1}')  $FREQ"
  ST=$(dirname "$BIN")/marginalia-selftest
  if [ -x "$ST" ] && [ -z "$(find "$REPO/app/Sources" -newer "$ST" -type f)" ]; then
    "$ST" > "$TMP/selftest.txt" 2>&1 && st=ok || st=failed
    echo "selftest        $(grep -c '^  ok ' "$TMP/selftest.txt") ok, $(grep -c '^  FAIL ' "$TMP/selftest.txt" || true) FAIL, last line: $(tail -1 "$TMP/selftest.txt") (exit $st)"
  fi
} > "$OUT/frozen.txt"

# ---------------------------------------------------------------- 1. inputs
awk -F'\t' 'NR>1{print $1}' "$P/expected.tsv" > "$TMP/queries.txt"
# Hand classes for common_near_or_slant, from the table in expected-log.md.
awk -F'|' '/^\| [a-z]+ \| [a-z]+: (near|slant)/{
  q=$2; gsub(/ /,"",q)
  for (i=3;i<=4;i++){ x=$i; gsub(/^ +| +$/,"",x); split(x,a,": "); print q "\t" a[1] "\t" a[2] }
}' "$P/expected-log.md" > "$OUT/hand-classes.tsv"
# They must be the same words, in the same order, as expected.tsv's column 3.
awk -F'\t' 'NR>1{n=split($3,a,","); for(i=1;i<=n;i++) print $1 "\t" a[i]}' "$P/expected.tsv" > "$TMP/ns-expected.txt"
cut -f1,2 "$OUT/hand-classes.tsv" | cmp -s - "$TMP/ns-expected.txt" || { echo "hand classes don't match expected.tsv" >&2; exit 1; }

# ---------------------------------------------------------------- 2. re-run the frozen panel; speed
: > "$OUT/speed-batch.txt"
for i in 1 2 3; do
  "$BIN" batch-panel "$TMP/queries.txt" > "$TMP/rerun$i.tsv" 2> "$TMP/rerun$i.err"
  if cmp -s "$TMP/rerun$i.tsv" "$P/run-panel.tsv"; then same="byte-identical to run-panel.tsv"; else same="DIFFERS from run-panel.tsv"; fi
  echo "batch run $i: $(grep -h 'common-word table' "$TMP/rerun$i.err") | $(grep -h 'queries:' "$TMP/rerun$i.err") | $same" >> "$OUT/speed-batch.txt"
done
# Per query, each in its own process (the first query after the index and table load; the panel's own clock).
printf 'word\tpanel_ms\ttable_load_ms\n' > "$OUT/speed-per-query.tsv"
while read -r q; do
  "$BIN" panel "$q" 2> "$TMP/one.err" > /dev/null
  awk -v q="$q" '/common-word table loaded in/{t=$(NF-1)} /panel built in/{p=$(NF-1)} END{print q "\t" p "\t" t}' "$TMP/one.err" >> "$OUT/speed-per-query.tsv"
done < "$TMP/queries.txt"

# ---------------------------------------------------------------- 3. where each word sits in the default panel
# key "query<TAB>word" -> "group#rank,group#rank" (all places in the default panel, case ignored)
pos_awk='NR==FNR{ if (FNR>1){ k=$1 "\t" tolower($4); pos[k]=(k in pos ? pos[k] "," : "") $2 "#" $3 }; next }'

# 3a. common perfect: top 15 of the perfect list
awk -F'\t' "$pos_awk"'
FNR>1 && $2!="-"{
  n=split($2,a,",")
  for(i=1;i<=n;i++){
    k=$1 "\t" a[i]; hit=0; m=split(pos[k],c,",")
    for(j=1;j<=m;j++){ split(c[j],d,"#"); if(d[1]=="perfect" && d[2]<=15) hit=1 }
    print $1 "\t" a[i] "\t" (hit?"hit":"miss") "\t" (k in pos ? pos[k] : "not in the default panel")
  }
}' "$P/run-panel.tsv" "$P/expected.tsv" | { printf 'query\tword\tresult\twhere_in_default_panel\n'; cat; } > "$OUT/perfect.tsv"

# 3b. common near or slant: top 15 of the matching hand-class group; also top 15 of either group (no bar)
awk -F'\t' "$pos_awk"'
{
  k=$1 "\t" $2; hit=0; either=0; m=split(pos[k],c,",")
  for(j=1;j<=m;j++){ split(c[j],d,"#")
    if(d[1]==$3 && d[2]<=15) hit=1
    if((d[1]=="near"||d[1]=="slant") && d[2]<=15) either=1 }
  print $1 "\t" $2 "\t" $3 "\t" (hit?"hit":"miss") "\t" (either?"yes":"no") "\t" (k in pos ? pos[k] : "not in the default panel")
}' "$P/run-panel.tsv" "$OUT/hand-classes.tsv" | { printf 'query\tword\thand_class\tresult\tin_top15_near_or_slant\twhere_in_default_panel\n'; cat; } > "$OUT/near-slant.tsv"

# 3c. must_not_show: top 20 of any group
awk -F'\t' 'NR==FNR{ if (FNR>1 && $3<=20){ k=$1 "\t" tolower($4); pos[k]=(k in pos ? pos[k] "," : "") $2 "#" $3 }; next }
FNR>1{ n=split($4,a,","); for(i=1;i<=n;i++){ k=$1 "\t" a[i]; print $1 "\t" a[i] "\t" (k in pos ? "SHOWN\t" pos[k] : "not shown\t") } }' \
  "$P/run-panel.tsv" "$P/expected.tsv" | { printf 'query\titem\tresult\twhere_in_top20\n'; cat; } > "$OUT/must-not-show.tsv"

# 3d. the judge: each junk mark must be in its query's top 15 perfect list; count the lists judged
awk -F'\t' 'NR==FNR{ if (FNR>1 && $2=="perfect" && $3<=15) p[$1 "\t" tolower($4)]=$3; next }
FNR>1{ k=$1 "\t" tolower($2); print $1 "\t" $2 "\t" (k in p ? "perfect rank " p[k] : "NOT in the top 15 perfect list") "\t" $3 }' \
  "$P/run-panel.tsv" "$P/junk-judged.tsv" | { printf 'query\tentry\tplace\tjudge_reason\n'; cat; } > "$OUT/judged.tsv"
awk -F'\t' 'NR>1 && $2=="perfect" && $3<=15{ n++; q[$1]=1 } END{ k=0; for(x in q) k++; print k " queries with a perfect list, " n " entries in their top 15 lists" }' \
  "$P/run-panel.tsv" > "$OUT/judged-lists.txt"

# ---------------------------------------------------------------- 4. explain each miss from the full panel (--all)
# For every missed word (and every must_not_show item shown): its place in the full panel, with hidden entries and
# their reasons, coda tier and frequency band; or, if it is in no group, research/21's pair class and its CMUdict line.
{
  awk -F'\t' 'NR>1 && $3=="miss"{print "perfect\t" $1 "\t" $2}' "$OUT/perfect.tsv"
  awk -F'\t' 'NR>1 && $4=="miss"{print $3 "\t" $1 "\t" $2}' "$OUT/near-slant.tsv"
  awk -F'\t' 'NR>1 && $3=="SHOWN"{print "must_not_show\t" $1 "\t" $2}' "$OUT/must-not-show.tsv"
} > "$TMP/misses.txt"
printf 'test\tquery\tword\tfull_panel_group\tfull_panel_line\n' > "$OUT/misses.tsv"
cut -f2 "$TMP/misses.txt" | sort -u | while read -r q; do "$BIN" panel --all "$q" > "$TMP/all-$q.txt" 2>/dev/null; done
while IFS="$(printf '\t')" read -r test q w; do
  line=$(awk -v w="$w" '
    /^perfect:/{g="perfect"} /^near:/{g="near"} /^slant:/{g="slant"} /^same sound/{g="identical"}
    /^ +([0-9]+\.|-) /{ if (tolower($2)==w){ x=$0; sub(/^ +/,"",x); gsub(/  +/," ",x); print g "\t" x; found=1; exit } }
    END{ if(!found) print "none\t" }' "$TMP/all-$q.txt")
  case "$line" in
    none*) cls=$("$BIN" rhyme "$q" "$w" 2>/dev/null | tr '\n' ' ' | sed 's/  */ /g'); line="in no group	rhyme: $cls";;
  esac
  printf '%s\t%s\t%s\t%s\n' "$test" "$q" "$w" "$line" >> "$OUT/misses.tsv"
done < "$TMP/misses.txt"

# ---------------------------------------------------------------- 5. regression: research/21 on the frozen code
"$BIN" batch-rhyme "$R/rhyme-pairs.tsv" > "$REG/run-rhyme.tsv" 2>/dev/null
"$BIN" batch-syllables "$R/syll-dict-blind-input.tsv" > "$REG/run-syll-dict.tsv" 2>/dev/null
"$BIN" batch-syllables "$R/syll-unknown-blind-input.tsv" > "$REG/run-syll-unknown.tsv" 2>/dev/null
for f in run-rhyme run-syll-dict run-syll-unknown; do
  diff "$R/$f.tsv" "$REG/$f.tsv" > "$REG/$f.diff" || true
done
{
  # Rhyme: exact class against the hand class (rhyme-pairs.tsv), by class.
  awk -F'\t' 'NR==FNR{ if(FNR>1) h[$1]=$4; next } FNR>1{ n++; t[h[$1]]++; if($4==h[$1]){ ok++; c[h[$1]]++ } else print "rhyme miss: " $1 " " $2 "/" $3 " hand " h[$1] " got " $4 }
    END{ printf "rhyme: %d/%d exact class (bar >=59/60)", ok, n; for(k in t) printf "; %s %d/%d", k, c[k], t[k]; print "" }' \
    "$R/rhyme-pairs.tsv" "$REG/run-rhyme.tsv"
  # Syllables: CMUdict's first pronunciation against the hand count or a declared alternate.
  awk -F'\t' 'NR==FNR{ if(FNR>1){ h[$1]=$2; alt[$1]="," $3 "," }; next }
    FNR>1{ n++; if($3==h[$1]) main++
      if($3==h[$1] || index(alt[$1], "," $3 ",")) ok++; else print "syllable miss: " $1 " hand " h[$1] " (alt " alt[$1] ") got " $3 " [" $2 "]" }
    END{ printf "syllables: %d/%d with declared alternates (bar >=199/200); %d/%d on the main count alone\n", ok, n, main, n }' \
    "$R/syllables-dict.tsv" "$REG/run-syll-dict.tsv"
  # Fallback: within +-1 of the hand count; exact reported; source must be "estimate".
  awk -F'\t' 'NR==FNR{ if(FNR>1) h[$1]=$2; next }
    FNR>1{ n++; d=$3-h[$1]; if(d<0) d=-d; if($3!="" && d<=1) w++; if($3==h[$1]) ex++; if($2!="estimate") ne++
      if($3!=h[$1]) print "fallback not exact: " $1 " hand " h[$1] " got " $3 " [" $2 "]" }
    END{ printf "fallback: %d/%d within +-1 (bar >=48/50); %d/%d exact; %d not from the estimator\n", w, n, ex, n, ne }' \
    "$R/syllables-unknown.tsv" "$REG/run-syll-unknown.tsv"
  for f in run-rhyme run-syll-dict run-syll-unknown; do
    echo "$f: $(grep -c '^[<>]' "$REG/$f.diff" || true) changed lines vs research/21's raw run (see regression/$f.diff)"
  done
} > "$REG/score.txt"

# ---------------------------------------------------------------- 6. summary
{
  echo "# research/24 score ($(date '+%Y-%m-%d %H:%M'))"
  cat "$OUT/frozen.txt"
  echo
  awk -F'\t' 'NR>1{n++; if($3=="hit") h++} END{printf "common perfect      %d/%d in top 15 perfect (bar >=87)  %s\n", h, n, (h>=87?"MET":"NOT MET")}' "$OUT/perfect.tsv"
  awk -F'\t' 'NR>1{n++; if($4=="hit") h++; if($5=="yes") e++; t[$3]++; if($4=="hit") c[$3]++}
    END{printf "common near/slant   %d/%d in top 15 of the hand-class group (bar >=64)  %s;  near %d/%d, slant %d/%d;  in top 15 of near or slant: %d/%d\n",
      h, n, (h>=64?"MET":"NOT MET"), c["near"], t["near"], c["slant"], t["slant"], e, n}' "$OUT/near-slant.tsv"
  awk -F'\t' 'NR>1{n++; if($3=="SHOWN") s++} END{printf "must_not_show       %d/%d shown in a top 20 (bar 0)  %s\n", s, n, (s==0?"MET":"NOT MET")}' "$OUT/must-not-show.tsv"
  awk -F'\t' 'NR>1{n++; if($3 ~ /^NOT/) bad++} END{printf "judged junk         %d marked by the judge (bar <=2)  %s; %d of them not in a top 15 perfect list\n", n, (n<=2?"MET":"NOT MET"), bad}' "$OUT/judged.tsv"
  echo "                    lists judged: $(cat "$OUT/judged-lists.txt")"
  awk -F'\t' 'NR>1{n++; v[n]=$2+0; if($2+0>m){m=$2+0; w=$1}} END{
    for(i=1;i<=n;i++) for(j=i+1;j<=n;j++) if(v[j]<v[i]){t=v[i]; v[i]=v[j]; v[j]=t}
    printf "speed (own process) slowest %.1f ms (%s), median %.1f ms, %d queries (bar: every query <50 ms)  %s\n", m, w, (v[int(n/2)]+v[int(n/2)+1])/2, n, (m<50?"MET":"NOT MET")}' "$OUT/speed-per-query.tsv"
  sed 's/^/speed (batch)       /' "$OUT/speed-batch.txt"
  sed 's/^/regression          /' "$REG/score.txt"
} > "$OUT/summary.txt"
cat "$OUT/summary.txt"
