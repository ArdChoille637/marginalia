# Multi-stanza passages: g consecutive stanzas of the same work (blank line between), every g-th stanza start, total
# lines at most 40. Labels as the work (mariner/snark mixed; common works common). Out: id label line.
BEGIN { FS = OFS = "\t"; print "id", "label", "line" }
{ if (!($1 in seen)) { seen[$1] = 1; ns[$3]++; sid[$3, ns[$3]] = $1; lab[$3] = $2 } line[$1, $5] = $6; len[$1] = $5 }
END {
  for (w in ns) for (s = 1; s + g - 1 <= ns[w]; s += g) {
    tot = 0; for (k = 0; k < g; k++) tot += len[sid[w, s + k]]
    if (tot > 40) continue
    L = lab[w]; if (w == "mariner") { L = "common"; for (k = 0; k < g; k++) if (len[sid[w, s + k]] != 4 && len[sid[w, s + k]] != 8) L = "mixed" }
    id = "multi-" w "-" s "x" g
    for (k = 0; k < g; k++) { p = sid[w, s + k]; if (k) print id, L, ""; for (i = 1; i <= len[p]; i++) print id, L, line[p, i] }
  }
}
