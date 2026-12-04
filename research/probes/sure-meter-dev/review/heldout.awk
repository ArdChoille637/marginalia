# Held-out development stanzas (research/27 review): every stanza of works.tsv, cut as dev-stanzas.tsv's are (first
# 40 lines), that pick.awk did NOT pick for tuning. Labels per work, except: Mariner 4- and 8-line stanzas common,
# its others mixed (as pick.awk); sonnets-145 iambic:4 (it is the tetrameter sonnet, 145; one label per work was
# wrong for it). Usage: awk -f heldout.awk ../dev-stanzas.tsv st40.tsv   Out: id label line.
BEGIN { FS = OFS = "\t"; print "id", "label", "line" }
FNR == NR { if (FNR > 1) dev[$1] = 1; next }
!($1 in dev) { n[$1] = $5; lab[$1] = $2; w[$1] = $3; line[$1, $5] = $6; if (!($1 in seen)) { seen[$1] = 1; ord[++k] = $1 } }
END {
  for (i = 1; i <= k; i++) {
    p = ord[i]; L = lab[p]
    if (w[p] == "mariner") L = (n[p] == 4 || n[p] == 8) ? "common" : "mixed"
    if (p == "sonnets-145") L = "iambic:4"
    for (j = 1; j <= n[p]; j++) print p, L, line[p, j]
  }
}
