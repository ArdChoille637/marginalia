# Overlap check, research/27 (awk only). Pass 1 = candidate lines (book \t line \t text); pass 2 = corpus with "@@SRC" headers.
function norm(s,  t) { t = tolower(s); gsub(/’|‘|'/, "", t); gsub(/[^a-z]+/, " ", t); gsub(/^ +| +$/, "", t); return t }
FNR == 1 { pass++ }
pass == 1 {
  split($0, f, "\t"); t = norm(f[3]); n = split(t, w, " ")
  L++; lb[L] = f[1]; ll[L] = f[2]; ln[L] = n; lt[L] = f[3]
  if (n >= 5) { k = ""; for (i = 1; i <= n - 4; i++) { key = w[i] " " w[i+1] " " w[i+2] " " w[i+3] " " w[i+4]; need[key] = 1; k = k (k == "" ? "" : SUBSEP) key } lk[L] = k }
  else if (n >= 3) { need[t] = 1; lk[L] = t; shortn[n] = 1 }
  next
}
/^@@SRC / { src = substr($0, 7); next }
{
  m = split($0, seg, /<[^>]*>|\||\t| \/ /)
  for (s = 1; s <= m; s++) {
    t = norm(seg[s]); n = split(t, w, " ")
    for (i = 1; i <= n; i++) {
      if (i + 4 <= n) { key = w[i] " " w[i+1] " " w[i+2] " " w[i+3] " " w[i+4]; if (key in need && !(key in hit)) hit[key] = src }
      if ((4 in shortn) && i + 3 <= n) { key = w[i] " " w[i+1] " " w[i+2] " " w[i+3]; if (key in need && !(key in hit)) hit[key] = src }
      if ((3 in shortn) && i + 2 <= n) { key = w[i] " " w[i+1] " " w[i+2]; if (key in need && !(key in hit)) hit[key] = src }
    }
  }
}
END {
  for (j = 1; j <= L; j++) {
    if (lk[j] == "") { continue }
    c = split(lk[j], ks, SUBSEP); h = 0; first = ""
    for (i = 1; i <= c; i++) if (ks[i] in hit) { h++; if (first == "") first = hit[ks[i]] }
    if (h > 0) printf "%s\t%d\t%d\t%d/%d\t%s\t%s\n", lb[j], ll[j], ln[j], h, c, first, lt[j]
    tot[lb[j]]++; if (h == c) whole[lb[j]]++; if (h > 0) part[lb[j]]++
  }
  for (b in tot) printf "SUMMARY\t%s\tlines_checked=%d\twhole_line_hits=%d\tlines_with_any_5gram_hit=%d\n", b, tot[b], whole[b] + 0, part[b] + 0 > "/dev/stderr"
}
