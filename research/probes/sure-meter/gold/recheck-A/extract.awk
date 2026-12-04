# vars: S E W BR ID ; prints ID \t nlines \t text ; cleanup log to /dev/stderr
NR<S || NR>E { next }
{ line=$0
  if (line ~ /^[ \t]*$/) next
  if (W && line ~ /^            [^ ]/ && n>0) { t=line; gsub(/^[ \t]+|[ \t]+$/,"",t); L[n]=L[n] " " t; printf "%s\tline %d: joined run-over (wrap) onto previous line\n", ID, NR > "/dev/stderr"; next }
  t=line; gsub(/^[ \t]+|[ \t]+$/,"",t); gsub(/[ \t]+/," ",t)
  o=t
  if (t ~ /°/) { gsub(/°/,"",t) }
  if (t ~ / ?\[(\*|[0-9]+)\]/) { gsub(/ ?\[(\*|[0-9]+)\]/,"",t) }
  if (BR && t ~ /[^0-9 ] ?[0-9]+$/) { sub(/ ?[0-9]+$/,"",t) }
  gsub(/^[ \t]+|[ \t]+$/,"",t)
  if (t != o) printf "%s\tline %d: cleaned [%s] -> [%s]\n", ID, NR, o, t > "/dev/stderr"
  if (n >= 40) { cut++; next }
  n++; L[n]=t
}
END { s=""; for (i=1;i<=n;i++) s = s (i>1?" / ":"") L[i]; if (cut) printf "%s\tstanza longer than 40 verse lines: kept first 40, dropped %d\n", ID, cut > "/dev/stderr"; printf "%s\t%d\t%s\n", ID, n, s }
