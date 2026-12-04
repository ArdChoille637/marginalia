# Windows of w lines inside stanzas. In: stanzas-full.tsv (pid label work stanza i line). Out: id label line (header).
# Labels: common works -> common only for windows of >=4 lines starting at an odd stanza place, else x (any name wrong);
# mariner -> 4/8-line stanzas as common works, others mixed; snark mixed.
BEGIN { FS = OFS = "\t"; print "id", "label", "line" }
function flush(   s, j, lab, L) {
  L = n
  if (L >= w) for (s = 1; s + w - 1 <= L; s += step) {
    lab = plab
    if (pwork == "mariner") lab = (L == 4 || L == 8) ? "common" : "mixed"
    if (lab == "common") lab = (w >= 4 && s % 2 == 1) ? "common" : "x"
    for (j = s; j < s + w; j++) print ppid "@" s "+" w, lab, buf[j]
  }
  n = 0
}
$1 != ppid { flush(); ppid = $1; plab = $2; pwork = $3 }
{ buf[++n] = $6 }
END { flush() }
