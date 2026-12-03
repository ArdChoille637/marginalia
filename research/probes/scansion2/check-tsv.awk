# Structure of test-lines.tsv (research/23): header, 120 rows, 7 columns, ids q001..q120, families,
# no empty field, no duplicate line, every window holds its line as one " | " segment. Prints no line text.
BEGIN { FS = "\t" }
NR == 1 { hdr = $0; next }
{
  rows++; if (NF != 7) bad7++; fam[$2]++
  if ($1 != sprintf("q%03d", NR - 1)) badid++
  for (i = 1; i <= 7; i++) if ($i == "") empty++
  if (seen[$6]++) dup++
  n = split($7, w, " \\| "); found = 0; for (i = 1; i <= n; i++) if (w[i] == $6) found = 1
  if (!found) nowin++
  if ($6 ~ /^ | $|  /) ws++
  wsz[n]++
}
END {
  ok = (hdr == "id\tfamily\twork\tverse_line\tmeter_given\tline\twindow") && NR == 121 && rows == 120 && !bad7 && !badid && !empty && !dup && !nowin && !ws \
       && fam["iambic"] == 25 && fam["trochaic"] == 25 && fam["anapestic"] == 25 && fam["dactylic"] == 25 && fam["free"] == 20
  printf "header %s; %d lines incl. header; %d rows\n", (hdr == "id\tfamily\twork\tverse_line\tmeter_given\tline\twindow" ? "ok" : "WRONG"), NR, rows
  printf "families: iambic %d, trochaic %d, anapestic %d, dactylic %d, free %d\n", fam["iambic"], fam["trochaic"], fam["anapestic"], fam["dactylic"], fam["free"]
  printf "not 7 columns %d; bad ids %d; empty fields %d; duplicate lines %d; window lacks its line %d; stray whitespace %d\n", bad7, badid, empty, dup, nowin, ws
  for (s in wsz) printf "windows of %d lines: %d\n", s, wsz[s]
  print (ok ? "TSV CHECK PASS" : "TSV CHECK FAIL"); exit !ok
}
