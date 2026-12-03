# research/23 extraction check (awk only). usage: see check.sh
# Independent recount: the verse_line-th verse line of each source must be the row's line.
# Not counted: blank lines; Snark "Fit the ..." line + its title line; Miles Standish numeral + title line;
# Ferry section numbers (continuations joined); Black Riders numeral lines (poem and part numbers).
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
  if (FNR == 1) next
  f = map[$3]
  if (V[f, $4 + 0] != $6) { bad++; print "recount differs: " $1 } else good++
  next
}
FNR == 1 { skipnext = 0 }
{ t = clean($0) }
t == "" { next }
skipnext { skipnext = 0; next }
FILENAME == "snark.txt" && t ~ /^Fit the / { skipnext = 1; next }
FILENAME == "miles-standish.txt" && t ~ /^[IVX]+$/ { skipnext = 1; next }
FILENAME == "black-riders.txt" && t ~ /^[IVXLC]+$/ { next }
FILENAME == "brooklyn-ferry.txt" && t ~ /^[0-9]+$/ { next }
FILENAME == "brooklyn-ferry.txt" && $0 ~ /^      [^ ]/ { V[FILENAME, c[FILENAME]] = V[FILENAME, c[FILENAME]] " " t; next }
{ c[FILENAME]++; V[FILENAME, c[FILENAME]] = t }
END {
  for (f in c) printf "  %s: %d verse lines\n", f, c[f]
  printf "recount: %d rows agree, %d differ\n", good, bad + 0
}
