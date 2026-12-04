# Picks development passages from stanza-lines.tsv: per work at most `cap` stanzas, spread evenly by position
# (stanza floor((i - 0.5) * S / k) + 1, as research/27 picks test passages). Mariner: 4- and 8-line stanzas are common
# metre; its other stanzas (5, 6, 9 lines) get the label mixed.
# Output: id \t label \t line   (one row per line), header first.
BEGIN { FS = OFS = "\t"; print "id", "label", "line"; if (defcap == "") defcap = 30; cap["myself"] = 40; cap["riders"] = 100; cap["mariner"] = 200 }
FNR == NR { if (!(($3, $4) in seen)) { seen[$3, $4] = 1; S[$3]++ } len[$1] = $5; next }
{
  w = $3; k = (w in cap) ? cap[w] : defcap
  if (S[w] <= k) take = 1
  else {
    take = 0
    for (i = 1; i <= k; i++) if (int((i - 0.5) * S[w] / k) + 1 == $4) { take = 1; break }
  }
  if (!take) next
  lab = $2
  if (w == "mariner") lab = (len[$1] == 4 || len[$1] == 8) ? "common" : "mixed"
  print $1, lab, $6
}
