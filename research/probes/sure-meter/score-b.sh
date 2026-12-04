#!/bin/sh
# research/27 scorer B, written apart from score-a.awk: joins gold and run with sort + join, then counts with a short awk.
# Usage: sh score-b.sh gold.tsv run.tsv   Prints COUNT lines in score-a's form (only those are compared).
# Labels are read strictly: a label it can't read exactly (more than one number, an unknown word) stops it with an
# error. The one exception is the explicit iambic "4 and 3" form (also "4/3", "4-3", "4 & 3"): common metre.
set -eu
gold=$1; run=$2
tmp=${TMPDIR:-/tmp}/score-b.$$; mkdir -p "$tmp"; trap 'rm -rf "$tmp"' EXIT
# Gold → id \t label \t alternate, labels normalised ("-" = no alternate, "?" = can't read); header row (first cell
# "id") read for column names.
awk -F'\t' '
  function clean(s) { s = tolower(s); gsub(/^[ \t]+|[ \t]+$/, "", s); return s }
  function meterword(w) {
    return w == "monometer" ? 1 : w == "dimeter" ? 2 : w == "trimeter" ? 3 : w == "tetrameter" ? 4 : w == "pentameter" ? 5 \
      : w == "hexameter" ? 6 : w == "heptameter" ? 7 : w == "octameter" ? 8 : 0 }
  function lab(k, b,   f, s, n, i, w, cnt, val, mw, x) {
    k = clean(k); b = clean(b)
    if (b == "-" || b == "—") b = ""
    if (k == "" || k == "-" || k == "—" || k == "none" || k == "n/a") return b == "" ? "-" : "?"
    if (index(k, "common") == 1 || k == "ballad" || k == "ballad metre" || k == "ballad meter") return "common"
    if (k == "free" || k == "free verse") return "free"
    if (index(k, "mixed") == 1) return "mixed"
    f = (index(k, "iamb") == 1) ? "iambic" : (index(k, "troch") == 1) ? "trochaic" : (index(k, "anap") == 1) ? "anapestic" \
      : (index(k, "dact") == 1) ? "dactylic" : ""
    if (f == "") return "?"
    s = k " " b
    sub(/^[a-z]+/, "", s)
    # the explicit "4 and 3" forms
    x = s; gsub(/[ \t:,;()]/, "", x)
    if (x == "4and3" || x == "4/3" || x == "4-3" || x == "4&3" || x == "4and3beats" || x == "4/3beats") return f == "iambic" ? "common" : "?"
    gsub(/[:,;()]/, " ", s)
    n = split(s, w, /[ \t]+/); cnt = 0; val = ""; mw = 0
    for (i = 1; i <= n; i++) {
      if (w[i] == "") continue
      if (w[i] ~ /^[0-9]+$/) { cnt++; val = w[i] + 0; continue }
      if (w[i] ~ /[0-9]/) return "?"
      if (w[i] == "beats" || w[i] == "beat" || w[i] == "a" || w[i] == "per" || w[i] == "line" || w[i] == "feet" || w[i] == "foot") continue
      if (meterword(w[i]) == 0) return "?"
      if (mw && mw != meterword(w[i])) return "?"
      mw = meterword(w[i])
    }
    if (cnt > 1) return "?"
    if (cnt == 1 && mw && mw != val) return "?"
    if (cnt == 0) val = mw
    if (val < 1 || val > 8) return "?"
    return f ":" val }
  NR == 1 && clean($1) == "id" {
    for (i = 1; i <= NF; i++) h[clean($i)] = i
    if (!("alternate" in h) && ("alt" in h)) h["alternate"] = h["alt"]
    if (!("kind" in h)) { print "score-b: the gold header has no kind column" > "/dev/stderr"; exit 1 }
    next }
  { if (!("id" in h)) { h["id"] = 1; h["kind"] = 2; h["beats"] = 3; h["alternate"] = 4 }
    id = $h["id"]; gsub(/[ \t]/, "", id); if (id == "") next
    L = lab($h["kind"], ("beats" in h) ? $h["beats"] : ""); A = ("alternate" in h) ? lab($h["alternate"], "") : "-"
    if (L == "?" || L == "-" || A == "?") { print "score-b: can not read the label of " id > "/dev/stderr"; exit 1 }
    print id "\t" L "\t" A }' "$gold" > "$tmp/g0" || exit 1
LC_ALL=C sort "$tmp/g0" > "$tmp/g"
# Run → id \t call, header dropped (columns found by name).
awk -F'\t' 'NR == 1 { for (i = 1; i <= NF; i++) h[$i] = i; next } { print $h["id"] "\t" $h["call"] }' "$run" | LC_ALL=C sort > "$tmp/r"
[ "$(wc -l < "$tmp/g")" -eq "$(wc -l < "$tmp/r")" ] || { echo "score-b: gold and run have different numbers of rows" >&2; exit 1; }
[ -z "$(cut -f1 "$tmp/g" | uniq -d)" ] || { echo "score-b: an id is in the gold twice" >&2; exit 1; }
LC_ALL=C join -t "$(printf '\t')" "$tmp/g" "$tmp/r" > "$tmp/j"
[ "$(wc -l < "$tmp/j")" -eq "$(wc -l < "$tmp/g")" ] || { echo "score-b: ids don't match between gold and run" >&2; exit 1; }
awk -F'\t' '
  $2 == "free" { fr++; if ($4 != "none") fn++; next }
  $2 == "mixed" { mx++; if ($4 != "none") mn++; next }
  { mt++; if ($4 == "none") next; nm++; if ($4 == $2 || ($3 != "-" && $4 == $3)) ok++; else bad++ }
  END { printf "COUNT free %d %d\nCOUNT metrical %d named %d right %d wrong %d\nCOUNT mixed %d %d\n", fr, fn, mt, nm, ok, bad, mx, mn }' "$tmp/j"
