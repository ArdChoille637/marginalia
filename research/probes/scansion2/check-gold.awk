# check-gold.awk: format checks for the research/23 gold (scans.tsv). awk only, no Python.
# Run: awk -F'	' -f check-gold.awk test-lines.tsv scans.tsv
# Tokenizer copied from research/probes/scansion-dev/dev-v2-check.awk (conventions v2 rule 7 with v2-g).
function words(s,   t, n, a, i, w, out, k) {
  t = s
  gsub(/—-/, " ", t); gsub(/--/, " ", t); gsub(/—/, " ", t); gsub(/–/, " ", t)
  n = split(t, a, / +/); out = ""; k = 0
  for (i = 1; i <= n; i++) {
    w = a[i]
    # strip leading/trailing punctuation and quotes (ASCII and curly), keep & as a word
    while (w != "" && w !~ /^&/ && (w ~ /^[^A-Za-z0-9&]/ )) {
      if (w ~ /^[\.,;:!\?"'\(\)\[\]_\*]/) w = substr(w, 2)
      else if (w ~ /^(“|”|‘|’)/) w = substr(w, 4)
      else break
    }
    while (w != "" && (w ~ /[^A-Za-z0-9&]$/)) {
      if (w ~ /[\.,;:!\?"'\(\)\[\]_\*-]$/) w = substr(w, 1, length(w)-1)
      else if (w ~ /(“|”|‘|’)$/) w = substr(w, 1, length(w)-3)
      else break
    }
    if (w == "") continue
    k++; out = (k == 1 ? w : out "\001" w)
  }
  NW = k
  return out
}
FILENAME==ARGV[1] && FNR==1 { next }
FILENAME==ARGV[1] { tl[$1] = $2 "\t" $3 "\t" $5 "\t" $6 "\t" $7; order[++nt] = $1; next }
FNR==1 { if ($0 != "id\tfamily\twork\tmeter_given\tline\twindow\tscan\talternate\tnotes") { print "BAD HEADER"; bad++ } next }
{ rows++; seen[$1]++
  if (order[rows] != $1) { print $1 ": id order differs from test-lines"; bad++ }
  if (NF != 9) { print $1 ": NF=" NF; bad++ }
  if ($0 ~ /\r/) { print $1 ": CR"; bad++ }
  if (!($1 in tl)) { print $1 ": not in test-lines"; bad++ }
  else if ($2 "\t" $3 "\t" $4 "\t" $5 "\t" $6 != tl[$1]) { print $1 ": columns 2-6 differ from test-lines"; bad++ }
  if ($7 !~ /^[\/x]+( [\/x]+)*$/) { print $1 ": scan chars/spacing"; bad++ }
  if ($8 != "" && $8 !~ /^[\/x]+( [\/x]+)*$/) { print $1 ": alt chars/spacing"; bad++ }
  w = words($5); n = NW; m = split($7, G, " ")
  if (n != m) { print $1 ": words=" n " scan groups=" m; bad++ }
  if ($8 != "") { m2 = split($8, H, " "); if (m2 != n) { print $1 ": words=" n " alt groups=" m2; bad++ }
    if ($8 == $7) { print $1 ": alt equals scan"; bad++ }
    if ($2 == "free") altf++; else altm++ }
  if (index($6, $5) == 0) { print $1 ": line not in window"; bad++ }
}
END { for (i = 1; i <= nt; i++) if (seen[order[i]] != 1) { print order[i] ": seen " seen[order[i]]+0; bad++ }
  if (rows != 120) { print "rows=" rows; bad++ }
  if (altm > 15) { print "metrical alternates over cap: " altm; bad++ }
  if (altf > 5) { print "free-verse alternates over cap: " altf; bad++ }
  print "rows=" rows " metrical_alts=" altm+0 " (cap 15) free_alts=" altf+0 " (cap 5)  problems=" bad+0 }
