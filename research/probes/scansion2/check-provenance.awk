# research/23 extraction check (awk only). usage: see check.sh
# Every window segment (so every test line) must be a cleaned line of its source text.
# Brooklyn Ferry lines are re-joined here independently (6-space-indented continuation lines).
function clean(s) { gsub(/[ \t]+/, " ", s); sub(/^ /, "", s); sub(/ $/, "", s); return s }
BEGIN {
  FS = "\t"
  map["Tennyson, Ulysses"] = "ulysses.txt"; map["Cowper, John Gilpin"] = "gilpin.txt"
  map["Tennyson, Locksley Hall"] = "locksley-hall.txt"; map["Longfellow, A Psalm of Life"] = "psalm-of-life.txt"
  map["Carroll, The Hunting of the Snark"] = "snark.txt"; map["Cowper, Alexander Selkirk"] = "selkirk.txt"
  map["Longfellow, The Courtship of Miles Standish"] = "miles-standish.txt"; map["Hood, The Bridge of Sighs"] = "bridge-of-sighs.txt"
  map["Whitman, Crossing Brooklyn Ferry"] = "brooklyn-ferry.txt"; map["Crane, The Black Riders"] = "black-riders.txt"
}
FILENAME ~ /test-lines\.tsv$/ {
  if (FNR == 1) { for (j in L) J[L[j]] = 1; next }
  file = map[$3]; if (file == "") { print "no source for row " $1; bad++; next }
  n = split($7, w, " \\| ")
  for (i = 1; i <= n; i++) {
    seg++
    if (file == "brooklyn-ferry.txt") ok = (w[i] in J); else ok = ((file SUBSEP w[i]) in S)
    if (!ok) { miss++; print "not in source: " $1 " segment " i }
  }
  rows++; next
}
FILENAME == "brooklyn-ferry.txt" {
  if ($0 ~ /^      [^ ]/ && $0 !~ /^       /) { cont++; L[k] = L[k] " " clean($0); next }
  if (clean($0) != "" && clean($0) !~ /^[0-9]+$/) { k++; L[k] = clean($0) }
  next
}
{ S[FILENAME SUBSEP clean($0)] = 1 }
END {

  printf "Ferry re-join: %d verse lines, %d continuation lines joined\n", k, cont
  printf "provenance: %d rows, %d window segments, %d not found in their source text, %d rows without a source\n", rows, seg, miss+0, bad+0
}
