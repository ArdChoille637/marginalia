# Cuts development passages (whole stanzas, research/27 rules) from one saved text; cut-stanzas.awk with a cap (-v cap=N; 0 = whole stanzas).
# Usage: awk -v work=W -v label=L -v start=S -v end=E -v cont=C -f cut-stanzas.awk file
# A stanza = verse lines between blank lines or headings (a line with no lower-case letter: PART THE FIRST, II, FANCY.).
# Lines trimmed, runs of spaces collapsed; a margin line number fused to the line end (" 315") removed.
# cont=1: a line indented deeper than the stanza's first line continues the line before (Whitman's wrapped lines).
# Stanzas of 2-40 lines kept as they are; longer ones give their first 40; one-line stanzas dropped.
# Output: pid \t label \t work \t stanza \t n \t line
function flush(   i, k) {
  if (n >= 2) {
    st++
    k = (cap > 0 && n > cap) ? cap : n
    for (i = 1; i <= k; i++) printf "%s-%03d\t%s\t%s\t%d\t%d\t%s\n", work, st, label, work, st, i, buf[i]
  }
  n = 0
}
function indent(s) { match(s, /^[ \t]*/); return RLENGTH }
NR < start || NR > end { next }
{
  raw = $0
  sub(/\r$/, "", raw)
  t = raw
  gsub(/[ \t]+/, " ", t); sub(/^ /, "", t); sub(/ $/, "", t)
  if (t == "") { flush(); next }
  if (t !~ /[a-z]/) { flush(); next }            # heading, number, all-capitals title
  if (t ~ /[#{}]/ || t ~ /^\[/) { flush(); next } # style sheet or note leftovers
  sub(/ [0-9]+$/, "", t)                          # margin line number
  if (cont && n > 0 && indent(raw) > base + 2) { buf[n] = buf[n] " " t; next }
  if (n == 0) base = indent(raw)
  buf[++n] = t
}
END { flush() }
