# Development tercets (research/27 review): the first 3 lines of a stanza (3-line passages, from the stanza's first
# line as test passages are cut), at most 30 per work picked by position as pick.awk does. Labels as win.awk gives a
# 3-line window (common-metre works: x, any name is wrong; Mariner: x for its 4/8-line stanzas, else mixed).
# In: win3.tsv (id label line, ids pid@start+3). Out: id label line.
BEGIN { FS = OFS = "\t"; print "id", "label", "line" }
FNR == NR { if (FNR > 1 && $1 ~ /@1\+3$/ && !($1 in seen)) { seen[$1] = 1; w = $1; sub(/-[0-9]+@.*/, "", w); S[w]++; pos[$1] = S[w] } next }
FNR > 1 && ($1 in pos) {
  w = $1; sub(/-[0-9]+@.*/, "", w); k = 30
  if (S[w] <= k) take = 1
  else { take = 0; for (i = 1; i <= k; i++) if (int((i - 0.5) * S[w] / k) + 1 == pos[$1]) { take = 1; break } }
  if (take) print
}
