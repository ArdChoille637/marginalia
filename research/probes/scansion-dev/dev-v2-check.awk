# dev-v2-check.awk: format checks for dev-v2.tsv (conventions v2, rules 7-9). awk only, no Python.
# Run: awk -F'	' -f dev-v2-check.awk dev-v2.tsv
# Words follow rule 7 (v2-g): split on spaces, em/en dashes and "--"; strip outer punctuation and quotes; & is a word.
# tokenizer per conventions v2 rule 7; prints words joined by \x01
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
FNR == 1 { if ($0 != "id\tfamily\tmeter_given\tline\twindow\tscan\talternate\tsource") { print "BAD HEADER"; bad++ } next }
{ rows++
  if (NF != 8) { print $1 ": NF=" NF; bad++ }
  if ($8 != "dev" && $8 != "r22") { print $1 ": bad source"; bad++ }
  if ($6 !~ /^[\/x]+( [\/x]+)*$/) { print $1 ": scan has chars other than / x or bad spacing"; bad++ }
  if ($7 != "" && $7 !~ /^[\/x]+( [\/x]+)*$/) { print $1 ": alt bad chars"; bad++ }
  s = words($4); n = NW; m = split($6, G, " ")
  if (n != m) { print $1 ": words=" n " groups=" m; bad++ }
  if ($7 != "") { alts++; m2 = split($7, H, " "); if (m2 != n) { print $1 ": alt groups=" m2 " words=" n; bad++ } if ($7 == $6) { print $1 ": alt equals scan"; bad++ } }
  if (index($5, $4) == 0) { print $1 ": line not in window"; bad++ }
  if ($5 ~ / \/ /) { print $1 ": window still has slash separator"; bad++ }
  src[$8]++; if ($7 != "") asrc[$8]++
  if ($0 ~ /\r/) { print $1 ": CR"; bad++ }
}
END { print "rows=" rows " dev=" src["dev"] " r22=" src["r22"] " alternates=" alts " (dev " asrc["dev"]+0 ", r22 " asrc["r22"]+0 ") problems=" bad+0 }
