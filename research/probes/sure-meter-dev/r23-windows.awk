# research/23's 120 windows (probes/scansion2/test-lines.tsv) as development passages: id \t label \t line.
# Labels: meter_given, except John Gilpin (common metre stanzas: common) and The Hunting of the Snark (anapestic lines
# taking turns between 4 and 3 beats: mixed). Free verse: free.
BEGIN { FS = OFS = "\t"; print "id", "label", "line" }
NR == 1 { next }
{
  lab = $5
  if ($3 ~ /Gilpin/) lab = "common"
  else if ($3 ~ /Snark/) lab = "mixed"
  n = split($7, L, / \| /)
  for (i = 1; i <= n; i++) print $1, lab, L[i]
}
